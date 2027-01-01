# Maglev-driver: KiCad-project

KiCad-schema en printontwerp van de stroombron-driver voor de magnetische zweefbal. De schakeling is gelijk aan `support/schema/maglev_aansluitschema` en het Fritzing-breadboard.

## Bestanden

| Bestand | Inhoud |
| --- | --- |
| `maglev.kicad_pro` | KiCad-project (netklassen Default 0,4 mm en Vermogen 1,2 mm) |
| `maglev.kicad_sch` | schema (A3) |
| `maglev.kicad_pcb` | print 64 × 50 mm, 2 lagen, GND-vlak boven en onder, 4 × M3 |
| `componentenlijst.md` | onderdelen met Tinytronics-links en prijzen |
| `maglev_schema.pdf` / `.png` | schema als PDF en plaatje |
| `maglev_pcb_voorkant.png`, `maglev_pcb_achterkant.png` | koper + opdruk (achterkant gespiegeld, zoals je erop kijkt) |
| `maglev_gerbers.zip`, `fabricage/` | Gerbers + boorbestand, direct te uploaden bij JLCPCB, PCBWay, Aisler e.d. |
| `maglev_drc.rpt` | DRC-rapport |
| `scripts/` | generatorscripts (KiCad 7 + kiutils + Freerouting), `maak_alles.sh` bouwt alles opnieuw |

## Onderdelen

Zie [componentenlijst.md](componentenlijst.md) voor de volledige lijst met Tinytronics-links en prijzen.

Wijzigingen in v2 (20-12-2026):
- 78L05 (U2) met C7 100 nF en C8 1 µF maakt 5 V voor de hall-sensoren uit de 12 V.
- J1 (RTSW-board, 5-polig) en J4/J5 (hall-sensoren, 3-polig) zijn pin-headers met 2,54 mm steek, met pinnamen op de opdruk. J1: 1 DAC0, 2 ADC3 (spoelstroom), 3 ADC2 (H1), 4 ADC1 (H2), 5 GND.
- 12 V komt binnen via DC-jack J3 op de print (5,5/2,1 mm, opening aan de linkerrand).
- D2 is nu ook een 1N5822 en R3 is 150 Ω, omdat de 1N5819 en 100 Ω niet los bij Tinytronics te koop zijn.
- v3: print verkleind van 90 × 66 naar 64 × 50 mm; weerstanden op 7,62 mm steek, D1/D2 op 12,7 mm, RS1 op 27,94 mm, alles liggend (behalve Q1 met koellichaam, C3, U2 en de connectoren).
- Q1 staat iets verder van de rand, zodat het TO-220-koellichaam op de print past (omtrek op de opdruk).

## Controle

- Netlijst uit het schema gecontroleerd: 14 netten, gelijk aan het aansluitschema plus de 5V-regelaar.
- Print gerouteerd met Freerouting; DRC: 0 niet-verbonden pads, geen clearance-fouten. Over blijven 5 opdruk-overlappingen (alleen tekst) en meldingen dat de footprint-bibliotheken niet in de testomgeving geconfigureerd waren.
- Gemaakt met KiCad 7; opent ook in KiCad 8 en 9 (die zetten het bestand bij opslaan om naar het nieuwe formaat).
