# 010 Heen en weer (PingPong)

Systeemtest 010 laat de slede met een vaste spanning heen en weer rijden tussen de twee eindschakelaars. Er wordt niet geregeld. De test controleert de ESCON, de motor en de eindschakelaars samen. Projectmap: `<path-to-your-project>/workspace/system_tests/PingPong`.

## Wat de test doet

1. Zet de ESCON aan (uitgang 0 hoog).
2. Meldt een ESCON-overload, als die er is.
3. Zet −4 V op alle DAC-kanalen (naar links) en pollt elke 1 ms de linker eindschakelaar.
4. Zet 0 V (stop) en wacht 1 s.
5. Zet +4 V (naar rechts) en wacht op de rechter eindschakelaar, stop, wacht 1 s.
6. Herhaal vanaf stap 2.

`MotorMove()` start de motor alleen als de slede nog niet bij de eindschakelaar in die richting staat. Anders stopt hij de motor.

## Opbouw

| Onderdeel | Gebruik |
| --- | --- |
| Taak `tsk_Application` | Prioriteit 0, pollt de eindschakelaars met `vTaskDelay(1)` |
| dio_lib | In: eindschakelaars (bit 1, 2), overload (bit 4). Uit: ESCON enable (bit 0) |
| MCP4922 DAC | `SetOutputVoltageAll(−4 / 0 / +4 V)` |

## Uitvoeren

1. Zet de slede ergens in het midden. Houd handen vrij van riem en slede.
2. Bouw en upload het project en open de seriële monitor.
3. De slede moet naar links rijden, stoppen bij de eindschakelaar, en daarna naar rechts.

```text
> moving to the left
> left limit reached
> stopped
> moving to the right
...
```

:::{admonition} Aandachtspunten
:class: warning
- Er is geen time-out. Werkt een eindschakelaar niet, dan blijft de motor tegen de aanslag duwen. Test de eindschakelaars daarom eerst met [001](limitswitch_dac.md).
- Een overload wordt alleen gemeld, niet afgehandeld.
- De ESCON power-on (uitgang 1) wordt niet gezet, zie [ESCON power-on](../systeemtests.md#escon-power-on).
:::

## Verschillen met het oude platform

- De lege wachtlussen hebben nu `vTaskDelay(1)`, zodat de task watchdog niet afgaat.
- `SafeMotorMove()` staat in het origineel als lege TODO en is zo overgenomen.
