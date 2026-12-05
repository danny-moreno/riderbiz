"""Adds the official postcode areas to assets/geo/navarra_zones.json
(Danny, 30/11/2026: the neighbourhoods of Pamplona and towns such as Mutilva
or Noáin were not well defined by postcode).

Source (CC BY 4.0, cited in the app): Gobierno de Navarra, IDENA WFS
IDENA:DIRECC_Pol_CodPostal, EPSG:4326 GeoJSON. Each feature is one postcode
inside one municipality (CMUNICIPIO, CODPOSTAL). The raw download stays
outside the repository; only simplified outlines are written, plus the names
of the Pamplona neighbourhoods (GeoPamplona, already in the asset) that each
Pamplona postcode area covers. No addresses.

Download:
  https://idena.navarra.es/ogc/wfs?service=WFS&version=2.0.0&request=GetFeature
  &typeNames=IDENA:DIRECC_Pol_CodPostal&outputFormat=application/json&srsName=EPSG:4326

Usage: python3 -I add_postcode_areas.py CP.json navarra_zones.json
"""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_navarra_zones import outer_rings, pip, r5, simplify_ring  # noqa: E402


def main(cp_path, asset_path):
    cps = json.load(open(cp_path, encoding='utf-8'))['features']
    doc = json.load(open(asset_path, encoding='utf-8'))
    known = {m['id'] for m in doc['municipalities']}
    barrios = doc['pamplonaBarrios']
    pieces = {}
    for f in cps:
        p = f['properties']
        code = str(p.get('CODPOSTAL') or '').strip()
        mun = p.get('CMUNICIPIO')
        if len(code) != 5 or not code.isdigit() or mun not in known:
            continue
        # Pamplona and its neighbours are drawn finer: their postcode areas are small.
        tol = 0.00012 if mun in (201, 60, 258, 901, 16, 903, 902, 86, 23, 122, 907, 905, 109, 88, 193) else 0.0006
        rings = [s for s in (simplify_ring(r, tol) for r in outer_rings(f['geometry'])) if s]
        if rings:
            pieces.setdefault((mun, code), []).extend(rings)
    areas = []
    for (mun, code), rings in sorted(pieces.items()):
        area = {'municipalityId': mun, 'cp': code, 'rings': [r5(r) for r in rings]}
        if mun == 201:
            outer = max(rings, key=len)
            xs = [x for x, _ in outer]; ys = [y for _, y in outer]
            hits, total, steps = {}, 0, 24
            for i in range(steps):
                for j in range(steps):
                    x = min(xs) + (max(xs) - min(xs)) * (i + .5) / steps
                    y = min(ys) + (max(ys) - min(ys)) * (j + .5) / steps
                    if not any(pip(x, y, r) for r in rings):
                        continue
                    total += 1
                    for b in barrios:
                        if any(pip(x, y, r) for r in b['rings']):
                            hits[b['name']] = hits.get(b['name'], 0) + 1
                            break
            area['barrios'] = [n for n, c in sorted(hits.items(), key=lambda e: -e[1]) if c / (total or 1) >= .1]
        areas.append(area)
    doc['postcodeAreas'] = areas
    doc['version'] = 2
    json.dump(doc, open(asset_path, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
    missing = [m['name'] for m in doc['municipalities'] if not any(a['municipalityId'] == m['id'] for a in areas)]
    print('areas', len(areas), 'municipios_sin_area', len(missing), missing[:5])
    for a in areas:
        if a['municipalityId'] == 201:
            print(a['cp'], a.get('barrios'))


if __name__ == '__main__':
    main(*sys.argv[1:3])
