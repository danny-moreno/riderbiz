"""Builds assets/geo/navarra_zones.json for «Zona de reparto» (Danny, 27/11/2026).

Sources (CC BY 4.0, cited in the app):
- Municipalities and postal-code areas: Gobierno de Navarra, IDENA WFS
  (IDENA:DIADMI_Pol_Municipio, IDENA:DIRECC_Pol_CodPostal), EPSG:4326 GeoJSON.
- Pamplona neighbourhoods: Ayuntamiento de Pamplona, GeoPamplona
  (VDEM_Pol_Distribucion_B shapefile, EPSG:25830).
Raw downloads stay outside the repository; only simplified outlines and the
postcodes of each area are written. No addresses.

Usage: python3 -I build_navarra_zones.py MUN.json CP.json BARRIOS.shp BARRIOS.dbf OUT.json
"""
import json, math, struct, sys

def dp(points, tol):
    if len(points) < 3: return points
    a, b = points[0], points[-1]
    dmax, idx = 0.0, 0
    ax, ay = a; bx, by = b
    dx, dy = bx - ax, by - ay
    n = math.hypot(dx, dy) or 1e-12
    for i in range(1, len(points) - 1):
        px, py = points[i]
        d = abs(dy * px - dx * py + bx * ay - by * ax) / n
        if d > dmax: dmax, idx = d, i
    if dmax > tol:
        return dp(points[:idx + 1], tol)[:-1] + dp(points[idx:], tol)
    return [a, b]

def simplify_ring(ring, tol):
    # A closed ring starts and ends at the same point: split it at the point
    # farthest from the start and simplify both halves.
    if len(ring) < 4: return None
    a = ring[0]
    far = max(range(len(ring)), key=lambda i: (ring[i][0] - a[0]) ** 2 + (ring[i][1] - a[1]) ** 2)
    s = dp(ring[:far + 1], tol)[:-1] + dp(ring[far:], tol)
    return s if len(s) >= 4 else None

def utm_to_ll(e, n, zone=30):
    # ETRS89 / UTM (GRS80) inverse, accurate to well below a metre.
    a, f, k0 = 6378137.0, 1 / 298.257222101, 0.9996
    e2 = f * (2 - f); ep2 = e2 / (1 - e2)
    x = e - 500000.0; y = n
    m = y / k0
    mu = m / (a * (1 - e2 / 4 - 3 * e2 ** 2 / 64 - 5 * e2 ** 3 / 256))
    e1 = (1 - math.sqrt(1 - e2)) / (1 + math.sqrt(1 - e2))
    p1 = mu + (3 * e1 / 2 - 27 * e1 ** 3 / 32) * math.sin(2 * mu) + (21 * e1 ** 2 / 16 - 55 * e1 ** 4 / 32) * math.sin(4 * mu) \
        + (151 * e1 ** 3 / 96) * math.sin(6 * mu) + (1097 * e1 ** 4 / 512) * math.sin(8 * mu)
    c1 = ep2 * math.cos(p1) ** 2; t1 = math.tan(p1) ** 2
    n1 = a / math.sqrt(1 - e2 * math.sin(p1) ** 2)
    r1 = a * (1 - e2) / (1 - e2 * math.sin(p1) ** 2) ** 1.5
    d = x / (n1 * k0)
    lat = p1 - (n1 * math.tan(p1) / r1) * (d ** 2 / 2 - (5 + 3 * t1 + 10 * c1 - 4 * c1 ** 2 - 9 * ep2) * d ** 4 / 24
        + (61 + 90 * t1 + 298 * c1 + 45 * t1 ** 2 - 252 * ep2 - 3 * c1 ** 2) * d ** 6 / 720)
    lon = (d - (1 + 2 * t1 + c1) * d ** 3 / 6 + (5 - 2 * c1 + 28 * t1 - 3 * c1 ** 2 + 8 * ep2 + 24 * t1 ** 2) * d ** 5 / 120) / math.cos(p1)
    return math.degrees(lon) + (zone * 6 - 183), math.degrees(lat)

def read_shp(path):
    data = open(path, 'rb').read()
    pos, out = 100, []
    while pos < len(data):
        _, length = struct.unpack('>ii', data[pos:pos + 8]); pos += 8
        rec = data[pos:pos + length * 2]; pos += length * 2
        if struct.unpack('<i', rec[:4])[0] != 5: out.append([]); continue
        nparts, npoints = struct.unpack('<ii', rec[36:44])
        parts = list(struct.unpack('<%di' % nparts, rec[44:44 + 4 * nparts]))
        pts = [struct.unpack('<dd', rec[44 + 4 * nparts + 16 * i:60 + 4 * nparts + 16 * i]) for i in range(npoints)]
        rings = [pts[parts[i]:(parts[i + 1] if i + 1 < nparts else npoints)] for i in range(nparts)]
        out.append(rings)
    return out

