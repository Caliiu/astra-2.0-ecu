#!/usr/bin/env bash
# Astra ECU — Setup xtool no WSL/Ubuntu
# Uso: bash setup-xtool.sh   (dentro do WSL, na pasta ios/AstraECU)
set -euo pipefail

echo "==> 1/4 Dependencias do sistema..."
sudo apt-get update -qq
sudo apt-get install -y curl git unzip usbmuxd libimobiledevice-utils

echo "==> 2/4 Swift 6.4 (https://swift.org/install/linux)..."
if ! command -v swift >/dev/null 2>&1; then
  echo "    Swift nao encontrado. Instale manualmente:"
  echo "      https://swift.org/install/linux  (Ubuntu 24.04 / Swift 6.4)"
  echo "    Depois confirme: swift --version"
  exit 1
fi
swift --version

echo "==> 3/4 xtool (AppImage)..."
if ! command -v xtool >/dev/null 2>&1; then
  curl -fL "https://github.com/xtool-org/xtool/releases/latest/download/xtool-$(uname -m).AppImage" -o /tmp/xtool
  chmod +x /tmp/xtool
  sudo mv /tmp/xtool /usr/local/bin/xtool
fi
xtool --help | head -20

echo "==> 4/4 Setup do projeto..."
# Baixe o Xcode.xip (Apple Developer, login Apple ID) e coloque em ~/Downloads
# Depois rode:  xtool setup   (ele vai pedir o caminho do .xip)
echo ""
echo "PRONTO. Proximos passos:"
echo "  1. Baixe o Xcode.xip em https://developer.apple.com/download/all/ (login Apple ID)"
echo "  2. Rode:  xtool setup"
echo "  3. Rode:  xtool dev"
