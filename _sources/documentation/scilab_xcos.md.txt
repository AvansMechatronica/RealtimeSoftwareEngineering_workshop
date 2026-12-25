# Scilab/Xcos: realtime HIL met de NodeMCU

In dit hoofdstuk staat hoe je een regeling tekent in **Xcos** (de blokschema-omgeving van Scilab), die eerst op de pc simuleert en haar daarna als C-code op de **ESP32 (NodeMCU)** van het RTSW-board laat draaien. Het board voert het model realtime uit: elke klokpuls geeft een hardware-interrupt, en per interrupt wordt één stap van het model berekend. De klok komt van de klokgenerator op het shield (J6), van een functiegenerator, of van een interne timer van de ESP32. Dit heet *[hardware-in-the-loop](https://en.wikipedia.org/wiki/Hardware-in-the-loop_simulation)* (HIL).

Je gebruikt daarvoor het Xcos-palet **NodeMCU HIL** met elf blokken: de klok, de ADC, de DAC, de encoder (quadratuurteller), de digitale ingangen en uitgangen, PWM-uitgangen voor lampen en motoren, een H-brug voor motoren in twee richtingen, een signaalgenerator, een live instelbare parameter en een blok om de live verbinding te kiezen. Achter de hardwareblokken zitten dezelfde libraries als in de rest van de workshop (`workspace/libraries`). Tijdens het draaien kun je vanuit Scilab live meekijken en parameters veranderen, via USB of WiFi.

De toolbox staat in de repository in `scilab/nodemcu_xcos`.

```{toctree}
:maxdepth: 2

scilab_xcos/overzicht.md
scilab_xcos/installatie.md
scilab_xcos/workflow.md
scilab_xcos/blokken.md
scilab_xcos/voorbeelden.md
scilab_xcos/testmodellen.md
scilab_xcos/realtime.md
scilab_xcos/live.md
scilab_xcos/maglev.md
scilab_xcos/valkuilen.md
scilab_xcos/uitbreiden.md
scilab_xcos/referenties.md
```

## In het kort

| Stap | Waar | Wat |
| --- | --- | --- |
| 1 | Xcos | Diagram tekenen met `NODEMCU_CLK` (en eventueel `NODEMCU_COMM`) en één superblock met de I/O-blokken en de regelaar; simuleren op de pc. De voorbeelden maak je in één keer met `generate_all_examples.sce` |
| 2 | Xcos | Rechtsklik op de superblock → *Code generation*, in een eigen map, bijv. `scilab/codegen/HIL` met naam `HIL` |
| 3 | Scilab-console | `nodemcu_prepare_target(scs_m, "<map>", "<naam>")` zet de code klaar voor het board (of stap 2 en 3 samen: `nodemcu_codegen(scs_m, "<map>", "<naam>")`) |
| 4 | PlatformIO | `pio run -t upload` in `scilab/nodemcu_xcos/target/esp32` |
| 5 | Seriële monitor of Scilab | Klok aansluiten (klokgenerator J6 pin 7 → J11 pin 1), of klokbron "interne timer" kiezen; `s` toont de timing; scope-signalen naar Teleplot, of [live in Scilab](scilab_xcos/live.md) met `nodemcu_live()` inclusief live instelbare parameters |

:::{important}
De meeste problemen ontstaan doordat de map en de naam in stap 3 niet precies overeenkomen met stap 2, of doordat code in de toolboxmap zelf wordt gegenereerd. Lees [Tips en valkuilen](scilab_xcos/valkuilen.md) voordat je begint.
:::
