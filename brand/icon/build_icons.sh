#!/usr/bin/env bash
# Renders the Mote3D and Mote3D Viewer icons in Blender and updates assets/app-icons.
# Set BLENDER to use a Blender that is not in /Applications.
set -euo pipefail
BRAND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ICON_DIR="$(cd "$BRAND_DIR/../.." && pwd)/assets/app-icons"
BLENDER="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR:?}"' EXIT

xcrun swiftc -module-cache-path "$WORK_DIR/modules" "$BRAND_DIR/build_icons.swift" -o "$WORK_DIR/build_icons"

# Renders both drawings of one icon and writes its iconset and 1024-pixel PNG.
# One render at a time: several at once can run out of graphics memory.
build_icon() {
    local app="$1" size
    for size in large small; do
        "$BLENDER" -b --factory-startup --python-exit-code 1 --python "$BRAND_DIR/icon_scene.py" -- \
            "$app" "$size" "$WORK_DIR/$app-$size.png" 1024 > "$WORK_DIR/$app-$size.log" 2>&1 ||
            { cat "$WORK_DIR/$app-$size.log" >&2; exit 1; }
    done
    "$WORK_DIR/build_icons" "$WORK_DIR/$app-large.png" "$WORK_DIR/$app-small.png" \
        "$WORK_DIR/$app.iconset" "$BRAND_DIR/$app-1024.png"
}

# The .icns names are the SwiftPM product names, which build_and_run.sh looks for.
build_icon mote3d
iconutil -c icns "$WORK_DIR/mote3d.iconset" -o "$ICON_DIR/Dust3DEditor.icns"
build_icon viewer
iconutil -c icns "$WORK_DIR/viewer.iconset" -o "$ICON_DIR/Dust3DViewer.icns"
echo "Updated the icons in $ICON_DIR"
