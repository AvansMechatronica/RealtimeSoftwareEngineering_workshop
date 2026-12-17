# Positieregeling slede (ControlLoop_LastRegeling_AdjustableBW)

Analyse van `workspace/examples/ControlLoop_LastRegeling_AdjustableBW` (ESP32, PlatformIO, ESP32-framework met FreeRTOS), inclusief de gebruikte bibliotheken in `workspace/libraries`. Zie ook de projectbeschrijving onder [Voorbeeldprogramma's](../examples/ControlLoop_LastRegeling_AdjustableBW.md).

## Kernpunten

**Wat het project doet.** Het project regelt de positie van een slede die via een tandriem wordt aangedreven. Mechanisch is dat een tweemassasysteem: motor + poelie 1 + slede 1, dan de riem, dan poelie 2 + slede 2. De slede volgt een vast, jerk-begrensd bewegingsprofiel over 0,15 m.

**De naam dekt de lading niet helemaal.** "LastRegeling" suggereert regeling op de lastkant, maar de code regelt de motorkant (`PosctrlRunControllerMotorSide`, encoderkanaal 1). Encoderkanaal 0 wordt alleen op nul gezet en nooit gelezen. De lastbandbreedte `wbl` wordt berekend, maar nergens gebruikt.

**De realtime-structuur is didactisch sterk.** Een hardware-timer van 1 kHz laat een ISR een binaire semafoor geven, en een taak doet daarna het werk (deferred interrupt processing). Daarnaast komen een queue (als mailbox), een event group, een mutex en een spinlock voor. Vrijwel alle FreeRTOS-primitieven van de module zitten in dit ene project.

**De belangrijkste risico's:**

1. De regeltaak draait op prioriteit 0, de laagste van het hele systeem.
2. Volgens de modelparameters in de code vraagt het bewegingsprofiel 4 tot 65 keer meer stuurspanning dan de DAC kan leveren (±10 V). De regelaar zit dus in verzadiging, zonder anti-windup.
3. Bij een bandbreedtefactor van 0,4 ligt de bandbreedte (128 Hz) te dicht bij de samplefrequentie (1 kHz). Daarbij geeft één encodertel al ongeveer 4 V stuurspanning.
4. Tijdens het regelen worden de eindschakelaars en de ESCON-overload niet bewaakt.
5. Bij een herstart wordt de toestand van de regelaar niet gereset. Elke nieuwe run begint daardoor met een sprong.

## Architectuur en taken

De applicatie bestaat uit drie eigen taken, plus vier taken uit de bibliotheken en het ESP32-framework. Alle eigen taken worden met `xTaskCreate` gestart, dus zonder vaste core.

![Taken, ISR en RTOS-objecten van het project](../../images/controlloop_taken_relaties.png)

Lees het diagram van boven naar beneden. De ISR en de twee hulptaken geven signalen en data via vier RTOS-objecten door aan `tsk_Control`. Die taak bereikt de hardware via de SPI-mutex. De taken links gaan allemaal vóór de regeltaak.

| Taak | Prioriteit | Stack | Activering | Functie |
| --- | --- | --- | --- | --- |
| `tsk_Printf` (ts_printf-lib) | configMAX_PRIORITIES − 2 (23) | 2 × min | queue met berichten | Thread-safe printen |
| `tsk_Heartbeat` | 1 | 2 × min | periodiek | Blauwe led laten knipperen |
| `CommandConsole` | 1 | 4096 B | seriële invoer | Commando's, waaronder `controlloopstats` |
| `loopTask` (ESP32) | 1 | standaard | `delay(500)` | Doet niets |
| `tsk_Control` | **0** | 4 × min | timersemafoor, 1 ms | Homing, regellus, herstart |
| `tsk_Button` | 0 | 4 × min | polling, 10 ms | Knop SW1 → herstartsemafoor |
| `tsk_ParamHandler` | 0 | 4 × min | polling, 10 ms | Potmeter (ADC 0) → bandbreedtefactor; knop 2 toont de waarde |

**Verloop.** Na het opstarten wacht `tsk_Control` via de event group tot beide hulptaken draaien. Daarna zet hij de ESCON aan, doet homing naar links, zet de encoders op nul en wacht op SW1. Elke run begint opnieuw met homing en een reset van de encoders. Daarna leest de taak de bandbreedtefactor (`xQueuePeek`), berekent de regelaarparameters en draait de 1 ms-lus tot SW1 opnieuw wordt ingedrukt.

### Synchronisatie-objecten

| Object | Type | Van → naar | Doel |
| --- | --- | --- | --- |
| `TimerInterruptSemaphore` | binaire semafoor | ISR → `tsk_Control` | 1 ms-tik doorgeven |
| `handle_RestartSemaphore` | binaire semafoor | `tsk_Button` → `tsk_Control` | Start en stop van een run |
| `handle_ParameterQueue` | queue, lengte 1 | `tsk_ParamHandler` → `tsk_Control` | Mailbox: `xQueueOverwrite` + `xQueuePeek` |
| `handle_ThreadEventGroup` | event group, BIT_0 en BIT_1 | hulptaken → `tsk_Control` | Opstart-rendez-vous |
| SPI-mutex (spi_lib) | mutex | alle SPI-gebruikers | Gedeelde bus voor QC, DAC en ADC |
| `controlLoopStatsLock` | spinlock (portMUX) | ISR, `tsk_Control`, console | Tellers voor statistiek |

De mailbox (lengte 1, overschrijven en peeken) is een goed voorbeeld van "de laatste waarde telt". De event group garandeert dat de queue gevuld is voordat de regeltaak hem leest. Die volgorde staat alleen impliciet in de code (zie ook punt 8 in `FREERTOS_ISSUES.md` in de projectmap).

## Regellus

De regelaar is een PID in serievorm met gefilterde D-actie (lead-lag met integrator). Hij is ingesteld volgens de stijfheidsregel en met Tustin gediscretiseerd. Daarbij komen een derdegraads bewegingsprofiel en versnellings-feedforward. Alles staat in `position_controller_motor.cpp`.

**Model.** Het model is een tweemassasysteem met riemstijfheid K12 = 1525 Nm/rad. Je1 ≈ 9,2·10⁻⁴ kgm² (motor via de 6,6:1-vertraging, poelie 1, slede 1) en Je2 ≈ 6,5·10⁻⁴ kgm² (slede 2, poelie 2). De resonantie ligt op ωr ≈ 2005 rad/s (319 Hz), de antiresonantie op ongeveer 245 Hz. De vraag in de code ("is this correct???? Hans???") over `Je1m`/`Je2m` is met ja te beantwoorden. Delen door i0² rekent de traagheid aan de lastzijde terug naar de motoras, en dat klopt met de eenheden van de encoderhoek en `fiemax`.

**Regelaar.**

$$
C(s) = K_p \frac{(1 + s\tau_d)(1 + s\tau_i)}{s\tau_i (1 + s\tau_f)}, \quad \tau_d = \frac{3}{\omega_b},\; \tau_i = \frac{10}{\omega_b},\; \tau_f = \frac{1}{3\omega_b},\; K_p = \frac{\omega_b^2 (J_{e1m}+J_{e2m})}{K_a K_t}
$$

De coëfficiënten p0..p2 en q0..q2 zijn een correcte Tustin-omzetting (s = 2/Ts · (1−z⁻¹)/(1+z⁻¹)); dat is nagerekend. De uitgang is een spanning naar de ESCON in stroommodus (Ka = 0,2 A/V, Kt = 0,0435 Nm/A).

**Sample-tijd.** Ts = 1 ms staat twee keer in de code: als `const double Ts = 0.001` en als `InitializePeriodicTimer(1000)`. Die twee zijn niet aan elkaar gekoppeld ("must match external clock!!"). De tijd van het profiel loopt via `tickCount`, dus via het aantal doorlopen lussen en niet via de werkelijke tijd.

**Instelbare bandbreedte.** De potmeter op ADC-kanaal 0 geeft een factor tussen 0,1 en 0,4, en ωb = factor · ωr. Een nieuwe waarde gaat pas in bij de volgende start met SW1, niet tijdens een run. Dat is veilig. De profielduur `tmax = 5·2π/ωb` schaalt mee, dus een hogere bandbreedte betekent ook een sneller (zwaarder) profiel. In de code staat dit gemarkeerd als "TEST"; het origineel gebruikte 0,3·ωr.

| Factor | ωb | Kp | Profielduur | fs / fb | Stuurspanning per encodertel (P / hoogfrequent) |
| --- | --- | --- | --- | --- | --- |
| 0,1 | 200 rad/s (32 Hz) | 166 V/rad | 157 ms | 31 | 0,25 V / 2,3 V |
| 0,4 | 802 rad/s (128 Hz) | 2657 V/rad | 39 ms | 7,8 | 4,1 V / 37 V |

**Setpoint en feedforward.** Het setpoint is een jerk-begrensd derdegraads profiel over xmax = 0,15 m. Dat is 30 rad motorhoek, ongeveer 19.600 encodertellen bij de 4096 tellen per omwenteling die de code aanneemt. Het profiel start na 0,1 s. De feedforward is `ffdM = J·α/C2`.

**Meetuitgangen.** DAC-kanaal 2 geeft het setpoint en kanaal 3 de regelfout. Daarmee is de regeling direct op een scope te volgen.

## Hardware-aansturing

Alle randapparatuur behalve de digitale I/O en knop 0 hangt aan één VSPI-bus met een chip-select-decoder van 3 bits. `ConfigureHardware()` initialiseert alles in één statische `HardwareConfig`, die als taakparameter wordt doorgegeven.

| Onderdeel | Chip | Gebruik in dit project |
| --- | --- | --- |
| Quadratuurteller | LS7366 (2 kanalen) | Kanaal 1 = motorencoder (teken omgekeerd); kanaal 0 wordt alleen gereset |
| DAC | MCP4922, ±10 V | Kanaal 0 = motorspanning naar ESCON; 2 = setpoint; 3 = fout |
| ADC | MCP3208 | Kanaal 0 = potmeter bandbreedte; 6 en 7 = knoppen 1 en 2 |
| Digitale I/O | dio_lib | In: eindschakelaar links/rechts, Atom-fout, ESCON-overload. Uit: ESCON enable, power-on |
| Knop SW1 | GPIO | Start en herstart (knop 0, `digitalRead`) |
| Motor + versterker | Faulhaber + ESCON | Stroomgestuurd, 6,6:1-vertraging, poelie R = 33 mm |

**Homing.** `MotorGotoHomePosition` zet een vaste spanning op de motor (−4 V links, +6 V rechts) en pollt de eindschakelaar in een busy-wait zonder time-out. Daarna wacht de taak 1 s.

**Opvallend.** De DAC-bibliotheek begrenst de spanning op ±10 V (`constrain`). Dat is de enige begrenzing in de stuurketen. `dio.SetBit(1)` in `StartApplicationTasks` zet de ESCON aan (power-on), maar staat er als magisch getal in plaats van `BIT_ESCON_POWERON`.

De herstartknop gebruikt een eigen globaal object `button restartButton`, en dat wordt nooit geïnitialiseerd. Het werkt toevallig, omdat knop 0 alleen `digitalRead` doet en de pin al door `hardwareConfig->buttons.Init` is ingesteld. Wordt de herstartknop ooit verplaatst naar knop 1 of 2, dan volgt een null-pointer (`m_adc`).

## Realtime-aspecten

De triggering is goed opgezet, maar de regeltaak heeft geen enkele voorrang en de rekentijd per cyclus is nooit gemeten.

- **Prioriteit.** `tsk_Control` draait op prioriteit 0, gelijk aan de idle-taak. De printf-taak (23) en de console-, heartbeat- en ESP32-looptaak (1) gaan allemaal voor. Vooral `tsk_Printf` veroorzaakt jitter: elke `ts_printf` uit een andere taak onderbreekt de regellus voor seriële uitvoer op 115200 baud.
- **Gemiste tikken.** Omdat de semafoor binair is, smelten twee tikken samen tot één als de lus te laat is. De ISR telt dat netjes (`missedTimerInterruptCount`). Regelaar en profiel nemen echter aan dat er precies 1 ms verstreken is. Een gemiste tik maakt het profiel trager, en de discrete regelaar klopt dan niet meer.
- **Statistiek.** `controlloopstats` deelt het aantal doorlopen lussen door de tijd sinds de start van de timer. Die tijd omvat ook homing en het wachten op SW1, dus de getoonde lusfrequentie is te laag en zegt weinig.
- **Core-affiniteit.** Er is geen pinning, dus de regeltaak kan tussen core 0 en 1 wisselen (punt 6 in `FREERTOS_ISSUES.md`).
- **Gedeelde SPI-bus.** De regeltaak deelt de SPI-mutex met `tsk_ParamHandler` (potmeter en knop 2 via de ADC). Nu is dat onschuldig, omdat beide op prioriteit 0 staan. Zodra de regeltaak een hogere prioriteit krijgt, ontstaat het klassieke patroon van prioriteitsinversie. De FreeRTOS-mutex vangt dat op met priority inheritance, en de blokkeertijd is één ADC-transactie. Dit is een mooi lesvoorbeeld.
- **Rekentijd.** Per cyclus doet de taak één LS7366-uitlezing en drie DAC-transacties over SPI. Daarnaast rekent hij in `double` met tot zes `pow()`-aanroepen. De FPU van de ESP32 doet alleen single precision, dus `double` wordt in software uitgerekend. De uitvoertijd wordt nergens gemeten, ook niet met een GPIO-toggle of `micros()`.
- **Overbodig.** `vTaskDelay(0)` aan het eind van de lus doet niets nuttigs, want de taak blokkeert toch al op de semafoor.
- **Busy-waits.** De homing en het wachten tot een knop wordt losgelaten zijn lege lussen zonder `vTaskDelay`. Op prioriteit 0 valt dat mee, maar na een prioriteitsverhoging kan de task watchdog afgaan (punt 2 in `FREERTOS_ISSUES.md`).
- **ts_printf.** De bibliotheek roept `pvPortMalloc` aan binnen een kritieke sectie (spinlock). Op de ESP32 is dat af te raden, omdat de interrupts op die core al die tijd uit staan.

## Regeltechnische en veiligheidsrisico's

De cijfers hieronder volgen uit de modelparameters in de code (sledemassa's van 0,5 kg, Ka = 0,2 A/V). Wijkt de opstelling daarvan af, dan verschuiven de getallen, maar de orde van grootte blijft gelijk.

| Risico | Waar | Gevolg |
| --- | --- | --- |
| Profiel vraagt meer dan de versterker kan leveren | `PosctrlInitParameters` | Alleen de feedforward vraagt al 40 V (factor 0,1) tot 646 V (factor 0,4), terwijl de DAC maximaal 10 V geeft. De piekversnelling van de slede is 49 tot 782 m/s². De regelaar zit dus grotendeels in verzadiging. |
| Geen anti-windup | `uth1_window` | Tijdens verzadiging blijft de integrator oplopen. Daarna volgt overshoot. |
| Bandbreedte te dicht bij Ts | factor 0,3 tot 0,4 | fs/fb = 7,8 bij factor 0,4. Een halve sample vertraging (ZOH) kost bij ωb ongeveer 23° fasemarge. De filterpool (3ωb = 2406 rad/s) ligt dicht bij Nyquist (3142 rad/s). |
| Encoderkwantisatie | Kp bij factor 0,4 | Eén tel geeft ongeveer 4 V (P-actie), hoogfrequent ongeveer 37 V. Dat leidt tot limit cycling en hoorbare ruis. |
| Geen bewaking tijdens het regelen | `ControlLoop` | Eindschakelaars en ESCON-overload worden niet gelezen. Bij een instabiele instelling rijdt de slede tegen de aanslag. |
| Toestand niet gereset bij herstart | `PosctrlInitParameters` | `uth1_window`, `error_th1_window` en `elapsedTimeSec` houden de waarden van de vorige run vast. De eerste cyclus rekent zelfs met de oude tijd, dus met setpoint = `fiemax`. Het gevolg is een sprong bij de start. |
| Herstartsemafoor kan al gezet zijn | `handle_RestartSemaphore` | Wie tijdens de homing op SW1 drukt, stopt de volgende run al na 1 ms. |
| Homing zonder time-out | `MotorGotoHomePosition` | Bij een defecte eindschakelaar blijft de motor eindeloos doordraaien. |
| Lege foutafhandeling | `StartApplicationTasks` | Als het aanmaken van een queue, semafoor of taak mislukt, valt dat niet op (punt 7 in `FREERTOS_ISSUES.md`). |

Kleinere punten: `pi = 3.14159` in plaats van `M_PI`, de ongebruikte variabelen `Jstar` en `wbl`, de schaduwvariabele `hardwareConfig` in `control_task.cpp`, en de stack-overflow-hooks die met `#if 0` uitgeschakeld zijn.

## Aanbevelingen

De eerste vier punten zijn kleine aanpassingen die het project direct veiliger en beter meetbaar maken. Punt 5 en 6 vragen een inhoudelijke keuze.

1. **Prioriteit en core.** Start `tsk_Control` met `xTaskCreatePinnedToCore` op core 1, met een hoge prioriteit boven die van `tsk_Printf` (of verlaag `tsk_Printf`). Geef de hulptaken prioriteit 1 of 2, en voeg daarna `vTaskDelay(1)` toe in de busy-waits.
2. **Reset bij herstart.** Zet in `PosctrlInitParameters` ook `uth1_window`, `error_th1_window` en `elapsedTimeSec` op nul. Leeg de herstartsemafoor (`xSemaphoreTake(..., 0)`) vóór elke run.
3. **Bewaking in de lus.** Controleer elke cyclus de eindschakelaars en `MotorHasOverload()`. Stop bij een melding de motor en verlaat de lus. Geef de homing een time-out.
4. **Meten.** Zet een GPIO hoog en weer laag rond `PosctrlRunControllerMotorSide` en bekijk dat op een scope, of log de maximale uitvoertijd met `micros()`. Laat de statistiek alleen tellen tijdens de regellus. Koppel `Ts` en het timerinterval aan één constante.
5. **Regelaar en profiel.** Maak `tmax` onafhankelijk van ωb, of begrens het profiel op wat de versterker kan leveren. Voeg anti-windup toe en beperk de factor tot ongeveer 0,25 (fs/fb ≥ 12). Overweeg `float` in plaats van `double` te gebruiken, zodat de hardware-FPU het rekenwerk doet.
6. **Naam en doel.** Hernoem het project, of maak er echt een lastregeling van (encoderkanaal 0, lastzijde).
