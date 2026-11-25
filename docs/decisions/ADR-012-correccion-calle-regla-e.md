# ADR-012 · Corrección de la calle durante la lectura: regla E, lenguas y tipo de vía

- **Estado:** EN PRUEBAS. Lo aprobó Danny para pruebas en el hilo del proyecto (22/11/2026, mensaje cmsg_01NWyCGge5rcZj482Kj2hqETVXL1X81wjswyx8cWa3CnBw). No es definitivo hasta superar el criterio de aceptación con etiquetas reales.
- **Contexto:** DEC-2026-003 (reducir tiempos), DEC-2026-004 y RB-DIR-001 (corrección de direcciones), ADR-011 (geocodificación), RB-OCR-039 (lectura, objetivo de 2 s y máximo de 4 s), DEC-2026-006.
- **Evidencia:** RB-RES-DIR-002 v1.2 (análisis nacional con el callejero del INE de julio de 2026, CC BY 4.0, en el Drive) y etiquetas reales: Correos Express ePAQ24 con «C.» y GLS vía Logisfashion con «Calle».

## Problema
La cámara lee mal alguna letra de la calle. La lectura se alargaba más allá de 2-4 s esperando un fotograma perfecto, o una lectura que el mapa reconociera exactamente.

## Decisión
1. **Lista cerrada de tipos de vía:** `apps/mobile/tool/street_types/abreviaturas_tipo_via_etiqueta_v3.csv` (sustituye a la v2), con 301 formas, en castellano, catalán/valenciano, gallego y euskera, oficiales y no oficiales. Se genera en `lib/features/postal/street_types.dart` y un test mantiene los dos sincronizados. El tipo se separa del nombre. Las 32 formas ambiguas (entre ellas CAL, PLA, PI, AVE, CALL, PARQUE, COLONIA y BIDEA) se quitan del nombre, pero nunca dan tipo. Se genera con `tool/street_types/generate.py`.
2. **El tipo es opcional.** Sin tipo, se compara el nombre. El tipo solo desempata entre calles del mismo nombre, solo si se leyó exacto y no es ambiguo, y solo si al quitar ese token mejora la distancia (variante L1p). Quitar un tipo leído con un error (L1+F) queda fuera. Con un 20 % de etiquetas sin tipo, la lista sube la corrección automática del 54 % al 94 % sin añadir errores (RB-RES-DIR-002).
3. **La distancia se calcula con y sin el primer token** y se usa la mínima, para no comerse parte del nombre (CAMINO REAL, PLAZA DE TOROS).
4. **Lenguas:** la distancia a una calle es la mínima entre sus variantes, separadas por «/» como en el INE.
5. **Regla E**, dentro del CP leído:
   - distancia de 2 letras como máximo tras normalizar;
   - el portal leído existe: los candidatos son las direcciones que el mapa encuentra con ese portal;
   - margen de al menos 2 letras con la segunda calle más parecida;
   - la coincidencia exacta también necesita margen;
   - siempre aviso si el nombre se repite en el CP sin desempate posible, si la lectura es de baja confianza (menos de 4 letras) o si no hay candidato.
6. **Trazabilidad:** la lectura aceptada se guarda al momento. Al finalizar, la calle se corrige a la ortografía oficial, marcada y con opción de deshacer (RB-DIR-001). Diagnóstico solo con metadatos: `REAL_RULE_E outcome, distance, margin, candidates` y `REAL_AUTOFIX applied/undone`. Contador persistente: `autofixStats` (aplicadas y deshechas).

## Implementación y límites
- `lib/features/postal/street_rule_e.dart`; `automaticStopCorrection(read:, cp:)` en `stop_position_screen.dart`. Se usa en el lector (`_runMapCheck`) y en la corrección al finalizar.
- La app no lleva el callejero del INE. Los candidatos vienen del mapa del dispositivo y de CartoCiudad, con el portal leído. Para el margen también cuentan las calles del catálogo postal del CP, cuando existen, lo que solo lo hace más estricto.
- Aviso del INE: no aplica mientras la app no incluya sus datos. Si se incorporan, la app mostrará la atribución del INE (Callejero del Censo Electoral) y se actualizará cada semestre.

## Criterio de aceptación (pruebas)
Con etiquetas reales: correcciones automáticas deshechas por el repartidor por debajo del 0,1 % (`autofixStats`); ninguna calle equivocada guardada sin aviso en la batería RB-QA-001; tiempo de lectura con objetivo de 2 s y máximo de 4 s (RB-OCR-039).

## Alternativas descartadas
Regla sin margen (25 veces más errores con lecturas degradadas); «el exacto gana» (errores con 1 letra); umbral de 1 letra (pocos aciertos); bloquear números o letras sueltas (manda al aviso el 23 % de las lecturas válidas).

## Tests
`test/features/postal/street_rule_e_test.dart` (lista sincronizada, tipo opcional, margen, exacto con margen, nombre repetido, lenguas, baja confianza) y `stop_not_found_test.dart`.
