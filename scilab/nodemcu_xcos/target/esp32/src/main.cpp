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
// Een interrupt tijdens een stap zet de semafoor op 1: de volgende stap start
// dan direct na de huidige (te laat). Komt er tijdens dezelfde stap nog een
// interrupt, dan staat de semafoor al op 1 en gaat die verloren: een overrun.
// Overruns worden geteld;
// na HIL_MAX_OVERRUNS achter elkaar gaat het board naar de veilige toestand.
//
// Scopes: de data-uitgangen van de superblock (in Xcos verbonden met de
// scopes) worden 1 op de HIL_STREAM_DECIMATION stappen via een queue naar
// StreamTask gestuurd, die ze in Teleplot-formaat (">p1_1:waarde") op de
// seriële poort zet. Bekijk ze met de Teleplot-extensie in VS Code of een
// andere seriële plotter. Printen gebeurt dus NIET in de realtime-taak.
//
// Commando's (115200 baud, één per regel, afsluiten met Enter):
//   s                  statistieken
//   p                  streamen van scope-signalen aan/uit
//   q                  stoppen (veilige toestand)
//   list               alle live parameters (NODEMCU_PARAM-blokken)
//   get <naam>         één parameter
//   set <naam> <getal> parameter veranderen (begrensd op min..max)
// Antwoorden op list/get/set: "#param <naam> <waarde> <min> <max>",
// afgesloten met "#end" (list) of "#error <tekst>".
// Scilab gebruikt dit via tools/nodemcu_bridge.py (nodemcu_live / nodemcu_set).
//
// OLED-display (als INCLUDE_OLED_DISPLAY gedefinieerd is, zie platformio.ini):
// status van het model, gemeten klokfrequentie, langste staptijd, overruns en
// de laatst veranderde parameter. Het display wordt alleen vanuit loop()
// bijgewerkt (lage prioriteit), nooit vanuit de realtime-taak.
//
// Klokbron (NODEMCU_CLK): 0 = digitale ingang, 1 = interne hardware-timer
// met precies de periode uit het model (HIL_CLOCK_SOURCE).
//
// Revision: V0.2
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include <Arduino.h>
#include <stdlib.h>
#include <string.h>

#include "dio_lib.h"
#include "nodemcu_hal.h"
#include "nodemcu_params.h"
#include "nodemcu_target_config.h"   // gegenereerd door nodemcu_prepare_target()
#include "xcos_model_glue.h"

#ifdef INCLUDE_OLED_DISPLAY
#include "oled_lib.h"
static oledDisplay statusOled;
static bool        oledOk = false;
#endif

// klokbron: 0 = digitale ingang (bijv. klokgenerator J6 -> J11), 1 = interne timer
#ifndef HIL_CLOCK_SOURCE
#define HIL_CLOCK_SOURCE        0
#endif
#ifndef HIL_CLOCK_PERIOD_US
#define HIL_CLOCK_PERIOD_US     ((uint32_t)(HIL_CLOCK_PERIOD_S * 1e6 + 0.5))
#endif

#ifndef HIL_MAX_OVERRUNS
#define HIL_MAX_OVERRUNS        10
#endif

#define MODEL_TASK_STACK        8192
#define MODEL_TASK_PRIORITY     (configMAX_PRIORITIES - 2)
#define MODEL_TASK_CORE         1       // core 0 houdt WiFi/systeemtaken

#ifndef HIL_N_OUT_PORTS
#define HIL_N_OUT_PORTS         0
#define HIL_OUT_SIZES           {0}
#define HIL_N_OUT_TOTAL         0
#endif
#ifndef HIL_STREAM_DECIMATION
#define HIL_STREAM_DECIMATION   10
#endif

#define STREAM_TASK_STACK       4096
#define STREAM_TASK_PRIORITY    1
#define STREAM_TASK_CORE        0
#define STREAM_QUEUE_LENGTH     32

