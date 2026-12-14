#!/usr/bin/env python3
"""Promote an already-uploaded Android App Bundle versionCode to a Play track.

Uses a dedicated Android Publisher v3 edit so promoting to Open Testing (beta)
never bundles into—or delays—an immediate Internal Testing (internal) edit.
"""

from __future__ import annotations

import json
import os
import sys
import time
from pathlib import Path
from typing import Any


def load_release_notes(whatsnew_dir: str) -> list[dict[str, str]]:
    """Read localized WhatsNew files formatted as ``whatsnew-<bcp47>``."""
    if not whatsnew_dir:
        return []
    base = Path(whatsnew_dir)
    if not base.is_dir():
        return []

    notes: list[dict[str, str]] = []
    for entry in sorted(base.iterdir(), key=lambda p: p.name):
        if not entry.is_file() or not entry.name.startswith("whatsnew-"):
            continue
        language = entry.name[len("whatsnew-"):].strip()
        text = entry.read_text(encoding="utf-8").strip()
        if language and text:
            notes.append({"language": language, "text": text})
    return notes


def build_track_body(
    track: str,
    version_code: str,
    version_name: str,
    status: str,
    release_notes: list[dict[str, str]],
) -> dict[str, Any]:
    """Build the Android Publisher v3 ``edits.tracks.update`` request payload."""
    code_str = str(version_code).strip()
    release: dict[str, Any] = {
        "versionCodes": [code_str],
        "status": status.strip() or "completed",
    }
    clean_name = version_name.strip()
    if clean_name:
        release["name"] = f"{code_str} ({clean_name})"
    if release_notes:
        release["releaseNotes"] = release_notes
    return {
        "track": track.strip(),
        "releases": [release],
    }


def promote_track() -> None:
    """Create, update, and commit a Play Console track edit for VERSION_CODE."""
    raw_sa = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", "").strip()
    package_name = os.environ.get("PACKAGE_NAME", "").strip()
    version_code = os.environ.get("VERSION_CODE", "").strip()
    version_name = os.environ.get("VERSION_NAME", "").strip()
    target_track = os.environ.get("TARGET_TRACK", "beta").strip() or "beta"
    whatsnew_dir = os.environ.get("WHATSNEW_DIR", "").strip()
    release_status = os.environ.get("RELEASE_STATUS", "completed").strip() or "completed"

    if not raw_sa:
        raise RuntimeError("PLAY_SERVICE_ACCOUNT_JSON is required.")
    if not package_name or not version_code:
        raise RuntimeError("PACKAGE_NAME and VERSION_CODE are required.")

    from google.oauth2 import service_account
    from googleapiclient.discovery import build
    from googleapiclient.errors import HttpError

    sa_info = json.loads(raw_sa)
    credentials = service_account.Credentials.from_service_account_info(
        sa_info,
        scopes=["https://www.googleapis.com/auth/androidpublisher"],
    )
    service = build(
        "androidpublisher",
        "v3",
        credentials=credentials,
        cache_discovery=False,
    )

    release_notes = load_release_notes(whatsnew_dir)
    track_body = build_track_body(
        track=target_track,
        version_code=version_code,
        version_name=version_name,
        status=release_status,
        release_notes=release_notes,
    )

    last_error: Exception | None = None
    for attempt in range(1, 3):
        try:
            edit = service.edits().insert(packageName=package_name, body={}).execute()
            edit_id = edit["id"]
            service.edits().tracks().update(
                packageName=package_name,
                editId=edit_id,
                track=target_track,
                body=track_body,
            ).execute()
            committed = service.edits().commit(
                packageName=package_name,
                editId=edit_id,
            ).execute()
            langs = [item["language"] for item in release_notes] or ["none"]
            print(
                f"Promoted {package_name} versionCode={version_code} to track='{target_track}' "
                f"(editId={committed.get('id', edit_id)}, releaseNotes={','.join(langs)})."
            )
            return
        except (HttpError, OSError) as err:
            last_error = err
            if attempt < 2:
                print(
                    f"Attempt {attempt} failed while promoting '{target_track}': {err}. Retrying in 5s...",
                    file=sys.stderr,
                )
                time.sleep(5)

    assert last_error is not None
    raise last_error


if __name__ == "__main__":
    promote_track()
