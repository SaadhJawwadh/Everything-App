#!/usr/bin/env python3
"""Generate 8 vector SVG Google Play Store graphics matched to the real v4.4.x UI.

Uses the repository's bundled Google Sans Flex variable font served over a
local loopback HTTP server to headless Chromium via Playwright, ensuring exact
typography, crisp vectors, and exact opaque 24-bit RGB Play Console PNGs.
"""

from __future__ import annotations

import functools
import http.server
import math
import os
import socketserver
import threading
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Callable
from xml.sax.saxutils import escape

from PIL import Image
from playwright.sync_api import sync_playwright

REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "distribution" / "playstore_assets"
SVG_DIR = OUT_DIR / "svg"
CHROME_PATH = "/usr/bin/google-chrome"
FONT_FAMILY = "Google Sans Flex, Inter, -apple-system, BlinkMacSystemFont, sans-serif"

# Material You Warm Espresso-Amber OLED Dark Tokens (sampled from real app screenshots)
BG = "#19120C"
BAR = "#211A14"
CARD = "#261E18"
CARD_HIGH = "#2E251E"
BORDER = "#463A31"
BORDER_SUBTLE = "#382E26"
AMBER = "#F0B87E"
AMBER_MID = "#E2A76F"
ON_AMBER = "#2E1904"
CARAMEL = "#6E4414"
CARAMEL_BORDER = "#D9A16B"
TAB_ACTIVE = "#5A4028"
FIN_HERO = "#231E0E"
FIN_HERO_BORDER = "#4E4826"
SET_HERO = "#291B0C"
SET_HERO_BORDER = "#6E4E2E"
GREEN = "#64D97B"
GREEN_BG = "#21381F"
GREEN_BORDER = "#3B6336"
CORAL = "#F3A79C"
PEACH = "#F4B09A"
TEXT = "#F5EBE3"
TEXT_SUB = "#C4B5A9"
TEXT_MUTED = "#98897E"

# Cycle phase colors (from AppSemanticColors.dark)
PHASE_MENSTRUAL = "#EF9A9A"
PHASE_FOLLICULAR = "#90CAF9"
PHASE_OVULATORY = "#FFCC80"
PHASE_LUTEAL = "#CE93D8"


def e(text: object) -> str:
    return escape(str(text), {'"': "&quot;", "'": "&apos;"})


def txt(
    x: float,
    y: float,
    content: object,
    *,
    size: float = 20,
    weight: int = 400,
    fill: str = TEXT,
    anchor: str = "start",
    opacity: float | None = None,
    ls: float | None = None,
    tabular: bool = False,
    italic: bool = False,
) -> str:
    attrs = [
        f'x="{x}"',
        f'y="{y}"',
        f'font-family="{FONT_FAMILY}"',
        f'font-size="{size}"',
        f'font-weight="{weight}"',
        f'fill="{fill}"',
        f'text-anchor="{anchor}"',
    ]
    if opacity is not None:
        attrs.append(f'opacity="{opacity}"')
    if ls is not None:
        attrs.append(f'letter-spacing="{ls}"')
    if italic:
        attrs.append('font-style="italic"')
    if tabular:
        attrs.append('style="font-variant-numeric: tabular-nums;"')
    return f'<text {" ".join(attrs)}>{e(content)}</text>'


def pill(
    x: float,
    y: float,
    w: float,
    h: float,
    label: str,
    *,
    bg: str = CARD_HIGH,
    fg: str = TEXT,
    border: str | None = None,
    stroke_w: float = 1.0,
    size: float = 14,
    weight: int = 600,
    icon_svg: str = "",
    icon_x_offset: float = 14,
    text_x_offset: float | None = None,
    opacity: float = 1.0,
    ls: float | None = None,
) -> str:
    r = h / 2
    stroke_attr = f' stroke="{border}" stroke-width="{stroke_w}"' if border else ""
    op_attr = f' opacity="{opacity}"' if opacity != 1.0 else ""
    if icon_svg:
        tx = x + (text_x_offset if text_x_offset is not None else icon_x_offset + 22)
        anchor = "start"
    else:
        tx = x + w / 2
        anchor = "middle"
    ty = y + h / 2 + size * 0.35
    return (
        f'<g{op_attr}>'
        f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{bg}"{stroke_attr}/>'
        f'{icon_svg}'
        f'{txt(tx, ty, label, size=size, weight=weight, fill=fg, anchor=anchor, ls=ls)}'
        f'</g>'
    )


def connected_rect_path(
    x: float, y: float, w: float, h: float, r_top: float, r_bottom: float
) -> str:
    rt = min(r_top, w / 2, h / 2)
    rb = min(r_bottom, w / 2, h / 2)
    return (
        f"M {x + rt:.2f} {y:.2f} "
        f"H {x + w - rt:.2f} "
        f"A {rt:.2f} {rt:.2f} 0 0 1 {x + w:.2f} {y + rt:.2f} "
        f"V {y + h - rb:.2f} "
        f"A {rb:.2f} {rb:.2f} 0 0 1 {x + w - rb:.2f} {y + h:.2f} "
        f"H {x + rb:.2f} "
        f"A {rb:.2f} {rb:.2f} 0 0 1 {x:.2f} {y + h - rb:.2f} "
        f"V {y + rt:.2f} "
        f"A {rt:.2f} {rt:.2f} 0 0 1 {x + rt:.2f} {y:.2f} Z"
    )


def smooth_curve_path(points: list[tuple[float, float]], tension: float = 0.25) -> str:
    if len(points) < 2:
        return ""
    d = [f"M {points[0][0]:.2f} {points[0][1]:.2f}"]
    for i in range(len(points) - 1):
        p0 = points[i - 1] if i > 0 else points[i]
        p1 = points[i]
        p2 = points[i + 1]
        p3 = points[i + 2] if i + 2 < len(points) else points[i + 1]
        c1x = p1[0] + (p2[0] - p0[0]) * tension
        c1y = p1[1] + (p2[1] - p0[1]) * tension
        c2x = p2[0] - (p3[0] - p1[0]) * tension
        c2y = p2[1] - (p3[1] - p1[1]) * tension
        d.append(
            f"C {c1x:.2f} {c1y:.2f}, {c2x:.2f} {c2y:.2f}, {p2[0]:.2f} {p2[1]:.2f}"
        )
    return " ".join(d)


def polar(cx: float, cy: float, r: float, deg: float) -> tuple[float, float]:
    rad = math.radians(deg)
    return cx + r * math.cos(rad), cy + r * math.sin(rad)


def donut_arc_path(
    cx: float, cy: float, r_out: float, r_in: float, start_deg: float, end_deg: float
) -> str:
    x1, y1 = polar(cx, cy, r_out, start_deg)
    x2, y2 = polar(cx, cy, r_out, end_deg)
    x3, y3 = polar(cx, cy, r_in, end_deg)
    x4, y4 = polar(cx, cy, r_in, start_deg)
    large = 1 if (end_deg - start_deg) > 180 else 0
    return (
        f"M {x1:.2f} {y1:.2f} "
        f"A {r_out:.2f} {r_out:.2f} 0 {large} 1 {x2:.2f} {y2:.2f} "
        f"L {x3:.2f} {y3:.2f} "
        f"A {r_in:.2f} {r_in:.2f} 0 {large} 0 {x4:.2f} {y4:.2f} Z"
    )


def ring_arc_stroke(
    cx: float, cy: float, r: float, start_deg: float, end_deg: float
) -> str:
    x1, y1 = polar(cx, cy, r, start_deg)
    x2, y2 = polar(cx, cy, r, end_deg)
    large = 1 if (end_deg - start_deg) > 180 else 0
    return f"M {x1:.2f} {y1:.2f} A {r:.2f} {r:.2f} 0 {large} 1 {x2:.2f} {y2:.2f}"


