#!/usr/bin/env python3
# 921/922 Frische Bildschirmfotos der öffentlichen Seiten (ohne Anmeldung) vom echten Server.
# Seiten mit Anmeldung (Leitstelle innen, Terminal-Fahrt, Zub-Fahrt) bleiben die gespeicherten Bilder aus handbuch/bilder.
import asyncio, os, pathlib, sys
from playwright.async_api import async_playwright
URL = os.environ.get('ITCS_URL', 'https://ibis-controll.de/').rstrip('/') + '/'
OUT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else 'shots'); OUT.mkdir(parents=True, exist_ok=True)
SEITEN = [   # Datei, Adresse, warten (ms)
    ('fas_start.png', 'ris/', 3500), ('fas_karte.png', 'ris/#/karte', 4500), ('fas_mehr.png', 'ris/#/mehr', 2500),
    ('karte_start.png', 'hsb-karte.html', 4500), ('karte_index.png', 'livekarte/', 4500),
    ('zub_start.png', 'hsb-karte/zub/', 2500), ('fahrschule_start.png', 'fahrschule/', 2500), ('terminal_start.png', 'bogestra/', 3000),
    ('ls_login.png', 'leitstelle.html', 2500), ('mitglieder_start.png', 'verein/mitglieder.html', 2500), ('verein_start.png', 'verein/', 3500),
]
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for datei, pfad, warte in SEITEN:
            breit = datei.startswith(('ls_', 'karte_index', 'verein_'))
            ctx = await b.new_context(viewport={'width': 1280, 'height': 800} if breit else {'width': 430, 'height': 932}, device_scale_factor=2 if not breit else 1, locale='de-DE', timezone_id='Europe/Berlin')
            pg = await ctx.new_page()
            try:
                await pg.goto(URL + pfad, wait_until='domcontentloaded', timeout=30000); await pg.wait_for_timeout(warte)
                await pg.screenshot(path=str(OUT / datei)); print('Bild', datei)
            except Exception as e: print('übersprungen', datei, e)
            await ctx.close()
        await b.close()
asyncio.run(main())
