# NodeMCU HIL — Xcos-blokbibliotheek voor het RTSW-board

Opzet (V0.1) van een Xcos-palet waarmee je een regeling in Scilab/Xcos tekent,
op de pc simuleert, en daarna als C-code op de ESP32 (NodeMCU) van het
RTSW-board draait. De uitvoering op het board wordt getriggerd door een externe
klokgenerator op een digitale ingang (hardware-interrupt).

## Blokken

| Blok          | Hardware (workspace/libraries)  | Poorten                         | Parameters                                   |
|---------------|---------------------------------|---------------------------------|----------------------------------------------|
| `NODEMCU_CLK` | digitale ingang (J11) of interne timer | 1 activatie-uitgang      | periode T, ingangsbit (0..5), flank, klokbron (0 = ingang, 1 = timer) |
| `NODEMCU_ADC` | MCP3208 (`adc_lib`)             | uit: n spanningen [V]           | kanalen (0..7)                               |
| `NODEMCU_ENC` | LS7366R (`qc_lib`)              | uit: positie                    | kanaal (0..1), schaalfactor, reset bij start |
| `NODEMCU_DI`  | J11 pin 1,6,2,7,3,8 = GPIO 36,39,34,35,32,33 (`dio_lib`, gebufferd 0-5 V) | uit: n × 0/1 | bits (0..5)                |
| `NODEMCU_DAC` | 2× MCP4922 (`dac_lib`)          | in: n spanningen [V], begrensd ±10 V | kanalen (0..3)                          |
| `NODEMCU_DO`  | GPIO 25,26,27,14,12,13 (`dio_lib`) | in: n waarden               | bits (0..5), drempel                         |
| `NODEMCU_PWM` | J9 pin 1,6,2,7,3,8 (`pwm_lib`)    | in: n waarden                   | bits (0..5), waarde voor 100 %, PWM-frequentie, max. duty |
| `NODEMCU_HBRIDGE` | H-brug op J9 (`pwm_lib`)     | in: snelheid, teken = richting  | type (L298N / IBT-4 / IBT-2), bits, waarde voor 100 %, PWM-frequentie, max. duty |
| `NODEMCU_GEN` | geen (rekent op de klok)        | uit: golfvorm [V]               | sinus/blok/driehoek/zaagtand, A, f, offset, fase, T |
| `NODEMCU_PARAM` | geen (live parameter)         | uit: p of p·u                   | naam, begin, min, max, modus; live te zetten vanuit Scilab |
| `NODEMCU_COMM`  | geen (configuratie)           | geen                            | live verbinding: USB / WiFi-netwerk / hotspot, SSID, wachtwoord, poort, streamfrequentie |

Alle I/O-blokken hebben een activatie-ingang. Bij het einde van een run gaan
DAC-kanalen naar 0 V en digitale uitgangen laag (veilige toestand).

## Architectuur

```
            Xcos-diagram (pc)
 ┌──────────────────────────────────────────────────┐
 │  NODEMCU_CLK ──activatie──▶ ┌──────────────────┐ │
 │                             │ superblock "HIL" │ │
 │                             │ ADC/ENC/DI ──▶   │ │
 │                             │   regelaar ──▶   │ │
 │                             │   DAC/DO         │ │
 │                             └──────────────────┘ │
 └──────────────────────────────────────────────────┘
        │ simuleren                     │ Code generation (superblock)
        ▼                               ▼
 src/c/nodemcu_*.c                 HIL.c  ──nodemcu_prepare_target()──▶ target/esp32
 + nodemcu_hal_sim.c (loopback)    + src/c/nodemcu_*.c
                                   + nodemcu_hal_esp32.cpp ──▶ adc_lib, dac_lib, qc_lib, dio_lib
                                   + main.cpp: GPIO-ISR ─semafoor─▶ ModelTask ─▶ één modelstap
```

Drie lagen:

1. **Interface functions** (`macros/NODEMCU_*.sci`) — dialoog, parametercontrole,
   poorten. Parameters gaan via `ipar`/`rpar` naar de C-code.
2. **Computational functions** (`src/c/nodemcu_*.c`, scicos type 4) — één
   bronbestand per blok, gebruikt op de pc én op de ESP32. Ze praten alleen met
   de C-interface in `src/c/nodemcu_hal.h`.
3. **HAL** — `nodemcu_hal_sim.c` op de pc (loopback: ADC k ← DAC k, DI k ← DO k,
   encoder k ← integraal van DAC k), `target/esp32/src/nodemcu_hal_esp32.cpp`
   op het board (de bestaande C++-klassen uit `workspace/libraries`).

### Timing: van interrupt naar Xcos-event

- In Xcos is de klok een gewone activatiebron. `NODEMCU_CLK` is intern een
  superblock met een `SampleCLK`, zodat het diagram op de pc simuleert met de
  nominale periode.
- Op de ESP32 bestaat het klokblok niet als code. `main.cpp` hangt een
  interrupt aan de ingestelde digitale ingang. De ISR geeft alleen een binaire
  semafoor vrij (zoals `ClockInterruptHandler` in de ControlLoop-voorbeelden);
  `ModelTask` (hoge prioriteit, core 1) wacht daarop en roept per interrupt één
  modelstap aan (flag 1 + flag 2 van de gegenereerde superblock-functie).
