#!/usr/bin/env python3
"""
test_virtual.py — Testes virtuais (sem hardware)
Roda: python3 test_virtual.py
Cobre: ECU CAN, pedal delay, pops & bangs, flatshift/hardshift, app iOS.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from virtual_ecu import VirtualECU
from virtual_esp32 import VirtualESP32
from virtual_ios import VirtualIOSApp

PASS = FAIL = 0

def check(name, cond, detail=""):
    global PASS, FAIL
    if cond:
        PASS += 1
        print(f"  [OK]   {name} {detail}")
    else:
        FAIL += 1
        print(f"  [FAIL] {name} {detail}")

def make_stack():
    ecu = VirtualECU()
    esp = VirtualESP32(ecu)
    app = VirtualIOSApp(esp)
    return ecu, esp, app

print("=== 1. ECU: marcha lenta ===")
ecu, esp, app = make_stack()
ecu.step(dt=0.1, throttle_target=0)
check("RPM em marcha lenta ~800", 600 < ecu.rpm < 1000, f"(rpm={ecu.rpm:.0f})")
check("TPS ~0 em marcha lenta", ecu.throttle < 5, f"(tps={ecu.throttle:.1f})")

print("=== 2. ECU: aceleração ===")
ecu, esp, app = make_stack()
for _ in range(50):
    ecu.step(dt=0.1, throttle_target=100)
check("RPM sobe com TPS 100%", ecu.rpm > 4000, f"(rpm={ecu.rpm:.0f})")
check("Velocidade sobe", ecu.speed > 10, f"(speed={ecu.speed:.1f} km/h)")

print("=== 3. Pedal delay (filtro) ===")
ecu, esp, app = make_stack()
esp.set_pedal_delay(0)
esp.step(dt=0.1, pedal_target=100)
check("Delay 0ms: pedal imediato", esp.pedal_filtered > 95, f"(filtered={esp.pedal_filtered:.1f})")

ecu, esp, app = make_stack()
esp.set_pedal_delay(500)
esp.step(dt=0.1, pedal_target=100)
check("Delay 500ms: pedal atrasado", esp.pedal_filtered < 50, f"(filtered={esp.pedal_filtered:.1f})")

print("=== 4. Pops & Bangs ===")
ecu, esp, app = make_stack()
esp.set_pops(True)
ecu.set_rpm(3500); ecu.set_throttle(0)
esp.step(dt=0.1, pedal_target=0)
check("Pops ativo (TPS<=5, RPM>2500)", esp.pops_triggered, f"(rpm={ecu.rpm:.0f}, tps={ecu.throttle:.1f})")

ecu, esp, app = make_stack()
esp.set_pops(True)
ecu.set_rpm(800); ecu.set_throttle(0)
esp.step(dt=0.1, pedal_target=0)
check("Pops inativo em marcha lenta", not esp.pops_triggered, f"(rpm={ecu.rpm:.0f})")

ecu, esp, app = make_stack()
esp.set_pops(False)
ecu.set_rpm(3500); ecu.set_throttle(0)
esp.step(dt=0.1, pedal_target=0)
check("Pops desligado no app", not esp.pops_triggered)

print("=== 5. Flatshift / Hardshift ===")
# RPM sobe gradualmente (física) — precisa de vários passos até >4000
def drive_to_rpm(esp, target_rpm, pedal=100, max_steps=200):
    for _ in range(max_steps):
        esp.step(dt=0.1, pedal_target=pedal)
        if esp.ecu.rpm >= target_rpm:
            break
    return esp

ecu, esp, app = make_stack()
esp.set_flatshift(True)
drive_to_rpm(esp, 4500)
check("Flatshift ativo (TPS>85, RPM>4000)", esp.shift_triggered, f"(rpm={ecu.rpm:.0f}, pedal={esp.pedal_filtered:.1f})")

ecu, esp, app = make_stack()
esp.set_hardshift(True)
drive_to_rpm(esp, 4500)
check("Hardshift ativo", esp.shift_triggered, f"(rpm={ecu.rpm:.0f})")

ecu, esp, app = make_stack()
esp.set_flatshift(True)
esp.step(dt=0.1, pedal_target=20)
check("Flatshift inativo com pedal baixo", not esp.shift_triggered, f"(pedal={esp.pedal_filtered:.1f})")

print("=== 6. App iOS (BLE) ===")
ecu, esp, app = make_stack()
check("Scan encontra AstraECU", "AstraECU" in app.scan())
app.connect()
check("App conectado", app.connected and esp.ble_connected)
app.set_pops(True)
check("Toggle pops reflete no ESP32", esp.pops_enabled)
app.set_pedal_delay(250)
check("Pedal delay 250ms propagado", esp.pedal_delay_ms == 250)
app.step(dt=0.1, pedal=100)
check("Telemetria chega no app", app.state["rpm"] > 0, f"(rpm={app.state['rpm']})")
check("Telemetria: TPS decodificado", 0 <= app.state["throttle"] <= 100, f"(tps={app.state['throttle']})")
check("Telemetria: etanol presente", 0 < app.state["ethanol"] <= 100, f"(etanol={app.state['ethanol']}%)")

print("=== 7. PIDs OBD-II ===")
ecu, esp, app = make_stack()
ecu.set_rpm(3000); ecu.set_throttle(50); ecu.set_coolant(90); ecu.set_ethanol(85)
frame = ecu.request(0x01, 0x0C)
check("PID 0x0C (RPM) formato", frame[1] == 0x41 and frame[2] == 0x0C, f"({frame.hex()})")
frame = ecu.request(0x01, 0x11)
check("PID 0x11 (TPS) formato", frame[1] == 0x41 and frame[2] == 0x11, f"({frame.hex()})")
frame = ecu.request(0x01, 0x0F)
check("PID 0x0F (temp) formato", frame[1] == 0x41 and frame[2] == 0x0F, f"({frame.hex()})")
frame = ecu.request(0x01, 0x5C)
check("PID 0x5C (etanol) formato", frame[1] == 0x41 and frame[2] == 0x5C, f"({frame.hex()})")

print()
print(f"RESULTADO: {PASS} OK, {FAIL} FAIL")
sys.exit(1 if FAIL else 0)
