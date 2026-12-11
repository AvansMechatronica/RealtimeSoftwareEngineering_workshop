# Realtime-gedrag en scopes

## Wat er per klokflank gebeurt

```text
klokgenerator ─▶ GPIO-interrupt ─▶ ClockIsr()           (IRAM, enkele µs)
                                     isrCount++
                                     xSemaphoreGiveFromISR(TickSemaphore)
                                         │
                                         ▼
                                   ModelTask (prio max-2, core 1)
                                     xSemaphoreTake(TickSemaphore)
                                     t = k · T
                                     xcos_model_step(t):
                                        flag 1: ADC/ENC/DI lezen, regelaar, DAC/DO schrijven
                                        flag 2: toestanden bijwerken (DLR, Counter, ...)
                                     elke N-de stap: scope-sample in queue
                                         │
                                         ▼
                                   StreamTask (prio 1, core 0)
                                     Serial.printf(">p1_1:...")
```

- De **modeltijd** is `k × nominale periode`. De echte tijdbasis is de klokgenerator; het model gaat ervan uit dat die precies de nominale periode heeft. Stel de klokgenerator dus nauwkeurig in.
- Het printen van scope-signalen gebeurt in een aparte taak met lage prioriteit op de andere core. Als de seriële poort het niet bijhoudt, vallen er samples weg, maar de regeling wordt niet vertraagd.

## Overruns

Komt er een interrupt binnen terwijl de vorige stap nog loopt, dan staat de binaire semafoor al op 1 en gaat die interrupt verloren. Dat telt als **overrun**.

- Na **10 overruns achter elkaar** stopt het model zelf: DAC naar 0 V, digitale uitgangen laag.
- Losse overruns zie je met `s` in de seriële monitor.

## Timingbudget

Bekijk met `s` de *max stap* en vergelijk die met het budget (de periode):

```text
> HIL: interrupts 12034, stappen 12034, overruns 0, max stap 182 us (budget 1000 us), scope-samples verloren 0
```

Vuistregels:

- Houd de langste stap onder ongeveer **70 %** van de periode.
- Elke SPI-transactie kost tientallen µs. Twee ADC-blokken met elk één kanaal zijn twee transacties; één ADC-blok met `[0 1]` ook. Lees alleen de kanalen die je nodig hebt.
- Een DLR van hoge orde of grote matrices in een Gain kosten rekentijd; de ESP32 rekent in double precision in software.
- De eerste stap na het starten is vaak langer (caches); kijk naar de waarde na enkele seconden.

## Scopes op het board (Teleplot)

De data-uitgangen van de superblock (die in Xcos naar de scopes gaan) worden over de seriële poort verstuurd als regels in Teleplot-formaat:

```text
>p1_1:1234:0.5000
```

| Deel | Betekenis |
| --- | --- |
| `p1_1` | uitgang 1 van de superblock, element 1 |
| `1234` | modeltijd in ms |
| `0.5000` | waarde |

Bekijken:

1. Installeer in VS Code de extensie **Teleplot**.
2. Sluit de seriële monitor van PlatformIO (de poort kan maar door één programma open zijn).
3. Open Teleplot, kies de COM-poort en 115200 baud. Elk signaal verschijnt als grafiek.

De streamfrequentie is standaard **100 Hz**. Kies een andere met het vierde argument van `nodemcu_prepare_target(scs_m, map, "HIL", 50)`. Met 115200 baud passen ongeveer 500 waarden per seconde; bij veel signalen moet de frequentie dus omlaag.

## Veilige toestand

In deze situaties gaan alle DAC-uitgangen naar 0 V en alle digitale uitgangen laag:

- de toets `q` in de seriële monitor;
- 10 overruns achter elkaar;
- een fout in een modelstap;
- het einde van een simulatie op de pc (flag 5 van de DAC- en DO-blokken).

Zet de klokgenerator uit en het model stopt niet, maar doet ook niets meer: de uitgangen houden hun laatste waarde. Gebruik `q` om echt te stoppen.
