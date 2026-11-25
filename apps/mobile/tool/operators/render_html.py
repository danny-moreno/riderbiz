#!/usr/bin/env python3
"""Render operadoras_espana.json (single source) to the Drive HTML directory."""
import html, json, sys
from pathlib import Path

here = Path(__file__).resolve().parent
doc = json.loads((here / 'operadoras_espana.json').read_text(encoding='utf-8'))
e = html.escape
sections = []
for name in dict.fromkeys(x['section'] for x in doc['entries']):
    rows = [x for x in doc['entries'] if x['section'] == name]
    def row(x):
        names = {y['appBrand']: y['name'] for y in doc['entries'] if y.get('appBrand') and not y.get('lastMile')}
        recognised = ('No es última milla: se lee como %s' % e(names.get(x['lastMile'], x['lastMile'])) if x.get('lastMile')
                      else 'Sí · nombre exacto impreso' if x['appBrand']
                      else 'No: nunca se asigna como operador' if x['kind'] == 'shipper' else 'No')
        source = '<a href="%s">Fuente</a>' % e(x['source']) if x['source'] else 'Por verificar'
        return ('<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>'
                % (e(x['name']), e(x['classification']), recognised, e(x['checked']), source))
    body = ''.join(row(x) for x in rows)
    sections.append(f"<section><h2>{e(name)}</h2><table><thead><tr><th>Marca / entidad</th><th>Clasificación</th>"
                    f"<th>Reconocida en RiderBiz</th><th>Comprobado</th><th>Evidencia</th></tr></thead><tbody>{body}</tbody></table></section>")
changes = ''.join(f'<li>{e(c)}</li>' for c in doc['changes'])
page = f"""<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>RiderBiz · {e(doc['title'])}</title>
<style>body{{font:16px/1.55 system-ui,sans-serif;color:#172125;margin:auto;max-width:1400px;padding:36px;background:#f6f8f7}}header{{background:#102d33;color:white;padding:30px;border-radius:16px}}h1{{font-size:32px;margin:5px 0}}h2{{color:#102d33;margin-top:36px}}a{{color:#076d65}}header small{{color:#b9f227}}.notice{{background:#fff4d3;border-left:5px solid #c88b00;padding:20px;margin:24px 0}}section{{background:white;padding:24px;border-radius:12px;margin-top:18px}}table{{border-collapse:collapse;width:100%;font-size:14px}}th{{background:#102d33;color:white;text-align:left}}td,th{{padding:12px;border-bottom:1px solid #dce3e0;vertical-align:top}}tr:nth-child(even){{background:#f1f7f5}}</style>
<header><small>RIDERBIZ · INTELIGENCIA DE MERCADO</small><h1>{e(doc['title'])}</h1><p>Versión {e(doc['version'])} · {e(doc['date'])} · Listado único: la app reconoce operadores a partir de este mismo listado.</p></header>
<div class="notice"><strong>Regla.</strong> {e(doc['rule'])}<ul>{changes}</ul><p>No es el censo registral completo: la relación oficial vigente del Registro postal sigue pendiente (ver v0.1).</p></div>
{''.join(sections)}
<footer>Fuente de datos: tool/operators/operadoras_espana.json en el repositorio RiderBiz.</footer></html>"""
out = Path(sys.argv[1]) if len(sys.argv) > 1 else here / 'RiderBiz_Operadoras_Espana_2026.html'
out.write_text(page, encoding='utf-8')
print(out)