# ---------------------------------------------------------------------------
# Geometric 24x24 vector icon library (zero raw Unicode emojis)
# ---------------------------------------------------------------------------
ICON_PATHS = {
    "shield_check": (
        '<path d="M12 2L4 5.5v6c0 5 3.4 9.5 8 10.5 4.6-1 8-5.5 8-10.5v-6L12 2z" '
        'fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<path d="M8.5 12.2l2.3 2.3 4.7-5" fill="none" stroke="{c}" '
        'stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "shield_filled": (
        '<path d="M12 2L4 5.5v6c0 5 3.4 9.5 8 10.5 4.6-1 8-5.5 8-10.5v-6L12 2z" fill="{c}"/>'
        '<path d="M8.5 12.2l2.3 2.3 4.7-5" fill="none" stroke="#2E1904" '
        'stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "lock": (
        '<rect x="5" y="11" width="14" height="10" rx="2.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<path d="M8 11V7.5a4 4 0 0 1 8 0V11" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<circle cx="12" cy="16" r="1.4" fill="{c}"/>'
    ),
    "lock_filled": (
        '<path d="M8 11V7.5a4 4 0 0 1 8 0V11" fill="none" stroke="{c}" stroke-width="2.2" stroke-linecap="round"/>'
        '<rect x="5" y="10.5" width="14" height="10.5" rx="2.5" fill="{c}"/>'
    ),
    "wifi": (
        '<path d="M2.5 9a13.5 13.5 0 0 1 19 0" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<path d="M6 12.8a9 9 0 0 1 12 0" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<path d="M9.5 16.5a4.5 4.5 0 0 1 5 0" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<circle cx="12" cy="19.6" r="1.4" fill="{c}"/>'
    ),
    "cloud_off": (
        '<path d="M6.8 18H17a4 4 0 0 0 1.4-7.7A5.5 5.5 0 0 0 8.5 8.1" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M4.3 12.3A3.5 3.5 0 0 0 6.8 18" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="3" y1="3" x2="21" y2="21" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "cloud_check": (
        '<path d="M6.5 18h11a3.8 3.8 0 0 0 .9-7.5A5.5 5.5 0 0 0 7.7 8.9a3.5 3.5 0 0 0-1.2 9.1z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<path d="M9.5 13.8l1.9 1.9 3.6-3.7" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "search": (
        '<circle cx="11" cy="11" r="6.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="16" y1="16" x2="20.5" y2="20.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "sort": (
        '<line x1="4" y1="6.5" x2="20" y2="6.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="4" y1="12" x2="15" y2="12" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="4" y1="17.5" x2="10" y2="17.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "sync": (
        '<path d="M4 12a8 8 0 0 1 13.7-5.6L20 8.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M20 4v4.5h-4.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M20 12a8 8 0 0 1-13.7 5.6L4 15.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M4 20v-4.5h4.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "calendar": (
        '<rect x="3.5" y="5" width="17" height="15.5" rx="2.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="3.5" y1="10" x2="20.5" y2="10" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="8" y1="3" x2="8" y2="6.8" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="16" y1="3" x2="16" y2="6.8" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "settings": (
        '<circle cx="12" cy="12" r="3" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<path d="M19.4 15a1.6 1.6 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.6 1.6 0 0 0-1.8-.3 1.6 1.6 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.6 1.6 0 0 0-1-1.5 1.6 1.6 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.6 1.6 0 0 0 .3-1.8 1.6 1.6 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.6 1.6 0 0 0 1.5-1 1.6 1.6 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.6 1.6 0 0 0 1.8.3h.1a1.6 1.6 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.6 1.6 0 0 0 1 1.5 1.6 1.6 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.6 1.6 0 0 0-.3 1.8v.1a1.6 1.6 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.6 1.6 0 0 0-1.5 1z" '
        'fill="none" stroke="{c}" stroke-width="1.8" stroke-linejoin="round"/>'
    ),
    "grid": (
        '<rect x="4" y="4" width="6.2" height="6.2" rx="1.4" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<rect x="13.8" y="4" width="6.2" height="6.2" rx="1.4" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<rect x="4" y="13.8" width="6.2" height="6.2" rx="1.4" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<rect x="13.8" y="13.8" width="6.2" height="6.2" rx="1.4" fill="none" stroke="{c}" stroke-width="{sw}"/>'
    ),
    "folder": (
        '<path d="M3 7a2 2 0 0 1 2-2h4.2l2 2H19a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7z" '
        'fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
    ),
    "folder_filled": (
        '<path d="M3 7a2 2 0 0 1 2-2h4.2l2 2H19a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7z" fill="{c}"/>'
    ),
    "chevron_down": (
        '<path d="M6.5 9.5L12 15l5.5-5.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "chevron_right": (
        '<path d="M9.5 6.5L15 12l-5.5 5.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "more_vert": (
        '<circle cx="12" cy="5.5" r="1.7" fill="{c}"/>'
        '<circle cx="12" cy="12" r="1.7" fill="{c}"/>'
        '<circle cx="12" cy="18.5" r="1.7" fill="{c}"/>'
    ),
    "plus": (
        '<line x1="12" y1="5" x2="12" y2="19" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="5" y1="12" x2="19" y2="12" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "check": (
        '<path d="M5 12.5l4.5 4.5L19 7.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "close": (
        '<line x1="6.5" y1="6.5" x2="17.5" y2="17.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="17.5" y1="6.5" x2="6.5" y2="17.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "swap": (
        '<path d="M6 9h12l-3.5-3.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M18 15H6l3.5 3.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "notes": (
        '<rect x="5" y="3.5" width="14" height="17" rx="2.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="8.5" y1="8.5" x2="15.5" y2="8.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="8.5" y1="12.5" x2="15.5" y2="12.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="8.5" y1="16.5" x2="12.5" y2="16.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "edit_note": (
        '<line x1="4" y1="7" x2="14" y2="7" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="4" y1="12" x2="12" y2="12" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="4" y1="17" x2="9" y2="17" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<path d="M12.5 18.5l6.5-6.5 2 2-6.5 6.5-2.5.5.5-2.5z" fill="none" stroke="{c}" stroke-width="1.8" stroke-linejoin="round"/>'
    ),
    "wallet": (
        '<rect x="3" y="6" width="18" height="13" rx="2.8" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<circle cx="16.5" cy="12.5" r="1.5" fill="{c}"/>'
        '<path d="M6 6l8-2.5V6" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "bank": (
        '<path d="M3 10l9-6 9 6H3z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<line x1="6" y1="10" x2="6" y2="17" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="12" y1="10" x2="12" y2="17" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="18" y1="10" x2="18" y2="17" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="3" y1="19" x2="21" y2="19" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "sms": (
        '<path d="M4 5.5A2 2 0 0 1 6 3.5h12a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H9l-5 4v-16z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<line x1="8" y1="8.5" x2="16" y2="8.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="8" y1="12.5" x2="13" y2="12.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "sms_rule": (
        '<path d="M4 5.5A2 2 0 0 1 6 3.5h11a2 2 0 0 1 2 2v8.5a2 2 0 0 1-2 2H9l-5 4v-14.5z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<circle cx="17.5" cy="6.5" r="2.5" fill="{c}"/>'
    ),
    "currency_sync": (
        '<path d="M4 12a8 8 0 0 1 13.7-5.6L19.5 8" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<path d="M20 12a8 8 0 0 1-13.7 5.6L4.5 16" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<path d="M12 7.5v9M14.2 9.5c0-1-.9-1.6-2.2-1.6s-2.2.6-2.2 1.6.9 1.4 2.2 1.7 2.2.7 2.2 1.7-.9 1.6-2.2 1.6-2.2-.6-2.2-1.6" fill="none" stroke="{c}" stroke-width="1.8" stroke-linecap="round"/>'
    ),
    "donut": (
        '<path d="M12 3.5a8.5 8.5 0 1 1-7.8 5.2" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<circle cx="12" cy="12" r="3.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
    ),
    "category_shapes": (
        '<polygon points="12,3.5 16.5,11 7.5,11" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<rect x="4" y="14" width="6.5" height="6.5" rx="1.2" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<circle cx="16.8" cy="17.2" r="3.4" fill="none" stroke="{c}" stroke-width="{sw}"/>'
    ),
    "piggy": (
        '<path d="M5 12c0-3.5 3-6 7-6s7 2.5 7 6v3.5a2 2 0 0 1-2 2h-1.5v2h-2.5v-2h-2v2H8.5v-2H7a2 2 0 0 1-2-2V12z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<line x1="9" y1="6.5" x2="14.5" y2="6.5" stroke="{c}" stroke-width="1.8" stroke-linecap="round"/>'
        '<circle cx="15" cy="11" r="1.2" fill="{c}"/>'
    ),
    "palette": (
        '<path d="M12 3a9 9 0 1 0 0 18h1.5a2.5 2.5 0 0 0 1.8-4.2 1.8 1.8 0 0 1 1.3-3H18a3 3 0 0 0 3-3A8 8 0 0 0 12 3z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<circle cx="8" cy="11" r="1.3" fill="{c}"/>'
        '<circle cx="10.5" cy="7.5" r="1.3" fill="{c}"/>'
        '<circle cx="14.8" cy="8.2" r="1.3" fill="{c}"/>'
    ),
    "tune": (
        '<line x1="4" y1="7" x2="20" y2="7" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<circle cx="9" cy="7" r="2.2" fill="{c}"/>'
        '<line x1="4" y1="12" x2="20" y2="12" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<circle cx="15" cy="12" r="2.2" fill="{c}"/>'
        '<line x1="4" y1="17" x2="20" y2="17" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<circle cx="10.5" cy="17" r="2.2" fill="{c}"/>'
    ),
    "heart": (
        '<path d="M12 20s-7.5-4.7-7.5-10.2A4.4 4.4 0 0 1 12 6.8a4.4 4.4 0 0 1 7.5 3c0 5.5-7.5 10.2-7.5 10.2z" '
        'fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
    ),
    "sparkle": (
        '<path d="M12 2.5c.8 4.9 4.6 8.7 9.5 9.5-4.9.8-8.7 4.6-9.5 9.5-.8-4.9-4.6-8.7-9.5-9.5 4.9-.8 8.7-4.6 9.5-9.5z" fill="{c}"/>'
    ),
    "sparkle_duo": (
        '<path d="M10 3c.6 3.7 3.3 6.4 7 7-3.7.6-6.4 3.3-7 7-.6-3.7-3.3-6.4-7-7 3.7-.6 6.4-3.3 7-7z" fill="{c}"/>'
        '<path d="M18.2 13.5c.3 1.7 1.6 3 3.3 3.3-1.7.3-3 1.6-3.3 3.3-.3-1.7-1.6-3-3.3-3.3 1.7-.3 3-1.6 3.3-3.3z" fill="{c}"/>'
    ),
    "checklist": (
        '<rect x="4" y="5" width="4.5" height="4.5" rx="1" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="11.5" y1="7.2" x2="20" y2="7.2" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<path d="M4.2 15.8l1.6 1.6 3-3.2" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<line x1="11.5" y1="16.2" x2="20" y2="16.2" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "table": (
        '<rect x="3.5" y="4.5" width="17" height="15" rx="2" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="3.5" y1="9.5" x2="20.5" y2="9.5" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="10" y1="9.5" x2="10" y2="19.5" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="3.5" y1="14.5" x2="20.5" y2="14.5" stroke="{c}" stroke-width="{sw}"/>'
    ),
    "image": (
        '<rect x="3.5" y="4.5" width="17" height="15" rx="2.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<circle cx="9" cy="9.5" r="1.6" fill="{c}"/>'
        '<path d="M4 17l5-4.5 3.5 3.5 3-2.5 4.5 4" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "scan": (
        '<path d="M4 8V5.5A1.5 1.5 0 0 1 5.5 4H8M16 4h2.5A1.5 1.5 0 0 1 20 5.5V8M20 16v2.5a1.5 1.5 0 0 1-1.5 1.5H16M8 20H5.5A1.5 1.5 0 0 1 4 18.5V16" '
        'fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="7" y1="12" x2="17" y2="12" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "back": (
        '<path d="M19 12H5.5M11.5 6L5 12l6.5 6" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "pin": (
        '<path d="M9 4h6l-1 6 3 3H7l3-3-1-6zM12 13v7" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "share": (
        '<circle cx="18" cy="5.5" r="2.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<circle cx="6" cy="12" r="2.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<circle cx="18" cy="18.5" r="2.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="8.2" y1="10.8" x2="15.8" y2="6.7" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="8.2" y1="13.2" x2="15.8" y2="17.3" stroke="{c}" stroke-width="{sw}"/>'
    ),
    "cart": (
        '<path d="M3 4h2.5l2.2 10.5h10.2l2-7.5H7.2" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<circle cx="9.5" cy="18.8" r="1.4" fill="{c}"/>'
        '<circle cx="16.8" cy="18.8" r="1.4" fill="{c}"/>'
    ),
    "utensils": (
        '<path d="M6 3v7a2.5 2.5 0 0 0 5 0V3M8.5 3v18M17 3v18M17 3c2 2 2 5 2 8h-2" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "coffee": (
        '<path d="M5 9h11v5.5a4.5 4.5 0 0 1-4.5 4.5h-2A4.5 4.5 0 0 1 5 14.5V9z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<path d="M16 10.5h2a2.2 2.2 0 0 1 0 4.4h-2" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<path d="M8.5 5.8c0-1 .8-1.4.8-2.3M12 5.8c0-1 .8-1.4.8-2.3" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "music": (
        '<rect x="4" y="5" width="16" height="14" rx="2.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<polygon points="10,9 15.5,12 10,15" fill="{c}"/>'
    ),
    "bus": (
        '<rect x="5" y="3.5" width="14" height="14" rx="2.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="5" y1="11.5" x2="19" y2="11.5" stroke="{c}" stroke-width="{sw}"/>'
        '<circle cx="8.5" cy="14.6" r="1.1" fill="{c}"/>'
        '<circle cx="15.5" cy="14.6" r="1.1" fill="{c}"/>'
        '<line x1="7.5" y1="17.5" x2="6.5" y2="20.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="16.5" y1="17.5" x2="17.5" y2="20.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "trend_up": (
        '<path d="M3.5 16.5l5.5-5.5 3.8 3.8L20 7.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M15 7.5h5v5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "receipt": (
        '<path d="M5.5 3.5h13v17l-2.2-1.5-2.1 1.5-2.2-1.5-2.2 1.5-2.1-1.5-2.2 1.5v-17z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<line x1="9" y1="8.5" x2="15" y2="8.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<line x1="9" y1="12.5" x2="15" y2="12.5" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "pie": (
        '<path d="M12 3a9 9 0 1 0 9 9h-9V3z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<path d="M15 3.5A9 9 0 0 1 20.5 9H15V3.5z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
    ),
    "home": (
        '<path d="M3.5 11L12 3.8l8.5 7.2" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M6 10v9.5h12V10" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
    ),
    "bell": (
        '<path d="M18 9.5a6 6 0 1 0-12 0c0 5.5-2.5 7-2.5 7h17s-2.5-1.5-2.5-7z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<path d="M10 19.5a2 2 0 0 0 4 0" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "backup": (
        '<path d="M6.5 17.5h11a3.8 3.8 0 0 0 .9-7.5A5.5 5.5 0 0 0 7.7 8.4a3.5 3.5 0 0 0-1.2 9.1z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round"/>'
        '<path d="M12 10.5v5.5M9.5 13.5l2.5 2.5 2.5-2.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "globe": (
        '<circle cx="12" cy="12" r="8.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<ellipse cx="12" cy="12" rx="3.8" ry="8.5" fill="none" stroke="{c}" stroke-width="{sw}"/>'
        '<line x1="3.8" y1="9" x2="20.2" y2="9" stroke="{c}" stroke-width="1.6"/>'
        '<line x1="3.8" y1="15" x2="20.2" y2="15" stroke="{c}" stroke-width="1.6"/>'
    ),
    "infinity": (
        '<path d="M7.5 15.5a3.5 3.5 0 1 1 0-7c2.4 0 3.7 3.5 4.5 3.5s2.1-3.5 4.5-3.5a3.5 3.5 0 1 1 0 7c-2.4 0-3.7-3.5-4.5-3.5s-2.1 3.5-4.5 3.5z" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "arrow_sw": (
        '<line x1="17" y1="7" x2="7" y2="17" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<path d="M7 10.5V17h6.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "arrow_ne": (
        '<line x1="7" y1="17" x2="17" y2="7" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<path d="M10.5 7H17v6.5" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "repeat": (
        '<path d="M17 4l3 3-3 3" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M4 11V9a2 2 0 0 1 2-2h14" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
        '<path d="M7 20l-3-3 3-3" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M20 13v2a2 2 0 0 1-2 2H4" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round"/>'
    ),
    "layers": (
        '<rect x="6" y="4" width="12" height="16" rx="2" fill="none" stroke="{c}" stroke-width="{sw}" transform="rotate(-8 12 12)"/>'
        '<rect x="8" y="5" width="11" height="15" rx="2" fill="{c}" fill-opacity="0.18" stroke="{c}" stroke-width="1.6" transform="rotate(8 13.5 12.5)"/>'
    ),
}


def icon(name: str, x: float, y: float, size: float = 22, color: str = TEXT, sw: float = 2.0) -> str:
    s = size / 24.0
    body = ICON_PATHS[name].format(c=color, sw=sw)
    return f'<g transform="translate({x:.2f},{y:.2f}) scale({s:.4f})">{body}</g>'


def m3_switch(x: float, y: float, on: bool = True) -> str:
    """Exact M3 Expressive toggle switch matched to user screenshots (check/close inside thumb)."""
    if on:
        return (
            f'<g>'
            f'<rect x="{x}" y="{y}" width="68" height="38" rx="19" fill="#6E543B"/>'
            f'<circle cx="{x + 49}" cy="{y + 19}" r="14" fill="{AMBER}"/>'
            f'{icon("check", x + 40, y + 10, size=18, color=ON_AMBER, sw=2.8)}'
            f'</g>'
        )
    return (
        f'<g>'
        f'<rect x="{x}" y="{y}" width="68" height="38" rx="19" fill="#2A221B" stroke="#7A6C61" stroke-width="2"/>'
        f'<circle cx="{x + 19}" cy="{y + 19}" r="14" fill="#9A8B80"/>'
        f'{icon("close", x + 10.5, y + 10.5, size=17, color="#2A221B", sw=2.6)}'
        f'</g>'
    )


def section_header(x: float, y: float, ic: str, label: str, *, badge_bg: str = "#33271E", fg: str = AMBER) -> str:
    """M3 section header with small rounded squircle icon badge matching real app."""
    return (
        f'<rect x="{x}" y="{y - 22}" width="32" height="32" rx="10" fill="{badge_bg}"/>'
        f'{icon(ic, x + 7, y - 15, size=18, color=fg, sw=2.1)}'
        f'{txt(x + 44, y + 1, label, size=19.5, weight=700, fill=fg)}'
    )


def app_icon_mark(x: float, y: float, size: float, grad_id: str) -> str:
    """Crisp vector recreation of assets/app_icon.png (violet E + pen nib + chart arrow)."""
    s = size / 100.0
    return f'''
    <g transform="translate({x:.2f},{y:.2f}) scale({s:.4f})">
      <defs>
        <linearGradient id="{grad_id}_a" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0%" stop-color="#D06EFF"/>
          <stop offset="52%" stop-color="#9055FF"/>
          <stop offset="100%" stop-color="#5B5CE6"/>
        </linearGradient>
        <linearGradient id="{grad_id}_b" x1="0" y1="1" x2="1" y2="0">
          <stop offset="0%" stop-color="#6F56F8"/>
          <stop offset="100%" stop-color="#D67BFF"/>
        </linearGradient>
      </defs>
      <rect x="0" y="0" width="100" height="100" rx="26" fill="#18171F" stroke="#FFFFFF" stroke-opacity="0.16" stroke-width="2"/>
      <path d="M72 24 H44 C31 24 23 32 23 43 C23 47.5 25 50 28 50 C25 50 23 52.5 23 57 C23 68 31 76 44 76 H72"
            fill="none" stroke="url(#{grad_id}_a)" stroke-width="7.2" stroke-linecap="round" stroke-linejoin="round"/>
      <path d="M40 28 C33 34 31 44 37 50 C31 56 33 66 40 72"
            fill="none" stroke="#5349C9" stroke-width="4" stroke-linecap="round" opacity="0.65"/>
      <path d="M28 50 L49 41 L67 50 L49 59 Z" fill="url(#{grad_id}_a)"/>
      <circle cx="48.5" cy="50" r="3.1" fill="#18171F"/>
      <line x1="51.6" y1="50" x2="66" y2="50" stroke="#18171F" stroke-width="2.1" stroke-linecap="round"/>
      <path d="M35 79 L49 62 L57 69 L72 52" fill="none" stroke="url(#{grad_id}_b)" stroke-width="5.2" stroke-linecap="round" stroke-linejoin="round"/>
      <polygon points="75,48.5 64.5,51.2 72.2,59" fill="#C973FF"/>
    </g>
    '''


def common_defs(shadow_id: str = "sh") -> str:
    return f'''
    <filter id="{shadow_id}_soft" x="-20%" y="-20%" width="140%" height="145%">
      <feDropShadow dx="0" dy="14" stdDeviation="20" flood-color="#000000" flood-opacity="0.38"/>
    </filter>
    <filter id="{shadow_id}_phone" x="-15%" y="-10%" width="130%" height="125%">
      <feDropShadow dx="0" dy="26" stdDeviation="34" flood-color="#070402" flood-opacity="0.56"/>
    </filter>
    <filter id="{shadow_id}_card" x="-15%" y="-15%" width="130%" height="135%">
      <feDropShadow dx="0" dy="6" stdDeviation="10" flood-color="#000000" flood-opacity="0.22"/>
    </filter>
    <filter id="{shadow_id}_fab" x="-30%" y="-30%" width="160%" height="170%">
      <feDropShadow dx="0" dy="8" stdDeviation="14" flood-color="#000000" flood-opacity="0.46"/>
    </filter>
    '''


