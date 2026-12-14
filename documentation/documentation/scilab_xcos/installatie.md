# Installatie

De toolbox werkt op **Linux (Ubuntu)** en **Windows**. Waar de stappen verschillen, staan ze in tabbladen; kies je besturingssysteem en de keuze geldt voor alle tabbladen op de pagina.

## Benodigde software

| Software | Waarvoor | Opmerking |
| --- | --- | --- |
| Scilab 2027 (of 2024+) | Xcos, simulatie, codegeneratie | Getest met Scilab 2027.0.0 |
| C-compiler | Scilab compileert de NODEMCU-blokken voor de simulatie op de pc | zie hieronder |
| PlatformIO | Bouwen en flashen voor de ESP32 | Dezelfde installatie als in [Visual Studio Code en PlatformIO](../install.md) |
| Teleplot (VS Code-extensie) | Scope-signalen van het board bekijken | Optioneel |

## Plaats van de workshopbestanden

In deze handleiding gaan we uit van de volgende plaats van de repository. Staat hij bij jou ergens anders, pas de paden dan overal aan.

::::{tab-set}
:::{tab-item} Linux (Ubuntu)
:sync: linux

```text
~/RealtimeSoftwareEngineering_workshop
```

In Scilab schrijf je dat als `"/home/<jij>/RealtimeSoftwareEngineering_workshop"` of `"~/RealtimeSoftwareEngineering_workshop"`.
:::
:::{tab-item} Windows
:sync: windows

```text
C:\Users\<jij>\RealtimeSoftwareEngineering_workshop
```

In Scilab mag je gewone schuine strepen gebruiken: `"C:/Users/<jij>/RealtimeSoftwareEngineering_workshop"`. Zet de map **niet** in OneDrive en liefst niet in een pad met spaties.
:::
::::

## Scilab installeren

