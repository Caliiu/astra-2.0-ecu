# Análise dos bins — Astra 2.0 8V Flex ME7.9.6

Data: 2026-12-22

## Arquivos analisados

| Arquivo | Tamanho | MD5 |
|---|---|---|
| `ecu_read_astra.bin` (original) | 524288 (512 KB) | `f9db0ccd6de50c7e0823f0228b96f736` |
| `..._STREET_V1_CS_NOT.bin` | 524288 (512 KB) | `90526b16daa7bbfa8023f154c17f3765` |
| `..._DIRECT_V1_CS_NOT.bin` | 524288 (512 KB) | `18eded01dc008a2d2d7529997254d082` |

Todos os três têm a mesma estrutura: ECU Bosch **ME7.9.6**, HW `0261201620`,
SW `1037383225` (strings em 0x1000B / 0x198CE / 0x198D9).

## Achados

1. **STREET vs DIRECT: diferem em apenas 1 byte** — offset `0x10F5B`:
   STREET = `0xFF` (255), DIRECT = `0xFE` (254). Provavelmente um flag
   de modo (street/direct) numa tabela de parâmetros.

2. **Original vs STREET/DIRECT: 350 bytes diferentes**, todos concentrados
   em `0x146B6`–`0x14F59` (um único bloco de 16 KB). Os valores são
   pares de bytes (u16) — padrão de **tabela de calibração** (ex.: eixos
   de RPM). Exemplos:
   - Original: 558, 731, 776, 173, 216, 334, 324, 299, 366, 493
   - STREET:   893, 1170, 1242, 173, 216, 334, 324, 299, 586, 789

   Ou seja: a versão STREET/DIRECT tem **limiares de RPM mais altos**
   (média da região: 101 → 102), indicando uma calibração mais
   "agressiva" — coerente com o nome (street/direct vs original).

3. **Checksum / área final idêntica** nos três arquivos (últimos 32 bytes
   iguais, incluindo `3b 41 de dc c4 be 21 23` + padding `FF`).
   Nenhuma diferença fora da região de calibração.

## Propósito (confirmado pelo usuário)

Os bins STREET/DIRECT são uma **calibração de resposta do pedal** — para
**reduzir o atraso do acelerador** (delay entre pisar no pedal e a ECU
responder). Não é pops/flatshift/hardcut: é só a curva de resposta do
acelerador. No projeto, isso é replicado em tempo real pelo filtro de
pedal do ESP32 (GPIO 34 → GPIO 25, delay 0–500 ms configurável no app),
sem reprogramar a ECU original.

## Conclusão

- Os dois arquivos novos são **variantes de calibração** da mesma ECU
  original — não são dumps de hardware diferente.
- A diferença STREET vs DIRECT é mínima (1 byte) — provavelmente um
  modo de operação (rua vs direto/pista).
- Para o projeto (ESP32 + CAN, ECU original nunca reprogramada): esses
  bins servem como **referência de calibração** para mapear os limiares
  de pops/flatshift/hardcut, sem precisar gravar nada na ECU.
