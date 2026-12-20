---
title: Leitstelle
sub: Betrieb überwachen, Fahrer informieren, Fahrplan pflegen
icon: 🖥️
c1: #1b5fd6
c2: #0b2a66
datei: Anleitung_Leitstelle
badges: Für Disponentinnen und Disponenten|PC, Tablet & iPhone-App|mit Rechten je Konto
---

# Was ist die Leitstelle?

Die **Leitstelle** ist das Programm für die Menschen, die den Betrieb **überwachen und steuern**. Sie läuft im Browser am PC (oder als App „Leitstelle“ auf iPhone/iPad).

Damit kannst du:

- **live sehen**, wo jedes Fahrzeug fährt und ob es pünktlich ist,
- den Fahrern **Nachrichten und Durchsagen** schicken,
- **Fahrgäste informieren** (Störungsmeldungen erscheinen in der App, auf Monitoren und Innenanzeigen),
- auf Störungen reagieren: **Umleitung**, **Halt sperren**, **Fahrt kürzen**, **Ersatzverkehr (SEV)**, **Zusatzfahrt**,
- den **Fahrplan pflegen**: Linien, Haltestellen, Kurse, Fahrzeuge,
- **Fahrzeuge einteilen** (welcher Wagen fährt welchen Kurs),
- **auswerten**: Pünktlichkeit, Fahrtnachweis, Excel und PDF,
- **einstellen**: Konten, Rechte und Zusatzfunktionen.

Alles, was du schickst, kommt sofort auf den **Fahrerterminals** in den Fahrzeugen an.

## Wörter, die du kennen solltest

Lage / Lagebild
: Die Hauptansicht mit Karte und allen Fahrzeugen.

Kurs / Umlauf
: Der „Arbeitstag“ eines Fahrzeugs: alle Fahrten nacheinander.

Fahrplanlage
: Wie viele Minuten ein Fahrzeug zu spät (+) oder zu früh (−) ist.

Terminal
: Das Tablet/Handy des Fahrers im Fahrzeug.

FAS
: Fahrgastinformation – die App und Webseite für Fahrgäste.

SEV
: Schienenersatzverkehr – Busse statt Bahn.

Funktion (Mod)
: Eine Zusatzfunktion, die der Admin je Unternehmen ein- oder ausschaltet. Neue Funktionen sind zuerst **aus**.

# Anmelden

1. Öffne die Leitstelle im Browser (oder die App „Leitstelle“).
2. Trage ein: **Benutzer**, **Passwort** und optional **Arbeitsplatz / Name** (z. B. „Platz 1“).
3. Klicke auf [[Anmelden]].
4. Wenn dein Konto **2-Faktor** hat: Gib den **6-stelligen Code** aus deiner Authenticator-App ein.

![Das Anmeldefenster](ls_login.png)

Die Anmeldung bleibt bis zu 14 Tage gespeichert. **Abmelden:** unten links [[Abmelden]] oder oben rechts auf deinen Namen → [[⎋ Abmelden]].

## Unternehmen wählen

Oben neben der Überschrift ist ein **Auswahlfeld** mit den Unternehmen.

- **Admins** sehen „Alle Unternehmen“ und jedes einzelne Unternehmen.
- **Normale Konten** sehen nur ihr eigenes Unternehmen.

> 💡 Viele Bereiche (Linien, Umläufe, Einteilung …) brauchen **ein** Unternehmen. Steht oben „Alle Unternehmen“, fragt die Leitstelle „Welches Unternehmen?“ – einfach eins anklicken.

## Wer darf was? (Rollen und Rechte)

Es gibt zwei Rollen:

- **Admin** – darf alles, in allen Unternehmen. Nur Admins verwalten Konten und schalten Funktionen frei.
- **Unternehmens-Benutzer** – sieht nur ein Unternehmen und darf nur, was ihm erlaubt wurde:

