# Systeemtests

De map `workspace/system_tests` bevat negen testprojecten voor de opstelling met de slede: de digitale I/O, de DAC, de encoders, de motor met eindschakelaars, en tot slot de positieregeling. De tests lopen op in complexiteit. Werk ze bij een nieuwe of gerepareerde opstelling van boven naar beneden af: als een eenvoudige test faalt, heeft een regeltest geen zin.

De tests zijn overgezet van het oude platform (Arduino DUE, Atmel Studio, C) naar de ESP32 met PlatformIO en C++. De opbouw van elk project is gelijk aan die van het voorbeeld [ControlLoop_LastRegeling_AdjustableBW](regelingen/controlloop_lastregeling_adjustablebw.md).

## Overzicht

| Nr | Map | Wat wordt getest | Motor draait | Taken |
| --- | --- | --- | --- | --- |
| 001 | [LimitSwitch_DAC](systeemtests/limitswitch_dac.md) | Statusingangen (eindschakelaars, overload) en de DAC-uitgangen | Nee, ESCON wordt niet aangezet | 1 |
| 002 | [Encoders](systeemtests/encoders.md) | Quadratuurtellers LS7366, met en zonder indexpuls | Nee, met de hand bewegen | 1 |
| 010 | [PingPong](systeemtests/pingpong.md) | Heen en weer rijden tussen de eindschakelaars | Ja, ±4 V | 1 |
| 011 | [PingPongEncoders](systeemtests/pingpongencoders.md) | Als 010, met homing en encoderstanden per slag | Ja, −2,5 V / +3 V | 1 |
| 020 | [ControlLoop](systeemtests/controlloop.md) | Positieregeling motorzijde, vaste bandbreedte | Ja, geregeld | 1 + ISR |
| 021 | [ControlLoop_AdjustableBW](systeemtests/controlloop_adjustablebw.md) | Als 020, bandbreedte instelbaar met potmeter, start/stop met SW1 | Ja, geregeld | 3 + ISR |
| 025 | [ControlLoop_LastRegeling](systeemtests/controlloop_lastregeling.md) | Positieregeling lastzijde met lineaire encoder, vaste bandbreedte | Ja, geregeld | 1 + ISR |
| 028 | [ControlLoop_LastRegeling_AdjustableBW](systeemtests/controlloop_lastregeling_adjustablebw.md) | Als 025, bandbreedte instelbaar, start/stop met SW1 | Ja, geregeld | 3 + ISR |
| 030 | [ControlLoopAdjustable](systeemtests/controlloopadjustable.md) | Vroege versie met twee taken en een parameterqueue | Ja, **zie waarschuwing** | 2 + ISR |

## Gemeenschappelijke opbouw

Elk project heeft dezelfde indeling als de voorbeelden in `workspace/examples`:

| Bestand | Inhoud |
| --- | --- |
| `platformio.ini` | Board `esp32doit-devkit-v1`, eigen libraries via `lib_extra_dirs = ../../libraries`, OLED-library als `lib_deps` |
| `src/main.cpp` | `setup()`: seriële poort, `ts_printf`-taak, OLED, heartbeat, `StartApplicationTasks()`, command console |
| `src/hardware_config.{h,cpp}` | `ConfigureHardware()`: één `HardwareConfig` met `dio`, `spi_bus`, `qc`, `dac`, `adc` en `buttons` |
| `src/application_tasks.{h,cpp}` | `StartApplicationTasks()`: maakt de RTOS-objecten en de taken aan; bij de eenvoudige tests staat de test zelf hier ook in |
| overige `src/*.cpp` | Bij de regeltests: `control_task`, `motor_control`, `position_controller`, enzovoort |

Alle eigen taken worden met `xTaskCreate` gestart op prioriteit 0, zonder core-pinning en met een stack van 4 × `configMINIMAL_STACK_SIZE`. Dat is gelijk aan het oude platform. De gevolgen voor de regeltests staan per project beschreven.

### Een test kiezen

In 001 en 002 staan meerdere tests in één project. Kies de test met `ACTIVE_TEST` bovenin `application_tasks.cpp`, of zonder de code te wijzigen via `platformio.ini`:

```ini
build_flags =
    -D CONFIG_FREERTOS_GENERATE_RUN_TIME_STATS=1
    -D ACTIVE_TEST=2
```

### Verschillen met het oude platform

| Oud (Arduino DUE) | Nieuw (ESP32) | Gevolg voor de tests |
| --- | --- | --- |
| Ledbalk van 8 leds (`led_DisplayValue`) | Bestaat niet meer | Waarden worden alleen op de seriële monitor getoond |
| 4 schakelaars SW1..SW4 | 3 knoppen (0, 1, 2) | SW4 is knop 2 geworden. Een knoppenwaarde van 8 komt niet meer voor |
| Externe klok van 1 kHz op PIN_30 | Hardware-timer (`timerBegin`, `timerAlarm`) | ISR geeft een binaire semafoor, zoals in het ControlLoop-voorbeeld |
| `adc_StartConversion`, wachten, `adc_ReadData` | `hardwareConfig->adc.ReadRaw(kanaal)` | Geen wachtlus meer nodig |
| `port_IsBitSet(bit)` | `IsInputBitSet(bit)` op basis van `dio.GetInput()` | Zie de opmerking hieronder |
| Lege wachtlussen | `vTaskDelay(1)` in de lus | Voorkomt dat de task watchdog afgaat |

:::{admonition} Opgeloste fout in de dio-library
:class: note
`dio_device::IsBitSet()` las eerder `digitalRead(bitNumber)` in plaats van de pin uit `InputPins[bitNumber]`. Dat is in `workspace/libraries/dio_lib` hersteld. De systeemtests gebruiken nog een eigen `IsInputBitSet()`, die het bit uit `GetInput()` haalt. Beide geven nu hetzelfde resultaat.
:::

### Digitale I/O van de opstelling

| Richting | Bit | Signaal |
| --- | --- | --- |
| In | 1 | Eindschakelaar links |
| In | 2 | Eindschakelaar rechts |
| In | 3 | Atom-fout |
| In | 4 | ESCON-overload |
| Uit | 0 | ESCON enable |
| Uit | 1 | ESCON power-on |

### ESCON power-on

Na `dio.Init()` zijn alle uitgangen laag. Net als het ControlLoop-voorbeeld zetten de systeemtests vanaf 010 in `StartApplicationTasks()` uitgang 1 hoog (`BIT_ESCON_POWERON`), zodat de ESCON voeding krijgt. Op het oude platform gebeurde dat niet in de software. Uitgang 0 (enable) schakelt de motor daarna aan en uit. De tests 001 en 002 zetten de power-on niet.

### Veiligheid

Vanaf test 010 beweegt de slede. Houd handen en kabels uit de buurt van de riem en de slede, en houd de noodstop of de voeding binnen bereik. De motortests vertrouwen op de eindschakelaars: test die eerst met 001.

## Projecten

```{toctree}
:maxdepth: 1

systeemtests/limitswitch_dac.md
systeemtests/encoders.md
systeemtests/pingpong.md
systeemtests/pingpongencoders.md
systeemtests/controlloop.md
systeemtests/controlloop_adjustablebw.md
systeemtests/controlloop_lastregeling.md
systeemtests/controlloop_lastregeling_adjustablebw.md
systeemtests/controlloopadjustable.md
```
