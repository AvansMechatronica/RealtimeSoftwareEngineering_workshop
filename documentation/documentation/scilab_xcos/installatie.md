# Installatie

## Benodigde software

| Software | Waarvoor | Opmerking |
| --- | --- | --- |
| Scilab 2027 (of 2024+) | Xcos, simulatie, codegeneratie | Getest met 2027.0.0 voor Linux, uitgepakt in `~/scilab` |
| C-compiler | Scilab compileert de NODEMCU-blokken voor de simulatie | Linux: `gcc` (pakket `build-essential`); Windows: MinGW via ATOMS (`atomsInstall("mingw")`) |
| PlatformIO | Bouwen en flashen voor de ESP32 | Dezelfde installatie als in [Installatie](../install.md) |
| Teleplot (VS Code-extensie) | Scope-signalen van het board bekijken | Optioneel |

Scilab download je van [scilab.org/download](https://www.scilab.org/download). Installeren op Linux:

```bash
# na downloaden van scilab-2027.x.x.bin.x86_64-linux-gnu.tar.xz van scilab.org
tar -xf scilab-2027*.tar.xz -C ~
mv ~/scilab-2027* ~/scilab
~/scilab/bin/scilab
```

## De bibliotheek bouwen

Eenmalig, en opnieuw na elke wijziging in `macros/` of `src/c/`:

```scilab
exec("<repo>/scilab/nodemcu_xcos/nodemcu_builder.sce", -1);
```

Dit doet twee dingen:

- [`genlib`](https://help.scilab.org/genlib) maakt de Scilab-bibliotheek `nodemcu_xcoslib` van de interface functions in `macros/`;
- [`ilib_for_link`](https://help.scilab.org/ilib_for_link) compileert de C-functies in `src/c/` met de simulatie-HAL tot `src/c/libnodemcu_xcos.so`.

## De bibliotheek laden

In elke nieuwe Scilab-sessie:

```scilab
exec("<repo>/scilab/nodemcu_xcos/nodemcu_loader.sce", -1);
xcos();
```

In de palettenbrowser van Xcos (*Weergave → Palettenbrowser*) staat nu **NodeMCU HIL** met zeven blokken (aangemaakt met [`xcosPal`](https://help.scilab.org/xcosPal) en [`xcosPalAddBlock`](https://help.scilab.org/xcosPalAddBlock)).

:::{tip}
Zet de `exec(...nodemcu_loader.sce...)` in je opstartbestand (`SCIHOME/scilab.ini`, zie `SCIHOME` in de console), dan is het palet altijd beschikbaar.
:::

:::{warning}
Na het opnieuw bouwen met `nodemcu_builder.sce` kun je Scilab het best **herstarten** voordat je `nodemcu_loader.sce` uitvoert. Een gedeelde bibliotheek die al geladen is opnieuw laden kan Scilab laten crashen.
:::

## Controleren of het werkt

```scilab
exec("<repo>/scilab/nodemcu_xcos/examples/voorbeeld4_klokcontrole.sce", -1);
```

Het diagram opent in Xcos. Start de simulatie: de scope toont een zaagtand (de teller loopt van 1 tot 2N). Werkt dit, dan zijn de bibliotheek, de C-functies en het palet in orde.