typedef struct
{
    float t;
    float value[HIL_N_OUT_TOTAL > 0 ? HIL_N_OUT_TOTAL : 1];
} ScopeSample;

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
static volatile bool     streamEnabled = true;
static volatile uint32_t streamDropCount = 0;
static QueueHandle_t     ScopeQueue = NULL;
static hw_timer_t       *clockTimer = NULL;   // alleen bij HIL_CLOCK_SOURCE == 1

// status voor het display (gezet door ModelTask / commando's, gelezen in loop())
typedef enum { HIL_STARTING, HIL_RUNNING, HIL_STOPPED } HilState;
static volatile HilState hilState = HIL_STARTING;
static const char *volatile stopReason = "";
static char        lastParamMsg[24] = "";
static uint32_t    lastParamMs = 0;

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
// klok starten en stoppen

static void StartClock(void)
{
#if HIL_CLOCK_SOURCE == 1
    // hardware-timer met 1 MHz tikken: alarm elke HIL_CLOCK_PERIOD_US
    clockTimer = timerBegin(1000000);
    timerAttachInterrupt(clockTimer, &ClockIsr);
    timerAlarm(clockTimer, HIL_CLOCK_PERIOD_US, true, 0);
    Serial.printf("> klok: interne timer, periode %lu us\n", (unsigned long)HIL_CLOCK_PERIOD_US);
#else
    int16_t gpio = dio_device().GetGPIONumberInput(HIL_CLOCK_DI_BIT);
    pinMode(gpio, INPUT);
    attachInterrupt(digitalPinToInterrupt(gpio), ClockIsr, HIL_CLOCK_EDGE);
    Serial.printf("> klok-interrupt op DI bit %d (J11, GPIO %d), nominaal %.0f us\n",
                  HIL_CLOCK_DI_BIT, gpio, HIL_CLOCK_PERIOD_S * 1e6);
#endif
}

static void StopClock(void)
{
#if HIL_CLOCK_SOURCE == 1
    if (clockTimer != NULL)
    {
        timerEnd(clockTimer);
        clockTimer = NULL;
    }
#else
    detachInterrupt(digitalPinToInterrupt(dio_device().GetGPIONumberInput(HIL_CLOCK_DI_BIT)));
#endif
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
        stopReason = "init mislukt";
        hilState = HIL_STOPPED;
        vTaskDelete(NULL);
    }

    hilState = HIL_RUNNING;
    stopReason = "gestopt (q)";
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

#if HIL_N_OUT_TOTAL > 0
        // scope-signalen doorgeven aan StreamTask (nooit blokkeren)
        if (streamEnabled && (k % HIL_STREAM_DECIMATION) == 0)
        {
            ScopeSample sample;
            const double *out = xcos_model_outputs();
            sample.t = (float)t;
            for (int i = 0; i < HIL_N_OUT_TOTAL; i++)
            {
                sample.value[i] = (float)out[i];
            }
            if (xQueueSend(ScopeQueue, &sample, 0) != pdTRUE)
            {
                ++streamDropCount;
            }
        }
#endif

        if (err != 0 || consecutiveOverruns >= HIL_MAX_OVERRUNS)
        {
            stopReason = err ? "modelfout" : "overruns";
            Serial.printf("> stop: %s\n", stopReason);
            break;
        }
        ++k;
    }

    StopClock();
    xcos_model_end();
    nodemcu_hal_safe_state();
    Serial.println("> model gestopt, uitgangen in veilige toestand");
    hilState = HIL_STOPPED;
    vTaskDelete(NULL);
}

///////////////////////////////////////////////////////////////////////////////
// StreamTask: scope-signalen naar de seriële poort (Teleplot-formaat)
//
// Naam per signaal: p<poort>_<element>, bijv. p1_2 = 2e waarde van uitgang 1.

void StreamTask(void *pvParameters)
{
    (void)pvParameters;
    static const int sizes[HIL_N_OUT_PORTS > 0 ? HIL_N_OUT_PORTS : 1] = HIL_OUT_SIZES;
    ScopeSample sample;

    for (;;)
    {
        if (xQueueReceive(ScopeQueue, &sample, portMAX_DELAY) != pdTRUE)
        {
            continue;
        }
        unsigned long tMs = (unsigned long)(sample.t * 1000.0f);
        int idx = 0;
        for (int p = 0; p < HIL_N_OUT_PORTS; p++)
        {
            for (int e = 0; e < sizes[p]; e++)
            {
                Serial.printf(">p%d_%d:%lu:%.4f\n", p + 1, e + 1, tMs, sample.value[idx++]);
            }
        }
    }
}

