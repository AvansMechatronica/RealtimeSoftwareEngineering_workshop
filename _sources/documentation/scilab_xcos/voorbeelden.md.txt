# Voorbeelden

Wil je eerst één in- of uitgang van het board controleren, gebruik dan de [testmodellen](testmodellen.md).

In `scilab/nodemcu_xcos/examples` staan negen voorbeelden. Elk voorbeeld is een Scilab-script dat het Xcos-diagram opbouwt, opslaat als `.zcos` in dezelfde map en opent in Xcos. Met `generate_all_examples.sce` maak je ze allemaal in één keer (zie hieronder). De commando's gaan uit van de werkmap `scilab/nodemcu_xcos` (zie [Werkmap instellen](installatie.md#werkmap-instellen)).

```scilab
exec("nodemcu_loader.sce", -1);
exec("examples/example2_pid_adc_dac.sce", -1);
```

Vervang `example2_pid_adc_dac` door de naam van het voorbeeld dat je wilt openen.

**Alle voorbeelden in één keer omzetten.** Het script `generate_all_examples.sce` voert alle voorbeeldscripts uit en maakt de `.zcos`-bestanden in de map `examples`, zonder ze te openen. Het laadt de bibliotheek zelf als dat nog niet gebeurd is.

```scilab
exec("examples/generate_all_examples.sce", -1);
```

Wil je ze daarna ook allemaal in Xcos openen, zet dan eerst `nmv_open = %t;` en voer het script uit. Doe dit opnieuw na een update van de toolbox, zodat de diagrammen de nieuwste blokken en parameters hebben.

