# 011 Heen en weer met encoders (PingPongEncoders)

Systeemtest 011 is test 010 met homing en encoders erbij. Na elke slag worden de telstanden van beide encoders geprint. Zo zie je of de slag steeds even lang is en of motor- en lastencoder overeenkomen. Projectmap: `<path-to-your-project>/workspace/system_tests/PingPongEncoders`.

## Wat de test doet

1. ESCON uit, encoders instellen (x4, vrijlopend, index uit) en op nul zetten, ESCON aan.
2. Homing: naar rechts rijden tot de eindschakelaar, stoppen, 1 s wachten.
3. Encoders op nul zetten en de stand printen (`HOME counts`).
4. Naar links (−2,5 V) tot de eindschakelaar, stoppen, 1 s wachten, standen printen (`LEFT`).
5. Naar rechts (+3,0 V) tot de eindschakelaar, stoppen, 1 s wachten, standen printen (`RIGHT`).
6. Herhaal vanaf stap 4.

## Opbouw

| Onderdeel | Gebruik |
| --- | --- |
| Taak `tsk_Application` | Prioriteit 0, pollt de eindschakelaars met `vTaskDelay(1)` |
| LS7366, kanaal 0 en 1 | `QCEncodersSetup`, `QCEncodersClearCount`, `QCEncodersShowCount` |
| dio_lib | Eindschakelaars, overload, ESCON enable |
| MCP4922 DAC | `SetOutputVoltageAll(−2,5 / 0 / +3,0 V)` |

## Uitvoeren en controleren

```text
HOME counts >>> >>> channel 0: CNT =        0
HOME counts >>> >>> channel 1: CNT =        0
LEFT >>> >>> channel 0: CNT = <telstand>
LEFT >>> >>> channel 1: CNT = <telstand>
RIGHT >>> >>> channel 0: CNT = <telstand>
RIGHT >>> >>> channel 1: CNT = <telstand>
```

Controleer:

- **Herhaalbaarheid.** De `LEFT`-stand moet bij elke slag binnen enkele tellen gelijk zijn, en `RIGHT` moet steeds rond nul uitkomen. Een stand die wegloopt wijst op slip van de riem of gemiste pulsen.
- **Richting.** Beide kanalen tellen in dezelfde richting, of juist tegengesteld. Die afspraak gebruiken de regeltests (in 020 en hoger wordt het teken van de motorencoder omgedraaid).

Dezelfde aandachtspunten als bij [010](pingpong.md) gelden: geen time-out, overload alleen gemeld, power-on niet gezet.