///////////////////////////////////////////////////////////////////////////////

static void PrintStats(void)
{
    portENTER_CRITICAL(&statsLock);
    uint32_t isr = isrCount, steps = stepCount, ovr = overrunCount, maxUs = maxStepUs;
    portEXIT_CRITICAL(&statsLock);

    Serial.printf("> %s: interrupts %lu, stappen %lu, overruns %lu, max stap %lu us (budget %.0f us), scope-samples verloren %lu\n",
                  "HIL", (unsigned long)isr, (unsigned long)steps, (unsigned long)ovr,
                  (unsigned long)maxUs, HIL_CLOCK_PERIOD_S * 1e6, (unsigned long)streamDropCount);
}

void setup()
{
    Serial.begin(115200);
    delay(200);
    Serial.println("> NodeMCU HIL runtime (Xcos)");

#ifdef INCLUDE_OLED_DISPLAY
    oledOk = statusOled.Init();
    if (!oledOk)
    {
        Serial.println("> OLED init mislukt");
    }
    else
    {
        statusOled.Clear();
        statusOled.WriteLine(0, "NodeMCU HIL", ALIGN_CENTER);
        statusOled.WriteLine(1, "Xcos-model", ALIGN_CENTER);
        statusOled.WriteLine(2, "initialiseren", ALIGN_CENTER);
    }
#endif

    nodemcu_hal_init();

    TickSemaphore = xSemaphoreCreateBinary();
#if HIL_N_OUT_TOTAL > 0
    ScopeQueue = xQueueCreate(STREAM_QUEUE_LENGTH, sizeof(ScopeSample));
    xTaskCreatePinnedToCore(StreamTask, "tsk_scope", STREAM_TASK_STACK, NULL,
                            STREAM_TASK_PRIORITY, NULL, STREAM_TASK_CORE);
#endif
    xTaskCreatePinnedToCore(ModelTask, "tsk_xcos", MODEL_TASK_STACK, NULL,
                            MODEL_TASK_PRIORITY, &handle_ModelTask, MODEL_TASK_CORE);

    StartClock();
}

///////////////////////////////////////////////////////////////////////////////
// Commando's van de seriële poort (regel voor regel)

static void PrintParam(int i)
{
    Serial.printf("#param %s %.6g %.6g %.6g\n", nodemcu_param_name(i),
                  nodemcu_param_get(i), nodemcu_param_min(i), nodemcu_param_max(i));
}

static void HandleCommand(char *line)
{
    char *cmd = strtok(line, " \t");
    if (cmd == NULL)
    {
        return;
    }
    if (strcmp(cmd, "s") == 0)
    {
        PrintStats();
    }
    else if (strcmp(cmd, "p") == 0)
    {
        streamEnabled = !streamEnabled;
        Serial.printf("> streamen %s\n", streamEnabled ? "aan" : "uit");
    }
    else if (strcmp(cmd, "q") == 0)
    {
        stopRequested = true;
    }
    else if (strcmp(cmd, "list") == 0)
    {
        for (int i = 0; i < nodemcu_param_count(); i++)
        {
            PrintParam(i);
        }
        Serial.println("#end");
    }
    else if (strcmp(cmd, "get") == 0 || strcmp(cmd, "set") == 0)
    {
        char *name = strtok(NULL, " \t");
        char *val  = strtok(NULL, " \t");
        if (name == NULL || (cmd[0] == 's' && val == NULL))
        {
            Serial.println("#error gebruik: get <naam> | set <naam> <waarde>");
            return;
        }
        double applied = 0.0;
        if (cmd[0] == 's')
        {
            if (nodemcu_param_set(name, atof(val), &applied) != 0)
            {
                Serial.printf("#error onbekende parameter %s\n", name);
                return;
            }
            snprintf(lastParamMsg, sizeof(lastParamMsg), "%s=%.4g", name, applied);
            lastParamMs = millis();
        }
        for (int i = 0; i < nodemcu_param_count(); i++)
        {
            if (strcmp(nodemcu_param_name(i), name) == 0)
            {
                PrintParam(i);
                return;
            }
        }
        Serial.printf("#error onbekende parameter %s\n", name);
    }
    else
    {
        Serial.printf("#error onbekend commando %s\n", cmd);
    }
}

