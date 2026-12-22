"""
virtual_esp32.py — Simulador do firmware ESP32 (CAN + BLE + pedal)
Replica a lógica de firmware/esp32/src/main.cpp:
  - CAN 500 kbps (TWAI) com a ECU
  - Filtro de pedal (ADC -> saída suavizada)
  - Pops & Bangs, Flatshift, Hardshift

Uso:
    from virtual_esp32 import VirtualESP32
    esp = VirtualESP32(ecu)
    esp.set_pops(True)
    esp.step(dt=0.1, pedal_target=80)
"""

from virtual_ecu import VirtualECU


class VirtualESP32:
    def __init__(self, ecu: VirtualECU):
        self.ecu = ecu
        self.pops_enabled = False
        # Pops & Bangs (overlay em tempo real — ECU original nunca é reprogramada)
        self.pops_intensity = 1        # 0 = fraco, 1 = médio, 2 = forte
        self.pops_min_rpm = 2500       # 1500..6000
        self.pops_max_tps = 5          # 0..20 %
        self.pops_fuel_extra = 60      # 0..100 %
        self.pops_ignition_retard = 15 # 0..30 graus
        self.pops_active = False
        self.pops_fuel_applied = 0     # após intensidade
        self.pops_retard_applied = 0   # após intensidade
        self.flatshift_enabled = False
        self.hardshift_enabled = False
        self.pedal_delay_ms = 0
        self.pedal_raw = 0.0        # % (0-100)
        self.pedal_filtered = 0.0   # % após filtro
        self._pedal_prev = 0.0
        self.pops_triggered = False
        self.shift_triggered = False
        # Hardcut (limitador seco de competição)
        self.hardcut_enabled = False
        self.hardcut_rpm = 6000        # 4000..8000
        self.hardcut_mode = 0          # 0 = seco (só ignição), 1 = combustível+ignição
        self.hardcut_cut_ms = 100      # 30..300 ms
        self.hardcut_active = False
        self._hardcut_until = 0.0      # tempo (s) até o fim do corte
        self._sim_time = 0.0
        self.ble_connected = False
        self.telemetry = {}
        # Logs: eventos de borda (ativação/desativação) — espelha sendLog() do firmware
        self.log_events = []  # lista de (categoria, mensagem)
        self._prev_pops_active = False
        self._prev_shift_active = False
        self._prev_hardcut_active = False

    # ---------- BLE / app ----------
    def connect_ble(self):
        self.ble_connected = True

    def disconnect_ble(self):
        self.ble_connected = False

    def set_pops(self, on: bool):
        self.pops_enabled = on

    def set_pops_intensity(self, intensity: int):
        self.pops_intensity = max(0, min(2, intensity))

    def set_pops_min_rpm(self, rpm: int):
        self.pops_min_rpm = max(1500, min(6000, rpm))

    def set_pops_max_tps(self, tps: int):
        self.pops_max_tps = max(0, min(20, tps))

    def set_pops_fuel_extra(self, pct: int):
        self.pops_fuel_extra = max(0, min(100, pct))

    def set_pops_ignition_retard(self, degrees: int):
        self.pops_ignition_retard = max(0, min(30, degrees))

    def set_flatshift(self, on: bool):
        self.flatshift_enabled = on

    def set_hardshift(self, on: bool):
        self.hardshift_enabled = on

    def set_pedal_delay(self, ms: int):
        self.pedal_delay_ms = max(0, min(500, ms))

    # ---------- Hardcut ----------
    def set_hardcut(self, on: bool):
        self.hardcut_enabled = on
        self.hardcut_active = False

    def set_hardcut_rpm(self, rpm: int):
        self.hardcut_rpm = max(4000, min(8000, rpm))

    def set_hardcut_mode(self, mode: int):
        self.hardcut_mode = 1 if mode else 0

    def set_hardcut_cut_ms(self, ms: int):
        self.hardcut_cut_ms = max(30, min(300, ms))

    # ---------- Loop principal ----------
    def step(self, dt: float = 0.1, pedal_target: float = 0.0):
        self._sim_time += dt
        # 1) Pedal: entrada -> filtro (delay configurável)
        self.pedal_raw = max(0.0, min(100.0, pedal_target))
        if self.pedal_delay_ms == 0:
            self.pedal_filtered = self.pedal_raw
        else:
            # alpha menor = mais atraso (0..500ms -> 255..32)
            alpha = 255 - int((self.pedal_delay_ms / 500.0) * 223)
            self.pedal_filtered = self._pedal_prev + ((self.pedal_raw - self._pedal_prev) * alpha) / 255.0
        self._pedal_prev = self.pedal_filtered

        # 2) ECU segue o pedal filtrado
        self.ecu.step(dt=dt, throttle_target=self.pedal_filtered)

        # 3) Features
        self._update_features()

        # 4) Telemetria (como se viesse pelo BLE)
        self.telemetry = self._read_telemetry()

    def _update_features(self):
        # Pops & bangs: TPS <= pops_max_tps e RPM >= pops_min_rpm
        # (limiares configuráveis via app; injeção via CAN, ECU original intacta)
        if (self.pops_enabled
                and self.ecu.throttle <= self.pops_max_tps
                and self.ecu.rpm >= self.pops_min_rpm):
            factor = {0: 0.5, 1: 1.0, 2: 1.5}.get(self.pops_intensity, 1.0)
            self.pops_fuel_applied = min(100, round(self.pops_fuel_extra * factor))
            self.pops_retard_applied = min(30, round(self.pops_ignition_retard * factor))
            self.pops_active = True
        else:
            self.pops_active = False
            self.pops_fuel_applied = 0
            self.pops_retard_applied = 0
        self.pops_triggered = self.pops_active
        if self.pops_active and not self._prev_pops_active:
            self.log_events.append(("pops", f"Pops ativado — TPS {self.ecu.throttle:.0f}%, RPM {self.ecu.rpm:.0f}"))
        elif not self.pops_active and self._prev_pops_active:
            self.log_events.append(("pops", "Pops desativado"))
        self._prev_pops_active = self.pops_active
        # Flatshift / Hardshift: TPS alto + RPM alto (troca de marcha)
        self.shift_triggered = (
            (self.flatshift_enabled or self.hardshift_enabled)
            and self.pedal_filtered > 85
            and self.ecu.rpm > 4000
        )
        if self.shift_triggered and not self._prev_shift_active:
            name = "Hardshift" if self.hardshift_enabled else "Flatshift"
            self.log_events.append(("hardshift" if self.hardshift_enabled else "flatshift",
                                   f"{name} ativo — TPS {self.pedal_filtered:.0f}%, RPM {self.ecu.rpm:.0f}"))
        self._prev_shift_active = self.shift_triggered
        # Hardcut: corte de ignição quando RPM >= limite (seco ou combustível+ignição)
        if self.hardcut_enabled and self.ecu.rpm >= self.hardcut_rpm:
            self.hardcut_active = True
            self._hardcut_until = self._sim_time + self.hardcut_cut_ms / 1000.0
            if not self._prev_hardcut_active:
                mode = "seco" if self.hardcut_mode == 0 else "combustível+ignição"
                self.log_events.append(("hardcut", f"Hardcut: corte de {self.hardcut_cut_ms} ms ({mode})"))
        elif self._sim_time >= self._hardcut_until:
            self.hardcut_active = False
        if not self.hardcut_active and self._prev_hardcut_active:
            self.log_events.append(("hardcut", "Hardcut: retomada"))
        self._prev_hardcut_active = self.hardcut_active

    def _read_telemetry(self) -> dict:
        """Decodifica os PIDs como o firmware faria (Mode 01).
        Frame: [len, 0x41, PID, dado...] — dados começam no índice 3."""
        rpm_frame = self.ecu.request(0x01, 0x0C)
        tps_frame = self.ecu.request(0x01, 0x11)
        spd_frame = self.ecu.request(0x01, 0x0D)
        tmp_frame = self.ecu.request(0x01, 0x0F)
        eth_frame = self.ecu.request(0x01, 0x5C)

        rpm = ((rpm_frame[3] << 8) | rpm_frame[4]) * 4 if len(rpm_frame) >= 5 else 0
        tps = tps_frame[3] * 100 // 255 if len(tps_frame) >= 4 else 0
        speed = spd_frame[3] if len(spd_frame) >= 4 else 0
        coolant = tmp_frame[3] - 40 if len(tmp_frame) >= 4 else 0
        ethanol = eth_frame[3] * 100 // 255 if len(eth_frame) >= 4 else 0

        return {
            "rpm": rpm,
            "throttle": tps,
            "speed": speed,
            "coolant": coolant,
            "ethanol": ethanol,
            "pops": self.pops_triggered,
            "shift": self.shift_triggered,
            "hardcut": self.hardcut_active,
            "pedal": round(self.pedal_filtered, 1),
        }
