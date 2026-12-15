#!/usr/bin/env python3
"""Prepara i dati del gioco a partire dal materiale estratto (app ufficiale e modulo TTS).

Ingresso (cartella LAVORO, fuori dal repository):
  scen2/*.json   scene degli scenari convertite da tools/estrai_scenari.py
  loc/*.txt      testi dell'app (CSV chiave,testo) in italiano e inglese
  texw/*.webp    grafica dell'app (tessere, segnalini, ritratti, oggetti)
  ttsw/*.webp    carte e segnalini del modulo TTS, con ttsw/indice.json
  dati/*.json    investigatori e mostri trascritti dalle carte
  tile_mesh.json dimensioni delle tessere in caselle
Uscita: data/ e assets/ del progetto Godot.
"""
import csv, gzip, io, json, os, re, shutil, sys, collections, unicodedata

LAV = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/work'
QUI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(QUI, 'data'); ASS = os.path.join(QUI, 'assets')

PRODOTTI = {  # cartella dell'app -> prodotto
 'Playtest': 'MAD00', 'Cycle of Eternity': 'MAD20', 'Dark Reflections': 'MAD20', 'Escape From Innsmouth': 'MAD20',
 'Out of Time': 'MAD20', 'Rising Tide': 'MAD20', 'Shattered Bonds': 'MAD20', 'What Lies Within': 'MAD20',
 'Dearly Departed': 'MAD21', 'Cult of Sentinel Hill': 'MAD22', 'Gates of Silverwood Manor': 'MAD23',
 'Vengeful Impulses': 'MAD23', 'Astral Alchemy': 'MAD25', 'Gangs of Arkham': 'MAD25', 'Ill-Fated Exhibit': 'MAD25',
 'Behind Closed Doors': 'MAD26', 'The Twilight Diadem': 'MAD26', '1050 to Arkham': 'MAD27', 'Hidden Depths': 'MAD27',
 'Murder on the Stargazer Majestic': 'MAD27', 'Into the Dark': 'MAD28', 'Legends of the Serpent Temple': 'MAD28',
 'The Jungle Awakens': 'MAD28', 'Mirror of a Man': 'MADR01', 'Turn of a Page': 'MADRDLC01'}

def leggi_csv(f):
    d = {}
    t = open(f, encoding='utf-8', errors='replace').read()
    for r in csv.reader(io.StringIO(t)):
        if len(r) > 1 and r[0] and not r[0].startswith('//'):
            d[r[0].strip()] = r[1]
    return d

def chiave(s):
    return re.sub(r'[^A-Z0-9]+', '_', unicodedata.normalize('NFKD', s).upper()).strip('_')

def gz(obj, f):
    os.makedirs(os.path.dirname(f), exist_ok=True)
    with gzip.open(f, 'wb', 9) as g:
        g.write(json.dumps(obj, ensure_ascii=False, separators=(',', ':')).encode('utf-8'))

