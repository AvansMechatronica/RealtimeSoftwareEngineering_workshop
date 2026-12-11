# Voorbeelden

In `scilab/nodemcu_xcos/examples` staan vier voorbeelden. Elk voorbeeld is een Scilab-script dat het Xcos-diagram opbouwt, opslaat als `.zcos` in dezelfde map en opent in Xcos.

```scilab
exec("<repo>/scilab/nodemcu_xcos/nodemcu_loader.sce", -1);
exec("<repo>/scilab/nodemcu_xcos/examples/voorbeeld2_pid_adc_dac.sce", -1);
```

In alle voorbeelden heet de superblock `HIL` en staan de instelbare waarden in de context (*Simulatie → Context instellen*).

| Script | Wat | Scopes |
| --- | --- | --- |
| `voorbeeld1_io_test.sce` | ADC 0,1 → versterking K → DAC 0,1 en DI 1..3 → DO 2..4 | ADC 0/1, DI 1..3 |
| `voorbeeld2_pid_adc_dac.sce` | PID-regelaar: ref = ADC 1 (+ `ref_test`), meting = ADC 0, stuurspanning → DAC 0 | ref en meting, stuurspanning |
| `voorbeeld3_positie_encoder.sce` | PD-positieregeling: encoder 0 → regelaar → DAC 0, ESCON enable/power-on via DO 0/1 | ref en positie, stuurspanning |
| `voorbeeld4_klokcontrole.sce` | Teller op de klok; DO 5 knippert met `f_blink` | tellerstand |

## Voorbeeld 1: I/O-test

Controleert de bedrading en de vertraging. Zet een spanning op ADC 0 of 1 (functiegenerator) en meet de DAC met een oscilloscoop: de vertraging is hoogstens één klokperiode. DO bit 0 en 1 (ESCON) worden bewust niet gebruikt.

## Voorbeeld 2: PID-regelaar ADC → regelaar → DAC

```text
 ADC1 ─▶(+)─▶ ref ─┬─▶(+)─▶ PID (DLR) ─▶ begrenzer ±10 V ─┬─▶ DAC0
 ref_test ─┘       │  (−)                                 └─▶ scope 2
 ADC0 ─▶ meting ───┴───┘
 ref, meting ─▶ MUX ─▶ scope 1
```

| Context | Standaard | Betekenis |
| --- | --- | --- |
| `T` | 0.001 | klokperiode [s] |
| `Kp`, `Ki`, `Kd` | 0.2, 100, 0 | PID-parameters |
| `ref_test` | 2 | testreferentie [V]; zet op 0 als ADC 1 de referentie geeft |

In de simulatie leest ADC 0 de vorige waarde van DAC 0 terug. Het "proces" is dus één tijdstap vertraging, en je ziet de meting naar 2 V lopen:

![Simulatie van voorbeeld 2: referentie, meting en stuurspanning](../../images/xcos_voorbeeld2_pid.png)

Precies dit verloop kwam ook uit de gegenereerde C-code op de pc (`target/host_test/run_tests.sh`), dus de code voor het board rekent hetzelfde als de simulatie. Op het board sluit je het proces (of voor een eerste test een draadje van DAC 0 naar ADC 0) zelf aan.

## Voorbeeld 3: positieregeling met encoder

PD-regelaar `C(z) = [(Kp+Kd/T) z − Kd/T] / z` op de encoderpositie in radialen. DO bit 0 en 1 staan hoog zolang het model draait; bij stoppen gaat de ESCON uit en de DAC naar 0 V.

In de simulatie integreert de encoder de DAC-spanning. De stuurspanning loopt eerst in de begrenzer (10 V), de positie loopt daardoor lineair op tot vlak bij de referentie:

![Simulatie van voorbeeld 3: referentie, positie en stuurspanning](../../images/xcos_voorbeeld3_positie.png)

:::{danger}
Stem `Kp` en `Kd` op de echte opstelling voorzichtig af: begin laag, houd de noodstop binnen handbereik en controleer `ppr` (pulsen per omwenteling × telmodus). Een verkeerd teken in de terugkoppeling laat de slede tegen de eindstop rijden.
:::

## Voorbeeld 4: klokcontrole

Een teller loopt van 1 tot 2N op de klok; DO bit 5 is hoog als de teller boven N staat.

![Simulatie van voorbeeld 4: tellerstand](../../images/xcos_voorbeeld4_klok.png)
 Met `T = 1 ms` en `f_blink = 1 Hz` (`N = 500`) knippert DO 5 met 1 Hz. Meet de uitgang met een oscilloscoop: wijkt de frequentie af, dan klopt de klokgenerator niet met `T` of worden interrupts gemist (controleer met `s` in de seriële monitor). Dit is een goede eerste test van een nieuwe opstelling.

## Eigen diagrammen via een script

`examples/nodemcu_voorbeeld_lib.sci` bevat de hulpfuncties die de voorbeelden gebruiken. Ze zorgen ook voor een nette opmaak: blokken op vaste posities, haakse verbindingen en een *klokbus* voor de activaties.

| Functie | Wat |
| --- | --- |
| `nmv_add(d, blok, x, y)` | blok plaatsen met linkerbovenhoek (x, y); Xcos-coördinaten in pixels, y naar beneden |
| `nmv_link(d, [blok poort], [blok poort], via)` | haakse datalink; `via` is leeg (automatisch), een x-positie voor de knik, of eigen tussenpunten |
| `nmv_split(d, [blok poort], x, y, via)` | aftakking op punt (x, y); daarna `[ks 1]` en `[ks 2]` als bron |
| `nmv_clockbus(d, bron, rijen)` | activaties als bus: per rij een horizontale lijn op hoogte `busY` met verticale aftakkingen naar de blokken |
| `nmv_adc`, `nmv_dac`, `nmv_di`, `nmv_do`, `nmv_const`, `nmv_gain`, `nmv_sat`, `nmv_dlr`, `nmv_mux`, `nmv_out` | blokken met parameters |
| `nmv_superblock(d, naam, uitgangsgroottes)` | de superblock |
| `nmv_toplevel(sb, scopes, context, tf, titel)` | hoogste niveau met klok, superblock en scopes |

Kopieer een voorbeeldscript als startpunt. Tip: leg de blokken van één signaalpad op dezelfde hoogte van de poorten (zie de commentaren in de scripts), dan worden de verbindingen recht.
