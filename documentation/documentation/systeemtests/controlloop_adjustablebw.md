# 021 Positieregeling met instelbare bandbreedte (ControlLoop_AdjustableBW)

Systeemtest 021 is test 020 met drie taken. Met een potmeter stel je de bandbreedte van de regelaar in, en met SW1 start en stop je een run. Dit project is de voorloper van het voorbeeld [ControlLoop_LastRegeling_AdjustableBW](../regelingen/controlloop_lastregeling_adjustablebw.md): de taakstructuur is gelijk, het bereik van de bandbreedte is ongeveer tien keer kleiner. Projectmap: `<path-to-your-project>/workspace/system_tests/ControlLoop_AdjustableBW`.

## Kernpunten

- **Taakstructuur.** Een ISR, drie taken en vier RTOS-objecten: twee binaire semaforen, een event group en een queue van lengte 1 als mailbox. Dit is precies de opbouw van het ControlLoop-voorbeeld, zonder de statistiek en de spinlock.
- **Veilig bereik.** De factor loopt van 0,012 tot 0,037, dus ωb = 24 tot 74 rad/s (4 tot 12 Hz). De feedforward blijft onder de 6 V. In het voorbeeld loopt de factor van 0,1 tot 0,4, en daar zit de regelaar in verzadiging.
- **Nieuwe factor pas bij de volgende run.** De regeltaak leest de factor met `xQueuePeek` aan het begin van elke run.

## Architectuur en taken

![Taken, ISR en RTOS-objecten van 021 en 028](../../images/systeemtest_regellus_bandbreedte.png)

| Taak / ISR | Prioriteit | Activering | Functie |
| --- | --- | --- | --- |
| `ClockInterruptHandler` (ISR) | — | hardware-timer, 1 ms | Geeft `TimerInterruptSemaphore` |
| `tsk_Control` | 0 | semafoor, 1 ms | Homing, regellus, herstart |
| `tsk_Button` | 0 | polling, 10 ms | SW1 (knop 0) losgelaten → `handle_RestartSemaphore` |
| `tsk_ParamHandler` | 0 | polling, 10 ms | Potmeter (ADC 0) → factor → `xQueueOverwrite`; knop 2 toont de huidige factor |

| Object | Type | Van → naar | Doel |
| --- | --- | --- | --- |
| `TimerInterruptSemaphore` | binaire semafoor | ISR → `tsk_Control` | 1 ms-tik doorgeven |
| `handle_RestartSemaphore` | binaire semafoor | `tsk_Button` → `tsk_Control` | Start en stop van een run |
| `handle_ParameterQueue` | queue, lengte 1, `double` | `tsk_ParamHandler` → `tsk_Control` | Mailbox: overschrijven en peeken |
| `handle_ThreadEventGroup` | event group, BIT_0 en BIT_1 | hulptaken → `tsk_Control` | Wachten tot beide hulptaken draaien |

**Verloop van `ControlTask`.**

1. ESCON uit, binaire semafoor maken, 1 ms-timer starten.
2. Wachten op BIT_0 (knoptaak) en BIT_1 (parametertaak). BIT_1 wordt pas gezet na de eerste ADC-meting, dus de queue is dan gevuld.
3. Encoders instellen, ESCON aan, homing naar links, encoders op nul.
4. Wachten op SW1.
5. Per run: homing, encoders op nul, factor lezen, `posctrl_InitParameters(factor)`, regellus tot SW1 opnieuw wordt ingedrukt.

## Regellus

De regelaar en het profiel zijn gelijk aan [020](controlloop.md#regellus), met ωb = factor · ωr. `posctrl_InitParameters()` zet bij elke run de tijd op nul, zodat elk profiel opnieuw begint.

| Factor | ωb | Kp | Profielduur | fs / fb | Feedforward, piek | Spanning per tel (P) |
| --- | --- | --- | --- | --- | --- | --- |
| 0,012 | 24 rad/s (3,8 Hz) | 2,4 V/rad | 1,31 s | 261 | 0,6 V | 0,004 V |
| 0,037 | 74 rad/s (11,8 Hz) | 22,7 V/rad | 0,42 s | 85 | 5,5 V | 0,035 V |

Een nieuwe factor wordt alleen doorgegeven als hij meer dan 0,001 verschilt van de vorige. Met knop 2 print `tsk_ParamHandler` de laatst doorgegeven waarde.

## Uitvoeren

1. Bouw en upload. Na de homing staat op de console `> press button SW1 to start (watch your fingers...)`.
2. Stel de potmeter in en druk SW1. De slede gaat naar links en volgt het profiel.
3. Druk SW1 opnieuw om te stoppen. De volgende run begint weer met homing.
4. Vergelijk op een scope (DAC 2 = setpoint, DAC 3 = fout) een lage en een hoge factor.

## Aandachtspunten

De realtime-aandachtspunten van het [ControlLoop-voorbeeld](../regelingen/controlloop_lastregeling_adjustablebw.md#realtime-aspecten) gelden hier ook:

- Alle eigen taken draaien op prioriteit 0, gelijk aan de idle-taak. `tsk_Printf` (23) gaat altijd voor.
- De regeltaak deelt de SPI-mutex met `tsk_ParamHandler` (ADC-metingen).
- Wie tijdens de homing op SW1 drukt, stopt de volgende run al na 1 ms, want de semafoor staat dan al klaar.
- De toestand van de regelaar (`uth1_window`, `error_th1_window`) wordt bij een herstart niet op nul gezet.
- Tijdens het regelen worden de eindschakelaars en de overload niet bewaakt. De homing heeft geen time-out.
- ESCON power-on wordt niet gezet, zie [ESCON power-on](../systeemtests.md#escon-power-on).
