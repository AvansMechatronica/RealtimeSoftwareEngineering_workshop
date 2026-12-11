# 002 Encoders (Encoders)

Systeemtest 002 controleert de twee quadratuurtellers (LS7366) en de indexpuls van de encoders. De ESCON wordt uitgezet, zodat je de slede met de hand kunt bewegen. Projectmap: `<path-to-your-project>/workspace/system_tests/Encoders`.

## Wat wordt getest

Kies de test met `ACTIVE_TEST` (standaard 4), zie [Een test kiezen](../systeemtests.md#een-test-kiezen).

| `ACTIVE_TEST` | Functie | Telmodus | Wat je ziet |
| --- | --- | --- | --- |
| 1 | `test_01_StatusInputTest` | — | Elke 500 ms de stand van de statusingangen |
| 2 | `test_02_QuadratureCountTest` | x1, index uit | Elke 500 ms de telstand van kanaal 0 en 1 |
| 3 | `test_03_QuadratureCountIndexTest` | x4, index uit | Telstanden, plus een melding als het indexbit gezet is (daarna wordt het statusregister gewist) |
| 4 | `test_04_QuadratureIndexOnlyTest` | x4, index zet teller op nul | Alleen bij een indexpuls: de telstand op dat moment. Er wordt elke 1 ms gepold |

Met test 2 en 3 zie je het verschil tussen x1- en x4-telling: bij x4 telt de LS7366 elke flank van A en B, dus vier keer zoveel per omwenteling. Achtergrond: [Quadratuurtellertje-bibliotheek](../libraries/qc_7366_lib.md).

## Opbouw

Eén taak, `tsk_Application` (prioriteit 0). Elke test zet eerst de ESCON uit (`DisableESCONController`, uitgang 0 laag) en zet dan beide kanalen in de gekozen modus met `qc.WriteModeRegister` en `qc.EnableCounter`.

| Onderdeel | Gebruik |
| --- | --- |
| LS7366, kanaal 0 en 1 | `ReadCountRegister`, `IsIndexSet`, `ClearStatusRegister` |
| dio_lib | Uitgang 0 (ESCON enable) laag; in test 1 de ingangen |

## Uitvoeren

1. Kies de test en bouw en upload het project. Open de seriële monitor.
2. Beweeg de slede langzaam met de hand van links naar rechts en terug.
3. Controleer dat de telstand oploopt in de ene richting en afloopt in de andere, en dat beide kanalen tellen.
4. Test 4: draai de motoras één omwenteling. Bij elke indexpuls hoort één regel, met steeds ongeveer dezelfde telstand.

Voorbeelduitvoer van test 4:

```text
> channel 1: index bit is set, CNT = 00004096
> channel 1: status register cleared
```

## Verschillen met het oude platform

- De ledbalk bestaat niet meer; alle waarden gaan naar de console.
- `test_07_InterruptTest` stond in het origineel uitgecommentarieerd en is niet overgezet.
