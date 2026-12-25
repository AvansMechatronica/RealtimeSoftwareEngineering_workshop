# Uitbreiden

## Een standaard Xcos-blok toevoegen voor de ESP32

Krijg je bij `pio run` *undefined reference to `<functie>`*, dan gebruikt je diagram een standaard Xcos-blok zonder ESP32-versie.

1. **Zoek uit welke functie het is.** In het gegenereerde `<naam>.c` staat bovenaan per blok een prototype met het type, bijv.:
   ```c
   /* prototype of 'dollar4' (type 4) */
   void dollar4(scicos_block *, int );
   ```
   Kijk verderop hoe het blok wordt opgezet: welke `rpar`, `ipar`, `z` of `oparptr` het krijgt.
2. **Schrijf de functie** in `target/esp32/src/scicos_std_blocks.c`, met de macro `NM_STD(naam)` om de naam:
   ```c
   void NM_STD(dollar4)(scicos_block *block, int flag)
   {
       ...
   }
   ```
   Werk per flag: 1 (uitgangen), 2 (toestand), 4 (initialisatie), 5 (einde). Gebruik dezelfde indeling van `rpar`, `ipar` en `z` als Scilab. De blokstructuur en de macro's (`GetRealInPortPtrs`, ...) staan in [C_struct](https://help.scilab.org/C_struct); de parameterindeling van een standaardblok vind je op zijn helppagina (bijv. [DLR](https://help.scilab.org/DLR)) onder *Default properties*.
3. **Vergelijk met Scilab.** Voeg in `target/host_test/compare_std_blocks.c` een test toe die jouw versie (`nm_<naam>`) en de Scilab-versie (`<naam>`) met dezelfde willekeurige invoer aanroept, en draai:
   ```bash
   cd ~/RealtimeSoftwareEngineering_workshop/scilab/nodemcu_xcos/target/host_test
   SCILAB=~/scilab ./run_tests.sh
   ```
   De test linkt tegen `libsciscicos_blocks-cli.so` van je Scilab-installatie. De uitkomst moet `0 verschillen` zijn. Deze vergelijking werkt alleen op **Linux**; op Windows slaat `run_tests.sh` hem over. Ontwikkel nieuwe standaardblokken dus op Linux (of in WSL met de Linux-versie van Scilab).
4. Zet het blok in de tabel in [Blokreferentie](blokken.md#standaard-xcos-blokken-op-de-esp32) en in de kop van `scicos_std_blocks.c`.

:::{tip}
Kandidaten die vaak nodig zijn: `DOLLAR`/`DOLLAR_m` (eenheidsvertraging `1/z`), `RELATIONALOP`, `LOGICAL_OP`, `SWITCH2_m`, `ABS_VALUE`, `PRODUCT`.
:::

## Een nieuw NodeMCU-blok toevoegen

Bijvoorbeeld een blok voor de knoppen of de OLED. Een blok zonder hardware (zoals NODEMCU_GEN) heeft geen HAL-functie nodig; dan sla je stap 1 over.

1. **HAL uitbreiden.** Voeg een functie toe aan `src/c/nodemcu_hal.h` en implementeer die in:
   - `src/c/nodemcu_hal_sim.c` (pc: een zinnig simulatiegedrag);
   - `target/esp32/src/nodemcu_hal_esp32.cpp` (board: via de library uit `workspace/libraries`).
2. **Computational function.** Maak `src/c/nodemcu_<naam>.c` naar het voorbeeld van `nodemcu_adc.c`: `Initialization` roept `nodemcu_hal_init()` aan, `OutputUpdate` leest of schrijft, `Ending` zet uitgangen in een veilige toestand. Zet het prototype in `nodemcu_blocks.h`.
3. **Interface function.** Maak `macros/NODEMCU_<NAAM>.sci` (zie [`scicos_model`](https://help.scilab.org/scicos_model), [`scicos_getvalue`](https://help.scilab.org/scicos_getvalue) en [`standard_define`](https://help.scilab.org/standard_define)) naar het voorbeeld van `NODEMCU_ADC.sci`: `model.sim = list("nodemcu_<naam>", 4)`, `model.evtin = 1`, parameters in `ipar`/`rpar`.
4. **Bouwen.** Voeg de naam toe aan `names` in `nodemcu_builder.sce` en aan de lijst in `etc/nodemcu_palette.sce`. Herstart Scilab, bouw en laad.
5. **ESP32.** Niets extra's: `platformio.ini` neemt alle bestanden uit `src/c/` mee (behalve de simulatie-HAL).

:::{important}
Een NodeMCU-blok wordt in de modeltaak aangeroepen, dus binnen het timingbudget. Doe in `OutputUpdate` geen `Serial.print`, `delay` of andere blokkerende acties. Langzame randapparatuur (OLED) hoort in een eigen taak; het blok zet dan alleen een waarde klaar.
:::

## Hoe de koppeling met de gegenereerde code werkt

Voor wie aan `xcos_model_glue.c` wil werken:

- De codegeneratie maakt één type-4 functie `int <naam>(scicos_block *block, int flag)`. Die functie haalt **alles** uit zijn eigen `scicos_block`: `rpar`, `ipar`, de object-parameters (`oparptr`), de discrete toestand plus werkruimte (`z`), de buffers van alle interne links (`ozptr`) en de uitgangen (`outptr`).
- De waarden daarvoor staan in `<naam>_c.sci`. `nodemcu_prepare_target` voert dat script uit, leest `model.rpar`, `model.ipar`, `model.dstate`, `model.odstate`, `model.opar` en de uitgangsgroottes, en schrijft ze als C-arrays naar `generated/hil_model_data.c`.
- `xcos_model_glue.c` vult daarmee een `scicos_block` en roept de functie aan met flag 4 (init), per klokflank flag 1 en 2, en flag 5 bij het stoppen.
- `scicos_rt_shim.c` levert de paar runtimefuncties die de gegenereerde code nodig heeft (`get_scicos_time`, `scicos_malloc`, ...).

`target/host_test/model_harness.c` doet hetzelfde op de pc, zodat je de koppeling zonder board kunt testen.