In alle voorbeelden heet de superblock `HIL` en staan de instelbare waarden in de context (*Simulatie → Context instellen*, zie [De context](workflow.md#de-context-parameters-op-een-plek)). In de blokdialogen zie je daarom namen als `T` en `clk_bron` in plaats van getallen. Daar kies je ook de klok: `T` is de klokperiode en `clk_bron` de klokbron (`1` = de interne timer van de ESP32, zonder kabel; `0` = de klokgenerator van het shield via J6 → J11). Standaard is dat de interne timer met `T = 0.002` (500 Hz). Kies je `clk_bron = 0` met de klokgenerator, zet dan ook `T = 0.001` (J6 pin 7, 1 kHz): de klokgenerator heeft geen 500 Hz. Met `verbinding` kies je de live verbinding met Scilab (`0` = USB, `1` = WiFi-netwerk, `2` = hotspot); netwerknaam en wachtwoord stel je in het blok *VERBINDING* (NODEMCU_COMM) linksboven in.

| Script | Wat | Scopes |
| --- | --- | --- |
| `example1_io_test.sce` | ADC 0,1 → versterking K → DAC 0,1 en DI 1..3 → DO 2..4 | ADC 0/1, DI 1..3 |
| `example2_pid_adc_dac.sce` | PID-regelaar: ref = ADC 1 (+ `ref_test`), meting = ADC 0, stuurspanning → DAC 0 | ref en meting, stuurspanning |
| `example3_positie_encoder.sce` | PD-positieregeling: encoder 0 → regelaar → DAC 0 | ref en positie, stuurspanning |
| `example4_klokcontrole.sce` | Teller op de klok; DO 5 knippert met `f_blink` | tellerstand |
| `example5_scopemeter.sce` | Scope-meter: ADC 0..3 en DI 1..3 bekijken | 4 analoge kanalen, 3 digitale |
| `example6_signaalgenerator.sce` | Signaalgenerator: sinus, blok, driehoek en zaagtand op DAC 0..3 | de vier golfvormen |
| `example7_pid_live.sce` | PID zoals voorbeeld 2, met Kp, Ki en Kd live instelbaar vanuit Scilab | ref en meting, stuurspanning |
| `example8_pwm.sce` | PWM: lamp dimt op en neer (DO 5), motor via H-brug (DO 0..2) met live instelbare snelheid | lamp en snelheid |
| `example9_positie_hbrug.sce` | Positieregeling zoals voorbeeld 3, met PWM via een H-brug in plaats van de DAC | ref en positie, stuurspanning |

## Voorbeeld 1: I/O-test

Controleert de bedrading en de vertraging. Zet een spanning op ADC 0 of 1 (functiegenerator) en meet de DAC met een oscilloscoop: de vertraging is hoogstens één klokperiode.

## Voorbeeld 2: PID-regelaar ADC → regelaar → DAC

![Blokschema van voorbeeld 2: PID-regelaar van ADC naar DAC](../../images/xcos_voorbeeld2_schema.svg)

| Context | Standaard | Betekenis |
| --- | --- | --- |
| `T` | 0.002 | klokperiode [s] (500 Hz) |
| `Kp`, `Ki`, `Kd` | 0.2, 100, 0 | PID-parameters |
| `ref_test` | 2 | testreferentie [V]; zet op 0 als ADC 1 de referentie geeft |

In de simulatie leest ADC 0 de vorige waarde van DAC 0 terug. Het "proces" is dus één tijdstap vertraging, en je ziet de meting naar 2 V lopen:

![Simulatie van voorbeeld 2: referentie, meting en stuurspanning](../../images/xcos_voorbeeld2_pid.png)

Precies dit verloop kwam ook uit de gegenereerde C-code op de pc (`target/host_test/run_tests.sh`), dus de code voor het board rekent hetzelfde als de simulatie. Op het board sluit je het proces (of voor een eerste test een draadje van DAC 0 naar ADC 0) zelf aan.

## Voorbeeld 3: positieregeling met encoder

PD-regelaar `C(z) = [(Kp+Kd/T) z − Kd/T] / z` op de encoderpositie in radialen. De stuurspanning gaat via DAC 0 naar de motorversterker; bij stoppen gaat de DAC naar 0 V.

In de simulatie integreert de encoder de DAC-spanning. De stuurspanning loopt eerst in de begrenzer (10 V), de positie loopt daardoor lineair op tot vlak bij de referentie:

![Simulatie van voorbeeld 3: referentie, positie en stuurspanning](../../images/xcos_voorbeeld3_positie.png)

:::{danger}
Stem `Kp` en `Kd` op de echte opstelling voorzichtig af: begin laag, houd de noodstop binnen handbereik en controleer `ppr` (pulsen per omwenteling × telmodus). Een verkeerd teken in de terugkoppeling laat de slede tegen de eindstop rijden.
:::

## Voorbeeld 4: klokcontrole

Een teller loopt van 1 tot 2N op de klok; DO bit 5 is hoog als de teller boven N staat.

![Simulatie van voorbeeld 4: tellerstand](../../images/xcos_voorbeeld4_klok.png)
 Met `T = 2 ms` en `f_blink = 1 Hz` (`N = 250`) knippert DO 5 met 1 Hz. Meet de uitgang met een oscilloscoop: wijkt de frequentie af, dan klopt de klok niet met `T` of worden interrupts gemist (controleer met `s` in de seriële monitor). Dit is een goede eerste test van een nieuwe opstelling.

## Voorbeeld 5: scope-meter

Het board als eenvoudige 4-kanaals oscilloscoop met logic-analyzer: ADC 0..3 gaan naar scope 1 (−10..+10 V), DI 1..3 naar scope 2. Er zit geen regelaar in; de superblock leest alleen.

- **Bemonstering** gebeurt op de klok (500 Hz bij T = 2 ms).
- **Weergave** op het board gaat via Teleplot met de streamfrequentie (standaard 100 Hz, zie [Realtime-gedrag en scopes](realtime.md#scopes-op-het-board-teleplot)). Volgens Nyquist zie je dan signalen tot ongeveer 50 Hz goed. Wil je snellere signalen zien, verhoog dan de streamfrequentie met het vierde argument van `nodemcu_prepare_target` (en eventueel de baudrate), of stream minder kanalen.
- **In de simulatie** op de pc zijn de ingangen 0, want er is geen hardware. Sluit op het board een functiegenerator aan, of de uitgangen van voorbeeld 6 (DAC 0..3 → ADC 0..3).

## Voorbeeld 6: signaalgenerator

Vier `NODEMCU_GEN`-blokken maken een sinus, blok, driehoek en zaagtand; een MUX zet ze samen op `NODEMCU_DAC` met kanalen `[0 1 2 3]` en op de scope. Amplitude `A` (5 V) en frequentie `f` (1 Hz) staan in de context.

![Simulatie van voorbeeld 6: vier golfvormen](../../images/xcos_voorbeeld6_signaalgenerator.png)

Precies dezelfde golfvormen kwamen uit de gegenereerde C-code op de pc (`target/host_test/run_tests.sh`). Meet de uitgangen op het board met een oscilloscoop, of verbind DAC 0..3 met ADC 0..3 en bekijk ze met voorbeeld 5.

:::{tip}
De DAC-uitgang verandert alleen bij een klokflank. Bij T = 2 ms en f = 1 Hz bestaat een periode uit 500 stapjes; bij f = 50 Hz nog maar 10. Kies f ruim onder 1/(20·T) voor een gladde sinus.
:::

## Voorbeeld 7: PID met live parameters

Dezelfde regellus als voorbeeld 2, maar de PID is opgebouwd uit drie takken met [NODEMCU_PARAM](blokken.md#nodemcu-param-live-instelbare-parameter)-versterkingen, zodat je Kp, Ki en Kd tijdens het draaien kunt veranderen:

$$
u = K_p\,e + K_i \cdot \underbrace{\frac{T z}{z-1}}_{\text{integrator}} e + K_d \cdot \underbrace{\frac{z-1}{T z}}_{\text{differentiator}} e
$$

| Parameter | Begin | Bereik |
| --- | --- | --- |
| `Kp` | 0.2 | 0 .. 5 |
| `Ki` | 100 | 0 .. 500 |
| `Kd` | 0 | 0 .. 0.01 |

In de simulatie gelden de beginwaarden; het gedrag is dan gelijk aan voorbeeld 2. Op het board start je de bridge en `nodemcu_live()` (zie [Live verbinding met Scilab](live.md)) en stem je de regelaar af met de schuifregelaars terwijl je de respons ziet.

Op de pc is gecontroleerd dat de gegenereerde code de parameters live overneemt en begrenst (Kp = 99 wordt 5).

## Voorbeeld 8: PWM voor lamp en motor

Een lamp op DO-bit 5 dimt op en neer (`NODEMCU_PWM`, gevoed door een sinus van 0 tot 1). Een motor op een L298N (`NODEMCU_HBRIDGE`, DO-bit 0, 1, 2) draait met de live parameter `snelheid`. Het [aansluiten](../libraries/pwm_lib.md#aansluiten) staat bij de PWM-bibliotheek; zonder modules volg je de uitgangen op de leds van het shield.

De motor staat stil bij de start. Verander de snelheid met `nodemcu_live()` of:

```scilab
nodemcu_set("snelheid", 0.3)    // -1 .. 1, het teken is de draairichting
```

| Context | Standaard | Betekenis |
| --- | --- | --- |
| `f_lamp` | 0.5 | dimfrequentie van de lamp [Hz] |
| `brug_type` | 1 | `1` = L298N, `2` = IBT-4, `3` = IBT-2 |
| `brug_bits` | `[0 1 2]` | DO-bits van de H-brug; bij de IBT-4 bijv. `[0 1]`, bij de IBT-2 `[0 1 2]` (RPWM, LPWM, EN) |

## Voorbeeld 9: positieregeling met H-brug

Dezelfde PD-regelaar als [voorbeeld 3](#voorbeeld-3-positieregeling-met-encoder), maar de motor krijgt zijn spanning via PWM en een H-brug in plaats van via de DAC en een motorversterker. `Vm` is de voedingsspanning van de H-brug (standaard 12 V): een stuurspanning van `Vm` geeft 100 % duty cycle. Daardoor houden `Kp` en `Kd` de eenheid V/rad en V·s/rad. `brug_type` en `brug_bits` werken zoals bij voorbeeld 8.

In de simulatie telt encoder 0 op met de H-brug waarvan de eerste bit 0 of 1 is, en loopt de positie naar 2π rad.

:::{danger}
De motor beweegt **direct na de start** naar `ref_pos`. Voor deze opstelling gelden dezelfde waarschuwingen als bij voorbeeld 3: begin met een lage `Kp`. Draait de motor van de referentie weg, stop dan met `q` en verwissel de twee motordraden.
:::

## Eigen diagrammen via een script

`examples/nodemcu_voorbeeld_lib.sci` bevat de hulpfuncties die de voorbeelden gebruiken. Ze zorgen ook voor een nette opmaak: blokken op vaste posities, haakse verbindingen en een *klokbus* voor de activaties.

| Functie | Wat |
| --- | --- |
| `nmv_add(d, blok, x, y)` | blok plaatsen met linkerbovenhoek (x, y); Xcos-coördinaten in pixels, y naar beneden |
| `nmv_link(d, [blok poort], [blok poort], via)` | haakse datalink; `via` is leeg (automatisch), een x-positie voor de knik, of eigen tussenpunten |
| `nmv_split(d, [blok poort], x, y, via)` | aftakking op punt (x, y); daarna `[ks 1]` en `[ks 2]` als bron |
| `nmv_clockbus(d, bron, rijen)` | activaties als bus: per rij een horizontale lijn op hoogte `busY` met verticale aftakkingen naar de blokken |
| `nmv_adc`, `nmv_dac`, `nmv_di`, `nmv_do`, `nmv_pwm`, `nmv_hbridge`, `nmv_gen`, `nmv_param`, `nmv_const`, `nmv_gain`, `nmv_sat`, `nmv_dlr`, `nmv_mux`, `nmv_out` | blokken met parameters |
| `nmv_superblock(d, naam, uitgangsgroottes)` | de superblock |
| `nmv_toplevel(sb, scopes, context, tf, titel)` | hoogste niveau met klok, superblock en scopes |

Kopieer een voorbeeldscript als startpunt. Tip: leg de blokken van één signaalpad op dezelfde hoogte van de poorten (zie de commentaren in de scripts), dan worden de verbindingen recht.