| Recht | Damit darfst du |
|---|---|
| Nachrichten & Störungsmeldungen senden | ✉ Nachricht, ⚡ Störfall, 🔊 Durchsage, Störungsmeldungen |
| Fahrzeuge steuern | Einteilung, Halt sperren, Zusatzfahrt, Fahrt kürzen/umleiten, Zwangsabmeldung |
| Stammdaten bearbeiten | Umleitungen, Baumaßnahmen, Linien, Haltestellen, Umläufe, Fahrzeuge |
| Sonderansagen verwalten | Bereich Ansagen |
| Unternehmens-Einstellungen | Terminal-Passwort, Werkstatt-Code, Datensicherung |
| Fahrzeugtechnik testen | Bereich Anzeigen (Zielanzeigen, IBIS) |

Das **Lagebild ansehen** darf jeder.

# Der Bildschirm im Überblick

**Links** ist die Leiste mit allen Bereichen, sortiert in Gruppen:

| Gruppe | Bereiche |
|---|---|
| BETRIEB | Lage, Umleitungen, Baumaßnahmen, SEV-Planung |
| PLANUNG | Linien, Haltestellen, Umläufe, Einteilung, Fahrzeuge |
| FAHRGASTINFO | Anzeigen, Ansagen |
| AUSWERTUNG | Qualität, Fahrtnachweis, Datenprüfung, Systemstatus |
| SYSTEM | Einstellungen |

(Auf dem Handy sind unten nur Lage, Linien, Umläufe, Fahrzeuge – alles andere unter **„Mehr“**.)

**Oben** stehen von links nach rechts:

- der Name des Bereichs und das **Unternehmen**,
- **Kennzahlen**: Konflikte, Fahrzeuge, Terminals, Pünktlich, Ø Abweichung, über 5 min,
- **„● Live“** (verbunden) oder **„Offline“**,
- Knöpfe: 🚌 **SEV starten**, 🚨 **Großstörung**, 🔍 **Suchen** (Strg + K), **☰ Werkzeuge**,
- dein **Name** (Menü mit Design, Hell/Dunkel, Abmelden) und die **Uhr**.

> 💡 Ein **roter Punkt** bei „Systemstatus“ heißt: irgendwo gibt es eine Störung. Klick drauf, dort steht was.

# Lage – die Hauptansicht

Hier verbringst du die meiste Zeit. Die Lage hat drei Teile: **links die Fahrzeugliste**, **in der Mitte die Karte**, **rechts die Reiter** (Nachrichten, Störungen, Konflikte …).

![Die Lage: Fahrzeugliste, Karte und Nachrichten](ls_lage.png)

## Die Fahrzeugliste (links)

Jede Zeile ist **ein Fahrzeug**: Wagennummer, darunter der Zustand („● LIVE“, „⚠ OFFLINE“, „⏸ HINTERGRUND“), dann Linie, Ziel, Kurs und rechts ein **farbiges Kästchen mit der Verspätung** (z. B. „+1:04“).

Statt der Verspätung kann dort stehen: **Wende**, **Abf. 5:07** (Zeit bis zur Abfahrt), **Ende**, **Pause**, **ohne Li/Ku** oder **ohne Fahrplan**.

**Oben in der Liste:**

- Auswahl **„Alle Linien“** oder eine Linie,
- Suchfeld **„Wagen, Kurs, Ziel…“**,
- Schalter **„> 3 min“** – zeigt nur verspätete Fahrzeuge,
- Knöpfe [[✉ Nachricht]], [[⚡ Störfall]], [[🔊 Durchsage]], [[⛔ Halt sperren]], [[➕ Zusatzfahrt]].

## Was die Farben bedeuten

| Farbe | Bedeutung |
|---|---|
| 🟢 grün | pünktlich (bis 1 min zu früh und unter 3 min zu spät) |
| 🟡 gelb / orange | 3 bis 5 Minuten zu spät |
| 🔴 rot | mehr als 5 Minuten zu spät |
| 🔵 hellblau | mehr als 1 Minute **zu früh** |
| ⚪ grau | keine Angabe |

## Die Karte

- Fahrzeuge erscheinen als Schild „**Linie | Wagennummer Verspätung**“, z. B. „301 | Ü0131 +1“. Statt der Verspätung: **W** = Wende, **A** = abfahrbereit, **E** = Ende, **P** = Pause.
- Rechts oben: **Kartenart** (Karte, Nacht, Satellit, Gleisnetz …) und [[+]] [[−]] [[⤢]] (alles zeigen).
- Orange Linien mit „↪ Baustelle“ = aktive Umleitungen.
- **Klick auf ein Fahrzeug** öffnet das Fahrzeugfenster.

