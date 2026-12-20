# Magnetische zweefbal (maglev) in Xcos

`maglev_zweefbal.sce` bouwt twee diagrammen in deze map:

| Bestand | Wat |
|---|---|
| `maglev_hil.zcos` | Regelaar voor het RTSW-board (superblock `HIL`, 1 kHz). ADC 0 = H1, ADC 1 = H2, ADC 4 = spanning over Rs, DAC 0 = stuurspanning naar de stroombron. |
| `maglev_simulatie.zcos` | Dezelfde regelaar met een procesmodel van bal, spoel en hall-sensoren, om op de pc af te stemmen. |

```scilab
exec("<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce", -1);
exec("<pad>/scilab/nodemcu_xcos/maglev/maglev_zweefbal.sce", -1);
```

## Regelaar
- Meting: `y = teken * ((H1 - Vq) - kc * (H2 - Vq))`, het spoelveld wordt met H2 weggerekend.
- Setpoint: `r = ref + A_sin * sin(2 pi f_sin t)`.
- PID: `u = u0 + Kp e + Ki I(e) + Kd D(e)`, met gefilterde D-actie (Tf), begrensd op 0..10 V.
- **Kp, Ki, Kd, u0 en ref** zijn NODEMCU_PARAM-blokken: live in te stellen op het board met
  `nodemcu_live()` of bijvoorbeeld `nodemcu_set("Kp", 90)`. Grenzen: Kp 0..300, Ki 0..2000, Kd 0..5, u0 0..10 V, ref 0..2 V.
- Beginwaarden staan in de context (Simulatie > Context instellen): Kp = 80, Ki = 300, Kd = 1.5, u0 = 4.7 V.

## Monitors
1. setpoint r en meting y, 2. fout e, 3. P-, I- en D-deel, 4. stuurspanning u (DAC 0),
5. spoelstroom, 6. ruwe hall-spanningen H1 en H2, en in de simulatie 7. balpositie in mm.

## Getest (Scilab 2024.0, Linux)
- Beide diagrammen compileren en simuleren.
- Simulatie: bal losgelaten op 12 mm, zonder sinus na ~0,5 s stabiel op 10 mm; met de standaard A_sin = 0.02 V danst hij tussen 9,4 en 10,9 mm.
  Bij A_sin groter dan ~0.04 V valt de bal in het model, omdat de spoel op die afstand te zwak wordt.

## Eerst meten op de echte opstelling
De procesparameters zijn schattingen. Meet en pas aan in de context:
- `kc`: zonder bal stroom door de spoel, kc = verandering H1 / verandering H2.
- `ref`: y met de bal op de gewenste hoogte (vasthouden of op een afstandsstukje).
- `teken`: zo kiezen dat y groter wordt als de bal dichter bij de spoel komt.
- `u0`: stuurspanning waarbij de bal ongeveer blijft hangen.
Let ook op: de magneet in de bal trekt de ijzerkern al aan zonder stroom. Kies de zweefhoogte zo dat die kracht kleiner is dan het gewicht, anders klikt de bal tegen de spoel.

## Hardware
In `support/` staan de tekeningen en de hardware:
- `schema/`: aansluitschema, opstelling en veldtekening.
- `fritzing/`: breadboard-opbouw.
- `kicad/`: KiCad-schema en printplaat (64 × 50 mm) met 78L05 voor de hall-sensoren, pin-headers naar het board en de sensoren, Gerbers (`maglev_gerbers.zip`) en `componentenlijst.md` met Tinytronics-links (ca. € 32).
- `globe/`: 3D-print van de zwevende wereldbol.

Uitleg staat in de documentatie, hoofdstuk *Project: magnetische zweefbal (maglev)*.
