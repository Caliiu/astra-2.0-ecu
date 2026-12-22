#!/usr/bin/env python3
"""
analyze_bin.py — Análise rápida do dump da ECU (512 KB, Bosch ME7.9.6)

Uso:
    python3 tools/analyze_bin.py "ecu_read_astra.bin"
"""
import sys, hashlib

def main(path: str):
    data = open(path, "rb").read()
    print(f"Arquivo : {path}")
    print(f"Tamanho : {len(data)} bytes ({len(data)//1024} KB)")
    print(f"MD5     : {hashlib.md5(data).hexdigest()}")
    print(f"Header  : {data[:16].hex(' ')}")
    # Strings legíveis
    out, cur = [], b""
    for b in data:
        if 32 <= b < 127:
            cur += bytes([b])
        else:
            if len(cur) >= 6: out.append(cur.decode())
            cur = b""
    print(f"\nStrings (>=6 chars): {len(out)}")
    for s in out[:20]:
        print(f"  {s!r}")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Uso: python3 analyze_bin.py <dump.bin>")
        sys.exit(1)
    main(sys.argv[1])
