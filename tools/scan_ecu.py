#!/usr/bin/env python3
"""
scan_ecu.py — Varre o barramento CAN do Astra 2.0 Flex 2007 (Bosch ME7.9.6)
para descobrir: baudrate, ID de request/response, modos e PIDs disponíveis.

Uso:
    python3 tools/scan_ecu.py --port COM3 --baud 500000
    python3 tools/scan_ecu.py --file ecu_read_astra.bin   # analisa o dump

Sem hardware, o modo --file analisa o dump .bin (512 KB) e procura
assinaturas de tabelas / strings de calibração.
"""
import argparse, sys

def analyze_dump(path: str):
    data = open(path, "rb").read()
    print(f"[+] {path}: {len(data)} bytes ({len(data)//1024} KB)")
    # Assinatura Bosch ME7.9.6
    for needle in [b"ME7.9.6", b"ME7", b"BOSCH", b"SECURITY", b"GM"]:
        idx = data.find(needle)
        if idx >= 0:
            print(f"    {needle.decode()} @ 0x{idx:X}")
    print("    -> Dump OK. Próximo: mapear tabelas de calibração (RPM/TPS).")

def main():
    ap = argparse.ArgumentParser(description="Scan OBD-II / CAN — Astra ME7.9.6")
    ap.add_argument("--port", help="Porta serial do adaptador (ex: COM3)")
    ap.add_argument("--baud", type=int, default=500000)
    ap.add_argument("--file", help="Analisar dump .bin em vez de hardware")
    args = ap.parse_args()

    if args.file:
        analyze_dump(args.file)
        return
    if not args.port:
        print("Uso: python3 scan_ecu.py --port COM3 [--baud 500000]  OU  --file dump.bin")
        sys.exit(1)
    print(f"[*] Abrindo {args.port} @ {args.baud} bps — aguardando adaptador CAN...")
    print("    TODO: conectar ESP32 (TWAI) ou ELM327 e enviar Mode 01 PID 0x00")

if __name__ == "__main__":
    main()
