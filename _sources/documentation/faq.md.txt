# Veelgestelde vragen

## Waar vind ik de workshopbestanden?

Je kunt de workshopbestanden downloaden als ZIP of clonen via Git. Zie de installatiepagina voor de stappen.

## Mag ik de bestanden in OneDrive zetten?

Nee. Plaats de workshopbestanden niet in een OneDrive-map. Dit kan problemen geven bij compileren, padnamen en rechten.

## Welk project moet ik openen voor een opdracht?

Open altijd het project dat in de opdrachttekst staat genoemd (bijvoorbeeld `opdracht2/FlashLeds` of `opdracht3/Framework_3_1`).

## Mijn code compileert niet, wat nu?

Controleer eerst:

1. Of je in de juiste projectmap werkt.
2. Of je alle haakjes en puntkomma's hebt.
3. Of je alleen geldige poorten/bits gebruikt.
4. Of PlatformIO of Microchip Studio zonder fouten is geinstalleerd.

Lukt het daarna nog niet, vraag hulp aan de practicumbegeleider en neem de foutmelding mee.

## Mijn upload naar de ESP32 lukt niet

Controleer:

1. USB-kabel en aansluiting.
2. Of de juiste COM-poort beschikbaar is.
3. Of de ESP32 correct wordt herkend in de ontwikkelomgeving.
4. Of er geen ander programma de poort bezet.

## Mijn programma is gecrasht, wat nu?
Als de Hartbeat LED op de ESP32 niet meer knippert, is het programma gecrasht. Meestal is dit het gevolg van een Task Control Block (TCB) dat groter is dan de gereserveerde stack. Dit kan gebeuren als er te veel lokale variabelen in een taak worden gebruikt of als er te veel taken zijn aangemaakt. De reden ligt dan vaak bij de `xTaskCreate` functie. Controleer of de stackgrootte van de taak groot genoeg is. De stackgrootte wordt meegegeven in de `xTaskCreate` functie, bijvoorbeeld:
```cpp
result = xTaskCreate(UserTask, "tsk_User", (configMINIMAL_STACK_SIZE), NULL, priority, &handle_UserTask);
```
Oplossing: Vergroot de stackgrootte van de taak. Bijvoorbeeld:
```cpp
result = xTaskCreate(UserTask, "tsk_User", (configMINIMAL_STACK_SIZE * 2), NULL, priority, &handle_UserTask);
```
Je kunt natuurlijk ook een andere waarde gebruiken, maar zorg dat de stackgrootte van de taak groot genoeg is. Als je niet weet hoe groot de stackgrootte moet zijn, kun je dit opzoeken in de documentatie van FreeRTOS.