Scilab download je van [scilab.org/download](https://www.scilab.org/download).

::::{tab-set}
:::{tab-item} Linux (Ubuntu)
:sync: linux

Download het Linux-archief (`scilab-2027.x.x.bin.x86_64-linux-gnu.tar.xz`) en pak het uit in je thuismap:

```bash
tar -xf ~/Downloads/scilab-2027*.tar.xz -C ~
mv ~/scilab-2027* ~/scilab
~/scilab/bin/scilab
```

Gebruik de versie van scilab.org, niet het (oudere) pakket uit `apt`.
:::
:::{tab-item} Windows
:sync: windows

Download het installatieprogramma (`scilab-2027.x.x_x64.exe`) en voer het uit. Scilab komt standaard in `C:\Program Files\scilab-2027.x.x` en staat daarna in het Startmenu.
:::
::::

## C-compiler

Scilab heeft een C-compiler nodig om de NODEMCU-blokken voor de simulatie te bouwen (`nodemcu_builder.sce`). Zie ook [Supported compilers](https://help.scilab.org/supported_compilers) en [`haveacompiler`](https://help.scilab.org/haveacompiler).

::::{tab-set}
:::{tab-item} Linux (Ubuntu)
:sync: linux

```bash
sudo apt install build-essential
```

Controleer in Scilab: `haveacompiler()` moet `T` geven.
:::
:::{tab-item} Windows
:sync: windows

Scilab gebruikt op Windows een van deze twee:

- **Visual Studio** met de werklast *Desktopontwikkeling met C++* (de gratis Community-editie of de *Build Tools* is genoeg), of
- **MinGW** via de ATOMS-toolbox [mingw](https://atoms.scilab.org/toolboxes/mingw). Volg de stappen op die pagina: eerst het gcc-pakket installeren, dan opnieuw aanmelden in Windows, dan in Scilab:

  ```scilab
  atomsInstall("mingw");
  ```

Herstart Scilab en controleer: `haveacompiler()` moet `T` geven.

Wissel je later van compiler (bijvoorbeeld van Visual Studio naar MinGW), bouw de toolbox dan opnieuw met `nodemcu_builder.sce`. Het bouwen en de codegeneratie moeten dezelfde compiler gebruiken.
:::
::::

## USB-verbinding met het board

::::{tab-set}
:::{tab-item} Linux (Ubuntu)
:sync: linux

Het board verschijnt als `/dev/ttyUSB0` (of `/dev/ttyACM0`). Om die poort zonder `sudo` te mogen gebruiken, moet je lid zijn van de groep `dialout`:

```bash
sudo usermod -a -G dialout $USER
```

Meld je daarna af en weer aan. Verdwijnt de poort meteen na het aansluiten (bekend bij CH340-chips op Ubuntu 22.04 en nieuwer), verwijder dan het pakket `brltty`:

```bash
sudo apt remove brltty
```
:::
:::{tab-item} Windows
:sync: windows

Het board verschijnt als een COM-poort, bijvoorbeeld `COM5`; je ziet het nummer in *Apparaatbeheer → Poorten (COM & LPT)*. Verschijnt er geen COM-poort, installeer dan het stuurprogramma van de USB-chip op het board (CP210x van Silicon Labs of CH340 van WCH).
:::
::::

## Werkmap instellen

Alle Scilab-commando's in deze documentatie gaan ervan uit dat Scilab in de toolboxmap `scilab/nodemcu_xcos` staat. Ga daar na het starten van Scilab **één keer** naartoe met [`chdir`](https://help.scilab.org/chdir):

::::{tab-set}
:::{tab-item} Linux (Ubuntu)
:sync: linux

```scilab
chdir("~/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos");
```
:::
:::{tab-item} Windows
:sync: windows

```scilab
chdir("C:/Users/<jij>/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos");
```
:::
::::

- Dit is één keer per Scilab-sessie nodig: Scilab blijft in die map tot je zelf een andere kiest (ook de scripts van de toolbox veranderen de werkmap niet). Na een herstart van Scilab geef je het opnieuw, of je laat Scilab het [automatisch bij het opstarten](#automatisch-bij-het-opstarten) doen.
- Staat je repository ergens anders, pas dan het pad aan. Met `pwd()` zie je in welke map Scilab staat.
- Alle paden verderop zijn relatief ten opzichte van deze map, bijv. `exec("nodemcu_loader.sce", -1)`, `exec("examples/...", -1)` en `"../codegen/HIL"`.

## De bibliotheek bouwen

Eenmalig, en opnieuw na elke wijziging in `macros/` of `src/c/`. In de Scilab-console:

```scilab
exec("nodemcu_builder.sce", -1);
```

Dit doet twee dingen:

- [`genlib`](https://help.scilab.org/genlib) maakt de Scilab-bibliotheek `nodemcu_xcoslib` van de interface functions in `macros/`;
- [`ilib_for_link`](https://help.scilab.org/ilib_for_link) compileert de C-functies in `src/c/` met de simulatie-HAL tot een gedeelde bibliotheek (`libnodemcu_xcos.so` op Linux, `libnodemcu_xcos.dll` op Windows).

## De bibliotheek laden

In elke nieuwe Scilab-sessie:

```scilab
exec("nodemcu_loader.sce", -1);
xcos();
```

In de palettenbrowser van Xcos (*Weergave → Palettenbrowser*) staat nu **NodeMCU HIL** met negen blokken (aangemaakt met [`xcosPal`](https://help.scilab.org/xcosPal) en [`xcosPalAddBlock`](https://help.scilab.org/xcosPalAddBlock)).

### Automatisch bij het opstarten

Scilab kan bij elke start zelf naar de toolboxmap gaan en de bibliotheek laden. Daarvoor gebruik je het opstartbestand `scilab.ini` in de map `SCIHOME`; in de voorkeuren van Scilab 2027 zit geen instelling voor de startmap.

Doe dit één keer, nadat je de bibliotheek hebt gebouwd. Pas het pad in de eerste regel aan en voer beide regels uit in de Scilab-console:

::::{tab-set}
:::{tab-item} Linux (Ubuntu)
:sync: linux

```scilab
map = "~/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos";
mputl(["chdir(""" + map + """);"; "exec(""nodemcu_loader.sce"", -1);"], SCIHOME + "/scilab.ini");
```
:::
:::{tab-item} Windows
:sync: windows

```scilab
map = "C:/Users/<jij>/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos";
mputl(["chdir(""" + map + """);"; "exec(""nodemcu_loader.sce"", -1);"], SCIHOME + "/scilab.ini");
```
:::
::::

In `scilab.ini` staan daarna twee regels: de `chdir(...)` en `exec("nodemcu_loader.sce", -1);`. Start Scilab opnieuw en controleer met `pwd()` of je in `scilab/nodemcu_xcos` staat.

- `mputl` **overschrijft** een bestaande `scilab.ini`. Heb je er al een, voeg de twee regels dan met de hand toe, bijvoorbeeld met `edit(SCIHOME + "/scilab.ini")`.
- Typ `SCIHOME` om de map te zien (Linux meestal `~/.Scilab/scilab-2027.x.x`, Windows `%APPDATA%\Scilab\scilab-2027.x.x`). Elke Scilab-versie heeft een eigen map; na een update maak je het bestand dus opnieuw.
- Weer uitzetten: verwijder het bestand met `deletefile(SCIHOME + "/scilab.ini")`.

:::{warning}
Na het opnieuw bouwen met `nodemcu_builder.sce` kun je Scilab het best **herstarten** voordat je `nodemcu_loader.sce` uitvoert. Een gedeelde bibliotheek die al geladen is opnieuw laden kan Scilab laten crashen (op Windows is het bestand dan bovendien vergrendeld en mislukt het bouwen).
:::

## Controleren of het werkt

```scilab
exec("examples/example4_klokcontrole.sce", -1);
```

Het diagram opent in Xcos. Start de simulatie: de scope toont een zaagtand (de teller loopt van 1 tot 2N). Werkt dit, dan zijn de bibliotheek, de C-functies en het palet in orde.

:::{note}
De toolbox is volledig getest op Ubuntu met Scilab 2027.0.0. Op Windows zijn het bouwen van de bibliotheek en de codegeneratie met `nodemcu_codegen` getest met Scilab 2027.0.0, met MinGW en met Visual Studio.
:::
