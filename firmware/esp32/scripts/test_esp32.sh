#!/usr/bin/env bash
# Astra ECU — Teste do ESP32 (Linux/WSL)
# Uso: ./test_esp32.sh /dev/ttyUSB0 [--scan]
set -euo pipefail

PORT="${1:-/dev/ttyUSB0}"
SCAN_FLAG=""
if [[ "${2:-}" == "--scan" ]]; then SCAN_FLAG="--scan"; fi

cd "$(dirname "$0")/.."

echo "==> 1/3 Verificando PlatformIO..."
command -v pio >/dev/null 2>&1 || pip install -q platformio

echo "==> 2/3 Compilando firmware diag (CAN + BLE)..."
pio run -e diag

echo "==> 3/3 Enviando para o ESP32 ($PORT)..."
pio run -e diag -t upload --upload-port "$PORT"

echo "==> Monitorando (Ctrl+C para sair)..."
python3 scripts/test_car.py --port "$PORT" --seconds 30 $SCAN_FLAG
