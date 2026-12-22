"""
virtual_ecu.py — Simulador da ECU Bosch ME7.9.6 (Astra 2.0 Flex 2007)
Responde a requisições OBD-II Mode 01 via CAN (500 kbps simulado).

PIDs suportados:
  0x04  Carga do motor (%)        -> A*100/255
  0x06  Avanço de ignição         -> (A-125)*0.5 graus
  0x0A  Pressão de combustível    -> A*10 kPa
  0x0C  RPM                       -> (A*256+B)/4
  0x0D  Velocidade                -> A km/h
  0x0F  Temp. arrefecimento       -> A-40 °C
  0x11  TPS (pedal)               -> A*100/255 %
  0x5C  % etanol (flex)           -> A*100/255 %

Comportamento: marcha lenta ~800 RPM, aceleração sobe RPM/velocidade,
TPS fechado + RPM alto = condição de pops & bangs.
"""

import math
import random


class VirtualECU:
    def __init__(self, seed: int = 42):
        self.rpm = 800.0          # marcha lenta
        self.throttle = 0.0       # % (0-100)
        self.speed = 0.0          # km/h
        self.coolant = 20.0       # °C (aumenta com o uso)
        self.ethanol = 85.0       # % (flex)
        self.load = 12.0          # % carga
        self.timing = 12.0        # graus de avanço
        self.fuel_pressure = 300.0  # kPa
        self.running = True
        self._rng = random.Random(seed)
        self._tick = 0

    # ---------- Simulação física ----------
    def step(self, dt: float = 0.1, throttle_target: float = 0.0):
        """Avança a simulação por dt segundos."""
        self._tick += 1
        # TPS segue o alvo com atraso (pedal eletrônico)
        self.throttle += (throttle_target - self.throttle) * min(1.0, dt * 8)
        self.throttle = max(0.0, min(100.0, self.throttle))

        # RPM: sobe com TPS, cai de volta para marcha lenta
        target_rpm = 800 + (self.throttle / 100.0) * 5200
        self.rpm += (target_rpm - self.rpm) * min(1.0, dt * 2.5)
        self.rpm = max(600.0, min(7200.0, self.rpm))

        # Velocidade: sobe com RPM, cai com TPS fechado
        if self.throttle > 5:
            self.speed += (self.rpm / 100.0) * dt * 0.6
        else:
            self.speed = max(0.0, self.speed - 8.0 * dt)
        self.speed = min(self.speed, 220.0)

        # Carga e avanço seguem o TPS
        self.load = 10 + (self.throttle / 100.0) * 90
        self.timing = 10 + (self.throttle / 100.0) * 25
        self.fuel_pressure = 280 + (self.throttle / 100.0) * 120

        # Temperatura sobe devagar até ~90°C
        if self.running:
            self.coolant += (90.0 - self.coolant) * dt * 0.02
        self.coolant = max(0.0, min(120.0, self.coolant))

        # Ruído realista (pequeno)
        self.rpm += self._rng.uniform(-8, 8)
        self.throttle = max(0.0, min(100.0, self.throttle + self._rng.uniform(-0.3, 0.3)))

    # ---------- Protocolo OBD-II ----------
    def request(self, mode: int, pid: int) -> bytes:
        """Retorna frame de resposta (8 bytes, estilo ELM327/ISO-TP)."""
        if mode != 0x01:
            return bytes([0x03, 0x7F, mode, 0x12, 0xFF, 0xFF, 0xFF, 0xFF])
        if pid == 0x00:  # lista de PIDs suportados
            return bytes([0x06, 0x41, 0x00, 0xBE, 0x01, 0xFF, 0xFF, 0xFF])
        if pid == 0x04:
            return self._frame(0x41, pid, [int(self.load * 2.55)])
        if pid == 0x06:
            return self._frame(0x41, pid, [int(self.timing * 2 + 40)])
        if pid == 0x0A:
            return self._frame(0x41, pid, [int(self.fuel_pressure / 10)])
        if pid == 0x0C:
            rpm_int = int(self.rpm)
            return self._frame(0x41, pid, [(rpm_int // 4) >> 8 & 0xFF, (rpm_int // 4) & 0xFF])
        if pid == 0x0D:
            return self._frame(0x41, pid, [int(self.speed)])
        if pid == 0x0F:
            return self._frame(0x41, pid, [int(self.coolant + 40)])
        if pid == 0x11:
            return self._frame(0x41, pid, [int(self.throttle * 2.55)])
        if pid == 0x5C:
            return self._frame(0x41, pid, [int(self.ethanol * 2.55)])
        return bytes([0x03, 0x7F, 0x01, 0x21, 0xFF, 0xFF, 0xFF, 0xFF])

    @staticmethod
    def _frame(mode: int, pid: int, data: list) -> bytes:
        frame = [0x02 + len(data), mode, pid] + data
        frame += [0xFF] * (8 - len(frame))
        return bytes(frame[:8])

    # ---------- Helpers de teste ----------
    def set_throttle(self, pct: float):
        self.throttle = max(0.0, min(100.0, pct))

    def set_rpm(self, rpm: float):
        self.rpm = max(0.0, min(8000.0, rpm))

    def set_coolant(self, temp: float):
        self.coolant = max(-40.0, min(150.0, temp))

    def set_ethanol(self, pct: float):
        self.ethanol = max(0.0, min(100.0, pct))
