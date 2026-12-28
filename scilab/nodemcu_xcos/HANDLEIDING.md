# Handleiding: een realtime HIL-regeling bouwen met de NodeMCU-blokken in Xcos

Deze handleiding laat stap voor stap zien hoe je met het palet **NodeMCU HIL**
een regeling tekent in Xcos, die op de pc simuleert en daarna op de ESP32
(NodeMCU) van het RTSW-board laat draaien, getriggerd door de klokgenerator.
Voor de achtergrond (architectuur, ontwerpkeuzes) zie [README.md](README.md).

> **Status:** getest op Ubuntu met Scilab 2027.0.0 (simulatie, codegeneratie,
> pc-test en ESP32-build); nog niet op het echte board. Zie
> [Bekende beperkingen](#8-bekende-beperkingen).
>
> **Windows:** de paden en commando's hieronder zijn voor Linux (Ubuntu). De
> uitgebreide documentatie op de workshopsite (hoofdstuk *Scilab/Xcos*) heeft
> voor elke stap een tabblad *Linux (Ubuntu)* en *Windows*.

---

## 1. Wat heb je nodig

**Software op de pc**
- Scilab (2024 of nieuwer) met Xcos, en een C-compiler die Scilab kan gebruiken
  (Linux: `gcc`; Windows: de MinGW-toolbox van Scilab via ATOMS).
- PlatformIO (VS Code-extensie of `pio` op de opdrachtregel), dezelfde
  installatie als voor de andere practicumopdrachten.
- Deze repository, met `workspace/libraries` op de vaste plek
  (`scilab/nodemcu_xcos` en `workspace/libraries` horen naast elkaar in dezelfde
  repository te blijven).

**Hardware**
- RTSW-board met ESP32, via USB aan de pc.
- Een klok op een digitale ingang. Het shield heeft zelf een **klokgenerator
  op connector J6** (DE9-bus) met vaste frequenties:

  | J6 pin | 1 | 6 | 2 | 7 | 3 | 8 | 4 | 5, 9 |
  |--------|---|---|---|---|---|---|---|------|
  | Frequentie | 1 MHz | 100 kHz | 10 kHz | **1 kHz** | 100 Hz | 10 Hz | 1 Hz | GND |

  De digitale ingangen op **connector J11** (DE9-stekker) zijn gebufferd
  (74LVC245, 5 V → 3,3 V, pull-down 4,7 kΩ); 0–5 V is dus goed.

  | DI-bit | 0 | 1 | 2 | 3 | 4 | 5 |
  |--------|---|---|---|---|---|---|
  | J11 pin | 1 | 6 | 2 | 7 | 3 | 8 |
  | GPIO | 36 | 39 | 34 | 35 | 32 | 33 |

  Aanbevolen: **J6 pin 7 (1 kHz) → J11 pin 1 (DI-bit 0)**, GND J6 pin 5 →
  J11 pin 5, en in het model `T = 0.001`. Kies je een andere frequentie, pas
  `T` dan aan (100 Hz → `T = 0.01`, enz.).
- **Of geen kabel:** kies in `NODEMCU_CLK` klokbron 1 (interne timer). Dan
  maakt een hardware-timer van de ESP32 de interrupts, met precies de periode
  `T` die je instelt (vanaf 10 µs). Dit is de standaard: in het blok en in
  alle voorbeelden staat klokbron 1 met `T = 0.002` (500 Hz).

---

## 2. De bibliotheek bouwen en laden (eenmalig per Scilab-sessie)

Start Scilab en ga **één keer** naar de map van de toolbox. Alle Scilab-commando's
in deze handleiding gaan ervan uit dat Scilab daar staat (controleren met `pwd()`);
na een herstart van Scilab geef je de `chdir` opnieuw.

```scilab
chdir("<pad-naar-repo>/scilab/nodemcu_xcos");   // bijv. "~/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos"
exec nodemcu_builder.sce, -1;   // alleen de eerste keer, of na wijzigingen in macros/ of src/c/
exec nodemcu_loader.sce, -1;    // elke nieuwe Scilab-sessie
xcos();
```

In de palettenbrowser van Xcos (*Weergave > Palettenbrowser*) staat nu het palet
**NodeMCU HIL** met elf blokken.

### Automatisch bij het opstarten
Laat Scilab bij elke start zelf naar deze map gaan en de bibliotheek laden, via
het opstartbestand `SCIHOME/scilab.ini`. Voer dit één keer uit, nadat de
bibliotheek is gebouwd (pas eerst het pad aan):

```scilab
map = "<pad-naar-repo>/scilab/nodemcu_xcos";   // Linux: "~/...", Windows: "C:/Users/<jij>/..."
mputl(["chdir(""" + map + """);"; "exec(""nodemcu_loader.sce"", -1);"], SCIHOME + "/scilab.ini");
```

Herstart Scilab en controleer met `pwd()`. Let op: `mputl` overschrijft een
bestaande `scilab.ini`; voeg de twee regels dan met de hand toe. Weer uitzetten:
`deletefile(SCIHOME + "/scilab.ini")`.

---

## 3. De blokken

Dubbelklik op een blok om de parameters in te stellen.

### NODEMCU_CLK: de klok-interrupt
De activatiebron van het hele model. Precies **één** per diagram, op het
hoogste niveau (niet in een superblock).

| Parameter | Betekenis |
|-----------|-----------|
| Periode [s] | De klokperiode, standaard `0.002` (500 Hz). Op de pc wordt hiermee gesimuleerd; bij klokbron 1 is het ook de periode van de timer op het board. |
| Ingangsbit | Bij klokbron 0: op welke DI-bit (0..5) de klok zit (DI-bit 0 = J11 pin 1). |
| Flank | Bij klokbron 0: `1` = stijgende flank, `0` = dalende flank. |
| Klokbron | `0` = digitale ingang (klokgenerator J6 → J11 of functiegenerator), `1` = interne timer van de ESP32. |

Bij klokbron 0 moet de frequentie van de klok overeenkomen met de periode,
anders klopt de tijd in je regelaar (bijv. een integrator of differentiator)
niet. Bij klokbron 1 klopt dat altijd.

### NODEMCU_ADC: analoge ingangen
| Parameter | Betekenis |
|-----------|-----------|
| Kanalen | Vector met kanaalnummers, bijv. `[0 1]` geeft een uitgang van 2 waarden. |

Uitgang in **volt**. Kanaal 0..3: −10..+10 V; kanaal 4..7: 0..2,5 V.

### NODEMCU_ENC: encoder (quadrature counter)
| Parameter | Betekenis |
|-----------|-----------|
| Kanaal | `0` of `1`. |
| Schaalfactor | Uitgang = telwaarde × schaalfactor. Voor radialen: `2*%pi/(N*pulsen_per_omwenteling)`, met N de telmodus (standaard x1, zie `qc_7366_lib.cpp`). |
| Teller op 0 bij start | `1` = teller wordt bij het starten gewist. |

### NODEMCU_DI: digitale ingangen
| Parameter | Betekenis |
|-----------|-----------|
| Bits | Vector met DI-bits (0..5). Uitgang `0` of `1` per bit. |

### NODEMCU_DAC: analoge uitgangen
| Parameter | Betekenis |
|-----------|-----------|
| Kanalen | Vector met kanaalnummers (0..3). De ingang moet even veel waarden hebben. |

Ingang in **volt**, wordt begrensd op −10..+10 V. Na het stoppen gaan de
kanalen naar 0 V.

### NODEMCU_DO: digitale uitgangen
| Parameter | Betekenis |
|-----------|-----------|
| Bits | Vector met DO-bits (0..5) → GPIO 25, 26, 27, 14, 12, 13. |
| Drempel | Uitgang hoog als ingang > drempel (standaard 0,5). |

Na het stoppen gaan de bits laag. Gebruik dit bijvoorbeeld voor een
enable-ingang van een versterker, zodat die uitgaat als het model stopt.

### NODEMCU_PWM: lamp, of motor in één richting
| Parameter | Betekenis |
|-----------|-----------|
| Bits | Vector met DO-bits (0..5), standaard `5`. |
| Ingangswaarde voor 100 % | Duty cycle = ingang / deze waarde, begrensd op 0..maximum. |
| PWM-frequentie [Hz] | 10..40000, standaard `1000`. |
| Maximale duty cycle | 0..1, bijv. `0.5` voor een motor van 6 V op 12 V. |

### NODEMCU_HBRIDGE: motor in twee richtingen
| Parameter | Betekenis |
|-----------|-----------|
| Type | `1` = L298N, `2` = IBT-4, `3` = IBT-2 (BTS7960). |
| Bits | Type 1: `[EN IN1 IN2]`; type 2: `[IN1 IN2]`; type 3: `[RPWM LPWM EN]`. |
| Ingangswaarde voor 100 % | Snelheid = ingang / deze waarde; het teken is de draairichting. Vul de voedingsspanning in om in volt te rekenen. |
| PWM-frequentie, maximale duty cycle | zoals bij NODEMCU_PWM. |

Aansluiten op connector J9 (0–5 V):

| DO-bit | 0 | 1 | 2 | 3 | 4 | 5 | GND |
|--------|---|---|---|---|---|---|-----|
| J9 pin | 1 | 6 | 2 | 7 | 3 | 8 | 4, 5, 9 |

- Sluit een lamp of motor nooit direct aan, maar via een MOSFET-module of H-brug
  met een eigen voeding. Verbind de GND's met elkaar.
- L298N: haal de jumper van ENA af.
- IBT-2 (type 3): RPWM = eerste bit, LPWM = tweede bit, R_EN en L_EN samen op
  het derde bit; VCC op 5 V (bijv. J7 pin 5). Bij snelheid 0 remt de motor, na
  het stoppen staat de brug uit. Zonder vrij bit: R_EN/L_EN op 5 V en type 2.
- Elk bit mag maar in één blok staan; `nodemcu_prepare_target()` controleert dat.
- Na het stoppen (`q`) gaan de uitgangen laag. Zonder klok houdt een uitgang de
  laatste duty cycle.

Meer uitleg staat op de workshopsite bij *Softwarebibliotheken > PWM*. Het
losse testprogramma is `workspace/tests/pwm_output`.

### NODEMCU_GEN, NODEMCU_PARAM en NODEMCU_COMM
Blokken zonder hardware:

| Blok | Wat |
|------|-----|
| NODEMCU_GEN | signaalgenerator op de klok: sinus, blok, driehoek of zaagtand (amplitude, frequentie, offset, fase) |
| NODEMCU_PARAM | parameter die je live kunt veranderen vanuit Scilab (`nodemcu_live`, `nodemcu_set`) of met `set <naam> <waarde>`; als constante of als versterking |
| NODEMCU_COMM | configuratie van de live verbinding: USB, WiFi-netwerk of hotspot (zet op het hoogste niveau) |

Zie de documentatie op de workshopsite (hoofdstuk *Scilab/Xcos*) voor de
details, de live verbinding en de voorbeelden 5 t/m 9.

---

## 4. Het diagram tekenen

De opbouw is altijd hetzelfde:

```
 ┌────────────┐
 │NODEMCU_CLK │
 └─────┬──────┘
       │ (activatie, rode lijn)
 ┌─────▼──────────────────────────────────────────┐
 │ Superblock  (bijv. naam "HIL")                 │
 │                                                │
 │   [activatie-ingang] ──▶ alle NODEMCU-blokken  │
 │                                                │
 │   ENC ──▶ (+)──▶ PID ──▶ DAC                   │
 │ setpoint ─┘(−)                                 │
 │   DI ──▶ ... ──▶ DO                            │
 └────────────────────────────────────────────────┘
```

Stappen:

1. Sleep een **NODEMCU_CLK** in het diagram en stel periode en ingangsbit in.
2. Maak een **superblock** (*Palettenbrowser > Ports & Subsystems > SUPER_f*)
   en geef hem een duidelijke naam, bijv. `HIL`. Deze naam heb je straks
   nodig.
3. Open de superblock en zet er een **activatie-ingang** in (`CLKINV_f`).
4. Zet **alle** NODEMCU-I/O-blokken en de regelaar in de superblock.
   Verbind de activatie-ingang met de activatie-ingang (bovenkant) van elk
   NODEMCU-blok. Blokken zonder eigen activatie-ingang (Gain, Sum, ...)
   erven de activatie vanzelf.
5. De superblock krijgt **geen** gewone data-in- of -uitgangen: alle I/O loopt
   via de NODEMCU-blokken.
6. Verbind buiten de superblock de NODEMCU_CLK met de activatie-ingang van de
   superblock.

Gebruik in de regelaar bij voorkeur **discrete** blokken (DLR, discrete
PID, `1/z`, Gain, Sum, Saturation). Continue blokken (integrator, transfer
function in s) worden in de gegenereerde code niet ondersteund op het board.

**Scopes:** zet scopes niet ín de superblock, maar geef de superblock
data-uitgangen (`OUT_f`) voor de signalen die je wilt zien en verbind die
buiten de superblock met een `CSCOPE`. Activeer de scopes met dezelfde
NODEMCU_CLK (via een `CLKSPLIT_f`). Op de pc tonen de scopes de simulatie; op
het board worden precies deze uitgangen over de seriële poort gestreamd (zie
hoofdstuk 7). Kant-en-klare voorbeelden staan in [examples/](examples/README.md). Om één
in- of uitgang van het board te controleren is er per device een testmodel in
[tests/](tests/README.md).

---

## 5. Simuleren op de pc

Start de simulatie gewoon in Xcos (*Simulatie > Starten*). Er is dan geen
hardware; de blokken gebruiken een eenvoudig testmodel:

| Blok | Gedrag in simulatie |
|------|---------------------|
| ADC kanaal 0..3 | laatste waarde van DAC-kanaal met hetzelfde nummer (loopback) |
| ADC kanaal 4..7 | 0 V |
| DI bit k | laatste waarde van DO bit k (loopback) |
| DI bit k, bij een PWM-uitgang | 1 als de duty cycle 50 % of meer is |
| ENC kanaal 0 en 1, met NODEMCU_HBRIDGE | telt ook op met de H-brug: 100 % telt als 10 V. Eerste bit 0 of 1 hoort bij ENC 0, eerste bit 2 of 3 bij ENC 1 |
| ENC kanaal k | telt op met de spanning van DAC-kanaal k (grof "motormodel") |

Zo kun je controleren of het diagram compileert, of de dimensies kloppen en of
de regelaar in grote lijnen doet wat je verwacht. Wil je een realistischer
procesmodel, pas dan `src/c/nodemcu_hal_sim.c` aan en voer `nodemcu_builder.sce`
opnieuw uit.

Sla het diagram op, bijv. als `mijn_regeling.zcos`.

---

## 6. Code genereren en op het board zetten

### 6.1 Code genereren in Xcos
1. Simuleer het diagram eerst één keer, zodat alle parameters uit de context
   zijn ingevuld.
2. Rechtsklik op de superblock > **Superblock mask** > **Code generation**.
3. Kies als map een **eigen, lege map**, bijv. `<repo>/scilab/codegen/HIL`
   (aanmaken in Scilab, vanuit `scilab/nodemcu_xcos`: `mkdir("../codegen/HIL")`;
   `fullpath("../codegen/HIL")` geeft het volledige pad voor het venster),
   en kies een naam (bijv. `HIL`).
   **Niet** de map `scilab/nodemcu_xcos` zelf: Xcos schrijft daar dan een eigen
   `loader.sce`, `cleaner.sce` en `lib<naam>.so` neer.
   **Windows:** vul bij *Other object files to link with* de uitvoer van
   `fullpath("src/c/libnodemcu_xcos")` in (zonder extensie); op Linux leeg laten.
4. Xcos maakt in die map onder andere `HIL.c`, `HIL_c.sci` en `HIL_void_io.c`,
   en vervangt in het diagram de superblock door het gegenereerde blok.
   Sla het diagram daarna **niet** over je origineel op (of bewaar het onder een
   andere naam), anders ben je de bewerkbare superblock kwijt.

**Sneller:** stap 6.1 en 6.2 in één commando, zonder dialoog en zonder dat
het diagram verandert:

```scilab
importXcosDiagram("mijn_regeling.zcos");
nodemcu_codegen(scs_m, "../codegen/HIL", "HIL");   // relatief vanuit scilab/nodemcu_xcos
```

### 6.2 Target klaarzetten
In de Scilab-console (met het palet geladen), met het **originele** diagram:

```scilab
importXcosDiagram("mijn_regeling.zcos");   // geeft de variabele scs_m
nodemcu_prepare_target(scs_m, "../codegen/HIL", "HIL");   // relatief vanuit scilab/nodemcu_xcos
```

Het derde argument is de naam uit stap 6.1.3. Optioneel kun je als vierde
argument de streamfrequentie van de scope-signalen in Hz meegeven (standaard
100).

Dit:
- schrijft `target/esp32/include/nodemcu_target_config.h` met ingangsbit, flank
  en periode uit je NODEMCU_CLK en de groottes van de superblock-uitgangen;
- leest `HIL_c.sci` en schrijft de parameters en begintoestand van het
  gegenereerde blok naar `target/esp32/generated/hil_model_data.c`;
- kopieert de scicos-headers uit je Scilab-installatie naar
  `target/esp32/include`;
- kopieert `HIL.c`, `HIL_Cblocks.c` en `HIL_void_io.c` naar
  `target/esp32/generated`.

### Standaardblokken op de ESP32
De gegenereerde code roept naast de NODEMCU-blokken ook de functies van de
standaard Xcos-blokken aan. Die zitten op de pc in Scilab; voor de ESP32 staan
eigen versies in `target/esp32/src/scicos_std_blocks.c`. Ondersteund:

| Xcos-blok | functie |
|-----------|---------|
| CONST_m | `cstblk4_m` |
| CONST | `cstblk4` |
| BIGSOM_f | `sum` |
| SUMMATION | `summation` |
| GAINBLK | `gainblk` |
| DLR, DLSS | `dsslti4` |
| SATURATION (zero-crossing uit) | `satur` |
| MUX, DEMUX | `multiplex` |
| Counter | `counter` |

Deze functies zijn op de pc vergeleken met de originele Scilab-functies
(`target/host_test/run_tests.sh`). Gebruik je een ander blok, dan meldt
`pio run` *undefined reference to `<functie>`*: voeg dan een implementatie toe
aan `scicos_std_blocks.c` en breid de vergelijkingstest uit.

### Testen op de pc (zonder board)
Na `nodemcu_prepare_target()` kun je het gegenereerde model op de pc draaien,
met de simulatie-HAL (loopback):

```bash
cd scilab/nodemcu_xcos/target/host_test
SCILAB=~/scilab ./run_tests.sh
```

Dit vergelijkt eerst de standaardblokken met Scilab en draait daarna 3000
stappen van je model en print de superblock-uitgangen.

### 6.3 Bouwen en flashen
Open `scilab/nodemcu_xcos/target/esp32` in VS Code/PlatformIO, of:

```bash
cd scilab/nodemcu_xcos/target/esp32
pio run -t upload
pio device monitor
```

---

## 7. Draaien op het board

1. Zet de klokgenerator **uit**, flash het board en open de seriële monitor
   (115200 baud). Je ziet:
   ```
   > NodeMCU HIL runtime (Xcos)
   > klok-interrupt op DI bit 0 (GPIO 36), nominaal 1000 us
   ```
2. Zet de klokgenerator **aan**. Elke flank voert nu één stap van je model uit.
3. Commando's in de seriële monitor:

   | Commando (+ Enter) | Actie |
   |-------|-------|
   | `s` | statistieken: aantal interrupts, stappen, overruns en de langste staptijd |
   | `q` | model stoppen; DAC naar 0 V, DO en PWM laag |
   | `p` | streamen van scope-signalen aan/uit |

4. **Controleer de timing** met `s`: de *max stap* moet ruim onder het budget
   (de periode) blijven. Vuistregel: maximaal ~70 % van de periode.
   Een SPI-transactie kost tientallen µs; elk extra ADC-kanaal telt mee.
5. **Scopes op het board:** de superblock-uitgangen worden gestreamd als
   regels `>p1_1:1234:0.5000` (uitgang 1, element 1, tijd in ms, waarde).
   Installeer de VS Code-extensie **Teleplot**, kies de COM-poort en 115200
   baud; de signalen verschijnen als grafieken. Commando `p` (+ Enter) zet het streamen
   aan/uit. De streamfrequentie is standaard 100 Hz; kies een andere met het
   4e argument van `nodemcu_prepare_target(scs_m, map, "HIL", 50)`.
   Het printen gebeurt in een aparte taak met lage prioriteit; als de seriële
   poort het niet bijhoudt, vallen samples weg (zichtbaar met `s`), maar de
   regeling zelf wordt niet vertraagd. Zolang Scilab via WiFi verbonden is,
   gaan de signalen alleen naar Scilab en niet naar Teleplot.
6. Duurt een stap langer dan de klokperiode, dan begint de volgende stap te
   laat. Komen er tijdens één stap twee of meer interrupts binnen, dan gaat er
   een verloren (de semafoor staat al op 1): dat telt als **overrun**.
   Na 10 overruns achter elkaar stopt het model zelf en gaan de
   uitgangen naar de veilige toestand. Verlaag dan de klokfrequentie of maak het
   model lichter.

---

### Heartbeat-led

Het blauwe ledje op de ESP32 laat zien of het systeem live is: rustig
knipperen (1× per seconde) = model draait en krijgt klokpulsen; snel
knipperen = geen klokpulsen; kort flitsje elke 2 s = gestopt; continu aan =
opstarten.

### OLED-display

Het display op het shield toont de status: "HIL draait" met de gemeten
klokfrequentie, de langste staptijd en het aantal overruns (of kort de laatst
veranderde parameter), "geen klok!" als er geen klokpulsen binnenkomen, en
"HIL gestopt" met de reden. Uitzetten: haal `-D INCLUDE_OLED_DISPLAY=1` weg uit
`target/esp32/platformio.ini`.

---

## 8. Bekende beperkingen

- Getest met Scilab 2027.0.0: alle 9 voorbeelden bouwen en simuleren; de
  codegeneratie, `nodemcu_prepare_target()` en de pc-test zijn end-to-end
  gecontroleerd en het ESP32-project bouwt met die code. Nog niet op het
  echte board gedraaid.
- Alleen discrete blokken in de superblock; geen continue blokken en geen
  zero-crossings.
- Alleen de standaardblokken uit de tabel in hoofdstuk 6 werken op de ESP32
  (niet de oude `_f`-varianten zoals `CONST_f`, `GAIN_f`, `GAINBLK_f`).
- Eén klok per model (geen multirate).
- De telmodus van de encoder is (nog) geen blokparameter.

---

## 9. Problemen oplossen

| Probleem | Oorzaak / oplossing |
|----------|---------------------|
| Palet niet zichtbaar | `exec nodemcu_loader.sce, -1;` niet uitgevoerd, of `nodemcu_builder.sce` niet gedraaid. |
| *"function nodemcu_adc not found"* bij simuleren | De C-bibliotheek is niet gelinkt: `exec nodemcu_builder.sce` opnieuw, daarna `nodemcu_loader.sce`. |
| *"geen NODEMCU_CLK gevonden"* | Het klokblok staat in een superblock; zet het op het hoogste niveau. |
| `nodemcu_target_config.h: No such file` bij `pio run` | `nodemcu_prepare_target()` is nog niet uitgevoerd. |
| Geen stappen, interrupts blijven 0 | Klok niet aangesloten of op de verkeerde pin (DI-bit 0 = J11 pin 1), of verkeerde DI-bit in NODEMCU_CLK. |
| Veel overruns | Klok te snel of model te zwaar: verlaag de frequentie, gebruik minder ADC-kanalen. |
| Motor blijft draaien na stoppen | Gebruik `q` om te stoppen (DAC naar 0 V). Heeft de versterker een enable-ingang, stuur die dan met een NODEMCU_DO aan; die gaat bij stoppen laag. |
| Scilab crasht bij `exec ... loader.sce` (Segmentation fault in `dlopen`) | Code is gegenereerd in de toolboxmap en heeft een vreemde `loader.sce`/`lib<naam>.so` achtergelaten, of de bibliotheek is opnieuw gebouwd terwijl de oude nog geladen was. Gebruik `nodemcu_loader.sce`, genereer code in een eigen map, en herstart Scilab na het opnieuw bouwen. |
| `undefined reference to nodemcu_...` bij de codegeneratie (Windows) | De toolbox-DLL wordt niet meegelinkt. Gebruik `nodemcu_codegen`, of vul het veld *Other object files to link with* in (6.1). |
| *"libnodemcu_xcos.a niet gevonden"* (Windows) | De toolbox is met een andere compiler gebouwd: voer `nodemcu_builder.sce` en `nodemcu_loader.sce` opnieuw uit. |
| `undefined reference to <functie>` bij `pio run` | Een standaardblok zonder ESP32-versie; zie de tabel in hoofdstuk 6. |
| *"... _c.sci niet gevonden"* | Verkeerde map of naam in `nodemcu_prepare_target()`; gebruik de map en naam uit de codegeneratie. |
