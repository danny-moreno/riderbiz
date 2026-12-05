"""Builds the offline street directory of a province (Danny, 01/12/2026).

Source: CartoCiudad (IGN/CNIG), portalpk_publi of the province GeoPackage,
CC BY 4.0: «CartoCiudad CC BY 4.0 scne.es». Only postcode, street type and
name and portal numbers are written: no coordinates, no people.

Output: {"version":1,"source":...,"cps":{"31600":{"CALLE|MAYOR":[[1,47],[50,50]],...}}}
Portal numbers are stored as closed ranges of consecutive values of the
same parity side, so the file stays small.

Usage: python3 -I build_callejero.py PROVINCE.gpkg OUT.json
"""
import json, re, sqlite3, sys, unicodedata

def norm(s):
    s = unicodedata.normalize('NFD', (s or '').upper())
    s = ''.join(c for c in s if unicodedata.category(c) != 'Mn')
    return re.sub(r'\s+', ' ', re.sub(r'[^A-Z0-9Ñ/ ]', ' ', s)).strip()

def ranges(nums):
    out = []
    for parity in (0, 1):
        side = sorted(n for n in nums if n % 2 == parity)
        start = prev = None
        for n in side:
            if start is None: start = prev = n; continue
            if n <= prev + 2: prev = n; continue
            out.append([start, prev]); start = prev = n
        if start is not None: out.append([start, prev])
    return sorted(out)

def main(gpkg, out):
    db = sqlite3.connect(gpkg)
    rows = db.execute("select cod_postal, tipo_vial, nombre_via, numero from portalpk_publi "
                      "where tipo = 'Portal' and cod_postal is not null and cod_postal <> ''")
    data = {}
    for cp, tipo, via, num in rows:
        cp = (cp or '').strip()
        m = re.match(r'^\d+', (num or '').strip())
        if len(cp) != 5 or not m: continue
        key = f"{norm(tipo)}|{norm(via)}"
        data.setdefault(cp, {}).setdefault(key, set()).add(int(m.group()))
    doc = {'version': 1,
           'source': 'CartoCiudad (IGN/CNIG), CC BY 4.0, datos de noviembre de 2026.',
           'cps': {cp: {k: ranges(v) for k, v in sorted(streets.items())} for cp, streets in sorted(data.items())}}
    json.dump(doc, open(out, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
    print('cps', len(doc['cps']), 'calles', sum(len(s) for s in doc['cps'].values()))

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
