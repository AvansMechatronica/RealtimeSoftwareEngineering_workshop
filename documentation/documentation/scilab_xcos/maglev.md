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

Alle hoofdonderdelen zijn te koop bij [Tinytronics](https://www.tinytronics.nl). De prijzen zijn opgezocht op 15-12-2026 en kunnen veranderd zijn.

| Aantal | Onderdeel | Functie | Prijs |
| --- | --- | --- | --- |
| 1 | Elektromagneet 12 V, 25 kg (XP4020, ca. 21 Ω) | trekt de bol omhoog | € 9,75 |
| 2 | Hall-sensor OH49E (SS49E-compatibel) | H1 positie, H2 spoelcompensatie | € 0,70 |
| 1 | IRLZ44N logic-level MOSFET | schakelt de spoelstroom | € 2,00 |
| 1 | TO-220 koelblok met montageset | koeling MOSFET | € 0,80 |
| 1 | LM358 dubbele opamp | regelt de stroombron | € 0,90 |
| 1 | Cementweerstand 5 W, 5 Ω | shunt, meet de spoelstroom | € 0,50 |
| 1 | Schottky-diode 1N5822 | vrijloopdiode over de spoel | € 0,15 |
| 1 | Adapter 12 V, 2 A | voeding spoel | € 9,00 |
| 1 | DC-jack naar schroefklem | aansluiting adapter | € 1,00 |
| 4 | Neodymium magneet 10 × 5 mm, N35 | in de bol (1 nodig, rest reserve) | € 3,20 |
| 1 | Elco 1000 µF, 25 V | buffert de 12 V | ca. € 0,50 |
| | **Totaal** | | **ca. € 28** |

Daarnaast heb je kleine onderdelen nodig die vaak al in de practicumbak liggen:

- Schottky-diode 1N5819 (D2, beveiliging van de opamp-ingang).
- Weerstanden: 10 kΩ, 2,7 kΩ, 3 × 1 kΩ en 100 Ω.
- 3 condensatoren van 10 nF (ontstoring van de hall-sensoren en de shunt).
- Een breadboard en draadjes.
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

- De deler van 10 kΩ en 2,7 kΩ brengt de DAC-spanning (0..10 V) terug naar 0..2,1 V. De 1N5819 voorkomt dat een negatieve DAC-spanning de opamp-ingang beschadigt.
- De opamp regelt de MOSFET zo dat de spanning over de shunt van 5 Ω gelijk is aan die 0..2,1 V.
- De spoelstroom is daardoor evenredig met de DAC-spanning: **I = 0,0425 A/V × U<sub>DAC</sub>**, dus 0..0,43 A voor 0..10 V.

Omdat het board een stroom instelt en geen spanning, maakt de weerstand van de spoel (die warm wordt) niet uit. De 1N5822 over de spoel vangt de spanningspiek op als de stroom snel daalt.

### Aansluitingen op het board

| Signaal | Board | Bereik | In het model |
| --- | --- | --- | --- |
| H1 (hall onder de spoel) | ADC 0 | ±10 V (gebruikt 0..5 V) | meting positie |
| H2 (hall op de spoel) | ADC 1 | ±10 V (gebruikt 0..5 V) | spoelcompensatie |
| Shuntspanning | ADC 4 | 0..2,5 V | spoelstroom (monitor) |
| Stuurspanning stroombron | DAC 0 | 0..10 V | stuurspanning `u` |
| Voeding hall-sensoren | 5 V en GND | | |
| Voeding spoel | 12 V-adapter | | GND verbonden met board-GND |

### Breadboard

![Breadboard-opbouw in Fritzing](../../images/xcos_maglev_breadboard.png)

Het Fritzing-bestand staat in `maglev/support/fritzing/maglev_breadboard.fzz`. Bovenaan het breadboard lopen de 12 V en GND, onderaan de 5 V en GND. Houd de draden van de spoel en de shunt kort en leg de GND van de 12 V en die van het board op één punt samen.

## Het Xcos-model

Het script `maglev_zweefbal.sce` bouwt twee diagrammen:

| Bestand | Wat |
| --- | --- |
| `maglev_hil.zcos` | Het model voor het board: superblock `HIL` met ADC 0, 1, 4 en DAC 0. Dit genereer je en zet je op de ESP32. |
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
| 5 | spoelstroom [A], uit de shuntspanning op ADC 4 |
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