## Das Fahrzeugfenster

![Fahrzeug angeklickt: Angaben und Knöpfe](ls_fahrzeug.png)

Du siehst Unternehmen, **Fahrplanlage**, Kurs und Fahrt, Position, Geschwindigkeit, Fahrer, Folgefahrt und mehr. Darunter die Knöpfe – je nach Recht:

| Knopf | Wofür |
|---|---|
| [[✉ Nachricht]] | Nachricht nur an dieses Fahrzeug |
| [[⚡ Störfall]] | Störfall-Vorlage auslösen |
| [[◎ Folgen]] | Karte fährt mit dem Fahrzeug mit |
| [[🕘 Verlauf]] | wo es in der letzten Stunde war |
| [[✂ Kurz legen / Umleitung / Haltausfall]] | Fahrt kürzen, umleiten oder Halte auslassen |
| [[↩ Kurzwende]] | Fahrt vorzeitig wenden |
| [[✔ Abfahrbereitschaft quittieren]] | wenn der Fahrer es nicht schafft (Notfall) |
| [[🕹 Fernbedienung]] | das Terminal aus der Leitstelle bedienen |
| [[🔄 Neustart]] / [[🧹 Cache leeren]] | wenn das Terminal hängt |
| [[Zwangsabmeldung]] | Wagen am Terminal abmelden |

Darunter steht die Tabelle **SOLL | IST | +/− | HALTESTELLE**.

## Die Reiter rechts

| Reiter | Was drin ist |
|---|---|
| **Nachrichten** | alle gesendeten Nachrichten, „1/1 quittiert“, „Offen: …“ |
| **Störungen** | Störungsmeldungen für Fahrgäste |
| **Funk** | Sprechwünsche, Notrufe, Durchsagen (nur mit Sprechfunk) |
| **Konflikte** | Kurse, bei denen Wende- oder Pausenzeit nicht reicht |
| **Anschlüsse** | Umsteigepunkte der nächsten 30 Minuten |
| **Geräte** | Akku, Version, GPS aller Terminals |
| **Ereignisse** | Protokoll aller Ereignisse |

# Die wichtigsten Abläufe in der Lage

## Nachricht an Fahrer schicken

1. Klicke auf [[✉ Nachricht]] (oben in der Liste oder im Fahrzeugfenster).
2. Wähle den **Empfänger**: „Alle Fahrzeuge im Dienst“, „Linie(n)“ oder „Einzelne Fahrzeuge“.
3. Wähle die **Priorität**: „Normal“ oder „Hoch (Alarmton am Terminal)“.
4. Schreibe den **Text** – oder klicke einen Schnell-Text an.
5. Optional: Haken „🔊 im Fahrzeug als Durchsage sprechen“ – dann hören die Fahrgäste den Text.
6. Klicke auf [[Senden]]. Es erscheint „Nachricht gesendet“.

![Nachricht an Fahrpersonal](ls_nachricht.png)

Im Reiter **Nachrichten** siehst du dann, wer schon **quittiert** (gelesen) hat.

## Störungsmeldung für Fahrgäste

1. Rechts den Reiter **Störungen** öffnen.
2. Auf [[⚑ Neue Störungsmeldung]] klicken.
3. Ausfüllen: **Betroffene Linien** (keine Auswahl = alle), **Schwere** (Information, Warnung, Schwerwiegend), **Text**, optional **Details**.
4. Wählen, wo sie erscheint: „Fahrer + Innenanzeige“, „nur im FAS“ oder „nur Terminal und Innenanzeige“.
5. [[Veröffentlichen]].
6. Später: [[✎ Bearbeiten]] oder [[Beenden]] (dann verschwindet sie überall).

## Haltestelle sperren

1. [[⛔ Halt sperren]] klicken.
2. Haltestelle eingeben, optional Zeitraum „gilt ab / gilt bis“.
3. Text für die **Durchsage im Fahrzeug** prüfen.
4. [[⛔ Sperren]]. Aufheben unter „Aktive Sperren“ → [[Aufheben]].

