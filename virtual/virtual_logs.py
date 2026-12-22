"""
virtual_logs.py — Simulador da tela de Logs (espelha LogsModel.swift / LogsView.swift)
Categorias: all, pops, flatshift, hardshift, hardcut, pedal, dtc, system
Entradas: timestamp, categoria, mensagem — filtro por categoria.
"""

from datetime import datetime


class LogEntry:
    def __init__(self, category: str, message: str, when: datetime = None):
        self.category = category
        self.message = message
        self.date = when or datetime.now()

    @property
    def time_string(self) -> str:
        return self.date.strftime("%H:%M:%S")

    def __repr__(self):
        return f"[{self.time_string}] {self.category}: {self.message}"


class LogStore:
    MAX_ENTRIES = 200

    def __init__(self):
        self.entries: list[LogEntry] = []

    def add(self, category: str, message: str):
        self.entries.insert(0, LogEntry(category, message))
        if len(self.entries) > self.MAX_ENTRIES:
            self.entries.pop()

    def filtered(self, category: str) -> list:
        if category == "all":
            return list(self.entries)
        return [e for e in self.entries if e.category == category]

    def clear(self):
        self.entries.clear()
