#!/bin/bash
# Patched iOS SDL3 for Minecraft 26.3+; source and patches are published at
# https://github.com/FlameLaunchers/FlameLauncher-SDL3 (SDL: zlib license).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="sdl3-v3.4.16-3"
SHA256="0d854eb04f3e9e027c93c7ddc4d8c3f3424c1d6408a05d4aaaf33d41f86e5a82"
URL="https://github.com/FlameLaunchers/FlameLauncher-SDL3/releases/download/$VERSION/libSDL3-ios-arm64.dylib"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
curl -fL --retry 3 "$URL" -o "$TMP/libSDL3.dylib"
echo "$SHA256  $TMP/libSDL3.dylib" | shasum -a 256 -c
if command -v lipo >/dev/null; then
  lipo "$TMP/libSDL3.dylib" -verify_arch arm64
fi
mkdir -p "$ROOT/Runtime/Frameworks"
cp "$TMP/libSDL3.dylib" "$ROOT/Runtime/Frameworks/libSDL3.dylib"
echo "Installed patched iOS SDL3 $VERSION"