## Eine Fahrt kürzen, umleiten oder Halte auslassen

1. Fahrzeug anklicken → [[✂ Kurz legen / Umleitung / Haltausfall]].
2. Art wählen: **Kurz legen** („Fahrt endet an …“), **Umleitung** (von Halt – bis Halt, Weg auf der Karte zeichnen) oder **Haltausfall** (Halte ankreuzen).
3. [[Senden]]. Das Terminal übernimmt es sofort mit Hinweiston.

## Sprechwunsch und Notruf (nur mit Sprechfunk)

- **Sprechwunsch:** Ton + „🗣 Sprechwunsch von Fzg …“. Im Reiter **Funk** → [[📞 Annehmen]] oder [[Ablehnen]]. Beenden mit [[Auflegen]].
- **Notruf:** rote Leiste „🚨 NOTRUF Fzg …“ und Alarmton alle 2,5 Sekunden. Sofort [[📞 Annehmen]], ggf. [[Fahrzeug zeigen]].
- **Durchsage an alle:** [[🎙 Durchsage an alle Fahrzeuge]] **gedrückt halten** und sprechen (max. 1 Minute).

> ⚠️ **Ton freigeben!** Der Browser spielt Töne erst nach einem Klick ab. Steht oben „🔇 Ton ist im Browser noch gesperrt – hier klicken …“, **sofort draufklicken** – sonst hörst du keinen Notruf-Alarm.

# Umleitungen und Baumaßnahmen

## Umleitung anlegen

1. Links **Umleitungen** → [[+ Umleitung]].
2. **Bezeichnung** eingeben, z. B. „Baustelle Hauptstraße“.
3. **Art** wählen:
   - „🚌 Nur eine Fahrt“ – gilt nur für die laufende Fahrt eines Wagens,
   - „⏱ Temporär (Stunden)“ – ab jetzt für 1 bis 12 Stunden,
   - „📅 Planmäßig“ – mit Datum, Wochentagen und Uhrzeit.
4. **Abschnitt** festlegen: Linie und Richtung, dann **Beginn** (letzter Halt vor der Umleitung) und **Ende** (erster Halt danach). Optional „Auch Gegenrichtung“.
5. **Weg einzeichnen:** Modus [[✏️ Umleitungsweg]] wählen und in die Karte klicken. Wähle „gerade“, „Straßenverlauf“ oder „Schienenverlauf“.
6. **Ersatzhaltestelle:** Modus [[🚏 Ersatzhaltestelle]] und in die Karte klicken, Namen eingeben.
7. [[Speichern]] – „gilt sofort für alle betroffenen Fahrten“.

![Umleitungen: Liste und Karte](ls_umleitungen.png)

Grau = normaler Weg, **rot gestrichelt** = Umleitung. [[↶ Letzten Punkt]] macht den letzten Klick rückgängig.

## Baumaßnahme anlegen

1. **Baumaßnahmen** → [[+ Baumaßnahme]].
2. Bezeichnung, Beginn, Ende, betroffene Linien, Hinweis.
3. „**Was passiert mit den Kursen?**“: „⛔ Alle Fahrten fallen aus“, „🚌 Ersatzverkehr mit Bussen (SEV)“ oder „ℹ Nur Hinweis an Fahrgäste“.
4. [[Speichern]].

# Ersatzverkehr und Linientrennung

## SEV schnell starten

1. Oben auf 🚌 [[SEV starten]].
2. Ausgefallener Zug / Linie, SEV-Buslinie, Grund, voraussichtlich bis, Wagen.
3. [[🚌 SEV starten]].

## SEV-Planung (längerer Ersatzverkehr)

1. **SEV-Planung** → [[＋ Neuer Plan]].
2. SEV-Linie, was ersetzt wird, Grund, Zeitraum, Verkehrstage, Wendezeit.
3. Unter **„⏱ Takt-Bereiche“** die Takte eintragen (z. B. Spitze 10 min, nachts 60 min) – oder [[Vorlage: Werktag mit Spitzen]].
4. Unter **„Strecke“** die Haltestellen eintragen.
5. Rechts siehst du sofort Fahrplan, Busbedarf und Umläufe.
6. [[① 🖨 Plan drucken / PDF]] → [[② ✅ Im System anlegen]] → optional [[③ 🎙 Ansagen erzeugen]].

