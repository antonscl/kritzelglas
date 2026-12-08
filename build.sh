#!/bin/sh
# Baut build/Kritzelglas.app. Signiert mit dem ersten Entwicklerzertifikat, damit die
# Berechtigung „Bildschirmaufnahme“ neue Builds übersteht (sonst ad hoc).
set -eu
cd "$(dirname "$0")"
swift build -c release
app=build/Kritzelglas.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
# Ebenen-Icon: macOS leitet daraus die Stile Dunkel, Klar und Getönt ab.
xcrun actool AppIcon.icon --compile "$app/Contents/Resources" --app-icon AppIcon --platform macosx \
    --minimum-deployment-target 14.0 --output-partial-info-plist build/icon.plist >/dev/null
cp "$(swift build -c release --show-bin-path)/Kritzelglas" "$app/Contents/MacOS/"
cp Info.plist "$app/Contents/"
identity=$(security find-identity -v -p codesigning | awk '/"/{print $2; exit}')
codesign --force --sign "${identity:--}" "$app"
echo "$app"
