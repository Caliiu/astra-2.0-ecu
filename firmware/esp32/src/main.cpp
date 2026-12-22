// Astra 2.0 Flex 2007 — Bosch ME7.9.6
// ESP32: TWAI (CAN 500k) + BLE (NimBLE)
// Recursos: Pops & Bangs, Flatshift, Hardshift, Hardcut, Pedal Delay
//
// Hardware:
//   - LilyGO T-CAN485 (ESP32-WROVER) — transceptor CAN onboard (SN65HVD230)
//   - CAN: 500 kbps, 11-bit, ID req 0x7E0 / resp 0x7E8 (a confirmar)
//   - Pedal: ADC GPIO 34 (entrada), GPIO 25 (saída PWM/DAC)
//
// Build: PlatformIO (platformio.ini) ou Arduino IDE + NimBLE-Arduino

#include <Arduino.h>
#include <NimBLEDevice.h>
#include <driver/twai.h>

// ---------- Config ----------
#define BLE_DEVICE_NAME "AstraECU"
#define BLE_SERVICE_UUID "4A4B4C44-0000-1000-8000-00805F9B34FB"
#define BLE_TELEMETRY_UUID "4A4B4C44-0001-1000-8000-00805F9B34FB"
#define BLE_CONTROL_UUID   "4A4B4C44-0002-1000-8000-00805F9B34FB"
#define BLE_LOG_UUID       "4A4B4C44-0003-1000-8000-00805F9B34FB"

#define CAN_ID_REQ 0x7E0
#define CAN_ID_RES 0x7E8
#define CAN_BAUD   500000

#define PIN_CAN_TX  27   // T-CAN485: TX do transceptor onboard
#define PIN_CAN_RX  26   // T-CAN485: RX do transceptor onboard
#define PIN_CAN_SPEED_MODE 23  // T-CAN485: seleção de velocidade do transceptor
#define PIN_PEDAL_IN  34   // ADC — TPS analógico
#define PIN_PEDAL_OUT 25   // PWM — saída suavizada

// ---------- Estado ----------
struct ECUState {
  uint16_t rpm = 0;
  uint8_t  throttle = 0;      // %
  uint8_t  speed = 0;         // km/h
  int8_t   coolant = 0;       // °C
  uint8_t  ethanol = 0;       // %
  bool     popsEnabled = false;
  // Pops & Bangs (overlay em tempo real — ECU original nunca é reprogramada)
  uint8_t  popsIntensity = 1;       // 0 = fraco, 1 = médio, 2 = forte
  uint16_t popsMinRPM = 2500;       // 1500..6000
  uint8_t  popsMaxTPS = 5;          // 0..20 %
  uint8_t  popsFuelExtra = 60;      // 0..100 %
  uint8_t  popsIgnitionRetard = 15; // 0..30 graus
  bool     popsActive = false;      // condição de pops ativa agora
  uint8_t  popsFuelApplied = 0;     // combustível extra efetivo (após intensidade)
  uint8_t  popsRetardApplied = 0;   // retardo de ignição efetivo (após intensidade)
  bool     flatshiftEnabled = false;
  bool     hardshiftEnabled = false;
  uint16_t pedalDelayMs = 0;  // 0..500

  // Hardcut (limitador seco de competição)
  bool     hardcutEnabled = false;
  uint16_t hardcutRPM = 6000;      // 4000..8000
  uint8_t  hardcutMode = 0;        // 0 = seco (só ignição), 1 = combustível + ignição
  uint16_t hardcutCutMs = 100;     // 30..300 ms
  bool     hardcutActive = false;  // corte em andamento
  uint32_t hardcutUntil = 0;       // millis() até quando o corte fica ativo
};

static ECUState ecu;
static NimBLECharacteristic *pTelemetry = nullptr;
static NimBLECharacteristic *pControl = nullptr;
static NimBLECharacteristic *pLog = nullptr;

// ---------- Logs (eventos em tempo real para a tela de Logs) ----------
// Formato: [categoria, len, msg...] — categorias: 0 sistema, 1 pops,
// 2 flatshift, 3 hardshift, 4 hardcut, 5 pedal, 6 dtc
static void sendLog(uint8_t category, const char *message) {
  if (!pLog) return;
  uint8_t len = min((uint8_t)strlen(message), (uint8_t)20);
  uint8_t frame[22];
  frame[0] = category;
  frame[1] = len;
  memcpy(&frame[2], message, len);
  pLog->setValue(frame, len + 2);
  pLog->notify();
}

// ---------- CAN (TWAI) ----------
static void canInit() {
  twai_general_config_t cfg = TWAI_GENERAL_CONFIG_DEFAULT(PIN_CAN_TX, PIN_CAN_RX, TWAI_MODE_NORMAL);
  twai_timing_config_t timing = TWAI_TIMING_CONFIG_500KBITS();
  twai_filter_config_t filter = TWAI_FILTER_CONFIG_ACCEPT_ALL();
  twai_driver_install(&cfg, &timing, &filter);
  twai_start();
}

