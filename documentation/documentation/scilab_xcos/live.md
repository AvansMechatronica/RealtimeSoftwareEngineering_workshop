# Live verbinding met Scilab

Normaal draait het model op de ESP32 helemaal zelfstandig: na het flashen is er geen verbinding met Scilab/Xcos. Met de live verbinding kun je tijdens het draaien:

- de scope-signalen **live in Scilab** bekijken, en
- **parameters veranderen** (bijv. Kp, Ki en Kd van een regelaar) zonder opnieuw te genereren en te flashen.

De regellus blijft volledig op het board draaien, op de klok-interrupt. De pc kijkt en stuurt alleen bij; een trage pc of een haperende verbinding verstoort de timing van de regeling dus niet.

![Live verbinding: ESP32, bridge en Scilab](../../images/xcos_live.svg)

## Hoe het werkt

| Onderdeel | Taak |
| --- | --- |
| **ESP32** | Stuurt de scope-signalen als regels `>p1_1:tijd_ms:waarde` (zie [Realtime-gedrag en scopes](realtime.md)) en verwerkt commando's als `set Kp 0.5`. Live parameters staan in een tabel die de modeltaak bij elke stap leest. |
| **nodemcu_bridge.py** | Scilab kan zelf geen seriële poort openen. Deze kleine brug opent de COM-poort en zet alles door naar een TCP-poort op je pc (`127.0.0.1:47270`). Hij draait met de Python van PlatformIO, waar [pyserial](https://pyserial.readthedocs.io/en/latest/) al in zit. |
| **Scilab** | Maakt via Java ([JIMS](https://help.scilab.org/jimport), een [`java.net.Socket`](https://docs.oracle.com/en/java/javase/17/docs/api/java.base/java/net/Socket.html)) verbinding met de bridge. `nodemcu_live()` toont grafieken en schuifregelaars; `nodemcu_set()` verandert een parameter vanuit de console. |

Er is niets extra te installeren: Scilab heeft Java aan boord en PlatformIO heeft Python met pyserial.

## Live parameters in je model: NODEMCU_PARAM

Een parameter die je live wilt veranderen, zet je in je diagram als blok **NODEMCU_PARAM** (zie [Blokreferentie](blokken.md#nodemcu-param-live-instelbare-parameter)):

- **modus 1, versterking**: `y = p · u`. Gebruik dit voor Kp, Ki en Kd: zet het blok in de tak van de regelaar.
- **modus 0, constante**: `y = p`. Gebruik dit voor bijvoorbeeld een setpoint of een offset.

Elke parameter heeft een **naam**, een **beginwaarde** en een **minimum en maximum**. Het board begrenst elke nieuwe waarde op [min, max], wat je ook vanuit Scilab stuurt. Kies die grenzen dus veilig. In de simulatie op de pc geldt gewoon de beginwaarde.

:::{note}
Een PID in één `DLR`-blok (zoals voorbeeld 2) kun je niet live afstemmen, omdat de coëfficiënten van de overdrachtsfunctie vast in de code staan. Bouw de PID daarom op uit losse takken met NODEMCU_PARAM-versterkingen, zoals in [voorbeeld 7](voorbeelden.md#voorbeeld-7-pid-met-live-parameters).
:::

## Stap voor stap

1. **Model op het board.** Genereer en flash je model zoals in [Werkwijze](workflow.md). Zet de klokgenerator aan.
2. **Sluit de seriële monitor en Teleplot.** De COM-poort kan maar door één programma tegelijk geopend zijn.
3. **Start de bridge** in een terminal:

   ::::{tab-set}
   :::{tab-item} Linux (Ubuntu)
   :sync: linux

   ```bash
   cd ~/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos/tools
   ~/.platformio/penv/bin/python nodemcu_bridge.py
   ```

   De bridge zoekt de ESP32 zelf. Vindt hij er geen of meer dan één, geef dan de poort op, bijv. `--port /dev/ttyUSB0`. Krijg je *Permission denied*, voeg jezelf dan toe aan de groep `dialout` (zie [Installatie](installatie.md#usb-verbinding-met-het-board)).
   :::
   :::{tab-item} Windows
   :sync: windows

   ```bat
   cd %USERPROFILE%\RealtimeSoftwareEngineering_workshop\scilab\nodemcu_xcos\tools
   %USERPROFILE%\.platformio\penv\Scripts\python.exe nodemcu_bridge.py
   ```

   De bridge zoekt de ESP32 zelf. Vindt hij er geen of meer dan één, geef dan de poort op, bijv. `--port COM5` (het nummer zie je in *Apparaatbeheer*). Windows kan bij de eerste start vragen of Python netwerktoegang mag hebben: sta *privé-netwerken* toe (de bridge luistert alleen op `127.0.0.1`).
   :::
   ::::

   Laat de terminal open; daar zie je ook de berichten van het board.

4. **In Scilab** (met de bibliotheek geladen):

   ```scilab
   nodemcu_live()            // venster met grafieken en schuifregelaars
   ```

   Verschuif een regelaar: het board past de parameter direct aan en je ziet het effect in de grafieken. Sluit het venster om te stoppen.

5. **Of vanuit de console**:

   ```scilab
   nodemcu_params()          // lijst met parameters, waarde en bereik
   nodemcu_set("Kp", 0.5)    // geeft de toegepaste (begrensde) waarde terug
   v = nodemcu_get("Ki")
   nodemcu_send("s")         // statistieken (antwoord verschijnt in de bridge-terminal)
   nodemcu_disconnect()
   ```

![Live grafieken in Scilab (demo-modus)](../../images/xcos_live_grafieken.png)

## Testen zonder board: demo-modus

Met `--demo` doet de bridge zich voor als een board met drie testsignalen en twee parameters, `A` (amplitude) en `f` (frequentie):

::::{tab-set}
:::{tab-item} Linux (Ubuntu)
:sync: linux

```bash
cd ~/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos/tools
~/.platformio/penv/bin/python nodemcu_bridge.py --demo
```
:::
:::{tab-item} Windows
:sync: windows

```bat
cd %USERPROFILE%\RealtimeSoftwareEngineering_workshop\scilab\nodemcu_xcos\tools
%USERPROFILE%\.platformio\penv\Scripts\python.exe nodemcu_bridge.py --demo
```
:::
::::


In Scilab werkt dan alles precies zoals met een echt board: `nodemcu_live()` toont een sinus, blokgolf en driehoek, en met de schuifregelaars voor `A` en `f` verander je ze. Handig om de opstelling op de pc te testen of om te oefenen.

## Functies in Scilab

| Functie | Wat |
| --- | --- |
| `nodemcu_connect(poort)` | verbinding met de bridge (standaard 47270); gebeurt vanzelf bij de andere functies |
| `nodemcu_disconnect()` | verbinding sluiten |
| `nodemcu_live(venster, duur)` | live venster; `venster` = getoonde tijd in s (standaard 5), `duur` = stop na zoveel s (0 = tot je het venster sluit) |
| `nodemcu_params()` | lijst van parameters; `[namen, w] = nodemcu_params()` met `w = [waarde min max]` |
| `nodemcu_set(naam, waarde)` | parameter zetten, geeft de toegepaste waarde |
| `nodemcu_get(naam)` | parameter lezen |
| `nodemcu_send(tekst)` | willekeurig commando naar het board, bijv. `"s"`, `"p"` of `"q"` |

## Protocol

Voor wie het wil uitbreiden of met een ander programma wil koppelen.

**Commando's naar het board** (één per regel; ook in de seriële monitor te typen, afsluiten met Enter):

| Commando | Antwoord |
| --- | --- |
| `list` | per parameter `#param <naam> <waarde> <min> <max>`, daarna `#end` |
| `get <naam>` | `#param ...` of `#error onbekende parameter <naam>` |
| `set <naam> <waarde>` | `#param ...` met de toegepaste (begrensde) waarde, of `#error ...` |
| `s`, `p`, `q` | statistieken, streamen aan/uit, stoppen |

**Van de bridge naar Scilab** worden de scope-regels per tijdstip samengevoegd:

```text
H p1_1 p1_2 p2_1              namen van de signalen (bij verandering en elke seconde)
D 1.234 0.50 0.20 -1.00       tijd [s] en de waarden in dezelfde volgorde
```

Andere regels van het board (`#param`, `#end`, `#error`, `> ...`) gaan ongewijzigd door.

## Valkuilen

- **"geen verbinding op poort 47270"**: de bridge draait niet, of op een andere poort (`--tcp`).
- **De bridge kan de COM-poort niet openen**: de seriële monitor van PlatformIO of Teleplot heeft hem nog open. Sluit die eerst. Tijdens het flashen moet de bridge ook gestopt zijn.
- **Geen grafieken in `nodemcu_live()`**: streamt het board (commando `p` zet het uit en aan)? Heeft de superblock data-uitgangen?
- **De parameter verandert niet**: de naam in `nodemcu_set` moet exact gelijk zijn aan de naam in het NODEMCU_PARAM-blok (hoofdlettergevoelig). Kijk met `nodemcu_params()` welke namen er zijn.
- **Waarde wordt begrensd**: het board houdt zich aan [min, max] uit het blok. Wil je een groter bereik, pas het blok aan en genereer en flash opnieuw.
- **Veiligheid**: met een motor aan de DAC kan een te grote Kp de opstelling laten slingeren. Kies de grenzen in het blok veilig en houd de noodstop binnen handbereik.
