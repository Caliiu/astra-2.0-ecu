"""
virtual_maps.py — Simulador dos Mapas de calibração (espelha MapsModel.swift)
- Eixos: linhas = RPM breakpoints, colunas = TPS breakpoints
- Presets: Original, Pops & Bangs, Flatshift, Hardcut, Street/Daily
- Interpolação bilinear para lookup em tempo real
"""

import json

RPM_BREAKPOINTS = [800, 1500, 2500, 3500, 4500, 5500, 6500, 7500]
TPS_BREAKPOINTS = [0, 10, 25, 50, 75, 90, 100]


class TuningMap:
    def __init__(self, name, is_preset=False, fuel=None, ignition=None):
        self.name = name
        self.is_preset = is_preset
        self.fuel = fuel if fuel is not None else [[0] * len(TPS_BREAKPOINTS) for _ in RPM_BREAKPOINTS]
        self.ignition = ignition if ignition is not None else [[0] * len(TPS_BREAKPOINTS) for _ in RPM_BREAKPOINTS]

    def lookup(self, rpm: int, tps: int):
        """Interpolação bilinear: retorna (fuel_extra %, ignition_retard graus)."""
        r = _clamp_index(rpm, RPM_BREAKPOINTS)
        c = _clamp_index(tps, TPS_BREAKPOINTS)
        # Índices dos breakpoints vizinhos
        r0, r1, fr = _bracket(rpm, RPM_BREAKPOINTS)
        c0, c1, fc = _bracket(tps, TPS_BREAKPOINTS)
        def interp(table):
            v00 = table[r0][c0]; v01 = table[r0][c1]
            v10 = table[r1][c0]; v11 = table[r1][c1]
            top = v00 + (v01 - v00) * fc
            bot = v10 + (v11 - v10) * fc
            return top + (bot - top) * fr
        return (round(interp(self.fuel)), round(interp(self.ignition)))

    def to_dict(self):
        return {"name": self.name, "is_preset": self.is_preset,
                "fuel": self.fuel, "ignition": self.ignition}

    @classmethod
    def from_dict(cls, d):
        return cls(d["name"], d.get("is_preset", False), d["fuel"], d["ignition"])


def _clamp_index(v, bps):
    return max(0, min(len(bps) - 1, bps.index(min(bps, key=lambda x: abs(x - v))) if v in bps else 0))


def _bracket(v, bps):
    """Retorna (índice inferior, índice superior, fração 0..1)."""
    if v <= bps[0]:
        return 0, 0, 0.0
    if v >= bps[-1]:
        return len(bps) - 1, len(bps) - 1, 0.0
    for i in range(len(bps) - 1):
        if bps[i] <= v <= bps[i + 1]:
            frac = (v - bps[i]) / (bps[i + 1] - bps[i]) if bps[i + 1] != bps[i] else 0.0
            return i, i + 1, frac
    return 0, 0, 0.0


# ---------- Presets (espelham MapPresets do Swift) ----------
def _make_empty(name, is_preset=True):
    return TuningMap(name, is_preset)


def preset_original():
    m = _make_empty("Original (ME7.9.6)")
    for r in range(len(RPM_BREAKPOINTS)):
        for c in range(len(TPS_BREAKPOINTS)):
            m.fuel[r][c] = 10 if TPS_BREAKPOINTS[c] >= 90 else 0
            m.ignition[r][c] = 0
    return m


def preset_pops_and_bangs():
    m = _make_empty("Pops & Bangs")
    for r in range(len(RPM_BREAKPOINTS)):
        for c in range(len(TPS_BREAKPOINTS)):
            if TPS_BREAKPOINTS[c] <= 10 and RPM_BREAKPOINTS[r] >= 2500:
                m.fuel[r][c] = 60; m.ignition[r][c] = 15
            elif TPS_BREAKPOINTS[c] <= 10:
                m.fuel[r][c] = 20; m.ignition[r][c] = 5
    return m


def preset_flatshift():
    m = _make_empty("Flatshift")
    for r in range(len(RPM_BREAKPOINTS)):
        for c in range(len(TPS_BREAKPOINTS)):
            if TPS_BREAKPOINTS[c] >= 75 and RPM_BREAKPOINTS[r] >= 3500:
                m.fuel[r][c] = 100; m.ignition[r][c] = 0
    return m


def preset_hardcut():
    m = _make_empty("Hardcut")
    for r in range(len(RPM_BREAKPOINTS)):
        for c in range(len(TPS_BREAKPOINTS)):
            if RPM_BREAKPOINTS[r] >= 6000:
                m.fuel[r][c] = 100; m.ignition[r][c] = 30
    return m


def preset_street_daily():
    m = _make_empty("Street / Daily")
    for r in range(len(RPM_BREAKPOINTS)):
        for c in range(len(TPS_BREAKPOINTS)):
            if TPS_BREAKPOINTS[c] >= 50 and RPM_BREAKPOINTS[r] >= 2500:
                m.fuel[r][c] = 30; m.ignition[r][c] = 5
    return m


def all_presets():
    return [preset_original(), preset_pops_and_bangs(), preset_flatshift(),
            preset_hardcut(), preset_street_daily()]


class MapStore:
    """Espelha UserDefaults + JSON do Swift."""
    def __init__(self):
        self._data = {}

    def save(self, maps):
        self._data["maps"] = json.dumps([m.to_dict() for m in maps])

    def load(self):
        raw = self._data.get("maps")
        if not raw:
            return []
        return [TuningMap.from_dict(d) for d in json.loads(raw)]
