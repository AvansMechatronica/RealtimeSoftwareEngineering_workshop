# 025 Positieregeling lastzijde (ControlLoop_LastRegeling)

Systeemtest 025 regelt de positie van de **last**, de slede aan de andere kant van de tandriem. De positie wordt gemeten met een lineaire encoder (Renishaw) op encoderkanaal 0. De demping komt uit de snelheid van de motorencoder. Verder is het project gelijk aan [020](controlloop.md). Projectmap: `<path-to-your-project>/workspace/system_tests/ControlLoop_LastRegeling`.

## Kernpunten

- **Echte lastregeling.** Anders dan de naam van het voorbeeld ControlLoop_LastRegeling_AdjustableBW doet vermoeden, regelt dít project wel op de lastzijde. Het voorbeeld regelt de motorzijde.
- **Andere regelaar.** Geen PID met filter, maar een P-regelaar op de lastpositie met servodemping (snelheidsterugkoppeling van de motor) en feedforward.
- **Lage bandbreedte.** ωbl = 0,025 · ωr ≈ 50 rad/s (8 Hz). De feedforward vraagt maximaal ongeveer 5,7 V.

## Architectuur en taken

De taakstructuur is gelijk aan die van 020: één taak `tsk_Application` op prioriteit 0, geactiveerd door een timer-ISR via een binaire semafoor. Zie het diagram bij [020](controlloop.md#architectuur-en-taken). Het enige verschil in `ControlLoop()` is een extra wachttijd van 500 ms voor de homing ("if bouncing, still go home").

## Regellus

Alles staat in `position_controller.cpp`. Het model is hetzelfde tweemassasysteem, nu omgerekend naar de lastzijde: `Je1L = Je1 · i1²` en `Je2L = Je2 · i1²` (samen ≈ 1,44 kg).

**Regelwet.**

$$
u = \frac{1}{i_{tot}} \left( K_{p}\,(x_g - x_{L2}) - K_{ta}\, v_{L1} + \frac{(J_{e1L}+J_{e2L})\,a_g}{C_2} \right)
$$

met

$$
K_p = \frac{\omega_{bl}^2 (J_{e1L}+J_{e2L})}{C_2}, \qquad K_{ta} = \frac{2\beta\sqrt{K_s (J_{e1L}+J_{e2L})}}{C_2}, \quad \beta = 0{,}8
$$

| Signaal | Bron |
| --- | --- |
| `xL2` (lastpositie) | Encoderkanaal 0 (Renishaw), teken omgedraaid, 10 µm per tel volgens de code (`10e-6`) |
| `vL1` (snelheid) | Encoderkanaal 1 (motor): verschil van twee hoeken / Ts, gemiddeld over twee samples, gedeeld door `itot` |
| `xg`, `ag` | Profiel (motorhoek), gedeeld door `itot` |

| Grootheid | Waarde in 025 |
| --- | --- |
| Sampletijd Ts | 1 ms, gelijk aan de timer |
| Bandbreedte ωbl | 0,025 · ωr ≈ 50 rad/s (8 Hz) |
| Profielduur `tmax = 2π / (0,3 · ωbl)` | ≈ 420 ms, start na 0,1 s |
| Feedforward, piek | ≈ 5,7 V |
| Spanning per tel lineaire encoder | ≈ 0,02 V |

**DAC-uitgangen.** Kanaal 0 = motorspanning, kanaal 2 = setpoint. Kanaal 3 (fout) staat uitgecommentarieerd.

## Uitvoeren

Gelijk aan [020](controlloop.md#uitvoeren). Controleer eerst met [011](pingpongencoders.md) of de lineaire encoder telt en in de goede richting telt: een verkeerd teken op kanaal 0 maakt deze regeling direct instabiel.

## Aandachtspunten

- De snelheid komt uit een verschil van twee encoderstanden. Bij 1 ms sampletijd geeft één tel verschil al een grote sprong in `vL1`; de middeling over twee samples dempt dat maar beperkt.
- De oude variabelennamen (`uxL2_window`, `error_xL2_window`) bevatten geen vensters meer, maar enkele waarden.
- Verder dezelfde punten als bij [020](controlloop.md#aandachtspunten).
