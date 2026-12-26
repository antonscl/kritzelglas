# Kritzelglas

A tiny macOS menu bar app for drawing on top of any app. Press a hotkey, draw and type right on your screen, press it again, and a screenshot of the current window, including your annotations, is on the clipboard.

The interface is in German if your Mac is set to German, and in English otherwise.

## Features

- Pen, arrow, line, rectangle, ellipse and text
- Six quick colors plus a custom color, four sizes
- Click-through mode to scroll and click in the app underneath while your drawing stays
- Full Retina resolution, multiple monitors
- History of the last 20 screenshots in the menu bar
- Settings window when you open the app, where you can also hide the menu bar icon
- Looks for updates once a day, or via "Check for Updates…" in the menu
- Your screenshots and drawings stay on your Mac

## Shortcuts

| Key | Action |
|---|---|
| ⌥⌘A | Start drawing / copy the screenshot to the clipboard |
| ⌥⌘K | Switch between drawing and click-through |
| P A L R E T | Pen, arrow, line, rectangle, ellipse, text |
| ↩ / ⇧↩ | Finish text / new line |
| ⌘Z | Undo the last item |
| Esc | Cancel and leave the clipboard unchanged |

## Good to know

- The drawing does not stick to the content: if you scroll, your strokes stay where they are.
- In click-through mode, keyboard and mouse belong to the app underneath (including Esc and ⌘Z).
- Only the frontmost window of the active app is captured. Anything drawn outside of it is cut off. Without a window (empty desktop), the whole screen is captured.
- No icon in the menu bar? A menu bar manager such as Hidden Bar may be hiding it, or it is turned off in System Settings → Menu Bar. Open Kritzelglas again to reach its settings.
- Screenshots are stored in `~/Library/Application Support/Kritzelglas/History`.

## Install

Requires macOS 14 or later. Download it from https://kritzelglas.antonschachschal.de, open the DMG and drag Kritzelglas to Applications.

The app is not notarized, so macOS blocks the first launch: go to System Settings → Privacy & Security and click "Open Anyway".

On the first use of ⌥⌘A, macOS asks for the Screen Recording permission. After allowing it, quit and reopen the app. If an update or a differently signed build asks again although the entry is switched on, remove the old Kritzelglas entry in System Settings first.

## Build from source

Requires Xcode.

```sh
./build.sh && open build/Kritzelglas.app
swift run Kritzelglas --selftest
```

## Release

Raise both `CFBundleShortVersionString` and `CFBundleVersion` in `Info.plist` (updates only compare the second one), commit and push, then:

```sh
./dmg.sh
website/deploy.sh --app
```

That puts the DMG and `appcast.xml` on https://kritzelglas.antonschachschal.de, where the download button and the update check of installed apps find them. `website/deploy.sh` alone only updates the pages. `appcast.xml` is signed with a key in the keychain (Sparkle, account `kritzelglas`). Without that key, users have to install the next version by hand. The app itself is signed with a self-signed code signing certificate named `Kritzelglas` in the keychain; keep a backup, because with a new one users have to allow Screen Recording again.

## License

[PolyForm Noncommercial 1.0.0](LICENSE.md): you may read, use, modify and share Kritzelglas for noncommercial purposes. Selling it or using it commercially is not allowed.
