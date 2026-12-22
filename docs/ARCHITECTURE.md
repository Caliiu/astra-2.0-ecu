# Arquitetura — Astra 2.0 Flex 2007 (Bosch ME7.9.6)

## 1. Princípio fundamental: ECU original, nunca alterada

A ECU Bosch ME7.9.6 **nunca é reprogramada/flashada** — o dump de 512 KB é
só referência de leitura. Todos os recursos (Pops & Bangs, Flatshift,
Hardshift, Hardcut, Pedal Delay) são aplicados **em tempo real pela
T-CAN485 via CAN**: ela lê os PIDs, decide e injeta ajustes no barramento,
sem gravar nada na memória da ECU. Desligou a placa, o carro volta ao
comportamento 100% original de fábrica. Os mapas/presets do app vivem no
iPhone (UserDefaults) e são aplicados da mesma forma — overlay, não flash.

## 2. Hardware

```
┌─────────────┐   BLE 5.0    ┌──────────────────┐   CAN 500k   ┌──────────────┐
│  iPhone     │◄────────────►│  LilyGO T-CAN485 │◄────────────►│  ECU ME7.9.6 │
│  (SwiftUI)  │  (NimBLE)    │  (ESP32-WROVER)  │  (onboard)   │  OBD-II      │
└─────────────┘              └────────┬─────────┘              └──────────────┘
                                      │
                                      │ ADC (GPIO 34/35)
                                      ▼
                                ┌──────────────┐
                                │ Pedal TPS    │
                                │ (analógico)  │
                                └──────────────┘
```

- **LilyGO T-CAN485**: ESP32-WROVER com controlador TWAI nativo (sem módulo
  externo) + transceptor CAN onboard (SN65HVD230, 500 kbps) + BLE.
- **iOS**: app SwiftUI, BLE Central, dashboard + controles.

## 3. Camadas de software

### Firmware (T-CAN485, PlatformIO / Arduino)

| Módulo | Responsabilidade |
|---|---|
| `main.cpp` | Loop principal, estado da máquina |
| `can_obd.cpp` | TWAI, ISO-TP, KWP2000, PIDs Mode 01/03/04/09 |
| `ble_server.cpp` | Serviço GATT, características de telemetria/controle |
| `features.cpp` | Pops & bangs, flatshift, hardshift, pedal delay |

### App iOS (SwiftUI)

- `ContentView` — dashboard (RPM, velocidade, TPS, temperatura, DTCs)
- `BLEManager` — conexão, descoberta de serviços, leitura/escrita
- `ECUViewModel` — estado reativo dos PIDs

## 4. Protocolo

### OBD-II (ISO 15765-4 / 15765-2)
- Baudrate CAN: **500 kbps**, frame 11-bit
- Request ID: `0x7E0` (a confirmar no scan)
- Response ID: `0x7E8` (a confirmar no scan)
- Modos: `01` (live data), `03`/`04` (DTCs), `09` (VIN / ECU info)

### PIDs principais (Mode 01)
| PID | Descrição | Unidade |
|---|---|---|
| 0x0C | RPM | rpm |
| 0x0D | Velocidade | km/h |
| 0x11 | TPS (posição do acelerador) | % |
| 0x04 | Carga do motor | % |
| 0x0F | Temperatura do líquido de arrefecimento | °C |
| 0x06 | Avanço de ignição | graus |
| 0x0A | Pressão de combustível | kPa |
| 0x5C | % de etanol (flex) | % |

> PIDs 0x0C/0x0D/0x11/0x04/0x0F são universais. Os flex (0x5C etc.)
> dependem da ECU — validar no scan.

## 5. Recursos especiais

### Pops & Bangs
Condição: **TPS fechado (≤ 5%) + RPM > 2500 + sem DTC de ignição**.
Ação: injeção extra de combustível + atraso de ignição (retardo) no
overrun. No T-CAN485: monitora PIDs e, ao detectar a condição, envia
comando customizado para a ECU (a mapear no dump ME7.9.6).

### Flatshift
Manter o acelerador aberto durante a troca de marcha, sem corte de
combustível. Implementação: detectar RPM alto + TPS alto, manter o
sinal do pedal via ADC e não cortar a injeção.

### Hardshift
Versão agressiva do flatshift: corte curto de ignição/combustível
(50–150 ms) no momento da troca, sem soltar o pedal.

### Pedal Delay
Filtro de suavização do sinal do pedal (ADC → processamento → saída
analógica/PWM). Configurável no app (0–500 ms). Reduz o "tranco" do
acelerador eletrônico do Astra.

## 6. Fluxo de dados

```
iPhone ──BLE──► T-CAN485 ──CAN──► ECU (ME7.9.6)
  ▲                │
  │  telemetria    │  comandos (pops/flatshift/pedal)
  └────────────────┘
```

## 7. Riscos / a validar

1. **IDs CAN reais** — o dump é ME7.9.6, mas o barramento pode usar
   outro ID. Rodar `tools/scan_ecu.py` primeiro.
2. **Escrita na ECU** — OBD-II Mode 01 é só leitura. Para gravar
   calibração, usar KWP2000 / bootloader (ver `docs/OBD_MAP.md`).
3. **Segurança** — dump tem área `SECURITY` (0x956A). Não sobrescrever
   sem backup. Manter cópia original intacta.
