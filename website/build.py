#!/usr/bin/env python3
"""Baut die Homepage kritzelglas.antonschachschal.de (Deutsch und Englisch) nach website/dist. Hochladen: website/deploy.sh"""
import plistlib
import shutil
from pathlib import Path

HERE = Path(__file__).parent
DIST = HERE / "dist"
URL = "https://kritzelglas.antonschachschal.de"
REPO = "https://github.com/antonscl/kritzelglas"
STAND = {"de": "30. Dezember 2026", "en": "30 December 2026"}
PAGES = {"start": {"de": "", "en": ""}, "privacy": {"de": "datenschutz", "en": "privacy"}, "imprint": {"de": "impressum", "en": "imprint"},
         "missing": {"de": "404", "en": "404"}}  # 404-Seite, eingebunden im Caddyfile (handle_errors)
VERSION = plistlib.loads((HERE.parent / "Info.plist").read_bytes())["CFBundleShortVersionString"]
DMG = HERE.parent / f"build/KritzelglasV{VERSION}.dmg"
SIZE = f"{DMG.stat().st_size / 1e6:.1f}"

LOGO = '<svg viewBox="200 180 624 640" aria-hidden="true"><path d="M288 736C330 530 490 360 720 300M520 270l216 26-40 214" fill="none" stroke="currentColor" stroke-width="96" stroke-linecap="round" stroke-linejoin="round"/></svg>'
ICONS = {
    "pen": '<path d="M12 3l4 8-2 9h-4l-2-9zM12 3v9"/>',
    "arrow": '<path d="M5 19L19 5M9 5h10v10"/>',
    "line": '<path d="M5 19L19 5"/>',
    "rect": '<rect x="3" y="6" width="18" height="12" rx="1.5"/>',
    "ellipse": '<circle cx="12" cy="12" r="8"/>',
    "text": '<path d="M5 7V5h14v2M12 5v14M9 19h6"/>',
}


