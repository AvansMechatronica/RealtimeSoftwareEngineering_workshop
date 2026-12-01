# 001 Eindschakelaars en DAC (LimitSwitch_DAC)

Systeemtest 001 controleert de vier statusingangen van de opstelling en de vier uitgangen van de DAC. De motor hoeft hiervoor niet te draaien. Projectmap: `<path-to-your-project>/workspace/system_tests/LimitSwitch_DAC`.

## Wat wordt getest

Het project bevat vijf tests. Kies er één met `ACTIVE_TEST` (standaard 5), zie [Een test kiezen](../systeemtests.md#een-test-kiezen).

| `ACTIVE_TEST` | Functie | Wat je ziet |
| --- | --- | --- |
| 1 | `test_01_StatusInputTest` | Elke 500 ms de waarde van de ingangspoort en de stand van de eindschakelaars, Atom-fout en ESCON-overload |
| 2 | `test_02_DACTest_Serial` | Zaagtand (0 tot `DAC_MAX_VALUE`) op kanaal 0, daarna 1, 2 en 3. Elke 100 cycli een regel op de console |
| 3 | `test_03_DACTest_Parallel` | Dezelfde zaagtand op alle kanalen tegelijk |
| 4 | `test_04_DACTest_SetOutputVoltage` | Uitgangsspanning instellen met de knoppen, zie de tabel hieronder |
| 5 | `test_05_DACTest_ToggleOutputVoltage` | Elke seconde +2 V, 0 V, −2 V, 0 V op alle kanalen, met de status van de ingangen per cyclus |

**Knoppen bij test 4.** De knoppen worden als bitmasker gelezen (knop 0 = 1, knop 1 = 2, knop 2 = 4):

| Knoppen | Spanning op alle DAC-kanalen |
| --- | --- |
| geen | 0 V |
| knop 0 | +9,5 V |
| knop 1 | −9,5 V |
| knop 2 | +5,0 V |
| combinatie | 0 V |

De vierde schakelaar van het oude bord (−5,0 V) bestaat niet meer. De `case 8` staat nog in de code, maar is niet meer te bereiken.

## Opbouw

Eén taak, `tsk_Application` (prioriteit 0), roept de gekozen test aan. Er zijn geen RTOS-objecten nodig. De tests lezen de hardware direct via `hardwareConfig`.

| Onderdeel | Gebruik |
| --- | --- |
| dio_lib | Ingangsbits 1..4 (`dio.GetInput()`) |
| MCP4922 DAC | `dac.Write(kanaal, waarde)` in test 2 en 3, `dac.SetOutputVoltageAll()` in test 4 en 5 |
| Knoppen | `buttons.IsPressed(0..2)` in test 4 |

## Uitvoeren

1. Open de map in PlatformIO, kies de test en bouw en upload het project.
2. Open de seriële monitor (115200 baud).
3. Test 1 en 5: druk de eindschakelaars met de hand in en kijk of het juiste bit verandert.
4. Test 2 tot en met 5: meet de DAC-uitgangen met een scope of multimeter.

Voorbeelduitvoer van test 1:

```text
digital input = 0x02
Limit Left:     1
Limit Right:    0
Atom Error:     0
ESCON Overload: 0
```

:::{admonition} Let op
:class: warning
De test zet de ESCON niet aan. Staat de ESCON toch aan, dan draait de motor mee met de DAC-spanning op kanaal 0, in test 4 tot ±9,5 V. Doe deze test daarom zonder last aan de slede, of met de ESCON uit.
:::

## Verschillen met het oude platform

- De ledbalk is vervangen door uitvoer op de console. Test 2 en 3 printen daarom niet elke cyclus, maar elke 100 cycli.
- Het oude `dac_WriteAll()` bestaat niet meer. Test 3 schrijft de vier kanalen na elkaar.
- `test_07_InterruptTest` stond in het origineel al uitgecommentarieerd en is niet overgezet. Voor interrupts op de ESP32: zie [Opdracht 5](../assignment_5.md).
