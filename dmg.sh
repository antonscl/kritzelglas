#!/bin/sh
# Builds build/KritzelglasV<version>.dmg (Apple Silicon and Intel). The version is in Info.plist.
# Finder arranges the window, so macOS may ask once to let the terminal control Finder.
set -eu
cd "$(dirname "$0")"
volume=/Volumes/Kritzelglas
[ ! -e "$volume" ] || { echo "Eject $volume first." >&2; exit 1; }
# Ad hoc: a developer certificate would put its owner's email address into the download.
SIGN_IDENTITY=- ./build.sh --arch arm64 --arch x86_64
dmg="build/KritzelglasV$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist).dmg"
stage=$(mktemp -d)
trap '[ ! -e "$volume" ] || hdiutil detach "$volume" -quiet; rm -rf "$stage"' EXIT

mkdir -p "$stage/root/.background"
cp -R build/Kritzelglas.app "$stage/root/"
ln -s /Applications "$stage/root/Applications"
swift dmg-background.swift "$stage"
tiffutil -cathidpicheck "$stage/1x.png" "$stage/2x.png" -out "$stage/root/.background/background.tiff"

hdiutil create -volname Kritzelglas -srcfolder "$stage/root" -fs HFS+ -format UDRW "$stage/rw.dmg"
hdiutil attach "$stage/rw.dmg" -noautoopen -quiet
osascript <<'APPLESCRIPT'
tell application "Finder"
    tell disk "Kritzelglas"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set bounds of container window to {200, 120, 860, 572}
        set options to icon view options of container window
        set arrangement of options to not arranged
        set icon size of options to 160
        set text size of options to 14
        set background picture of options to file ".background:background.tiff"
        set position of item "Kritzelglas.app" of container window to {165, 190}
        set position of item "Applications" of container window to {495, 190}
        close
        open
        delay 2
        close
    end tell
end tell
APPLESCRIPT
sync
hdiutil detach "$volume" -quiet
hdiutil convert "$stage/rw.dmg" -format UDZO -ov -o "$dmg"
echo "$dmg"
