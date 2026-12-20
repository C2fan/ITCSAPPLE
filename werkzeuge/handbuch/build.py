#!/usr/bin/env python3
# Baut aus src/*.md je eine PDF-Anleitung (HTML → PDF über Chromium)
import re, sys, asyncio, base64, pathlib, markdown
from playwright.async_api import async_playwright
import os
ROOT = pathlib.Path(__file__).parent; SHOTS = pathlib.Path(os.environ.get('SHOTS', str(ROOT / 'bilder'))); OUT = pathlib.Path(os.environ.get('OUT', '/mnt/user-data/outputs/Anleitungen'))   # 921: in GitHub per Umgebung
STAND = os.environ.get('STAND', '')

CSS = """
@page { size: A4; }
* { box-sizing: border-box; }
body { font-family: 'DejaVu Sans', Arial, sans-serif; font-size: 11.5pt; line-height: 1.5; color: #1d2433; margin: 0; }
.cover { height: 255mm; display: flex; flex-direction: column; justify-content: center; align-items: flex-start; padding: 0 8mm; page-break-after: always;
  background: linear-gradient(160deg, var(--c1) 0%, var(--c2) 100%); color: #fff; border-radius: 6mm; }
.cover .ic { font-size: 64pt; line-height: 1; margin-bottom: 8mm; }
.cover h1 { font-size: 34pt; margin: 0 0 3mm; line-height: 1.1; background: none; padding: 0; color: #fff; }
.cover .sub { font-size: 15pt; opacity: .92; margin-bottom: 14mm; }
.cover .badge { display: inline-block; background: rgba(255,255,255,.18); border: 1px solid rgba(255,255,255,.4); border-radius: 99px; padding: 2mm 5mm; font-size: 11pt; margin: 0 2mm 2mm 0; }
.cover .foot { margin-top: 18mm; font-size: 10pt; opacity: .85; }
.toc { page-break-after: always; }
.toc h2 { font-size: 20pt; color: var(--c1); border-bottom: 3px solid var(--c1); padding-bottom: 2mm; }
.toc ol { font-size: 12.5pt; padding-left: 8mm; } .toc li { margin: 2.2mm 0; }
h1 { font-size: 19pt; color: #fff; background: var(--c1); padding: 3.5mm 5mm; border-radius: 3mm; margin: 9mm 0 5mm; page-break-after: avoid; }
h1.neu { page-break-before: always; margin-top: 0; }
h2 { font-size: 14pt; color: var(--c1); margin: 7mm 0 2.5mm; page-break-after: avoid; border-left: 4px solid var(--c1); padding-left: 3mm; }
h3 { font-size: 12pt; margin: 5mm 0 2mm; page-break-after: avoid; }
p { margin: 2mm 0 3mm; }
ol.schritte { list-style: none; counter-reset: s; padding-left: 0; }
ol.schritte > li { counter-increment: s; position: relative; padding: 2.4mm 3mm 2.4mm 14mm; margin: 2.2mm 0; background: #f3f6fb; border-radius: 2.5mm; page-break-inside: avoid; }
ol.schritte > li::before { content: counter(s); position: absolute; left: 3mm; top: 2.2mm; width: 8mm; height: 8mm; border-radius: 50%; background: var(--c1); color: #fff; font-weight: 700; text-align: center; line-height: 8mm; font-size: 11pt; }
ul { padding-left: 6mm; } li { margin: 1.2mm 0; }
blockquote { margin: 4mm 0; padding: 3mm 4mm 3mm 4mm; border-radius: 2.5mm; background: #fff7e0; border-left: 5px solid #f2b400; page-break-inside: avoid; }
blockquote.tipp { background: #e8f6ee; border-left-color: #1f9d55; }
blockquote.achtung { background: #fde9e8; border-left-color: #d93025; }
blockquote p { margin: 1mm 0; }
code, kbd { font-family: 'DejaVu Sans Mono', monospace; background: #eef1f6; border-radius: 1.5mm; padding: .2mm 1.5mm; font-size: 10pt; }
b, strong { color: #0e1525; }
.knopf { display: inline-block; background: #fff; border: 1.5px solid #9aa6b8; border-radius: 1.8mm; padding: 0 2mm; font-weight: 700; font-size: 10.5pt; white-space: nowrap; }
table { border-collapse: collapse; width: 100%; margin: 3mm 0 5mm; font-size: 10pt; page-break-inside: avoid; }
th { background: var(--c1); color: #fff; text-align: left; padding: 2mm; } td { border-bottom: 1px solid #dde3ec; padding: 1.8mm 2mm; vertical-align: top; }
tr { page-break-inside: avoid; } tr:nth-child(even) td { background: #f7f9fc; }
.bilder { display: flex; gap: 5mm; justify-content: center; align-items: flex-start; margin: 4mm 0 5mm; page-break-inside: avoid; }
.bilder figure { margin: 0; text-align: center; flex: 0 1 auto; }
.bilder img { max-height: 115mm; max-width: 100%; border-radius: 3mm; border: 1px solid #c9d1dd; box-shadow: 0 1mm 3mm rgba(0,0,0,.12); }
.bilder.breit img { max-height: 105mm; }
.bilder figcaption { font-size: 9.5pt; color: #5b6677; margin-top: 1.5mm; max-width: 80mm; margin-left: auto; margin-right: auto; }
.bilder.breit figcaption { max-width: none; }
.glossar dt { font-weight: 700; margin-top: 2mm; } .glossar dd { margin: 0 0 1mm 5mm; }
"""

