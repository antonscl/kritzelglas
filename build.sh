#!/bin/sh
# Baut build/Kritzelglas.app. Signiert mit dem ersten Entwicklerzertifikat, damit die
# Berechtigung „Bildschirmaufnahme“ neue Builds übersteht (sonst ad hoc).
set -eu
cd "$(dirname "$0")"
swift build -c release
app=build/Kritzelglas.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/Kritzelglas" "$app/Contents/MacOS/"
cp Info.plist "$app/Contents/"
identity=$(security find-identity -v -p codesigning | awk '/"/{print $2; exit}')
codesign --force --sign "${identity:--}" "$app"
echo "$app"
