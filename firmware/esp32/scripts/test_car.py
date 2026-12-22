#!/usr/bin/env python3
"""
test_car.py — Script de teste do ESP32 (CAN + BLE) antes do app iOS
Uso:
    python3 test_car.py --port COM3          # Windows
    python3 test_car.py --port /dev/ttyUSB0  # Linux/WSL
    python3 test_car.py --list               # lista portas seriais
    python3 test_car.py --port COM3 --scan   # scan OBD-II + telemetria

O firmware diag (firmware/esp32/diag/main.cpp) emite JSON por linha:
  {"type":"boot",...}  {"type":"can",...}  {"type":"pedal",...}
  {"type":"stats",...} {"type":"scan",...}
"""
import argparse, json, sys, time

try:
    import serial
    from serial.tools import list_ports
except ImportError:
    print("pyserial nao instalado. Rode: pip install pyserial")
    sys.exit(1)


def list_ports_fn():
    ports = list_ports.comports()
    if not ports:
        print("Nenhuma porta serial encontrada. Conecte o ESP32 via USB.")
        return
    for p in ports:
        print(f"  {p.device}  -  {p.description}")


def run(port: str, baud: int = 115200, scan: bool = False, seconds: int = 30):
    print(f"[*] Abrindo {port} @ {baud} bps ...")
    try:
        ser = serial.Serial(port, baud, timeout=1)
    except Exception as e:
        print(f"[!] Erro ao abrir {port}: {e}")
        print("    Dica: feche o monitor serial do PlatformIO / Arduino IDE.")
        sys.exit(1)

    print("[*] Aguardando boot do ESP32 (JSON)...")
    ser.write(b"\n")
    if scan:
        ser.write(b"s")  # scan OBD-II
    ser.write(b"p")      # leitura do pedal
    ser.write(b"b")      # status BLE

    start = time.time()
    while time.time() - start < seconds:
        line = ser.readline().decode(errors="ignore").strip()
        if not line:
            continue
        try:
            obj = json.loads(line)
        except json.JSONDecodeError:
            print(f"    (raw) {line}")
            continue
        t = obj.get("type")
        if t == "boot":
            print(f"[BOOT] {obj}")
        elif t == "can":
            print(f"[CAN ] id=0x{obj.get('id',0):03X} len={obj.get('len')} data={obj.get('data')}")
        elif t == "pedal":
            print(f"[PEDAL] raw={obj.get('raw')} filtered={obj.get('filtered')} pct={obj.get('pct')}%")
        elif t == "stats":
            print(f"[STATS] rx={obj.get('rx')} tx={obj.get('tx')} ble={obj.get('ble')}")
        elif t == "scan":
            print(f"[SCAN] {obj.get('value')}")
        else:
            print(f"[{t.upper()}] {obj}")

    ser.close()
    print("[*] Teste concluido. Se nao viu [CAN], verifique: cabo OBD, transceiver CAN (500k) e se o carro esta ligado.")


def main():
    ap = argparse.ArgumentParser(description="Teste ESP32 CAN+BLE — Astra ME7.9.6")
    ap.add_argument("--port", help="Porta serial (ex: COM3 ou /dev/ttyUSB0)")
    ap.add_argument("--baud", type=int, default=115200)
    ap.add_argument("--seconds", type=int, default=30)
    ap.add_argument("--scan", action="store_true", help="Enviar comando de scan OBD-II")
    ap.add_argument("--list", action="store_true", help="Listar portas seriais")
    args = ap.parse_args()

    if args.list or not args.port:
        list_ports_fn()
        if not args.port:
            sys.exit(0)
    run(args.port, args.baud, args.scan, args.seconds)


if __name__ == "__main__":
    main()
