#!/usr/bin/env python3
"""Generate lib/features/postal/street_types.dart from the study list (ADR-012)."""
import csv
from pathlib import Path
here = Path(__file__).resolve().parent
src = here / 'abreviaturas_tipo_via_etiqueta_v3.csv'
rows = list(csv.DictReader(src.open(encoding='utf-8'), delimiter=';'))
out = [f"// GENERATED from tool/street_types/{src.name} by tool/street_types/generate.py.",
       "// Study «Medir calles parecidas por CP en España» (INE TiposVia + label practice).",
       "// A test keeps both in sync. Do not edit by hand.", "",
       "/// Street-type form → (group, before/after the name, ambiguous: removed",
       "/// from the name but never used to tell streets apart).",
       "const streetTypeForms = <String, ({String group, bool after, bool ambiguous})>{"]
for r in rows:
    f = r['forma_normalizada'].replace('\\', '\\\\').replace("'", "\\'")
    out.append(f"  '{f}': (group: '{r['grupo']}', after: {'true' if r['posicion'] == 'después' else 'false'}, "
               f"ambiguous: {'true' if r['ambigua_no_desempata'] == 'sí' else 'false'}),")
out.append('};')
(here.parent.parent / 'lib/features/postal/street_types.dart').write_text('\n'.join(out) + '\n', encoding='utf-8')
print(len(rows), 'forms')
