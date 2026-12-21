#!/bin/bash
# Build shaderc's real C API for iOS, including the functions required by
# Minecraft 26.x's LWJGL bindings. Do not stub missing functions: shader
# compilation must actually work. Revisions are the upstream DEPS set for the
# pinned shaderc commit and must be updated together.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
fetch() {
  local repo="$1" rev="$2" dest="$3"
  mkdir -p "$dest"
  curl -fsSL --retry 3 "https://github.com/$repo/archive/$rev.tar.gz" | tar -xz --strip-components=1 -C "$dest"
}
fetch google/shaderc 159cccb8c9cd6df56050da7c9c8b205c51c878ed "$WORK/src"
fetch KhronosGroup/glslang 66850bf2d4049f53589bfd873e0a6bd9558614d2 "$WORK/src/third_party/glslang"
fetch KhronosGroup/SPIRV-Headers 7944ae8122329d77f6618b5984bd95335828eb1a "$WORK/src/third_party/spirv-headers"
fetch KhronosGroup/SPIRV-Tools 45f2b8cea92c76604e009a74691aba16ba9035f2 "$WORK/src/third_party/spirv-tools"
# Upstream assigns a generator expression to GLSLANG_ENABLE_INSTALL before
# glslang's option() runs; this unintentionally enables install/export rules
# in an iOS subproject. Force them off for this embedded build.
python3 - "$WORK/src/third_party/CMakeLists.txt" <<'PY'
import pathlib, sys
p = pathlib.Path(sys.argv[1])
s = p.read_text()
old = 'set(GLSLANG_ENABLE_INSTALL $<NOT:${SKIP_GLSLANG_INSTALL}>)'
assert old in s, 'shaderc dependency install configuration changed upstream'
p.write_text(s.replace(old, 'set(GLSLANG_ENABLE_INSTALL OFF)'))
PY
cmake -S "$WORK/src" -B "$WORK/build" -G Ninja \
  -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 -DCMAKE_BUILD_TYPE=Release \
  -DSHADERC_SKIP_TESTS=ON -DSHADERC_SKIP_EXAMPLES=ON \
  -DSHADERC_SKIP_EXECUTABLES=ON -DSHADERC_SKIP_INSTALL=ON \
  -DSHADERC_SKIP_COPYRIGHT_CHECK=ON -DSHADERC_ENABLE_WERROR_COMPILE=OFF \
  -DBUILD_SHARED_LIBS=OFF -DGLSLANG_ENABLE_INSTALL=OFF -DSHADERC_ENABLE_INSTALL=OFF
# Cap parallelism to avoid running the runner out of memory on SPIRV-Tools.
cmake --build "$WORK/build" --target shaderc_shared -j4
built="$(find "$WORK/build" -type f -name 'libshaderc_shared*.dylib' -print -quit)"
[ -n "$built" ] || { echo 'Missing shaderc dylib' >&2; exit 1; }
mkdir -p "$ROOT/Runtime/Frameworks"
cp "$built" "$ROOT/Runtime/Frameworks/libshaderc.dylib"
install_name_tool -id '@rpath/libshaderc.dylib' "$ROOT/Runtime/Frameworks/libshaderc.dylib"
