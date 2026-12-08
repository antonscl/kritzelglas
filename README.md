# Kritzelglas

Menüleisten-App für macOS: Hotkey drücken, direkt auf den Bildschirm zeichnen, Hotkey erneut drücken, und der Screenshot des aktuellen Fensters samt Anmerkungen liegt in der Zwischenablage.

## Bauen und starten

```sh
./build.sh && open build/Kritzelglas.app
```

Braucht macOS 14+ und Xcode. Beim ersten Hotkey fragt macOS nach der Berechtigung „Bildschirmaufnahme“; nach dem Erlauben die App einmal beenden und neu starten.

## Bedienung

| Taste | Wirkung |
|---|---|
| ⌥⌘A | Zeichnen starten / Screenshot in die Zwischenablage |
| ⌥⌘K | Zwischen Zeichnen und Durchklicken umschalten |
| P A L R E T | Stift, Pfeil, Linie, Rechteck, Ellipse, Text |
| ↩ / ⇧↩ | Text abschließen / neue Zeile |
| ⌘Z | Letztes Element rückgängig |
| Esc | Abbrechen, Zwischenablage bleibt unverändert |

- Die Zeichnung klebt nicht am Inhalt: Beim Scrollen bleiben die Striche stehen.
- Im Durchklick-Modus gehören Tastatur und Maus der App darunter (auch Esc und ⌘Z).
- Aufgenommen wird nur das vorderste Fenster der aktiven App; was außerhalb gezeichnet ist, wird abgeschnitten. Ohne Fenster (leerer Schreibtisch) kommt der ganze Bildschirm ins Bild.
- Der Verlauf (letzte 20) liegt im Menüleisten-Icon, die Bilder in `~/Library/Application Support/Kritzelglas/History`.

## Test

```sh
swift run Kritzelglas --selftest
```
