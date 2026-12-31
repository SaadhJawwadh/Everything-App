#!/bin/bash
set -euo pipefail

export PATH="$HOME/.cargo/bin:$PATH"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MANIFEST="$REPO_ROOT/native/tinyasr_ffi/Cargo.toml"
TARGET_DIR="$REPO_ROOT/native/tinyasr_ffi/target/release"
OUT_DIR="$REPO_ROOT/build/native"

mkdir -p "$OUT_DIR"

cargo build --manifest-path "$MANIFEST" --release

case "$(uname -s)" in
  Darwin)
    cp "$TARGET_DIR/libtinyasr_ffi.dylib" "$OUT_DIR/libtinyasr_ffi.dylib"
    ls -lh "$OUT_DIR/libtinyasr_ffi.dylib"
    ;;
  Linux)
    cp "$TARGET_DIR/libtinyasr_ffi.so" "$OUT_DIR/libtinyasr_ffi.so"
    ls -lh "$OUT_DIR/libtinyasr_ffi.so"
    ;;
  *)
    echo "Unsupported host OS: $(uname -s)" >&2
    exit 1
    ;;
esac
