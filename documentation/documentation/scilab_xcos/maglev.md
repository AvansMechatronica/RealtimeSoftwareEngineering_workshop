# Project: magnetische zweefbal (maglev)

In dit hoofdstuk bouw je een magnetische zweefbal: een lichte bol met een kleine magneet hangt vrij onder een elektromagneet. Een hall-sensor meet hoe ver de bol van de spoel hangt. Het RTSW-board regelt de spoelstroom duizend keer per seconde bij, zodat de bol blijft zweven. Zonder regeling valt de bol of schiet hij tegen de spoel.

Het project gebruikt alles uit de vorige hoofdstukken: ADC en DAC van het board, een PID-regelaar in Xcos, live instelbare parameters en live scopes. Je vindt alle bestanden in `scilab/nodemcu_xcos/maglev`.

:::{important}
De zweefbal is van zichzelf instabiel. Een regelaar die bij de [voorbeelden](voorbeelden.md) nog "een beetje traag" werkt, laat de bol hier gewoon vallen. Werk daarom met de klok op 1 kHz (`T = 0.001`) en begin met de instellingen uit dit hoofdstuk.
:::

## Hoe het werkt

![Veld van de elektromagneet en de kracht op de magneet in de bol](../../images/xcos_maglev_veld.svg)

De elektromagneet trekt de magneet in de bol omhoog en de zwaartekracht trekt hem omlaag. Hoe dichter de bol bij de spoel komt, hoe sterker de aantrekking wordt. Er is dus maar één hoogte waarop de krachten precies gelijk zijn, en die is niet stabiel:

- Zakt de bol een fractie, dan wordt de magneetkracht kleiner en valt hij verder.
- Stijgt de bol een fractie, dan wordt de magneetkracht groter en schiet hij tegen de spoel.

De regelaar lost dat op door de stroom aan te passen. Zakt de bol, dan gaat de stroom omhoog. Stijgt hij, dan gaat de stroom omlaag. Het D-deel (de snelheid) is hier onmisbaar: zonder demping blijft de bol slingeren en valt hij alsnog.

Twee hall-sensoren meten het veld:

- **H1** zit onder de spoel en meet het veld van de magneet in de bol, maar ook het veld van de spoel zelf.
- **H2** zit boven op de spoel en meet vooral het spoelveld. De regelaar trekt een deel van H2 van H1 af (factor `kc`), zodat alleen de positie van de bol overblijft.

## Materiaallijst