def phone_shell(
    clip_id: str,
    screen_bg: str,
    content: str,
    *,
    time_str: str = "9:41",
    bezel_color: str = "#1C1714",
    rim_color: str = "#524337",
    phone_x: float = 130,
    phone_y: float = 408,
    phone_w: float = 820,
    phone_h: float = 1560,
) -> str:
    sx, sy, sw, sh = phone_x + 20, phone_y + 20, phone_w - 40, phone_h - 40
    sc = TEXT
    cx_cam = phone_x + phone_w / 2
    status_y = sy + 38
    return f'''
    <g>
      <defs>
        <clipPath id="{clip_id}">
          <rect x="{sx}" y="{sy}" width="{sw}" height="{sh}" rx="48"/>
        </clipPath>
      </defs>
      <rect x="{phone_x + phone_w - 2}" y="{phone_y + 250}" width="6" height="92" rx="3" fill="{rim_color}" opacity="0.8"/>
      <rect x="{phone_x + phone_w - 2}" y="{phone_y + 370}" width="6" height="148" rx="3" fill="{rim_color}" opacity="0.8"/>
      <rect x="{phone_x}" y="{phone_y}" width="{phone_w}" height="{phone_h}" rx="64"
            fill="{bezel_color}" stroke="{rim_color}" stroke-width="2.5" filter="url(#sh_phone)"/>
      <rect x="{sx}" y="{sy}" width="{sw}" height="{sh}" rx="48" fill="{screen_bg}"/>
      <g clip-path="url(#{clip_id})">
        {content}
        {txt(sx + 48, status_y, time_str, size=18, weight=600, fill=sc, tabular=True)}
        <circle cx="{cx_cam}" cy="{sy + 31}" r="12" fill="#0B0806" stroke="#302720" stroke-width="1.5"/>
        <circle cx="{cx_cam - 2}" cy="{sy + 29}" r="3.2" fill="#4A3E36" opacity="0.7"/>
        <g transform="translate({sx + sw - 122},{sy + 22})">
          <rect x="0" y="12" width="4" height="7" rx="1.2" fill="{sc}"/>
          <rect x="6" y="9" width="4" height="10" rx="1.2" fill="{sc}"/>
          <rect x="12" y="5" width="4" height="14" rx="1.2" fill="{sc}"/>
          <rect x="18" y="2" width="4" height="17" rx="1.2" fill="{sc}" opacity="0.35"/>
          <path d="M31 7.5a12 12 0 0 1 16 0" fill="none" stroke="{sc}" stroke-width="2.2" stroke-linecap="round"/>
          <path d="M34 11.2a7.5 7.5 0 0 1 10 0" fill="none" stroke="{sc}" stroke-width="2.2" stroke-linecap="round"/>
          <circle cx="39" cy="15.8" r="2" fill="{sc}"/>
          <rect x="56" y="4" width="26" height="14" rx="3.5" fill="none" stroke="{sc}" stroke-width="1.8" opacity="0.75"/>
          <rect x="59" y="7" width="18" height="8" rx="1.8" fill="{sc}"/>
          <rect x="83" y="8" width="2.5" height="6" rx="1" fill="{sc}" opacity="0.75"/>
        </g>
        <rect x="{cx_cam - 84}" y="1892" width="168" height="6" rx="3" fill="{TEXT}" opacity="0.38"/>
      </g>
      <rect x="{sx}" y="{sy}" width="{sw}" height="{sh}" rx="48" fill="none" stroke="#FFFFFF" stroke-opacity="0.09" stroke-width="1.5"/>
    </g>
    '''


def bottom_nav_bar(active: str) -> str:
    """Borderless M3 Expressive 3-tab bottom navigation bar in Warm Espresso."""
    tabs = [
        ("notes", "Notes", "notes", 280),
        ("finances", "Finances", "wallet", 540),
        ("health", "Health", "heart", 800),
    ]
    items = []
    for key, label, ic, cx in tabs:
        is_act = key == active
        if is_act:
            items.append(f'<rect x="{cx - 56}" y="1792" width="112" height="44" rx="22" fill="{TAB_ACTIVE}"/>')
            items.append(icon(ic, cx - 15, 1799, size=30, color="#FBE2C8", sw=2.1))
            items.append(txt(cx, 1860, label, size=17, weight=600, fill=TEXT, anchor="middle"))
        else:
            items.append(icon(ic, cx - 15, 1799, size=30, color=TEXT_MUTED, sw=1.9))
            items.append(txt(cx, 1860, label, size=17, weight=500, fill=TEXT_MUTED, anchor="middle"))
    return f'<rect x="150" y="1774" width="780" height="174" fill="{BAR}"/>' + "".join(items)


def header_eyebrow(label: str, *, bg: str, fg: str, border: str, cx: float = 540, y: float = 82) -> str:
    w = max(220, len(label) * 14.5 + 52)
    return pill(cx - w / 2, y, w, 46, label, bg=bg, fg=fg, border=border, stroke_w=1.3, size=17, weight=700, ls=1.8)


def svg_wrap(w: int, h: int, body: str) -> str:
    return (
        f'<?xml version="1.0" encoding="UTF-8"?>\n'
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n'
        f'{body}\n'
        f'</svg>\n'
    )


# ---------------------------------------------------------------------------
# 00: Feature Graphic Banner (1024 x 500) — Warm Espresso-Amber Bento
# ---------------------------------------------------------------------------
def build_feature_graphic() -> str:
    spark_pts = [(574, 344), (636, 330), (698, 338), (760, 314), (822, 322), (884, 300), (944, 294)]
    spark_d = smooth_curve_path(spark_pts)
    area_d = f"{spark_d} L 944 358 L 574 358 Z"
    grid_lines = []
    for gx in range(0, 1025, 64):
        grid_lines.append(f'<line x1="{gx}" y1="0" x2="{gx}" y2="500" stroke="#F0B87E" stroke-opacity="0.032" stroke-width="1"/>')
    for gy in range(0, 501, 64):
        grid_lines.append(f'<line x1="0" y1="{gy}" x2="1024" y2="{gy}" stroke="#F0B87E" stroke-opacity="0.032" stroke-width="1"/>')

    body = f'''
    <defs>
      {common_defs()}
      <linearGradient id="fg_bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#120D09"/>
        <stop offset="52%" stop-color="#1C150F"/>
        <stop offset="100%" stop-color="#271B10"/>
      </linearGradient>
      <radialGradient id="fg_glow1" cx="76%" cy="46%" r="48%">
        <stop offset="0%" stop-color="#E2A76F" stop-opacity="0.28"/>
        <stop offset="100%" stop-color="#E2A76F" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="fg_glow2" cx="18%" cy="88%" r="42%">
        <stop offset="0%" stop-color="#64D97B" stop-opacity="0.14"/>
        <stop offset="100%" stop-color="#64D97B" stop-opacity="0"/>
      </radialGradient>
      <linearGradient id="fg_spark" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0%" stop-color="#64D97B" stop-opacity="0.30"/>
        <stop offset="100%" stop-color="#64D97B" stop-opacity="0.0"/>
      </linearGradient>
      <linearGradient id="fg_gold_pill" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#A87439"/>
        <stop offset="100%" stop-color="#69431A"/>
      </linearGradient>
    </defs>

    <rect width="1024" height="500" fill="url(#fg_bg)"/>
    <rect width="1024" height="500" fill="url(#fg_glow1)"/>
    <rect width="1024" height="500" fill="url(#fg_glow2)"/>
    {"".join(grid_lines)}

    <!-- LEFT COLUMN -->
    {app_icon_mark(52, 72, 58, "fg_icon")}
    {txt(124, 110, "Everything App", size=26, weight=700, fill=TEXT, ls=-0.4)}

    {txt(52, 214, "Notes, Finances", size=49, weight=700, fill="#FFFFFF", ls=-1.2)}
    {txt(52, 270, "& Health — All Offline.", size=42, weight=700, fill=AMBER, ls=-0.9)}
    {txt(52, 322, "Encrypted on your device. Zero cloud accounts.", size=18.5, weight=400, fill=TEXT_SUB)}

    {pill(52, 366, 134, 38, "100% Offline", bg=GREEN_BG, fg="#9CF0AC", border=GREEN, stroke_w=1.0, size=13.5, weight=600, icon_svg=icon("cloud_off", 64, 376, size=17, color="#9CF0AC", sw=2.1), icon_x_offset=12, text_x_offset=34)}
    {pill(196, 366, 168, 38, "AES-256 Encrypted", bg="#332314", fg="#FAD7B2", border=AMBER_MID, stroke_w=1.0, size=13.5, weight=600, icon_svg=icon("lock", 208, 376, size=17, color=AMBER, sw=2.1), icon_x_offset=12, text_x_offset=33)}
    {pill(374, 366, 140, 38, "Wi-Fi P2P Sync", bg="#261F18", fg="#F3DCC3", border="#9D7D60", stroke_w=1.0, size=13.5, weight=600, icon_svg=icon("wifi", 386, 376, size=17, color=AMBER, sw=2.1), icon_x_offset=12, text_x_offset=34)}

    <!-- RIGHT COLUMN: Real App Bento Showcase -->
    <!-- Top-left: Real Shopping List card -->
    <g filter="url(#sh_soft)">
      <rect x="546" y="42" width="234" height="106" rx="20" fill="#2E2221" stroke="#57423E" stroke-width="1.2"/>
      {txt(566, 71, "Shopping List", size=16.5, weight=700, fill=TEXT)}
      {pill(694, 53, 68, 24, "6/8", bg="#5A3D34", fg="#FFD9CC", size=12, weight=700)}
      <rect x="566" y="84" width="194" height="6" rx="3" fill="#473634"/>
      <rect x="566" y="84" width="146" height="6" rx="3" fill="{PEACH}"/>
      <rect x="566" y="102" width="194" height="16" rx="5" fill="#241B1A"/>
      <rect x="572" y="105" width="10" height="10" rx="3" fill="none" stroke="{TEXT_SUB}" stroke-width="1.4"/>
      {txt(590, 115, "Fresh Ginger", size=11.5, weight=500, fill=TEXT)}
      <rect x="566" y="123" width="194" height="16" rx="5" fill="#241B1A"/>
      <rect x="572" y="126" width="10" height="10" rx="3" fill="none" stroke="{TEXT_SUB}" stroke-width="1.4"/>
      {txt(590, 136, "Biscuits and Snacks", size=11.5, weight=500, fill=TEXT)}
    </g>

    <!-- Top-right: Real Local Vault mini card -->
    <g filter="url(#sh_soft)">
      <rect x="794" y="42" width="178" height="106" rx="20" fill="{SET_HERO}" stroke="{SET_HERO_BORDER}" stroke-width="1.2"/>
      <rect x="812" y="58" width="38" height="38" rx="12" fill="{AMBER}"/>
      {icon("shield_filled", 820, 66, size=22, color=ON_AMBER)}
      {txt(860, 74, "Local Vault", size=14.5, weight=700, fill=TEXT)}
      {txt(860, 92, "App Lock On", size=11.5, weight=500, fill=TEXT_SUB)}
      <rect x="812" y="108" width="142" height="26" rx="13" fill="url(#fg_gold_pill)" stroke="{CARAMEL_BORDER}" stroke-opacity="0.6" stroke-width="0.9"/>
      {icon("sparkle_duo", 824, 113, size=15, color="#FFE3BF")}
      {txt(844, 125.5, "Gemini Nano", size=11.5, weight=700, fill="#FFF1DE")}
    </g>

    <!-- Center hero: Real Finances Net Cash Flow card -->
    <g filter="url(#sh_soft)">
      <rect x="546" y="160" width="426" height="208" rx="24" fill="{FIN_HERO}" stroke="{FIN_HERO_BORDER}" stroke-width="1.4"/>
      {txt(572, 190, "Net cash flow", size=14, weight=500, fill=TEXT_SUB)}
      {pill(850, 171, 98, 26, "SMS Synced", bg=GREEN_BG, fg="#9CF0AC", border=GREEN_BORDER, stroke_w=0.9, size=11.5, weight=600)}
      {txt(572, 231, "+Rs. 92,482.70", size=35, weight=700, fill="#F3E6B8", ls=-0.7, tabular=True)}
      {pill(572, 245, 166, 28, "Daily · Rs. 142k", bg="#302916", fg="#EFE4C4", border="#4E4826", stroke_w=0.9, size=12, weight=600)}
      <circle cx="759" cy="259" r="14" fill="#3D361C" stroke="#5E5630" stroke-width="1"/>
      {icon("swap", 750, 250, size=18, color="#EFE4C4", sw=1.9)}
      {pill(780, 245, 170, 28, "Savings · Rs. 120k", bg="#262F1A", fg="#C9F2CE", border="#415C31", stroke_w=0.9, size=12, weight=600)}
      <path d="{area_d}" fill="url(#fg_spark)"/>
      <path d="{spark_d}" fill="none" stroke="{GREEN}" stroke-width="3" stroke-linecap="round"/>
      <circle cx="944" cy="294" r="5.5" fill="{GREEN}" stroke="{FIN_HERO}" stroke-width="2.5"/>
      <circle cx="822" cy="322" r="3.5" fill="#B6F5C2"/>
      <circle cx="698" cy="338" r="3.5" fill="#B6F5C2"/>
    </g>

    <!-- Bottom row: 2 compact Bento cards -->
    <g filter="url(#sh_soft)">
      <rect x="546" y="382" width="206" height="76" rx="18" fill="{CARD}" stroke="{BORDER}" stroke-width="1.2"/>
      <circle cx="584" cy="420" r="20" fill="#382A1C"/>
      {icon("wifi", 573, 409, size=22, color=AMBER, sw=2.1)}
      {txt(616, 414, "P2P Device Sync", size=14.5, weight=700, fill=TEXT)}
      {txt(616, 434, "Local Wi-Fi · No cloud", size=12, weight=400, fill=TEXT_SUB)}
    </g>
    <g filter="url(#sh_soft)">
      <rect x="766" y="382" width="206" height="76" rx="18" fill="#2A1C24" stroke="#593B4E" stroke-width="1.2"/>
      <circle cx="804" cy="420" r="20" fill="#422638"/>
      {icon("heart", 793, 409, size=22, color=PHASE_MENSTRUAL, sw=2.1)}
      {txt(836, 414, "Private Health", size=14.5, weight=700, fill=TEXT)}
      {txt(836, 434, "Cycle · Mood · Alerts", size=12, weight=400, fill="#D5BCC9")}
    </g>
    '''
    return svg_wrap(1024, 500, body)


