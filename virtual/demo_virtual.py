#!/usr/bin/env python3
"""
demo_virtual.py — Demonstração interativa dos cenários virtuais
Uso:
    python3 demo_virtual.py            # roda todos os cenários
    python3 demo_virtual.py --scenario pops
    python3 demo_virtual.py --scenario pedal
    python3 demo_virtual.py --interactive   # menu interativo
"""
import sys, os, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from virtual_ecu import VirtualECU
from virtual_esp32 import VirtualESP32
from virtual_ios import VirtualIOSApp


def bar(value, max_value=100, width=30):
    filled = int(value / max_value * width)
    return "#" * filled + "-" * (width - filled)


def print_state(label, esp, app=None):
    t = esp.telemetry
    print(f"  {label:<28} RPM={t.get('rpm',0):>5}  TPS={t.get('throttle',0):>3}%  "
          f"Vel={t.get('speed',0):>3} km/h  Cool={t.get('coolant',0):>3}°C  "
          f"Etanol={t.get('ethanol',0):>3}%  Pedal={t.get('pedal',0):>5.1f}%  "
          f"Pops={'ON ' if t.get('pops') else 'off'}  Shift={'ON ' if t.get('shift') else 'off'}")


def scenario_idle():
    print("\n=== CENÁRIO 1: Marcha lenta (idle) ===")
    ecu, esp, app = VirtualECU(), None, None
    esp = VirtualESP32(ecu)
    app = VirtualIOSApp(esp)
    app.connect()
    for _ in range(20):
        app.step(dt=0.1, pedal=0)
    print_state("Idle (20 passos)", esp, app)
    print("  Esperado: RPM ~800, TPS ~0, sem pops/shift")


def scenario_acceleration():
    print("\n=== CENÁRIO 2: Aceleração (pedal 100%) ===")
    ecu = VirtualECU()
    esp = VirtualESP32(ecu)
    app = VirtualIOSApp(esp)
    app.connect()
    app.set_pedal_delay(0)
    for i in range(30):
        app.step(dt=0.1, pedal=100)
        if i % 10 == 0:
            print_state(f"  t+{i*0.1:.1f}s", esp, app)
    print("  Esperado: RPM sobe até ~6000, velocidade aumenta")


def scenario_pops():
    print("\n=== CENÁRIO 3: Pops & Bangs ===")
    ecu = VirtualECU()
    esp = VirtualESP32(ecu)
    app = VirtualIOSApp(esp)
    app.connect()
    app.set_pops(True)
    # Acelera até RPM alto
    for _ in range(40):
        app.step(dt=0.1, pedal=100)
    print_state("Acelerando (pedal 100%)", esp, app)
    # Solta o pedal de repente (TPS cai, RPM ainda alto)
    for _ in range(10):
        app.step(dt=0.1, pedal=0)
    print_state("Pedal solto (pops?)", esp, app)
    print("  Esperado: POPS ON quando TPS<=5% e RPM>2500")


def scenario_flatshift():
    print("\n=== CENÁRIO 4: Flatshift / Hardshift ===")
    ecu = VirtualECU()
    esp = VirtualESP32(ecu)
    app = VirtualIOSApp(esp)
    app.connect()
    app.set_flatshift(True)
    app.set_hardshift(True)
    for _ in range(50):
        app.step(dt=0.1, pedal=100)
    print_state("Pedal 100% (shift?)", esp, app)
    print("  Esperado: SHIFT ON quando TPS>85% e RPM>4000")


def scenario_pedal_delay():
    print("\n=== CENÁRIO 5: Pedal delay (0ms vs 500ms) ===")
    for delay in (0, 500):
        ecu = VirtualECU()
        esp = VirtualESP32(ecu)
        app = VirtualIOSApp(esp)
        app.connect()
        app.set_pedal_delay(delay)
        print(f"  Delay = {delay} ms:")
        for i in range(5):
            app.step(dt=0.1, pedal=100)
            print(f"    passo {i+1}: pedal filtrado = {esp.pedal_filtered:5.1f}%  (alvo 100%)")
        print(f"  -> {'Resposta imediata' if delay == 0 else 'Resposta suavizada/atrasada'}")


def scenario_ethanol():
    print("\n=== CENÁRIO 6: Etanol (flex) ===")
    ecu = VirtualECU()
    esp = VirtualESP32(ecu)
    app = VirtualIOSApp(esp)
    app.connect()
    for ethanol in (0, 50, 85, 100):
        ecu.set_ethanol(ethanol)
        app.step(dt=0.1, pedal=0)
        print(f"  Etanol real: {ethanol:>3}%  ->  app lê: {app.state['ethanol']:>3}%  "
              f"(coolant={app.state['coolant']}°C, rpm={app.state['rpm']})")


SCENARIOS = {
    "idle": scenario_idle,
    "acceleration": scenario_acceleration,
    "pops": scenario_pops,
    "flatshift": scenario_flatshift,
    "pedal": scenario_pedal_delay,
    "ethanol": scenario_ethanol,
}


def main():
    args = sys.argv[1:]
    if "--interactive" in args:
        print("Cenários disponíveis:", ", ".join(SCENARIOS))
        choice = input("Escolha (ou Enter para todos): ").strip().lower()
        if choice in SCENARIOS:
            SCENARIOS[choice]()
        else:
            for fn in SCENARIOS.values():
                fn()
    elif "--scenario" in args:
        idx = args.index("--scenario")
        name = args[idx + 1] if idx + 1 < len(args) else ""
        if name in SCENARIOS:
            SCENARIOS[name]()
        else:
            print(f"Cenário desconhecido: {name}. Opções: {', '.join(SCENARIOS)}")
            sys.exit(1)
    else:
        print("=== DEMO VIRTUAL — Astra ECU (sem hardware) ===")
        for fn in SCENARIOS.values():
            fn()
        print("\n=== FIM DA DEMO ===")
        print("Todos os cenários executados. Próximo: rodar no ESP32 real.")


if __name__ == "__main__":
    main()