///////////////////////////////////////////////////////////////////////////////
// OLED: statusweergave, elke 500 ms bijgewerkt vanuit loop()

#ifdef INCLUDE_OLED_DISPLAY
static void OledShow(const char *l0, const char *l1, const char *l2, const char *l3)
{
    statusOled.Clear();
    statusOled.WriteLine(0, l0, ALIGN_CENTER);
    statusOled.WriteLine(1, l1, ALIGN_CENTER);
    statusOled.WriteLine(2, l2, ALIGN_CENTER);
    statusOled.WriteLine(3, l3, ALIGN_CENTER);
}

static void UpdateOled(void)
{
    static uint32_t lastMs = 0, lastIsr = 0;
    static HilState shownState = HIL_STARTING;
    uint32_t now = millis();

    if (!oledOk || now - lastMs < 500)
    {
        return;
    }
    uint32_t dtMs = now - lastMs;
    lastMs = now;

    portENTER_CRITICAL(&statsLock);
    uint32_t isr = isrCount, ovr = overrunCount, maxUs = maxStepUs;
    portEXIT_CRITICAL(&statsLock);
    uint32_t freq = (uint32_t)((uint64_t)(isr - lastIsr) * 1000U / (dtMs ? dtMs : 1));
    lastIsr = isr;

    char l1[24], l2[24], l3[24];
    switch (hilState)
    {
        case HIL_STARTING:
            break;

        case HIL_RUNNING:
            if (freq == 0)
            {
#if HIL_CLOCK_SOURCE == 1
                OledShow("geen klok!", "interne timer", "start niet", "");
#else
                snprintf(l1, sizeof(l1), "DI%d = J11 pin %d", HIL_CLOCK_DI_BIT,
                         (int)("162738"[HIL_CLOCK_DI_BIT] - '0'));
                OledShow("geen klok!", l1, "klok", "aangesloten?");
#endif
            }
            else
            {
                snprintf(l1, sizeof(l1), "%lu Hz", (unsigned long)freq);
                snprintf(l2, sizeof(l2), "max %lu us", (unsigned long)maxUs);
                if (lastParamMsg[0] != '\0' && now - lastParamMs < 3000)
                {
                    snprintf(l3, sizeof(l3), "%s", lastParamMsg);
                }
                else
                {
                    snprintf(l3, sizeof(l3), "overruns %lu", (unsigned long)ovr);
                }
#if HIL_CLOCK_SOURCE == 1
                snprintf(l1, sizeof(l1), "%lu Hz timer", (unsigned long)freq);
#endif
                OledShow("HIL draait", l1, l2, l3);
            }
            break;

        case HIL_STOPPED:
            if (shownState != HIL_STOPPED)
            {
                snprintf(l3, sizeof(l3), "overruns %lu", (unsigned long)ovr);
                OledShow("HIL gestopt", stopReason, "DAC 0V, DO laag", l3);
            }
            break;
    }
    shownState = hilState;
}
#endif

void loop()
{
    static char cmdBuf[64];
    static int  cmdLen = 0;

    while (Serial.available())
    {
        char c = Serial.read();
        if (c == '\n' || c == '\r')
        {
            if (cmdLen > 0)
            {
                cmdBuf[cmdLen] = '\0';
                HandleCommand(cmdBuf);
                cmdLen = 0;
            }
        }
        else if (cmdLen < (int)sizeof(cmdBuf) - 1)
        {
            cmdBuf[cmdLen++] = c;
        }
    }
#ifdef INCLUDE_OLED_DISPLAY
    UpdateOled();
#endif
    delay(20);
}
