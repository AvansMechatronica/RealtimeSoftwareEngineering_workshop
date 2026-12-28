# Blokreferentie

## NodeMCU-blokken

Dubbelklik op een blok in Xcos om de parameters in te stellen. Parameters mogen namen uit de context gebruiken (bijvoorbeeld `T` of `Kp`).

### NODEMCU_CLK: de klok-interrupt

De activatiebron van het model. Precies **één** per diagram, op het **hoogste niveau** (niet in een superblock).

| Parameter | Betekenis |
| --- | --- |
| Periode [s] | De klokperiode, standaard `0.002` (500 Hz) (in de voorbeelden de contextvariabele `T`). Op de pc wordt hiermee gesimuleerd. Op het board is het bij klokbron 1 de periode van de timer; bij klokbron 0 bepaalt de aangesloten klok het tempo en moet de periode daarmee overeenkomen. |
| Ingangsbit | Bij klokbron 0: op welke digitale ingang (0..5) de klok zit. |
| Flank | Bij klokbron 0: `1` = stijgende flank, `0` = dalende flank. |
| Klokbron | `0` = digitale ingang (bijv. de klokgenerator van het shield op J6, of een functiegenerator); `1` = **interne timer** van de ESP32 met precies de opgegeven periode (**standaard**). In de voorbeelden de contextvariabele `clk_bron`, standaard `1`. |

Welke klokbron kies je?

| | Klokbron 0: digitale ingang | Klokbron 1: interne timer |
| --- | --- | --- |
| Bedrading | kabel J6 → J11 (of functiegenerator) | geen |
| Periode | vaste waarden van J6 (10 kHz … 1 Hz) of de functiegenerator | elke periode vanaf 10 µs |
| `T` klopt vanzelf | nee, zelf afstemmen op de klok | ja |
| Standaard | nee | **ja** (in het blok en in alle voorbeelden: 500 Hz, `T = 0.002`) |
| Doel | interrupts van een **externe** bron leren gebruiken, synchroon lopen met andere apparatuur | snel en zonder extra apparatuur een eigen periode |

Bij klokbron 1 gebruikt de firmware een hardware-timer van de ESP32 (`timerBegin`/`timerAlarm`), net als `InitializePeriodicTimer` in de ControlLoop-voorbeelden. De rest (ISR, semafoor, modeltaak, overruns) is precies hetzelfde.

### Klokbron aansluiten

Dit geldt voor **klokbron 0** (digitale ingang). Bij klokbron 1 (interne timer) hoef je niets aan te sluiten.

Het NodeMCU-Shield heeft zelf een **klokgenerator** op connector **J6** (DE9-bus) met vaste frequenties. Die kun je direct als klok voor het model gebruiken; een externe functiegenerator is niet nodig.

![Klokgenerator op connector J6](../../images/xcos_j6_klokgenerator.png)

| J6 pin | Frequentie | Bijbehorende `T` | Bruikbaar als modelklok? |
| --- | --- | --- | --- |
| 1 | 1 MHz | – | nee, veel te snel |
| 6 | 100 kHz | – | nee, veel te snel |
| 2 | 10 kHz | `0.0001` | alleen voor heel kleine modellen (budget 100 µs) |
| **7** | **1 kHz** | **`0.001`** | **ja, aanbevolen bij klokbron 0** (zet dan `T = 0.001`) |
| 3 | 100 Hz | `0.01` | ja, voor trage processen of veel rekenwerk |
| 8 | 10 Hz | `0.1` | ja, handig om stap voor stap te volgen |
| 4 | 1 Hz | `1` | ja, voor demonstraties |
| 5, 9 | GND | | |

De klok gaat naar een **digitale ingang op connector J11** (DE9-stekker). Die ingangen zijn op het shield **gebufferd** met een 74LVC245 (5 V → 3,3 V) en hebben een pull-down van 4,7 kΩ. Je kunt er dus een signaal van **0–5 V** (of 0–3,3 V) op zetten; een open ingang leest 0.

![Gebufferde digitale ingangen op connector J11](../../images/xcos_j11_digitale_ingangen.png)

| DI-bit (`NODEMCU_CLK`, `NODEMCU_DI`) | 0 | 1 | 2 | 3 | 4 | 5 |
| --- | --- | --- | --- | --- | --- | --- |
| Signaal | IN_0 | IN_1 | IN_2 | IN_3 | IN_4 | IN_5 |
| J11 pin | 1 | 6 | 2 | 7 | 3 | 8 |
| GPIO op de ESP32 | 36 | 39 | 34 | 35 | 32 | 33 |

J11 pin 4, 5 en 9 zijn GND.

