# Fiação — LilyGO T-CAN485 ↔ ECU (OBD-II)

> Firmware: `firmware/esp32/src/main.cpp` — TWAI nativo (GPIO 27 TX / 26 RX,
> GPIO 23 = modo de velocidade do transceptor), 500 kbps, 11-bit,
> ID req `0x7E0` / resp `0x7E8`.
> Placa: **LilyGO T-CAN485** (ESP32-WROVER) — transceptor CAN **integrado**
> (SN65HVD230) + RS485 (SP3485). Não precisa de transceptor externo.

## 1. Diagrama geral

```
┌─────────────┐      ┌──────────────────────┐      ┌──────────────────┐
│   iPhone    │ BLE  │   LilyGO T-CAN485    │ CAN  │  Conector OBD-II │
│  (app iOS)  ├─────►│  ESP32-WROVER + CAN  ├─────►│  (16 pinos)      │
│             │      │  GPIO 27 TX / 26 RX  │      │  Pino 6  = CAN_H │
│             │      │  transceptor onboard │      │  Pino 14 = CAN_L │
└─────────────┘      └──────────────────────┘      │  Pino 16 = +12V  │
                                                   │  Pino 5  = GND   │
                                                   └────────┬─────────┘
                                                            │
                                                            ▼
                                                   ECU Bosch ME7.9.6
                                                   (nunca reprogramada)
```

## 2. Conector OBD-II (16 pinos)

O conector é trapezoidal. Vista de frente (lado do plugue, olhando para os pinos):

```
        ┌──────────────────────────────┐
        │  2   4   6   8  10  12  14  16│  ← fileira de cima
        │  1   3   5   7   9  11  13  15│  ← fileira de baixo
        └──────────────────────────────┘
```

| Pino | Sinal | Uso neste projeto |
|------|-------|-------------------|
| **6** | CAN_H | Ligar ao **CAN_H** do conector da placa (terminal onboard) |
| **14** | CAN_L | Ligar ao **CAN_L** do conector da placa (terminal onboard) |
| **16** | +12V (bateria) | Alimentação do regulador 12V → 5V da placa |
| **5** | GND (chassi) | Terra da placa |
| 1, 3, 7, 9, 11, 13, 15 | — | Não usados (reservados / outros protocolos) |
| 2, 4, 8, 10, 12 | — | Não usados neste projeto |

> ⚠️ **Não confunda os pinos 6 e 14** — trocar CAN_H com CAN_L inverte o
> sinal e a ECU não responde. Se não houver resposta, troque os dois fios.

## 3. Ligação do T-CAN485

O transceptor CAN já vem **soldado na placa** (SN65HVD230) — não há fiação
separada entre ESP32 e transceptor. Os pinos do firmware continuam os mesmos:

| Firmware | Placa | Função |
|----------|-------|--------|
| **GPIO 27** (TX) | Pino CAN_TX do header | ESP32 → transceptor onboard (envia frames) |
| **GPIO 26** (RX) | Pino CAN_RX do header | Transceptor onboard → ESP32 (recebe frames) |
| **GPIO 23** | Pino CAN_SPEED_MODE | Seleção de velocidade do transceptor (500 kbps) |
| **3V3** | Alimentação onboard | Já regulada pela placa |
| **GND** | Terra onboard | Terra comum |

> O ESP32-WROVER tem o controlador CAN nativo (TWAI) — **não precisa de
> MCP2515 nem SPI**. O transceptor onboard só faz a conversão física do sinal
> para o barramento diferencial CAN_H / CAN_L.

## 4. Alimentação

```
Pino 16 (+12V) ──► Regulador 12V → 5V ──► USB-C da placa (ou entrada 5V)
Pino 5  (GND)  ─────────────────────────► GND da placa
```

- A placa tem **USB-C** e bateria 18650 onboard — durante os testes, use USB-C.
- Para uso no carro: regulador 12V → 5V (ex.: módulo buck) alimentando a
  entrada USB-C ou o pino 5V do header. A placa já regula 5V → 3V3 internamente.
- **Nunca ligue o pino 16 direto nos pinos 3V3** — são 12V, a placa é 5V/3V3.

## 5. Terminação do barramento (120 Ω)

A placa T-CAN485 já traz o resistor de **120 Ω** entre CAN_H e CAN_L
(ativado por jumper/soldagem na placa — confira se está habilitado).

- Se a ECU já tiver 120 Ω interno, um resistor só no lado da placa resolve.
- Sem terminação o sinal fica instável: RPM piscando, respostas perdidas.

## 6. Pedal (opcional — filtro de atraso)

| Placa | Sinal | Função |
|-------|-------|--------|
| **GPIO 34** (ADC) | Entrada do potenciômetro do pedal | Lê a posição do pedal |
| **GPIO 25** (PWM) | Saída suavizada | Alimenta a ECU com o sinal filtrado |

> O pedal é opcional: sem ele, a placa só faz leitura de RPM/TPS via CAN.
> Com ele, o filtro de atraso (0–500 ms, configurável no app) suaviza a
> resposta do acelerador sem reprogramar a ECU.

## 7. Checklist de montagem

- [ ] Placa T-CAN485 ligada (USB-C para teste, 5V para o carro)
- [ ] Terminação 120 Ω habilitada na placa (jumper/soldagem)
- [ ] Fios CAN_H → pino 6, CAN_L → pino 14 do conector OBD-II
- [ ] Firmware carregado (`platformio.ini` → `esp32dev`, 500 kbps)
- [ ] App iOS conectado via BLE (serviço `4A4B4C44-...`)
- [ ] RPM aparece no cluster do app (se não aparecer, confira a troca
      CAN_H/CAN_L e a terminação)
