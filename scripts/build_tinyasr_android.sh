#!/bin/bash
set -euo pipefail

export PATH="$HOME/.cargo/bin:$PATH"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MANIFEST="$REPO_ROOT/native/tinyasr_ffi/Cargo.toml"
OUT_DIR="$REPO_ROOT/android/app/src/main/jniLibs"

resolve_ndk() {
  if [ -n "${ANDROID_NDK_HOME:-}" ] && [ -d "$ANDROID_NDK_HOME" ]; then
    echo "$ANDROID_NDK_HOME"
    return 0
  fi
  if [ -n "${ANDROID_NDK_LATEST_HOME:-}" ] && [ -d "$ANDROID_NDK_LATEST_HOME" ]; then
    echo "$ANDROID_NDK_LATEST_HOME"
    return 0
  fi
  for sdk_root in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "$HOME/Library/Android/sdk" "$HOME/Android/Sdk"; do
    if [ -n "$sdk_root" ] && [ -d "$sdk_root/ndk" ]; then
      local latest
      latest="$(find "$sdk_root/ndk" -maxdepth 1 -mindepth 1 -type d | sort -V | tail -n 1)"
      if [ -n "$latest" ] && [ -d "$latest" ]; then
        echo "$latest"
        return 0
      fi
    fi
  done
  return 1
}

NDK_PATH="$(resolve_ndk)" || {
  echo "Error: Could not locate Android NDK. Set ANDROID_NDK_HOME." >&2
  exit 1
}

export ANDROID_NDK_HOME="$NDK_PATH"
echo "Using ANDROID_NDK_HOME=$ANDROID_NDK_HOME"

mkdir -p "$OUT_DIR"

(
  cd "$REPO_ROOT/native/tinyasr_ffi"
  cargo ndk \
    -t arm64-v8a \
    -t x86_64 \
    --platform 26 \
    -o "$OUT_DIR" \
    build --release

  # TinyASR's ARMv7 assembly kernels require NEON enabled (standard on Android API 26+).
  CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_RUSTFLAGS="-C target-feature=+neon" \
    cargo ndk \
    -t armeabi-v7a \
    --platform 26 \
    -o "$OUT_DIR" \
    build --release
)

echo "Built TinyASR Android libraries:"
for abi in arm64-v8a armeabi-v7a x86_64; do
  so_path="$OUT_DIR/$abi/libtinyasr_ffi.so"
  if [ ! -f "$so_path" ]; then
    echo "Error: Missing expected artifact $so_path" >&2
    exit 1
  fi
  ls -lh "$so_path"
done
