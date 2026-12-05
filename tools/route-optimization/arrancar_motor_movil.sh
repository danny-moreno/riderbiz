#!/bin/bash
# RiderBiz · Arranca el motor de rutas local (VROOM + OSRM) en el Mac y lo
# conecta al Samsung por USB. Mientras no haya servidor propio (B1 aplazado
# por Danny hasta registrar la startup), optimizar en el móvil necesita esto.
# Uso: bash tools/route-optimization/arrancar_motor_movil.sh [ID_DISPOSITIVO]
set -euo pipefail
cd "$(dirname "$0")"
DEVICE="${1:-RF8M204LPGA}"
ADB="${ADB:-$HOME/Library/Android/sdk/platform-tools/adb}"

colima status riderbiz >/dev/null 2>&1 || colima start riderbiz
docker-compose up -d >/dev/null
for i in $(seq 1 30); do
  if python3 -c "import runtime_rutas as r, sys; sys.exit(0 if r.probe() else 1)" 2>/dev/null; then break; fi
  sleep 2
done
python3 -c "import runtime_rutas as r, sys; sys.exit(0 if r.probe() else 1)" \
  || { echo "El motor no responde en el Mac."; exit 1; }

"$ADB" kill-server >/dev/null 2>&1 || true
"$ADB" start-server >/dev/null 2>&1
"$ADB" -s "$DEVICE" wait-for-device
for port in 3000 5000; do "$ADB" -s "$DEVICE" reverse "tcp:$port" "tcp:$port" >/dev/null; done
if "$ADB" -s "$DEVICE" shell '(printf "GET /health HTTP/1.0\r\n\r\n"; sleep 2) | toybox nc 127.0.0.1 3000' | grep -q "200 OK"; then
  echo "Motor de rutas listo: el móvil ya puede optimizar mientras siga conectado por cable."
else
  echo "El motor funciona en el Mac, pero el móvil no lo alcanza. Revisa el cable USB."
  exit 1
fi
