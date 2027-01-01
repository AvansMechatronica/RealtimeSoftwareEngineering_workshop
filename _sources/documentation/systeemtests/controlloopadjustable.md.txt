# 030 Instelbare regeling, vroege versie (ControlLoopAdjustable)

Systeemtest 030 is een vroege, onafgemaakte versie van een instelbare regeling. Twee taken wisselen via een queue de stand van twee potmeters en de knoppen uit, maar de regelaar gebruikt die waarden (nog) niet. Het project is vooral bruikbaar als voorbeeld van een queue met een struct. Projectmap: `<path-to-your-project>/workspace/system_tests/ControlLoopAdjustable`.

:::{admonition} Niet zonder aanpassingen met de motor gebruiken
:class: danger
De regeltaak zet de ESCON direct aan en start de regelaar zonder homing en zonder bewaking van de eindschakelaars. De regelaar is ontworpen voor een sampletijd van 5 ms, maar wordt elke 1 ms aangeroepen, en de berekende stuurspanning ligt ver boven de 10 V. Test dit project alleen met de ESCON uit, of met de motor losgekoppeld.
:::

## Architectuur en taken

![Taken, ISR en RTOS-objecten van 030](../../images/systeemtest_regellus_030.png)

| Taak / ISR | Prioriteit | Activering | Functie |
| --- | --- | --- | --- |
| `ClockInterruptHandler` (ISR) | — | hardware-timer, 1 ms | Geeft `InterruptSemaphore` |
| `tsk_PosControl` | 0 | semafoor, 1 ms | Regelaar; leest berichten uit de queue en print ze |
| `tsk_ParamCtrl` | 0 | polling, 10 ms | ADC 0 en 1 lezen; bij een wijziging > 5 een bericht met ADC-waarden, knoppen en volgnummer versturen |

**Queue met een struct.** `handle_ControlParameterQueue` heeft lengte 1 en bevat een `CONTROL_STRUCT_T`:

```cpp
typedef struct
{
    uint8_t  buttonCode;
    uint32_t sequenceNumber;
    uint16_t adcData[N_CONTROL_ADC_CHANNELS];   // 2 potmeters
} CONTROL_STRUCT_T;
```

De zender gebruikt `xQueueSend` met `portMAX_DELAY` en blokkeert dus als de queue vol is. De ontvanger kijkt elke tik met `uxQueueMessagesWaiting` of er iets staat en haalt het dan op met `xQueueReceive`. Dit is een mooi contrast met de mailbox (`xQueueOverwrite` + `xQueuePeek`) in [021](controlloop_adjustablebw.md).

## Regellus

`position_controller.cpp` bevat de oudste versie van de motorregelaar uit [020](controlloop.md). De verschillen:

| Punt | 030 | Gevolg |
| --- | --- | --- |
| Sampletijd | Ts = 5 ms in de regelaar, timer op 1 ms | Regelaar klopt niet; de profieltijd loopt vijf keer te snel |
| Bandbreedte | ωb = 0,2 · ωr ≈ 430 rad/s (69 Hz) | Bij Ts = 5 ms is fs / fb ≈ 3: ver onder de vuistregel van 10 of meer |
| Profiel | `tmax = 5·2π / (0,3 · ωr)` ≈ 48 ms | Feedforward in de orde van honderden volts |
| Encoder | kanaal 0, x1, index zet de teller op nul | Hoek = `count / 4096 · 0,0314`: een lengte in plaats van een hoek, terwijl het setpoint in radialen is |
| Model | `(1/2) * m * R²` | Integer-deling: de traagheid van poelies en as wordt 0 |
| Potmeters | alleen geprint | "Adjustable" is nog niet geïmplementeerd |

De trajectformules zijn op 1 december 2026 gecorrigeerd naar die van 021, en de tijd wordt nu per tik opgehoogd. De vraag van Hans in de code (`// increment g_time?? Hans ??`) is blijven staan.

## Uitvoeren

1. Zet de ESCON uit, of koppel de motor los.
2. Bouw en upload. Draai aan de potmeters en druk op de knoppen.
3. Op de console verschijnt per wijziging een regel:

```text
> ADC0/1 = 2048, 1023. Button =  0 (seq = 12)
```

Elke seconde verschijnt daarnaast een punt van de regeltaak.

## Wat er nodig is om dit project af te maken

1. Ts gelijk maken aan de timer (1 ms), of de timer op 5 ms zetten.
2. De integer-delingen `(1/2)` vervangen door `0.5`.
3. Encoderkanaal, telmodus en omrekening gelijk maken aan 020 (kanaal 1, x4, `count / 4096 · 2π`, teken omdraaien).
4. Homing en een startknop toevoegen, zoals in 021.
5. De potmeters koppelen aan bijvoorbeeld de bandbreedte en de profielduur.
