# Mapa OBD-II — Astra 2.0 Flex 2007 (Bosch ME7.9.6)

## Identificação do dump

- Tamanho: **524.288 bytes (512 KB)**, MD5 `f9db0ccd6de50c7e0823f0228b96f736`
- String encontrada em `0x10006`: `47/1/ME7.9.6/132/131.0//011503/01150305/230806/`
- Área `SECURITY` em `0x956A` e `0x19952` — não sobrescrever sem backup.

## Modos OBD-II

| Modo | Descrição | Uso no projeto |
|---|---|---|
| 01 | Live data (PIDs) | RPM, TPS, velocidade, carga, temperatura |
| 03 | DTCs armazenados | Ler falhas |
| 04 | Apagar DTCs | Limpar após reparo |
| 09 | Informações do veículo | VIN, calibração, versão da ECU |

## PIDs (Mode 01)

| PID | Nome | Fórmula | Uso |
|---|---|---|---|
| 0x04 | Carga do motor | `A*100/255` | Flatshift / pops |
| 0x06 | Avanço de ignição | `(A-125)*0.5` | Pops & bangs |
| 0x0A | Pressão de combustível | `A*10` kPa | Diagnóstico |
| 0x0C | RPM | `(A*256+B)/4` | **Principal** |
| 0x0D | Velocidade | `A` km/h | **Principal** |
| 0x0F | Temp. arrefecimento | `A-40` °C | Dashboard |
| 0x11 | TPS | `A*100/255` % | **Principal** |
| 0x5C | % etanol (flex) | `A*100/255` % | Flex fuel |

> PIDs flex (0x5C etc.) dependem da ECU — validar no scan real.

## Recursos especiais — onde vivem

| Recurso | Gatilho | Ação |
|---|---|---|
| Pops & bangs | TPS ≤ 5% + RPM > 2500 | Injeção extra + retardo de ignição |
| Flatshift | TPS alto + RPM alto | Manter combustível na troca |
| Hardshift | TPS alto + RPM alto | Corte curto de ignição/combustível |
| Pedal delay | Sinal analógico do pedal | Filtro ADC → saída suavizada |

## Escrita na ECU (calibração)

OBD-II Mode 01 é **somente leitura**. Para gravar:

1. **KWP2000 / ISO 14230** — protocolo legado da Bosch ME7.9.6
2. **Bootloader** — via CAN, após entrar em modo de programação
3. **Dump direto** — reescrever o `.bin` (512 KB) via programador

> Começar pela leitura (scan + PIDs). Só gravar depois de mapear
> as tabelas no dump — ver `tools/analyze_bin.py`.