# ---------------------------------------------------------------------------
# 01: Notes & Checklists (1:1 match to real Warm Espresso Notes screenshot)
# ---------------------------------------------------------------------------
def build_notes_checklists() -> str:
    screen = f'''
    <!-- Expressive borderless top header -->
    <rect x="150" y="428" width="780" height="162" fill="{BAR}"/>
    {txt(180, 526, "Notes", size=34, weight=700, fill=TEXT, ls=-0.6)}
    <!-- Sub-header interactive folder pill -->
    {pill(180, 540, 178, 36, "Notes · 122", bg="#33261A", fg=AMBER, border="#59422C", stroke_w=1.0, size=14.5, weight=600, icon_svg=icon("folder", 194, 548, size=18, color=AMBER, sw=2.0), icon_x_offset=14, text_x_offset=40)}
    {icon("chevron_down", 326, 549, size=18, color=AMBER, sw=2.2)}

    {icon("search", 666, 526, size=25, color=TEXT, sw=2.0)}
    {icon("sort", 716, 526, size=25, color=TEXT, sw=2.0)}
    {icon("sync", 766, 526, size=25, color=TEXT, sw=2.0)}
    {icon("more_vert", 816, 526, size=25, color=TEXT, sw=2.0)}
    {icon("settings", 866, 526, size=25, color=TEXT, sw=2.0)}

    <!-- Real stadium filter pills -->
    {pill(176, 608, 128, 44, "All · 122", bg="#6B481F", fg="#FFE3BF", border="#E2A76F", stroke_w=1.4, size=15.5, weight=700)}
    {pill(316, 608, 198, 44, "Checklists · 5", bg="#261E18", fg=TEXT_SUB, border="#463A31", stroke_w=1.1, size=15.5, weight=600, icon_svg=icon("checklist", 332, 619, size=20, color=TEXT_SUB, sw=2.0), icon_x_offset=14, text_x_offset=41)}
    {pill(526, 608, 198, 44, "App features · 2", bg="#202E1C", fg="#B6E6A8", border="#4E7342", stroke_w=1.1, size=15.5, weight=600)}
    {pill(736, 608, 146, 44, "Books · 4", bg="#272130", fg="#D5C4EB", border="#4E4266", stroke_w=1.1, size=15.5, weight=600)}

    <!-- LEFT MASONRY COLUMN (x=176, w=354) -->
    <!-- Card 1: Shopping List (real 6/8 Done 75% progress preview!) -->
    <g filter="url(#sh_card)">
      <rect x="176" y="672" width="354" height="332" rx="24" fill="#2E2221" stroke="#4C3A39" stroke-width="1.3"/>
      {txt(200, 714, "Shopping List", size=22.5, weight=700, fill=TEXT, ls=-0.3)}
      {pill(200, 730, 152, 30, "6/8 Done", bg="#5A3D34", fg="#FFD9CC", size=14, weight=700, icon_svg=icon("checklist", 214, 736, size=17, color="#FFD9CC", sw=2.1), icon_x_offset=12, text_x_offset=38)}
      {txt(368, 751, "75%", size=15, weight=700, fill=PEACH, tabular=True)}
      <rect x="200" y="774" width="306" height="8" rx="4" fill="#473634"/>
      <rect x="200" y="774" width="230" height="8" rx="4" fill="{PEACH}"/>

      <!-- Connected task rows -->
      <path d="{connected_rect_path(200, 800, 306, 86, 16, 6)}" fill="#251C1B" stroke="#3D2F2E" stroke-width="1"/>
      <rect x="220" y="831" width="24" height="24" rx="7" fill="none" stroke="{TEXT_SUB}" stroke-width="2.1"/>
      {txt(258, 849, "Fresh Ginger & Garlic", size=17.5, weight=500, fill=TEXT)}

      <path d="{connected_rect_path(200, 890, 306, 92, 6, 16)}" fill="#251C1B" stroke="#3D2F2E" stroke-width="1"/>
      <rect x="220" y="924" width="24" height="24" rx="7" fill="none" stroke="{TEXT_SUB}" stroke-width="2.1"/>
      {txt(258, 932, "Biscuits and", size=17.5, weight=500, fill=TEXT)}
      {txt(258, 956, "Snacks", size=17.5, weight=500, fill=TEXT)}
    </g>

    <!-- Card 2: Weekly Goals (real green completed banner!) -->
    <g filter="url(#sh_card)">
      <rect x="176" y="1022" width="354" height="222" rx="24" fill="#2B2120" stroke="#473837" stroke-width="1.3"/>
      {txt(200, 1064, "Weekly Goals", size=22.5, weight=700, fill=TEXT, ls=-0.3)}
      <rect x="200" y="1084" width="306" height="84" rx="18" fill="{GREEN_BG}" stroke="{GREEN_BORDER}" stroke-width="1.2"/>
      <circle cx="236" cy="1126" r="15" fill="{GREEN}"/>
      {icon("check", 226, 1116, size=20, color="#122B15", sw=3.0)}
      {txt(268, 1119, "All 12 tasks", size=18.5, weight=700, fill=GREEN)}
      {txt(268, 1145, "completed", size=18.5, weight=700, fill=GREEN)}
      {pill(200, 1188, 134, 30, "App features", bg="#263B20", fg="#A7E89A", border="#3F6636", stroke_w=0.9, size=13.5, weight=600)}
      {pill(346, 1188, 88, 30, "To-do", bg="#4A302B", fg="#F5C0B5", border="#6E4740", stroke_w=0.9, size=13.5, weight=600)}
    </g>

    <!-- Card 3: Weekend Trip (completed banner) -->
    <g filter="url(#sh_card)">
      <rect x="176" y="1262" width="354" height="212" rx="24" fill="#2B2120" stroke="#473837" stroke-width="1.3"/>
      {txt(200, 1304, "Weekend Trip", size=22.5, weight=700, fill=TEXT, ls=-0.3)}
      <rect x="200" y="1324" width="306" height="82" rx="18" fill="{GREEN_BG}" stroke="{GREEN_BORDER}" stroke-width="1.2"/>
      <circle cx="236" cy="1365" r="15" fill="{GREEN}"/>
      {icon("check", 226, 1355, size=20, color="#122B15", sw=3.0)}
      {txt(268, 1358, "All 4 tasks", size=18.5, weight=700, fill=GREEN)}
      {txt(268, 1384, "completed", size=18.5, weight=700, fill=GREEN)}
      {pill(200, 1424, 96, 30, "Travel", bg="#332E24", fg="#E6CFAF", border="#574B37", stroke_w=0.9, size=13.5, weight=600)}
    </g>

    <!-- Card 4: Quick Ideas -->
    <g filter="url(#sh_card)">
      <rect x="176" y="1492" width="354" height="196" rx="24" fill="{CARD}" stroke="{BORDER}" stroke-width="1.3"/>
      {txt(200, 1536, "Calm Workspace", size=21.5, weight=700, fill=TEXT, ls=-0.3)}
      {txt(200, 1572, "Design tools that stay fast,", size=16.5, weight=400, fill=TEXT_SUB)}
      {txt(200, 1598, "distraction-free & private", size=16.5, weight=400, fill=TEXT_SUB)}
      {txt(200, 1624, "even without internet.", size=16.5, weight=400, fill=TEXT_SUB)}
      {pill(200, 1644, 86, 28, "Ideas", bg="#33281D", fg=AMBER, border="#59422C", stroke_w=0.9, size=13, weight=600)}
    </g>

    <!-- RIGHT MASONRY COLUMN (x=548, w=354) -->
    <!-- Card 5: Education & Life (cool twilight accent matching screenshot) -->
    <g filter="url(#sh_card)">
      <rect x="548" y="672" width="354" height="304" rx="24" fill="#23202A" stroke="#3F384D" stroke-width="1.3"/>
      {txt(572, 714, "Education and", size=22.5, weight=700, fill=TEXT, ls=-0.3)}
      {txt(572, 744, "significance of life", size=22.5, weight=700, fill=TEXT, ls=-0.3)}
      {txt(572, 782, "In seeking comfort, we often", size=17, weight=400, fill="#C4B9D1")}
      {txt(572, 810, "find a quiet corner where", size=17, weight=400, fill="#C4B9D1")}
      {txt(572, 838, "there is little change — and", size=17, weight=400, fill="#C4B9D1")}
      {txt(572, 866, "real growth begins when we", size=17, weight=400, fill="#C4B9D1")}
      {txt(572, 894, "stay curious and step out...", size=17, weight=400, fill="#C4B9D1")}
      {pill(572, 922, 96, 32, "Books", bg="#4A3866", fg="#E6D8FA", size=14, weight=600)}
    </g>

    <!-- Card 6: Pour-Over Ratios (table embed) -->
    <g filter="url(#sh_card)">
      <rect x="548" y="994" width="354" height="248" rx="24" fill="#23241B" stroke="#3E402F" stroke-width="1.3"/>
      {txt(572, 1036, "Pour-Over Ratios", size=21.5, weight=700, fill=TEXT, ls=-0.3)}
      <rect x="572" y="1056" width="306" height="118" rx="14" fill="#1C1D15" stroke="#3A3C2C" stroke-width="1"/>
      <rect x="572" y="1056" width="306" height="38" rx="14" fill="#2D2F22"/>
      <rect x="572" y="1080" width="306" height="14" fill="#2D2F22"/>
      <line x1="726" y1="1056" x2="726" y2="1174" stroke="#3A3C2C" stroke-width="1"/>
      <line x1="572" y1="1134" x2="878" y2="1134" stroke="#323426" stroke-width="1"/>
      {txt(590, 1081, "Origin", size=14.5, weight=700, fill="#E3DEBD")}
      {txt(744, 1081, "Ratio", size=14.5, weight=700, fill="#E3DEBD")}
      {txt(590, 1120, "Ethiopia", size=15.5, weight=500, fill=TEXT)}
      {txt(744, 1120, "1 : 16", size=15.5, weight=600, fill=AMBER, tabular=True)}
      {txt(590, 1159, "Colombia", size=15.5, weight=500, fill=TEXT)}
      {txt(744, 1159, "1 : 15", size=15.5, weight=600, fill=AMBER, tabular=True)}
      {pill(572, 1192, 92, 30, "Coffee", bg="#3D3D24", fg="#E6E1A8", size=13.5, weight=600)}
    </g>

    <!-- Card 7: Daily Reflections -->
    <g filter="url(#sh_card)">
      <rect x="548" y="1260" width="354" height="224" rx="24" fill="{CARD}" stroke="{BORDER}" stroke-width="1.3"/>
      {txt(572, 1304, "Daily Reflections", size=21.5, weight=700, fill=TEXT, ls=-0.3)}
      <rect x="572" y="1328" width="4" height="74" rx="2" fill="{AMBER}"/>
      {txt(590, 1348, "Focus on what moves", size=17, weight=400, fill=TEXT_SUB, italic=True)}
      {txt(590, 1374, "your day forward — let", size=17, weight=400, fill=TEXT_SUB, italic=True)}
      {txt(590, 1400, "the rest wait calmly.", size=17, weight=400, fill=TEXT_SUB, italic=True)}
      {pill(572, 1430, 102, 30, "Journal", bg="#3D3020", fg="#FAD7B2", size=13.5, weight=600)}
    </g>

    <!-- Card 8: Compact Scanned Receipt OCR card above FAB -->
    <g filter="url(#sh_card)">
      <rect x="548" y="1502" width="354" height="136" rx="24" fill="#1E2823" stroke="#354C40" stroke-width="1.3"/>
      <circle cx="596" cy="1552" r="22" fill="#2A4034"/>
      {icon("scan", 584, 1540, size=24, color=GREEN, sw=2.1)}
      {txt(630, 1548, "Scanned Receipt", size=19, weight=700, fill=TEXT)}
      {txt(630, 1572, "Text extracted offline", size=14.5, weight=500, fill="#A5C9B2")}
      {pill(572, 1594, 126, 28, "Offline OCR", bg=GREEN_BG, fg="#9CF0AC", size=13, weight=600)}
    </g>

    <!-- Real Expressive Split FAB (bottom-right, clear empty space below Card 8!) -->
    <g filter="url(#sh_fab)">
      <rect x="580" y="1668" width="322" height="78" rx="39" fill="{CARAMEL}" stroke="{CARAMEL_BORDER}" stroke-width="1.6"/>
      {icon("plus", 614, 1693, size=28, color="#FFF0DF", sw=2.6)}
      {txt(654, 1715, "New Note", size=22.5, weight=700, fill="#FFF0DF")}
      <line x1="818" y1="1688" x2="818" y2="1726" stroke="#FFE3BF" stroke-opacity="0.34" stroke-width="1.5"/>
      {icon("layers", 841, 1693, size=28, color="#FFF0DF", sw=2.0)}
    </g>

    {bottom_nav_bar("notes")}
    '''

    body = f'''
    <defs>
      {common_defs()}
      <linearGradient id="s1_bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#120D09"/>
        <stop offset="55%" stop-color="#1E160F"/>
        <stop offset="100%" stop-color="#291B11"/>
      </linearGradient>
      <radialGradient id="s1_g1" cx="84%" cy="16%" r="44%">
        <stop offset="0%" stop-color="#E2A76F" stop-opacity="0.26"/>
        <stop offset="100%" stop-color="#E2A76F" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="s1_g2" cx="14%" cy="68%" r="40%">
        <stop offset="0%" stop-color="#64D97B" stop-opacity="0.14"/>
        <stop offset="100%" stop-color="#64D97B" stop-opacity="0"/>
      </radialGradient>
    </defs>

    <rect width="1080" height="1920" fill="url(#s1_bg)"/>
    <rect width="1080" height="1920" fill="url(#s1_g1)"/>
    <rect width="1080" height="1920" fill="url(#s1_g2)"/>

    {header_eyebrow("NOTES & CHECKLISTS", bg="#312214", fg=AMBER, border="#A67649")}
    {txt(540, 214, "Capture Ideas &", size=70, weight=700, fill="#FFFFFF", anchor="middle", ls=-1.8)}
    {txt(540, 290, "Crush Every List", size=70, weight=700, fill=AMBER, anchor="middle", ls=-1.8)}
    {txt(540, 352, "Live checklist progress, color cards & instant folders", size=26.5, weight=400, fill=TEXT_SUB, anchor="middle")}

    {phone_shell("scr1", BG, screen)}
    '''
    return svg_wrap(1080, 1920, body)


