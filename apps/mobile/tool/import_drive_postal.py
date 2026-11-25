"""Build the offline reference from RiderBiz's unmodified Drive GDP export.
Usage: python3 import_drive_postal.py SOURCE_DIRECTORY OUTPUT_REPO
SOURCE_DIRECTORY contains the config JSON/CSV and source preparation ZIP.
Only Python standard libraries are used; the source files are never changed.
"""
import base64
import collections
import csv
import gzip
import hashlib
import io
import json
from pathlib import Path
import re
import sqlite3
import sys
import zipfile

VERSION = 'RB-POSTAL-GDP-DRIVE-20261031-v1'
JSON_NAME = 'navarra_cp_localidades_config.json'
CSV_NAME = 'navarra_cp_localidades_config.csv'
ZIP_NAME = 'navarra_datos_fuente_y_preparacion.zip'
HASHES = {
    JSON_NAME: '71f680f2a9be8104acc86ac1350a0c32ec3fc2e0237956cb80c4d6ffdae320ac',
    CSV_NAME: 'd0ba87cd38fcf80ce19b60e5f68715c2bba20846dafa881db3094d1b8b8083f3',
    ZIP_NAME: '74c2bd9cbcbdf893d6c421da80509115ba5902be755254508b132cb33df44b7d',
}
DRIVE_IDS = {
    JSON_NAME: '1lyYcwYwSvXvjxuRl7-pxcBARI39961my',
    CSV_NAME: '1Ms165ZPBmYSQW-WF1ZrAhjM7LhrelUWs',
    ZIP_NAME: '1md9knYkgfeJRDQgkmRIGZjpw3rpbcV73',
}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def aliases(*names):
    return sorted({n.strip() for name in names for n in [name, *name.split('/')] if n.strip()})