def demo(t):
    tools = [("pen", "P", t("Stift", "Pen")), ("arrow", "A", t("Pfeil", "Arrow")), ("line", "L", t("Linie", "Line")),
             ("rect", "R", t("Rechteck", "Rectangle")), ("ellipse", "E", t("Ellipse", "Ellipse")), ("text", "T", "Text")]
    colors = [("#FF3B30", t("Rot", "Red")), ("#FFCC00", t("Gelb", "Yellow")), ("#34C759", t("Grün", "Green")),
              ("#007AFF", t("Blau", "Blue")), ("#000000", t("Schwarz", "Black")), ("#FFFFFF", t("Weiß", "White"))]
    press = lambda on: "true" if on else "false"
    tool_buttons = "".join(f'<button type="button" class="tool" data-tool="{n}" data-key="{k.lower()}" aria-label="{label}" aria-pressed="{press(n == "pen")}"><svg viewBox="0 0 24 24" aria-hidden="true">{ICONS[n]}</svg>{k}</button>' for n, k, label in tools)
    color_buttons = "".join(f'<button type="button" class="color" data-color="{c}" aria-label="{label}" aria-pressed="{press(i == 0)}" style="--c:{c}"><i></i></button>' for i, (c, label) in enumerate(colors))
    widths = "".join(f'<button type="button" class="width" data-width="{w}" aria-label="{t("Strichstärke", "Line width")} {w}" aria-pressed="{press(w == 6)}"><i style="width:{w + 3}px;height:{w + 3}px"></i></button>' for w in (1.5, 3, 6, 12))
    font = 'font-family="Shantell, system-ui, sans-serif" font-weight="700"'
    return f'''<div class="demo">
<div class="bar" role="toolbar" aria-label="{t("Zeichenleiste", "Drawing toolbar")}"><div class="group">{tool_buttons}</div><div class="group">{color_buttons}</div><div class="group">{widths}</div></div>
<div class="sheet"><svg id="flaeche" viewBox="0 0 620 420" tabindex="0" role="application" aria-label="{t("Zeichenfläche zum Ausprobieren", "Drawing area to try out")}" data-text="{t("Text eingeben", "Enter text")}">
<rect width="620" height="420" fill="#FFF8EC"/><rect x="400" width="220" height="420" fill="#FFD66B"/>
<g fill="#C8553D"><path d="M430 250h160l-14 -46h-132z"/><path d="M444 250h9v104h-9zM567 250h9v104h-9z"/></g>
<path d="M444 204h22l-3 46h-33zM488 204h22v46h-25zM532 204h22l8 46h-28z" fill="#FFF8EC"/>
<rect x="436" y="300" width="148" height="14" rx="3" fill="#7A3B2A"/><rect x="462" y="276" width="26" height="24" rx="3" fill="#3E7C6B"/><circle cx="516" cy="288" r="12" fill="#2F5D8C"/><rect x="540" y="284" width="22" height="16" rx="3" fill="#FFF8EC"/>
<g fill="#33261F"><text x="40" y="132" font-size="46" {font}>{t("Flohmarkt", "Flea market")}</text><text x="40" y="180" font-size="46" {font}>{t("im Hof", "in the yard")}</text>
<text x="40" y="228" font-size="21" font-family="Figtree, system-ui, sans-serif">{t("Samstag, 10 bis 16 Uhr", "Saturday, 10 am to 4 pm")}</text></g>
<rect x="40" y="342" width="{t(178, 170)}" height="46" rx="10" fill="#33261F"/><text x="62" y="371" font-size="18" font-weight="600" fill="#FFF8EC" font-family="Figtree, system-ui, sans-serif">{t("Stand anmelden", "Book a stall")}</text>
<g id="zeichnung">
<ellipse cx="{t(152, 165)}" cy="221" rx="{t(128, 140)}" ry="25" fill="none" stroke="#FF3B30" stroke-width="5"/>
<path d="M292 296L262.700 262.600M250 248L271.200 256.900L257.700 268.700Z" fill="#FF3B30" stroke="#FF3B30" stroke-width="5" stroke-linecap="round"/>
<text class="geschrieben" x="236" y="322" font-size="22" fill="#FF3B30">{t("jetzt bis 18 Uhr!", "now until 6 pm!")}</text>
</g></svg></div>
<p class="note"><span>{t("Probier es aus: Zeichne einfach auf das Plakat.", "Try it: just draw on the poster.")}</span><button type="button" id="zurueck">{t("Letzten Strich zurücknehmen", "Undo last stroke")}</button></p>
</div>'''


