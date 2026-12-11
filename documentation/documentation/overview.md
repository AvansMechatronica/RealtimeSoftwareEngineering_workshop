# Inleiding

Welkom bij de workshop Realtime Software Engineering.

In deze workshop leer je hoe je realtime systemen ontwerpt en implementeert. Als basis wordt gebruikgemaakt van [FreeRTOS](https://www.freertos.org/), een realtime besturingssysteem voor microcontrollers. Je werkt met praktische opdrachten waarin je stap voor stap kennis opbouwt over:

- basisprincipes van realtime software;
- programmeren voor microcontrollers;
- in- en output op microcontrollers;
- bitbewerkingen en logica;
- testen en simuleren van embedded software.


Bij de workshop wordt gebruikgemaakt van het NodeMCU-Shield, zoals weergegeven in de onderstaande afbeelding.
![NodeMCU-Shield](../images/node_mcu_shield.jpg)
*Figuur 1. NodeMCU-Shield*

:::{attention}
In de workshop wordt geprogrammeerd in de taal C, echter alle bibliotheek functies zijn geschreven in C++. Je kunt alle member-functies van een object aanroepen zoals je dat in C zou doen, echter de functie wordt voorafgegaan met een verwijzing naar het object gevolgd door een ``.``(directe toegang) of een ``->``(bij pointers) operator. Hier is een voorbeeld:

*Voorbeeld van directe toegang tot member-functies van een object in C++*
```cpp
dio_device dio;

dio.SetBit(0);  // Zet de LED aan op basis van het ledNumber
dio.ClearBit(0);  // Zet de LED uit op basis van het ledNumber
```

*Voorbeeld van toegang tot member-functies van een object via een pointer in C++*

```cpp
dio_device *dio;
dio = new dio_device();

dio->SetBit(0);  // Zet de LED aan op basis van het ledNumber
dio->ClearBit(0);  // Zet de LED uit op basis van het ledNumber
```

:::
## Modelgebaseerd ontwerpen met Scilab/Xcos

In de opdrachten schrijf je de realtime software met de hand in C/C++. In de praktijk wordt regelsoftware vaak ook *modelgebaseerd* ontworpen: je tekent de regeling als blokschema, controleert haar met een simulatie, en laat de computer daaruit de code voor de microcontroller genereren. In deze workshop gebruik je daarvoor [Scilab](https://www.scilab.org/) met **Xcos**.

**Scilab** is open-source software voor numerieke berekeningen, vergelijkbaar met MATLAB. Het is oorspronkelijk ontwikkeld bij het Franse onderzoeksinstituut [INRIA](https://www.inria.fr/).

**Scicos** (*Scilab Connected Object Simulator*) is de simulator voor dynamische systemen die bij INRIA voor Scilab is ontwikkeld. Een model bestaat uit blokken die met lijnen worden verbonden:

- **datalijnen** (zwart) dragen signalen van blok naar blok;
- **activatielijnen** (rood) bepalen *wanneer* een blok wordt uitgevoerd, bijvoorbeeld bij elke tik van een klok.

Met die activaties kun je continue systemen (een motor, een proces) en discrete systemen (een digitale regelaar die op een klok loopt) in één model combineren. Elk blok bestaat uit een Scilab-functie die het blok in de editor beschrijft (dialoogvenster, poorten) en een *computational function*, meestal in C, die het rekenwerk doet. Zie [Scicos op Wikipedia](https://en.wikipedia.org/wiki/Scicos).

**Xcos** is de grafische blokschema-editor in de huidige versies van Scilab en is de opvolger van de oude Scicos-editor (die in de Scilab-help als verouderd staat, zie [scicos](https://help.scilab.org/docs/5.3.0/fr_FR/scicos.html)). Onder de motorkap rekent Xcos nog steeds met de Scicos-simulator: daarom heten veel functies en datastructuren nog `scicos_...` (`scicos_block`, `scicos_diagram`, `scicos_simulate`). Zie de [Xcos-documentatie](https://help.scilab.org/xcos).

Voor deze workshop zijn er Xcos-blokken gemaakt voor de hardware van het NodeMCU-Shield: de ADC, de DAC, de encoder, de digitale in- en uitgangen en een klokblok voor de hardware-interrupt. Met *code generation* zet Xcos een regeling om naar C-code, die op de ESP32 realtime draait met dezelfde FreeRTOS-technieken als in de opdrachten: een interrupt geeft een semafoor vrij en een taak met hoge prioriteit voert de regelstap uit. Dit heet *hardware-in-the-loop* (HIL). Alles hierover staat in het hoofdstuk [Scilab/Xcos: realtime HIL met de NodeMCU](scilab_xcos.md).