Alle onderdelen zijn te koop bij [Tinytronics](https://www.tinytronics.nl). De lijst hoort bij de printplaat uit [Printplaat (KiCad)](#printplaat-kicad). De prijzen zijn opgezocht op 20-12-2026 en kunnen veranderd zijn. De volledige lijst met links per onderdeel staat in `maglev/support/kicad/componentenlijst.md`.

**Op de print**

| Ref | Aantal | Onderdeel | Prijs |
| --- | --- | --- | --- |
| U1 | 1 | LM358 dubbele opamp + 8-pins IC-voetje | € 1,50 |
| U2 | 1 | 78L05 5V-regelaar (TO-92), voeding hall-sensoren | € 0,35 |
| Q1 | 1 | IRLZ44N logic-level MOSFET + TO-220-koellichaamset | € 2,80 |
| RS1 | 1 | Cementweerstand 5 Ω, 5 W (shunt) | € 0,50 |
| D1, D2 | 2 | Schottky-diode 1N5822 (vrijloopdiode, beveiliging opamp-ingang) | € 0,30 |
| R1..R6 | 6 | Weerstanden ¼ W: 2 × 10 kΩ, 2,7 kΩ, 2 × 1 kΩ, 150 Ω (pakjes van 10) | € 2,00 |
| C1, C2, C5 | 3 | 10 nF keramisch | € 0,30 |
| C4, C6, C7 | 3 | 100 nF keramisch (pakje van 10) | € 0,70 |
| C8 | 1 | 1 µF keramisch | € 0,20 |
| C3 | 1 | Elco 1000 µF, 25 V (pakje van 5) | € 1,10 |
| J3 | 1 | DC-jack 5,5/2,1 mm voor printmontage | € 0,50 |
| J2 | 1 | Schroefklem 2-polig, 5,08 mm (spoel) | € 0,75 |
| J1, J4, J5 | 1 | Pin-header 1 × 40, 2,54 mm (afbreken: 1 × 5 en 2 × 3) | € 0,40 |
| | | **Subtotaal print** | **€ 11,40** |

**Buiten de print**

| Aantal | Onderdeel | Prijs |
| --- | --- | --- |
| 1 | Elektromagneet 12 V, 25 kg (JF-XP4020, ca. 21 Ω) | € 9,75 |
| 2 | Hall-sensor OH49E (SS49E-compatibel) | € 0,70 |
| 1 | Adapter 12 V, 2 A met DC-jack | € 9,00 |
| 1 (+ reserve) | Neodymium magneet 10 × 5 mm, N35 (in de bol) | € 0,80 per stuk |
| | **Totaal, inclusief print-onderdelen** | **ca. € 32** |

Daarnaast heb je nodig:

- De printplaat zelf. Laat hem maken bij bijvoorbeeld JLCPCB of Aisler (5 stuks ca. € 5–15 plus verzending).
- Dupont-kabeltjes (female) naar het RTSW-board en naar de hall-sensoren.
- Een standaard of statief waaraan de spoel ondersteboven hangt.
- Een geprinte bol (zie [Mechanische opbouw](#mechanische-opbouw)) of een pingpongbal.

**Alternatieven.** De kleinere elektromagneet XP3022 (10 kg, € 7,00) werkt ook, maar de bol hangt dan dichter bij de spoel. Dezelfde onderdelen zijn ook te koop bij Kiwi Electronics, Botland of AliExpress.

## Mechanische opbouw

![Opstelling van spoel, sensoren en bol](../../images/xcos_maglev_opstelling.svg)

- Hang de elektromagneet met de kern naar beneden aan een standaard. Gebruik geen ijzeren standaard vlak bij de spoel.
- Lijm H1 plat tegen de onderkant van de kern, met de bedrukte kant naar beneden.
- Lijm H2 op de bovenkant van de spoel.
- De bol zweeft ongeveer 10 mm onder de kern. Leg er bij de eerste proeven een zachte ondergrond onder.

### De geprinte globe

![Geprinte globe: noord- en zuidhelft en een doorsnede met de magneetbuis](../../images/xcos_maglev_globe.png)

In plaats van een pingpongbal kun je een wereldbol van 40 mm printen. De bol bestaat uit een noordhelft, een zuidhelft en een uitlijnring. In de noordhelft zit een buis waarin de magneet van 10 × 5 mm vlak onder de noordpool klemt. De wand is 1 mm dik, met de continenten 0,5 tot 2 mm in reliëf. Met de magneet weegt de bol ongeveer 12 g.

De bestanden staan in `maglev/support/globe`:

- `globe_noord.stl`, `globe_zuid.stl`, `globe_uitlijnring.stl`: de losse onderdelen.
- `globe.3mf`: alles in één printbestand.
- `maak_globe.py`: het parametrische script. Hiermee pas je de diameter, wanddikte of magneetmaat aan.

:::{important}
Plaats de magneet met de goede pool naar boven, anders stoot de spoel de bol af. Houd de magneet voor het inlijmen onder de ingeschakelde spoel: hij moet worden aangetrokken.
:::

## Elektrische schakeling

![Aansluitschema van de zweefbal op het RTSW-board](../../images/xcos_maglev_aansluitschema.svg)

### De stroombron

De DAC van het board geeft hooguit een paar milliampère, terwijl de spoel tot ongeveer 0,4 A nodig heeft. Daarom stuurt DAC0 een stroombron aan, gebouwd met de LM358 en de IRLZ44N:

- De deler van 10 kΩ en 2,7 kΩ brengt de DAC-spanning (0..10 V) terug naar 0..2,1 V. Een Schottky-diode (D2) voorkomt dat een negatieve DAC-spanning de opamp-ingang beschadigt.
- De opamp regelt de MOSFET zo dat de spanning over de shunt van 5 Ω gelijk is aan die 0..2,1 V.
- De spoelstroom is daardoor evenredig met de DAC-spanning: **I = 0,0425 A/V × U<sub>DAC</sub>**, dus 0..0,43 A voor 0..10 V.

Omdat het board een stroom instelt en geen spanning, maakt de weerstand van de spoel (die warm wordt) niet uit. De 1N5822 over de spoel vangt de spanningspiek op als de stroom snel daalt.

### Aansluitingen op het board

| Signaal | Board | Bereik | In het model |
| --- | --- | --- | --- |
| H1 (hall onder de spoel) | ADC 2 | ±10 V (gebruikt 0..5 V) | meting positie |
| H2 (hall op de spoel) | ADC 1 | ±10 V (gebruikt 0..5 V) | spoelcompensatie |
| Shuntspanning | ADC 3 | ±10 V (gebruikt 0..2,2 V) | spoelstroom (monitor) |
| Stuurspanning stroombron | DAC 0 | 0..10 V | stuurspanning `u` |
| Voeding hall-sensoren | 5 V | | op de print uit de 78L05, op het breadboard uit het board |
| Voeding spoel | 12 V-adapter | | GND verbonden met board-GND |

De ADC heeft 12 bits. Op een ±10 V-kanaal is één stap ongeveer 4,9 mV. Voor de spoelstroom is dat ongeveer 1 mA (over de shunt van 5 Ω). Voor de stroommonitor is dat genoeg: de regelaar gebruikt dit signaal niet.

### Breadboard

![Breadboard-opbouw in Fritzing](../../images/xcos_maglev_breadboard.png)

Het Fritzing-bestand staat in `maglev/support/fritzing/maglev_breadboard.fzz`. Bovenaan het breadboard lopen de 12 V en GND, onderaan de 5 V en GND. Houd de draden van de spoel en de shunt kort en leg de GND van de 12 V en die van het board op één punt samen.

Het breadboard is handig om de schakeling uit te proberen. Voor een opstelling die blijft staan is de printplaat hieronder beter: korte verbindingen, een GND-vlak en een koellichaam voor Q1.

## Printplaat (KiCad)

![KiCad-schema van de driver](../../images/xcos_maglev_kicad_schema.png)

De driver bestaat ook als printplaat van 64 × 50 mm (2 lagen, alle onderdelen through-hole en liggend, behalve Q1). Het schema is dezelfde stroombron als hierboven, met deze aanvullingen:

- **5V-regelaar.** Een 78L05 (U2) maakt de 5 V voor de hall-sensoren uit de 12 V, met C7 (100 nF) en C8 (1 µF). Het RTSW-board hoeft dus geen 5 V te leveren.
- **Ontkoppeling.** C6 (100 nF) zit dicht bij de LM358. De tweede opamp (U1B) is als spanningsvolger met de ingang aan GND geschakeld, zodat hij niet gaat oscilleren.
- **R3** is 150 Ω en **D2** is een 1N5822, omdat Tinytronics de 100 Ω en de 1N5819 niet los verkoopt. Voor de werking maakt dat niet uit.

![Printplaat, bovenkant](../../images/xcos_maglev_pcb_voorkant.png)

| Aansluiting | Type | Pinnen |
| --- | --- | --- |
| J1, RTSW-board | pin-header 1 × 5, 2,54 mm | 1 DAC0, 2 ADC3 (spoelstroom), 3 ADC2 (H1), 4 ADC1 (H2), 5 GND |
| J4, hall H1 (onder de spoel) | pin-header 1 × 3, 2,54 mm | 5V, GND, OUT |
| J5, hall H2 (op de spoel) | pin-header 1 × 3, 2,54 mm | 5V, GND, OUT |
| J3, 12 V-adapter | DC-jack 5,5/2,1 mm | |
| J2, elektromagneet | schroefklem 5,08 mm | 1 +12V, 2 drain Q1 |

De pinnamen staan ook op de opdruk.

**Bestellen en solderen**

- Upload `maglev/support/kicad/maglev_gerbers.zip` bij een printfabrikant. De standaardinstellingen (2 lagen, 1,6 mm, HASL) zijn goed.
- Er is geen maattekening van de DC-jack van Tinytronics. Leg de jack voor het bestellen op een 1:1-afdruk van de print om de pennen te controleren.
- Soldeer eerst de lage onderdelen (weerstanden, diodes, keramische condensatoren), dan het IC-voetje, de 78L05, de headers, de elco en de connectoren. Monteer Q1 als laatste, met het koellichaam naar de rand: de omtrek staat op de opdruk.
- Meet voordat je de LM358 plaatst of er 5 V op J4/J5 staat en of er geen kortsluiting is tussen +12V en GND.

De KiCad-bestanden (`maglev.kicad_pro`, `.kicad_sch`, `.kicad_pcb`) openen in KiCad 7 of nieuwer. In `scripts/` staan de scripts waarmee schema en print zijn gegenereerd. Het DRC-rapport geeft geen open verbindingen en geen clearance-fouten.

## Het Xcos-model

Het script `maglev_zweefbal.sce` bouwt twee diagrammen:

| Bestand | Wat |
| --- | --- |
| `maglev_hil.zcos` | Het model voor het board: superblock `HIL` met ADC 1, 2, 3 en DAC 0. Dit genereer je en zet je op de ESP32. |
| `maglev_simulatie.zcos` | Dezelfde regelaar met een model van spoel, magneet en bol. Hiermee probeer je instellingen uit zonder hardware. |

```scilab
exec("nodemcu_loader.sce", -1);
exec("maglev/maglev_zweefbal.sce", -1);
```

Daarna werk je met `maglev_hil.zcos` zoals in [Werkwijze](workflow.md): code genereren, compileren en uploaden.

### De regelaar

![Blokschema van de regelaar in het superblock HIL](../../images/xcos_maglev_regelaar.svg)

De regelaar doet elke klokperiode het volgende:

1. **Positie bepalen:** `y = teken·(H1 − kc·H2 − Vq·(1 − kc))`. `Vq` is de rustspanning van de hall-sensoren (2,5 V) en `teken` draait het signaal om als de magneet andersom zit.
2. **Referentie:** `r = ref + A_sin·sin(2π·f_sin·t)`. Met de sinus laat je de bol op en neer bewegen om de regeling te testen.
3. **Fout:** `e = r − y`.
4. **PID:** `u = u0 + Kp·e + Ki·∫e + Kd·de/dt`. Het D-deel is gefilterd met tijdconstante `Tf`, zodat ruis van de sensor niet versterkt wordt.
5. **Begrenzing:** `u` wordt begrensd op 0..10 V en gaat naar DAC 0.

`u0` is de stuurspanning waarbij de bol op de gewenste hoogte precies in evenwicht hangt. De PID hoeft daardoor alleen kleine afwijkingen te corrigeren.

### Instellingen in de context

| Naam | Standaard | Betekenis |
| --- | --- | --- |
| `T` | 0.001 | klokperiode [s], 1 kHz |
| `clk_bron` | 1 | 1 = interne timer, 0 = klokgenerator via J6 → J11 |
| `verbinding` | 0 | live verbinding: 0 = USB, 1 = WiFi-netwerk, 2 = hotspot |
| `Kp` | 80 | proportionele versterking [V/V] |
| `Ki` | 300 | integrerende versterking [1/s] |
| `Kd` | 1.5 | differentiërende versterking [s] |
| `Tf` | 0.002 | filtertijd van het D-deel [s] |
| `u0` | 4.7 | stuurspanning in het werkpunt [V] |
| `ref` | 0.2 | gewenste positie, als sensorspanning [V] |
| `A_sin`, `f_sin` | 0.02, 1 | amplitude [V] en frequentie [Hz] van de testsinus |
| `Vq` | 2.5 | rustspanning hall-sensor [V] |
| `kc` | 4 | compensatiefactor H2 |
| `teken` | 1 | +1 of −1, richting van het sensorsignaal |
| `Rs` | 5 | shuntweerstand [Ω], voor de stroommonitor |

### Live instellen en monitors

`Kp`, `Ki`, `Kd`, `u0` en `ref` zijn NODEMCU_PARAM-blokken. Je kunt ze dus tijdens het zweven aanpassen met `nodemcu_live()` of `nodemcu_set()` (zie [Live meekijken en instellen](live.md)):

| Parameter | Bereik |
| --- | --- |
| `Kp` | 0..300 |
| `Ki` | 0..2000 |
| `Kd` | 0..5 |
| `u0` | 0..10 V |
| `ref` | 0..2 V |

Het model heeft scopes voor alle regelsignalen:

| Scope | Signalen |
| --- | --- |
| 1 | referentie `r` en positie `y` |
| 2 | fout `e` |
| 3 | P-, I- en D-deel afzonderlijk |
| 4 | stuurspanning `u` |
| 5 | spoelstroom [A], uit de shuntspanning op ADC 3 |
| 6 | ruwe sensorspanningen H1 en H2 |
| 7 | werkelijke positie [mm] (alleen in de simulatie) |

## Simulatie

![Simulatie met de standaardinstellingen: positie, r en y, PID-delen, stuurspanning en stroom](../../images/xcos_maglev_simulatie.png)

Het procesmodel in `maglev_simulatie.zcos` bevat de bol (12 g), de magneetkracht als functie van afstand en stroom, de vertraging van de spoel (`tau = 2 ms`), het hall-signaal en een aanslag tegen de kern en de bodem. De bol start op 12 mm en hangt binnen 0,5 s stil op 10 mm.

Resultaten met de standaardinstellingen:

| `A_sin` | Positie van de bol |
| --- | --- |
| 0 | stil op 10,00 mm na ca. 0,5 s |
| 0.02 | beweegt tussen 9,4 en 10,9 mm |
| 0.03 | beweegt tussen 9,1 en 11,7 mm |
| 0.04 | valt: de stroom loopt tegen de grens van 10 V |

De demping is in het lineaire model ongeveer ζ = 0,75. Gebruik de simulatie om eerst te zien wat een andere `Kp` of `Kd` doet, voordat je het op de echte zweefbal probeert.

## In bedrijf nemen

Het model is een startpunt. De echte waarden van `Vq`, `kc`, `ref` en `u0` hangen af van jouw spoel, sensoren en magneet. Bepaal ze in deze volgorde:

1. **Vq meten.** Zet de spoel uit en houd de bol weg. Lees H1 en H2 af in scope 6 en vul het gemiddelde in als `Vq`.
2. **kc bepalen.** Houd de bol weg en zet met `u0` een vaste stroom (bijvoorbeeld 5 V), met `Kp = Ki = Kd = 0`. Kies `kc` zo dat `y` in scope 1 niet verandert als je `u0` aanpast.
3. **teken controleren.** Breng de bol met de hand dichter bij de spoel. `y` moet dan stijgen. Daalt `y`, zet dan `teken = -1`.
4. **ref kiezen.** Houd de bol op de gewenste hoogte (ca. 10 mm) en lees `y` af. Dat wordt `ref`.
5. **u0 zoeken.** Verhoog `u0` met de bol op die hoogte tot hij net gedragen wordt.
6. **Regelaar aanzetten.** Begin met `Ki = 0` en een lage `Kp`, verhoog `Kd` tot de bol niet meer slingert en voeg dan pas `Ki` toe.

:::{important}
De magneet in de bol wordt ook zonder stroom door de ijzeren kern aangetrokken. Komt de bol te dicht bij de kern, dan blijft hij plakken en kan de regelaar hem niet meer losmaken. Begin daarom met de bol iets verder weg en zet `ref` niet te hoog.
:::

Let ook op:

- De MOSFET en de shunt worden warm bij een hoge stroom. Gebruik het koelblok.
- Draait de klok niet op 1 kHz (controleer met `s` in de seriële monitor, zie [Realtime gedrag](realtime.md)), dan wordt de regeling instabiel.

## Bestanden

| Pad in `scilab/nodemcu_xcos/maglev` | Inhoud |
| --- | --- |
| `maglev_zweefbal.sce` | bouwt beide Xcos-diagrammen |
| `maglev_hil.zcos` | model voor het board |
| `maglev_simulatie.zcos` | model met procesmodel |
| `README.md` | korte handleiding |
| `support/schema/` | aansluitschema, opstelling en veldtekening (svg en png) |
| `support/fritzing/` | Fritzing-breadboard (`.fzz` en png) |
| `support/globe/` | STL- en 3MF-bestanden van de globe en `maak_globe.py` |
| `support/kicad/` | KiCad-schema en printplaat, Gerbers, componentenlijst en generatorscripts |
