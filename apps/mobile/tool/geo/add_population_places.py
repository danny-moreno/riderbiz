"""Writes assets/geo/navarra_places.json with the population entities of
Navarra (towns, villages, concejos), next to navarra_zones.json, so the map
of «Zona de reparto» writes each locality's name at its real place (Danny, 03/12/2026: the map only showed
postcodes, some of them away from their area).

Source (CC BY 4.0, cited in the app): Gobierno de Navarra, IDENA WFS,
Nomenclátor de Navarra:
- IDENA:ESTADI_Txt_EntidadPob: label point of each population entity.
- IDENA:ESTADI_Pol_EntidadPob: its municipality (CMUNICIPIO) and inhabitants
  (HABIT2025), used only to decide which names go first.
Raw downloads stay outside the repository; only the name, municipality,
point (4 decimals, about 10 m) and inhabitants of each entity are written.
No addresses and no personal data.

Download (EPSG:4326 GeoJSON):
  https://idena.navarra.es/ogc/wfs?service=WFS&version=2.0.0&request=GetFeature
  &typeNames=IDENA:ESTADI_Txt_EntidadPob&outputFormat=application/json&srsName=EPSG:4326
  (and the same with IDENA:ESTADI_Pol_EntidadPob)

Usage: python3 -I add_population_places.py TXT.json POL.json navarra_zones.json navarra_places.json
"""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_navarra_zones import pip  # noqa: E402

ATTRIBUTION = ('Entidades de población: Nomenclátor de Navarra, servicio proporcionado por el '
               'Gobierno de Navarra (IDENA), CC BY 4.0.')


def main(txt_path, pol_path, zones_path, out_path):
    points = json.load(open(txt_path, encoding='utf-8'))['features']
    polys = json.load(open(pol_path, encoding='utf-8'))['features']
    doc = json.load(open(zones_path, encoding='utf-8'))
    known = {m['id']: m for m in doc['municipalities']}
    by_name = {}
    for f in polys:
        p = f['properties']
        by_name.setdefault(p['ENTIDAD'].strip(), []).append(p)
    places, unplaced = [], []
    for f in points:
        name = f['properties']['ENTIDAD'].strip()
        lon, lat = f['geometry']['coordinates'][:2]
        candidates = by_name.get(name, [])
        if len(candidates) > 1:
            # Same name in several municipalities: the one whose outline holds the point.
            inside = [c for c in candidates if c['CMUNICIPIO'] in known
                      and any(pip(lon, lat, r) for r in known[c['CMUNICIPIO']]['rings'])]
            candidates = inside or candidates[:1]
        if not candidates or candidates[0]['CMUNICIPIO'] not in known:
            unplaced.append(name)
            continue
        c = candidates[0]
        places.append({'n': name, 'm': c['CMUNICIPIO'], 'p': [round(lon, 4), round(lat, 4)],
                       'h': int(c.get('HABIT2025') or 0)})
    # Most inhabitants first: the order in which the names are written.
    places.sort(key=lambda e: (-e['h'], e['n']))
    out = {'version': 1, 'attribution': [ATTRIBUTION], 'places': places}
    json.dump(out, open(out_path, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
    print('places', len(places), 'unplaced', len(unplaced), unplaced[:5])


if __name__ == '__main__':
    main(*sys.argv[1:5])