# ---------------------------------------------------------------------------
# 02: Smart SMS Ledger (1:1 match to real Warm Espresso Finances screenshot)
# ---------------------------------------------------------------------------
def build_sms_ledger() -> str:
    def tx_row(
        y: float, h: float, rt: float, rb: float, ic: str, ic_bg: str, ic_col: str,
        title: str, sub: str, amt: str, amt_col: str
    ) -> str:
        return (
            f'<path d="{connected_rect_path(176, y, 728, h, rt, rb)}" fill="{CARD}" stroke="{BORDER_SUBTLE}" stroke-width="1"/>'
            f'<circle cx="226" cy="{y + h/2}" r="25" fill="{ic_bg}"/>'
            f'{icon(ic, 214, y + h/2 - 12, size=24, color=ic_col, sw=2.1)}'
            f'{txt(268, y + h/2 - 5, title, size=19.5, weight=600, fill=TEXT)}'
            f'{txt(268, y + h/2 + 21, sub, size=14.5, weight=400, fill=TEXT_MUTED)}'
            f'{txt(880, y + h/2 + 7, amt, size=19.5, weight=700, fill=amt_col, anchor="end", tabular=True)}'
        )

    screen = f'''
    <!-- Expressive borderless top bar -->
    <rect x="150" y="428" width="780" height="162" fill="{BAR}"/>
    {txt(180, 526, "Finances", size=34, weight=700, fill=TEXT, ls=-0.6)}
    {pill(180, 540, 218, 36, "Dec 1 – Dec 30", bg="#33261A", fg=AMBER, border="#59422C", stroke_w=1.0, size=14.5, weight=600, icon_svg=icon("calendar", 194, 548, size=18, color=AMBER, sw=2.0), icon_x_offset=14, text_x_offset=40)}
    {icon("chevron_down", 364, 549, size=18, color=AMBER, sw=2.2)}

    {icon("search", 714, 526, size=25, color=TEXT, sw=2.0)}
    {icon("sms", 764, 526, size=25, color=TEXT, sw=2.0)}
    {icon("more_vert", 814, 526, size=25, color=TEXT, sw=2.0)}
    {icon("settings", 864, 526, size=25, color=TEXT, sw=2.0)}

    <!-- Real Hero Cash Flow Card (#231E0E + olive-gold border + Daily ⇄ Savings) -->
    <g filter="url(#sh_card)">
      <rect x="176" y="604" width="728" height="278" rx="28" fill="{FIN_HERO}" stroke="{FIN_HERO_BORDER}" stroke-width="1.4"/>
      {txt(206, 646, "Dec 1 – Dec 30", size=16.5, weight=500, fill="#C8BFA2")}
      <rect x="706" y="622" width="122" height="34" rx="17" fill="#3B351D" stroke="#59502C" stroke-width="1.0"/>
      {txt(728, 644, "Period", size=14, weight=600, fill="#EFE4C4")}
      {icon("swap", 792, 630.5, size=17, color="#EFE4C4", sw=2.0)}
      {icon("trend_up", 844, 626, size=26, color="#E8DCB8", sw=2.2)}

      {txt(206, 708, "+Rs. 92,482.70", size=44, weight=700, fill="#F5EBC4", ls=-1.0, tabular=True)}
      {txt(206, 736, "Net cash flow", size=15.5, weight=500, fill="#B8AF91")}

      <!-- Centered Income & Expense columns -->
      {icon("arrow_sw", 312, 756, size=17, color=GREEN, sw=2.3)}
      {txt(334, 771, "Income", size=15, weight=500, fill="#CFC6AA")}
      {txt(354, 799, "Rs. 400,923.80", size=19, weight=700, fill=GREEN, anchor="middle", tabular=True)}

      <line x1="540" y1="758" x2="540" y2="804" stroke="#FFFFFF" stroke-opacity="0.10" stroke-width="1"/>

      {icon("arrow_ne", 672, 756, size=17, color="#E8DCB8", sw=2.3)}
      {txt(694, 771, "Expense", size=15, weight=500, fill="#CFC6AA")}
      {txt(716, 799, "Rs. 308,441.10", size=19, weight=700, fill=TEXT, anchor="middle", tabular=True)}

      <!-- Dual Account boxes bridged by centered circular swap button -->
      <rect x="204" y="814" width="302" height="52" rx="16" fill="#1E1A0E" stroke="#423D22" stroke-width="1.1"/>
      {icon("wallet", 304, 822, size=16, color="#C8BFA2", sw=2.0)}
      {txt(328, 835, "Daily", size=13, weight=600, fill="#CFC6AA")}
      {txt(355, 857, "Rs. 142,279.96", size=16, weight=700, fill=TEXT, anchor="middle", tabular=True)}

      <rect x="574" y="814" width="302" height="52" rx="16" fill="#1E1A0E" stroke="#423D22" stroke-width="1.1"/>
      {icon("bank", 666, 822, size=16, color="#C8BFA2", sw=2.0)}
      {txt(690, 835, "Savings", size=13, weight=600, fill="#CFC6AA")}
      {txt(725, 857, "Rs. 120,500.00", size=16, weight=700, fill=TEXT, anchor="middle", tabular=True)}

      <circle cx="540" cy="840" r="24" fill="#3B351E" stroke="#59502C" stroke-width="1.2"/>
      {icon("swap", 528, 828, size=24, color="#F5EBC4", sw=2.1)}
    </g>

    <!-- Exact 3-Tab Segmented Bar -->
    <rect x="176" y="898" width="728" height="54" rx="27" fill="#1D1611" stroke="{BORDER}" stroke-width="1.2"/>
    <path d="{connected_rect_path(180, 902, 238, 46, 23, 23)}" fill="{TAB_ACTIVE}"/>
    {icon("receipt", 242, 914, size=22, color="#FFE3BF", sw=2.0)}
    {txt(272, 932, "Ledger", size=16.5, weight=700, fill="#FFF1DE")}
    <line x1="421" y1="910" x2="421" y2="940" stroke="{BORDER}" stroke-width="1"/>
    {icon("trend_up", 482, 914, size=22, color=TEXT_SUB, sw=2.0)}
    {txt(512, 932, "Insights", size=16.5, weight=500, fill=TEXT_SUB)}
    <line x1="658" y1="910" x2="658" y2="940" stroke="{BORDER}" stroke-width="1"/>
    {icon("pie", 714, 914, size=22, color=TEXT_SUB, sw=2.0)}
    {txt(744, 932, "Split Bills", size=16.5, weight=500, fill=TEXT_SUB)}

    <!-- Exact Filter Row: Trends | All Categories | Daily -->
    {pill(176, 970, 178, 44, "Trends", bg=CARD, fg=TEXT_SUB, border=BORDER, stroke_w=1.1, size=15.5, weight=600, icon_svg=icon("trend_up", 196, 981, size=20, color=TEXT_SUB, sw=2.0), icon_x_offset=16, text_x_offset=46)}
    {icon("chevron_down", 318, 982, size=18, color=TEXT_SUB, sw=2.2)}
    <line x1="370" y1="976" x2="370" y2="1008" stroke="{BORDER}" stroke-width="1.2"/>
    {pill(386, 970, 224, 44, "All Categories", bg="#523E2A", fg="#FFE8CC", border="#9C7A58", stroke_w=1.1, size=15.5, weight=600, icon_svg=icon("infinity", 408, 980, size=22, color="#FFE8CC", sw=2.2), icon_x_offset=16, text_x_offset=48)}
    {pill(624, 970, 148, 44, "Daily", bg=CARD, fg=TEXT_SUB, border=BORDER, stroke_w=1.1, size=15.5, weight=600, icon_svg=icon("wallet", 644, 981, size=20, color=TEXT_SUB, sw=2.0), icon_x_offset=16, text_x_offset=46)}
    {pill(784, 970, 120, 44, "Vault", bg=CARD, fg=TEXT_SUB, border=BORDER, stroke_w=1.1, size=15.5, weight=500)}

    <!-- Grouped Transactions (clean non-truncated merchants!) -->
    {txt(186, 1054, "Yesterday", size=17, weight=600, fill=TEXT_SUB)}
    {txt(896, 1054, "+Rs. 12,150", size=17, weight=700, fill=GREEN, anchor="end", tabular=True)}
    {tx_row(1070, 90, 22, 6, "cart", "#1D3822", GREEN, "Keells Super", "Daily · Groceries · 6:20 PM", "-Rs. 4,850.00", CORAL)}
    {tx_row(1164, 90, 6, 6, "utensils", "#3D2B16", AMBER, "PickMe Food", "Daily · Food & Dining · 1:15 PM", "-Rs. 2,450.00", CORAL)}
    {tx_row(1258, 90, 6, 22, "wallet", "#1B3B28", GREEN, "Client Invoice", "Daily · Income · 9:30 AM", "+Rs. 19,450.00", GREEN)}

    {txt(186, 1390, "Dec 26", size=17, weight=600, fill=TEXT_SUB)}
    {txt(896, 1390, "-Rs. 1,890", size=17, weight=700, fill=CORAL, anchor="end", tabular=True)}
    {tx_row(1406, 90, 22, 22, "music", "#38223C", "#E0A4EB", "Spotify Duo", "Daily · Subscriptions · 11:00 AM", "-Rs. 1,890.00", CORAL)}

    {txt(186, 1534, "Dec 24", size=17, weight=600, fill=TEXT_SUB)}
    {txt(896, 1534, "-Rs. 3,200", size=17, weight=700, fill=CORAL, anchor="end", tabular=True)}
    {tx_row(1550, 90, 22, 22, "coffee", "#38291A", "#F6C88D", "Cinnamon Roasters", "Daily · Coffee · 4:05 PM", "-Rs. 3,200.00", CORAL)}

    <!-- Real Expressive Split FAB (+ New Transaction | shapes icon) -->
    <g filter="url(#sh_fab)">
      <rect x="520" y="1670" width="382" height="78" rx="39" fill="{CARAMEL}" stroke="{CARAMEL_BORDER}" stroke-width="1.6"/>
      {icon("plus", 554, 1695, size=28, color="#FFF0DF", sw=2.6)}
      {txt(594, 1717, "New Transaction", size=22, weight=700, fill="#FFF0DF")}
      <line x1="818" y1="1690" x2="818" y2="1728" stroke="#FFE3BF" stroke-opacity="0.34" stroke-width="1.5"/>
      {icon("category_shapes", 841, 1695, size=28, color="#FFF0DF", sw=2.0)}
    </g>

    {bottom_nav_bar("finances")}
    '''

    body = f'''
    <defs>
      {common_defs()}
      <linearGradient id="s2_bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#110E09"/>
        <stop offset="55%" stop-color="#1E180D"/>
        <stop offset="100%" stop-color="#1A1D12"/>
      </linearGradient>
      <radialGradient id="s2_g1" cx="80%" cy="20%" r="44%">
        <stop offset="0%" stop-color="#E2A76F" stop-opacity="0.22"/>
        <stop offset="100%" stop-color="#E2A76F" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="s2_g2" cx="18%" cy="76%" r="42%">
        <stop offset="0%" stop-color="#64D97B" stop-opacity="0.18"/>
        <stop offset="100%" stop-color="#64D97B" stop-opacity="0"/>
      </radialGradient>
    </defs>

    <rect width="1080" height="1920" fill="url(#s2_bg)"/>
    <rect width="1080" height="1920" fill="url(#s2_g1)"/>
    <rect width="1080" height="1920" fill="url(#s2_g2)"/>

    {header_eyebrow("SMART SMS FINANCES", bg="#1D2E1B", fg="#95EB9F", border=GREEN)}
    {txt(540, 214, "Auto-Track Spending", size=68, weight=700, fill="#FFFFFF", anchor="middle", ls=-1.8)}
    {txt(540, 290, "Right From SMS", size=68, weight=700, fill=GREEN, anchor="middle", ls=-1.8)}
    {txt(540, 352, "Smart catch-up, dual accounts & clean merchant titles", size=26.5, weight=400, fill=TEXT_SUB, anchor="middle")}

    {phone_shell("scr2", BG, screen)}
    '''
    return svg_wrap(1080, 1920, body)


# ---------------------------------------------------------------------------
# 03: Insights, Budgets & Split Bills (Warm Espresso harmonized)
# ---------------------------------------------------------------------------
def build_budgets_splits() -> str:
    cx, cy, r_out, r_in = 342, 818, 122, 82
    segments = [
        ("Food & Dining", 48000, AMBER),
        ("Groceries", 38500, GREEN),
        ("Bills & Housing", 32000, "#E0A4EB"),
        ("Transport", 16000, "#90CAF9"),
        ("Subscriptions", 14000, CORAL),
    ]
    total = sum(v for _, v, _ in segments)
    gap = 3.2
    cur = -90.0
    arc_svgs = []
    legend_svgs = []
    ly = 728
    for name, val, col in segments:
        sweep = (val / total) * 360.0
        arc_svgs.append(
            f'<path d="{donut_arc_path(cx, cy, r_out, r_in, cur + gap/2, cur + sweep - gap/2)}" fill="{col}"/>'
        )
        pct = round(val * 100 / total)
        legend_svgs.append(
            f'<circle cx="524" cy="{ly}" r="7" fill="{col}"/>'
            f'{txt(542, ly + 6, name, size=16.5, weight=500, fill=TEXT)}'
            f'{txt(874, ly + 6, f"{pct}%", size=16.5, weight=700, fill=TEXT, anchor="end", tabular=True)}'
        )
        ly += 44
        cur += sweep

    def budget_row(
        y: float, rt: float, rb: float, ic: str, ic_bg: str, col: str,
        title: str, ratio: str, pct: int, badge_bg: str, badge_fg: str
    ) -> str:
        bar_w = 576
        fill_w = min(bar_w, bar_w * pct / 100.0)
        return (
            f'<path d="{connected_rect_path(176, y, 728, 88, rt, rb)}" fill="{CARD}" stroke="{BORDER_SUBTLE}" stroke-width="1"/>'
            f'<circle cx="222" cy="{y + 44}" r="22" fill="{ic_bg}"/>'
            f'{icon(ic, 210, y + 32, size=24, color=col, sw=2.1)}'
            f'{txt(258, y + 35, title, size=18.5, weight=600, fill=TEXT)}'
            f'{txt(790, y + 35, ratio, size=15.5, weight=500, fill=TEXT_SUB, anchor="end", tabular=True)}'
            f'{pill(806, y + 15, 72, 28, f"{pct}%", bg=badge_bg, fg=badge_fg, size=13.5, weight=700)}'
            f'<rect x="258" y="{y + 56}" width="{bar_w}" height="10" rx="5" fill="#3B3027"/>'
            f'<rect x="258" y="{y + 56}" width="{fill_w:.1f}" height="10" rx="5" fill="{col}"/>'
        )

    screen = f'''
    <rect x="150" y="428" width="780" height="162" fill="{BAR}"/>
    {txt(180, 526, "Finances", size=34, weight=700, fill=TEXT, ls=-0.6)}
    {pill(180, 540, 218, 36, "Dec 1 – Dec 30", bg="#33261A", fg=AMBER, border="#59422C", stroke_w=1.0, size=14.5, weight=600, icon_svg=icon("calendar", 194, 548, size=18, color=AMBER, sw=2.0), icon_x_offset=14, text_x_offset=40)}
    {icon("chevron_down", 364, 549, size=18, color=AMBER, sw=2.2)}
    {icon("plus", 814, 526, size=26, color=TEXT, sw=2.2)}
    {icon("more_vert", 864, 526, size=26, color=TEXT, sw=2.0)}

    <!-- 3-Tab Segmented Bar (Insights active) -->
    <rect x="176" y="604" width="728" height="54" rx="27" fill="#1D1611" stroke="{BORDER}" stroke-width="1.2"/>
    <path d="{connected_rect_path(422, 608, 236, 46, 23, 23)}" fill="{TAB_ACTIVE}"/>
    {icon("receipt", 242, 620, size=22, color=TEXT_SUB, sw=2.0)}
    {txt(272, 638, "Ledger", size=16.5, weight=500, fill=TEXT_SUB)}
    {icon("trend_up", 482, 620, size=22, color="#FFE3BF", sw=2.1)}
    {txt(512, 638, "Insights", size=16.5, weight=700, fill="#FFF1DE")}
    {icon("pie", 714, 620, size=22, color=TEXT_SUB, sw=2.0)}
    {txt(744, 638, "Split Bills", size=16.5, weight=500, fill=TEXT_SUB)}

    <!-- Donut Breakdown Card -->
    <g filter="url(#sh_card)">
      <rect x="176" y="676" width="728" height="284" rx="26" fill="{CARD}" stroke="{BORDER}" stroke-width="1.2"/>
      {"".join(arc_svgs)}
      {txt(cx, cy - 22, "Total Spent", size=14, weight=500, fill=TEXT_SUB, anchor="middle")}
      {txt(cx, cy + 12, "Rs. 148.5k", size=24, weight=700, fill=TEXT, anchor="middle", tabular=True)}
      {txt(cx, cy + 36, "5 categories", size=13, weight=500, fill=TEXT_MUTED, anchor="middle")}
      {"".join(legend_svgs)}
    </g>

    <!-- Connected Category Budget Rows -->
    {txt(186, 998, "CATEGORY BUDGETS", size=13.5, weight=700, fill=TEXT_MUTED, ls=1.2)}
    {txt(896, 998, "On Track", size=14, weight=700, fill=GREEN, anchor="end")}
    {budget_row(1012, 22, 6, "utensils", "#3D2B16", AMBER, "Food & Dining", "Rs. 48k / 60k", 80, "#453017", "#FFE0B2")}
    {budget_row(1104, 6, 6, "cart", "#1D3822", GREEN, "Groceries", "Rs. 38.5k / 50k", 77, GREEN_BG, "#9CF0AC")}
    {budget_row(1196, 6, 6, "bus", "#1F2E3D", "#90CAF9", "Transport", "Rs. 16k / 25k", 64, "#1C324A", "#C7E5FF")}
    {budget_row(1288, 6, 22, "music", "#38223C", "#E0A4EB", "Subscriptions", "Rs. 14k / 20k", 70, "#402546", "#F0CDF7")}

    <!-- Split Bills & Offline OCR Card -->
    <g filter="url(#sh_card)">
      <rect x="176" y="1408" width="728" height="330" rx="26" fill="#2A2018" stroke="#6E4E2E" stroke-width="1.3"/>
      <circle cx="224" cy="1462" r="24" fill="#42301C"/>
      {icon("receipt", 211, 1449, size=26, color=AMBER, sw=2.1)}
      {txt(262, 1456, "Friday Dinner Split", size=22, weight=700, fill=TEXT, ls=-0.3)}
      {txt(262, 1482, "You paid Rs. 12,600 · Split 3 ways", size=15.5, weight=400, fill=TEXT_SUB)}
      {pill(736, 1442, 142, 34, "Offline OCR", bg=GREEN_BG, fg="#9CF0AC", border=GREEN, stroke_w=1.0, size=13.5, weight=700, icon_svg=icon("scan", 748, 1450, size=18, color="#9CF0AC", sw=2.1), icon_x_offset=12, text_x_offset=35)}

      <rect x="202" y="1512" width="676" height="58" rx="14" fill="#1F1711" stroke="{BORDER}" stroke-width="1"/>
      {txt(224, 1547, "Scanned receipt total: Rs. 12,600.00", size=15, weight=500, fill=TEXT_SUB)}
      {txt(856, 1547, "Rs. 4,200 / ea", size=15.5, weight=700, fill=AMBER, anchor="end", tabular=True)}

      <rect x="202" y="1588" width="328" height="62" rx="16" fill="#332319" stroke="#8C5A30" stroke-width="1"/>
      <circle cx="234" cy="1619" r="18" fill="#57391E"/>
      {txt(234, 1625, "A", size=15, weight=700, fill="#FFE0B2", anchor="middle")}
      {txt(264, 1614, "Alex", size=16.5, weight=600, fill=TEXT)}
      {txt(264, 1636, "Owes Rs. 4,200", size=13.5, weight=500, fill=AMBER)}

      <rect x="550" y="1588" width="328" height="62" rx="16" fill="{GREEN_BG}" stroke="{GREEN_BORDER}" stroke-width="1"/>
      <circle cx="582" cy="1619" r="18" fill="#2A4A28"/>
      {txt(582, 1625, "M", size=15, weight=700, fill="#9CF0AC", anchor="middle")}
      {txt(612, 1614, "Maya", size=16.5, weight=600, fill=TEXT)}
      {txt(612, 1636, "Settled · Paid", size=13.5, weight=500, fill=GREEN)}

      {pill(202, 1668, 676, 46, "Send Itemized Payment Reminder", bg=CARAMEL, fg="#FFF1DE", border=CARAMEL_BORDER, stroke_w=1.1, size=16, weight=700)}
    </g>

    {bottom_nav_bar("finances")}
    '''

    body = f'''
    <defs>
      {common_defs()}
      <linearGradient id="s3_bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#120E0B"/>
        <stop offset="55%" stop-color="#211810"/>
        <stop offset="100%" stop-color="#291E12"/>
      </linearGradient>
      <radialGradient id="s3_g1" cx="22%" cy="18%" r="42%">
        <stop offset="0%" stop-color="#F0B87E" stop-opacity="0.22"/>
        <stop offset="100%" stop-color="#F0B87E" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="s3_g2" cx="84%" cy="76%" r="44%">
        <stop offset="0%" stop-color="#64D97B" stop-opacity="0.14"/>
        <stop offset="100%" stop-color="#64D97B" stop-opacity="0"/>
      </radialGradient>
    </defs>

    <rect width="1080" height="1920" fill="url(#s3_bg)"/>
    <rect width="1080" height="1920" fill="url(#s3_g1)"/>
    <rect width="1080" height="1920" fill="url(#s3_g2)"/>

    {header_eyebrow("INSIGHTS & SPLIT BILLS", bg="#332314", fg=AMBER, border="#A67649")}
    {txt(540, 214, "Visual Insights &", size=68, weight=700, fill="#FFFFFF", anchor="middle", ls=-1.8)}
    {txt(540, 290, "Effortless Splits", size=68, weight=700, fill=AMBER, anchor="middle", ls=-1.8)}
    {txt(540, 352, "Spending charts, category budgets & offline receipt OCR", size=26.5, weight=400, fill=TEXT_SUB, anchor="middle")}

    {phone_shell("scr3", BG, screen)}
    '''
    return svg_wrap(1080, 1920, body)