def read_dbf(path):
    data = open(path, 'rb').read()
    nrec, hlen, rlen = struct.unpack('<IHH', data[4:12])
    fields, pos = [], 32
    while data[pos] != 0x0D:
        name = data[pos:pos + 11].split(b'\0')[0].decode('latin-1'); flen = data[pos + 16]
        fields.append((name, flen)); pos += 32
    rows = []
    for i in range(nrec):
        rec = data[hlen + i * rlen + 1:hlen + (i + 1) * rlen]; off = 0; row = {}
        for name, flen in fields:
            raw = rec[off:off + flen]
            try: row[name] = raw.decode('utf-8').strip()
            except UnicodeDecodeError: row[name] = raw.decode('latin-1').strip()
            off += flen
        rows.append(row)
    return rows

def outer_rings(geom):
    if geom['type'] == 'Polygon': return [geom['coordinates'][0]]
    return [p[0] for p in geom['coordinates']]

def pip(x, y, ring):
    inside = False
    for i in range(len(ring)):
        x1, y1 = ring[i - 1]; x2, y2 = ring[i]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1: inside = not inside
    return inside

def r5(ring): return [[round(x, 5), round(y, 5)] for x, y in ring]

def main(mun_path, cp_path, shp, dbf, out):
    mun = json.load(open(mun_path, encoding='utf-8'))['features']
    cps = json.load(open(cp_path, encoding='utf-8'))['features']
    cp_by_mun = {}
    cp_rings = []
    for f in cps:
        code = str(f['properties'].get('CODPOSTAL') or '').strip()
        if len(code) != 5 or not code.isdigit(): continue
        cp_by_mun.setdefault(f['properties']['CMUNICIPIO'], set()).add(code)
        for ring in outer_rings(f['geometry']): cp_rings.append((code, ring))
    municipalities = []
    for f in mun:
        p = f['properties']
        rings = [s for s in (simplify_ring(r, 0.0006) for r in outer_rings(f['geometry'])) if s]
        if not rings: continue
        municipalities.append({'id': p['CMUNICIPIO'], 'name': p['MUNICIPIO'],
                               'cps': sorted(cp_by_mun.get(p['CMUNICIPIO'], [])), 'rings': [r5(r) for r in rings]})
    barrios = []
    for rings, row in zip(read_shp(shp), read_dbf(dbf)):
        ll = [[utm_to_ll(x, y) for x, y in r] for r in rings]
        if not ll: continue
        outer = max(ll, key=len)
        xs = [x for x, _ in outer]; ys = [y for _, y in outer]
        hits = {}
        steps = 12
        for i in range(steps):
            for j in range(steps):
                x = min(xs) + (max(xs) - min(xs)) * (i + .5) / steps
                y = min(ys) + (max(ys) - min(ys)) * (j + .5) / steps
                if not pip(x, y, outer): continue
                for code, ring in cp_rings:
                    if pip(x, y, ring): hits[code] = hits.get(code, 0) + 1; break
        total = sum(hits.values()) or 1
        codes = sorted(c for c, n in hits.items() if n / total >= .05)
        simple = [s for s in (simplify_ring(r, 0.00012) for r in ll) if s]
        barrios.append({'name': row.get('BARRIO', '').strip(), 'cps': codes, 'rings': [r5(r) for r in simple]})
    doc = {'version': 1,
           'attribution': ['Límites municipales y códigos postales: Servicio proporcionado por el Gobierno de Navarra (IDENA), CC BY 4.0.',
                           'Barrios de Pamplona: Ayuntamiento de Pamplona (GeoPamplona), CC BY 4.0, datos de 22/10/2025.',
                           'Datos modificados por RiderBiz: contornos simplificados y códigos postales asignados a cada área. Licencia CC BY 4.0: creativecommons.org/licenses/by/4.0/deed.es'],
           'municipalities': municipalities, 'pamplonaBarrios': barrios}
    json.dump(doc, open(out, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
    print('municipios', len(municipalities), 'barrios', len(barrios), 'sin_cp', sum(1 for m in municipalities if not m['cps']))

if __name__ == '__main__':
    main(*sys.argv[1:6])
