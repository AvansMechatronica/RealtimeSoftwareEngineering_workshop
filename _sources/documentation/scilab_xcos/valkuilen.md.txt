# Tips en valkuilen

Deze pagina verzamelt de problemen die in de praktijk zijn tegengekomen, met de oorzaak en de oplossing.

## Code genereren

### Genereer nooit in de toolboxmap

Xcos schrijft bij de codegeneratie altijd een `loader.sce`, `cleaner.sce` en `lib<naam>.so` in de gekozen map. Kies je `scilab/nodemcu_xcos` zelf, dan staan daar daarna bestanden die niets met de toolbox te maken hebben. Een `exec loader.sce` laadt dan het gegenereerde blok in plaats van de toolbox, met meldingen als:

```text
Link failed for dynamic library '.../libtestje.so'.
undefined symbol: dsslti4
```

of zelfs een crash van Scilab (*Segmentation fault* in `dlopen`).

**Oplossing:** genereer altijd in een eigen map, bijvoorbeeld `scilab/codegen/HIL` (die map wordt door git genegeerd). Gebruik voor de toolbox alleen `nodemcu_builder.sce` en `nodemcu_loader.sce`. Staan er toch vreemde `loader.sce`, `cleaner.sce` of `lib*.so` in de toolboxmap, gooi ze dan weg.

### Map en naam moeten exact kloppen