## Linie trennen (wenn freigeschaltet)

1. **☰ Werkzeuge** → **✂ Linientrennung**.
2. Linie, Grund, „getrennt ab Halt“, „bis Halt“, Zeitraum.
3. Optional: „🚌 Ersatzverkehr mit Bussen“, „**SEV-Linie und -Kurse automatisch anlegen**“ (mit Takt) und „✉ Fahrer benachrichtigen und Störungsmeldung anlegen“.
4. [[✂ Linie trennen]]. Beenden unter „Eingetragene Trennungen“ → [[Jetzt beenden]]. Automatisch angelegte SEV-Kurse werden danach wieder gelöscht.

# Linien und Haltestellen

## Linie anlegen

1. Links **Linien** → [[+ Neue Linie]].
2. **Liniennummer**, **Verkehrsart**, **Bezeichnung**, **Farbe**.
3. [[+ Richtung]] → Name der Richtung (und ggf. Zielanzeige).
4. Werkzeug über der Karte wählen und in die Karte klicken: [[● Haltestelle]], [[• Routenpunkt]], [[🔊 Ansagepunkt]].
5. Gegenrichtung: zweite Richtung anlegen → [[⇄ Aus Hin spiegeln]].
6. Optional [[🛣 Linienführung automatisch an die Straßen anpassen]].
7. [[Speichern]].

![Linien & Fahrwege mit Karte](ls_linien.png)

> 💡 **Strecke aus einer GPX-Datei:** [[📍 Aus Track]] (neue Linie) oder im Editor [[📍 Geo-Track importieren]]. Erlaubt sind GPX, KML, KMZ, TCX, GeoJSON und CSV. Danach die Haltestellen auf die Linie klicken und speichern.

## Ein- und Ausrücken am Betriebshof (wenn freigeschaltet)

Viele Fahrten fahren am Ende noch zum Betriebshof. Ab welchem Halt das keine Fahrgastfahrt mehr ist, stellst du so ein:

1. **Linien** → [[🅿 Ein-/Ausrücken]].
2. Linie wählen.
3. Bei „**🅿⬅ Einrücken – Fahrgäste bis**“ den Halt anhaken, an dem die Fahrgäste aussteigen (z. B. Hbf). Bei „**🅿➡ Ausrücken – Fahrgäste ab**“ den Halt, ab dem Fahrgäste mitfahren. Mehrere Halte gehen (z. B. für verschiedene Richtungen).
4. [[👁 Vorschau]] zeigt, welche Fahrten getrennt würden – und warnt bei Fahrten, die an keinem angehakten Halt vorbeikommen.
5. [[Speichern]]. Der Rest wird eine eigene **Betriebsfahrt** (nicht in der Fahrgastinfo).

## Haltestellen

**Haltestellen** zeigt alle Halte mit Karte. Neue Haltestelle: [[+ Haltestelle]] → Name → in die Karte klicken. Klick auf einen Eintrag öffnet „Haltestelle bearbeiten“ (Name, Kürzel, Position, **Aussprache für Ansagen**). Punkte in der Karte kann man **ziehen**.

# Umläufe (Kurse) und Einteilung

## Kurse anzeigen und anlegen

**Umläufe** zeigt alle Kurse: KURS | LINIE | DIENST | GÜLTIG | FAHRTEN | BESETZUNG.

![Umläufe & Kurse](ls_umlaeufe.png)

**Von Hand:** [[+ Kurs]] → Kursnummer, gültig ab/bis, Verkehrstage → [[+ Fahrt anhängen]] → [[Speichern]].

**Automatisch im Takt:** [[⚙ Generator]] → Linie, erste und letzte Abfahrt, Takt, Wendezeit → [[Kurse erzeugen]].

## Kursblatt aus Excel einlesen

Praktisch für SEV-Dienstpläne der Bahn:

