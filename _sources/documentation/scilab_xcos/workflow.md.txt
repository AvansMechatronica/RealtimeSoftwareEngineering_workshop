# Werkwijze: van diagram tot board

Elke stap schrijft naar een eigen plek. Houd dat overzicht vast, dan voorkom je de meeste fouten.

![Werkwijze: vier stappen en de bestanden per stap](../../images/xcos_werkwijze.svg)

| Stap | Gereedschap | Leest | Schrijft |
| --- | --- | --- | --- |
| 1. Tekenen en simuleren | Xcos | palet NodeMCU HIL | `mijn_regeling.zcos` |
| 2. Code genereren | Xcos | de superblock | `scilab/codegen/HIL/` (`HIL.c`, `HIL_c.sci`, ...) |
| 3. Target klaarzetten | Scilab-console | `.zcos` + `scilab/codegen/HIL/` | `target/esp32/generated/`, `target/esp32/include/` |
| 4. Bouwen en flashen | PlatformIO | `target/esp32/` | het board |

Na elke wijziging in het diagram doe je stap 2, 3 en 4 opnieuw.

## Stap 1: diagram tekenen en simuleren

De opbouw is altijd hetzelfde:

![Opbouw van een HIL-diagram: klok, superblock en scopes](../../images/xcos_opbouw.svg)

