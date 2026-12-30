// Zweck: Fragt auf Antons eigenen Websites, ob der Besuch gezählt werden darf, und lädt das Zählskript von Umami erst nach „Einverstanden“ (§ 25 TDDDG).
// Quelle: Repo site-editor, zaehlung/einwilligung.js. Die Websites tragen je eine Kopie, Änderungen immer zuerst hier.
// Einbau: <script defer src="/einwilligung.js?v=1" data-website-id="…"></script>, mit data-wir statt „ich“. Den Link „Cookie-Einstellungen“ setzt das Skript
// selbst in den Fuß, hinter „Datenschutz“. Schicht: Website. Abhängigkeiten: keine.
(() => {
	const tag = document.currentScript, website = tag?.dataset.websiteId, wir = "wir" in (tag?.dataset ?? {});
	if (!website || window.top !== window) return; // in der Vorschau des Website-Editors weder fragen noch zählen
	const de = (document.documentElement.lang || "de").startsWith("de"), FASSUNG = 1, MERKER = "statistik-einwilligung", FRIST = 365 * 86_400_000;
	const T = de ? {
		titel: wir ? "Dürfen wir deinen Besuch zählen?" : "Darf ich deinen Besuch zählen?",
		was: `${wir ? "Wir möchten" : "Ich möchte"} wissen, wie oft diese Website besucht wird. Stimmst du zu, liest ein Skript Bildschirmgröße und Sprache aus deinem Browser aus. ${wir ? "Unser" : "Mein"} Server in Deutschland speichert dazu 12 Monate lang die aufgerufenen Seiten, woher du kommst, Browser, Gerät und den ungefähren Ort. Aus IP-Adresse und Browser berechnet er eine Kennung, die sich jeden Monat ändert. Es gibt keine Werbung, und die Daten bekommt kein anderer Anbieter für eigene Zwecke.`,
		frei: "Das ist freiwillig, die Website funktioniert auch ohne. Du kannst deine Wahl jederzeit unten auf der Seite unter „Cookie-Einstellungen“ ändern. Rechtsgrundlage: § 25 Abs. 1 TDDDG und Art. 6 Abs. 1 lit. a DSGVO. Bist du unter 16, lehne bitte ab oder frag vorher deine Eltern.",
		nein: "Ablehnen", ja: "Einverstanden", link: "Cookie-Einstellungen", jetzt: { ja: "Zurzeit: einverstanden", nein: "Zurzeit: abgelehnt" },
	} : {
		titel: wir ? "May we count your visit?" : "May I count your visit?",
		was: `${wir ? "We" : "I"} would like to know how often this website is visited. If you agree, a script reads the screen size and language from your browser. ${wir ? "Our" : "My"} server in Germany also stores the pages viewed, where you came from, browser, device and approximate location for 12 months. From the IP address and browser it calculates an identifier that changes every month. There is no advertising, and no other provider receives the data for its own purposes.`,
		frei: "This is voluntary, the website works without it. You can change your choice at any time under “Cookie settings” at the bottom of the page. Legal basis: Section 25(1) TDDDG and Art. 6(1)(a) GDPR. If you are under 16, please decline or ask your parents first.",
		nein: "Decline", ja: "Agree", link: "Cookie settings", jetzt: { ja: "Currently: agreed", nein: "Currently: declined" },
	};

	// Die Entscheidung bleibt nur in diesem Browser. Nach 12 Monaten oder bei einer neuen Fassung der Frage wird wieder gefragt.
	const lesen = () => { try { const w = JSON.parse(localStorage.getItem(MERKER)); return w?.fassung === FASSUNG && Date.now() - w.am < FRIST ? w.wahl : null; } catch { return null; } };
	const merken = (wahl) => { try { localStorage.setItem(MERKER, JSON.stringify({ wahl, am: Date.now(), fassung: FASSUNG })); } catch { /* gesperrter Speicher: gilt nur für diese Seite */ } };
	let zaehlt = false;
	const zaehlen = () => {
		if (zaehlt) return;
		zaehlt = true;
		const s = document.createElement("script");
		s.src = "/_s/script.js"; s.dataset.websiteId = website;
		document.head.append(s);
	};

	let dialog;
	function fragen() {
		const vorher = lesen();
		if (!dialog) {
			const huelle = document.createElement("div"), innen = huelle.attachShadow({ mode: "open" }), stil = new CSSStyleSheet();
			// Beide Knöpfe sehen gleich aus: Keine Wahl darf hervorstechen
			stil.replaceSync(`:host { all: initial; color-scheme: light dark; }
				dialog { box-sizing: border-box; width: min(34rem, calc(100vw - 2rem)); max-height: calc(100dvh - 2rem); overflow: auto; margin: auto; padding: 1.5rem; border: 1px solid light-dark(#d3d3d8, #4a4a50); border-radius: 16px;
					background: light-dark(#fff, #1c1c1f); color: light-dark(#1b1b1f, #f3f3f5); font: 400 1rem/1.5 system-ui, sans-serif; }
				dialog::backdrop { background: rgb(0 0 0 / .6); }
				h2 { margin: 0 0 .75rem; font-size: 1.3rem; line-height: 1.25; } h2:focus { outline: none; }
				p { margin: 0 0 .75rem; font-size: .95rem; } .jetzt { font-weight: 600; } .jetzt:empty { display: none; }
				a { color: inherit; } .recht { display: flex; gap: 1rem; }
				.wahl { display: grid; grid-template-columns: 1fr 1fr; gap: .75rem; margin-top: 1.25rem; }
				button { min-height: 48px; padding: .6rem 1rem; border: 0; border-radius: 12px; background: light-dark(#1b1b1f, #f3f3f5); color: light-dark(#fff, #1b1b1f); font: 600 1rem/1.2 system-ui, sans-serif; cursor: pointer; }
				:is(button, a):focus-visible { outline: 3px solid light-dark(#1b1b1f, #f3f3f5); outline-offset: 3px; }
				@media (max-width: 24rem) { .wahl { grid-template-columns: 1fr; } }`);
			innen.adoptedStyleSheets = [stil];
			dialog = document.createElement("dialog");
			dialog.setAttribute("aria-labelledby", "titel");
			const neu = (art, text, klasse) => { const e = document.createElement(art); if (text) e.textContent = text; if (klasse) e.className = klasse; return e; };
			const titel = neu("h2", T.titel); titel.id = "titel"; titel.tabIndex = -1; titel.autofocus = true;
			const recht = neu("p", "", "recht"), wahl = neu("div", "", "wahl");
			for (const [muster, name] of [[/datenschutz|privacy/, de ? "Datenschutz" : "Privacy"], [/impressum|imprint/, de ? "Impressum" : "Legal notice"]]) { const l = link(muster); if (l) { const a = neu("a", name); a.href = l.href; recht.append(a); } }
			for (const w of ["nein", "ja"]) {
				const b = neu("button", T[w]); b.type = "button";
				b.addEventListener("click", () => {
					merken(w); dialog.dataset.fertig = "1"; dialog.close();
					if (w === "ja") zaehlen(); else if (zaehlt) location.reload(); // Widerruf: Das Zählskript ist erst nach dem Neuladen weg
				});
				wahl.append(b);
			}
			dialog.append(titel, neu("p", "", "jetzt"), neu("p", T.was), neu("p", T.frei), recht, wahl);
			// Ohne Entscheidung schließt sich die Frage nicht, auch nicht mit Escape
			dialog.addEventListener("cancel", (e) => { if (!dialog.dataset.fertig) e.preventDefault(); });
			dialog.addEventListener("close", () => { if (dialog.dataset.fertig) document.documentElement.style.overflow = ""; else dialog.showModal(); });
			innen.append(dialog); document.body.append(huelle);
		}
		dialog.querySelector(".jetzt").textContent = vorher ? T.jetzt[vorher] : "";
		if (vorher) dialog.dataset.fertig = "1"; else delete dialog.dataset.fertig;
		document.documentElement.style.overflow = "hidden";
		dialog.showModal();
	}
	const link = (muster) => [...document.querySelectorAll("footer a[href], a[href]")].filter((a) => a.origin === location.origin && muster.test(a.pathname)).at(-1);

	const start = () => {
		const vorlage = link(/datenschutz|privacy/);
		if (vorlage) {
			const a = vorlage.cloneNode(false);
			for (const n of ["aria-current", "id", "target", "rel"]) a.removeAttribute(n);
			a.href = "#cookie-einstellungen"; a.textContent = T.link; a.setAttribute("role", "button");
			a.addEventListener("click", (e) => { e.preventDefault(); fragen(); });
			a.addEventListener("keydown", (e) => { if (e.key === " ") { e.preventDefault(); fragen(); } });
			vorlage.after(a);
		}
		const wahl = lesen();
		if (wahl === "ja") return zaehlen();
		// „Do Not Track“ und „Global Privacy Control“ sind schon ein Nein. Rechtstexte bleiben ohne Frage lesbar.
		if (wahl === "nein" || navigator.doNotTrack === "1" || navigator.globalPrivacyControl || /datenschutz|privacy|impressum|imprint|terms|hinweise|notes/.test(location.pathname)) return;
		fragen();
	};
	if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start); else start();
})();
