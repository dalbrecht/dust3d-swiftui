#!/usr/bin/env bash
# Build the editor for Apple Silicon and Intel, sign it, and pack it as a DMG.
#   DUST3D_SIGNING_IDENTITY  "Developer ID Application: ..." identity. Without it the app is ad-hoc signed.
#   DUST3D_NOTARY_PROFILE    notarytool keychain profile. Needs a signing identity.
#   DUST3D_BUILD_NUMBER      CFBundleVersion, default 1.
#   DUST3D_RELEASE_OUTPUT_DIR  Folder for the DMG and its checksum, default dist/release.
set -euo pipefail
VERSION="${1:-}"
BUILD_NUMBER="${DUST3D_BUILD_NUMBER:-1}"
IDENTITY="${DUST3D_SIGNING_IDENTITY:--}"
NOTARY_PROFILE="${DUST3D_NOTARY_PROFILE:-}"
if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$BUILD_NUMBER" =~ ^[1-9][0-9]*$ ]]; then
    echo "usage: $0 MAJOR.MINOR.PATCH (DUST3D_BUILD_NUMBER must be a positive whole number)" >&2
    exit 2
fi
if [ -n "$NOTARY_PROFILE" ] && [ "$IDENTITY" = "-" ]; then
    echo "DUST3D_NOTARY_PROFILE needs DUST3D_SIGNING_IDENTITY: Apple rejects ad-hoc signatures." >&2
    exit 2
fi
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="${DUST3D_RELEASE_OUTPUT_DIR:-$ROOT_DIR/dist/release}"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/dust3d-release.XXXXXX")"
MOUNT_DIR="$WORK_DIR/mount"
cleanup() {
    if [ -d "$MOUNT_DIR" ]; then hdiutil detach -quiet "$MOUNT_DIR" || true; fi
    rm -rf "$WORK_DIR"
}
trap cleanup EXIT
cd "$ROOT_DIR"

ARCHITECTURES=(arm64 x86_64)
for arch in "${ARCHITECTURES[@]}"; do
    DUST3D_TARGET_ARCH="$arch" DUST3D_PACKAGE_CONFIGURATION=release \
        DUST3D_APP_OUTPUT_DIR="$WORK_DIR/$arch" DUST3D_ARCHIVE_OUTPUT_DIR="$WORK_DIR/$arch-archive" \
        ./script/build_and_run.sh --editor --build-only
done

STAGE_DIR="$WORK_DIR/stage"
APP="$STAGE_DIR/Dust3DEditor.app"
mkdir -p "$STAGE_DIR"
cp -R "$WORK_DIR/arm64/Dust3DEditor.app" "$APP"
EXTENSIONS=(Dust3DQuickLookExtension Dust3DThumbnailExtension)
BINARIES=(Contents/MacOS/Dust3DEditor)
for name in "${EXTENSIONS[@]}"; do
    BINARIES+=("Contents/PlugIns/$name.appex/Contents/MacOS/$name")
done
for binary in "${BINARIES[@]}"; do
    lipo -create "$WORK_DIR/arm64/Dust3DEditor.app/$binary" "$WORK_DIR/x86_64/Dust3DEditor.app/$binary" -output "$APP/$binary"
    lipo "$APP/$binary" -verify_arch "${ARCHITECTURES[@]}"
done

# macOS expects an app and its extensions to carry the same version.
python3 -B - "$VERSION" "$BUILD_NUMBER" "$APP" "${EXTENSIONS[@]}" <<'PY'
from pathlib import Path
import plistlib
import sys
version, build, app, *extensions = sys.argv[1:]
for bundle in [Path(app), *(Path(app) / 'Contents/PlugIns' / (name + '.appex') for name in extensions)]:
    path = bundle / 'Contents/Info.plist'
    metadata = plistlib.loads(path.read_bytes())
    metadata.update(CFBundleShortVersionString=version, CFBundleVersion=build)
    path.write_bytes(plistlib.dumps(metadata))
PY

SIGN=(codesign --force --options runtime --sign "$IDENTITY")
if [ "$IDENTITY" != "-" ]; then SIGN+=(--timestamp); fi
xattr -cr "$APP"
# Nested code first: signing the app seals the signatures of its extensions.
for name in "${EXTENSIONS[@]}"; do
    "${SIGN[@]}" --entitlements "$ROOT_DIR/assets/macos-file-previews/FilePreview.entitlements" "$APP/Contents/PlugIns/$name.appex"
done
"${SIGN[@]}" "$APP"
codesign --verify --deep --strict "$APP"
./script/check_file_preview_bundles.sh "$APP"

ln -s /Applications "$STAGE_DIR/Applications"
DMG_NAME="Dust3D-Editor-$VERSION.dmg"
DMG="$WORK_DIR/$DMG_NAME"
hdiutil create -quiet -volname "Dust3D Editor $VERSION" -srcfolder "$STAGE_DIR" -fs HFS+ -format UDZO "$DMG"
if [ "$IDENTITY" != "-" ]; then codesign --force --timestamp --sign "$IDENTITY" "$DMG"; fi
if [ -n "$NOTARY_PROFILE" ]; then
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
    xcrun stapler validate "$DMG"
fi

# Check what a person downloads: open the image and export a model with the app inside it.
mkdir "$MOUNT_DIR"
hdiutil attach -quiet -readonly -nobrowse -mountpoint "$MOUNT_DIR" "$DMG"
PACKAGED_APP="$MOUNT_DIR/Dust3DEditor.app"
codesign --verify --deep --strict "$PACKAGED_APP"
for arch in "${ARCHITECTURES[@]}"; do
    if ! arch "-$arch" /usr/bin/true 2>/dev/null; then
        echo "Skipping the $arch launch check: this Mac cannot run $arch programs." >&2
        continue
    fi
    arch "-$arch" "$PACKAGED_APP/Contents/MacOS/Dust3DEditor" "$ROOT_DIR/Tests/Dust3DKitTests/Fixtures/Capsule.ds3" -o "$WORK_DIR/$arch.obj"
    awk '/^v /{vertices++} /^f /{faces++} END{exit !(vertices==42 && faces==48)}' "$WORK_DIR/$arch.obj"
    echo "$arch: the packaged app exported a model"
done
hdiutil detach -quiet "$MOUNT_DIR"
rmdir "$MOUNT_DIR" 2>/dev/null || true

mkdir -p "$OUTPUT_DIR"
mv -f "$DMG" "$OUTPUT_DIR/$DMG_NAME"
(cd "$OUTPUT_DIR" && shasum -a 256 "$DMG_NAME" > "$DMG_NAME.sha256")
if [ "$IDENTITY" = "-" ]; then
    echo "Ad-hoc signed: macOS blocks this download until the person allows it in Privacy & Security." >&2
fi
echo "$OUTPUT_DIR/$DMG_NAME"
