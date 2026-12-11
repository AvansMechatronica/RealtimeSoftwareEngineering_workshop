# Overzicht en architectuur

## Het idee

Een regeling ontwerp je graag grafisch: een sommatiepunt, een PID-regelaar, een begrenzer. In de rest van de workshop schrijf je zo'n regeling met de hand in C++ (zie [Regelingen](../regelingen.md)). Met de NodeMCU HIL-toolbox teken je dezelfde regeling in Xcos, controleer je haar in een simulatie, en laat je Scilab de C-code genereren. Die code draait daarna op de ESP32 met precies dezelfde timing-opzet als de ControlLoop-voorbeelden: een interrupt geeft een semafoor vrij, en een taak met hoge prioriteit voert één regelstap uit.

## Drie lagen

```text
            Xcos-diagram (pc)
 ┌──────────────────────────────────────────────────┐
 │  NODEMCU_CLK ──activatie──▶ ┌──────────────────┐ │
 │                             │ superblock "HIL" │ │──▶ scopes
 │                             │ ADC/ENC/DI ──▶   │ │
 │                             │   regelaar ──▶   │ │
 │                             │   DAC/DO         │ │
 │                             └──────────────────┘ │
 └──────────────────────────────────────────────────┘
        │ simuleren                     │ Code generation (superblock)
        ▼                               ▼
 src/c/nodemcu_*.c                 HIL.c + HIL_c.sci
 + nodemcu_hal_sim.c (loopback)        │ nodemcu_prepare_target()
                                       ▼
                                  target/esp32 (PlatformIO)
                                   main.cpp: GPIO-ISR ─semafoor─▶ ModelTask
                                   nodemcu_hal_esp32.cpp ─▶ adc_lib, dac_lib, qc_lib, dio_lib
```

1. **Interface functions** (`macros/NODEMCU_*.sci`). Scilab-functies die het blok in Xcos beschrijven: het dialoogvenster, de controle van de parameters en de poorten. De parameters gaan via `ipar`/`rpar` naar de C-code.
2. **Computational functions** (`src/c/nodemcu_*.c`). Per blok één C-functie (scicos *type 4*). Dezelfde bronbestanden worden gebruikt op de pc én op de ESP32. Ze roepen alleen de C-interface `nodemcu_hal.h` aan.
3. **Hardware Abstraction Layer (HAL)**. Twee implementaties van `nodemcu_hal.h`:
   - `src/c/nodemcu_hal_sim.c` op de pc: geen hardware, een eenvoudig loopback-model (zie [Simuleren](workflow.md#stap-1-diagram-tekenen-en-simuleren)).
   - `target/esp32/src/nodemcu_hal_esp32.cpp` op het board: roept de bestaande C++-klassen `adc3208`, `dac4922`, `qc7366` en `dio_device` aan.

## Van interrupt naar Xcos-event

In Xcos wordt een blok uitgevoerd als het een *activatie* (rode lijn) krijgt. Het blok `NODEMCU_CLK` is die activatiebron.

- **Op de pc** gedraagt `NODEMCU_CLK` zich als een gewone periodieke klok (intern een `SampleCLK`) met de nominale periode die je instelt.
- **Op de ESP32** bestaat het klokblok niet als code. `main.cpp` hangt een interrupt aan de digitale ingang die je in het blok hebt gekozen. De interruptroutine doet alleen `xSemaphoreGiveFromISR()`. `ModelTask` (hoge prioriteit, core 1) wacht op die semafoor en roept per interrupt één modelstap aan.

Dit is het patroon van *deferred interrupt processing* uit [opdracht 5](../assignment_5.md): de ISR is zo kort mogelijk, het rekenwerk gebeurt in een taak.

## Waarom code genereren, en geen HIL via de seriële poort?

Er zijn twee manieren om Xcos met hardware te koppelen:

| | Code genereren (gekozen) | Pc rekent, board doet alleen I/O |
| --- | --- | --- |
| Waar draait de regelaar | Op de ESP32 | In Scilab op de pc |
| Timing | Bepaald door de hardware-interrupt, jitter in µs | USB-serieel heen en terug, jitter in ms |
| Geschikt voor 1 kHz-regeling | Ja | Nee |
| Signalen live bekijken | Via streaming naar Teleplot | Direct in Xcos-scopes |

Met een hardwareklok als trigger moet de hele lus (meten, rekenen, sturen) binnen één klokperiode op het board klaar zijn. Daarom draait het gegenereerde model op de ESP32. Een seriële variant kan later als extra HAL worden toegevoegd zonder de blokken te veranderen.

## Mappen in de toolbox

```text
scilab/nodemcu_xcos/
  nodemcu_builder.sce          bouwt de bibliotheek (eenmalig / na wijzigingen)
  nodemcu_loader.sce           laadt de bibliotheek en het palet (elke sessie)
  HANDLEIDING.md, README.md    korte handleiding in de repository
  macros/                      interface functions + nodemcu_prepare_target()
  src/c/                       computational functions, HAL-interface, host-HAL
  etc/nodemcu_palette.sce      palet "NodeMCU HIL"
  examples/                    voorbeeldscripts die diagrammen opbouwen
  target/esp32/                PlatformIO-project voor het board
    src/main.cpp               ISR + modeltaak + streaming van scope-signalen
    src/nodemcu_hal_esp32.cpp  HAL op workspace/libraries
    src/xcos_model_glue.c      brug naar de gegenereerde superblock-functie
    src/scicos_std_blocks.c    standaard Xcos-blokken voor de ESP32
    src/scicos_rt_shim.c       minimale scicos-runtime voor de ESP32
    include/, generated/       gevuld door nodemcu_prepare_target()
  target/host_test/            pc-tests zonder board
scilab/codegen/                hier zet je de uitvoer van de codegeneratie (genegeerd door git)
```
