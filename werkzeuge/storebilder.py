#!/usr/bin/env python3
# 922 App-Store-Bilder: je App 3 Bilder im Format 6,7" (1290 × 2796) mit Überschrift – aus den Bildschirmfotos.
import os, pathlib, sys
from PIL import Image, ImageDraw, ImageFont
SHOTS = [pathlib.Path(x) for x in sys.argv[1].split(':')]; OUT = pathlib.Path(sys.argv[2]); OUT.mkdir(parents=True, exist_ok=True)
W, H = 1290, 2796
APPS = {   # App: Farbe, [(Bild, Überschrift)]
    'fas': ('#1e6fd8', [('fas_start.png', 'Abfahrten live'), ('fas_karte.png', 'Alle Fahrzeuge auf der Karte'), ('fas_fahrt.png', 'Reisebegleiter bis zum Ziel')]),
    'zub': ('#00843d', [('zub_liste.png', 'Alle Fahrten des Tages'), ('zub_fahrt.png', 'Halte, Prognose, Zp 9'), ('zub_start.png', 'Schnell angemeldet')]),
    'karte': ('#8b0a1c', [('karte_start.png', 'Historische S-Bahn live'), ('karte_fahrt.png', 'Jede Fahrt im Blick')]),
    'leitstelle': ('#0f172a', [('ls_lage.png', 'Die Lage auf einen Blick'), ('ls_fahrzeuge.png', 'Alle Fahrzeuge'), ('ls_nachricht.png', 'Nachrichten an Fahrer')]),
    'fahrschule': ('#7c3aed', [('fahrschule_start.png', 'Fahrschule digital'), ('fahrschule_lern.png', 'Lernkarten'), ('fahrschule_fahrten.png', 'Übungsfahrten')]),
    'mitglieder': ('#8b0a1c', [('mitglieder_start.png', 'Einsätze und Verein')]),
    'terminal': ('#111827', [('terminal_start.png', 'Fahrerterminal'), ('term_liku1.png', 'Linie und Kurs wählen'), ('term_wagen.png', 'Wagen anmelden')]),
}
def finde(n):
    for d in SHOTS:
        if (d / n).exists(): return d / n
def schrift(g):
    for f in ['/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/System/Library/Fonts/Helvetica.ttc']:
        if os.path.exists(f): return ImageFont.truetype(f, g)
    return ImageFont.load_default()
for app, (farbe, liste) in APPS.items():
    for i, (n, titel) in enumerate(liste, 1):
        p = finde(n)
        if not p: print('fehlt', n); continue
        bild = Image.new('RGB', (W, H), farbe); d = ImageDraw.Draw(bild); f = schrift(96)
        tw = d.textlength(titel, font=f); d.text(((W - tw) / 2, 170), titel, font=f, fill='white')
        s = Image.open(p).convert('RGB'); r = min((W - 160) / s.width, (H - 520) / s.height); s = s.resize((int(s.width * r), int(s.height * r)), Image.LANCZOS)
        m = Image.new('L', s.size, 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, s.width - 1, s.height - 1], 48, fill=255)
        bild.paste(s, ((W - s.width) // 2, 400), m); ziel = OUT / f'{app}-{i}.png'; bild.save(ziel); print('Store-Bild', ziel.name)
