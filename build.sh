#!/bin/zsh
# Builds dist/Sleepy Mac.dmg: universal (Apple silicon + Intel), macOS 14+, ad hoc signed.
#   ./build.sh
# No Xcode project: swiftc only. The build runs in a neutral temporary folder, so no local path ends up
# in the binaries.
set -euo pipefail
ROOT="${0:A:h}"
APP_NAME="Sleepy Mac"
SDK="$(xcrun --show-sdk-path --sdk macosx)"
WORK="$(mktemp -d /private/tmp/sleepymac-build.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$WORK/src" "$WORK/tmp" "$WORK/obj"
cp -R "$ROOT"/{App,Resources} "$WORK/src/"
cd "$WORK/src"
export TMPDIR="$WORK/tmp"
FLAGS=(-O -wmo -parse-as-library -sdk "$SDK" -module-cache-path "$WORK/tmp/mc"
       -file-prefix-map "$WORK/src=." -file-prefix-map "$WORK=.")

PIDS=()
for ARCH in arm64 x86_64; do
  echo "== app ($ARCH)"
  xcrun swiftc $FLAGS -target "$ARCH-apple-macos14.0" -swift-version 5 -module-name SleepyMac \
    App/*.swift -framework AppKit -framework SceneKit -framework ServiceManagement -o "$WORK/obj/app-$ARCH" &
  PIDS+=($!)
done
for P in $PIDS; do wait $P; done

echo "== bundle"
APP="$WORK/dmg/$APP_NAME.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "$WORK/obj/app-arm64" "$WORK/obj/app-x86_64" -output "$APP/Contents/MacOS/SleepyMac"
strip -S -x "$APP/Contents/MacOS/SleepyMac"
cp Resources/App-Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
printf 'APPL????' > "$APP/Contents/PkgInfo"
chmod -R u=rwX,go=rX "$APP"
xattr -cr "$APP"

echo "== sign (ad hoc)"
codesign --force --sign - --timestamp=none --options runtime "$APP"
codesign --verify --deep --strict "$APP"
lipo -info "$APP/Contents/MacOS/SleepyMac"

echo "== disk image"
cp "Resources/How to install.txt" "$WORK/dmg/"
ln -s /Applications "$WORK/dmg/Applications"
xattr -cr "$WORK/dmg"
mkdir -p "$ROOT/dist"
DMG="$ROOT/dist/$APP_NAME.dmg"
rm -f "$DMG"
# makehybrid writes the volume itself, so the files inside carry no extended attributes from this Mac
# (hdiutil create -srcfolder copies them, including the com.apple.provenance stamp). It does set a
# Finder info block on every file, which codesign --strict rejects, so clear those in a writable copy.
hdiutil makehybrid -quiet -hfs -hfs-volume-name "$APP_NAME" -o "$WORK/hybrid.dmg" "$WORK/dmg"
hdiutil convert -quiet "$WORK/hybrid.dmg" -format UDRW -o "$WORK/rw.dmg"
mkdir -p "$WORK/mnt"
hdiutil attach -quiet -nobrowse -noautoopen -mountpoint "$WORK/mnt" "$WORK/rw.dmg"
find "$WORK/mnt" -mindepth 1 -exec xattr -s -d com.apple.FinderInfo {} \; 2>/dev/null || true
codesign --verify --deep --strict "$WORK/mnt/$APP_NAME.app"
hdiutil detach -quiet "$WORK/mnt"
hdiutil convert -quiet "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -o "$DMG"

# Optional local check, if present: fails the build when the disk image names whoever built it.
if [[ -x "$ROOT/scripts/privacy-scan.sh" ]]; then
  echo "== privacy scan"
  if ! "$ROOT/scripts/privacy-scan.sh" "$ROOT"; then
    rm -f "$DMG"
    echo "build FAILED: privacy scan found personal information (disk image deleted)"
    exit 1
  fi
fi
echo "built: $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
