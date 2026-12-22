# Astra ECU — Teste do ESP32 (Windows)
# Uso: .\test_esp32.ps1 -Port COM3
#      .\test_esp32.ps1 -Port COM3 -Scan
param(
    [string]$Port = "COM3",
    [switch]$Scan
)

$ErrorActionPreference = "Stop"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Root = Join-Path $Here ".."

Write-Host "==> 1/3 Verificando PlatformIO..." -ForegroundColor Cyan
if (-not (Get-Command pio -ErrorAction SilentlyContinue)) {
    Write-Host "    PlatformIO nao encontrado. Instalando via pip..."
    pip install -q platformio
}

Write-Host "==> 2/3 Compilando firmware diag (CAN + BLE)..." -ForegroundColor Cyan
Push-Location $Root
pio run -e diag
if ($LASTEXITCODE -ne 0) { throw "Falha na compilacao" }

Write-Host "==> 3/3 Enviando para o ESP32 ($Port)..." -ForegroundColor Cyan
pio run -e diag -t upload --upload-port $Port
Pop-Location

Write-Host "==> Monitorando (Ctrl+C para sair)..." -ForegroundColor Green
$args = @("test_car.py", "--port", $Port, "--seconds", "30")
if ($Scan) { $args += "--scan" }
python (Join-Path $Here "test_car.py") @args
