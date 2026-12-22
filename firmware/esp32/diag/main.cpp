// AstraECU — Firmware de DIAGNÓSTICO (antes do app iOS)
// Objetivo: validar CAN + BLE + pedal no carro real (Bosch ME7.9.6, 500 kbps)
// Saída serial em JSON (uma linha por evento) para o script test_car.py
//
// Comandos seriais (115200 baud):
//   h  ajuda
//   s  scan OBD-II (Mode 01, PIDs 0x00..0x1F)
//   r  resetar estado / features
//   p  imprimir pedal (ADC bruto + filtrado)
//   b  imprimir status BLE
//   t  telemetria imediata (RPM/TPS/velocidade/temp)
//
// Hardware: ESP32 TWAI (GPIO 21 TX / 22 RX) + transceiver SN65HVS885/TJA1040
// Pedal: ADC GPIO 34 (entrada), GPIO 25 (saída PWM)

#include <Arduino.h>
#include <NimBLEDevice.h>
#include <driver/twai.h>

#define BLE_DEVICE_NAME "AstraECU-Diag"
#define CAN_ID_REQ 0x7E0
#define CAN_ID_RES 0x7E8
#define CAN_BAUD   500000
#define PIN_CAN_TX 21
#define PIN_CAN_RX 22
#define PIN_PEDAL_IN  34
#define PIN_PEDAL_OUT 25

static bool bleConnected = false;
static uint32_t canFramesRx = 0, canFramesTx = 0;
static uint16_t pedalRaw = 0, pedalFiltered = 0;

static void jsonPrint(const char *key, const char *val) {
  Serial.print("{\"type\":\""); Serial.print(key);
  Serial.print("\",\"value\":\""); Serial.print(val); Serial.println("\"}");
}

static void canInit() {
  twai_general_config_t cfg = TWAI_GENERAL_CONFIG_DEFAULT(PIN_CAN_TX, PIN_CAN_RX, TWAI_MODE_NORMAL);
  twai_timing_config_t timing = TWAI_TIMING_CONFIG_500KBITS();
  twai_filter_config_t filter = TWAI_FILTER_CONFIG_ACCEPT_ALL();
  if (twai_driver_install(&cfg, &timing, &filter) == ESP_OK) {
    twai_start();
    jsonPrint("can", "ok_500kbps");
  } else {
    jsonPrint("can", "fail");
  }
}

static void canSendOBD(uint8_t mode, uint8_t pid) {
  twai_message_t msg = {};
  msg.identifier = CAN_ID_REQ;
  msg.data_length_code = 8;
  msg.data[0] = 0x02; msg.data[1] = mode; msg.data[2] = pid;
  for (int i = 3; i < 8; i++) msg.data[i] = 0xFF;
  if (twai_transmit(&msg, pdMS_TO_TICKS(100)) == ESP_OK) canFramesTx++;
}

static void canPollOnce() {
  twai_message_t msg = {};
  if (twai_receive(&msg, pdMS_TO_TICKS(10)) == ESP_OK) {
    canFramesRx++;
    // Formato: {"type":"can","id":..., "data":"..."}
    Serial.print("{\"type\":\"can\",\"id\":"); Serial.print(msg.identifier);
    Serial.print(",\"len\":"); Serial.print(msg.data_length_code);
    Serial.print(",\"data\":\"");
    for (int i = 0; i < msg.data_length_code; i++) {
      if (i) Serial.print(" ");
      if (msg.data[i] < 0x10) Serial.print("0");
      Serial.print(msg.data[i], HEX);
    }
    Serial.println("\"}");
  }
}

static void pedalRead() {
  pedalRaw = analogRead(PIN_PEDAL_IN);
  // Filtro simples (média móvel) — base para o pedal delay
  pedalFiltered = pedalFiltered + ((pedalRaw - pedalFiltered) >> 2);
  analogWrite(PIN_PEDAL_OUT, map(pedalFiltered, 0, 4095, 0, 255));
}

static void pedalPrint() {
  Serial.print("{\"type\":\"pedal\",\"raw\":"); Serial.print(pedalRaw);
  Serial.print(",\"filtered\":"); Serial.print(pedalFiltered);
  Serial.print(",\"pct\":"); Serial.print(map(pedalFiltered, 0, 4095, 0, 100));
  Serial.println("}");
}

static void bleInit() {
  NimBLEDevice::init(BLE_DEVICE_NAME);
  NimBLEDevice::setPower(9);
  auto *server = NimBLEDevice::createServer();
  auto *service = server->createService("4A4B4C44-0000-1000-8000-00805F9B34FB");
  auto *ch = service->createCharacteristic("4A4B4C44-0001-1000-8000-00805F9B34FB",
                                           NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  ch->setValue("AstraECU-Diag");
  service->start();
  server->advertise();
  jsonPrint("ble", "advertising");
}

static void help() {
  Serial.println("{\"type\":\"help\",\"commands\":\"h,s,r,p,b,t\"}");
}

void setup() {
  Serial.begin(115200);
  delay(500);
  Serial.println("{\"type\":\"boot\",\"device\":\"AstraECU-Diag\",\"can_id_req\":3840,\"can_id_res\":3848}");
  analogReadResolution(12);
  pinMode(PIN_PEDAL_IN, INPUT);
  pinMode(PIN_PEDAL_OUT, OUTPUT);
  canInit();
  bleInit();
  help();
}

void loop() {
  static uint32_t lastScan = 0, lastPedal = 0, lastTele = 0;
  if (Serial.available()) {
    char c = Serial.read();
    switch (c) {
      case 'h': help(); break;
      case 's': jsonPrint("scan", "start"); for (uint8_t pid = 0; pid < 0x20; pid++) { canSendOBD(0x01, pid); delay(20); } jsonPrint("scan", "done"); break;
      case 'r': pedalFiltered = 0; jsonPrint("reset", "ok"); break;
      case 'p': pedalRead(); pedalPrint(); break;
      case 'b': Serial.print("{\"type\":\"ble\",\"connected\":"); Serial.print(bleConnected ? "true" : "false"); Serial.println("}"); break;
      case 't': jsonPrint("telemetry", "requested"); break;
      default: break;
    }
  }
  if (millis() - lastPedal > 50) { lastPedal = millis(); pedalRead(); }
  if (millis() - lastScan > 1000) {
    lastScan = millis();
    canPollOnce();
    if (millis() - lastTele > 1000) {
      lastTele = millis();
      Serial.print("{\"type\":\"stats\",\"rx\":"); Serial.print(canFramesRx);
      Serial.print(",\"tx\":"); Serial.print(canFramesTx);
      Serial.print(",\"ble\":"); Serial.print(bleConnected ? "true" : "false");
      Serial.println("}");
    }
  }
  delay(1);
}