def start(t):
    requirements = t(f"Version {VERSION}, {SIZE.replace('.', ',')} MB, für macOS 14 oder neuer", f"Version {VERSION}, {SIZE} MB, for macOS 14 or later")
    button = f'<a class="button" href="/Kritzelglas.dmg" download>{t("Für den Mac laden", "Download for Mac")}</a>'
    more = [
        (t("Sechs Werkzeuge", "Six tools"), t("Stift, Pfeil, Linie, Rechteck, Ellipse und Text, jeweils mit einer Taste. Dazu sechs Farben, eine freie Farbe und vier Strichstärken.", "Pen, arrow, line, rectangle, ellipse and text, each on a single key. Plus six colours, a custom colour and four line widths.")),
        (t("Durchklicken", "Click through"), t("Mit <kbd>⌥⌘K</kbd> scrollst und klickst du in der App darunter weiter, deine Zeichnung bleibt stehen.", "Press <kbd>⌥⌘K</kbd> to scroll and click in the app underneath while your drawing stays.")),
        (t("Verlauf", "History"), t("Die letzten 20 Screenshots liegen in der Menüleiste. Ein Klick kopiert sie noch einmal.", "Your last 20 screenshots are in the menu bar. One click copies them again.")),
        (t("Volle Auflösung", "Full resolution"), t("Screenshots in Retina-Qualität, auch mit mehreren Bildschirmen.", "Retina-quality screenshots, with multiple displays too.")),
        (t("Unauffällig", "Out of the way"), t("Kein Symbol im Dock. Auch das in der Menüleiste kannst du ausblenden, die Kurzbefehle gehen weiter.", "No Dock icon. You can hide the one in the menu bar as well; the shortcuts keep working.")),
        (t("Was nicht geht", "What it can’t do"), t("Die Zeichnung klebt nicht am Inhalt: Wenn du scrollst, bleibt sie an ihrer Stelle. Im Bild landet nur das vorderste Fenster.", "The drawing does not stick to the content: if you scroll, it stays in place. Only the frontmost window ends up in the picture.")),
    ]
    items = "".join(f"<div><dt>{h}</dt><dd>{p}</dd></div>" for h, p in more)
    return f'''<section class="red hero"><div class="wrap hero-grid">
<div><h1>{t("Zeichne direkt auf deinen Bildschirm", "Draw right on your screen")}</h1>
<p class="lead">{t("Pfeil hin, Text dazu, fertig: Der Screenshot mit deinen Anmerkungen liegt in der Zwischenablage.", "Add an arrow, type a note, done: the screenshot with your annotations is on the clipboard.")}</p>
{button}
<p class="small">{requirements}. {t("Kostenlos für private Zwecke.", "Free for personal use.")}</p></div>
{demo(t)}
</div></section>

<section class="wrap" id="{t("so-gehts", "how")}"><h2>{t("Ein Kurzbefehl, zweimal gedrückt", "One shortcut, pressed twice")}</h2>
<ol class="steps">
<li><kbd>⌥⌘A</kbd><h3>{t("Leiste öffnen", "Open the toolbar")}</h3><p>{t("Du bleibst in deiner App. Kritzelglas legt sich wie eine Glasscheibe darüber.", "You stay in your app. Kritzelglas lies on top of it like a sheet of glass.")}</p></li>
<li><svg viewBox="0 0 150 60" aria-hidden="true"><path d="M8 42C22 8 40 8 44 30s18 24 30 2 24-22 28-4 14 18 34-8"/></svg><h3>{t("Zeichnen und schreiben", "Draw and type")}</h3><p>{t("Verzeichnet? <kbd>⌘Z</kbd> nimmt den letzten Strich zurück, <kbd>Esc</kbd> bricht ab.", "Slipped? <kbd>⌘Z</kbd> undoes the last stroke, <kbd>Esc</kbd> cancels.")}</p></li>
<li><kbd>⌥⌘A</kbd><h3>{t("Einfügen, wo du willst", "Paste it anywhere")}</h3><p>{t("Das Fenster samt Zeichnung ist kopiert. Mit <kbd>⌘V</kbd> landet es in der Mail oder im Chat.", "The window and your drawing are copied. <kbd>⌘V</kbd> drops them into an email or a chat.")}</p></li>
</ol></section>

<section class="wrap split" id="{t("funktionen", "features")}"><div><h2>{t("Klein, aber alles da", "Small, with all you need")}</h2>
<p>{t("Kritzelglas macht eine Sache und steht dir sonst nicht im Weg.", "Kritzelglas does one thing and otherwise stays out of your way.")}</p></div><dl>{items}</dl></section>

<section class="wrap split" id="{t("daten", "data")}"><div><h2>{t("Deine Screenshots bleiben bei dir", "Your screenshots stay with you")}</h2></div>
<div><p>{t("Kritzelglas braucht kein Konto und schickt keine Bilder weg. Der Verlauf liegt in einem Ordner auf deinem Mac, und du kannst ihn jederzeit leeren.", "Kritzelglas needs no account and never sends your pictures anywhere. The history sits in a folder on your Mac, and you can clear it at any time.")}</p>
<p>{t("Ins Internet geht die App nur, um hier nach einer neuen Version zu fragen. Das schaltest du in den Einstellungen ab.", "The app only goes online to ask this website for a new version. You can turn that off in the settings.")}</p>
<p><a href="{t("/de/datenschutz", "/en/privacy")}">{t("Datenschutzerklärung", "Privacy policy")}</a>, <a href="{REPO}" rel="noopener">{t("Quelltext auf GitHub", "source code on GitHub")}</a></p></div></section>

<section class="red download" id="download"><div class="wrap split">
<div><h2>{t("Kritzelglas laden", "Get Kritzelglas")}</h2><p>{requirements}, {t("für Apple-Chip und Intel.", "for Apple silicon and Intel.")}</p>{button}</div>
<ol class="install">
<li><span>{t("Öffne die geladene Datei und zieh Kritzelglas in den Ordner „Programme“.", "Open the downloaded file and drag Kritzelglas to your Applications folder.")}</span></li>
<li><span>{t("Öffne die App. Sie ist nicht von Apple geprüft, deshalb blockiert macOS den ersten Start. Wenn du ihr vertraust: Systemeinstellungen › Datenschutz &amp; Sicherheit › „Dennoch öffnen“.", "Open the app. It has not been checked by Apple, so macOS blocks the first launch. If you trust it: System Settings › Privacy &amp; Security › Open Anyway.")}</span></li>
<li><span>{t("Beim ersten ⌥⌘A fragt macOS nach der Bildschirmaufnahme. Erlaube sie, dann beende Kritzelglas und öffne es neu.", "On the first ⌥⌘A, macOS asks for Screen Recording. Allow it, then quit and reopen Kritzelglas.")}</span></li>
<li><span>{t("Neue Versionen meldet die App ab jetzt selbst. Nach einem Update musst du die Bildschirmaufnahme eventuell noch einmal erlauben.", "From now on, the app tells you about new versions. After an update you may have to allow Screen Recording again.")}</span></li>
</ol></div></section>'''