# ---------------------------------------------------------------------------
# 04: Modular Automation (1:1 match to real Finances & Health Modules screen)
# ---------------------------------------------------------------------------
def build_modular_automation() -> str:
    def mod_row(
        y: float, h: float, rt: float, rb: float, ic: str, ic_bg: str, ic_col: str,
        title: str, sub1: str, right: str, sub2: str = ""
    ) -> str:
        t_y = y + (34 if sub2 else 39)
        s1_y = y + (59 if sub2 else 65)
        s2_svg = txt(274, y + 81, sub2, size=14.5, weight=400, fill=TEXT_MUTED) if sub2 else ""
        return (
            f'<path d="{connected_rect_path(176, y, 728, h, rt, rb)}" fill="{CARD}" stroke="{BORDER_SUBTLE}" stroke-width="1"/>'
            f'<rect x="200" y="{y + h/2 - 26}" width="52" height="52" rx="16" fill="{ic_bg}"/>'
            f'{icon(ic, 213, y + h/2 - 13, size=26, color=ic_col, sw=2.1)}'
            f'{txt(274, t_y, title, size=19.5, weight=600, fill=TEXT)}'
            f'{txt(274, s1_y, sub1, size=14.5, weight=400, fill=TEXT_MUTED)}'
            f'{s2_svg}'
            f'{right}'
        )

    screen = f'''
    <rect x="150" y="428" width="780" height="132" fill="{BAR}"/>
    {icon("back", 180, 508, size=28, color=TEXT, sw=2.3)}
    {txt(228, 530, "Finances & Health Modules", size=27, weight=700, fill=TEXT, ls=-0.4)}

    <!-- Group 1: Modular Ecosystem -->
    {section_header(180, 594, "grid", "Modular Ecosystem", badge_bg="#33271E", fg=AMBER)}
    {mod_row(614, 98, 22, 6, "wallet", "#253B24", GREEN,
             "Financial Manager", "Expense tracking, SMS bank", m3_switch(810, 644, True),
             sub2="ledger & budgets")}
    {mod_row(716, 98, 6, 22, "calendar", "#3A312A", "#C4B5A9",
             "Period Tracker", "Optional cycle tracking &", m3_switch(810, 746, False),
             sub2="predictions")}

    <!-- Group 2: Ledger & Bank Automation -->
    {section_header(180, 862, "wallet", "Ledger & Bank Automation", badge_bg="#1F331E", fg=GREEN)}
    {mod_row(882, 92, 22, 6, "currency_sync", "#253B24", GREEN,
             "Currency", "Base ledger currency symbol",
             pill(758, 910, 86, 36, "Rs.", bg="#3B312A", fg=TEXT, size=15, weight=700) + icon("chevron_right", 856, 917, size=22, color=TEXT_SUB, sw=2.2))}
    {mod_row(978, 102, 6, 6, "sms", "#3D332B", "#C8BAB0",
             "SMS Bank Import", "Automatically import and parse", m3_switch(810, 1010, True),
             sub2="transactions from bank SMS")}
    {mod_row(1084, 102, 6, 6, "sms_rule", "#3D332B", "#C8BAB0",
             "SMS & Bank Automation Rules", "Auto-sync, import rules, sender",
             icon("chevron_right", 856, 1124, size=22, color=TEXT_SUB, sw=2.2),
             sub2="blocklist & parser testing")}
    {mod_row(1190, 102, 6, 6, "donut", "#3A3628", "#CBC4A6",
             "Budgets & Financial Goals", "Monthly spending limits, analytics", m3_switch(810, 1222, True),
             sub2="chart deck & visual targets")}
    {mod_row(1296, 102, 6, 22, "category_shapes", "#3B3423", "#D9CA98",
             "Categories & Budgets", "Customise keywords, budget",
             icon("chevron_right", 856, 1336, size=22, color=TEXT_SUB, sw=2.2),
             sub2="allocations & colors")}

    <!-- Group 3: Accounts, Vaults & Splits -->
    {section_header(180, 1446, "piggy", "Accounts, Vaults & Splits", badge_bg="#332E1C", fg="#D9D298")}
    {mod_row(1466, 98, 22, 6, "repeat", "#253B24", GREEN,
             "Recurring Subscriptions & Rules", "Auto-track monthly bills & renewals",
             icon("chevron_right", 856, 1504, size=22, color=TEXT_SUB, sw=2.2))}
    {mod_row(1568, 98, 6, 6, "receipt", "#3B2D1F", AMBER,
             "Split Bills & Contacts", "Offline receipt OCR & group settlements",
             m3_switch(810, 1598, True))}
    {mod_row(1670, 98, 6, 22, "piggy", "#30331D", "#C8D18A",
             "Savings Goals & Vaults", "Track milestones in your Savings Vault",
             icon("chevron_right", 856, 1708, size=22, color=TEXT_SUB, sw=2.2))}
    '''

    body = f'''
    <defs>
      {common_defs()}
      <linearGradient id="s4m_bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#0E110C"/>
        <stop offset="55%" stop-color="#1A1811"/>
        <stop offset="100%" stop-color="#221910"/>
      </linearGradient>
      <radialGradient id="s4m_g1" cx="78%" cy="22%" r="44%">
        <stop offset="0%" stop-color="#64D97B" stop-opacity="0.19"/>
        <stop offset="100%" stop-color="#64D97B" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="s4m_g2" cx="20%" cy="76%" r="42%">
        <stop offset="0%" stop-color="#F0B87E" stop-opacity="0.18"/>
        <stop offset="100%" stop-color="#F0B87E" stop-opacity="0"/>
      </radialGradient>
    </defs>

    <rect width="1080" height="1920" fill="url(#s4m_bg)"/>
    <rect width="1080" height="1920" fill="url(#s4m_g1)"/>
    <rect width="1080" height="1920" fill="url(#s4m_g2)"/>

    {header_eyebrow("MODULAR AUTOMATION", bg="#1D2E1B", fg="#95EB9F", border=GREEN)}
    {txt(540, 214, "Pick Your Modules.", size=68, weight=700, fill="#FFFFFF", anchor="middle", ls=-1.8)}
    {txt(540, 290, "Automate Your Bank.", size=68, weight=700, fill=AMBER, anchor="middle", ls=-1.8)}
    {txt(540, 352, "Enable only what you need with smart local SMS rules", size=26.5, weight=400, fill=TEXT_SUB, anchor="middle")}

    {phone_shell("scr4m", BG, screen)}
    '''
    return svg_wrap(1080, 1920, body)


# ---------------------------------------------------------------------------
# 05: Local Vault & Settings (1:1 match to real Settings screenshot)
# ---------------------------------------------------------------------------
def build_privacy_settings() -> str:
    def hub_row(
        y: float, h: float, rt: float, rb: float, ic: str, ic_bg: str, ic_col: str,
        title: str, sub1: str, badge: str, sub2: str = ""
    ) -> str:
        t_y = y + (36 if sub2 else 41)
        s1_y = y + (62 if sub2 else 67)
        s2_svg = txt(274, y + 83, sub2, size=14.5, weight=400, fill=TEXT_MUTED) if sub2 else ""
        return (
            f'<path d="{connected_rect_path(176, y, 728, h, rt, rb)}" fill="{CARD}" stroke="{BORDER_SUBTLE}" stroke-width="1"/>'
            f'<rect x="200" y="{y + h/2 - 26}" width="52" height="52" rx="16" fill="{ic_bg}"/>'
            f'{icon(ic, 213, y + h/2 - 13, size=26, color=ic_col, sw=2.1)}'
            f'{txt(274, t_y, title, size=19.5, weight=600, fill=TEXT)}'
            f'{txt(274, s1_y, sub1, size=14.5, weight=400, fill=TEXT_MUTED)}'
            f'{s2_svg}'
            f'{badge}'
            f'{icon("chevron_right", 856, y + h/2 - 11, size=22, color=TEXT_SUB, sw=2.2)}'
        )

    screen = f'''
    <rect x="150" y="428" width="780" height="132" fill="{BAR}"/>
    {icon("back", 180, 508, size=28, color=TEXT, sw=2.3)}
    {txt(228, 530, "Settings", size=31, weight=700, fill=TEXT, ls=-0.5)}

    <!-- Stadium search bar -->
    <rect x="176" y="572" width="728" height="60" rx="30" fill="#251D17" stroke="{BORDER}" stroke-width="1.2"/>
    {icon("search", 204, 590, size=24, color=TEXT_SUB, sw=2.1)}
    {txt(244, 609, "Search settings, modules, or tools...", size=18, weight=400, fill=TEXT_MUTED)}

    <!-- Real Local Vault Hero Card (#291B0C + warm amber border + 2 big buttons) -->
    <g filter="url(#sh_card)">
      <rect x="176" y="654" width="728" height="300" rx="30" fill="{SET_HERO}" stroke="{SET_HERO_BORDER}" stroke-width="1.5"/>
      <rect x="206" y="680" width="60" height="60" rx="18" fill="{AMBER}"/>
      {icon("shield_filled", 219, 693, size=34, color=ON_AMBER)}
      {txt(284, 706, "Local Vault", size=24.5, weight=700, fill=TEXT, ls=-0.4)}
      {txt(284, 733, "AES-256 Encrypted · Zero Cloud", size=15.5, weight=500, fill="#CBB8A5")}

      <!-- Two prominent rounded action buttons matching real screenshot -->
      <rect x="206" y="758" width="326" height="88" rx="22" fill="{AMBER}"/>
      {icon("lock_filled", 232, 788, size=26, color=ON_AMBER)}
      {txt(274, 796, "App Lock", size=20, weight=700, fill=ON_AMBER)}
      {txt(274, 822, "Protected", size=15, weight=500, fill="#57330A")}

      <rect x="548" y="758" width="326" height="88" rx="22" fill="#493626" stroke="#785A3F" stroke-width="1.2"/>
      {icon("cloud_check", 574, 788, size=28, color="#F3E2D0", sw=2.1)}
      {txt(618, 796, "Backup", size=20, weight=700, fill=TEXT)}
      {txt(618, 822, "2h ago", size=15, weight=500, fill=TEXT_SUB)}

      <!-- Bottom 3 status pills matching real screenshot -->
      {pill(206, 868, 174, 48, "Finances", bg="#3E2D1D", fg="#F5E4D3", border="#6E5238", stroke_w=1.0, size=16.5, weight=600, icon_svg=icon("wallet", 228, 881, size=22, color="#F5E4D3", sw=2.0), icon_x_offset=20, text_x_offset=56)}
      {pill(394, 868, 148, 48, "Cycle", bg="#261E18", fg=TEXT_SUB, border="#463A31", stroke_w=1.0, size=16.5, weight=500, icon_svg=icon("heart", 418, 881, size=22, color=TEXT_SUB, sw=2.0), icon_x_offset=20, text_x_offset=56)}
      <rect x="556" y="868" width="318" height="48" rx="24" fill="url(#s5_gold)" stroke="#D9A16B" stroke-opacity="0.72" stroke-width="1.2"/>
      {icon("sparkle_duo", 626, 879, size=26, color="#FFF0DC")}
      {txt(662, 898.5, "Gemini Nano", size=17.5, weight=700, fill="#FFF4E6")}
    </g>

    <!-- Group 1: Preferences & Workspaces -->
    {section_header(180, 1002, "tune", "Preferences & Workspaces", badge_bg="#33271E", fg=AMBER)}
    {hub_row(1022, 98, 22, 6, "palette", "#3D2B1D", "#F0BE90",
             "Appearance & UI", "System theme with wallpaper",
             pill(736, 1052, 104, 36, "Auto", bg="#3D3229", fg=TEXT, border="#594A3E", stroke_w=1.0, size=14.5, weight=600),
             sub2="colors")}
    {hub_row(1124, 98, 6, 22, "edit_note", "#333322", "#D4D1A5",
             "Notes & Editor", "Full toolbar, tag bar visible,",
             pill(724, 1154, 116, 36, "AI On", bg="#825624", fg="#FFF0DC", border="#C99252", stroke_w=1.0, size=14.5, weight=700),
             sub2="Gemini Nano active")}

    <!-- Group 2: Modular Ecosystem -->
    {section_header(180, 1272, "grid", "Modular Ecosystem", badge_bg="#1F331E", fg=GREEN)}
    {hub_row(1292, 98, 22, 22, "wallet", "#253B24", GREEN,
             "Finances & Health Modules", "Finances active (Rs.),",
             pill(742, 1322, 98, 36, "1 on", bg="#7D5321", fg="#FFEAD0", border="#C78F52", stroke_w=1.0, size=14.5, weight=700),
             sub2="Cycle Tracker ready")}

    <!-- Group 3: Security & Privacy -->
    {section_header(180, 1440, "shield_check", "Security & Privacy", badge_bg="#33271E", fg=AMBER)}
    {hub_row(1460, 98, 22, 22, "shield_check", "#3B2816", AMBER,
             "Privacy & Security", "Locks after 15 Minutes with",
             pill(700, 1490, 140, 36, "Protected", bg="#825624", fg="#FFF0DC", border="#C99252", stroke_w=1.0, size=14.5, weight=700),
             sub2="biometrics")}

    <!-- Group 4: Sync & Backups -->
    {section_header(180, 1608, "sync", "Sync & Backups", badge_bg="#262933", fg="#B6CBF0")}
    {hub_row(1628, 96, 22, 6, "wifi", "#232B38", "#9EC1F5",
             "Local Wi-Fi P2P Sync", "Direct device sync & Web Companion",
             pill(732, 1658, 108, 36, "Ready", bg="#263B20", fg="#9CF0AC", border=GREEN_BORDER, stroke_w=1.0, size=14.5, weight=600))}
    {hub_row(1728, 96, 6, 22, "backup", "#25382A", GREEN,
             "Encrypted Backups", "Daily AES-256 archive & restore points",
             pill(738, 1758, 102, 36, "Daily", bg="#3D3229", fg=TEXT, border="#594A3E", stroke_w=1.0, size=14.5, weight=600))}
    '''

    body = f'''
    <defs>
      {common_defs()}
      <linearGradient id="s5_bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#120D09"/>
        <stop offset="55%" stop-color="#21170E"/>
        <stop offset="100%" stop-color="#2B1E10"/>
      </linearGradient>
      <linearGradient id="s5_gold" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#AD783B"/>
        <stop offset="55%" stop-color="#7B4E1E"/>
        <stop offset="100%" stop-color="#5A3712"/>
      </linearGradient>
      <radialGradient id="s5_g1" cx="82%" cy="22%" r="44%">
        <stop offset="0%" stop-color="#F0B87E" stop-opacity="0.26"/>
        <stop offset="100%" stop-color="#F0B87E" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="s5_g2" cx="16%" cy="78%" r="42%">
        <stop offset="0%" stop-color="#64D97B" stop-opacity="0.14"/>
        <stop offset="100%" stop-color="#64D97B" stop-opacity="0"/>
      </radialGradient>
    </defs>

    <rect width="1080" height="1920" fill="url(#s5_bg)"/>
    <rect width="1080" height="1920" fill="url(#s5_g1)"/>
    <rect width="1080" height="1920" fill="url(#s5_g2)"/>

    {header_eyebrow("LOCAL VAULT & SETTINGS", bg="#312214", fg=AMBER, border="#A67649")}
    {txt(540, 214, "Zero Cloud.", size=70, weight=700, fill="#FFFFFF", anchor="middle", ls=-1.8)}
    {txt(540, 290, "Total Control.", size=70, weight=700, fill=AMBER, anchor="middle", ls=-1.8)}
    {txt(540, 352, "AES-256 local vault, biometric lock & Wi-Fi P2P sync", size=26.5, weight=400, fill=TEXT_SUB, anchor="middle")}

    {phone_shell("scr5", BG, screen)}
    '''
    return svg_wrap(1080, 1920, body)


