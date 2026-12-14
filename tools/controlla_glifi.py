#!/usr/bin/env python3
"""Controlla che ogni carattere usato nei testi del gioco esista nei font (niente quadratini).

Uso: python3 tools/controlla_glifi.py
Legge le stringhe di scripts/*.gd e tutti i testi dell'app (data/testi/*.json.gz) e i nomi in data/*.json,
toglie i simboli che il gioco sostituisce con icone disegnate o elimina (codici privati U+F200-F20F, U+F480-F481)
e confronta il resto con IM Fell English SC (titoli) e EB Garamond (testi). Esce con errore se manca qualcosa.
"""
import glob, gzip, json, os, re, sys
from fontTools.ttLib import TTFont

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
testi_ui = []
for f in glob.glob(R + '/scripts/*.gd'):
    src = open(f, encoding='utf-8').read()
    src = '\n'.join(l for l in src.splitlines() if not l.strip().startswith('#'))
    testi_ui += re.findall(r'"((?:[^"\\]|\\.)*)"', src)
testi_app = []
for f in glob.glob(R + '/data/testi/*.json.gz'):
    testi_app += [str(v) for v in json.load(gzip.open(f)).values()]
for f in ['catalogo.json', 'investigatori.json', 'mostri.json', 'oggetti_comuni.json', 'incantesimi.json']:
    testi_app.append(open(R + '/data/' + f, encoding='utf-8').read())

def pulisci(t):
    t = t.replace('\u02d7', '-')
    return ''.join(c for c in t if not (0xF200 <= ord(c) <= 0xF20F or 0xF480 <= ord(c) <= 0xF481))

ui = set(pulisci(''.join(testi_ui).replace('\\u2019', '’'))) - set('\n\t\r')
app = set(pulisci(''.join(testi_app))) - set('\n\t\r')
errori = 0
for font, insieme, nome in [('IMFeENsc28P.ttf', ui, 'interfaccia'), ('EBGaramond.ttf', ui | app, 'testi'), ('EBGaramond-Italic.ttf', app, 'corsivi')]:
    cmap = TTFont(R + '/assets/font/' + font).getBestCmap()
    manca = sorted(ch for ch in insieme if ord(ch) not in cmap and ord(ch) > 31)
    if manca:
        print(f'{font} ({nome}): mancano {"".join(manca)!r} ' + ' '.join(f'U+{ord(c):04X}' for c in manca))
        errori += 1
    else:
        print(f'{font} ({nome}): tutti i {len(insieme)} caratteri presenti')
sys.exit(1 if errori else 0)
