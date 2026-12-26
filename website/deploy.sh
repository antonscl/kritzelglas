#!/bin/sh
# Lädt die Homepage auf den Homeserver, mit --app zusätzlich das gebaute DMG und die Update-Datei (vorher ./dmg.sh).
set -eu
cd "$(dirname "$0")/.."
site=https://kritzelglas.antonschachschal.de
host=homeserver
dir=coding/kritzelglas-website
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
build=$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' Info.plist)
dmg=KritzelglasV$version.dmg
python3 website/build.py
if [ "${1:-}" = --app ]; then
    grep -q "<sparkle:version>$build</sparkle:version>" build/appcast.xml && grep -q "/$dmg\"" build/appcast.xml ||
        { echo "build/appcast.xml gehört nicht zu Version $version ($build): erst ./dmg.sh" >&2; exit 1; }
    sign=.build/artifacts/sparkle/Sparkle/bin/sign_update
    signature=$(sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p' build/appcast.xml)
    "$sign" --account kritzelglas --verify build/appcast.xml
    "$sign" --account kritzelglas --verify "build/$dmg" "$signature"
    # Erst die App, dann die Update-Datei: Sie darf nie auf etwas zeigen, das noch nicht da ist.
    rsync -t "build/$dmg" "$host:$dir/"
    ssh "$host" "cd $dir && chmod 644 $dmg && cp $dmg .neu && mv .neu Kritzelglas.dmg"
    rsync -t build/appcast.xml "$host:$dir/"
fi
rsync -rt --delete --exclude '*.dmg' --exclude appcast.xml website/dist/ "$host:$dir/"
[ "${1:-}" != --app ] || [ "$(curl -fsS "$site/Kritzelglas.dmg" | shasum -a 256)" = "$(shasum -a 256 < "build/$dmg")" ] ||
    { echo "Das DMG auf der Homepage stimmt nicht" >&2; exit 1; }
echo "Online: $site"
