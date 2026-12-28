# Testmodellen per in- en uitgangsdevice

Voor elk device van het shield staat hier een Xcos-model (`.zcos`) dat alleen
dat device test. De modellen zijn opgebouwd zoals de [voorbeelden](../examples/README.md):
een klok, één superblock `HIL` en scopes.

| Model | Device | Wat doet het | Live parameters |
| --- | --- | --- | --- |
| `test_adc` | ADC, kanaal 0..7 | leest alle kanalen; 4 en 5 zijn de potmeters, 6 en 7 de drukknoppen op het shield | geen |
| `test_di` | digitale ingangen, bit 0..5 | toont de bits boven elkaar en als getal 0..63 | geen |
| `test_enc` | encoder 0 en 1 | toont de tellerstand en het aantal omwentelingen | geen |
| `test_dac` | DAC, kanaal 0..3 | driehoek, zaagtand, blok en sinus op kanaal 0, 1, 2 en 3 | `patroon`, `dac0`..`dac3` |
| `test_do` | digitale uitgangen, bit 0..5 | de bits tellen binair van 0 tot 63 | `patroon`, `do0`..`do5` |
| `test_pwm` | PWM, bit 0..5 | de uitgangen dimmen na elkaar op en neer | `patroon`, `pwm0`..`pwm5` |
| `test_hbrug_l298n` | L298N, bit 0, 1, 2 | motor, staat stil bij de start | `snelheid`, `zwaai` |
| `test_hbrug_ibt4` | IBT-4, bit 3, 4 | motor, staat stil bij de start | `snelheid`, `zwaai` |
| `test_hbrug_ibt2` | IBT-2 (BTS7960), bit 3, 4, 5 | motor, staat stil bij de start | `snelheid`, `zwaai` |

De scripts (`test_*.sce`) maken de `.zcos`-bestanden. Verander je een script,
voer dan `generate_all_tests.sce` uit om alle modellen opnieuw te maken:

```scilab
exec("tests/generate_all_tests.sce", -1);
```

## Gebruik

Vanuit de map `scilab/nodemcu_xcos`, met de toolbox geladen:

```scilab
importXcosDiagram("tests/test_adc.zcos");
nodemcu_codegen(scs_m, "../codegen/HIL", "HIL")
```

Bouw en flash daarna `target/esp32` (zie [HANDLEIDING.md](../HANDLEIDING.md),
hoofdstuk 6) en bekijk de signalen met `nodemcu_live()` of Teleplot.

## Let op

- `test_dac`, `test_do` en `test_pwm` sturen de uitgangen **direct na de start**
  aan. Koppel eerst motorversterkers en H-bruggen los.
- Verbind J5 en J3 niet met een rechte DE9-kabel. Pin 1 van J5 is DAC 0, maar pin 1 van J3 is GND: je sluit dan DAC 0 kort. Gebruik losse draden, bijvoorbeeld J5 pin 1 naar J3 pin 5 en GND aan GND.
- Geef een motor een eigen voeding. Zet `max_duty` in de context lager als die
  voeding hoger is dan de motorspanning.

## Aansluitingen

| Device | Connector | Signalen | GND |
| --- | --- | --- | --- |
| ADC 0, 1, 2, 3 (−10..+10 V) | J3 | pin 5, 4, 3, 2 | pin 1, 6, 7, 8, 9 |
| DAC 0, 1, 2, 3 (−10..+10 V) | J5 | pin 1, 2, 3, 4 | pin 6, 7, 8, 9 |
| Encoder 0: A, B, index | J7 | pin 1, 6, 2 | pin 7, 9 |
| Encoder 1: A, B, index | J7 | pin 3, 8, 4 | pin 7, 9 |
| DI-bit 0..5 (0–5 V) | J11 | pin 1, 6, 2, 7, 3, 8 | pin 4, 5, 9 |
| DO-bit 0..5, PWM en H-brug (0–5 V) | J9 | pin 1, 6, 2, 7, 3, 8 | pin 4, 5, 9 |

Pin 5 van J7 is +5 V (voeding voor de encoder), pin 5 van J5 is de referentiespanning van 2,5 V.

## Wat je moet zien

| Model | Zo test je | Goed als |
| --- | --- | --- |
| `test_adc` | Draai aan de twee potmeters en druk op B1 en B2. Zet daarna een bekende spanning op J3. | Kanaal 4 en 5 lopen van 0 tot 2,5 V. Kanaal 6 en 7 zijn 2,5 V en gaan bij indrukken naar 0 V. Kanaal 0..3 geven de aangelegde spanning; een open ingang geeft ongeveer 0 V. |
| `test_di` | Maak op J11 telkens één ingang hoog, of sluit J6 pin 8 (10 Hz) aan. | Alleen het bijbehorende bit verandert. |
| `test_enc` | Zet `ppr` goed, draai de as of knop één omwenteling en daarna terug. | De teller loopt op en af, en scope 2 verandert met 1. Met de quadratuur-interface tellen beide kanalen gelijk. De indexpuls zet de teller op 0. |
| `test_dac` | Bekijk de vier golfvormen met een oscilloscoop. Meet daarna met `patroon` op 0 een vaste spanning met een multimeter. | Elk kanaal heeft zijn eigen golfvorm, en de gemeten spanning is gelijk aan `dac0`..`dac3`. |
| `test_do` | Kijk naar de leds op het shield en meet op J9. | Bit 0 knippert met 2 Hz en elk volgend bit half zo snel. |
| `test_pwm` | Kijk naar de leds en meet met een oscilloscoop op J9. Zet voor een lamp `patroon` op 0 en `pwm5` op de gewenste waarde. | Over de leds loopt een golf van bit 0 naar bit 5. De PWM-frequentie is 1000 Hz. |
| `test_hbrug_...` | Begin zonder motor en kijk naar de leds. Verhoog daarna met motor `snelheid` in kleine stappen. | De motor draait beide kanten op; bij 0 stopt hij. |

Live parameters verander je met de schuifregelaars van `nodemcu_live()`, of met:

```scilab
nodemcu_set("patroon", 0)       // golfvormen uit
nodemcu_set("dac2", -7.5)       // vaste spanning op DAC 2
```

Op de pc, zonder board, blijven `test_adc`, `test_di` en `test_enc` op 0: er is
geen hardware die de ingangen aanstuurt. Bij de H-brugtests zet je voor een
simulatie `zwaai_start = 1` in de context (en daarna weer op 0).

## Status

Alle acht modellen simuleren, de codegeneratie werkt en de ESP32-firmware bouwt.
Nog niet getest op het echte board.
