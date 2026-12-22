# Astra ECU — Setup WSL (Windows 11)
# Rode como Administrador:  .\setup-wsl.ps1
# Depois reinicie o PC e rode:  wsl --install -d Ubuntu
# Em seguida, dentro do WSL:    bash setup-xtool.sh

$ErrorActionPreference = "Stop"

Write-Host "==> Habilitando WSL + Virtual Machine Platform..." -ForegroundColor Cyan
dism.exe /online /enable-feature /fe:Microsoft-Windows-Subsystem-Linux /all /norestart
dism.exe /online /enable-feature /fe:VirtualMachinePlatform /all /norestart

Write-Host "==> Instalando WSL 2..." -ForegroundColor Cyan
wsl --install --no-launch

Write-Host ""
Write-Host "PRONTO. Reinicie o PC e rode:" -ForegroundColor Green
Write-Host "  wsl --install -d Ubuntu" -ForegroundColor Yellow
Write-Host "  wsl -d Ubuntu" -ForegroundColor Yellow
Write-Host "  cd /mnt/d/ECU\ Astra/ios/AstraECU" -ForegroundColor Yellow
Write-Host "  bash setup-xtool.sh" -ForegroundColor Yellow
