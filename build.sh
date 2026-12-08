#!/bin/sh
# Builds build/Kritzelglas.app. Signs with the first developer certificate so the
# Screen Recording permission survives new builds (ad hoc otherwise).
set -eu
cd "$(dirname "$0")"
swift build -c release "$@"
app=build/Kritzelglas.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
# Layered icon: macOS derives the Dark, Clear and Tinted styles from it.
xcrun actool AppIcon.icon --compile "$app/Contents/Resources" --app-icon AppIcon --platform macosx \
    --minimum-deployment-target 14.0 --output-partial-info-plist build/icon.plist >/dev/null
cp "$(swift build -c release "$@" --show-bin-path)/Kritzelglas" "$app/Contents/MacOS/"
cp Info.plist "$app/Contents/"
cp -R Resources/*.lproj "$app/Contents/Resources/"
cp .build/checkouts/KeyboardShortcuts/license "$app/Contents/Resources/KeyboardShortcuts-license.txt"
identity=${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/"/{print $2; exit}')}
codesign --force --sign "${identity:--}" "$app"
echo "$app"
