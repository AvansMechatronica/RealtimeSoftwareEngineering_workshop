# 028 Lastregeling met instelbare bandbreedte (ControlLoop_LastRegeling_AdjustableBW)

Systeemtest 028 combineert de lastregeling van [025](controlloop_lastregeling.md) met de taakstructuur van [021](controlloop_adjustablebw.md). De potmeter stelt de bandbreedte van de lastregeling in, SW1 start en stopt een run. Projectmap: `<path-to-your-project>/workspace/system_tests/ControlLoop_LastRegeling_AdjustableBW`.

## Kernpunten

- **Zelfde taken als 021.** Alleen de regelaar is anders: `position_controller_load.cpp` in plaats van `position_controller.cpp`.
- **Echte lastregeling.** Het voorbeeld met dezelfde naam in `workspace/examples` regelt de motorzijde. Deze systeemtest regelt op de lineaire encoder van de last.
- **Bovenkant van het bereik zit aan de grens.** Bij de hoogste factor vraagt de feedforward ongeveer 14,5 V, meer dan de DAC kan leveren. Vanaf een factor van ongeveer 0,33 raakt de DAC in verzadiging.

## Architectuur en taken

![Taken, ISR en RTOS-objecten van 021 en 028](../../images/systeemtest_regellus_bandbreedte.png)

Taken, RTOS-objecten en het verloop zijn gelijk aan [021](controlloop_adjustablebw.md#architectuur-en-taken). De verschillen:

| Onderdeel | 021 | 028 |
| --- | --- | --- |
| Regelaar | `posctrl_InitParameters`, `posctrl_RunController_MotorSide` | `posctrlLoad_InitParameters`, `posctrlLoad_RunController` |
| Parameter | `wbmFactor`, 0,012 .. 0,037 | `wblFactor`, 0,1 .. 0,4 |
| Encoders | kanaal 1 (motor) | kanaal 0 (last, positie) en 1 (motor, snelheid) |
| Console | `> running with wbmFactor` | `> running with wblFactor`, `(load)` in de meldingen |

Het ongebruikte bestand `PositionController_Motor.c` uit het oude project werd daar niet gecompileerd en is niet overgezet.

## Regellus

De regelwet is die van [025](controlloop_lastregeling.md#regellus), met ωbl = factor · 0,1 · ωr. Bij elke run wordt de tijd op nul gezet.

| Factor | ωbl | Profielduur | Feedforward, piek | Spanning per tel (lineair) |
| --- | --- | --- | --- | --- |
| 0,1 | 20 rad/s (3,2 Hz) | 1,04 s | 0,9 V | 0,003 V |
| 0,25 | 50 rad/s (8 Hz) | 0,42 s | 5,7 V | 0,021 V |
| 0,4 | 80 rad/s (12,8 Hz) | 0,26 s | 14,5 V | 0,053 V |

Factor 0,25 komt overeen met de vaste instelling van 025.

## Uitvoeren

Gelijk aan [021](controlloop_adjustablebw.md#uitvoeren). Begin met de potmeter op de laagste stand en verhoog de factor per run.

## Aandachtspunten

- Boven een factor van ongeveer 0,33 zit de uitgang in verzadiging, zonder anti-windup.
- Dezelfde realtime-punten als bij [021](controlloop_adjustablebw.md#aandachtspunten): prioriteit 0, geen bewaking tijdens het regelen, herstartsemafoor kan al klaarstaan.
- In de wachtlussen van `motor_control.cpp` en `button_handler_task.cpp` staat nu `vTaskDelay(1)`.
