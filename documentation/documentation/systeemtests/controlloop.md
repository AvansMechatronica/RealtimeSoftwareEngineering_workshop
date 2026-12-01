# 020 Positieregeling motorzijde (ControlLoop)

Systeemtest 020 is de eerste regeltest. De slede volgt een derdegraads bewegingsprofiel over 0,15 m, geregeld op de motorencoder met een PID-regelaar en versnellings-feedforward. De bandbreedte ligt vast en is bewust laag. Projectmap: `<path-to-your-project>/workspace/system_tests/ControlLoop`.

## Kernpunten

- **Eén taak.** Homing, initialisatie en de regellus zitten in één taak. Er is geen start- of stopknop: de beweging begint direct na de homing en de lus loopt tot een reset.
- **Conservatief ingesteld.** De bandbreedte is ωb = 0,025 · ωr ≈ 50 rad/s (8 Hz). De feedforward vraagt maximaal ongeveer 2,5 V, ruim binnen de ±10 V van de DAC. Dit is een veilige eerste test voor de regelketen.
- **Dezelfde regelaar als het voorbeeld.** De regelaar en het model zijn gelijk aan die in [ControlLoop_LastRegeling_AdjustableBW](../regelingen/controlloop_lastregeling_adjustablebw.md), alleen met een veel lagere bandbreedte.

## Architectuur en taken

![Taken, ISR en RTOS-objecten van 020 en 025](../../images/systeemtest_regellus_enkel.png)

| Taak / ISR | Prioriteit | Activering | Functie |
| --- | --- | --- | --- |
| `ClockInterruptHandler` (ISR) | — | hardware-timer, 1 ms | Geeft `InterruptSemaphore` |
| `tsk_Application` | 0 | semafoor, 1 ms | Homing, daarna per tik `ctrl_ExecuteControllerMotorRegeling()` |
| `tsk_Printf`, console, heartbeat, `loopTask` | 23 / 1 / 1 / 1 | — | Zie het ControlLoop-voorbeeld |

**Verloop van `ControlLoop()`.**

1. Encoders instellen (x4) en ESCON aan.
2. Homing naar links met −2,5 V, 1 s wachten.
3. Encoders op nul, standen printen.
4. `ctrl_SetupConfiguration()`: model, regelaar en profiel berekenen.
5. Binaire semafoor aanmaken en de 1 ms-timer starten.
6. Eindeloos: wachten op de semafoor, één regelstap uitvoeren.

Lukt het starten van de timer niet, dan stopt de taak de motor, zet de ESCON uit en blijft wachten.

## Regellus

Alles staat in `position_controller.cpp`. Het model (tweemassasysteem met tandriem, ωr ≈ 2005 rad/s) en de afleiding van de regelaar zijn beschreven bij het [ControlLoop-voorbeeld](../regelingen/controlloop_lastregeling_adjustablebw.md#regellus).

$$
C(s) = K_p \frac{(1 + s\tau_d)(1 + s\tau_i)}{s\tau_i (1 + s\tau_f)}, \quad \tau_d = \frac{3}{\omega_b},\; \tau_i = \frac{10}{\omega_b},\; \tau_f = \frac{1}{3\omega_b}
$$

| Grootheid | Waarde in 020 |
| --- | --- |
| Sampletijd Ts | 1 ms, gelijk aan de timer |
| Bandbreedte ωb | 0,025 · ωr ≈ 50 rad/s (8 Hz) |
| Kp | ≈ 10 V/rad |
| fs / fb | ≈ 125 |
| Profielduur `tmax = 5·2π/ωb` | ≈ 630 ms, start na 0,1 s |
| Feedforward, piek | ≈ 2,5 V |
| Stuurspanning per encodertel (P-deel) | ≈ 0,016 V |

**Per tik.**

1. Setpoint uit het profiel (vier fasen, jerk-begrensd).
2. Motorencoder lezen (kanaal 1, teken omgedraaid), omrekenen naar hoek: `count / 4096 · 2π`.
3. Fout = setpoint − hoek; regelaar als differentievergelijking van de tweede orde.
4. DAC 0 = regelaar + feedforward; DAC 2 = setpoint (0..10 V); DAC 3 = fout (±10 V).
5. Tijd ophogen: `g_time = g_tickCount / (1/Ts)`. Elke 1000 tikken wordt een punt geprint.

## Uitvoeren

1. Zet de slede in het midden, houd handen vrij en houd de voeding binnen bereik.
2. Sluit een scope aan op DAC 2 (setpoint) en DAC 3 (fout).
3. Bouw en upload het project. De slede rijdt naar links, daarna start het profiel.
4. Op de console verschijnt elke seconde een punt.

## Aandachtspunten

- **Geen bewaking.** Tijdens het regelen worden de eindschakelaars en de overload niet gelezen.
- **Prioriteit 0.** De regeltaak heeft de laagste prioriteit van het systeem. Bij deze lage bandbreedte is de jitter van `tsk_Printf` nog onschuldig.
- **Geen anti-windup**, maar bij deze instelling raakt de DAC niet in verzadiging.
- **Na het profiel** blijft de regelaar de eindpositie vasthouden. Opnieuw starten kan alleen met een reset.
- **ESCON power-on** wordt niet gezet, zie [ESCON power-on](../systeemtests.md#escon-power-on).
