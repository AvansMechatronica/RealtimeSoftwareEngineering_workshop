# Magneethouder voor de zweefbal (v2)

Standaard voor de elektromagneet (Ø40 × 20 mm, JF-XP4020). De onderkant van de magneet hangt 100 mm boven de basisplaat van Ø120 mm, op drie gebogen benen. De driverprint (64 × 50 mm) zit op één been. Boven dat been zit de uitsparing voor de draaduitvoer.

Onder in de houderring zit een rand van 2 mm dik die 2 mm onder de magneet steekt, zodat de magneet er niet uit kan vallen. In het midden loopt een brug met een plek voor hall-sensor H1. Hall-sensor H2 ligt in een uitsparing aan de onderkant van het deksel.

## Printen

De STL's in `stl/` liggen al goed op het printbed en zijn ontworpen om zonder support te printen.

| Bestand | Aantal | Maat op het bed (mm) |
| --- | --- | --- |
| `basisplaat.stl` | 1 | 120 × 120 × 6 |
| `been_print.stl` | 1 | 41 × 102 × 14 |
| `been_2x.stl` | **2** | 40 × 102 × 14 |
| `houderring.stl` | 1 | 78 × 88 × 23 |
| `deksel.stl` | 1 | 57 × 58 × 5 |
| `printdrager.stl` | 1 | 50 × 64 × 8 |

Advies: PETG (de spoel kan warm worden en PLA wordt rond 60 °C zacht), laag 0,2 mm, 4 wanden, 30 % vulling. Massief geprint is het samen hooguit 200 g.

## Bevestigingsmateriaal

| Aantal | Onderdeel | Waarvoor |
| --- | --- | --- |
| 18 | M2,5 × 10, cilinder- of bolkop | voeten 6, bovenkant benen 3, deksel 3, printdrager 2, driverprint 4 |
| 18 | M2,5-moer (sleutelwijdte 5 mm, 2 mm hoog) | in de gleuven en de zeskantgaten |
| 1 | M5 × 16 met ring | magneet aan het deksel |

De verzonken gaten zijn Ø5,6 × 2,6 mm, dus de kop mag hooguit Ø5,5 mm en 2,5 mm hoog zijn. Verzonken schroeven (platte kop) dragen hier niet goed.

## Hall-sensoren

De uitsparingen zijn gemaakt voor een behuizing van ongeveer 4 × 3 × 1,6 mm (SS49E/OH49E).

- **H1** ligt in het midden van de brug, tegen de pool van de magneet, met de bedrukte kant naar beneden. De draden lopen door de goot en door het gat in de ringwand naar buiten, naast het printbeen.
- **H2** ligt aan de onderkant van het deksel, op 10 mm van het midden, met dezelfde kant naar beneden als H1. De draden komen bij de draaduitsparing naar buiten.

De goten zijn 5,4 mm breed en 1,9 mm diep: drie dunne draden naast elkaar. Isoleer de soldeerpunten met dunne krimpkous of kaptontape. Zet een sensor die speling heeft vast met een druppel lijm.

Het gat voor H1 is te klein voor een Dupont-huisje. Steek de draden er eerst doorheen en klik daarna pas het huisje op de contacten.

## Monteren

1. Schuif de moeren in de gleuven en schroef de benen van onderaf op de basisplaat.
2. Leg H1 in de brug en steek de draden naar buiten.
3. Schroef de houderring op de benen. De draaduitsparing komt boven het printbeen.
4. Leg H2 in het deksel en schroef de magneet er met de M5-bout onder, met de draaduitvoer aan de kant van de goot voor H2.
5. Laat de magneet van boven in de ring zakken en schroef het deksel vast.
6. Schroef eerst de printdrager op het been en daarna de print op de drager, met de spoelklem J2 boven.
7. Bind de draden met een tie-wrap aan het printbeen en sluit H1 aan op J4 en H2 op J5.

## Maten aanpassen

Open `magneethouder.FCStd` in FreeCAD 1.1 en wijzig de waarden in het rekenblad `Maten`. Druk daarna op F5 en exporteer het onderdeel opnieuw. De groep `Referentie_niet_printen` bevat de magneet, de sensoren, de bol en de print, alleen om de passing te bekijken.

`maak_houder.py` bouwt het FreeCAD-bestand opnieuw op. `magneethouder.step` is voor andere CAD-programma's.
