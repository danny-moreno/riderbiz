#!/bin/bash
# RB-QA-001 · Batería de regresión obligatoria antes de cada instalación.
# 1) Suite completa. 2) Etiquetas reales de Drive leídas en el Mac (texto en
# una carpeta temporal que se borra al terminar; nada se guarda en el repo).
# Si algo falla, termina con error y no se instala.
set -euo pipefail
cd "$(dirname "$0")/../.."
LABELS_DIR="${RB_LABELS_SOURCE:-$(ls -d "$HOME"/Library/CloudStorage/GoogleDrive-*/"Mi unidad"/RIDERBIZ/Etiquetas* | head -1)}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
swiftc -O tool/regression/ocr.swift -o "$WORK/ocr" 2>/dev/null
mkdir -p "$WORK/txt"
for f in "$LABELS_DIR"/*.jpg; do
  "$WORK/ocr" "$f" "$WORK/txt/$(basename "$f" .jpg).txt"
done
fvm flutter test
RB_LABELS="$WORK/txt" fvm flutter test test/regression/real_labels_regression_test.dart test/regression/piece_keys_regression_test.dart
echo "RB-QA-001: batería superada."