1. **Umläufe** → [[📥 Excel-Kursblatt]].
2. Excel-Datei wählen. **Tipp:** GPX-Dateien mit Haltestellen und Strecken gleich mit auswählen – dann bekommen neue Haltestellen die richtige Position, die Linie den echten Straßenverlauf, und Fahrten zum **Pausenplatz** werden automatisch als Betriebsfahrten eingetragen.
3. Bei mehreren Blättern (Bus 1, Bus 2 …) kommt für jedes Blatt ein eigenes Fenster.
4. Prüfen: Linie, Kurs, gültig von/bis, Verkehrstage (Haken je Tag).
5. Linie wählen oder [[➕ neue Linie anlegen]].
6. [[📥 Kurs anlegen]].

## Fahrzeuge einteilen

1. Links **Einteilung**.
2. [[Heute]] oder [[Morgen]] wählen.
3. In der Spalte **WAGEN** für jeden Kurs den Wagen auswählen. Doppelt vergebene Wagen werden **rot**.
4. Oder [[Vom Vortag übernehmen]].
5. Oben [[Einschalten]] – erst dann gilt die Einteilung an den Terminals. Der Fahrer wählt dann nur noch den Kurs.

![Fahrzeugeinteilung je Betriebshof](ls_einteilung.png)

## Fahrzeuge

**Fahrzeuge** → Wagennummer eintippen, Verkehrsart wählen → [[+ Anlegen]]. Jede Wagen-Karte hat weitere Einstellungen (Bild, Kennzeichen, Zielanzeigen, festes Gerät).

# Auswertung

## Qualität

Zeitraum [[Heute]], [[7 Tage]] oder [[30 Tage]] → [[Anzeigen]]. Du siehst die Pünktlichkeit (pünktlich = −1 bis +3 min) und je Abschnitt, wo Verspätung entsteht.

## Fahrtnachweis

1. Links **Fahrtnachweis** (muss vom Admin eingeschaltet sein).
2. Mit ◀ ▶ den **Tag** wählen.
3. Optional filtern: Linie, Suche (Fahrzeug, Personalnummer, Kurs, Halt), Uhrzeit („Wer war das?“), „🚌 nur SEV“.
4. Alle Fahrten exportieren: [[⬇ Excel]] oder [[🖨 PDF]].
5. Eine Fahrt: in der Zeile auf **XLS**, **PDF** oder **GPX** – oder Fahrt öffnen → [[▶ Wiedergabe]].

## Systemstatus

Eine Ampel für alle Dienste: **grün** = ok, **gelb** = beobachten, **rot** = Störung, **grau** = nicht eingerichtet. Prüft alle 2 Minuten von selbst. [[🔄 Alle Geräte neu laden]] lädt alle Terminals neu.

![Systemstatus](ls_status.png)

# Werkzeuge

Oben rechts auf **☰ Werkzeuge**. Was drin steht, hängt von den freigeschalteten Funktionen ab. Viele Werkzeuge brauchen ein einzelnes Unternehmen.

![Das Werkzeug-Menü](ls_werkzeuge.png)

Einige wichtige Werkzeuge:

| Werkzeug | Wofür |
|---|---|
| 🧪 Testbetrieb starten | Übungsfahrzeuge nur in deinem Fenster – zum Üben, echte Terminals merken nichts |
| ✂ Linientrennung | Linie trennen, SEV automatisch |
| 🎉 Sonderverkehr | Veranstaltung → Vorschlag für Zusatzfahrten, Fahrer-Info, Text für Fahrgäste |
| 📍 Haltepositionen | wo Fahrzeuge wirklich halten → Position übernehmen |
| 📱 Geräte-Wächter | Akku, GPS, Version aller Terminals |
| 🗂 Live-Umlaufplan | Kurse per Ziehen auf Wagen verteilen |
| 🆘 Notfall-Handbuch | „Was tun bei …?“ |
| 📲 iPhone-Widget „Lage“ | Lage auf dem Home-Bildschirm (Leitstellen-App) |
| ❓ Hilfe & Einführung | Erklärung aller Bereiche |

## iPhone-Widget „Lage“ (Leitstellen-App)

