#!/usr/bin/env bash
# Builds the Windows 7 x64 Student package from macOS or Linux with MinGW-w64
# (docs/36_BATCH3_WIN7_WOL_PLAN.md). Output: dist/student-win7/.
#
# Needs: rustup toolchain $NIGHTLY with rust-src, x86_64-w64-mingw32-gcc.
# The package also needs d3dcompiler_47.dll (Windows SDK Redist\D3D\x64) for
# the full-screen presentation; pass its path in D3DCOMPILER_DLL to bundle it.
set -euo pipefail
cd "$(dirname "$0")/.."
NIGHTLY="${NIGHTLY:-nightly-2026-10-20}"
TARGET=x86_64-win7-windows-gnu
export CC_x86_64_win7_windows_gnu=x86_64-w64-mingw32-gcc
export AR_x86_64_win7_windows_gnu=x86_64-w64-mingw32-ar
export CARGO_TARGET_X86_64_WIN7_WINDOWS_GNU_LINKER=x86_64-w64-mingw32-gcc
export CARGO_TARGET_DIR="$PWD/target/win7"
BUILD=(cargo "+$NIGHTLY" build -Zbuild-std=std,panic_abort --release --target "$TARGET")

"${BUILD[@]}" --bin ClassroomStudent
(cd crates/win7-shims && "${BUILD[@]}")

OUT=dist/student-win7
rm -rf "$OUT"
mkdir -p "$OUT/win7-shims"
cp "$CARGO_TARGET_DIR/$TARGET/release/ClassroomStudent.exe" "$OUT/"
# The installer copies these beside the exe on Windows 7 only.
for name in combase.dll api-ms-win-core-winrt-l1-1-0.dll \
  api-ms-win-core-winrt-error-l1-1-0.dll api-ms-win-shcore-scaling-l1-1-1.dll; do
  cp "$CARGO_TARGET_DIR/$TARGET/release/win7_shims.dll" "$OUT/win7-shims/$name"
done
if [[ -n "${D3DCOMPILER_DLL:-}" ]]; then
  cp "$D3DCOMPILER_DLL" "$OUT/d3dcompiler_47.dll"
else
  echo "warning: D3DCOMPILER_DLL not set; Windows 7 without it cannot show the full-screen presentation" >&2
fi
python3 -I scripts/check-win7-imports.py "$OUT/ClassroomStudent.exe"
python3 -I scripts/check-win7-imports.py "$OUT/win7-shims/combase.dll"
echo "Windows 7 Student package: $OUT"
