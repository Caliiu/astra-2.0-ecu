"""
virtual_ios.py — Simulador do app iOS (SwiftUI / CoreBluetooth)
Replica o comportamento de ios/AstraECU/Sources/AstraECU/ContentView.swift:
  - Central BLE: descobre, conecta, assina notificações
  - Decodifica telemetria (RPM, TPS, velocidade, temperatura, etanol)
  - Envia comandos: pops, flatshift, hardshift, pedal delay

Uso:
    from virtual_ios import VirtualIOSApp
    app = VirtualIOSApp(esp32)
    app.connect()
    app.set_pops(True)
    app.step(dt=0.1, pedal=80)
"""

from virtual_esp32 import VirtualESP32


class VirtualIOSApp:
    def __init__(self, esp32: VirtualESP32):
        self.esp32 = esp32
        self.connected = False
        self.state = {
            "rpm": 0,
            "throttle": 0,
            "speed": 0,
            "coolant": 0,
            "ethanol": 0,
            "pops": False,
            "shift": False,
            "pedal": 0.0,
        }
        self._scan_count = 0

    def scan(self) -> list:
        """Simula descoberta BLE (xtool / CoreBluetooth)."""
        self._scan_count += 1
        return ["AstraECU", "AstraECU-Diag"]

    def connect(self):
        self.connected = True
        self.esp32.connect_ble()
        self._on_connected()

    def disconnect(self):
        self.connected = False
        self.esp32.disconnect_ble()

    def _on_connected(self):
        # Descobre serviços e assina características (como no firmware)
        self.state["connected"] = True

    # ---------- Controles (botões do app) ----------
    def set_pops(self, on: bool):
        self.state["pops"] = on
        self.esp32.set_pops(on)

    # ---------- Pops & Bangs (detalhes) ----------
    def set_pops_intensity(self, intensity: int):
        self.state["pops_intensity"] = max(0, min(2, intensity))
        self.esp32.set_pops_intensity(intensity)

    def set_pops_min_rpm(self, rpm: int):
        self.state["pops_min_rpm"] = max(1500, min(6000, rpm))
        self.esp32.set_pops_min_rpm(rpm)

    def set_pops_max_tps(self, tps: int):
        self.state["pops_max_tps"] = max(0, min(20, tps))
        self.esp32.set_pops_max_tps(tps)

    def set_pops_fuel_extra(self, pct: int):
        self.state["pops_fuel_extra"] = max(0, min(100, pct))
        self.esp32.set_pops_fuel_extra(pct)

    def set_pops_ignition_retard(self, degrees: int):
        self.state["pops_ignition_retard"] = max(0, min(30, degrees))
        self.esp32.set_pops_ignition_retard(degrees)

    def set_flatshift(self, on: bool):
        self.state["flatshift"] = on
        self.esp32.set_flatshift(on)

    def set_hardshift(self, on: bool):
        self.state["hardshift"] = on
        self.esp32.set_hardshift(on)

    def set_pedal_delay(self, ms: int):
        self.state["pedal_delay"] = max(0, min(500, ms))
        self.esp32.set_pedal_delay(ms)

    # ---------- Hardcut (limitador seco de competição) ----------
    def set_hardcut(self, on: bool):
        self.state["hardcut"] = on
        self.esp32.set_hardcut(on)

    def set_hardcut_rpm(self, rpm: int):
        self.state["hardcut_rpm"] = max(4000, min(8000, rpm))
        self.esp32.set_hardcut_rpm(rpm)

    def set_hardcut_mode(self, mode: int):
        # 0 = seco (só ignição), 1 = combustível + ignição
        self.state["hardcut_mode"] = 1 if mode else 0
        self.esp32.set_hardcut_mode(mode)

    def set_hardcut_cut_ms(self, ms: int):
        self.state["hardcut_cut_ms"] = max(30, min(300, ms))
        self.esp32.set_hardcut_cut_ms(ms)

    # ---------- Loop ----------
    def step(self, dt: float = 0.1, pedal: float = 0.0):
        if not self.connected:
            return
        self.esp32.step(dt=dt, pedal_target=pedal)
        # Recebe notificação BLE (telemetria)
        self.state.update(self.esp32.telemetry)
