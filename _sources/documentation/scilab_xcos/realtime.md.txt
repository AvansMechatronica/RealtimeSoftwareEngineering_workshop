# Realtime-gedrag en scopes

## Wat er per klokflank gebeurt

![Timing: klokflank, interrupt, modelstap en streaming](../../images/xcos_timing.svg)

De interrupt komt van een digitale ingang (klokbron 0, met `attachInterrupt()`, zie [GPIO in Arduino-ESP32](https://docs.espressif.com/projects/arduino-esp32/en/latest/api/gpio.html)) of van een hardware-timer van de ESP32 (klokbron 1, `timerBegin`/`timerAlarm`); de ISR geeft met [`xSemaphoreGiveFromISR()`](https://www.freertos.org/a00124.html) een binaire semafoor vrij waar `ModelTask` op wacht. Per stap roept `ModelTask` het gegenereerde model aan met flag 1 (meten, rekenen, sturen) en flag 2 (toestanden bijwerken); elke N-de stap gaat een scope-sample via een queue naar `StreamTask`.

- De **modeltijd** is `k × T`. De echte tijdbasis is de klok. Bij klokbron 1 (timer) is dat precies `T`; bij klokbron 0 gaat het model ervan uit dat de klok op de ingang precies periode `T` heeft. Controleer dat met de gemeten frequentie op het OLED-display.
- Het printen van scope-signalen gebeurt in een aparte taak met lage prioriteit op de andere core. Als de seriële poort het niet bijhoudt, vallen er samples weg, maar de regeling wordt niet vertraagd.

## Heartbeat-led

Het blauwe ledje op de ESP32 (GPIO 2) laat met een knipperpatroon zien of het systeem live is, ook zonder display of pc:

| Led | Betekenis |
| --- | --- |
| knippert rustig, 1× per seconde | **live**: het model draait en krijgt klokpulsen |
| knippert snel (5× per seconde) | het model wacht op klokpulsen: klok niet aangesloten of uit (klokbron 0) |
| kort flitsje elke 2 seconden | model gestopt (`q`, te veel overruns of een fout); uitgangen in veilige toestand |
| brandt continu | opstarten |

Net als het display wordt de led bijgewerkt vanuit `loop()`, met lage prioriteit, dus de regellus merkt er niets van. De pin staat in `target/esp32/platformio.ini` (`-D LED_PIN_ESP32_BOARD=2`).

## Status op het OLED-display

Het OLED-display van het NodeMCU-Shield laat zien wat het model doet, zonder pc. Het wordt elke 0,5 s bijgewerkt vanuit `loop()`, een taak met lage prioriteit; de realtime-taak merkt er dus niets van.

| Situatie | Regel 1 | Regel 2 | Regel 3 | Regel 4 |
| --- | --- | --- | --- | --- |
| Opstarten | NodeMCU HIL | Xcos-model | initialiseren | |
| Model draait | HIL draait | gemeten klokfrequentie, bijv. `1000 Hz` | langste stap, bijv. `max 182 us` | `overruns 0`, of 3 s lang de laatst veranderde parameter (`Kp=0.5`); met WiFi afwisselend het IP-adres |
| Geen klokpulsen (klokbron 0) | geen klok! | `DI0 = J11 pin 1` | klok | aangesloten? |
| Model draait met interne timer (klokbron 1) | HIL draait | bijv. `500 Hz timer` | langste stap | overruns of laatste parameter |
| Gestopt | HIL gestopt | reden: `gestopt (q)`, `overruns`, `modelfout` of `init mislukt` | DAC 0V, DO laag | aantal overruns |

De gemeten klokfrequentie is een handige controle: klopt die niet met `1/T`, dan rekent het model met een verkeerde tijd. Het display staat aan via `-D INCLUDE_OLED_DISPLAY=1` in `target/esp32/platformio.ini`; haal die regel weg om het uit te zetten.

## Overruns

Duurt een stap langer dan de klokperiode, dan geeft de volgende interrupt de semafoor vrij terwijl de taak nog rekent. De volgende stap begint dan direct na de huidige: **te laat**, maar er gaat niets verloren. Komt er tijdens dezelfde stap nóg een interrupt, dan staat de binaire semafoor al op 1 en gaat die interrupt **verloren**. Dat telt als **overrun** (zie de figuur hierboven).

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

1. Installeer in VS Code de extensie [**Teleplot**](https://marketplace.visualstudio.com/items?itemName=alexnesnes.teleplot) (broncode en beschrijving van het formaat: [github.com/nesnes/teleplot](https://github.com/nesnes/teleplot)).
2. Sluit de seriële monitor van PlatformIO (de poort kan maar door één programma open zijn).

   Liever in Scilab kijken, met schuifregelaars voor parameters? Zie [Live verbinding met Scilab](live.md).
3. Open Teleplot, kies de COM-poort en 115200 baud. Elk signaal verschijnt als grafiek.

De streamfrequentie is standaard **100 Hz**. Kies een andere in het blok NODEMCU_COMM, of met het vierde argument van `nodemcu_prepare_target(scs_m, map, "HIL", 50)` of `nodemcu_codegen`. Met 115200 baud passen ongeveer 500 waarden per seconde; bij veel signalen moet de frequentie dus omlaag.

Is Scilab via **WiFi** verbonden, dan gaan de scope-signalen alleen naar Scilab en stopt de uitvoer voor Teleplot zolang die verbinding open is. Beide tegelijk is te veel werk voor processorkern 0 van de ESP32.

## Veilige toestand

In deze situaties gaan alle DAC-uitgangen naar 0 V en alle digitale uitgangen laag:

- het commando `q` in de seriële monitor (of `nodemcu_send("q")` in Scilab);
- 10 overruns achter elkaar;
- een fout in een modelstap;
- het einde van een simulatie op de pc (flag 5 van de DAC- en DO-blokken).

Haal je de klok weg (klokbron 0), dan stopt het model niet, maar doet het ook niets meer: de uitgangen houden hun laatste waarde. Gebruik `q` om echt te stoppen.
