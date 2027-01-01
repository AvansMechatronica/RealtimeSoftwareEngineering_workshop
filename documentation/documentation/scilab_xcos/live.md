# Live verbinding met Scilab

Normaal draait het model op de ESP32 helemaal zelfstandig: na het flashen is er geen verbinding met Scilab/Xcos. Met de live verbinding kun je tijdens het draaien:

- de scope-signalen **live in Scilab** bekijken, en
- **parameters veranderen** (bijv. Kp, Ki en Kd van een regelaar) zonder opnieuw te genereren en te flashen.

De regellus blijft volledig op het board draaien, op de klok-interrupt. De pc kijkt en stuurt alleen bij; een trage pc of een haperende verbinding verstoort de timing van de regeling dus niet.

![Live verbinding: ESP32, bridge en Scilab](../../images/xcos_live.svg)

## Drie manieren om te verbinden

![Drie verbindingen: USB, WiFi-netwerk en hotspot](../../images/xcos_live_verbindingen.svg)

| | USB (bridge) | WiFi-netwerk | Hotspot op de ESP32 |
| --- | --- | --- | --- |
| Wat heb je nodig | USB-kabel, `nodemcu_bridge.py` | een WiFi-netwerk waarin ook je pc zit | niets; je pc verbindt met de WiFi van de ESP32 |
| Scilab | `nodemcu_connect()` | `nodemcu_connect("<ip>")` | `nodemcu_connect("192.168.4.1")` |
| Instellen | standaard | `nodemcu_wifi("netwerk", "<naam>", "<wachtwoord>")` | `nodemcu_wifi("hotspot")` |
| Voordeel | werkt altijd, ook zonder WiFi | geen kabel, pc houdt internet | geen kabel, geen router nodig, werkt overal |
| Let op | COM-poort maar door één programma tegelijk te openen | **werkt niet met eduroam**; ook andere school- en bedrijfsnetwerken blokkeren vaak verkeer tussen apparaten | je pc heeft zolang meestal geen internet |

De USB-verbinding werkt altijd, ook als WiFi aan staat. Het protocol is in alle gevallen hetzelfde: `nodemcu_live()`, `nodemcu_set()` en de andere functies werken op dezelfde manier.

### WiFi instellen

