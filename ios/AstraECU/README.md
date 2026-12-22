# AstraECU — App iOS (xtool)

App SwiftUI para o Astra 2.0 Flex 2007 (Bosch ME7.9.6) via ESP32 BLE.
**Sem Xcode** — usa o [xtool](https://github.com/xtool-org/xtool) (substituto
cross-platform do Xcode, SwiftPM + `xtool.yml`).

## Estrutura

```
ios/AstraECU/
├── Package.swift          # SwiftPM (iOS 17+, sem .xcodeproj)
├── xtool.yml              # bundleID + Info.plist
├── Info.plist             # Permissões BLE (NSBluetoothAlwaysUsageDescription)
└── Sources/AstraECU/
    ├── AstraECUApp.swift  # @main — entry point
    └── ContentView.swift  # Dashboard OBD-II + controles
```

## Como rodar (Windows + WSL)

O xtool roda em Linux/WSL (Swift 6.4 + Xcode.xip). No Windows:

1. Ative o WSL: `wsl --install` (Ubuntu)
2. Instale o Swift 6.4: https://swift.org/install/linux
3. Baixe o `Xcode.xip` (Apple Developer, login Apple ID)
4. Instale o xtool: https://xtool.sh/documentation/xtooldocs/installation-linux
5. Entre na pasta e rode:

```bash
cd ios/AstraECU
xtool setup          # configura SDK / dispositivo
xtool dev            # build + instala no iPhone conectado via USB
```

> Sem iPhone conectado, `xtool dev` só compila. Para testar no simulador,
> use um Mac com Xcode — o mesmo `Package.swift` funciona nos dois.

## O que o app faz

- Conecta via BLE ao ESP32 (nome `AstraECU`, serviço `4A4B4C44-...`)
- Mostra RPM, TPS, velocidade, temperatura e % de etanol
- Liga/desliga: **Pops & Bangs**, **Flatshift**, **Hardshift**
- Ajusta **pedal delay** (0–500 ms, slider)

## Próximo passo

Conectar o ESP32 (firmware em `firmware/esp32/`) e validar os PIDs
reais do barramento CAN (500 kbps, IDs 0x7E0/0x7E8 a confirmar).