def main():
    loc = os.path.join(LAV, 'loc')
    # testi generali: italiano con riserva inglese
    en = leggi_csv(os.path.join(loc, 'main__Localization_en.txt'))
    it = leggi_csv(os.path.join(loc, 'main__Localization_it.txt'))
    main_t = dict(en); main_t.update({k: v for k, v in it.items() if v.strip()})
    gz(main_t, os.path.join(DATA, 'testi', 'generale.json.gz'))
    # testi degli scenari
    pacchi = {}
    for f in sorted(os.listdir(loc)):
        m = re.match(r'(.+?)__(SCENARIO_.+)_(it|en)\.txt$', f)
        if not m:
            continue
        pacchi.setdefault(m.group(2), {})[m.group(3)] = os.path.join(loc, f)
    nomi_pacchi = {}
    for p, ff in pacchi.items():
        t = leggi_csv(ff['en']) if 'en' in ff else {}
        if 'it' in ff:
            t.update({k: v for k, v in leggi_csv(ff['it']).items() if v.strip()})
        gz(t, os.path.join(DATA, 'testi', p + '.json.gz'))
        nomi_pacchi[p] = len(t)
    # scenari
    catalogo = collections.OrderedDict()
    for f in sorted(os.listdir(os.path.join(LAV, 'scen2'))):
        scena = f[:-5]
        nome = re.sub(r' \d\d[A-Z]$', '', scena)
        prod = PRODOTTI.get(nome)
        if not prod or prod == 'MAD00':
            continue
        d = json.load(open(os.path.join(LAV, 'scen2', f)))
        idf = chiave(scena)
        gz(d, os.path.join(DATA, 'scenari', idf + '.json.gz'))
        k = 'SCENARIO_' + chiave(nome).replace('ILL_FATED', 'ILL-FATED') + '_' + prod
        pacco = k if k in pacchi else next((p for p in pacchi if p.startswith('SCENARIO_' + chiave(nome).replace('ILL_FATED', 'ILL-FATED'))), None)
        voce = catalogo.setdefault(nome, {'nome': nome, 'prodotto': prod, 'testi': pacco, 'varianti': []})
        voce['varianti'].append(idf)
    out = []
    for nome, v in catalogo.items():
        base = 'SCENARIO_' + chiave(nome).replace('ILL_FATED', 'ILL-FATED')
        tit = main_t.get(base + '_' + v['prodotto']) or main_t.get(base + '_DLC') or main_t.get(base + '_' + v['prodotto'].replace('MAD', 'MADR')) or nome
        desc = main_t.get(base + '_DESCRIPTION') or main_t.get(base + '_' + v['prodotto'] + '_DESCRIPTION') or ''
        if tit == 'Mirror of a Man':
            tit = 'Lo Specchio di un Uomo'
        v['titolo'] = tit; v['descrizione'] = desc
        v['espansione'] = main_t.get('PRODUCT_TITLE_' + v['prodotto'], '')
        out.append(v)
    json.dump(out, open(os.path.join(DATA, 'catalogo.json'), 'w'), ensure_ascii=False, indent=1)
    print('scenari', len(out), 'varianti', sum(len(v['varianti']) for v in out))
    for v in out:
        if not v['testi'] or v['titolo'] == v['nome']:
            print('  da controllare:', v['nome'], v['testi'], v['titolo'])
    # modelli (oggetti, mostri, investigatori dell'app)
    mod = {}
    for k in ('ItemModel', 'MonsterModel', 'InvestigatorModel', 'RoomModel', 'TileModel', 'MonsterType'):
        mod[k] = json.load(open(os.path.join(LAV, 'models', k + '.json')))
    mesh = json.load(open(os.path.join(LAV, 'tile_mesh.json')))
    modelli = {'oggetti': {}, 'mostri': {}, 'tessere': {}, 'stanze': {}}
    for k, v in mod['ItemModel'].items():
        modelli['oggetti'][k] = {'nome': v['Name']['Key'], 'tipo': v.get('Type'), 'tratti': v.get('Traits'),
                                 'img': os.path.splitext(os.path.basename(v.get('Image', {}).get('Path', '')))[0]}
    for k, v in mod['MonsterModel'].items():
        modelli['mostri'][k] = {'nome': v['Name']['Key'], 'tipo': (v.get('Type') or '').replace('MonoBehaviour:', ''),
                                'robustezza': v.get('Toughness'), 'tratti': v.get('Traits'),
                                'img': os.path.splitext(os.path.basename(v.get('Image', {}).get('Path', '')))[0]}
    for k, v in mod['TileModel'].items():
        m = mesh.get(k, {})
        w, h = m.get('w', 2), m.get('h', 1)
        # la grafica della tessera fa fede (alcune mesh hanno misure sbagliate): quadrata = 2x2, rettangolare = 2x1
        img = os.path.join(os.path.dirname(DATA), 'assets', 'tessere', k.lower() + '.webp')
        if os.path.exists(img):
            from PIL import Image
            iw, ih = Image.open(img).size
            w, h = (2, 2) if abs(iw - ih) < 10 else (2, 1)
        modelli['tessere'][k] = {'nome': v['Name']['Key'], 'w': w, 'h': h}
    for k, v in mod['RoomModel'].items():
        modelli['stanze'][k] = v['Name']['Key']
    json.dump(modelli, open(os.path.join(DATA, 'modelli.json'), 'w'), ensure_ascii=False, indent=0)
    for f in ('mostri.json', 'oggetti_comuni.json', 'incantesimi.json'):
        shutil.copy(os.path.join(LAV, 'dati', f), os.path.join(DATA, f))
    # investigatori: ritratto dell'app e genere (per i testi al femminile)
    inv = json.load(open(os.path.join(LAV, 'dati', 'investigatori.json')))
    ritr = [f for f in os.listdir(os.path.join(LAV, 'texw')) if f.lower().startswith('circle_investigator')]
    for x in inv:
        cogn = x['nome'].split()[-1].lower()
        c = [f for f in ritr if (cogn in f.lower()) or (x['nome'] == 'Ashcan Pete' and 'ashcan' in f.lower())]
        x['ritratto'] = 'res://assets/ritratti/' + os.path.splitext(c[0])[0].lower() + '.webp' if c else ''
        k = [k for k in mod['InvestigatorModel'] if cogn.upper() in k]
        x['femmina'] = bool(k and mod['InvestigatorModel'][k[0]].get('Gender') == 1)
    json.dump(inv, open(os.path.join(DATA, 'investigatori.json'), 'w'), ensure_ascii=False, indent=1)
    # grafica dell'app
    texw = os.path.join(LAV, 'texw')
    def copia(pref, dest, filtro=None):
        os.makedirs(os.path.join(ASS, dest), exist_ok=True); n = 0
        for f in os.listdir(texw):
            b = os.path.splitext(f)[0]
            if b.lower().startswith(pref) and (filtro is None or filtro(b)):
                nb = b[4:] if b.startswith('SPR_') else b
                shutil.copy(os.path.join(texw, f), os.path.join(ASS, dest, nb.lower() + '.webp')); n += 1
        return n
    print('tessere', copia('tile_', 'tessere'))
    print('segni', copia('spr_feature', 'segni') + copia('spr_person', 'segni') + copia('spr_spawn', 'segni'))
    print('ritratti', copia('circle_investigator', 'ritratti') + copia('oval_investigator', 'ritratti'))
    print('oggetti', copia('commonitem', 'oggetti') + copia('uniqueitem', 'oggetti') + copia('spell', 'oggetti'))
    print('mostri', copia('monster_', 'mostri'))
    # carte e segnalini del modulo TTS
    ttsw = os.path.join(LAV, 'ttsw'); idx = json.load(open(os.path.join(ttsw, 'indice.json')))
    os.makedirs(os.path.join(ASS, 'tts'), exist_ok=True)
    carte = []
    UTILI = {'SET_', 'Deck', 'Oggetti Unici', 'Ferito', 'Impazzito', 'Avvelenato', 'Stordito', 'Immobilizzato',
             'Frastornato', 'Teso', 'Concentrato', 'Impavido', 'Virtuoso', 'Ipnotizzato', 'Perso nel Tempo e nello Spazio'}
    for r in idx:
        if 'file' not in r:
            continue
        if not (r['parent'] in UTILI or (r['parent'] == 'Mostri' and r.get('kind') == 'Custom_Tile')):
            continue
        b = r['file'].replace('.jpg', '.webp')
        shutil.copy(os.path.join(ttsw, b), os.path.join(ASS, 'tts', b))
        dorso = os.path.join(LAV, 'backs', b)
        if os.path.exists(dorso):
            shutil.copy(dorso, os.path.join(ASS, 'tts', 'r_' + b))
        carte.append({'gruppo': r['parent'], 'nome': r['nick'].strip(), 'tipo': r.get('kind') or 'carta', 'file': b,
                      'retro': ('r_' + b) if os.path.exists(dorso) else ''})
    json.dump(carte, open(os.path.join(DATA, 'carte_tts.json'), 'w'), ensure_ascii=False, indent=0)
    # fronte degli incantesimi (dal dorso delle carte del modulo)
    for s_ in json.load(open(os.path.join(LAV, 'dati', 'incantesimi.json'))):
        shutil.copy(os.path.join(LAV, 'cback', s_['carta_retro']), os.path.join(ASS, 'tts', s_['carta']))
        shutil.copy(os.path.join(ttsw, s_['carta_retro']), os.path.join(ASS, 'tts', s_['carta_retro']))
    print('tts', len(carte))

if __name__ == '__main__':
    main()