ADDRESS = "Anton Schachschal<br>Am Weidenbrunnen 32<br>30966 Hemmingen<br>"
MAIL = '<a href="mailto:kontakt@antonschachschal.de">kontakt@antonschachschal.de</a>'


def missing(t):
    return f'''<section class="red hero missing"><div class="wrap hero-grid">
<div><h1>{t("Diese Seite gibt es nicht", "This page does not exist")}</h1>
<p class="lead">{t("Vielleicht ist die Adresse falsch geschrieben oder die Seite wurde verschoben.", "The address may be misspelt or the page may have moved.")}</p>
<a class="button" href="/{t("de", "en")}/">{t("Zur Startseite", "Go to the home page")}</a></div>
<div class="sheet" aria-hidden="true"><svg viewBox="0 0 640 400"><text x="300" y="228" font-size="190">404</text>
<path d="M452 78C330 36 122 58 88 158c-30 92 118 134 252 124 124-10 206-66 182-140C500 76 372 52 236 72"/><path d="M458 344c44-3 70-26 80-66M508 294l31-19 17 32"/>
<text class="scribble" x="246" y="354" font-size="36">{t("hier war mal was?", "was something here?")}</text></svg></div>
</div></section>'''


def imprint(t):
    return f'''<div class="red legal-head"><div class="wrap legal"><h1>{t("Impressum", "Imprint")}</h1></div></div><article class="wrap legal">
<h2>{t("Angaben gemäß § 5 DDG", "Information according to § 5 DDG (German Digital Services Act)")}</h2>
<address>{ADDRESS}{t("Deutschland", "Germany")}</address>
<h2>{t("Kontakt", "Contact")}</h2><p>{t("E-Mail", "Email")}: {MAIL}</p>
<h2>{t("Verbraucherstreitbeilegung", "Consumer dispute resolution")}</h2>
<p>{t("Ich bin nicht bereit und nicht verpflichtet, an Streitbeilegungsverfahren vor einer Verbraucherschlichtungsstelle teilzunehmen.", "I am neither willing nor obliged to take part in dispute resolution proceedings before a consumer arbitration board.")}</p></article>'''


