# Testes Virtuais — Astra ECU

Simulação completa do sistema **sem hardware**: ECU (CAN), firmware ESP32
e app iOS, tudo em Python puro (sem dependências).

## Arquivos

| Arquivo | Papel |
|---|---|
| `virtual_ecu.py` | ECU Bosch ME7.9.6 simulada (RPM, TPS, velocidade, etanol) |
| `virtual_esp32.py` | Firmware ESP32: CAN + filtro de pedal + pops/flatshift/hardshift |
| `virtual_ios.py` | App iOS: BLE central, telemetria, controles |
| `virtual_maps.py` | Mapas de calibração (presets + interpolação bilinear) |
| `virtual_logs.py` | Tela de Logs (categorias + filtro por tipo de evento) |
| `test_virtual.py` | Suíte base (23 asserts) |
| `test_tudao.py` | Teste completo "tudão" (113 asserts: ECU, pedal, pops, shifts, hardcut, BLE, mapas, telas, logs) |

## Rodar

```bash
cd virtual
python3 test_virtual.py   # 23 asserts base
python3 test_tudao.py     # 113 asserts completos (inclui hardcut, mapas e logs)
```

Saída esperada: `RESULTADO: 23 OK, 0 FAIL` e `RESULTADO TUDÃO: 113 OK, 0 FAIL` (exit code 0).

## O que é testado

1. **Marcha lenta** — RPM ~800, TPS ~0
2. **Aceleração** — RPM sobe com TPS 100%
3. **Pedal delay** — 0 ms = imediato; 500 ms = atrasado (filtro)
4. **Pops & Bangs** — ativa só com TPS ≤ 5% e RPM > 2500
5. **Flatshift / Hardshift** — ativa com TPS > 85% e RPM > 4000
6. **App iOS (BLE)** — scan, conexão, toggles, telemetria
7. **PIDs OBD-II** — formato das respostas Mode 01

## Próximo passo

Quando o ESP32 real chegar, os mesmos testes viram `test_car.py`
(firmware `diag/main.cpp`) — só muda a fonte dos dados: serial em vez de Python.