def bild(m):   # ![Unterschrift](datei.png) – mehrere in einer Zeile = nebeneinander
    return m

def render(md, meta):
    # Absätze, die nur aus Bildern bestehen → Bildreihe
    def bildreihe(block):
        imgs = re.findall(r'!\[([^\]]*)\]\(([^)\s]+)\)', block)
        if not imgs or re.sub(r'!\[[^\]]*\]\([^)]+\)', '', block).strip(): return None
        breit = any(not re.match(r'(fas|zub|karte|fahrschule|mitglieder|terminal)_', f) and f.startswith(('ls_', 'term_')) for _, f in imgs)
        figs = ''
        for cap, f in imgs:
            p = SHOTS / f
            if not p.exists(): print('  fehlt Bild', f); continue
            b64 = base64.b64encode(p.read_bytes()).decode()
            figs += f'<figure><img src="data:image/png;base64,{b64}"><figcaption>{cap}</figcaption></figure>'
        return f'<div class="bilder{" breit" if breit else ""}">{figs}</div>'
    teile = re.split(r'\n\s*\n', md); neu = []
    for t in teile:
        r = bildreihe(t.strip()); neu.append(r if r else t)
    md = '\n\n'.join(neu)
    md = re.sub(r'\[\[([^\]]+)\]\]', r'<span class="knopf">\1</span>', md)   # [[Knopf]]
    html = markdown.markdown(md, extensions=['tables', 'def_list', 'sane_lists'])
    html = re.sub(r'<ol>', '<ol class="schritte">', html)
    html = re.sub(r'<blockquote>\s*<p>(💡|✅)', r'<blockquote class="tipp"><p>\1', html)
    html = re.sub(r'<blockquote>\s*<p>(⚠️|❗|⛔)', r'<blockquote class="achtung"><p>\1', html)
    html = html.replace('<dl>', '<dl class="glossar">')
    kap = re.findall(r'<h1>(.*?)</h1>', html)
    html = re.sub(r'<h1>', '<h1 class="neu">', html)
    toc = '<div class="toc"><h2>Inhalt</h2><ol>' + ''.join(f'<li>{re.sub("<[^>]+>", "", k)}</li>' for k in kap) + '</ol></div>'
    badges = ''.join(f'<span class="badge">{b}</span>' for b in meta.get('badges', '').split('|') if b.strip())
    cover = f'''<div class="cover"><div class="ic">{meta["icon"]}</div><h1>{meta["title"]}</h1><div class="sub">{meta["sub"]}</div>
      <div>{badges}</div><div class="foot">Anleitung für Einsteiger · Stand {STAND or meta.get("stand", "Dezember 2026")} · ITCS</div></div>'''
    return f'''<!DOCTYPE html><html lang="de"><head><meta charset="utf-8"><style>:root{{--c1:{meta["c1"]};--c2:{meta["c2"]}}}{CSS}</style></head>
      <body>{cover}{toc}{html}</body></html>'''

async def main(names):
    OUT.mkdir(parents=True, exist_ok=True)
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for src in sorted((ROOT / 'src').glob('*.md')):
            if names and src.stem not in names: continue
            txt = src.read_text(); m = re.match(r'---\n(.*?)\n---\n', txt, re.S); meta = dict(l.split(':', 1) for l in m.group(1).splitlines()); meta = {k.strip(): v.strip() for k, v in meta.items()}
            body = txt[m.end():]
            for ziel in meta.get('dateien', meta['datei']).split('|'):   # mehrere Ausgaben (z. B. Terminal je Betrieb)
                ziel = ziel.strip(); betrieb = ''
                if '=' in ziel: ziel, betrieb = [x.strip() for x in ziel.split('=', 1)]
                mm = dict(meta); bb = body
                if betrieb: mm['sub'] = meta['sub'].replace('{BETRIEB}', betrieb); bb = body.replace('{BETRIEB}', betrieb)
                html = render(bb, mm); hp = ROOT / (ziel + '.html'); hp.write_text(html)
                pg = await b.new_page(); await pg.goto(hp.as_uri()); await pg.wait_for_timeout(300)
                await pg.pdf(path=str(OUT / (ziel + '.pdf')), format='A4', print_background=True, display_header_footer=True,
                             header_template='<span></span>', footer_template='<div style="font-size:8pt;color:#8a94a6;width:100%;text-align:center">' + mm['title'] + ' · Seite <span class="pageNumber"></span> von <span class="totalPages"></span></div>',
                             margin={'top': '14mm', 'bottom': '16mm', 'left': '14mm', 'right': '14mm'})
                await pg.close(); print('PDF', ziel)
        await b.close()
asyncio.run(main(sys.argv[1:]))