def privacy(t):
    return f'''<div class="red legal-head"><div class="wrap legal"><h1>{t("Datenschutzerklärung", "Privacy policy")}</h1></div></div><article class="wrap legal">
<p class="muted">{t("Stand: " + STAND["de"], "Last updated: " + STAND["en"] + ". The German version is authoritative.")}</p>
<p>{t("Diese Erklärung gilt für diese Website und für die Mac-App Kritzelglas. Kurz gesagt: Deine Screenshots und Zeichnungen bleiben auf deinem Mac, diese Website setzt keine Cookies, ich zähle ihre Besuche nur, wenn du zustimmst (Abschnitt 3).", "This policy covers this website and the Mac app Kritzelglas. In short: your screenshots and drawings stay on your Mac, this website sets no cookies; I only count its visits if you agree (section 3).")}</p>
<h2>1. {t("Verantwortlicher", "Controller")}</h2><address>{ADDRESS}{t("Deutschland", "Germany")}<br>{t("E-Mail", "Email")}: {MAIL}</address>

<h2>2. {t("Aufruf der Website und Download", "Visiting the website and downloading")}</h2>
<p>{t("Diese Website liegt auf einem Server in Deutschland, den Milan Ronnenberg IT Solutions (Kapellenstr. 19d, 30625 Hannover) in meinem Auftrag betreibt. Das Rechenzentrum gehört der STRATO GmbH (Otto-Ostrowski-Straße 7, 10249 Berlin). Damit Seiten und Downloads bei dir ankommen, verarbeitet der Server während des Aufrufs deine IP-Adresse, den Zeitpunkt, die aufgerufene Adresse und die Spracheinstellung deines Browsers. Mit ihr wählt er auf der Startadresse zwischen Deutsch und Englisch.", "This website runs on a server in Germany that Milan Ronnenberg IT Solutions (Kapellenstr. 19d, 30625 Hannover, Germany) operates on my behalf. The data centre belongs to STRATO GmbH (Otto-Ostrowski-Straße 7, 10249 Berlin, Germany). To deliver pages and downloads, the server processes your IP address, the time, the requested address and your browser’s language setting during the request. It uses the language setting to choose between German and English on the start address.")}</p>
<p>{t("Ich selbst speichere keine Zugriffsprotokolle, Downloads zähle ich nicht. Bei technischen Fehlern kann der Server Zeitpunkt, angefragte Adresse und Fehlermeldung, unter Umständen auch die IP-Adresse, festhalten. Diese Einträge nutze ich nur zur Fehlersuche und lösche sie, sobald sie dafür nicht mehr nötig sind.", "I do not store access logs myself and do not count downloads. In case of technical errors, the server may record the time, requested address and error message, and possibly the IP address. I use these entries only for troubleshooting and delete them once they are no longer needed for that.")}</p>
<p>{t("Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO. Mein berechtigtes Interesse ist der sichere Betrieb der Website. Ohne diese Daten lässt sich die Seite technisch nicht ausliefern.", "The legal basis is Art. 6(1)(f) GDPR. My legitimate interest is the secure operation of the website. Without this data the page cannot technically be delivered.")}</p>

<h2>3. {t("Keine Cookies, eigene Besucherstatistik", "No cookies, my own visitor statistics")}</h2>
<p>{t("Die Website setzt keine Cookies und speichert in deinem Browser nur deine Entscheidung zur Besucherstatistik. Schriften, Bilder und Skripte kommen vom selben Server, nichts wird von anderen Anbietern geladen. Was du auf der Startseite zeichnest, bleibt in deinem Browser und ist weg, sobald du die Seite schließt.", "The website sets no cookies and stores only your decision about visitor statistics in your browser. Fonts, images and scripts come from the same server; nothing is loaded from other providers. What you draw on the home page stays in your browser and is gone when you close the page.")}</p>
<p>{t("Beim ersten Besuch fragt die Website, ob dein Besuch gezählt werden darf. Nur wenn du zustimmst, zähle ich die Aufrufe mit der Software Umami. So sehe ich, wie oft die Website besucht wird und welche Seiten gefragt sind. Lehnst du ab, wird nichts gezählt und nichts aus deinem Gerät ausgelesen. Sie läuft auf meinem eigenen Server in Deutschland. Der Server der Website reicht die Zählung nur dorthin weiter, sonst gehen die Daten an niemanden. Gespeichert werden: aufgerufene Seite und Zeitpunkt, die zuvor besuchte Seite (Referrer), Browser, Betriebssystem, Art des Geräts, Bildschirmgröße, Sprache sowie der ungefähre Ort (Land, Region, Stadt). Dazu kommen der Titel der Seite und Zusätze in der Adresse, zum Beispiel aus Werbelinks. Bildschirmgröße und Sprache liest ein kleines Skript aus deinem Browser aus.", "On your first visit, the website asks whether your visit may be counted. Only if you agree do I count page views with the software Umami. This shows how often the website is visited and which pages people look at. If you decline, nothing is counted and nothing is read from your device. It runs on my own server in Germany. The website’s server only passes the count on to it, and the data goes to nobody else. It stores: the page viewed and the time, the previously visited page (referrer), browser, operating system, type of device, screen size, language and the approximate location (country, region, city). It also stores the page title and additions to the address, for example from advertising links. A small script reads the screen size and language from your browser.")}</p>
<p>{t("Den Ort leitet der Server aus deiner IP-Adresse ab. Außerdem berechnet er aus der IP-Adresse und Angaben zum Browser eine Kennung, damit mehrere Aufrufe als ein Besuch zählen. Sie ändert sich jeden Monat. Innerhalb eines Monats kann ich erkennen, dass derselbe Browser wiederkommt. Die IP-Adresse selbst speichert die Statistik nicht, und ich kann aus der Kennung nicht ablesen, wer du bist.", "The server derives the location from your IP address. From the IP address and details about the browser it also calculates an identifier so that several page views count as one visit. It changes every month. Within a month, I can tell that the same browser has returned. The statistics do not store the IP address itself, and I cannot tell from the identifier who you are.")}</p>
<p>{t("Rechtsgrundlage ist deine Einwilligung (§ 25 Abs. 1 TDDDG für das Auslesen aus deinem Browser, Art. 6 Abs. 1 lit. a DSGVO für die Statistik). Sie ist freiwillig, und du kannst sie jederzeit unten auf jeder Seite unter „Cookie-Einstellungen“ widerrufen. Was bis dahin gezählt wurde, bleibt rechtmäßig. Bist du unter 16, brauchst du die Zustimmung deiner Eltern. Einzelne Aufrufe lösche ich nach 12 Monaten, in Sicherungskopien stehen sie etwa einen Monat länger. Deine Entscheidung merkt sich nur dein Browser, 12 Monate lang; danach fragt die Website wieder (§ 25 Abs. 2 Nr. 2 TDDDG). Sendet dein Browser „Do Not Track“ oder „Global Privacy Control“, gilt das als Nein, und du wirst nicht gefragt.", "The legal basis is your consent (Section 25(1) TDDDG for reading from your browser, Art. 6(1)(a) GDPR for the statistics). It is voluntary, and you can withdraw it at any time at the bottom of every page under “Cookie settings”. Anything counted until then remains lawful. If you are under 16, you need your parents’ consent. I delete individual page views after 12 months; they remain in backups for about one month longer. Only your browser remembers your decision, for 12 months; after that the website asks again (Section 25(2) no. 2 TDDDG). If your browser sends “Do Not Track” or “Global Privacy Control”, this counts as a no and you are not asked.")}</p>

<h2>4. {t("Die App Kritzelglas", "The Kritzelglas app")}</h2>
<p>{t("Kritzelglas nimmt den Bildschirm nur auf, wenn du es mit dem Kurzbefehl oder im Menü auslöst. Der Screenshot mit deiner Zeichnung kommt in die Zwischenablage, und die letzten 20 speichert die App im Ordner ~/Library/Application Support/Kritzelglas/History auf deinem Mac. Mir sendet sie davon nichts, ich habe keinen Zugriff darauf. Je nach deinen Einstellungen können die Bilder in deinen Backups enthalten sein, etwa in Time Machine, und die Zwischenablage kann über Apples Handoff auf deinen anderen Geräten erscheinen.", "Kritzelglas only records the screen when you trigger it with the shortcut or from the menu. The screenshot with your drawing goes to the clipboard, and the app keeps the last 20 in the folder ~/Library/Application Support/Kritzelglas/History on your Mac. It sends none of this to me, and I have no access to it. Depending on your settings, the pictures may be included in your backups, such as Time Machine, and the clipboard may appear on your other devices via Apple’s Handoff.")}</p>
<h3>Updates</h3>
<p>{t("Einmal am Tag und wenn du es auslöst, fragt die App auf dieser Website nach, ob es eine neue Version gibt. Dabei fallen dieselben Daten an wie beim Aufruf der Website (Abschnitt 2), dazu die Versionsnummer von Kritzelglas. Angaben zu deinem Mac oder deinen Screenshots sendet sie nicht. In den Einstellungen schaltest du die automatische Suche ab.", "Once a day, and whenever you ask it to, the app asks this website whether a new version is available. This involves the same data as visiting the website (section 2), plus the version number of Kritzelglas. It sends no details about your Mac or your screenshots. You can turn off the automatic check in the settings.")}</p>
<h3>{t("Daten löschen", "Deleting data")}</h3>
<p>{t("Mit „Verlauf leeren“ im Menü löschst du alle gespeicherten Screenshots. Willst du alles entfernen, lösche die App und den Ordner ~/Library/Application Support/Kritzelglas.", "“Clear History” in the menu deletes all stored screenshots. To remove everything, delete the app and the folder ~/Library/Application Support/Kritzelglas.")}</p>

<h2>5. {t("Kontakt per E-Mail", "Contact by email")}</h2>
<p>{t("Wenn du mir schreibst, verarbeite ich deine E-Mail-Adresse, deinen Namen und den Inhalt, um zu antworten. Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO, mein berechtigtes Interesse ist die Bearbeitung deiner Anfrage; bei Anfragen zu einem Vertrag Art. 6 Abs. 1 lit. b DSGVO.", "If you write to me, I process your email address, your name and the content in order to reply. The legal basis is Art. 6(1)(f) GDPR, my legitimate interest being to handle your enquiry; for enquiries about a contract, Art. 6(1)(b) GDPR.")}</p>
<p>{t("Mein Postfach läuft über iCloud Mail. Anbieter in der EU ist Apple Distribution International Ltd., Hollyhill Industrial Estate, Hollyhill, Cork, Irland. Dabei können Daten an Apple Inc. in den USA übermittelt werden, nach Angaben von Apple auf Grundlage von Standardvertragsklauseln (Art. 46 Abs. 2 lit. c DSGVO). Ich lösche Nachrichten, sobald die Anfrage erledigt ist, außer gesetzliche Aufbewahrungspflichten verlangen eine längere Speicherung.", "My mailbox runs on iCloud Mail. The provider in the EU is Apple Distribution International Ltd., Hollyhill Industrial Estate, Hollyhill, Cork, Ireland. Data may be transferred to Apple Inc. in the USA, according to Apple on the basis of standard contractual clauses (Art. 46(2)(c) GDPR). I delete messages once the enquiry is settled, unless statutory retention obligations require longer storage.")}</p>

<h2>6. {t("Deine Rechte", "Your rights")}</h2>
<p>{t("Du hast das Recht auf Auskunft (Art. 15 DSGVO), Berichtigung (Art. 16), Löschung (Art. 17), Einschränkung der Verarbeitung (Art. 18) und Datenübertragbarkeit (Art. 20). Eine E-Mail genügt.", "You have the right of access (Art. 15 GDPR), rectification (Art. 16), erasure (Art. 17), restriction of processing (Art. 18) and data portability (Art. 20). An email is enough.")}</p>
<p><strong>{t("Widerspruchsrecht: Verarbeitungen auf Grundlage von Art. 6 Abs. 1 lit. f DSGVO kannst du aus Gründen, die sich aus deiner besonderen Situation ergeben, jederzeit widersprechen (Art. 21 DSGVO).", "Right to object: you can object at any time, on grounds relating to your particular situation, to processing based on Art. 6(1)(f) GDPR (Art. 21 GDPR).")}</strong></p>
<p>{t("Du kannst dich außerdem bei einer Datenschutz-Aufsichtsbehörde beschweren (Art. 77 DSGVO), zum Beispiel beim Landesbeauftragten für den Datenschutz Niedersachsen, Prinzenstraße 5, 30159 Hannover.", "You can also lodge a complaint with a data protection authority (Art. 77 GDPR), for example the State Commissioner for Data Protection of Lower Saxony, Prinzenstraße 5, 30159 Hannover, Germany.")}</p>
<p>{t("Automatisierte Entscheidungen im Sinne von Art. 22 DSGVO gibt es nicht.", "There is no automated decision-making within the meaning of Art. 22 GDPR.")}</p></article>'''