- De modeltijd is `k × nominale periode`; de echte tijdbasis is de klokgenerator.
- Duurt een stap langer dan de periode, dan start de volgende stap te laat.
  Komt er tijdens één stap nóg een interrupt bij terwijl de semafoor al op 1
  staat, dan gaat die verloren: een overrun. Die worden geteld; na 10 overruns achter
  elkaar stopt het model en gaat het board naar de veilige toestand.
  Console: `s` = statistieken (incl. maximale staptijd), `q` = stoppen.

### Waarom codegeneratie op de ESP32 (en niet HIL via de seriële poort)

Met een hardwareklok als trigger moet de hele lus (lezen → rekenen → schrijven)
binnen één klokperiode op het board gebeuren; een round-trip over USB-serieel
heeft milliseconden jitter. Daarom draait het gegenereerde model op de ESP32.
Een seriële HIL-variant (pc rekent, board doet alleen I/O) blijft mogelijk als
extra HAL-implementatie op de pc, zonder de blokken te veranderen.

## Werkwijze

Voor een uitgebreide stap-voor-stap uitleg zie [HANDLEIDING.md](HANDLEIDING.md).

1. In Scilab, vanuit deze map:
   ```
   exec nodemcu_builder.sce, -1;
   exec nodemcu_loader.sce, -1;
   xcos();
   ```
   Het palet **NodeMCU HIL** verschijnt in de palettenbrowser.
2. Teken het diagram: `NODEMCU_CLK` op het hoogste niveau, alle I/O-blokken en
   de regelaar in één superblock (alleen een activatie-ingang, geen
   datapoorten). Simuleer op de pc.
3. Rechtsklik op de superblock → **Code generation**, in een eigen map (niet
   deze toolboxmap). Noteer de map en de naam.
4. In Scilab:
   ```
   importXcosDiagram("mijn_regeling.zcos");
   nodemcu_prepare_target(scs_m, "<codegen-map>", "<superblock-naam>");
   ```
5. Bouwen en flashen:
   ```
   cd target/esp32
   pio run -t upload && pio device monitor
   ```

## Status

Getest met Scilab 2027.0.0 en PlatformIO (pioarduino, `esp32doit-devkit-v1`):
- de bibliotheek bouwt en laadt; alle 9 voorbeelden bouwen en simuleren
  (`examples/generate_all_examples.sce`);
- codegeneratie (ook zonder dialoog met `nodemcu_codegen`) → het model draait
  op de pc met de simulatie-HAL (`target/host_test/run_tests.sh`) en het
  ESP32-project bouwt ermee, voor beide klokbronnen en alle drie de
  verbindingen (USB, WiFi-netwerk, hotspot);
- de ESP32-versies van de standaardblokken geven dezelfde uitkomsten als die
  van Scilab (6150 vergelijkingen);
- de live verbinding (bridge in demo-modus ⇄ Scilab, `nodemcu_live`,
  `nodemcu_set`) werkt.

Nog niet gedaan: draaien op het echte board, en WiFi in de praktijk.

TODO:
- Iconen in `images/` en help-pagina's per blok.
- Telmodus van de encoder (`MODE_QC_1/2/4`) als blokparameter.
- Meer standaardblokken voor de ESP32 (bijv. DOLLAR, LOGICAL_OP, RELATIONALOP).

## Mappen

```
nodemcu_builder.sce,
nodemcu_loader.sce           bouwen/laden in Scilab
macros/                      interface functions + Scilab-functies (nodemcu_codegen,
                             nodemcu_prepare_target, nodemcu_live, nodemcu_wifi, ...)
src/c/                       computational functions, HAL-interface, host-HAL,
                             parametertabel
tools/nodemcu_bridge.py      brug USB-serieel <-> TCP voor de live verbinding
examples/                    9 voorbeelden + generate_all_examples.sce
tests/                       testmodel per in- en uitgangsdevice + generate_all_tests.sce
etc/nodemcu_palette.sce      palet "NodeMCU HIL"
images/                      (TODO) iconen
target/esp32/                PlatformIO-project voor het board
  src/main.cpp               klok (ISR of timer), modeltaak, streaming,
                             commando's, WiFi, OLED
  src/nodemcu_hal_esp32.cpp  HAL op workspace/libraries
  src/xcos_model_glue.c      brug naar de gegenereerde superblock-functie
  src/scicos_rt_shim.c       minimale scicos-runtime voor de ESP32
  src/scicos_std_blocks.c    standaard Xcos-blokken voor de ESP32
  include/, generated/       gevuld door nodemcu_prepare_target()
target/host_test/            pc-tests (standaardblokken vs. Scilab, model-harness)
```

## Live verbinding met Scilab

Tijdens het draaien de scope-signalen in Scilab bekijken en parameters
(NODEMCU_PARAM-blokken) veranderen:

```
~/.platformio/penv/bin/python tools/nodemcu_bridge.py      # of --demo zonder board
```
```scilab
nodemcu_live()             // grafieken, waarden (gemiddeld over 0,5 s) + schuifregelaars en invulvelden
nodemcu_set("Kp", 0.5)
nodemcu_save_params("pid_goed.txt")   // of de knoppen Opslaan en Laden in nodemcu_live
nodemcu_load_params("pid_goed.txt")
```
Of via WiFi, zonder bridge:
```scilab
nodemcu_wifi("hotspot")            // of nodemcu_wifi("netwerk", "<naam>", "<wachtwoord>")
// bouwen en flashen, pc verbinden met de hotspot "NodeMCU-HIL"
nodemcu_connect("192.168.4.1")     // bij "netwerk": het IP-adres van het OLED-display
nodemcu_live()
```
Zie de documentatie, hoofdstuk "Live verbinding met Scilab".
