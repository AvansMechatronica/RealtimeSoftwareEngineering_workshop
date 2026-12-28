# PWM-bibliotheek

## Overzicht

`pwm_lib` stuurt actuatoren aan met [PWM](https://nl.wikipedia.org/wiki/Pulsbreedtemodulatie) op de digitale uitgangen van het shield (connector J9):

| Klasse | Waarvoor | Bereik |
| --- | --- | --- |
| `pwm_output` | lamp, of motor in één richting (unipolair), via een MOSFET-module | duty cycle 0 … 1 |
| `h_bridge` | motor in twee richtingen (bipolair) via een H-brug | snelheid −1 … +1, het teken is de draairichting |

Het PWM-signaal wordt gemaakt door de LEDC-hardware van de ESP32 en kost dus geen rekentijd.

## API

```cpp
class pwm_output {
public:
    bool Init(uint8_t bitNumber, uint32_t frequency = PWM_DEFAULT_FREQUENCY, float maxDuty = 1.0f);
    void SetDuty(float duty);      // 0 .. 1
    float GetDuty(void);
    void Stop(void);
};

class h_bridge {
public:
    // L298N: ENA, IN1, IN2
    bool InitEnInIn(uint8_t bitEn, uint8_t bitIn1, uint8_t bitIn2,
                    uint32_t frequency = PWM_DEFAULT_FREQUENCY, float maxDuty = 1.0f);
    // IBT-4: IN1, IN2
    bool InitInIn(uint8_t bitIn1, uint8_t bitIn2,
                  uint32_t frequency = PWM_DEFAULT_FREQUENCY, float maxDuty = 1.0f);
    // IBT-2 (BTS7960): RPWM, LPWM, en R_EN + L_EN samen op één bit
    bool InitInInEn(uint8_t bitRpwm, uint8_t bitLpwm, uint8_t bitEn,
                    uint32_t frequency = PWM_DEFAULT_FREQUENCY, float maxDuty = 1.0f);
    void SetSpeed(float speed);    // -1 .. +1
    float GetSpeed(void);
    void Stop(void);
};
```

| Parameter | Betekenis |
| --- | --- |
| `bit...` | DO-bit 0 … 5, zoals in [dio_lib](dio_lib.md) |
| `frequency` | PWM-frequentie, 10 … 40000 Hz, standaard 1000 Hz |
| `maxDuty` | begrenzing van de duty cycle, bijvoorbeeld `0.5` voor een motor van 6 V op een voeding van 12 V |

De `Init`-functies geven `false` als een parameter niet klopt of als de uitgang al als PWM in gebruik is.

## Gebruik

```cpp
#include "dio_lib.h"
#include "pwm_lib.h"

dio_device dio;
pwm_output lamp;
h_bridge motor;

dio.Init();                        // altijd vóór de PWM
lamp.Init(5);                      // DO-bit 5
motor.InitEnInIn(0, 1, 2);         // L298N: ENA = bit 0, IN1 = bit 1, IN2 = bit 2

lamp.SetDuty(0.25f);               // 25 %
motor.SetSpeed(0.6f);              // vooruit, 60 %
motor.SetSpeed(-0.6f);             // achteruit, 60 %
motor.Stop();
```

Voor een IBT-4 gebruik je `motor.InitInIn(3, 4);` (IN1 = bit 3, IN2 = bit 4), voor een IBT-2 `motor.InitInInEn(3, 4, 5);` (RPWM = bit 3, LPWM = bit 4, R_EN en L_EN = bit 5).

## Aansluiten

De uitgangen zijn gebufferd (74HCTC245) en geven **0–5 V** op connector **J9** (DE9-bus). Een uitgang levert alleen een stuursignaal: sluit een lamp of motor nooit direct op J9 aan.

| DO-bit | 0 | 1 | 2 | 3 | 4 | 5 | GND |
| --- | --- | --- | --- | --- | --- | --- | --- |
| J9 pin | 1 | 6 | 2 | 7 | 3 | 8 | 4, 5, 9 |
| GPIO op de ESP32 | 25 | 26 | 27 | 14 | 12 | 13 | |

Elke uitgang heeft een led op het shield, dus je kunt de PWM ook zonder module controleren. Tijdens het opstarten houden weerstanden van 4,7 kΩ de ingangen van de buffer laag: de actuatoren blijven uit tot de software ze inschakelt.

:::{important}
Verbind de GND van J9 (pin 5) altijd met de GND van de module. Geef de motor of lamp een eigen voeding, niet de 5 V van het shield.
:::

### Lamp of motor in één richting: MOSFET-module

| J9 | Module |
| --- | --- |
| pin 8 (bit 5) | stuuringang (SIG, IN, PWM) |
| pin 5 | GND |

Gebruik een module die met 5 V volledig inschakelt. Bij een motor (of andere spoel) is een vrijloopdiode over de motor nodig, als die niet op de module zit. De module moet **actief hoog** zijn; bij een actief lage module brandt de lamp juist als de uitgang laag is.

### L298N-module

De PWM staat op ENA, de richting op IN1 en IN2. **Haal de jumper van ENA af**, anders staat de brug altijd op 100 %.

| J9 | L298N |
| --- | --- |
| pin 1 (bit 0) | ENA |
| pin 6 (bit 1) | IN1 |
| pin 2 (bit 2) | IN2 |
| pin 5 | GND |

| `SetSpeed` | ENA | IN1 | IN2 | Motor |
| --- | --- | --- | --- | --- |
| positief | PWM | 1 | 0 | vooruit |
| negatief | PWM | 0 | 1 | achteruit |
| 0 | 0 | 0 | 0 | loopt uit |

Een tweede motor sluit je op dezelfde manier aan op ENB, IN3 en IN4, met bit 3, 4 en 5. Over de L298N valt al gauw 2 V of meer, dus de motor krijgt minder dan de voedingsspanning.

Heb je te weinig uitgangen, laat dan de ENA-jumper zitten en gebruik `InitInIn` met alleen IN1 en IN2.

### IBT-4

| J9 | IBT-4 |
| --- | --- |
| pin 7 (bit 3) | IN1 |
| pin 3 (bit 4) | IN2 |
| pin 5 | GND |

| `SetSpeed` | IN1 | IN2 | Motor |
| --- | --- | --- | --- |
| positief | PWM | 0 | vooruit |
| negatief | 0 | PWM | achteruit |
| 0 | 0 | 0 | stop |

Verkopers geven een motorspanning van 5–15 V op. Een officiële datasheet van de module is er niet: controleer de aansluitingen en de maximale spanning op je eigen exemplaar, en meet of de motor bij 0/0 uitloopt of remt.

### IBT-2 (BTS7960)

De IBT-2 wordt aangestuurd zoals de IBT-4: PWM op RPWM voor vooruit, PWM op LPWM voor achteruit. Daarnaast heeft de module twee enable-ingangen, R_EN en L_EN, en een eigen 5 V-voeding voor de logica (VCC). Verbind R_EN en L_EN met elkaar en sluit ze aan op een derde DO-bit; gebruik dan `InitInInEn` (in Xcos `NODEMCU_HBRIDGE` type 3).

| J9 | IBT-2 (8-polige header) |
| --- | --- |
| pin 7 (bit 3) | 1 RPWM |
| pin 3 (bit 4) | 2 LPWM |
| pin 8 (bit 5) | 3 R_EN en 4 L_EN, aan elkaar |
| — | 5 R_IS en 6 L_IS (stroommeting, niet aansluiten) |
| 5 V | 7 VCC |
| pin 5 | 8 GND |

Voor de 5 V kun je J7 pin 5 gebruiken (de encodervoeding); de logica van de IBT-2 gebruikt maar een paar mA.

| Aanroep | RPWM | LPWM | R_EN, L_EN | Motor |
| --- | --- | --- | --- | --- |
| `SetSpeed` positief | PWM | 0 | 1 | vooruit |
| `SetSpeed` negatief | 0 | PWM | 1 | achteruit |
| `SetSpeed(0)` | 0 | 0 | 1 | **remt** (beide lage schakelaars aan) |
| `Stop()`, en vóór de eerste `SetSpeed` | 0 | 0 | 0 | brug uit, motor loopt uit |

- Bij snelheid 0 wordt de motor kortgesloten en remt hij, anders dan bij de L298N. `Stop()` zet de enables laag: dan schakelt de brug helemaal uit. In Xcos gebeurt dat bij het stoppen van het model (`q`).
- Heb je geen bit over, sluit R_EN en L_EN dan aan op 5 V en gebruik `InitInIn(3, 4)` (in Xcos type 2). De brug staat dan altijd aan en de motor remt ook na het stoppen.
- De motorspanning is 6–27 V; de module kan veel stroom leveren (tientallen ampère). Zet een zekering in de motorvoeding en verbind de GND van de voeding met GND van het board.
- Kies een PWM-frequentie van 1–20 kHz; de BTS7960 is gemaakt voor maximaal ongeveer 25 kHz.

Andere bruggen met twee PWM-ingangen werken op dezelfde manier.

## PWM-frequentie kiezen

| Actuator | Frequentie | Waarom |
| --- | --- | --- |
| Lamp of led | 500 – 1000 Hz | geen zichtbaar knipperen |
| Motor via L298N | 1 – 5 kHz | de bipolaire transistors schakelen traag; hoger geeft meer verlies en warmte |
| Motor via MOSFET-brug (IBT-4, IBT-2) | 1 – 20 kHz | vanaf ongeveer 16 kHz hoor je de PWM niet meer |

Dit zijn richtwaarden. Wordt de module heet, verlaag dan de frequentie. De resolutie hangt van de frequentie af: 14 bits tot ongeveer 4,8 kHz, 11 bits bij 20 kHz en 10 bits bij 40 kHz.

## Testprogramma

`workspace/tests/pwm_output` test de bibliotheek met alle zes uitgangen: een L298N op bit 0, 1, 2, een IBT-4 op bit 3, 4 en een lamp op bit 5. Zet je in `main.cpp` `USE_IBT2` op `1`, dan stuurt het een IBT-2 aan op bit 3, 4, 5 in plaats van de IBT-4 en de lamp; het commando `ibt4` geldt dan voor de IBT-2. Na het opstarten staat alles uit. Commando's in de seriële monitor (115200 baud):

| Commando | Actie |
| --- | --- |
| `lamp 40` | lamp op 40 % (0 … 100) |
| `l298 -50` | motor op de L298N op 50 %, achteruit (−100 … 100) |
| `ibt4 50` | motor op de IBT-4 op 50 %, vooruit (−100 … 100) |
| `demo` | lamp dimt op en neer, beide motoren draaien heen en weer |
| `stop` | alles direct uit |

Voer de test eerst uit zonder modules en kijk naar de leds op het shield. Is de voedingsspanning hoger dan de motorspanning, verlaag dan eerst `MAX_DUTY` in `main.cpp`.

## Opmerkingen

- Gebruik een uitgang óf als PWM óf als gewone digitale uitgang. `SetBit()` en `SetOutput()` van `dio_lib` hebben geen effect op een PWM-uitgang.
- Roep `dio_device::Init()` niet opnieuw aan na de `Init` van de PWM: dan worden de pinnen weer gewone uitgangen.
- Laat een motor niet in één stap van vol vooruit naar vol achteruit gaan: dat geeft een zeer grote stroom. Het testprogramma gebruikt daarom een helling van 1 seconde van 0 naar 100 %.
- De bibliotheek heeft geen time-out. Stopt je taak, dan houdt de uitgang de laatste duty cycle; roep dus `Stop()` aan als je klaar bent.