# ---------------------------------------------------------------------------
# 06: Private Health & Cycle Tracker (Harmonized Espresso-Plum)
# ---------------------------------------------------------------------------
def build_health_wellness() -> str:
    rcx, rcy, rr = 344, 772, 108

    def day_deg(day: float) -> float:
        return -90.0 + (day / 28.0) * 360.0

    phases = [
        (0, 5, PHASE_MENSTRUAL),
        (5, 13, PHASE_FOLLICULAR),
        (13, 16, PHASE_OVULATORY),
        (16, 28, PHASE_LUTEAL),
    ]
    ring_svgs = [
        f'<path d="{ring_arc_stroke(rcx, rcy, rr, day_deg(s) + 2.5, day_deg(en) - 2.5)}" '
        f'fill="none" stroke="{col}" stroke-width="18" stroke-linecap="round"/>'
        for s, en, col in phases
    ]
    mx, my = polar(rcx, rcy, rr, day_deg(12))

    days = [
        ("Mon", "10", PHASE_FOLLICULAR, False),
        ("Tue", "11", PHASE_FOLLICULAR, False),
        ("Wed", "12", PHASE_FOLLICULAR, True),
        ("Thu", "13", PHASE_OVULATORY, False),
        ("Fri", "14", PHASE_OVULATORY, False),
        ("Sat", "15", PHASE_OVULATORY, False),
        ("Sun", "16", PHASE_LUTEAL, False),
    ]
    strip_svgs = []
    for idx, (dow, num, dot_col, active) in enumerate(days):
        bx = 188 + idx * 102
        if active:
            strip_svgs.append(f'<rect x="{bx}" y="1008" width="90" height="106" rx="22" fill="#462A3E" stroke="{PHASE_LUTEAL}" stroke-width="1.6"/>')
            strip_svgs.append(txt(bx + 45, 1038, dow, size=14.5, weight=600, fill="#F5E5F0", anchor="middle"))
            strip_svgs.append(txt(bx + 45, 1074, num, size=24, weight=700, fill="#FFFFFF", anchor="middle", tabular=True))
        else:
            strip_svgs.append(f'<rect x="{bx}" y="1008" width="90" height="106" rx="22" fill="#24191F" stroke="#3D2B36" stroke-width="1"/>')
            strip_svgs.append(txt(bx + 45, 1038, dow, size=14.5, weight=500, fill="#B8A2B0", anchor="middle"))
            strip_svgs.append(txt(bx + 45, 1074, num, size=22, weight=600, fill=TEXT, anchor="middle", tabular=True))
        strip_svgs.append(f'<circle cx="{bx + 45}" cy="1096" r="4.5" fill="{dot_col}"/>')

    screen = f'''
    <rect x="150" y="428" width="780" height="150" fill="#1F151A"/>
    {txt(180, 526, "Health", size=34, weight=700, fill=TEXT, ls=-0.6)}
    {txt(180, 558, "On-Device Cycle & Wellness", size=16.5, weight=500, fill="#CBB4C2")}
    {pill(652, 502, 146, 36, "Private Lock", bg="#36222E", fg="#F5D0E6", border=PHASE_LUTEAL, stroke_w=1.0, size=13.5, weight=600, icon_svg=icon("lock", 666, 511, size=17, color="#F5D0E6", sw=2.1), icon_x_offset=12, text_x_offset=36)}
    {icon("calendar", 818, 508, size=26, color=TEXT, sw=2.0)}
    {icon("more_vert", 868, 508, size=26, color=TEXT, sw=2.0)}

    <g filter="url(#sh_card)">
      <rect x="176" y="598" width="728" height="352" rx="28" fill="#261A21" stroke="#593B4E" stroke-width="1.3"/>
      {"".join(ring_svgs)}
      <circle cx="{mx:.1f}" cy="{my:.1f}" r="16" fill="{PHASE_FOLLICULAR}" fill-opacity="0.28"/>
      <circle cx="{mx:.1f}" cy="{my:.1f}" r="9" fill="#FFFFFF" stroke="{PHASE_FOLLICULAR}" stroke-width="3.5"/>
      {txt(rcx, rcy - 18, "DAY", size=13.5, weight=700, fill="#C9B2C0", anchor="middle", ls=1.8)}
      {txt(rcx, rcy + 26, "12", size=50, weight=700, fill="#FFFFFF", anchor="middle", tabular=True)}
      {txt(rcx, rcy + 52, "Follicular", size=17, weight=600, fill=PHASE_FOLLICULAR, anchor="middle")}

      {txt(506, 668, "Cycle Predictions", size=22, weight=700, fill=TEXT, ls=-0.3)}
      <rect x="506" y="688" width="368" height="58" rx="16" fill="#33232D"/>
      <circle cx="534" cy="717" r="7" fill="{PHASE_OVULATORY}"/>
      {txt(554, 723, "Ovulation in", size=16.5, weight=400, fill="#E3CEDB")}
      {txt(852, 723, "2 days", size=17.5, weight=700, fill=PHASE_OVULATORY, anchor="end", tabular=True)}

      <rect x="506" y="758" width="368" height="58" rx="16" fill="#33232D"/>
      <circle cx="534" cy="787" r="7" fill="{PHASE_MENSTRUAL}"/>
      {txt(554, 793, "Next period in", size=16.5, weight=400, fill="#E3CEDB")}
      {txt(852, 793, "16 days", size=17.5, weight=700, fill=PHASE_MENSTRUAL, anchor="end", tabular=True)}

      {pill(506, 832, 184, 34, "96% Regularity", bg=GREEN_BG, fg="#9CF0AC", border=GREEN, stroke_w=1.0, size=14, weight=700)}
      {pill(702, 832, 172, 34, "28-Day Avg", bg="#382632", fg="#F0D3E4", size=14, weight=600)}

      <circle cx="220" cy="918" r="5" fill="{PHASE_MENSTRUAL}"/>
      {txt(233, 923, "Period", size=13.5, weight=500, fill="#CBB4C2")}
      <circle cx="322" cy="918" r="5" fill="{PHASE_FOLLICULAR}"/>
      {txt(335, 923, "Follicular", size=13.5, weight=500, fill="#CBB4C2")}
      <circle cx="448" cy="918" r="5" fill="{PHASE_OVULATORY}"/>
      {txt(461, 923, "Ovulation", size=13.5, weight=500, fill="#CBB4C2")}
      <circle cx="578" cy="918" r="5" fill="{PHASE_LUTEAL}"/>
      {txt(591, 923, "Luteal", size=13.5, weight=500, fill="#CBB4C2")}
    </g>

    {txt(184, 990, "THIS WEEK · DECEMBER", size=13.5, weight=700, fill="#B8A2B0", ls=1.2)}
    {"".join(strip_svgs)}

    <g filter="url(#sh_card)">
      <rect x="176" y="1142" width="728" height="398" rx="26" fill="#24191F" stroke="#45303C" stroke-width="1.2"/>
      {txt(206, 1188, "Daily Wellness Journal", size=22, weight=700, fill=TEXT, ls=-0.3)}
      {txt(874, 1188, "Wed, Dec 12", size=15, weight=500, fill="#C2ABB9", anchor="end")}

      {txt(206, 1230, "Mood", size=15.5, weight=600, fill="#DAC4D2")}
      {pill(206, 1246, 148, 44, "Calm", bg="#54334A", fg="#FBEAF5", border=PHASE_LUTEAL, stroke_w=1.4, size=16, weight=700)}
      {pill(366, 1246, 148, 44, "Happy", bg="#30222A", fg="#DCC8D5", border="#4D3744", size=16, weight=500)}
      {pill(526, 1246, 160, 44, "Focused", bg="#30222A", fg="#DCC8D5", border="#4D3744", size=16, weight=500)}
      {pill(698, 1246, 134, 44, "Low", bg="#30222A", fg="#DCC8D5", border="#4D3744", size=16, weight=500)}

      {txt(206, 1334, "Energy Level", size=15.5, weight=600, fill="#DAC4D2")}
      {txt(874, 1334, "High · 4 / 5", size=15.5, weight=700, fill=PHASE_FOLLICULAR, anchor="end", tabular=True)}
      <rect x="206" y="1352" width="124" height="16" rx="8" fill="#64B5F6"/>
      <rect x="342" y="1352" width="124" height="16" rx="8" fill="#64B5F6"/>
      <rect x="478" y="1352" width="124" height="16" rx="8" fill="#64B5F6"/>
      <rect x="614" y="1352" width="124" height="16" rx="8" fill="#64B5F6"/>
      <rect x="750" y="1352" width="124" height="16" rx="8" fill="#3B2B34"/>

      {txt(206, 1416, "Symptoms & Notes", size=15.5, weight=600, fill="#DAC4D2")}
      {pill(206, 1434, 160, 40, "Good Sleep", bg="#3B2938", fg="#F0D3EC", border="#80567B", size=14.5, weight=600)}
      {pill(378, 1434, 152, 40, "High Focus", bg="#203142", fg="#C7E5FF", border="#64B5F6", size=14.5, weight=600)}
      {pill(542, 1434, 136, 40, "Hydrated", bg=GREEN_BG, fg="#9CF0AC", border=GREEN, size=14.5, weight=600)}
      {pill(690, 1434, 154, 40, "+ Add Symptom", bg="#30222A", fg="#C9B2C0", border="#523B48", size=14, weight=500)}
      {txt(206, 1510, "All entries stay encrypted on this phone — never uploaded.", size=14, weight=400, fill="#AE96A4")}
    </g>

    <g filter="url(#sh_card)">
      <rect x="176" y="1566" width="728" height="168" rx="24" fill="#291D24" stroke="#5E3D4B" stroke-width="1.2"/>
      {pill(206, 1588, 186, 28, "DISCREET ALERTS", bg="#3E2634", fg="#F7C2D5", size=12, weight=700, ls=1.2)}
      <rect x="206" y="1630" width="668" height="80" rx="18" fill="#1C1318" stroke="#47313D" stroke-width="1"/>
      <circle cx="246" cy="1670" r="22" fill="#422838"/>
      {icon("bell", 234, 1658, size=24, color="#F2C8E0", sw=2.1)}
      {txt(282, 1664, "Everything App · 9:00 AM", size=14, weight=600, fill="#C9B2C0")}
      {txt(282, 1690, "Daily check-in ready", size=18.5, weight=700, fill=TEXT)}
      {pill(756, 1654, 98, 32, "Private", bg="#36222E", fg="#F0D3E4", size=13, weight=600)}
    </g>

    {bottom_nav_bar("health")}
    '''

    body = f'''
    <defs>
      {common_defs()}
      <linearGradient id="s6h_bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#150E13"/>
        <stop offset="55%" stop-color="#24151E"/>
        <stop offset="100%" stop-color="#1F1614"/>
      </linearGradient>
      <radialGradient id="s6h_g1" cx="80%" cy="22%" r="44%">
        <stop offset="0%" stop-color="#EF9A9A" stop-opacity="0.22"/>
        <stop offset="100%" stop-color="#EF9A9A" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="s6h_g2" cx="18%" cy="78%" r="42%">
        <stop offset="0%" stop-color="#F0B87E" stop-opacity="0.16"/>
        <stop offset="100%" stop-color="#F0B87E" stop-opacity="0"/>
      </radialGradient>
    </defs>

    <rect width="1080" height="1920" fill="url(#s6h_bg)"/>
    <rect width="1080" height="1920" fill="url(#s6h_g1)"/>
    <rect width="1080" height="1920" fill="url(#s6h_g2)"/>

    {header_eyebrow("PRIVATE HEALTH TRACKER", bg="#36202C", fg="#F7C2D5", border=PHASE_LUTEAL)}
    {txt(540, 214, "Cycle & Wellness,", size=68, weight=700, fill="#FFFFFF", anchor="middle", ls=-1.8)}
    {txt(540, 290, "100% On-Device", size=68, weight=700, fill="#F5B3C8", anchor="middle", ls=-1.8)}
    {txt(540, 352, "Smart predictions, daily moods & discreet lock alerts", size=26.5, weight=400, fill="#D8C2CE", anchor="middle")}

    {phone_shell("scr6h", "#181014", screen, bezel_color="#22181E", rim_color="#59404F")}
    '''
    return svg_wrap(1080, 1920, body)