**Aanbevolen aansluiting:** verbind **J6 pin 7 (1 kHz)** met **J11 pin 1 (IN_0)** en verbind de GND-pinnen (J6 pin 5 met J11 pin 5). Stel in `NODEMCU_CLK` ingangsbit `0` in en zet in de context `T = 0.001`. Wil je een andere frequentie, kies dan een andere pin van J6 en pas `T` aan volgens de tabel.

:::{important}
`T` in je model moet passen bij de gekozen pin van J6. Rekent het model met `T = 0.001` terwijl de klok op 100 Hz staat, dan loopt alle tijd in je regelaar (integrator, differentiator, signaalgenerator) een factor 10 verkeerd. Het OLED-display toont de gemeten klokfrequentie, zodat je dit direct kunt controleren.
:::

Gebruik je toch een externe functiegenerator: een blokgolf van 0–5 V (of 0–3,3 V) op een pin van J11 werkt ook. Geen negatieve spanningen en niet meer dan 5 V.

:::{note}
Staat de [WiFi-verbinding](live.md#wifi-instellen) aan, gebruik dan niet DI-bit 0 of 1 (GPIO 36/39) als klokingang: die kunnen met WiFi valse pulsen krijgen. Kies DI-bit 2..5 of klokbron 1 (interne timer).
:::

### NODEMCU_ADC: analoge ingangen (MCP3208)

Datasheet: [MCP3208](https://ww1.microchip.com/downloads/en/DeviceDoc/21298e.pdf). Library: [adc_3208_lib](../libraries/adc_3208_lib.md).

| Parameter | Betekenis |
| --- | --- |
| Kanalen | Vector met kanaalnummers, bijv. `[0 1]` geeft een uitgang met 2 waarden. |

Uitgang in **volt**. Kanaal 0..3: −10..+10 V; kanaal 4..7: 0..2,5 V. Elk kanaal is een aparte SPI-transactie (tientallen µs).

### NODEMCU_ENC: encoder (LS7366R)

Datasheet: [LS7366R](https://lsicsi.com/datasheets/LS7366R.pdf). Library: [qc_7366_lib](../libraries/qc_7366_lib.md).

| Parameter | Betekenis |
| --- | --- |
| Kanaal | `0` of `1`. |
| Schaalfactor | Uitgang = telwaarde × schaalfactor. Voor radialen: `2*%pi/(N*pulsen_per_omwenteling)`, met N de telmodus (standaard x1, zie `qc_7366_lib.cpp`). |
| Teller op 0 bij start | `1` = de teller wordt bij het starten gewist. |

### NODEMCU_DI: digitale ingangen

Library: [dio_lib](../libraries/dio_lib.md). De ingangen zitten op connector J11 en zijn gebufferd voor 0–5 V; zie de tabel bij [Klokbron aansluiten](#klokbron-aansluiten) voor de pinnen.

| Parameter | Betekenis |
| --- | --- |
| Bits | Vector met DI-bits (0..5). Uitgang `0` of `1` per bit. |

### NODEMCU_DAC: analoge uitgangen (2× MCP4922)

Datasheet: [MCP4922](https://ww1.microchip.com/downloads/en/DeviceDoc/22250A.pdf). Library: [dac_4922_lib](../libraries/dac_4922_lib.md).

| Parameter | Betekenis |
| --- | --- |
| Kanalen | Vector met kanaalnummers (0..3). De ingang moet even veel waarden hebben. |

Ingang in **volt**, begrensd op −10..+10 V. Bij het stoppen gaan de kanalen naar 0 V.

### NODEMCU_DO: digitale uitgangen

| Parameter | Betekenis |
| --- | --- |
| Bits | Vector met DO-bits (0..5) → GPIO 25, 26, 27, 14, 12, 13 (connector J9 pin 1, 6, 2, 7, 3, 8). |
| Drempel | Uitgang hoog als ingang > drempel (standaard 0,5). |

Bij het stoppen gaan de bits laag. Heeft een aangesloten versterker een enable-ingang, stuur die dan via een NODEMCU_DO aan: dan gaat hij uit als het model stopt.

### NODEMCU_PWM: lamp, of motor in één richting

PWM op een of meer digitale uitgangen. Library: [pwm_lib](../libraries/pwm_lib.md); daar staat ook hoe je de modules [aansluit op J9](../libraries/pwm_lib.md#aansluiten).

| Parameter | Betekenis |
| --- | --- |
| Bits | Vector met DO-bits (0..5), standaard `5`. De ingang moet even veel waarden hebben. |
| Ingangswaarde voor 100 % | Duty cycle = ingang / deze waarde, begrensd op 0..maximum. Met `1` is de ingang een fractie; vul je de voedingsspanning in (bijv. `12`), dan is de ingang de gemiddelde spanning in volt. |
| PWM-frequentie [Hz] | 10..40000, standaard `1000`. Zie [PWM-frequentie kiezen](../libraries/pwm_lib.md#pwm-frequentie-kiezen). |
| Maximale duty cycle | 0..1, standaard `1`. Bijvoorbeeld `0.5` voor een motor van 6 V op een voeding van 12 V. |

### NODEMCU_HBRIDGE: motor in twee richtingen

Een H-brug zoals de L298N-module, de IBT-4 of de IBT-2 (BTS7960). De ingang is één getal; het teken bepaalt de draairichting.

| Parameter | Betekenis |
| --- | --- |
| Type | `1` = L298N (PWM op EN, richting op IN1/IN2), `2` = IBT-4 (PWM op IN1 of IN2), `3` = IBT-2 (PWM op RPWM of LPWM, plus een enable-bit) |
| Bits | Type 1: `[EN IN1 IN2]`, standaard `[0 1 2]`. Type 2: `[IN1 IN2]`, bijv. `[0 1]`. Type 3: `[RPWM LPWM EN]`, bijv. `[3 4 5]`. |
| Ingangswaarde voor 100 % | Snelheid = ingang / deze waarde, begrensd op −maximum..+maximum. Vul de voedingsspanning van de brug in om een regelaar in volt te laten rekenen. |
| PWM-frequentie [Hz] | zoals bij NODEMCU_PWM |
| Maximale duty cycle | zoals bij NODEMCU_PWM |

Bij de IBT-2 (type 3) gaan R_EN en L_EN samen op het derde bit. Dat bit is hoog zolang het model draait; bij snelheid 0 remt de motor. Na het stoppen gaat het laag en loopt de motor uit. Heb je geen bit over, zet R_EN en L_EN dan op 5 V en gebruik type 2. Zie [Aansluiten](../libraries/pwm_lib.md#ibt-2-bts7960).

Voor beide blokken geldt:

- De klokperiode `T` van het model bepaalt hoe vaak de duty cycle verandert, niet de PWM-frequentie. De PWM zelf loopt in de hardware van de ESP32.
- Bij het stoppen gaan de uitgangen laag. Haal je alleen de klok weg, dan stopt het model niet en **houdt de uitgang de laatste duty cycle**; stop met `q`.
- Een DO-bit van een PWM-blok mag niet ook in een ander blok staan (PWM, H-brug of NODEMCU_DO). `nodemcu_prepare_target` controleert dit en geeft anders een foutmelding.

### NODEMCU_GEN: signaalgenerator

Geen hardware: het blok berekent bij elke klokflank een golfvorm. Koppel de uitgang aan een `NODEMCU_DAC` om het signaal naar buiten te brengen (zie [voorbeeld 6](voorbeelden.md#voorbeeld-6-signaalgenerator)).

| Parameter | Betekenis |
| --- | --- |
| Golfvorm | `1` = sinus, `2` = blok, `3` = driehoek, `4` = zaagtand |
| Amplitude [V] | piekwaarde A; het signaal loopt van offset − A tot offset + A |
| Frequentie [Hz] | f |
| Offset [V] | gelijkspanning die wordt opgeteld |
| Beginfase [graden] | fase bij de start |
| Klokperiode T [s] | standaard `T` uit de context; moet de periode zijn van de klok die het blok activeert |

De fase loopt per klokflank op met f·T. Op de pc en op het board is de golfvorm daardoor precies gelijk. De DAC-uitgang is een trap met stapjes van T: voor een mooie sinus wil je minstens zo'n 20 punten per periode, dus f < 1/(20·T) (25 Hz bij T = 2 ms).

### NODEMCU_PARAM: live instelbare parameter

Geen hardware: een parameter met een naam die je op het board tijdens het draaien kunt veranderen, vanuit Scilab (`nodemcu_set`, `nodemcu_live`) of met `set <naam> <waarde>` in de seriële monitor. Zie [Live verbinding met Scilab](live.md).

| Parameter | Betekenis |
| --- | --- |
| Naam | 1 tot 15 letters, cijfers of `_`, bijv. `Kp`; hoofdlettergevoelig |
| Beginwaarde | waarde bij de start, en in de simulatie op de pc |
| Minimum, Maximum | het board begrenst elke nieuwe waarde hierop |
| Modus | `0` = constante (`y = p`, met activatie-ingang), `1` = versterking (`y = p·u`, erft de activatie van de ingang) |

### NODEMCU_COMM: live verbinding kiezen

Een configuratieblok zonder poorten: zet het op het **hoogste niveau** van het diagram, naast `NODEMCU_CLK`. Het rekent niets; bij het klaarzetten van het target (`nodemcu_prepare_target` of `nodemcu_codegen`) worden de instellingen gebruikt om de firmware in te stellen. Zie [Live verbinding met Scilab](live.md).

| Parameter | Betekenis |
| --- | --- |
| Verbinding | `0` = USB (bridge), `1` = WiFi-netwerk, `2` = hotspot op de ESP32. In de voorbeelden de contextvariabele `verbinding`. |
| Netwerknaam (SSID) | bij 1: de naam van je WiFi-netwerk (**niet eduroam**, dat wordt geweigerd; gebruik op school 2); bij 2: de naam van de hotspot |
| Wachtwoord | bij 1: het wachtwoord van je netwerk; bij 2: het wachtwoord van de hotspot (minstens 8 tekens) |
| TCP-poort | standaard `47270` |
| Streamfrequentie [Hz] | hoe vaak de scope-signalen naar Scilab/Teleplot gaan (standaard 100) |

Staat er geen NODEMCU_COMM in het diagram, dan geldt de keuze die je met `nodemcu_wifi()` hebt gemaakt.

:::{warning}
Het wachtwoord komt in het `.zcos`-bestand te staan. Zet een diagram met het wachtwoord van een echt netwerk niet in een openbare repository; gebruik dan liever de hotspot, of `nodemcu_wifi()` (dat schrijft naar een bestand dat buiten git blijft).
:::

## Standaard Xcos-blokken op de ESP32

De gegenereerde code roept ook de functies van standaard Xcos-blokken aan. Op de pc zitten die in Scilab; voor de ESP32 staan eigen versies in `target/esp32/src/scicos_std_blocks.c`:

| Xcos-blok | Functie | Opmerking |
| --- | --- | --- |
| [`CONST_m`](https://help.scilab.org/CONST_m) | `cstblk4_m` | |
| `CONST` | `cstblk4` | |
| [`BIGSOM_f`](https://help.scilab.org/BIGSOM_f) | `sum` | `y = Σ rpar(k)·u_k` |
| [`SUMMATION`](https://help.scilab.org/SUMMATION) | `summation` | alleen datatype double |
| `GAINBLK` | `gainblk` | scalair of matrix |
| [`DLR`](https://help.scilab.org/DLR), `DLSS` | `dsslti4` | discrete overdrachtsfunctie / toestandsmodel |
| [`SATURATION`](https://help.scilab.org/SATURATION) | `satur` | zet *zero crossing* op 0 |
| [`MUX`](https://help.scilab.org/MUX), `DEMUX` | `multiplex` | |
| [`Counter`](https://help.scilab.org/Counter) | `counter` | |
| `SPLIT_f`, `CLKSPLIT_f`, `CLKINV_f`, `OUT_f` | – | verdwijnen bij de codegeneratie |

Deze functies zijn op de pc vergeleken met de originele Scilab-functies (6150 vergelijkingen op willekeurige invoer, geen verschillen).

Let op de variant: de oudere blokken `CONST_f`, `GAIN_f`, `GAINBLK_f` en `SUM_f` gebruiken andere functies en werken (nog) **niet** op de ESP32. Gebruik `CONST_m`, `GAINBLK` en `SUMMATION` of `BIGSOM_f`.

:::{note}
Gebruik je een blok dat niet in de tabel staat, dan meldt `pio run` *undefined reference to `<functie>`*. Zie [Uitbreiden](uitbreiden.md) om er een toe te voegen.
:::

## Discrete PID als één DLR-blok

Een PID-regelaar met achterwaartse Euler:

$$
C(z) = K_p + K_i T \frac{z}{z-1} + \frac{K_d}{T}\frac{z-1}{z}
     = \frac{(K_p + K_i T + K_d/T)\,z^2 - (K_p + 2K_d/T)\,z + K_d/T}{z^2 - z}
$$

In het `DLR`-blok vul je in:

- teller: `(Kp+Ki*T+Kd/T)*z^2-(Kp+2*Kd/T)*z+Kd/T`
- noemer: `z^2-z`

met `T`, `Kp`, `Ki`, `Kd` in de context.

:::{tip}
Xcos zet de teller en noemer als tekst op het blok. Een lange formule loopt dan over de blokken ernaast heen. Definieer de polynomen daarom liever in de context, met `%z` als variabele:

```scilab
PIDnum = (Kp+Ki*T+Kd/T)*%z^2 - (Kp+2*Kd/T)*%z + Kd/T;
PIDden = %z^2 - %z;
```

en vul in het `DLR`-blok alleen `PIDnum` en `PIDden` in. Zo doen voorbeeld 2 en 3 het ook.
:::

Achtergrond: [PID-regelaar](https://nl.wikipedia.org/wiki/PID-regelaar). Let op: deze vorm heeft geen [anti-windup](https://en.wikipedia.org/wiki/Integral_windup). Zie [Tips en valkuilen](valkuilen.md#regelaars).
