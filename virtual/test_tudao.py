#!/usr/bin/env python3
"""
test_tudao.py — Teste virtual COMPLETO (tudão) antes do hardware
Cobre: ECU, pedal, Pops, Flatshift, Hardshift, Hardcut, BLE, Mapas, telas iOS.
Uso: python3 test_tudao.py
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from virtual_ecu import VirtualECU
from virtual_esp32 import VirtualESP32
from virtual_ios import VirtualIOSApp
from virtual_maps import (TuningMap, all_presets, preset_original, preset_pops_and_bangs,
                          preset_flatshift, preset_hardcut, preset_street_daily, MapStore,
                          RPM_BREAKPOINTS, TPS_BREAKPOINTS)
from virtual_logs import LogStore

PASS = FAIL = 0
def check(name, cond, detail=""):
    global PASS, FAIL
    if cond:
        PASS += 1; print(f"  [OK]   {name} {detail}")
    else:
        FAIL += 1; print(f"  [FAIL] {name} {detail}")

def make_stack():
    ecu = VirtualECU(); esp = VirtualESP32(ecu); app = VirtualIOSApp(esp)
    return ecu, esp, app

def drive_to_rpm(esp, target, pedal=100, max_steps=300):
    for _ in range(max_steps):
        esp.step(dt=0.1, pedal_target=pedal)
        if esp.ecu.rpm >= target: break
    return esp

print("=" * 60)
print("  ASTRA ECU — TESTE VIRTUAL TUDÃO (sem hardware)")
print("=" * 60)

# ---------- 1. ECU ----------
print("\n=== 1. ECU: marcha lenta / aceleração / PIDs ===")
ecu, esp, app = make_stack()
ecu.step(dt=0.1, throttle_target=0)
check("Marcha lenta ~800 RPM", 600 < ecu.rpm < 1000, f"(rpm={ecu.rpm:.0f})")
check("TPS ~0 em lenta", ecu.throttle < 5, f"(tps={ecu.throttle:.1f})")
ecu, esp, app = make_stack()
for _ in range(50): ecu.step(dt=0.1, throttle_target=100)
check("Aceleração sobe RPM", ecu.rpm > 4000, f"(rpm={ecu.rpm:.0f})")
check("Velocidade sobe", ecu.speed > 10, f"({ecu.speed:.1f} km/h)")
ecu, esp, app = make_stack()
ecu.set_rpm(3000); ecu.set_throttle(50); ecu.set_coolant(90); ecu.set_ethanol(85)
for pid, name in [(0x0C, "RPM"), (0x11, "TPS"), (0x0F, "temp"), (0x5C, "etanol"), (0x04, "carga"), (0x06, "avanço"), (0x0A, "pressão")]:
    f = ecu.request(0x01, pid)
    check(f"PID {name} (0x{pid:02X}) formato", f[1] == 0x41 and f[2] == pid, f"({f.hex()})")

# ---------- 2. Pedal ----------
print("\n=== 2. Pedal: delay 0 / 500ms ===")
ecu, esp, app = make_stack()
esp.set_pedal_delay(0); esp.step(dt=0.1, pedal_target=100)
check("Delay 0ms: pedal imediato", esp.pedal_filtered > 95, f"(filtered={esp.pedal_filtered:.1f})")
ecu, esp, app = make_stack()
esp.set_pedal_delay(500); esp.step(dt=0.1, pedal_target=100)
check("Delay 500ms: pedal atrasado", esp.pedal_filtered < 50, f"(filtered={esp.pedal_filtered:.1f})")
ecu, esp, app = make_stack()
esp.set_pedal_delay(250)
for _ in range(20): esp.step(dt=0.1, pedal_target=100)
check("Delay 250ms: converge p/ 100", esp.pedal_filtered > 90, f"(filtered={esp.pedal_filtered:.1f})")

# ---------- 3. Pops & Bangs ----------
print("\n=== 3. Pops & Bangs ===")
ecu, esp, app = make_stack()
esp.set_pops(True); ecu.set_rpm(3500); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Pops ativo (TPS<=5, RPM>2500)", esp.pops_triggered, f"(rpm={ecu.rpm:.0f}, tps={ecu.throttle:.1f})")
ecu, esp, app = make_stack()
esp.set_pops(True); ecu.set_rpm(800); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Pops inativo em marcha lenta", not esp.pops_triggered, f"(rpm={ecu.rpm:.0f})")
ecu, esp, app = make_stack()
esp.set_pops(False); ecu.set_rpm(3500); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Pops desligado no app", not esp.pops_triggered)

# ---------- 3b. Pops: limiares e intensidade (overlay, ECU original) ----------
ecu, esp, app = make_stack()
esp.set_pops(True); esp.set_pops_min_rpm(4000)
ecu.set_rpm(3500); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Pops: RPM mínimo 4000 inibe em 3500", not esp.pops_active, f"(min_rpm={esp.pops_min_rpm}, rpm={ecu.rpm:.0f})")
ecu, esp, app = make_stack()
esp.set_pops(True); esp.set_pops_min_rpm(4000)
esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(4500); esp._update_features()
check("Pops: RPM mínimo 4000 ativa em 4500", esp.pops_active, f"(rpm={ecu.rpm:.0f})")
ecu, esp, app = make_stack()
esp.set_pops(True); esp.set_pops_max_tps(10)
esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(3500); ecu.set_throttle(8); esp._update_features()
check("Pops: TPS 8% aceito com max_tps=10", esp.pops_active, f"(tps={ecu.throttle:.1f})")
ecu, esp, app = make_stack()
esp.set_pops(True); esp.set_pops_max_tps(5)
esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(3500); ecu.set_throttle(8); esp._update_features()
check("Pops: TPS 8% rejeitado com max_tps=5", not esp.pops_active, f"(tps={ecu.throttle:.1f})")
ecu, esp, app = make_stack()
esp.set_pops(True); esp.set_pops_intensity(1); esp.set_pops_fuel_extra(60); esp.set_pops_ignition_retard(15)
ecu.set_rpm(3500); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Pops intensidade média: fuel 60 / retardo 15", esp.pops_fuel_applied == 60 and esp.pops_retard_applied == 15,
      f"(fuel={esp.pops_fuel_applied}, retardo={esp.pops_retard_applied})")
ecu, esp, app = make_stack()
esp.set_pops(True); esp.set_pops_intensity(2); esp.set_pops_fuel_extra(60); esp.set_pops_ignition_retard(15)
ecu.set_rpm(3500); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Pops forte: fuel 90 / retardo 22 (1.5x)", esp.pops_fuel_applied == 90 and esp.pops_retard_applied == 22,
      f"(fuel={esp.pops_fuel_applied}, retardo={esp.pops_retard_applied})")
ecu, esp, app = make_stack()
esp.set_pops(True); esp.set_pops_intensity(0); esp.set_pops_fuel_extra(60); esp.set_pops_ignition_retard(15)
ecu.set_rpm(3500); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Pops fraco: fuel 30 / retardo 8 (0.5x)", esp.pops_fuel_applied == 30 and esp.pops_retard_applied == 8,
      f"(fuel={esp.pops_fuel_applied}, retardo={esp.pops_retard_applied})")
ecu, esp, app = make_stack()
esp.set_pops(True); esp.set_pops_intensity(2); esp.set_pops_fuel_extra(100); esp.set_pops_ignition_retard(30)
ecu.set_rpm(3500); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Pops forte com teto: fuel 100 / retardo 30 (clamp)", esp.pops_fuel_applied == 100 and esp.pops_retard_applied == 30,
      f"(fuel={esp.pops_fuel_applied}, retardo={esp.pops_retard_applied})")
ecu, esp, app = make_stack()
app.connect(); app.set_pops(True); app.set_pops_min_rpm(3000); app.set_pops_max_tps(12)
app.set_pops_intensity(2); app.set_pops_fuel_extra(80); app.set_pops_ignition_retard(20)
ecu.set_rpm(3500); ecu.set_throttle(0); app.step(dt=0.1, pedal=0)
check("Pops via app: parâmetros propagados p/ ESP32",
      esp.pops_min_rpm == 3000 and esp.pops_max_tps == 12 and esp.pops_intensity == 2
      and esp.pops_fuel_extra == 80 and esp.pops_ignition_retard == 20,
      f"(min={esp.pops_min_rpm}, max_tps={esp.pops_max_tps}, int={esp.pops_intensity})")

# ---------- 4. Flatshift / Hardshift ----------
print("\n=== 4. Flatshift / Hardshift ===")
ecu, esp, app = make_stack()
esp.set_flatshift(True); drive_to_rpm(esp, 4500)
check("Flatshift ativo (TPS>85, RPM>4000)", esp.shift_triggered, f"(rpm={ecu.rpm:.0f}, pedal={esp.pedal_filtered:.1f})")
ecu, esp, app = make_stack()
esp.set_hardshift(True); drive_to_rpm(esp, 4500)
check("Hardshift ativo", esp.shift_triggered, f"(rpm={ecu.rpm:.0f})")
ecu, esp, app = make_stack()
esp.set_flatshift(True); esp.step(dt=0.1, pedal_target=20)
check("Shift inativo com pedal baixo", not esp.shift_triggered, f"(pedal={esp.pedal_filtered:.1f})")

# ---------- 5. Hardcut ----------
print("\n=== 5. Hardcut (limitador seco de competição) ===")
ecu, esp, app = make_stack()
esp.set_hardcut(True); esp.set_hardcut_rpm(6000); esp.set_hardcut_mode(0); esp.set_hardcut_cut_ms(100)
ecu.set_rpm(5999); esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(5999); esp._update_features()
check("Hardcut inativo abaixo do limite", not esp.hardcut_active, f"(rpm={ecu.rpm:.0f})")
ecu, esp, app = make_stack()
esp.set_hardcut(True); esp.set_hardcut_rpm(6000); esp.set_hardcut_mode(0); esp.set_hardcut_cut_ms(100)
ecu.set_rpm(6000); esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(6000); esp._update_features()
check("Hardcut ativa no limite (6000)", esp.hardcut_active, f"(rpm={ecu.rpm:.0f})")
ecu, esp, app = make_stack()
esp.set_hardcut(True); esp.set_hardcut_rpm(6000); esp.set_hardcut_mode(1); esp.set_hardcut_cut_ms(200)
ecu.set_rpm(6500); esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(6500); esp._update_features()
check("Hardcut modo combustível+ignição", esp.hardcut_active and esp.hardcut_mode == 1, f"(mode={esp.hardcut_mode})")
ecu, esp, app = make_stack()
esp.set_hardcut(True); esp.set_hardcut_rpm(4000)
ecu.set_rpm(5000); esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(5000); esp._update_features()
check("Hardcut RPM configurável (4000)", esp.hardcut_active, f"(limite={esp.hardcut_rpm})")
ecu, esp, app = make_stack()
esp.set_hardcut(True); esp.set_hardcut_rpm(6000)
ecu.set_rpm(7000); esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(7000); esp._update_features()
check("Hardcut ativo acima do limite", esp.hardcut_active)
esp.set_hardcut(False); esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(7000); esp._update_features()
check("Hardcut desliga ao desativar", not esp.hardcut_active)
ecu, esp, app = make_stack()
esp.set_hardcut(True); esp.set_hardcut_rpm(8000)
ecu.set_rpm(7000); esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(7000); esp._update_features()
check("Hardcut teto 8000 (não dispara em 7000)", not esp.hardcut_active, f"(limite={esp.hardcut_rpm})")

# ---------- 6. BLE / App iOS ----------
print("\n=== 6. App iOS (BLE) ===")
ecu, esp, app = make_stack()
check("Scan encontra AstraECU", "AstraECU" in app.scan())
app.connect()
check("App conectado", app.connected and esp.ble_connected)
app.set_pops(True)
check("Toggle pops reflete no ESP32", esp.pops_enabled)
app.set_pedal_delay(250)
check("Pedal delay 250ms propagado", esp.pedal_delay_ms == 250)
app.set_hardcut(True); app.set_hardcut_rpm(5500); app.set_hardcut_mode(1); app.set_hardcut_cut_ms(150)
check("Hardcut via app: enabled", esp.hardcut_enabled)
check("Hardcut RPM via app", esp.hardcut_rpm == 5500, f"(rpm={esp.hardcut_rpm})")
check("Hardcut modo via app", esp.hardcut_mode == 1, f"(mode={esp.hardcut_mode})")
check("Hardcut cut_ms via app", esp.hardcut_cut_ms == 150, f"(cut={esp.hardcut_cut_ms})")
app.step(dt=0.1, pedal=100)
check("Telemetria chega no app", app.state["rpm"] > 0, f"(rpm={app.state['rpm']})")
check("Telemetria: TPS válido", 0 <= app.state["throttle"] <= 100, f"(tps={app.state['throttle']})")
check("Telemetria: etanol presente", 0 < app.state["ethanol"] <= 100, f"({app.state['ethanol']}%)")
check("Telemetria: hardcut no estado", "hardcut" in app.state)

# ---------- 7. Mapas ----------
print("\n=== 7. Mapas de calibração ===")
presets = all_presets()
check("5 presets disponíveis", len(presets) == 5, f"({len(presets)}: {[p.name for p in presets]})")
for p in presets:
    check(f"Preset '{p.name}': grade 8x7", len(p.fuel) == 8 and all(len(r) == 7 for r in p.fuel))
    check(f"Preset '{p.name}': ignição 8x7", len(p.ignition) == 8 and all(len(r) == 7 for r in p.ignition))
    vals = [v for row in p.fuel for v in row] + [v for row in p.ignition for v in row]
    check(f"Preset '{p.name}': valores em faixa", all(0 <= v <= 100 for row in p.fuel for v in row) and all(0 <= v <= 30 for row in p.ignition for v in row))
orig = preset_original()
check("Original: TPS 100% / RPM 7500 = fuel 10", orig.fuel[-1][-1] == 10, f"(fuel={orig.fuel[-1][-1]})")
check("Original: TPS 0% / RPM 800 = fuel 0", orig.fuel[0][0] == 0)
pops = preset_pops_and_bangs()
check("Pops: TPS<=10 & RPM>=2500 = fuel 60", pops.fuel[2][1] == 60, f"(fuel={pops.fuel[2][1]})")
check("Pops: ignição 15 no estampido", pops.ignition[2][1] == 15)
flat = preset_flatshift()
check("Flatshift: TPS>=75 & RPM>=3500 = fuel 100", flat.fuel[3][4] == 100, f"(fuel={flat.fuel[3][4]})")
hard = preset_hardcut()
check("Hardcut: RPM>=6000 = fuel 100 / ign 30", hard.fuel[6][0] == 100 and hard.ignition[6][0] == 30)
street = preset_street_daily()
check("Street: TPS>=50 & RPM>=2500 = fuel 30", street.fuel[2][3] == 30, f"(fuel={street.fuel[2][3]})")
# Lookup / interpolação
f, i = pops.lookup(3500, 5)
check("Lookup Pops (3500, 5%) = fuel 60", f == 60, f"(fuel={f}, ign={i})")
f, i = flat.lookup(4500, 90)
check("Lookup Flatshift (4500, 90%) = fuel 100", f == 100, f"(fuel={f})")
f, i = hard.lookup(7000, 50)
check("Lookup Hardcut (7000, 50%) = fuel 100", f == 100, f"(fuel={f})")
f, i = orig.lookup(800, 0)
check("Lookup Original (800, 0%) = fuel 0", f == 0, f"(fuel={f})")
# Persistência
store = MapStore()
store.save(presets)
loaded = store.load()
check("Persistência: 5 mapas salvos/carregados", len(loaded) == 5, f"({len(loaded)})")
check("Persistência: nomes preservados", [m.name for m in loaded] == [p.name for p in presets])
check("Persistência: dados preservados", loaded[0].fuel == presets[0].fuel)

# ---------- 8. Telas iOS ----------
print("\n=== 8. Telas do app (estrutura) ===")
import pathlib
swift_dir = pathlib.Path(__file__).parent.parent / "ios" / "AstraECU" / "Sources" / "AstraECU"
views = {p.name for p in swift_dir.glob("*.swift")}
for v in ["ContentView.swift", "ClusterView.swift", "ControlsView.swift",
          "DiagnosticsView.swift", "MapsView.swift", "MapEditorView.swift",
          "PopsView.swift", "FlatshiftView.swift", "HardshiftView.swift", "HardcutView.swift"]:
    check(f"Tela {v} existe", v in views)
# Hardcut na tela de controles
hc = (swift_dir / "HardcutView.swift").read_text()
check("HardcutView tem slider de RPM", "hardcutRPM" in hc or "RPM" in hc)
check("HardcutView tem modo seco/combustível", "hardcutMode" in hc or "dry" in hc.lower() or "seco" in hc.lower())
check("HardcutView tem slider de duração", "hardcutCutMs" in hc or "cutMs" in hc or "duração" in hc.lower() or "Duration" in hc)

# ---------- 9. Tela de Logs ----------
print("\n=== 9. Tela de Logs (filtro por categoria) ===")
logs = LogStore()
logs.add("system", "Sistema iniciado — CAN 500 kbps")
logs.add("pops", "Pops ativado — TPS 3%, RPM 4200")
logs.add("flatshift", "Flatshift: combustível mantido")
logs.add("hardcut", "Hardcut: corte de 100ms (seco)")
logs.add("pedal", "Pedal delay aplicado: 250ms")
logs.add("dtc", "DTC apagado: P0171")
check("Logs: 6 entradas registradas", len(logs.entries) == 6, f"({len(logs.entries)})")
check("Logs: filtro 'all' retorna tudo", len(logs.filtered("all")) == 6)
check("Logs: filtro 'pops' retorna 1", len(logs.filtered("pops")) == 1)
check("Logs: filtro 'hardcut' retorna 1", len(logs.filtered("hardcut")) == 1)
check("Logs: filtro 'pedal' retorna 1", len(logs.filtered("pedal")) == 1)
check("Logs: filtro 'dtc' retorna 1", len(logs.filtered("dtc")) == 1)
check("Logs: filtro 'system' retorna 1", len(logs.filtered("system")) == 1)
check("Logs: filtro 'flatshift' retorna 1", len(logs.filtered("flatshift")) == 1)
check("Logs: filtro 'hardshift' vazio", len(logs.filtered("hardshift")) == 0)
check("Logs: mais recente primeiro", logs.entries[0].category == "dtc", f"({logs.entries[0].category})")
check("Logs: timestamp presente", bool(logs.entries[0].time_string), f"({logs.entries[0].time_string})")
logs.clear()
check("Logs: limpar zera a lista", len(logs.entries) == 0)
# Arquivos Swift da tela de Logs
for v in ["LogsModel.swift", "LogsView.swift"]:
    check(f"Tela {v} existe", (swift_dir / v).exists())
lv = (swift_dir / "LogsView.swift").read_text()
check("LogsView tem chips de filtro", "LogFilterChip" in lv or "filter" in lv.lower())
check("LogsView tem botão limpar", "clearLogs" in lv or "trash" in lv)
check("LogsView usa categorias do modelo", "LogCategory" in lv)

# ---------- 10. Eventos de log do firmware (borda de ativação) ----------
print("\n=== 10. Eventos de log do firmware ===")
ecu, esp, app = make_stack()
esp.set_pops(True); esp.set_pops_min_rpm(2500); esp.set_pops_max_tps(5)
ecu.set_rpm(3500); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Log: pops ativado gera evento", any(c == "pops" and "ativado" in m for c, m in esp.log_events), f"({esp.log_events})")
n_pops = len([e for e in esp.log_events if e[0] == "pops"])
ecu.set_rpm(3500); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Log: sem duplicata enquanto ativo", len([e for e in esp.log_events if e[0] == "pops"]) == n_pops)
ecu.set_rpm(800); ecu.set_throttle(0); esp.step(dt=0.1, pedal_target=0)
check("Log: pops desativado gera evento", any(c == "pops" and "desativado" in m for c, m in esp.log_events))
ecu, esp, app = make_stack()
esp.set_hardcut(True); esp.set_hardcut_rpm(6000); esp.set_hardcut_mode(0); esp.set_hardcut_cut_ms(100)
esp.step(dt=0.1, pedal_target=0); ecu.set_rpm(6500); esp._update_features()
check("Log: hardcut gera evento com ms e modo seco", any(c == "hardcut" and "100" in m and "seco" in m for c, m in esp.log_events), f"({esp.log_events})")
ecu, esp, app = make_stack()
esp.set_flatshift(True)
for _ in range(30): esp.step(dt=0.1, pedal_target=100)
check("Log: flatshift gera evento", any(c == "flatshift" for c, _ in esp.log_events), f"({esp.log_events})")

# ---------- 11. Curva de pedal (bins ME7.9.6) ----------
print("\n=== 11. Curva de pedal (tabela 13x12 dos bins) ===")
from pedal_curve import PedalCurve, original_curve, street_curve, RPM_BREAKPOINTS, PEDAL_BREAKPOINTS
orig = original_curve(); street = street_curve()
check("Curva: 13 linhas de RPM", len(orig.rpm_breakpoints) == 13, f"({len(orig.rpm_breakpoints)})")
check("Curva: 12 pontos de pedal", len(orig.pedal_breakpoints) == 12, f"({len(orig.pedal_breakpoints)})")
check("Curva: tabela 13x12", len(orig.table) == 13 and all(len(r) == 12 for r in orig.table))
check("Curva: pedal 0% -> valor mínimo da linha", abs(orig.lookup(0, 0) - 2486.0) < 0.01, f"({orig.lookup(0, 0)})")
check("Curva: pedal 100% -> valor máximo da linha", abs(orig.lookup(0, 100) - 9254.0) < 0.01, f"({orig.lookup(0, 100)})")
check("Curva: resposta cresce com o pedal", orig.lookup(3000, 90) > orig.lookup(3000, 10),
      f"({orig.lookup(3000, 90):.1f} > {orig.lookup(3000, 10):.1f})")
check("Curva: resposta cresce com RPM", orig.lookup(6000, 50) > orig.lookup(0, 50),
      f"({orig.lookup(6000, 50):.1f} > {orig.lookup(0, 50):.1f})")
check("Curva: STREET >= ORIGINAL em todos os pontos",
      all(street.lookup(r, p) >= orig.lookup(r, p) for r in RPM_BREAKPOINTS for p in PEDAL_BREAKPOINTS))
check("Curva: STREET mais responsiva em RPM baixo",
      street.lookup(0, 100) > orig.lookup(0, 100), f"({street.lookup(0, 100):.0f} > {orig.lookup(0, 100):.0f})")
check("Curva: interpolação no meio do intervalo",
      abs(orig.lookup(250, 50) - (orig.lookup(0, 50) + orig.lookup(500, 50)) / 2) < 1.0,
      f"({orig.lookup(250, 50):.1f} vs média {(orig.lookup(0, 50) + orig.lookup(500, 50)) / 2:.1f})")
check("Curva: clamp abaixo de 0 RPM", orig.lookup(-500, 50) == orig.lookup(0, 50))
check("Curva: clamp acima de 6000 RPM", orig.lookup(9000, 50) == orig.lookup(6000, 50))
check("Curva: clamp pedal > 100%", orig.lookup(3000, 150) == orig.lookup(3000, 100))
check("Curva: response normalizada 0..1", 0.0 <= orig.response(3000, 50) <= 1.0, f"({orig.response(3000, 50):.3f})")
check("Curva: response STREET >= ORIGINAL", street.response(3000, 50) >= orig.response(3000, 50))
# Arquivo Swift espelha a tabela
check("Curva: PedalCurve.swift existe", (swift_dir / "PedalCurve.swift").exists())
pc_swift = (swift_dir / "PedalCurve.swift").read_text()
check("Curva: Swift tem tabela 13x12", pc_swift.count("],") >= 26 and "originalTable" in pc_swift and "streetTable" in pc_swift)
check("Curva: Swift tem lookup bilinear", "func lookup" in pc_swift and "rpmBreakpoints" in pc_swift)

print()
print("=" * 60)
print(f"  RESULTADO TUDÃO: {PASS} OK, {FAIL} FAIL")
print("=" * 60)
sys.exit(1 if FAIL else 0)