# ---------------------------------------------------------------------------
# 07: Rich Editor, Trailing Gemini Nano AI & Material You Widgets
# ---------------------------------------------------------------------------
def build_editor_ai_widgets() -> str:
    screen = f'''
    <rect x="150" y="428" width="780" height="132" fill="{BAR}"/>
    {icon("back", 180, 508, size=28, color=TEXT, sw=2.3)}
    {pill(224, 500, 116, 38, "Work", bg="#33261A", fg=AMBER, border="#59422C", size=15, weight=600, icon_svg=icon("folder_filled", 238, 509, size=19, color=AMBER), icon_x_offset=12, text_x_offset=39)}
    {icon("pin", 760, 506, size=25, color=TEXT_SUB, sw=2.0)}
    {icon("share", 814, 506, size=25, color=TEXT_SUB, sw=2.0)}
    {icon("more_vert", 868, 506, size=25, color=TEXT_SUB, sw=2.0)}

    <!-- Borderless title -->
    {txt(186, 616, "Q4 Design Sprint", size=40, weight=700, fill=TEXT, ls=-0.9)}
    {txt(186, 648, "Updated 2 min ago · Encrypted locally", size=15, weight=500, fill=TEXT_MUTED)}

    {txt(186, 702, "Refine the mobile onboarding experience and ship", size=20.5, weight=400, fill="#E8DDD3")}
    {txt(186, 734, "accessible checklists with instant offline sync.", size=20.5, weight=400, fill="#E8DDD3")}

    <!-- Native table -->
    <rect x="186" y="768" width="708" height="162" rx="18" fill="{CARD}" stroke="{BORDER}" stroke-width="1.2"/>
    <rect x="186" y="768" width="708" height="48" rx="18" fill="#33281F"/>
    <rect x="186" y="796" width="708" height="20" fill="#33281F"/>
    <line x1="560" y1="768" x2="560" y2="930" stroke="{BORDER}" stroke-width="1"/>
    <line x1="186" y1="872" x2="894" y2="872" stroke="{BORDER_SUBTLE}" stroke-width="1"/>
    {txt(214, 798, "Deliverable", size=16.5, weight=700, fill="#FFE3BF")}
    {txt(588, 798, "Status", size=16.5, weight=700, fill="#FFE3BF")}
    {txt(214, 850, "Checklist preview redesign", size=17.5, weight=500, fill=TEXT)}
    {pill(588, 828, 128, 30, "Complete", bg=GREEN_BG, fg="#9CF0AC", size=13.5, weight=700)}
    {txt(214, 906, "Smart SMS catch-up engine", size=17.5, weight=500, fill=TEXT)}
    {pill(588, 884, 128, 30, "In Review", bg="#4A351E", fg="#FAD7B2", size=13.5, weight=700)}

    <!-- Checkboxes -->
    <rect x="186" y="960" width="26" height="26" rx="7" fill="none" stroke="{AMBER}" stroke-width="2.4"/>
    {txt(228, 980, "Export Story Card carousel for launch post", size=19.5, weight=500, fill=TEXT)}
    <rect x="186" y="1006" width="26" height="26" rx="7" fill="{GREEN}"/>
    {icon("check", 190, 1010, size=18, color="#112A14", sw=3.0)}
    {txt(228, 1026, "Verify OLED pitch-black contrast across cards", size=19.5, weight=400, fill=TEXT_MUTED)}

    <!-- On-Device Gemini Nano Assist Card -->
    <g filter="url(#sh_card)">
      <rect x="186" y="1070" width="708" height="162" rx="24" fill="{SET_HERO}" stroke="{SET_HERO_BORDER}" stroke-width="1.4"/>
      <circle cx="228" cy="1116" r="21" fill="#4D351C"/>
      {icon("sparkle_duo", 215, 1103, size=26, color=AMBER)}
      {txt(262, 1112, "Gemini Nano · On-Device AI", size=20, weight=700, fill=TEXT)}
      {txt(262, 1136, "Runs locally on supported devices", size=14.5, weight=400, fill="#CBB8A5")}
      {pill(736, 1098, 134, 32, "100% Private", bg=GREEN_BG, fg="#9CF0AC", border=GREEN, stroke_w=0.9, size=13, weight=700)}

      {pill(212, 1164, 162, 42, "Summarize", bg="#5E3E1D", fg="#FFF0DC", border="#C99252", stroke_w=1.0, size=15.5, weight=600)}
      {pill(388, 1164, 178, 42, "Suggest Tags", bg="#3D2B1B", fg="#F3DEC6", border="#6E5136", stroke_w=1.0, size=15.5, weight=600)}
      {pill(580, 1164, 168, 42, "Refine Tone", bg="#3D2B1B", fg="#F3DEC6", border="#6E5136", stroke_w=1.0, size=15.5, weight=600)}
      {pill(762, 1164, 108, 42, "Expand", bg="#3D2B1B", fg="#F3DEC6", border="#6E5136", stroke_w=1.0, size=15.5, weight=600)}
    </g>

    <!-- Floating Editor Toolbar with trailing warm-amber AI Assist button -->
    <g filter="url(#sh_fab)">
      <rect x="186" y="1264" width="708" height="76" rx="38" fill="#2A2018" stroke="#524031" stroke-width="1.3"/>
      <rect x="206" y="1276" width="58" height="52" rx="26" fill="{TAB_ACTIVE}"/>
      {txt(235, 1310, "Aa", size=20, weight=700, fill="#FFF0DC", anchor="middle")}
      <circle cx="235" cy="1321" r="3" fill="{AMBER}"/>
      {icon("checklist", 296, 1288, size=28, color="#DBCBC0", sw=2.1)}
      {icon("table", 364, 1288, size=28, color="#DBCBC0", sw=2.1)}
      {icon("image", 432, 1288, size=28, color="#DBCBC0", sw=2.1)}
      {icon("scan", 500, 1288, size=28, color="#DBCBC0", sw=2.1)}
      <line x1="572" y1="1282" x2="572" y2="1322" stroke="#FFFFFF" stroke-opacity="0.16" stroke-width="1.4"/>
      <rect x="614" y="1274" width="266" height="56" rx="28" fill="{AMBER}"/>
      {icon("sparkle_duo", 676, 1289, size=26, color=ON_AMBER)}
      {txt(714, 1310, "AI Assist", size=20, weight=700, fill=ON_AMBER)}
    </g>

    <!-- Material You Home Widgets Preview (Warm Espresso-Amber) -->
    <rect x="176" y="1384" width="728" height="476" rx="30" fill="#211A14" stroke="{BORDER}" stroke-width="1.2"/>
    {txt(208, 1430, "MATERIAL YOU HOME WIDGETS", size=14, weight=700, fill=AMBER, ls=1.3)}
    {pill(710, 1404, 166, 32, "Privacy Masking", bg="#36281C", fg="#FAD7B2", size=13, weight=600)}

    <g filter="url(#sh_card)">
      <rect x="206" y="1456" width="328" height="232" rx="28" fill="#2E231B" stroke="#574333" stroke-width="1.2"/>
      {txt(232, 1496, "Tasks & Notes", size=19, weight=700, fill=TEXT)}
      <circle cx="496" cy="1488" r="19" fill="{AMBER}"/>
      {icon("plus", 485, 1477, size=22, color=ON_AMBER, sw=2.6)}
      <rect x="232" y="1518" width="276" height="44" rx="14" fill="#221913"/>
      <rect x="246" y="1530" width="18" height="18" rx="5" fill="none" stroke="{AMBER}" stroke-width="2"/>
      {txt(274, 1546, "Fresh Ginger & Garlic", size=15.5, weight=500, fill=TEXT)}
      <rect x="232" y="1572" width="276" height="44" rx="14" fill="#221913"/>
      <rect x="246" y="1584" width="18" height="18" rx="5" fill="none" stroke="{AMBER}" stroke-width="2"/>
      {txt(274, 1600, "Biscuits and Snacks", size=15.5, weight=500, fill=TEXT)}
      <rect x="232" y="1626" width="276" height="44" rx="14" fill="#221913"/>
      <rect x="246" y="1638" width="18" height="18" rx="5" fill="none" stroke="{AMBER}" stroke-width="2"/>
      {txt(274, 1654, "Call dentist at 4 PM", size=15.5, weight=500, fill=TEXT)}
    </g>

    <g filter="url(#sh_card)">
      <rect x="550" y="1456" width="324" height="232" rx="28" fill="{FIN_HERO}" stroke="{FIN_HERO_BORDER}" stroke-width="1.2"/>
      {txt(576, 1496, "Finances", size=19, weight=700, fill=TEXT)}
      <circle cx="836" cy="1488" r="19" fill="{GREEN}"/>
      {icon("plus", 825, 1477, size=22, color="#112A14", sw=2.6)}
      {txt(576, 1546, "This Month Net", size=14.5, weight=500, fill="#B8AF91")}
      {txt(576, 1592, "+Rs. 92,482", size=35, weight=700, fill=GREEN, ls=-0.7, tabular=True)}
      {pill(576, 1614, 134, 30, "Daily Rs. 142k", bg="#302916", fg="#EFE4C4", size=12.5, weight=600)}
      {pill(720, 1614, 130, 30, "Safe · Locked", bg=GREEN_BG, fg="#9CF0AC", size=12.5, weight=600)}
    </g>

    <rect x="206" y="1712" width="668" height="118" rx="22" fill="#2A2018" stroke="{BORDER}" stroke-width="1"/>
    {icon("globe", 232, 1742, size=24, color=AMBER, sw=2.1)}
    {txt(268, 1761, "Built for Everyone · 8 Languages", size=18, weight=700, fill=TEXT)}
    {txt(232, 1802, "English · Tamil · Russian · Chinese · Portuguese · Spanish · French · German", size=14.5, weight=500, fill=TEXT_SUB)}
    '''

    body = f'''
    <defs>
      {common_defs()}
      <linearGradient id="s7_bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#130E0A"/>
        <stop offset="55%" stop-color="#22170E"/>
        <stop offset="100%" stop-color="#2A1D12"/>
      </linearGradient>
      <radialGradient id="s7_g1" cx="76%" cy="22%" r="44%">
        <stop offset="0%" stop-color="#F0B87E" stop-opacity="0.28"/>
        <stop offset="100%" stop-color="#F0B87E" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="s7_g2" cx="20%" cy="80%" r="40%">
        <stop offset="0%" stop-color="#64D97B" stop-opacity="0.14"/>
        <stop offset="100%" stop-color="#64D97B" stop-opacity="0"/>
      </radialGradient>
    </defs>

    <rect width="1080" height="1920" fill="url(#s7_bg)"/>
    <rect width="1080" height="1920" fill="url(#s7_g1)"/>
    <rect width="1080" height="1920" fill="url(#s7_g2)"/>

    {header_eyebrow("EDITOR, AI & WIDGETS", bg="#332314", fg=AMBER, border="#A67649")}
    {txt(540, 214, "Write Faster With", size=68, weight=700, fill="#FFFFFF", anchor="middle", ls=-1.8)}
    {txt(540, 290, "On-Device AI", size=68, weight=700, fill=AMBER, anchor="middle", ls=-1.8)}
    {txt(540, 352, "Rich editor, trailing Gemini Nano & Material You widgets", size=25.5, weight=400, fill=TEXT_SUB, anchor="middle")}

    {phone_shell("scr7", BG, screen)}
    '''
    return svg_wrap(1080, 1920, body)


ASSETS: list[tuple[str, int, int, Callable[[], str]]] = [
    ("00_feature_graphic_banner", 1024, 500, build_feature_graphic),
    ("01_playstore_notes_checklists", 1080, 1920, build_notes_checklists),
    ("02_playstore_sms_ledger_trends", 1080, 1920, build_sms_ledger),
    ("03_playstore_budgets_split_bills", 1080, 1920, build_budgets_splits),
    ("04_playstore_modular_automation", 1080, 1920, build_modular_automation),
    ("05_playstore_privacy_p2p_sync", 1080, 1920, build_privacy_settings),
    ("06_playstore_health_wellness", 1080, 1920, build_health_wellness),
    ("07_playstore_editor_ai_widgets", 1080, 1920, build_editor_ai_widgets),
]


class _QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:
        return


def _start_server(directory: Path) -> tuple[socketserver.TCPServer, int]:
    handler = functools.partial(_QuietHandler, directory=str(directory))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    port = server.server_address[1]
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server, port


def main() -> None:
    SVG_DIR.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    svg_contents: dict[str, str] = {}
    for name, w, h, builder in ASSETS:
        svg_text = builder()
        ET.fromstring(svg_text)  # fail fast on malformed XML
        svg_path = SVG_DIR / f"{name}.svg"
        svg_path.write_text(svg_text, encoding="utf-8")
        svg_contents[name] = svg_text
        print(f"[SVG] {svg_path.relative_to(REPO_ROOT)} ({w}x{h}, {len(svg_text):,} bytes, XML OK)")

    server, port = _start_server(REPO_ROOT)
    base_url = f"http://127.0.0.1:{port}"
    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(executable_path=CHROME_PATH, headless=True)
            for name, w, h, _ in ASSETS:
                tmp_html = SVG_DIR / f"._render_{name}.html"
                tmp_png = OUT_DIR / f"._raw_{name}.png"
                final_png = OUT_DIR / f"{name}.png"

                html = f"""<!doctype html>
<html>
<head>
<meta charset="utf-8">
<style>
@font-face {{
  font-family: 'Google Sans Flex';
  src: url('{base_url}/assets/fonts/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf') format('truetype');
  font-weight: 100 1000;
  font-style: normal;
}}
@font-face {{
  font-family: 'Inter';
  src: url('{base_url}/assets/fonts/Inter-Regular.ttf') format('truetype');
  font-weight: 400;
  font-style: normal;
}}
* {{ margin: 0; padding: 0; box-sizing: border-box; }}
html, body {{ width: {w}px; height: {h}px; overflow: hidden; background: #000; }}
svg {{ display: block; width: {w}px; height: {h}px; }}
</style>
</head>
<body>
{svg_contents[name]}
</body>
</html>
"""
                tmp_html.write_text(html, encoding="utf-8")
                try:
                    page = browser.new_page(viewport={"width": w, "height": h}, device_scale_factor=1)
                    rel_html = tmp_html.relative_to(REPO_ROOT).as_posix()
                    page.goto(f"{base_url}/{rel_html}", wait_until="networkidle")
                    page.evaluate("() => document.fonts.ready")
                    font_ok = page.evaluate("() => document.fonts.check(\"700 48px 'Google Sans Flex'\")")
                    if not font_ok:
                        raise RuntimeError(f"Google Sans Flex failed to load while rendering {name}")
                    page.screenshot(path=str(tmp_png), full_page=False)
                    page.close()

                    with Image.open(tmp_png) as im:
                        rgb = im.convert("RGB")
                        if rgb.size != (w, h):
                            raise RuntimeError(f"{name}: expected {(w, h)}, got {rgb.size}")
                        rgb.save(final_png, format="PNG", optimize=True)
                    with Image.open(final_png) as check:
                        assert check.mode == "RGB", f"{name} mode is {check.mode}, expected RGB"
                        assert check.size == (w, h), f"{name} size mismatch: {check.size}"
                    size_kb = os.path.getsize(final_png) / 1024
                    print(f"[PNG] {final_png.relative_to(REPO_ROOT)} ({w}x{h}, RGB, {size_kb:.1f} KB, font=OK)")
                finally:
                    tmp_html.unlink(missing_ok=True)
                    tmp_png.unlink(missing_ok=True)
            browser.close()
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