static void canSendOBD(uint8_t mode, uint8_t pid) {
  // ISO-TP single frame: [len, mode, pid, 0...]
  twai_message_t msg = {};
  msg.identifier = CAN_ID_REQ;
  msg.data_length_code = 8;
  msg.data[0] = 0x02; msg.data[1] = mode; msg.data[2] = pid;
  for (int i = 3; i < 8; i++) msg.data[i] = 0xFF;
  twai_transmit(&msg, pdMS_TO_TICKS(100));
}

static void canPoll() {
  twai_message_t msg = {};
  if (twai_receive(&msg, pdMS_TO_TICKS(10)) == ESP_OK && msg.identifier == CAN_ID_RES) {
    // TODO: decodificar ISO-TP / KWP2000 e atualizar `ecu`
    // Exemplo: Mode 01 PID 0x0C (RPM) -> bytes [3],[4]
    if (msg.data[1] == 0x41 && msg.data[2] == 0x0C) {
      ecu.rpm = (msg.data[3] << 8 | msg.data[4]) / 4;
    }
  }
}

// ---------- Pedal delay ----------
static uint16_t pedalFilter(uint16_t raw, uint16_t &prev, uint16_t delayMs) {
  // Filtro de suavização simples (média móvel) — delay em ms
  if (delayMs == 0) return raw;
  uint16_t alpha = map(delayMs, 0, 500, 255, 32); // menor alpha = mais atraso
  prev = prev + ((raw - prev) * alpha) / 255;
  return prev;
}

// ---------- Pops & Bangs (overlay em tempo real) ----------
// O ESP32 só lê os PIDs e injeta o ajuste via CAN — a ECU original
// nunca é reprogramada. Quando a condição é atingida, envia um frame
// customizado (Mode 0x22) com combustível extra + retardo de ignição,
// escalados pela intensidade (fraco 0.5x, médio 1.0x, forte 1.5x).
static void canSendPops(uint8_t fuelExtra, uint8_t ignitionRetard) {
  twai_message_t msg = {};
  msg.identifier = CAN_ID_REQ;
  msg.data_length_code = 8;
  msg.data[0] = 0x02; msg.data[1] = 0x22;  // frame customizado de pops
  msg.data[2] = fuelExtra;
  msg.data[3] = ignitionRetard;
  for (int i = 4; i < 8; i++) msg.data[i] = 0xFF;
  twai_transmit(&msg, pdMS_TO_TICKS(100));
}

static void updatePops() {
  bool wasActive = ecu.popsActive;
  if (!ecu.popsEnabled || ecu.throttle > ecu.popsMaxTPS || ecu.rpm < ecu.popsMinRPM) {
    ecu.popsActive = false;
    ecu.popsFuelApplied = 0;
    ecu.popsRetardApplied = 0;
    if (wasActive) sendLog(1, "Pops desativado");
    return;
  }
  float factor = (ecu.popsIntensity == 0) ? 0.5f : (ecu.popsIntensity == 2) ? 1.5f : 1.0f;
  ecu.popsFuelApplied = min(100, (uint8_t)(ecu.popsFuelExtra * factor));
  ecu.popsRetardApplied = min(30, (uint8_t)(ecu.popsIgnitionRetard * factor));
  ecu.popsActive = true;
  canSendPops(ecu.popsFuelApplied, ecu.popsRetardApplied);
  if (!wasActive) {
    char buf[48];
    snprintf(buf, sizeof(buf), "Pops ativado — TPS %u%%, RPM %u", ecu.throttle, ecu.rpm);
    sendLog(1, buf);
  }
}

// ---------- Hardcut (limitador seco de competição) ----------
// Quando o RPM atinge o limite, corta a ignição (modo seco) ou
// ignição + combustível (modo 1) por hardcutCutMs. Abaixo do limite
// menos histerese (200 RPM), o corte é liberado.
static void updateHardcut() {
  if (!ecu.hardcutEnabled) {
    ecu.hardcutActive = false;
    return;
  }
  if (ecu.hardcutActive) {
    if (millis() >= ecu.hardcutUntil) {
      ecu.hardcutActive = false;
      // TODO: enviar comando de retomada (ignição normal) via CAN
      sendLog(4, "Hardcut: retomada");
      Serial.println("[HARD CUT] retomada");
    }
    return;
  }
  if (ecu.rpm >= ecu.hardcutRPM) {
    ecu.hardcutActive = true;
    ecu.hardcutUntil = millis() + ecu.hardcutCutMs;
    // TODO: enviar comando de corte via CAN (0x12 = seco, 0x13 = combustível+ignição)
    char buf[48];
    snprintf(buf, sizeof(buf), "Hardcut: corte de %u ms (%s)",
             ecu.hardcutCutMs, ecu.hardcutMode == 0 ? "seco" : "combustível+ignição");
    sendLog(4, buf);
  }
}