1. Zet één **NODEMCU_CLK** op het hoogste niveau. Stel de periode `T`, de klokbron (digitale ingang of interne timer) en bij een digitale ingang de ingangsbit en de flank in. Zet er desgewenst een **NODEMCU_COMM** naast om de [live verbinding](live.md) te kiezen.
2. Maak één **superblock** ([`SUPER_f`](https://help.scilab.org/SUPER_f)). Zet daarin een activatie-ingang (`CLKINV_f`), alle NODEMCU-I/O-blokken en de regelaar.
3. Verbind de activatie-ingang met de activatie-ingang (bovenkant) van elk blok dat er een heeft: alle NODEMCU-blokken, `DLR`, `Counter`, ... Gebruik `CLKSPLIT_f` om een activatie te splitsen. Blokken zonder activatie-ingang (Gain, Sum, Saturation, Mux) erven de activatie vanzelf.
4. De superblock krijgt **geen data-ingangen**: alle metingen komen uit NODEMCU-blokken.
5. Wil je een signaal zien, geef de superblock dan een **data-uitgang** (`OUT_f`) en verbind die buiten de superblock met een `CSCOPE`. Activeer de scope ([`CSCOPE`](https://help.scilab.org/CSCOPE)) met dezelfde klok.
6. Zet parameters (periode `T`, `Kp`, `Ki`, ...) in de **context** van het diagram (*Simulatie → Context instellen*) en gebruik die namen in de blokken; zie [De context](#de-context-parameters-op-een-plek).

### De context: parameters op één plek

De **context** is een klein Scilab-script dat bij het diagram hoort. Je opent het via *Simulatie → Context instellen* (Engelse versie: *Simulation → Set Context*). Elke variabele die je daar maakt, kun je in elk blokdialoog als waarde gebruiken, ook in de blokken binnen de superblock.

Zo ziet de context van voorbeeld 2 eruit:

```scilab
T        = 0.002;   // klokperiode [s] (500 Hz)
clk_bit  = 0;       // DI-bit van de klokgenerator
clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang
verbinding = 0;     // live verbinding: 0 = USB, 1 = WiFi-netwerk, 2 = hotspot
Kp       = 0.2;
Ki       = 100;     // [1/s]
Kd       = 0;       // [s]
ref_test = 2;       // [V] testreferentie
```

In het dialoog van `NODEMCU_CLK` staat dan bij *Periode* gewoon `T`, en in het PID-blok staan formules met `Kp`, `Ki`, `Kd` en `T`. Het dialoog toont dus de **naam**, niet het getal; de waarde zie je in de context.

Waarom zo?

- **Eén plek om te wijzigen.** `T` wordt gebruikt door de klok, de PID-regelaar, de signaalgenerator en de teller van voorbeeld 4. Verander je `T` in de context, dan klopt alles in één keer. Vul je de periode los in het klokblok in, dan vergeet je makkelijk een van de andere blokken.
- **Rekenen mag.** De context is gewoon Scilab: `N = round(1/(2*f_blink*T));` (voorbeeld 4) of `w = 2*%pi*f;` mag allemaal.
- **Ook in een blokdialoog mag je rekenen**, bijv. `Kp + Ki*T` als parameter.

:::{tip}
- Na *OK* in de context rekent Xcos alle blokken opnieuw uit. Een fout in de context (typfout, onbekende variabele) geeft een melding bij de blokken die de variabele gebruiken.
- De waarden worden bij de codegeneratie als **getallen** in de C-code gezet. Wijzig je de context, genereer dan opnieuw code, zet het target opnieuw klaar en flash opnieuw. Wil je een waarde tijdens het draaien veranderen, gebruik dan een [NODEMCU_PARAM](blokken.md#nodemcu-param-live-instelbare-parameter)-blok.
- Een superblock kan een eigen context hebben (rechtermuisknop op de geopende superblock → *Context*), maar ziet ook de variabelen van het hoogste niveau. Zet alles bij voorkeur in de context van het hoogste niveau, zoals in de voorbeelden.
- Meer over Xcos: [Xcos-help](https://help.scilab.org/xcos).
:::

Simuleer daarna gewoon in Xcos. Er is dan geen hardware; de blokken gebruiken een eenvoudig model:

| Blok | Gedrag in de simulatie |
| --- | --- |
| ADC kanaal 0..3 | de vorige waarde van DAC-kanaal met hetzelfde nummer (loopback) |
| ADC kanaal 4..7 | 0 V |
| DI bit k | de vorige waarde van DO bit k (loopback) |
| DI bit k, bij een PWM-uitgang | 1 als de duty cycle 50 % of meer is |
| ENC kanaal 0 en 1, met NODEMCU_HBRIDGE | telt ook op met de H-brug: 100 % telt als 10 V. Eerste bit 0 of 1 hoort bij ENC 0, eerste bit 2 of 3 bij ENC 1 |
| ENC kanaal k | telt op met de spanning van DAC-kanaal k (grof integrerend motormodel) |
| GEN | precies dezelfde golfvorm als op het board |
| PARAM | de beginwaarde |

Wil je een realistischer procesmodel, pas dan `src/c/nodemcu_hal_sim.c` aan en bouw opnieuw met `nodemcu_builder.sce`.

## Stap 2: code genereren

Maak eerst een lege map voor de uitvoer van de codegeneratie. Dat kan gewoon in de Scilab-console, met [`mkdir`](https://help.scilab.org/mkdir) van Scilab. Vanuit de werkmap `scilab/nodemcu_xcos` (zie [Werkmap instellen](installatie.md#werkmap-instellen)) is het pad relatief:

```scilab
mkdir("../codegen/HIL");      // = scilab/codegen/HIL; maakt ook scilab/codegen aan
fullpath("../codegen/HIL")    // toont het volledige pad, handig voor het venster hieronder
```

Dit werkt op Linux en Windows hetzelfde. Bestaat de map al, dan doet `mkdir` niets.

1. Simuleer eerst één keer, zodat alle parameters uit de context zijn ingevuld.
2. Controleer dat de lege map uit het tabblad hierboven bestaat.
3. Rechtsklik op de superblock → *Superblock mask* → **Code generation**. In het venster:
   - **Name**: `HIL`
   - **Created files Path**: het volledige pad van de map van hierboven (de uitvoer van `fullpath`; op Windows mag `C:/Users/<jij>/...` met gewone schuine strepen).
   - **Other object files to link with**: op Linux leeg laten. Op Windows: de uitvoer van `fullpath("src/c/libnodemcu_xcos")` (zonder extensie), anders mislukt het linken met *undefined reference to `nodemcu_...`*.
4. Na OK maakt Xcos in die map onder andere:

   | Bestand | Inhoud | Gebruikt? |
   | --- | --- | --- |
   | `HIL.c` | het model als één type-4 blokfunctie `int HIL(scicos_block*, int flag)` | ja |
   | `HIL_c.sci` | de parameters en begintoestand van dat blok (`rpar`, `ipar`, `opar`, `z`, `oz`) | ja, wordt omgezet naar C |
   | `HIL_void_io.c` | lege actuator/sensor-functies | ja |
   | `HIL_Cblocks.c` | eigen C-blokken (meestal leeg) | ja |
   | `HIL_standalone.c`, `HIL_act_sens_events.c` | een pc-programma met eigen hoofdlus | nee, `main.cpp` neemt dit over |
   | `loader.sce`, `cleaner.sce`, `libHIL.so` (Windows: `libHIL.dll`) | het gegenereerde blok voor Xcos op de pc | nee |

5. Xcos vervangt in het open diagram de superblock door het gegenereerde blok. **Sla het diagram daarna niet op** over je origineel, anders ben je de bewerkbare superblock kwijt.

### Stap 2 en 3 in één keer, zonder dialoog

Met `nodemcu_codegen` doe je de codegeneratie én het klaarzetten in één commando, zonder het venster van Xcos. De kans op een verkeerde map of naam is dan kleiner:

```scilab
importXcosDiagram("examples/example2_pid_adc_dac.zcos");   // of het pad naar je eigen diagram
nodemcu_codegen(scs_m, "../codegen/HIL", "HIL")
```

De paden zijn relatief ten opzichte van de werkmap `scilab/nodemcu_xcos`; `nodemcu_codegen` maakt de map `../codegen/HIL` zelf aan als die nog niet bestaat. Een volledig pad mag ook.


Het diagram zelf blijft daarbij ongewijzigd (de superblock wordt niet vervangen). Ga daarna direct naar stap 4.

## Stap 3: target klaarzetten

Met het **originele** diagram, in de Scilab-console:

```scilab
importXcosDiagram("examples/example2_pid_adc_dac.zcos");   // maakt de variabele scs_m
nodemcu_prepare_target(scs_m, "../codegen/HIL", "HIL")
```


- Het tweede argument is de map uit stap 2, het derde de naam uit stap 2. Die moeten **exact** overeenkomen met de bestandsnamen (`HIL.c`, `HIL_c.sci`).
- Optioneel vierde argument: de streamfrequentie van de scope-signalen in Hz. Zonder dat argument geldt de waarde uit het blok NODEMCU_COMM, of anders 100 Hz.

[`importXcosDiagram`](https://help.scilab.org/importXcosDiagram) leest het diagram in als de variabele `scs_m` ([`scicos_diagram`](https://help.scilab.org/scicos_diagram)). `nodemcu_prepare_target` doet daarna het volgende:

1. zoekt `NODEMCU_CLK` in het diagram en schrijft `include/nodemcu_target_config.h` (klokbron, ingangsbit, flank, periode, modelnaam, grootte van de superblock-uitgangen);
1. zoekt een eventueel `NODEMCU_COMM` en schrijft `include/wifi_config.h` (USB, WiFi-netwerk of hotspot);
2. leest `HIL_c.sci` en schrijft de parameters en begintoestand naar `generated/hil_model_data.c`;
3. kopieert de scicos-headers uit je Scilab-installatie naar `include/`;
4. kopieert `HIL.c`, `HIL_Cblocks.c` en `HIL_void_io.c` naar `generated/`.

## Stap 4: bouwen en flashen

::::{tab-set}
:::{tab-item} Linux (Ubuntu)
:sync: linux

```bash
cd ~/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos/target/esp32
~/.platformio/penv/bin/pio run -t upload
~/.platformio/penv/bin/pio device monitor
```
:::
:::{tab-item} Windows
:sync: windows

```bat
cd %USERPROFILE%\RealtimeSoftwareEngineering_workshop\scilab\nodemcu_xcos\target\esp32
%USERPROFILE%\.platformio\penv\Scripts\pio.exe run -t upload
%USERPROFILE%\.platformio\penv\Scripts\pio.exe device monitor
```

In de terminal van VS Code (met PlatformIO) is `pio` meestal al bekend; dan volstaat `pio run -t upload`.
:::
::::

Of open de map `target/esp32` in VS Code met PlatformIO en gebruik de knoppen *Build* en *Upload*. Het project gebruikt het platform [pioarduino](https://github.com/pioarduino/platform-espressif32); de instellingen staan in `platformio.ini` (zie de [PlatformIO-documentatie](https://docs.platformio.org/en/latest/projectconf/index.html)).

## Stap 5: draaien

1. Flash het model en open de seriële monitor (115200 baud). Je ziet bijvoorbeeld:
   ```text
   > NodeMCU HIL runtime (Xcos)
   > klok-interrupt op DI bit 0 (J11, GPIO 36), nominaal 1000 us
   ```
   Bij klokbron 1 staat er `> klok: interne timer, periode 2000 us` en draait het model meteen. Dat is de standaard.
2. Bij klokbron 0: sluit de klok aan, bijv. de klokgenerator van het shield **J6 pin 7 (1 kHz)** op **J11 pin 1 (DI-bit 0)** (zie [Klokbron aansluiten](blokken.md#klokbron-aansluiten)). Elke klokpuls voert nu één modelstap uit. Het blauwe ledje op de ESP32 knippert dan rustig (1× per seconde) en het OLED-display toont de gemeten frequentie; die moet `1/T` zijn. Knippert het ledje snel, dan komen er geen klokpulsen binnen (zie [Heartbeat-led](realtime.md#heartbeat-led)).
3. Commando's in de seriële monitor (typ het commando en druk op Enter):

   | Commando (+ Enter) | Actie |
   | --- | --- |
   | `s` | statistieken: interrupts, stappen, overruns, langste staptijd, verloren scope-samples |
   | `p` | streamen van scope-signalen aan/uit |
   | `q` | model stoppen: DAC naar 0 V, digitale uitgangen laag |
   | `list` / `get Kp` / `set Kp 0.5` | live parameters (NODEMCU_PARAM) bekijken en veranderen |

   Elk commando sluit je af met Enter. Live meekijken en parameters met schuifregelaars veranderen kan ook vanuit Scilab: zie [Live verbinding met Scilab](live.md).

Meer over timing, overruns en het bekijken van signalen staat in [Realtime-gedrag en scopes](realtime.md).

## Testen op de pc zonder board

Na stap 3 kun je het gegenereerde model op de pc draaien, met de simulatie-HAL:

::::{tab-set}
:::{tab-item} Linux (Ubuntu)
:sync: linux

```bash
cd ~/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos/target/host_test
SCILAB=~/scilab ./run_tests.sh
```

Dit vergelijkt eerst de standaardblokken voor de ESP32 met die van Scilab, en draait daarna 3000 stappen van je model en print de superblock-uitgangen.
:::
:::{tab-item} Windows
:sync: windows

Het testscript is een bash-script dat met `gcc` compileert. Gebruik daarvoor **Git Bash** ([git-scm.com](https://git-scm.com/download/win)) of **MSYS2** ([msys2.org](https://www.msys2.org/)) met gcc in het `PATH`:

```bash
cd ~/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos/target/host_test
./run_tests.sh
```

Op Windows wordt alleen het tweede deel uitgevoerd: 3000 stappen van je model met de uitgangen. De vergelijking van de standaardblokken met Scilab (deel 1) gebruikt de Linux-bibliotheken van Scilab en wordt overgeslagen.
:::
::::

Zo zie je of de gegenereerde code en de koppeling werken voordat je flasht.
