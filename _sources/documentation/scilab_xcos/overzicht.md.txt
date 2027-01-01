# Overzicht en architectuur

## Het idee

Een regeling ontwerp je graag grafisch: een sommatiepunt, een PID-regelaar, een begrenzer. In de rest van de workshop schrijf je zo'n regeling met de hand in C++ (zie [Regelingen](../regelingen.md)). Met de NodeMCU HIL-toolbox teken je dezelfde regeling in Xcos, controleer je haar in een simulatie, en laat je Scilab de C-code genereren. Die code draait daarna op de ESP32 met precies dezelfde timing-opzet als de ControlLoop-voorbeelden: een interrupt geeft een semafoor vrij, en een taak met hoge prioriteit voert één regelstap uit.

## Drie lagen

![Architectuur van de NodeMCU HIL-toolbox](../../images/xcos_architectuur.svg)

1. **Interface functions** (`macros/NODEMCU_*.sci`). Scilab-functies die het blok in Xcos beschrijven: het dialoogvenster, de controle van de parameters en de poorten. De parameters gaan via `ipar`/`rpar` naar de C-code.
2. **Computational functions** (`src/c/nodemcu_*.c`). Per blok één C-functie (scicos *type 4*, met de blokstructuur uit [C_struct](https://help.scilab.org/C_struct)). Dezelfde bronbestanden worden gebruikt op de pc én op de ESP32. Ze roepen alleen de C-interface `nodemcu_hal.h` aan.
3. **Hardware Abstraction Layer (HAL)**. Twee implementaties van `nodemcu_hal.h`:
   - `src/c/nodemcu_hal_sim.c` op de pc: geen hardware, een eenvoudig loopback-model (zie [Simuleren](workflow.md#stap-1-diagram-tekenen-en-simuleren)).
   - `target/esp32/src/nodemcu_hal_esp32.cpp` op het board: roept de bestaande C++-klassen `adc3208`, `dac4922`, `qc7366` en `dio_device` aan.

## Van interrupt naar Xcos-event

In Xcos wordt een blok uitgevoerd als het een *activatie* (rode lijn) krijgt (zie de [Xcos-documentatie](https://help.scilab.org/xcos)). Het blok `NODEMCU_CLK` is die activatiebron.

- **Op de pc** gedraagt `NODEMCU_CLK` zich als een gewone periodieke klok (intern een `SampleCLK`) met de nominale periode die je instelt.
- **Op de ESP32** bestaat het klokblok niet als code. `main.cpp` hangt een interrupt aan de digitale ingang die je in het blok hebt gekozen (klokbron 0), of start een hardware-timer van de ESP32 met de ingestelde periode (klokbron 1). De interruptroutine doet in beide gevallen alleen `xSemaphoreGiveFromISR()`. `ModelTask` (hoge prioriteit, core 1) wacht op die semafoor en roept per interrupt één modelstap aan.

Dit is het patroon van *deferred interrupt processing* uit [opdracht 5](../assignment_5.md): de ISR is zo kort mogelijk, het rekenwerk gebeurt in een taak. Zie ook [Deferred Interrupt Handling](https://www.freertos.org/Documentation/02-Kernel/02-Kernel-features/11-Deferred-interrupt-handling) en [xSemaphoreGiveFromISR](https://www.freertos.org/a00124.html) in de FreeRTOS-documentatie.

## Waarom code genereren, en geen HIL via de seriële poort?

Er zijn twee manieren om Xcos met hardware te koppelen:

| | Code genereren (gekozen) | Pc rekent, board doet alleen I/O |
| --- | --- | --- |
| Waar draait de regelaar | Op de ESP32 | In Scilab op de pc |
| Timing | Bepaald door de hardware-interrupt, jitter in µs | USB-serieel heen en terug, jitter in ms |
| Geschikt voor 1 kHz-regeling | Ja | Nee |
| Signalen live bekijken | Via streaming naar Teleplot of [live in Scilab](live.md) | Direct in Xcos-scopes |

Met een hardwareklok als trigger moet de hele lus (meten, rekenen, sturen) binnen één klokperiode op het board klaar zijn. Daarom draait het gegenereerde model op de ESP32. Scilab kan wel live meekijken en parameters bijstellen via de [live verbinding](live.md) (USB of WiFi), maar zit zelf niet in de regellus.

## Mappen in de toolbox

```text
scilab/nodemcu_xcos/
  nodemcu_builder.sce          bouwt de bibliotheek (eenmalig / na wijzigingen)
  nodemcu_loader.sce           laadt de bibliotheek en het palet (elke sessie)
  HANDLEIDING.md, README.md    korte handleiding in de repository
  macros/                      interface functions (NODEMCU_*.sci) en de Scilab-functies
                               nodemcu_codegen, nodemcu_prepare_target, nodemcu_live,
                               nodemcu_connect, nodemcu_set, nodemcu_wifi, ...
  src/c/                       computational functions, HAL-interface, host-HAL,
                               parametertabel (nodemcu_params.c)
  tools/nodemcu_bridge.py      brug USB-serieel <-> TCP voor de live verbinding
  etc/nodemcu_palette.sce      palet "NodeMCU HIL"
  examples/                    voorbeeldscripts die diagrammen opbouwen,
                               generate_all_examples.sce zet ze allemaal om
  tests/                       testmodel per in- en uitgangsdevice (test_*.zcos)
  target/esp32/                PlatformIO-project voor het board
    src/main.cpp               klok (ISR of timer), modeltaak, streaming, commando's,
                               WiFi, OLED
    src/nodemcu_hal_esp32.cpp  HAL op workspace/libraries
    src/xcos_model_glue.c      brug naar de gegenereerde superblock-functie
    src/scicos_std_blocks.c    standaard Xcos-blokken voor de ESP32
    src/scicos_rt_shim.c       minimale scicos-runtime voor de ESP32
    include/, generated/       gevuld door nodemcu_prepare_target() (incl. wifi_config.h)
  target/host_test/            pc-tests zonder board
scilab/codegen/                hier zet je de uitvoer van de codegeneratie (genegeerd door git)
```