def page(key, lang):
    t = lambda de, en: de if lang == "de" else en
    title, text = {
        "start": (t("Kritzelglas – auf dem Mac-Bildschirm zeichnen und Screenshots beschriften", "Kritzelglas – draw on your Mac screen and annotate screenshots"), t("Kleine Mac-App: Kurzbefehl drücken, auf den Bildschirm zeichnen, und der Screenshot mit deinen Anmerkungen liegt in der Zwischenablage.", "A tiny Mac app: press a shortcut, draw on your screen, and the screenshot with your annotations is on the clipboard.")),
        "privacy": (t("Datenschutzerklärung – Kritzelglas", "Privacy policy – Kritzelglas"), t("Welche Daten Kritzelglas und diese Website verarbeiten.", "Which data Kritzelglas and this website process.")),
        "imprint": (t("Impressum – Kritzelglas", "Imprint – Kritzelglas"), t("Anbieterkennzeichnung für Kritzelglas.", "Provider information for Kritzelglas.")),
        "missing": (t("Seite nicht gefunden – Kritzelglas", "Page not found – Kritzelglas"), t("Diese Seite gibt es nicht.", "This page does not exist.")),
    }[key]
    path = lambda l: f"/{l}/" if key == "missing" else f"/{l}/{PAGES[key][l]}"
    other = t("en", "de")
    body = {"start": start, "privacy": privacy, "imprint": imprint, "missing": missing}[key](t)
    current = lambda k: ' aria-current="page"' if k == key else ""
    links = '<meta name="robots" content="noindex">' if key == "missing" else f'''<link rel="canonical" href="{URL}{path(lang)}">
<link rel="alternate" hreflang="de" href="{URL}{path("de")}">
<link rel="alternate" hreflang="en" href="{URL}{path("en")}">'''
    # Auf der 404-Seite nicht zählen: Dort stünden sonst beliebige Adressen in der Statistik
    count = "" if key == "missing" else '<script defer src="/einwilligung.js?v=1" data-website-id="b8cd3b1f-ce0c-4f3b-b678-ad52c48c5341"></script>\n'
    return f'''<!DOCTYPE html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{text}">
{links}
<meta property="og:type" content="website">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{text}">
<meta property="og:url" content="{URL}{path(lang)}">
<meta property="og:image" content="{URL}/icon.png">
<meta name="color-scheme" content="light dark">
<meta name="theme-color" content="#CF2F28">
<link rel="icon" href="/icon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/icon.png">
<link rel="preload" href="/fonts/ShantellSans-Bold.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/style.css">
<script src="/seite.js" defer></script>
{count}</head>
<body>
<a class="skip" href="#inhalt">{t("Zum Inhalt springen", "Skip to content")}</a>
<header class="red"><div class="wrap top"><a class="logo" href="/{lang}/">{LOGO}Kritzelglas</a>
<nav aria-label="{t("Seite", "Site")}"><a class="wide" href="/{lang}/#{t("so-gehts", "how")}">{t("So geht’s", "How it works")}</a><a class="wide" href="/{lang}/#{t("funktionen", "features")}">{t("Funktionen", "Features")}</a><a class="wide" href="/{lang}/#{t("daten", "data")}">{t("Deine Daten", "Your data")}</a><a href="/{lang}/#download">Download</a><a href="{path(other)}" lang="{other}" hreflang="{other}">{t("English", "Deutsch")}</a></nav></div></header>
<main id="inhalt">{body}</main>
<footer class="red{"" if key in ("start", "missing") else " alone"}"><div class="wrap"><p>© 2026 Anton Schachschal</p><nav aria-label="{t("Rechtliches", "Legal")}"><a href="/{lang}/{PAGES["privacy"][lang]}"{current("privacy")}>{t("Datenschutz", "Privacy")}</a><a href="/{lang}/{PAGES["imprint"][lang]}"{current("imprint")}>{t("Impressum", "Imprint")}</a></nav></div></footer>
</body>
</html>
'''


shutil.rmtree(DIST, ignore_errors=True)
for lang in ("de", "en"):
    (DIST / lang).mkdir(parents=True)
    for key, names in PAGES.items():
        (DIST / lang / f"{names[lang] or 'index'}.html").write_text(page(key, lang), encoding="utf-8")
shutil.copytree(HERE / "fonts", DIST / "fonts")
for name in ("style.css", "seite.js", "einwilligung.js", "icon.svg", "icon.png"):
    shutil.copy(HERE / name, DIST)
print(f"Gebaut: {DIST}")
