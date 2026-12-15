# Voorbeelden NodeMCU HIL

Elk voorbeeld is een Scilab-script dat het Xcos-diagram opbouwt, als `.zcos`
opslaat in deze map en opent in Xcos. Alle voorbeelden hebben dezelfde opbouw:

```
NODEMCU_CLK ──activatie──▶ superblock "HIL" ──uitgangen──▶ scopes (CSCOPE)
                │                                             ▲
                └──────────────activatie──────────────────────┘
```

In de superblock zitten de NODEMCU-I/O-blokken en de regelaar. De
superblock-uitgangen zijn de signalen die je wilt zien. Linksboven staat het
blok VERBINDING (NODEMCU_COMM) voor de live verbinding met Scilab.

- **Op de pc** tonen de scopes de gesimuleerde signalen.
- **Op het board** streamt de runtime dezelfde signalen over de seriële poort
  (Teleplot-formaat `>p<uitgang>_<element>:tijd_ms:waarde`), te bekijken met de
  Teleplot-extensie in VS Code (HANDLEIDING.md, hoofdstuk 7), of live in Scilab
  met `nodemcu_live()` via USB of WiFi.

| Script | Wat | Scopes |
|--------|-----|--------|
| `example1_io_test.sce` | ADC 0,1 → K → DAC 0,1 en DI 1..3 → DO 2..4; bedrading en vertraging testen | ADC 0/1, DI 1..3 |
| `example2_pid_adc_dac.sce` | PID-regelaar: ref = ADC 1 (+ ref_test), y = ADC 0, u → DAC 0 | ref en y, u |
| `example3_positie_encoder.sce` | PD-positieregeling: encoder 0 → regelaar → DAC 0 | ref en positie, u |
| `example4_klokcontrole.sce` | teller op de klok; DO 5 knippert met f_blink (controle van de klokgenerator) | tellerstand |
| `example5_scopemeter.sce` | scope-meter: ADC 0..3 en DI 1..3 bekijken (op de pc zijn de ingangen 0) | 4 analoog, 3 digitaal |
| `example6_signaalgenerator.sce` | signaalgenerator: sinus, blok, driehoek, zaagtand op DAC 0..3 (NODEMCU_GEN) | de vier golfvormen |
| `example7_pid_live.sce` | PID met Kp, Ki, Kd als NODEMCU_PARAM: live afstemmen met nodemcu_live() | ref en meting, stuurspanning |
| `example8_pwm.sce` | PWM: lamp dimt op en neer (DO 5), motor via H-brug (DO 0..2) met live instelbare snelheid | lamp en snelheid |
| `example9_positie_hbrug.sce` | positieregeling zoals voorbeeld 3, met PWM via een H-brug | ref en positie, u |

Parameters staan in de **context** van het diagram (*Simulatie > Context
instellen*): klokperiode `T`, DI-bit van de klok `clk_bit`, klokbron `clk_bron`
(standaard 1 = interne timer met `T = 0.002`, 500 Hz; 0 = J11-ingang), live verbinding `verbinding` (0 = USB,
1 = WiFi-netwerk, 2 = hotspot) en per voorbeeld bijv. `Kp`, `Ki`, `Kd`. Pas ze
daar aan; alle blokken gebruiken die namen.

## Gebruik

Alle voorbeelden in één keer omzetten naar `.zcos` (zonder ze te openen):

```scilab
exec("<pad>/scilab/nodemcu_xcos/examples/generate_all_examples.sce", -1);
```

Met `nmv_open = %t;` vooraf worden ze ook geopend in Xcos.

Eén voorbeeld:

```scilab
exec("<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce", -1);
exec("<pad>/scilab/nodemcu_xcos/examples/example2_pid_adc_dac.sce", -1);
```

Simuleer daarna in Xcos en volg HANDLEIDING.md vanaf hoofdstuk 6 om het op het
board te zetten (de superblock heet in alle voorbeelden `HIL`).

`nodemcu_voorbeeld_lib.sci` bevat de hulpfuncties (blok plaatsen, links,
activatie-splitsingen, superblock en scopes); handig als je zelf diagrammen
via een script wilt maken.

## Let op

- Niet getest in Scilab (de opzet is gemaakt zonder Scilab-installatie). Lukt
  het automatisch evalueren aan het eind van een script niet, open dan het
  diagram en kies *Simulatie > Context instellen > OK*.
- De PID (voorbeeld 2) heeft geen anti-windup.
- Stem regelaars op het echte board voorzichtig af; begin met lage
  versterkingen en houd de noodstop binnen handbereik.