1. Öffne die Leitstelle **in der iPhone-App „Leitstelle“**.
2. **☰ Werkzeuge** → **📲 iPhone-Widget „Lage“** → [[Verbinden]].
3. Home-Bildschirm lange drücken → **„+“** → **„Leitstelle“** → **„Lage“** → Größe wählen.

Das Widget zeigt Fahrzeuge, verspätete Kurse (≥ 3 und ≥ 5 Minuten), Umleitungen/Baustellen und **offene Notrufe** in Rot. Trennen: im selben Fenster [[Trennen]].

# Einstellungen (Konten und Funktionen)

## Eigenes Passwort und 2-Faktor

**Einstellungen** → „Mein Zugang“ → [[Ändern]]. Darunter „🔐 2-Faktor-Anmeldung“ → [[🔐 2-Faktor einrichten]] (Code mit einer Authenticator-App scannen).

## Konto anlegen (nur Admin)

1. **Einstellungen** → nach unten zu **„Konten & Rechte“** → [[+ Neues Konto]].
2. **Benutzername** (a–z, 0–9, Punkt, Unterstrich, Bindestrich), **Bezeichnung**, **Passwort** (oder [[🎲 Passwort erzeugen]]).
3. **Rolle** wählen. Bei Unternehmens-Benutzern: Unternehmen und **Rechte** ankreuzen.
4. [[Anlegen]]. Die Zugangsdaten erscheinen **einmal** – notieren und weitergeben!

Bearbeiten: [[Bearbeiten]]. Sperren: Haken „Konto gesperrt“. Löschen: [[✕]].

## Funktionen ein- und ausschalten (nur Admin)

1. Oben das **Unternehmen** wählen.
2. **Einstellungen** → nach unten zu **„★ Funktionen freischalten“**.
3. „Schalter gelten für“: [[nur ‹Firma›]] oder [[alle Unternehmen]].
4. Optional im Feld „Funktion suchen …“ filtern.
5. **Haken setzen** = an, **Haken weg** = aus. Wird sofort gespeichert. Daneben steht z. B. „an in 2/8“.

![Funktionen freischalten](ls_funktionen.png)

> 💡 Andere Benutzer sehen eine neu eingeschaltete Funktion nach dem **Neuladen** der Leitstelle.

# Wenn etwas nicht klappt

| Problem | Lösung |
|---|---|
| „Benutzer oder Passwort falsch“ | Schreibweise prüfen. |
| „Zu viele Versuche – bitte 10 Minuten warten“ | 10 Minuten warten. |
| „Dieses Konto ist gesperrt“ | Admin bitten, die Sperre zu entfernen. |
| 2-Faktor-Code falsch / Handy weg | Aktuellen Code nehmen. Handy verloren: Admin setzt 2-Faktor zurück. |
| Plötzlich abgemeldet | Sitzung abgelaufen – neu anmelden. |
| „Offline“, „📤 n in der Sendebox“ | Nichts doppelt schicken – geht automatisch raus, sobald die Verbindung da ist. |
| Kein Alarmton bei Notruf | Einmal auf die Leiste „🔇 Ton ist … gesperrt“ klicken. |
| Bereich fehlt links | Recht fehlt, Admin hat ihn ausgeblendet, oder es ist eine Zusatzfunktion. |
| Knopf/Werkzeug fehlt | Funktion nicht freigeschaltet – oder oben steht „Alle Unternehmen“. |
| „Keine Berechtigung für diese Aktion“ | Recht fehlt – Admin fragen. |
| Fahrzeug „⚠ OFFLINE“ | Terminal hat keine Verbindung. Fahrzeugfenster → [[🔄 Neustart]]. |
| Fahrer kann Abfahrbereitschaft nicht bestätigen | Fahrzeugfenster → [[✔ Abfahrbereitschaft quittieren]]. |
| Fahrer kommt nicht los (alte Anmeldung) | [[Zwangsabmeldung]], dann neu anmelden. |
| „Bitte Pop-ups erlauben“ | Pop-ups im Browser für die Seite erlauben. |
| Seite lädt sich selbst neu („Neue Version“) | Normal – ein Update wurde eingespielt. |