Tip: gebruik [`nodemcu_codegen`](workflow.md#stap-2-en-3-in-een-keer-zonder-dialoog), dan geef je map en naam maar één keer op.


```text
nodemcu_prepare_target: .../HIL.c of .../HIL_c.sci niet gevonden.
Klopt de map en de naam uit de codegeneratie?
```

Het derde argument van `nodemcu_prepare_target` is het **begin van de bestandsnamen** in de codegeneratiemap. Heet het bestand `dac_dac_test.c`, dan is de naam `dac_dac_test`, niet `adc_dac_test`. Controleer met `ls` (of `dir`) wat er werkelijk in de map staat.

Bestaat de map niet meer, dan moet je eerst opnieuw code genereren: `nodemcu_prepare_target` maakt zelf geen code, het pakt alleen op wat Xcos heeft gemaakt.

### Sla het diagram niet op na de codegeneratie

Xcos vervangt bij de codegeneratie de superblock door het gegenereerde blok. Sla je daarna op, dan is je bewerkbare superblock weg. Sluit het diagram zonder opslaan, of bewaar het onder een andere naam.

### Simuleer vóór je code genereert

Parameters die uit de context komen (`T`, `Kp`, ...) worden pas ingevuld als het diagram geëvalueerd is. Simuleer daarom één keer voordat je via het menu (*Code generation*) code genereert, anders staan er standaardwaarden in de gegenereerde code. `nodemcu_codegen` evalueert de parameters zelf.

### Na elke wijziging: stap 2, 3 en 4 opnieuw

Het board draait de code die bij de laatste `nodemcu_prepare_target` is klaargezet. Pas je het diagram aan, dan moet je opnieuw code genereren, klaarzetten en flashen.

## Mappen en bestanden

| Map | Weggooien? |
| --- | --- |
| `scilab/codegen/<naam>/` | Ja, wordt opnieuw gemaakt bij de codegeneratie |
| `target/esp32/generated/*.c` | Ja, wordt opnieuw gemaakt door `nodemcu_prepare_target` |
| `target/esp32/generated/` zelf | **Nee**, laat de map (met `README.md`) staan; `nodemcu_prepare_target` schrijft erin |
| `target/esp32/.pio/` | Ja, PlatformIO bouwt alles opnieuw |
| `target/host_test/` | Nee, dit zijn de pc-tests |
| `macros/*.bin`, `src/c/*.so`, `src/c/loader.sce` | Ja, worden opnieuw gemaakt door `nodemcu_builder.sce` |

## Scilab

### Scilab crasht na opnieuw bouwen

Na een wijziging in `src/c/` bouw je opnieuw met `nodemcu_builder.sce`. Laad je daarna in **dezelfde sessie** opnieuw, dan kan het vervangen van een al geladen gedeelde bibliotheek Scilab laten crashen. **Herstart Scilab** na het bouwen.

### "Invalid index" of "Error while calling block NODEMCU_..."

Scilab gebruikt dan nog een oude versie van de blokken uit het geheugen (bijv. na een update van de toolbox), terwijl het diagram al nieuwe parameters heeft. Voer `nodemcu_builder.sce` uit, herstart Scilab en laad met `nodemcu_loader.sce`. `generate_all_examples.sce` laadt de blokken zelf altijd opnieuw.

### "Wrong type ... %Block_o_s" of andere fouten in eigen scripts

Een Xcos-blok (`Block`) kun je in Scilab niet vergelijken met `[]` (`if blk == [] then`). Houd in plaats daarvan een index of een vlag bij.

### Vectoren en de juiste blokvariant

Sommige oude blokken werken alleen op scalars. `GAINBLK_f` geeft bij een vector *"Block has connected output port with incompatible size"*; gebruik `GAINBLK`. De oude `_f`-varianten (`CONST_f`, `GAIN_f`, `GAINBLK_f`, `SUM_f`) werken bovendien niet op de ESP32; zie de [tabel met standaardblokken](blokken.md#standaard-xcos-blokken-op-de-esp32).

### Scopes in de superblock

Zet geen scopes ín de superblock: die worden meegegenereerd en hebben op de ESP32 geen betekenis. Geef de superblock een data-uitgang en zet de scope erbuiten.

## Op het board

### Klokfrequentie past niet bij T

Dit kan alleen bij klokbron 0 (digitale ingang); met klokbron 1 (interne timer) maakt de ESP32 zelf de klok met precies `T`. Het OLED-display (en `s` in de seriële monitor) toont de gemeten klokfrequentie. Die moet gelijk zijn aan `1/T` uit je context: 1 kHz bij `T = 0.001`. Staat de kabel op een andere pin van J6, pas dan `T` aan en genereer opnieuw.

### Interrupts blijven 0

Herkenbaar aan het snel knipperende ledje op de ESP32 en "geen klok!" op het display.

- Klokgenerator niet aangesloten of uit.
- Verkeerde DI-bit in `NODEMCU_CLK` (de bit, niet het GPIO-nummer).
- Verkeerde pin: de klok moet op de J11-pin van de gekozen DI-bit staan (DI-bit 0 = J11 pin 1), zie [Klokbron aansluiten](blokken.md#klokbron-aansluiten).
- Bij de klokgenerator van het shield: zit de kabel op de goede pin van J6 (1 kHz = pin 7)? Een open ingang leest door de pull-down altijd 0.
- Geen kabel bij de hand? Kies in `NODEMCU_CLK` klokbron 1 (interne timer).
- Externe functiegenerator: een blokgolf van 0–5 V of 0–3,3 V; geen negatieve spanningen.

### Crash bij de start: *Guru Meditation Error ... StoreProhibited*

Het board herstart direct nadat de klok start, met in de seriële monitor *Core 1 panic'ed (StoreProhibited)*. Oorzaak: de door Xcos gegenereerde code reserveert bij de initialisatie ook geheugen van 0 bytes (voor blokken zonder in- of uitgangen). Op de pc gaat dat goed, maar op de ESP32 geeft `malloc(0)` `NULL`; de initialisatie stopt dan halverwege en de eerste modelstap schrijft via een ongeldige pointer.

**Oplossing:** `nodemcu_prepare_target` zet daarom `#include "nodemcu_codegen_compat.h"` bovenaan het gegenereerde `<naam>.c`. Voor de zekerheid controleert ook PlatformIO bij elke build of die regel erin staat (`target/esp32/check_generated.py`) en vult hem anders aan. Dat vangt een Scilab-sessie op die nog een oude versie van de toolbox gebruikt. Bouw na een update van de toolbox wel altijd opnieuw met `nodemcu_builder.sce` en herstart Scilab.

Zie je zo'n crash bij een ander probleem, zet het adres achter `PC` dan om naar een regel in de code:

```bash
~/.platformio/packages/toolchain-xtensa-esp32/bin/xtensa-esp32-elf-addr2line -pfiaC -e .pio/build/nodemcu_hil/firmware.elf 0x400da10a
```

### Veel overruns

De klok is te snel of het model te zwaar. Verlaag de klokfrequentie (en `T` in de context!), lees minder ADC-kanalen of vereenvoudig de regelaar. Zie [Timingbudget](realtime.md#timingbudget).

### `undefined reference to <functie>` bij `pio run`

Het diagram gebruikt een standaard Xcos-blok waarvoor nog geen ESP32-versie bestaat. Vervang het door een ondersteund blok (zie de [tabel](blokken.md#standaard-xcos-blokken-op-de-esp32)) of voeg een implementatie toe ([Uitbreiden](uitbreiden.md)).

### `nodemcu_target_config.h: No such file` bij `pio run`

`nodemcu_prepare_target` is nog niet (goed) uitgevoerd.

### Geen grafieken in Teleplot

De seriële monitor van PlatformIO heeft de poort nog open, of streamen staat uit (commando `p`). Kijk ook of de superblock wel data-uitgangen heeft.

### Motor blijft draaien na stoppen

Haal je de klok weg, dan stopt het model níet; gebruik `q` (DAC naar 0 V, digitale uitgangen en PWM laag). Heeft de versterker een enable-ingang, stuur die dan met een `NODEMCU_DO` aan: die gaat bij stoppen laag.

### Motor op een L298N draait altijd op volle snelheid

De jumper van ENA zit nog op de module. Haal hem weg en sluit ENA aan op de eerste bit van `NODEMCU_HBRIDGE` (zie [Aansluiten](../libraries/pwm_lib.md#l298n-module)).

### Motor bromt maar draait niet

De duty cycle is te laag om de wrijving te overwinnen, of de spanning over de motor is te laag door het verlies in de L298N. Verhoog de duty cycle of de voedingsspanning, of probeer een lagere PWM-frequentie.

### `DO-bit ... wordt door meer dan één blok aangestuurd`

Een bit van `NODEMCU_PWM` of `NODEMCU_HBRIDGE` staat ook in een ander blok. Geef elk blok eigen bits; er zijn er zes.

### `Connection reset` of steeds "Verbinding weg; opnieuw verbinden"

Het board is herstart. Dat gebeurt bij het flashen, de EN-knop en vaak ook bij het openen van de seriële monitor. Scilab verbindt dan zelf opnieuw; parameters staan daarna weer op hun beginwaarde.

Herstart het board **vanzelf**, vraag dan de oorzaak op met `nodemcu_send("s")` (antwoord verschijnt in `nodemcu_live`) of `s` in de seriële monitor. De regel `laatste start:` meldt bijvoorbeeld `BROWNOUT` (voeding of USB-kabel te zwak) of `CRASH`.

## Linux en Windows

::::{tab-set}
:::{tab-item} Linux (Ubuntu)
:sync: linux

- **Geen toegang tot `/dev/ttyUSB0`** (*Permission denied* bij flashen of in de bridge): voeg jezelf toe aan de groep `dialout` en meld opnieuw aan (`sudo usermod -a -G dialout $USER`).
- **De poort verdwijnt direct na het aansluiten**: het pakket `brltty` claimt CH340-chips; verwijder het met `sudo apt remove brltty`.
- **`haveacompiler()` geeft `F`**: installeer `build-essential`.
- **Paden**: `~` werkt in Scilab-paden. Krijg je *"file not found"* bij een relatief pad, controleer dan met `pwd()` of Scilab in `scilab/nodemcu_xcos` staat (zie [Werkmap instellen](installatie.md#werkmap-instellen)).
:::
:::{tab-item} Windows
:sync: windows

- **Geen COM-poort zichtbaar**: installeer het stuurprogramma van de USB-chip op het board (CP210x of CH340).
- **`haveacompiler()` geeft `F`**: installeer Visual Studio (C++) of de MinGW-toolbox, zie [Installatie](installatie.md#c-compiler).
- **Paden in Scilab**: gebruik gewone schuine strepen, `"C:/Users/<jij>/..."`. Backslashes werken ook, maar zijn foutgevoeliger.
- **Paden met spaties of OneDrive**: kunnen het bouwen van de bibliotheek of de codegeneratie laten mislukken. Zet de repository bijvoorbeeld in `C:\Users\<jij>\RealtimeSoftwareEngineering_workshop`.
- **Bouwen mislukt met "permission denied" op `libnodemcu_xcos.dll`**: de bibliotheek is nog geladen in Scilab. Herstart Scilab en bouw opnieuw.
- **`undefined reference to nodemcu_adc`** (of een andere `nodemcu_...`) bij de codegeneratie: Windows moet bij het linken al weten waar de functies van de toolbox staan. `nodemcu_codegen` regelt dat zelf; gebruik je het menu *Code generation*, vul dan het veld *Other object files to link with* in (zie [stap 2](workflow.md#stap-2-code-genereren)).
- **`libnodemcu_xcos.a niet gevonden`** (of `.lib`): de toolbox is met een andere compiler gebouwd dan je nu gebruikt. Voer `nodemcu_builder.sce` en `nodemcu_loader.sce` opnieuw uit.
- **Bridge**: als de Windows-firewall vraagt of Python netwerktoegang mag hebben, sta *privé-netwerken* toe; de bridge luistert alleen op `127.0.0.1`.
- **`run_tests.sh`**: draai het in Git Bash of MSYS2; de vergelijking met de Scilab-blokken (deel 1) wordt op Windows overgeslagen.
:::
::::

## WiFi

- **eduroam werkt niet** (persoonlijke login, WPA2-Enterprise, en geen verkeer tussen apparaten). Ook andere schoolnetwerken laten vaak geen verkeer tussen apparaten toe: gebruik dan de hotspot van de ESP32 (`verbinding = 2` in het blok NODEMCU_COMM, of `nodemcu_wifi("hotspot")`).
- Met WiFi aan: zet de klok niet op DI-bit 0/1 (GPIO 36/39), maar gebruik de interne timer of DI-bit 2..5. Zie [Live verbinding met Scilab](live.md#wifi-instellen).
- Na een andere keuze (NODEMCU_COMM of `nodemcu_wifi(...)`) moet je altijd opnieuw klaarzetten, bouwen en flashen.

## Simulatie op de pc versus het board

- Het simulatiemodel van de HAL is een **loopback**, geen echt proces: ADC k leest de vorige DAC k-waarde, de encoder integreert de DAC-spanning. Een regelaar die in de simulatie stabiel is, hoeft dat op de echte opstelling niet te zijn.
- In de simulatie is de tijd exact; op het board bepaalt de klok de tijd. Een klok op de ingang die 2 % te snel loopt, verandert de integrator- en differentiatorwerking met 2 %. Met klokbron 1 (interne timer) speelt dit niet.
- Alleen **discrete** blokken werken op het board. Continue blokken (integrator `1/s`, `CLR`, `PID` uit het standaardpalet) simuleren wel, maar geven geen bruikbare code. Discretiseer zelf (bijv. met de PID-formule in [Blokreferentie](blokken.md#discrete-pid-als-een-dlr-blok)).

## Regelaars

- **[Anti-windup](https://en.wikipedia.org/wiki/Integral_windup)**: een PID als één `DLR` heeft geen anti-windup. Loopt de stuurspanning in de begrenzer, dan blijft de integrator oplopen. Houd `Ki` bescheiden of bouw de integrator apart op met een `DLR` `1/(z-1)` en een terugkoppeling van het begrensde signaal.
- **Teken van de terugkoppeling**: controleer in de simulatie en met de motor los of de regelaar de goede kant op stuurt.
- **Begin voorzichtig**: lage versterkingen, kleine referentiestap, noodstop binnen handbereik.

## Git

De `.gitignore`-bestanden zorgen dat alleen broncode wordt gecommit. Gegenereerde bestanden (`scilab/codegen/`, `generated/*.c`, gekopieerde headers, `.pio/`, `macros/*.bin`) horen niet in git: ze worden steeds opnieuw gemaakt en verschillen per computer.
