# Astra 2.0 Flex 2007 — ECU via OBD-II + ESP32 BLE + iOS

Projeto de controle do Astra 2.0 Flex 2007 (Bosch **ME7.9.6**, dump de 512 KB)
via porta OBD-II, com uma **LilyGO T-CAN485** (ESP32-WROVER + transceptor CAN
onboard) como ponte BLE ↔ CAN e um app **iOS (SwiftUI)**.

## O que dá pra fazer (e o que não dá) pelo OBD-II

| Recurso | Via OBD-II puro | Via ESP32 + CAN direto |
|---|---|---|
| Ler RPM, velocidade, TPS, temperatura, combustível | ✅ Sim (Mode 01) | ✅ |
| Ler DTCs / apagar DTCs | ✅ Sim (Mode 03/04) | ✅ |
| Pops & bangs | ⚠️ Parcial — precisa de PID custom / escrita na calibração | ✅ Com lógica no ESP32 |
| Flatshift / Hardshift | ⚠️ Precisa interceptar pedal ou enviar comando CAN | ✅ Corte de combustível/ignição |
| Pedal delay | ❌ Não é OBD-II — é sinal analógico do pedal | ✅ ADC do ESP32 no pedal |

> **Conclusão:** o OBD-II sozinho é leitura. Pra controlar tudo, a placa
> T-CAN485 fala **CAN direto com a ECU** (500 kbps, 11-bit, ID 0x7E0 → 0x7E8
> é o padrão inicial a confirmar no scan) e, para o pedal, lê o potenciômetro
> do acelerador via ADC.

## Princípio: ECU original, nunca alterada

A ECU Bosch ME7.9.6 **nunca é reprogramada/flashada**. O dump de 512 KB
(`ecu_read_astra.bin`) é só referência de leitura. Todos os recursos
(Pops & Bangs, Flatshift, Hardshift, Hardcut, Pedal Delay) são aplicados
**em tempo real pela T-CAN485 via CAN** — ela lê os PIDs, decide e injeta
ajustes no barramento, sem gravar nada na memória da ECU. Desligou a placa,
o carro volta ao comportamento 100% original de fábrica.

## Estrutura

```
ECU Astra/
├── ecu_read_astra.bin          # Dump original (512 KB, Bosch ME7.9.6)
├── docs/
│   ├── ARCHITECTURE.md         # Arquitetura completa do sistema
│   └── OBD_MAP.md              # Mapa de PIDs / modos / recursos
├── firmware/esp32/             # Firmware T-CAN485 (PlatformIO + Arduino)
│   ├── platformio.ini
│   ├── src/main.cpp            # BLE + TWAI/CAN + lógica de pops/flatshift
│   └── include/                # Headers (obd.h, ble_server.h, ...)
└── ios/AstraECU/               # App iOS (SwiftUI)
    └── Sources/                # Código-fonte do app
```

## Próximos passos

1. **Scan do barramento CAN** — confirmar ID da ECU, baudrate e PIDs
   (ver `tools/scan_ecu.py`).
2. **Calibração** — mapear tabelas no dump ME7.9.6 (pops & bangs, avanço).
3. **Protótipo BLE** — ESP32 ↔ iPhone, dashboard básico.
4. **Atuadores** — pedal delay (ADC) → flatshift → pops & bangs.

Ver `docs/ARCHITECTURE.md` para detalhes.