De handigste manier is het blok **NODEMCU_COMM** (in het palet als *VERBINDING*) op het hoogste niveau van je diagram. Daarin kies je de verbinding, de netwerknaam en het wachtwoord; bij het klaarzetten van het target wordt de firmware daarop ingesteld. In de voorbeelden staat dit blok al, gekoppeld aan de contextvariabele `verbinding` (0 = USB, 1 = WiFi-netwerk, 2 = hotspot). Zie [Blokreferentie](blokken.md#nodemcu-comm-live-verbinding-kiezen).

Zonder dat blok leg je de keuze vast met `nodemcu_wifi` in Scilab. Dat schrijft `target/esp32/include/wifi_config.h`; daarna bouw en flash je de firmware opnieuw. Dat bestand staat in `.gitignore`, zodat je wachtwoord niet in git komt.

::::{tab-set}
:::{tab-item} USB (standaard)
:sync: usb

```scilab
nodemcu_wifi("usb")         // WiFi uit; alleen de bridge
```

Verbinden: start `nodemcu_bridge.py` (zie [Stap voor stap](#stap-voor-stap)) en gebruik `nodemcu_connect()` of meteen `nodemcu_live()`.
:::
:::{tab-item} WiFi-netwerk
:sync: netwerk

```{warning}
**Niet met eduroam.** eduroam gebruikt een persoonlijke login (WPA2-Enterprise), waar de firmware niet mee kan verbinden, en laat bovendien geen verkeer tussen apparaten toe. Ook veel andere school- en bedrijfsnetwerken blokkeren dat verkeer. Gebruik op school de **hotspot** van de ESP32, of een eigen router of de hotspot van je telefoon. Het blok NODEMCU_COMM en `nodemcu_wifi` weigeren een netwerknaam met "eduroam".
```

```scilab
nodemcu_wifi("netwerk", "MijnWiFi", "wachtwoord")
```

Bouw en flash opnieuw. Bij het opstarten verbindt de ESP32 met het netwerk; het **IP-adres** staat daarna op het OLED-display (afwisselend met de overruns) en in de seriële monitor:

```text
> WiFi: verbind Scilab met nodemcu_connect("192.168.1.23")  (poort 47270, of nodemcu-hil.local)
```

In Scilab:

```scilab
nodemcu_connect("192.168.1.23")
nodemcu_live()
```

Ondersteunt je pc mDNS (Linux met Avahi, de meeste Windows 10/11-pc's), dan werkt ook `nodemcu_connect("nodemcu-hil.local")`.
:::
:::{tab-item} Hotspot op de ESP32
:sync: hotspot

```scilab
nodemcu_wifi("hotspot")                          // naam NodeMCU-HIL, wachtwoord nodemcuhil
nodemcu_wifi("hotspot", "HIL-groep3", "geheim123") // of een eigen naam en wachtwoord (min. 8 tekens)
```

Bouw en flash opnieuw. De ESP32 maakt dan een eigen WiFi-netwerk. Verbind je pc met dat netwerk (via het WiFi-menu van Ubuntu of Windows) en gebruik in Scilab:

```scilab
nodemcu_connect("192.168.4.1")
nodemcu_live()
```

Werk je met meerdere groepen in één lokaal, geef dan elke ESP32 een eigen naam, anders zie je meerdere netwerken met dezelfde naam.
:::
::::

:::{warning}
**WiFi en de klokingang.** De ESP32 heeft een bekende eigenaardigheid: GPIO 36 en 39 (DI-bit 0 en 1, J11 pin 1 en 6) kunnen korte valse pulsen krijgen als de radio of de interne ADC aan staat ([ESP32-errata GPIO 3.11](https://docs.espressif.com/projects/esp-chip-errata/en/latest/esp32/03-errata-description/esp32/gpio-inputs-pulled-down.html)). Met de klok op die ingang kan WiFi dus extra (valse) modelstappen veroorzaken. Gebruik met WiFi daarom **klokbron 1 (interne timer)**, of zet de klok op **DI-bit 2..5** (J11 pin 2, 7, 3 of 8). De firmware waarschuwt hiervoor bij het opstarten.
:::

De WiFi-radio draait op core 0, de modeltaak op core 1. De regellus merkt dus weinig van WiFi; kijk voor de zekerheid naar *max stap* en de overruns (`s`).

## Hoe het werkt

| Onderdeel | Taak |
| --- | --- |
| **ESP32** | Stuurt de scope-signalen als regels `>p1_1:tijd_ms:waarde` over USB (zie [Realtime-gedrag en scopes](realtime.md)) en verwerkt commando's als `set Kp 0.5`. Live parameters staan in een tabel die de modeltaak bij elke stap leest. Bij WiFi is de ESP32 zelf een TCP-server (poort 47270) en stuurt hij de signalen direct in het formaat van de bridge. |
| **nodemcu_bridge.py** (alleen bij USB) | Scilab kan zelf geen seriële poort openen. Deze kleine brug opent de COM-poort en zet alles door naar een TCP-poort op je pc (`127.0.0.1:47270`). Hij draait met de Python van PlatformIO, waar [pyserial](https://pyserial.readthedocs.io/en/latest/) al in zit. |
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

Hieronder de stappen voor **USB**. Bij WiFi sla je stap 2 en 3 over en verbind je in Scilab eerst met `nodemcu_connect("<ip>")` (zie [WiFi instellen](#wifi-instellen)); daarna werkt alles hetzelfde.

1. **Model op het board.** Genereer en flash je model zoals in [Werkwijze](workflow.md). Sluit de klok aan of gebruik klokbron 1 (interne timer).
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

   Je kunt een waarde ook **intypen** in het veld boven de schuifregelaar. Hij gaat naar het board als je op Enter drukt of het veld verlaat. Een decimale punt en een komma mogen allebei. Een waarde buiten het bereik wordt begrensd op [min, max]; bij ongeldige invoer komt de oude waarde terug.

   Naast elke grafiek staat per signaal de waarde als getal, in de kleur van de lijn. Dat getal is het **gemiddelde over de laatste 0,5 seconde** en wordt elke 0,5 seconde bijgewerkt, zodat je het rustig kunt aflezen. Bij een snel wisselend signaal, zoals een sinus van 10 Hz, zie je dus het gemiddelde en niet de momentane waarde.

5. **Of vanuit de console**:

   ```scilab
   nodemcu_params()          // lijst met parameters, waarde en bereik
   nodemcu_set("Kp", 0.5)    // geeft de toegepaste (begrensde) waarde terug
   v = nodemcu_get("Ki")
   nodemcu_send("s")         // statistieken (antwoord in de bridge-terminal, of in nodemcu_live)
   nodemcu_disconnect()
   ```

![Live grafieken in Scilab (demo-modus)](../../images/xcos_live_grafieken.png)

## Parameters opslaan en laden

Heb je een goede instelling gevonden, bewaar die dan in een bestand. Na een herstart gebruikt het board namelijk weer de beginwaarden uit de NODEMCU_PARAM-blokken.

Rechtsboven in het venster van `nodemcu_live()` staan twee knoppen:

- **Opslaan** schrijft de huidige waarden van alle parameters naar een bestand.
- **Laden** leest een bestand, stuurt de waarden **direct** naar het board en zet de schuifregelaars en invulvelden gelijk.

Vanuit de console, zonder venster, kan het ook:

```scilab
nodemcu_save_params("pid_goed.txt")
nodemcu_load_params("pid_goed.txt")
```

Het is een gewoon tekstbestand, dat je ook met een teksteditor kunt maken of aanpassen. Regels met `#` zijn commentaar; gebruik een decimale **punt**:

```text
# NodeMCU HIL parameters, 29-12-2026 08:50
Kp = 0.5
Ki = 1.2
Kd = 0.01
```

- Bij een fout in het bestand verandert er niets op het board.
- Het board begrenst ook geladen waarden op [min, max].
- Parameters die het model niet heeft, worden overgeslagen. Parameters die niet in het bestand staan, houden hun waarde. Je krijgt daar een melding van.
- Zolang het bestandsvenster open is, staan de grafieken stil. Het board regelt gewoon door. In de grafiek zie je daarna een rechte lijn over de gemiste tijd.
- De beginwaarden in je diagram veranderen niet. Wil je een instelling vast in het model, neem de waarden dan over in de NODEMCU_PARAM-blokken en genereer en flash opnieuw.

:::{warning}
Bij het laden veranderen de parameters kort na elkaar, met een sprong. Controleer bij een motor of een ander bewegend proces eerst of het bestand bij dit model hoort.
:::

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
| `nodemcu_connect()` / `nodemcu_connect(poort)` | verbinding met de bridge op deze pc (standaard poort 47270); gebeurt vanzelf bij de andere functies |
| `nodemcu_connect(host)` / `nodemcu_connect(host, poort)` | verbinding via WiFi, bijv. `"192.168.4.1"` (hotspot) of het IP-adres van het OLED-display |
| `nodemcu_wifi(modus, naam, wachtwoord)` | verbinding kiezen: `"usb"`, `"netwerk"` of `"hotspot"`; daarna bouwen en flashen |
| `nodemcu_disconnect()` | verbinding sluiten |
| `nodemcu_reconnect(host, poort)` | opnieuw verbinden na een herstart van het board; `nodemcu_live`, `nodemcu_params`, `nodemcu_get` en `nodemcu_set` doen dit zelf |
| `nodemcu_live(venster, duur)` | live venster met grafieken, de gemiddelde waarde per signaal over 0,5 s, een schuifregelaar en invulveld per parameter, en de knoppen *Opslaan* en *Laden*; `venster` = getoonde tijd in s (standaard 5, ook bij `0`), `duur` = stop na zoveel s (0 = tot je het venster sluit) |
| `nodemcu_params()` | lijst van parameters; `[namen, w] = nodemcu_params()` met `w = [waarde min max]` |
| `nodemcu_set(naam, waarde)` | parameter zetten, geeft de toegepaste waarde |
| `nodemcu_get(naam)` | parameter lezen |
| `nodemcu_save_params(bestand)` | alle parameterwaarden opslaan in een tekstbestand; zonder `bestand` verschijnt een bestandsvenster |
| `nodemcu_load_params(bestand)` | parameterwaarden uit een bestand naar het board sturen; zonder `bestand` verschijnt een bestandsvenster |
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

**Naar Scilab** (van de bridge, of bij WiFi direct van de ESP32) gaan de scope-signalen per tijdstip samengevoegd:

```text
H p1_1 p1_2 p2_1              namen van de signalen (bij verandering en elke seconde)
D 1.234 0.50 0.20 -1.00       tijd [s] en de waarden in dezelfde volgorde
```

Andere regels van het board (`#param`, `#end`, `#error`, `> ...`) gaan ongewijzigd door.

## Valkuilen

- **WiFi-netwerk: geen verbinding** terwijl het IP klopt: veel school- en bedrijfsnetwerken staan geen verkeer tussen apparaten toe. Gebruik dan de hotspot. Met eduroam lukt het nooit (zie de waarschuwing bij [WiFi instellen](#wifi-instellen)).
- **Hotspot: geen verbinding**: zit je pc wel op het WiFi-netwerk van de ESP32 (en niet meer op je gewone netwerk)?
- **Valse of extra stappen met WiFi aan**: zie de waarschuwing over GPIO 36/39 hierboven; gebruik de interne timer of DI-bit 2..5.
- **"geen verbinding op poort 47270"**: de bridge draait niet, of op een andere poort (`--tcp`).
- **De bridge kan de COM-poort niet openen**: de seriële monitor van PlatformIO of Teleplot heeft hem nog open. Sluit die eerst. Tijdens het flashen moet de bridge ook gestopt zijn.
- **Geen grafieken in `nodemcu_live()`**: streamt het board (commando `p` zet het uit en aan)? Heeft de superblock data-uitgangen?
- **De parameter verandert niet**: de naam in `nodemcu_set` moet exact gelijk zijn aan de naam in het NODEMCU_PARAM-blok (hoofdlettergevoelig). Kijk met `nodemcu_params()` welke namen er zijn.
- **Waarde wordt begrensd**: het board houdt zich aan [min, max] uit het blok. Wil je een groter bereik, pas het blok aan en genereer en flash opnieuw.
- **Veiligheid**: met een motor aan de DAC kan een te grote Kp de opstelling laten slingeren. Kies de grenzen in het blok veilig en houd de noodstop binnen handbereik.