// ---------- Features ----------
static bool shiftWasActive = false;
static void updateFeatures() {
  updateHardcut();
  updatePops();
  // Flatshift / Hardshift: TPS alto + RPM alto (troca de marcha)
  bool shiftActive = (ecu.flatshiftEnabled || ecu.hardshiftEnabled) && ecu.throttle > 85 && ecu.rpm > 4000;
  if (shiftActive && !shiftWasActive) {
    char buf[48];
    snprintf(buf, sizeof(buf), "Shift: %s ativo — TPS %u%%, RPM %u",
             ecu.hardshiftEnabled ? "Hardshift" : "Flatshift", ecu.throttle, ecu.rpm);
    sendLog(ecu.hardshiftEnabled ? 3 : 2, buf);
  }
  shiftWasActive = shiftActive;
}

// ---------- BLE ----------
static void onControlWrite(NimBLECharacteristic *p, uint8_t *data, size_t len) {
  if (len < 1) return;
  switch (data[0]) {
    case 0x01: ecu.popsEnabled = data[1] != 0; break;
    case 0x02: ecu.flatshiftEnabled = data[1] != 0; break;
    case 0x03: ecu.hardshiftEnabled = data[1] != 0; break;
    case 0x04: if (len >= 3) {
      ecu.pedalDelayMs = data[1] | (data[2] << 8);
      char buf[40];
      snprintf(buf, sizeof(buf), "Pedal delay aplicado: %u ms", ecu.pedalDelayMs);
      sendLog(5, buf);
    } break;
    // Pops & Bangs (detalhes)
    case 0x05: if (len >= 2) ecu.popsIntensity = min(2, data[1]); break;
    case 0x06: if (len >= 3) ecu.popsMinRPM = min(6000, max(1500, (uint16_t)(data[1] | (data[2] << 8)))); break;
    case 0x07: if (len >= 2) ecu.popsMaxTPS = min(20, data[1]); break;
    case 0x08: if (len >= 2) ecu.popsFuelExtra = min(100, data[1]); break;
    case 0x09: if (len >= 2) ecu.popsIgnitionRetard = min(30, data[1]); break;
    // Hardcut
    case 0x12: ecu.hardcutEnabled = data[1] != 0; break;
    case 0x13: if (len >= 3) ecu.hardcutRPM = data[1] | (data[2] << 8); break;
    case 0x14: ecu.hardcutMode = data[1]; break;
    case 0x15: ecu.hardcutCutMs = data[1]; break;
    default: break;
  }
}

static void bleInit() {
  NimBLEDevice::init(BLE_DEVICE_NAME);
  NimBLEDevice::setPower(9);
  auto *server = NimBLEDevice::createServer();
  auto *service = server->createService(BLE_SERVICE_UUID);
  pTelemetry = service->createCharacteristic(BLE_TELEMETRY_UUID, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  pControl = service->createCharacteristic(BLE_CONTROL_UUID, NIMBLE_PROPERTY::WRITE);
  pControl->setCallbacks(new class : public NimBLECharacteristicCallbacks {
    void onWrite(NimBLECharacteristic *p, uint8_t *d, size_t l) override { onControlWrite(p, d, l); }
  });
  pLog = service->createCharacteristic(BLE_LOG_UUID, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  service->start();
  server->advertise();
}

void setup() {
  Serial.begin(115200);
  canInit();
  bleInit();
  analogReadResolution(12);
  pinMode(PIN_PEDAL_IN, INPUT);
  pinMode(PIN_PEDAL_OUT, OUTPUT);
  Serial.println("Astra ECU BLE pronto — CAN 500k, aguardando conexão...");
}

void loop() {
  static uint32_t lastPoll = 0;
  static uint32_t lastPedal = 0;
  static uint16_t pedalPrev = 0;

  if (millis() - lastPoll > 100) {  // 10 Hz OBD
    lastPoll = millis();
    canSendOBD(0x01, 0x0C);  // RPM
    canSendOBD(0x01, 0x11);  // TPS
    canSendOBD(0x01, 0x0D);  // Velocidade
    canSendOBD(0x01, 0x0F);  // Temperatura
    canPoll();
    updateFeatures();
    // TODO: notificar telemetria via BLE (pTelemetry->notifyValue(...))
  }

  if (millis() - lastPedal > 5) {  // 200 Hz pedal
    lastPedal = millis();
    uint16_t raw = analogRead(PIN_PEDAL_IN);
    uint16_t out = pedalFilter(raw, pedalPrev, ecu.pedalDelayMs);
    analogWrite(PIN_PEDAL_OUT, map(out, 0, 4095, 0, 255));
  }
  delay(1);
}
