///////////////////////////////////////////////////////////////////////////////
//
// main.cpp - realtime-runtime voor een uit Xcos gegenereerd model
//
// Timing:
//   klokgenerator --> digitale ingang (HIL_CLOCK_DI_BIT) --> GPIO-interrupt
//   ClockIsr()    : telt, geeft TickSemaphore vrij (zo kort mogelijk!)
//   ModelTask()   : wacht op de semafoor en voert één modelstap uit
//                   (ADC/ENC/DI lezen -> regelaar -> DAC/DO schrijven)
//
// Dit is hetzelfde patroon als ClockInterruptHandler/ControlLoop in
// workspace/examples/ControlLoop_*, alleen komt de klok nu van buiten en is
// de regelaar gegenereerd uit Xcos.
//
// Een interrupt die binnenkomt terwijl de vorige stap nog loopt, is een
// overrun: de binaire semafoor staat dan al op 1. Die worden geteld;
// na HIL_MAX_OVERRUNS achter elkaar gaat het board naar de veilige toestand.
//
// Console (115200 baud): "s" = statistieken, "q" = stoppen (veilige toestand).
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include <Arduino.h>

#include "dio_lib.h"
#include "nodemcu_hal.h"
#include "nodemcu_target_config.h"   // gegenereerd door nodemcu_prepare_target()
#include "xcos_model_glue.h"

#ifndef HIL_MAX_OVERRUNS
#define HIL_MAX_OVERRUNS        10
#endif

#define MODEL_TASK_STACK        8192
#define MODEL_TASK_PRIORITY     (configMAX_PRIORITIES - 2)
#define MODEL_TASK_CORE         1       // core 0 houdt WiFi/systeemtaken

///////////////////////////////////////////////////////////////////////////////
// globals

static SemaphoreHandle_t TickSemaphore = NULL;
static TaskHandle_t      handle_ModelTask = NULL;
static portMUX_TYPE      statsLock = portMUX_INITIALIZER_UNLOCKED;

static volatile uint32_t isrCount = 0;
static volatile uint32_t overrunCount = 0;
static volatile uint32_t stepCount = 0;
static volatile uint32_t maxStepUs = 0;
static volatile bool     stopRequested = false;

///////////////////////////////////////////////////////////////////////////////
// ISR: elke flank van de klokgenerator

void IRAM_ATTR ClockIsr(void)
{
    BaseType_t higherPriorityTaskWoken = pdFALSE;

    portENTER_CRITICAL_ISR(&statsLock);
    ++isrCount;
    portEXIT_CRITICAL_ISR(&statsLock);

    if (xSemaphoreGiveFromISR(TickSemaphore, &higherPriorityTaskWoken) != pdTRUE)
    {
        portENTER_CRITICAL_ISR(&statsLock);
        ++overrunCount;
        portEXIT_CRITICAL_ISR(&statsLock);
    }
    portYIELD_FROM_ISR(higherPriorityTaskWoken);
}

///////////////////////////////////////////////////////////////////////////////
// ModelTask: één modelstap per klok-interrupt

void ModelTask(void *pvParameters)
{
    (void)pvParameters;
    uint32_t k = 0;
    uint32_t lastOverruns = 0;
    uint32_t consecutiveOverruns = 0;

    if (xcos_model_init() != 0)
    {
        Serial.println("> model init mislukt, veilige toestand");
        nodemcu_hal_safe_state();
        vTaskDelete(NULL);
    }

    while (!stopRequested)
    {
        if (xSemaphoreTake(TickSemaphore, pdMS_TO_TICKS(1000)) != pdTRUE)
        {
            continue;   // geen klok: blijven wachten (stop blijft mogelijk)
        }

        // Tijd = aantal stappen * nominale periode. De echte tijdbasis is de
        // klokgenerator; het model ziet een equidistante tijd.
        double t = (double)k * HIL_CLOCK_PERIOD_S;

        uint32_t t0 = micros();
        int err = xcos_model_step(t);
        uint32_t dt = micros() - t0;

        portENTER_CRITICAL(&statsLock);
        ++stepCount;
        if (dt > maxStepUs) maxStepUs = dt;
        uint32_t overruns = overrunCount;
        portEXIT_CRITICAL(&statsLock);

        consecutiveOverruns = (overruns != lastOverruns) ? consecutiveOverruns + 1 : 0;
        lastOverruns = overruns;

        if (err != 0 || consecutiveOverruns >= HIL_MAX_OVERRUNS)
        {
            Serial.printf("> stop: %s\n", err ? "modelfout" : "te veel overruns");
            break;
        }
        ++k;
    }

    detachInterrupt(digitalPinToInterrupt(dio_device().GetGPIONumberInput(HIL_CLOCK_DI_BIT)));
    xcos_model_end();
    nodemcu_hal_safe_state();
    Serial.println("> model gestopt, uitgangen in veilige toestand");
    vTaskDelete(NULL);
}

///////////////////////////////////////////////////////////////////////////////

static void PrintStats(void)
{
    portENTER_CRITICAL(&statsLock);
    uint32_t isr = isrCount, steps = stepCount, ovr = overrunCount, maxUs = maxStepUs;
    portEXIT_CRITICAL(&statsLock);

    Serial.printf("> %s: interrupts %lu, stappen %lu, overruns %lu, max stap %lu us (budget %.0f us)\n",
                  "HIL", (unsigned long)isr, (unsigned long)steps, (unsigned long)ovr,
                  (unsigned long)maxUs, HIL_CLOCK_PERIOD_S * 1e6);
}

void setup()
{
    Serial.begin(115200);
    delay(200);
    Serial.println("> NodeMCU HIL runtime (Xcos)");

    nodemcu_hal_init();

    TickSemaphore = xSemaphoreCreateBinary();
    xTaskCreatePinnedToCore(ModelTask, "tsk_xcos", MODEL_TASK_STACK, NULL,
                            MODEL_TASK_PRIORITY, &handle_ModelTask, MODEL_TASK_CORE);

    int16_t gpio = dio_device().GetGPIONumberInput(HIL_CLOCK_DI_BIT);
    pinMode(gpio, INPUT);
    attachInterrupt(digitalPinToInterrupt(gpio), ClockIsr, HIL_CLOCK_EDGE);
    Serial.printf("> klok-interrupt op DI bit %d (GPIO %d), nominaal %.0f us\n",
                  HIL_CLOCK_DI_BIT, gpio, HIL_CLOCK_PERIOD_S * 1e6);
}

void loop()
{
    if (Serial.available())
    {
        char c = Serial.read();
        if (c == 's') PrintStats();
        if (c == 'q') stopRequested = true;
    }
    delay(50);
}
