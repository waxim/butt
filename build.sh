#!/usr/bin/env bash
#
# Build a release Butt.app bundle for Apple Silicon.
#
# Usage: ./build.sh           — release build, produces ./build/Butt.app
#        ./build.sh debug     — debug build
#        ./build.sh run       — release build, then launch the app
#
set -euo pipefail

cd "$(dirname "$0")"

CONFIG="${1:-release}"
RUN_AFTER=false
case "$CONFIG" in
    run)   CONFIG=release; RUN_AFTER=true ;;
    debug|release) ;;
    *) echo "Unknown mode: $CONFIG" >&2; exit 1 ;;
esac

echo "==> Building Butt ($CONFIG, arm64)"
swift build -c "$CONFIG" --arch arm64

BIN_PATH=$(swift build -c "$CONFIG" --arch arm64 --show-bin-path)
EXE="$BIN_PATH/Butt"

if [[ ! -x "$EXE" ]]; then
    echo "Built executable not found at $EXE" >&2
    exit 1
fi

APP_DIR="build/Butt.app"
echo "==> Assembling $APP_DIR"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$EXE" "$APP_DIR/Contents/MacOS/Butt"
cp Resources/Info.plist "$APP_DIR/Contents/Info.plist"

# Copy any SPM-generated resource bundle (for SwiftUI assets, if any).
shopt -s nullglob
for bundle in "$BIN_PATH"/Butt_Butt.bundle "$BIN_PATH"/*.bundle; do
    [[ -e "$bundle" ]] || continue
    cp -R "$bundle" "$APP_DIR/Contents/Resources/"
done
shopt -u nullglob

echo "==> Ad-hoc signing"
codesign --force --deep --sign - "$APP_DIR" >/dev/null

echo "==> Done: $APP_DIR"
ls -la "$APP_DIR/Contents"
echo

if $RUN_AFTER; then
    echo "==> Launching"
    # Kill any prior instance so we always test the new build.
    pkill -x Butt 2>/dev/null || true
    open "$APP_DIR"
fi
