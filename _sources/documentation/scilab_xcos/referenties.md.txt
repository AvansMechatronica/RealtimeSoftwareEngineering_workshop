# Referenties

Alle links zijn gecontroleerd op 11 december 2026.

## Scilab en Xcos

| Onderwerp | Link |
| --- | --- |
| Scilab, website en download | [scilab.org](https://www.scilab.org/), [scilab.org/download](https://www.scilab.org/download) |
| Online help van Scilab | [help.scilab.org](https://help.scilab.org/) |
| Xcos, de blokschema-editor | [xcos](https://help.scilab.org/xcos) |
| Blokstructuur van een C computational function | [C_struct](https://help.scilab.org/C_struct) |
| C-blok in Xcos | [c_block](https://help.scilab.org/c_block) |
| Diagram als Scilab-variabele | [scicos_diagram](https://help.scilab.org/scicos_diagram), [importXcosDiagram](https://help.scilab.org/importXcosDiagram) |
| Simuleren vanuit een script | [scicos_simulate](https://help.scilab.org/scicos_simulate), [xcos_simulate](https://help.scilab.org/xcos_simulate) |
| Interface functions schrijven | [scicos_model](https://help.scilab.org/scicos_model), [scicos_getvalue](https://help.scilab.org/scicos_getvalue), [standard_define](https://help.scilab.org/standard_define) |
| Bibliotheken bouwen | [genlib](https://help.scilab.org/genlib), [ilib_for_link](https://help.scilab.org/ilib_for_link) |
| Eigen palet | [xcosPal](https://help.scilab.org/xcosPal), [xcosPalAddBlock](https://help.scilab.org/xcosPalAddBlock) |

### Gebruikte standaardblokken

[SUPER_f](https://help.scilab.org/SUPER_f) · [CLKINV_f](https://help.scilab.org/CLKINV_f) · [SampleCLK](https://help.scilab.org/SampleCLK) · [CSCOPE](https://help.scilab.org/CSCOPE) · [CONST_m](https://help.scilab.org/CONST_m) · [BIGSOM_f](https://help.scilab.org/BIGSOM_f) · [SUMMATION](https://help.scilab.org/SUMMATION) · [GAINBLK_f](https://help.scilab.org/GAINBLK_f) · [DLR](https://help.scilab.org/DLR) · [SATURATION](https://help.scilab.org/SATURATION) · [MUX](https://help.scilab.org/MUX) · [Counter](https://help.scilab.org/Counter)

## ESP32, FreeRTOS en PlatformIO

| Onderwerp | Link |
| --- | --- |
| GPIO en `attachInterrupt()` in Arduino-ESP32 | [GPIO](https://docs.espressif.com/projects/arduino-esp32/en/latest/api/gpio.html) |
| WiFi in Arduino-ESP32 (station en access point) | [WiFi](https://docs.espressif.com/projects/arduino-esp32/en/latest/api/wifi.html) |
| GPIO 36/39 en de radio/ADC | [ESP32-errata GPIO 3.11](https://docs.espressif.com/projects/esp-chip-errata/en/latest/esp32/03-errata-description/esp32/gpio-inputs-pulled-down.html) |
| Interrupt uitstellen naar een taak | [Deferred Interrupt Handling](https://www.freertos.org/Documentation/02-Kernel/02-Kernel-features/11-Deferred-interrupt-handling) |
| Semafoor vrijgeven vanuit een ISR | [xSemaphoreGiveFromISR](https://www.freertos.org/a00124.html) |
| PlatformIO-projectinstellingen | [platformio.ini](https://docs.platformio.org/en/latest/projectconf/index.html) |
| Het gebruikte ESP32-platform | [pioarduino/platform-espressif32](https://github.com/pioarduino/platform-espressif32) |

## Hardware op het RTSW-board

| Component | Datasheet | Library in deze workshop |
| --- | --- | --- |
| MCP3208, 8-kanaals 12-bit ADC | [Microchip](https://ww1.microchip.com/downloads/en/DeviceDoc/21298e.pdf) | [adc_3208_lib](../libraries/adc_3208_lib.md) |
| MCP4922, 2-kanaals 12-bit DAC | [Microchip](https://ww1.microchip.com/downloads/en/DeviceDoc/22250A.pdf) | [dac_4922_lib](../libraries/dac_4922_lib.md) |
| LS7366R, quadratuurteller | [LSI/CSI](https://lsicsi.com/datasheets/LS7366R.pdf) | [qc_7366_lib](../libraries/qc_7366_lib.md) |
| Schema NodeMCU-shield | [NodeMCU32SPlatform_v2.pdf](../../images/NodeMCU32SPlatform_v2.pdf) | |

## Hulpmiddelen

| Onderwerp | Link |
| --- | --- |
| Seriële poort in Python (bridge) | [pyserial](https://pyserial.readthedocs.io/en/latest/) |
| Java vanuit Scilab | [jimport (JIMS)](https://help.scilab.org/jimport), [java.net.Socket](https://docs.oracle.com/en/java/javase/17/docs/api/java.base/java/net/Socket.html) |
| Knoppen en schuifregelaars in Scilab | [uicontrol](https://help.scilab.org/uicontrol) |
| Teleplot (VS Code-extensie) | [Visual Studio Marketplace](https://marketplace.visualstudio.com/items?itemName=alexnesnes.teleplot), [broncode en dataformaat](https://github.com/nesnes/teleplot) |

## Achtergrond

| Onderwerp | Link |
| --- | --- |
| Hardware-in-the-loop | [Wikipedia](https://en.wikipedia.org/wiki/Hardware-in-the-loop_simulation) |
| PID-regelaar | [Wikipedia (nl)](https://nl.wikipedia.org/wiki/PID-regelaar), [Wikipedia (en)](https://en.wikipedia.org/wiki/Proportional%E2%80%93integral%E2%80%93derivative_controller) |
| Integrator-windup en anti-windup | [Wikipedia](https://en.wikipedia.org/wiki/Integral_windup) |