def build(source_dir, output_repo):
    source_dir, output_repo = Path(source_dir), Path(output_repo)
    raw = {name: (source_dir / name).read_bytes() for name in HASHES}
    for name, data in raw.items():
        if sha(data) != HASHES[name]:
            raise ValueError('Unexpected source version: ' + name)
    data = json.loads(raw[JSON_NAME])
    meta = data['metadata']
    rows = [row for cp, values in data['por_codigo_postal'].items() for row in values]
    csv_rows = list(csv.DictReader(io.StringIO(raw[CSV_NAME].decode('utf-8-sig'))))
    key = lambda r: (r['codigo_postal'], r['codigo_entidad_gdp'])
    csv_rows = [{**r, 'numero_portales': int(r['numero_portales'])} for r in csv_rows]
    assert sorted(rows, key=key) == sorted(csv_rows, key=key), 'CSV/JSON differ'
    assert len(rows) == 979 and len(data['por_codigo_postal']) == 264
    assert len({key(r) for r in rows}) == 979
    assert sum(r['numero_portales'] for r in rows) == 181185 - 9
    with zipfile.ZipFile(io.BytesIO(raw[ZIP_NAME])) as z:
        assert z.read(JSON_NAME) == raw[JSON_NAME] and z.read(CSV_NAME) == raw[CSV_NAME]
        originals = {}
        for kind, info in meta['recursos'].items():
            content = z.read(f'navarra_{kind}_oficial.csv')
            assert sha(content) == info['sha256'], 'Source hash mismatch: ' + kind
            originals[kind] = list(csv.DictReader(io.StringIO(content.decode('utf-8-sig'))))
            assert len(originals[kind]) == meta['filas_originales'][kind]
        readme = z.read('LEEME_ORIGEN_Y_USO.md')
        quality = z.read('control_calidad.json')
    vias = {v['idenvia']: v for v in originals['vias']}
    streets = collections.defaultdict(set)
    observed = collections.Counter()
    valid_keys = {key(r) for r in rows}
    for p in originals['portales']:
        v = vias.get(p['idenvia'])
        if v is None:
            continue
        k = (p['codpostal'], v['identidad'])
        if k in valid_keys:
            observed[k] += 1
            streets[k].update(n.strip() for n in [v['nomcalle_cast'], v['nomcalle_eusk']] if n.strip())
    assert observed == {key(r): r['numero_portales'] for r in rows}
    reference = output_repo / 'apps/mobile/tool/data/postal_navarra'
    reference.mkdir(parents=True, exist_ok=True)
    for name in [JSON_NAME, CSV_NAME]:
        (reference / name).write_bytes(raw[name])
    (reference / 'LEEME_ORIGEN_Y_USO.md').write_bytes(readme)
    (reference / 'control_calidad.json').write_bytes(quality)
    db_path = reference / 'riderbiz_postal_navarra.sqlite3'
    db_path.unlink(missing_ok=True)
    con = sqlite3.connect(db_path)
    con.executescript('''
PRAGMA foreign_keys=ON;
PRAGMA user_version=1;
CREATE TABLE dataset(version TEXT PRIMARY KEY, metadata_json TEXT NOT NULL);
CREATE TABLE municipality(gdp_id TEXT PRIMARY KEY, name_cast TEXT NOT NULL, name_eusk TEXT NOT NULL);
CREATE TABLE locality(gdp_id TEXT PRIMARY KEY, municipality_gdp_id TEXT NOT NULL REFERENCES municipality(gdp_id), name_cast TEXT NOT NULL, name_eusk TEXT NOT NULL, province TEXT NOT NULL, country TEXT NOT NULL CHECK(country='ES'));
CREATE TABLE postal_locality(country TEXT NOT NULL CHECK(country='ES'), postal_code TEXT NOT NULL CHECK(typeof(postal_code)='text' AND length(postal_code)=5 AND postal_code NOT GLOB '*[^0-9]*'), locality_gdp_id TEXT NOT NULL REFERENCES locality(gdp_id), portal_count INTEGER NOT NULL CHECK(portal_count>0), requires_review INTEGER NOT NULL CHECK(requires_review IN (0,1)), review_reason TEXT NOT NULL, dataset_version TEXT NOT NULL REFERENCES dataset(version), PRIMARY KEY(country,postal_code,locality_gdp_id));
CREATE TABLE street(country TEXT NOT NULL, postal_code TEXT NOT NULL, locality_gdp_id TEXT NOT NULL, name TEXT NOT NULL, PRIMARY KEY(country,postal_code,locality_gdp_id,name), FOREIGN KEY(country,postal_code,locality_gdp_id) REFERENCES postal_locality(country,postal_code,locality_gdp_id));
CREATE INDEX postal_lookup ON postal_locality(country,postal_code);
''')
    con.execute('INSERT INTO dataset VALUES(?,?)', (VERSION, json.dumps(meta, ensure_ascii=False, sort_keys=True)))
    places, incidents = [], []
    for row in sorted(rows, key=key):
        cp, entity = key(row)
        assert re.fullmatch(r'\d{5}', cp) and row['pais'] == 'ES'
        review = (cp == '31600' and entity != '227') or (entity == '227' and cp != '31600')
        reason = 'Contrasta con la referencia Burlada/Burlata 31600; asociación de portales pendiente de validar.' if review else ''
        if review:
            incidents.append({**row, 'motivo_revision': reason})
        municipality = (row['codigo_municipio_gdp'], row['municipio_cast'], row['municipio_eusk'])
        locality = (entity, row['codigo_municipio_gdp'], row['localidad_cast'], row['localidad_eusk'], row['provincia'], row['pais'])
        con.execute('INSERT OR IGNORE INTO municipality VALUES(?,?,?)', municipality)
        con.execute('INSERT OR IGNORE INTO locality VALUES(?,?,?,?,?,?)', locality)
        assert con.execute('SELECT * FROM locality WHERE gdp_id=?', (entity,)).fetchone() == locality
        con.execute('INSERT INTO postal_locality VALUES(?,?,?,?,?,?,?)', ('ES', cp, entity, row['numero_portales'], int(review), reason, VERSION))
        for name in sorted(streets[(cp, entity)]):
            con.execute('INSERT INTO street VALUES(?,?,?,?)', ('ES', cp, entity, name))
        places.append(dict(id='es-gdp-entidad-' + entity, countryCode='ES', postalCode=cp,
                           locality=row['localidad_cast'], municipality=row['municipio_cast'],
                           province=row['provincia'], aliases=aliases(row['localidad_cast'], row['localidad_eusk']),
                           streets=sorted(streets[(cp, entity)]), requiresAddressReview=review))
    con.commit()
    assert con.execute('PRAGMA integrity_check').fetchone()[0] == 'ok'
    assert not con.execute('PRAGMA foreign_key_check').fetchall()
    # sqlite iterdump sorts tables alphabetically, which would insert locality
    # before its parent municipality. Keep foreign keys enabled during restore.
    dump = list(con.iterdump())
    statements = [s for s in dump if s.startswith('CREATE TABLE')]
    for table in ['dataset', 'municipality', 'locality', 'postal_locality', 'street']:
        statements.extend(s for s in dump if s.startswith(f'INSERT INTO "{table}"'))
    statements.extend(s for s in dump if s.startswith('CREATE INDEX'))
    sql = '\n'.join(['BEGIN TRANSACTION;', *statements, 'PRAGMA user_version=1;', 'COMMIT;']) + '\n'
    (reference / 'riderbiz_postal_navarra.sql').write_text(sql, encoding='utf-8')
    con.close()
    metadata = dict(version=VERSION, source=meta['fuente'], attribution='Fuente Gobierno de Navarra — Gestor de Direcciones Postales, CC BY 4.0. Tratamiento y agrupación para RiderBiz.',
                    sourceFeatures=181185, excludedPortals=9, records=979, postcodes=264,
                    sharedPostcodes=140, complete=False, downloadDate=meta['fecha_descarga_utc'],
                    origin=meta['catalogo_origen'], sourceFiles={n: dict(sha256=HASHES[n], driveId=DRIVE_IDS[n]) for n in HASHES},
                    reviewRelations=incidents, sqliteSha256=sha(db_path.read_bytes()))
    compiled = dict(metadata=metadata, places=places)
    packed = base64.b64encode(gzip.compress(json.dumps(compiled, ensure_ascii=False, separators=(',', ':')).encode(), mtime=0)).decode()
    dart = '''// Derived exclusively from RiderBiz Drive's Navarra GDP table and its source ZIP.
// Rebuild with tool/import_drive_postal.py. GDP identifiers are not INE codes.
import 'dart:convert';
import 'dart:io';
import 'postal_resolver.dart';

final Map<String,dynamic> _navarraData = jsonDecode(utf8.decode(gzip.decode(base64Decode(_packed)))) as Map<String,dynamic>;
final Map<String,dynamic> navarraPostalMetadata = Map.unmodifiable(_navarraData['metadata'] as Map<String,dynamic>);
final PostalCatalog riderbizNavarraPostalCatalog = PostalCatalog(
  version: navarraPostalMetadata['version'] as String,
  places: (_navarraData['places'] as List).map((value) {
    final p=value as Map<String,dynamic>;
    return PostalPlace(id:p['id'] as String,countryCode:p['countryCode'] as String,
      postalCode:p['postalCode'] as String,locality:p['locality'] as String,
      municipality:p['municipality'] as String,province:p['province'] as String,
      source:navarraPostalMetadata['source'] as String,
      aliases:(p['aliases'] as List).cast<String>(),provinceAliases:const ['Nafarroa','Comunidad Foral de Navarra'],
      streetNames:(p['streets'] as List).cast<String>(), requiresAddressReview:p['requiresAddressReview'] as bool);
  }),
);
const _packed = '__PACKED__';
'''.replace('__PACKED__', packed)
    target = output_repo / 'apps/mobile/lib/features/postal/postal_navarra_catalog.dart'
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(dart, encoding='utf-8')
    (reference / 'manifest.json').write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps({k: metadata[k] for k in ['version', 'records', 'postcodes', 'sqliteSha256']}))
    return compiled


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    build(sys.argv[1], sys.argv[2])
