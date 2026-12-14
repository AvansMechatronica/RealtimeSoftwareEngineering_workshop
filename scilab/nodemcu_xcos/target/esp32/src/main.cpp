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
// Live verbinding met Scilab: via USB (tools/nodemcu_bridge.py) of via WiFi.
// De keuze staat in include/wifi_config.h (aan te maken met nodemcu_wifi()
// in Scilab): HIL_LINK_WIFI 0 = alleen USB, 1 = bestaand WiFi-netwerk
// (station), 2 = hotspot op de ESP32. Bij WiFi luistert de ESP32 op TCP-poort
// HIL_TCP_PORT en spreekt hij hetzelfde protocol als de bridge (H/D-regels,
// #param, ...), zodat Scilab direct kan verbinden: nodemcu_connect("<ip>").
//
// Heartbeat-led (LED_PIN_ESP32_BOARD, het blauwe ledje op de ESP32):
//   knippert 1x per seconde   model draait en krijgt klokpulsen (live)
//   knippert snel (5 Hz)       model wacht op klokpulsen (geen klok)
//   kort flitsje elke 2 s      model gestopt (q, overruns, fout)
//   brandt continu             opstarten
// Wordt bijgewerkt vanuit loop() (lage prioriteit), net als het OLED-display.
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
#include <esp_system.h>

#include "dio_lib.h"
#include "nodemcu_hal.h"
#include "nodemcu_params.h"
#include "nodemcu_target_config.h"   // gegenereerd door nodemcu_prepare_target()
#include "xcos_model_glue.h"

// WiFi-instellingen (optioneel bestand, gemaakt met nodemcu_wifi() in Scilab)
#if __has_include("wifi_config.h")
#include "wifi_config.h"
#endif
#ifndef HIL_LINK_WIFI
#define HIL_LINK_WIFI           0       // 0 = USB, 1 = WiFi-netwerk, 2 = hotspot
#endif
#ifndef HIL_WIFI_SSID
#define HIL_WIFI_SSID           ""
#define HIL_WIFI_PASS           ""
#endif
#ifndef HIL_AP_SSID
#define HIL_AP_SSID             "NodeMCU-HIL"
#define HIL_AP_PASS             "nodemcuhil"
#endif
#ifndef HIL_TCP_PORT
#define HIL_TCP_PORT            47270
#endif
#ifndef HIL_MDNS_NAME
#define HIL_MDNS_NAME           "nodemcu-hil"
#endif

#if HIL_LINK_WIFI
#include <WiFi.h>
#include <ESPmDNS.h>
#endif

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

#define STREAM_TASK_STACK       8192    // printf met floats + TCP-stack: ruim nemen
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
static TaskHandle_t      handle_StreamTask = NULL;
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
static SemaphoreHandle_t cmdMutex = NULL;     // HandleCommand vanuit loop() en StreamTask
static char              linkIp[24] = "";    // IP-adres bij WiFi (voor OLED en "s")

static void HandleCommand(char *line, Print &out);

// waarom is het board de laatste keer gestart? (onverwachte herstart opsporen)
static const char *ResetReasonText(void)
{
    switch (esp_reset_reason())
    {
        case ESP_RST_POWERON:   return "spanning ingeschakeld of reset via EN/USB";
        case ESP_RST_EXT:       return "externe reset";
        case ESP_RST_SW:        return "software-reset";
        case ESP_RST_PANIC:     return "CRASH (panic, zie seriele monitor)";
        case ESP_RST_INT_WDT:   return "CRASH (interrupt-watchdog)";
        case ESP_RST_TASK_WDT:  return "CRASH (task-watchdog)";
        case ESP_RST_WDT:       return "CRASH (watchdog)";
        case ESP_RST_BROWNOUT:  return "BROWNOUT (voedingsspanning te laag)";
        default:                return "onbekend";
    }
}

#if HIL_LINK_WIFI
static WiFiServer *linkServer = NULL;
static WiFiClient  linkClient;
#endif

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
// WiFi-verbinding (HIL_LINK_WIFI 1 of 2): server starten, client accepteren,
// commando's lezen. Wordt alleen vanuit StreamTask aangeroepen.

#if HIL_LINK_WIFI
static void LinkService(void)
{
    static bool   started = false;
    static char   rx[64];
    static int    rxLen = 0;

    if (!started)
    {
#if HIL_LINK_WIFI == 1
        if (WiFi.status() != WL_CONNECTED)
        {
            return;     // nog bezig met verbinden
        }
        snprintf(linkIp, sizeof(linkIp), "%s", WiFi.localIP().toString().c_str());
#else
        snprintf(linkIp, sizeof(linkIp), "%s", WiFi.softAPIP().toString().c_str());
#endif
        linkServer = new WiFiServer(HIL_TCP_PORT);
        linkServer->begin();
        linkServer->setNoDelay(true);
        if (MDNS.begin(HIL_MDNS_NAME))
        {
            MDNS.addService("nodemcu-hil", "tcp", HIL_TCP_PORT);
        }
        Serial.printf("> WiFi: verbind Scilab met nodemcu_connect(\"%s\")  (poort %d, of %s.local)\n",
                      linkIp, HIL_TCP_PORT, HIL_MDNS_NAME);
        started = true;
    }

    if (!linkClient || !linkClient.connected())
    {
        WiFiClient c = linkServer->accept();
        if (c)
        {
            linkClient = c;
            linkClient.setNoDelay(true);
            linkClient.println("> NodeMCU HIL runtime (WiFi)");
            linkClient.printf("> laatste start: %s\n", ResetReasonText());
            rxLen = 0;
            Serial.printf("> WiFi: Scilab verbonden vanaf %s\n", c.remoteIP().toString().c_str());
        }
        return;
    }

    while (linkClient.available())
    {
        char ch = (char)linkClient.read();
        if (ch == '\n' || ch == '\r')
        {
            if (rxLen > 0)
            {
                rx[rxLen] = '\0';
                xSemaphoreTake(cmdMutex, portMAX_DELAY);
                HandleCommand(rx, linkClient);
                xSemaphoreGive(cmdMutex);
                rxLen = 0;
            }
        }
        else if (rxLen < (int)sizeof(rx) - 1)
        {
            rx[rxLen++] = ch;
        }
    }
}
#endif

///////////////////////////////////////////////////////////////////////////////
// StreamTask: scope-signalen naar de seriële poort (Teleplot-formaat) of, als
// Scilab via WiFi verbonden is, naar die client (H/D-regels zoals de bridge).
//
// Naam per signaal: p<poort>_<element>, bijv. p1_2 = 2e waarde van uitgang 1.
//
// Belasting: deze taak deelt core 0 met de WiFi-taken. Elke TCP-write wordt
// een eigen WiFi-pakket (NoDelay), dus regels worden verzameld en elke
// LINK_FLUSH_MS in één keer verstuurd. Anders raakt core 0 overbelast, komt
// de idle-taak niet meer aan de beurt en herstart de task-watchdog het board.

#if HIL_LINK_WIFI
#define LINK_FLUSH_MS           50
#define LINK_LINE_SIZE          (32 + 16 * (HIL_N_OUT_TOTAL > 0 ? HIL_N_OUT_TOTAL : 1))
#define LINK_BUF_SIZE           (1400 + 2 * LINK_LINE_SIZE)

static char     linkBuf[LINK_BUF_SIZE];
static size_t   linkLen = 0;
static uint32_t linkFlushMs = 0;

static void LinkFlush(void)
{
    if (linkLen > 0)
    {
        linkClient.write((const uint8_t *)linkBuf, linkLen);
        linkLen = 0;
    }
    linkFlushMs = millis();
}

static void LinkAddLine(const char *line)
{
    if (linkLen + LINK_LINE_SIZE + 2 > sizeof(linkBuf))
    {
        LinkFlush();
    }
    int n = snprintf(linkBuf + linkLen, sizeof(linkBuf) - linkLen, "%s\r\n", line);
    if (n > 0 && (size_t)n < sizeof(linkBuf) - linkLen)
    {
        linkLen += n;
    }
}

static void LinkAddSample(const ScopeSample *sample, const int *sizes)
{
    static uint32_t lastHeaderMs = 0;
    static char line[LINK_LINE_SIZE];

    if (millis() - lastHeaderMs > 1000)
    {
        int n = snprintf(line, sizeof(line), "H");
        for (int p = 0; p < HIL_N_OUT_PORTS; p++)
        {
            for (int e = 0; e < sizes[p] && n < (int)sizeof(line) - 12; e++)
            {
                n += snprintf(line + n, sizeof(line) - n, " p%d_%d", p + 1, e + 1);
            }
        }
        LinkAddLine(line);
        lastHeaderMs = millis();
    }
    int n = snprintf(line, sizeof(line), "D %.6f", (double)sample->t);
    for (int i = 0; i < HIL_N_OUT_TOTAL && n < (int)sizeof(line) - 16; i++)
    {
        n += snprintf(line + n, sizeof(line) - n, " %.6g", (double)sample->value[i]);
    }
    LinkAddLine(line);
}
#endif

static void SerialSample(const ScopeSample *sample, const int *sizes)
{
    unsigned long tMs = (unsigned long)(sample->t * 1000.0f);
    int idx = 0;
    for (int p = 0; p < HIL_N_OUT_PORTS; p++)
    {
        for (int e = 0; e < sizes[p]; e++)
        {
            Serial.printf(">p%d_%d:%lu:%.4f\n", p + 1, e + 1, tMs, sample->value[idx++]);
        }
    }
}

void StreamTask(void *pvParameters)
{
    (void)pvParameters;
    static const int sizes[HIL_N_OUT_PORTS > 0 ? HIL_N_OUT_PORTS : 1] = HIL_OUT_SIZES;
    ScopeSample sample;

    for (;;)
    {
        // Altijd minstens één tik slapen, ook als de queue vol staat: zo krijgt
        // de idle-taak van core 0 (task-watchdog) gegarandeerd rekentijd.
        vTaskDelay(pdMS_TO_TICKS(5));

#if HIL_LINK_WIFI
        bool linked = linkClient && linkClient.connected();
        if (!linked)
        {
            linkLen = 0;
        }
#else
        const bool linked = false;
#endif
        for (int i = 0; i < STREAM_QUEUE_LENGTH && ScopeQueue != NULL &&
                        xQueueReceive(ScopeQueue, &sample, 0) == pdTRUE; i++)
        {
            if (!linked)
            {
                SerialSample(&sample, sizes);
            }
#if HIL_LINK_WIFI
            else
            {
                LinkAddSample(&sample, sizes);
            }
#endif
        }
#if HIL_LINK_WIFI
        if (linked && millis() - linkFlushMs >= LINK_FLUSH_MS)
        {
            LinkFlush();
        }
        LinkService();
#endif
    }
}

///////////////////////////////////////////////////////////////////////////////

static void PrintStats(Print &out)
{
    portENTER_CRITICAL(&statsLock);
    uint32_t isr = isrCount, steps = stepCount, ovr = overrunCount, maxUs = maxStepUs;
    portEXIT_CRITICAL(&statsLock);

    out.printf("> %s: interrupts %lu, stappen %lu, overruns %lu, max stap %lu us (budget %.0f us), scope-samples verloren %lu\n",
               "HIL", (unsigned long)isr, (unsigned long)steps, (unsigned long)ovr,
               (unsigned long)maxUs, HIL_CLOCK_PERIOD_S * 1e6, (unsigned long)streamDropCount);
    out.printf("> laatste start: %s; vrije stack model %u, stream %u bytes; vrije heap %lu\n",
               ResetReasonText(),
               (unsigned)(hilState != HIL_STOPPED && handle_ModelTask ? uxTaskGetStackHighWaterMark(handle_ModelTask) : 0),
               (unsigned)(handle_StreamTask ? uxTaskGetStackHighWaterMark(handle_StreamTask) : 0),
               (unsigned long)ESP.getFreeHeap());
    if (linkIp[0] != '\0')
    {
        out.printf("> WiFi: %s, poort %d\n", linkIp, HIL_TCP_PORT);
    }
}

void setup()
{
    Serial.begin(115200);
    delay(200);
    Serial.println("> NodeMCU HIL runtime (Xcos)");
    Serial.printf("> laatste start: %s\n", ResetReasonText());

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

    cmdMutex = xSemaphoreCreateMutex();
    TickSemaphore = xSemaphoreCreateBinary();

#if HIL_LINK_WIFI == 1
    WiFi.mode(WIFI_STA);
    WiFi.setSleep(false);       // geen modem-sleep: minder vertraging en storing
    WiFi.begin(HIL_WIFI_SSID, HIL_WIFI_PASS);
    Serial.printf("> WiFi: verbinden met netwerk \"%s\" ...\n", HIL_WIFI_SSID);
#elif HIL_LINK_WIFI == 2
    WiFi.mode(WIFI_AP);
    WiFi.setSleep(false);
    WiFi.softAP(HIL_AP_SSID, HIL_AP_PASS);
    Serial.printf("> WiFi: hotspot \"%s\" (wachtwoord \"%s\")\n", HIL_AP_SSID, HIL_AP_PASS);
#endif
#if HIL_LINK_WIFI && HIL_CLOCK_SOURCE == 0 && (HIL_CLOCK_DI_BIT == 0 || HIL_CLOCK_DI_BIT == 1)
    Serial.println("> LET OP: WiFi aan en klok op DI-bit 0/1 (GPIO 36/39). Deze ingangen kunnen met WiFi");
    Serial.println(">         valse interrupts geven (ESP32-errata). Gebruik liever klokbron 1 (timer) of DI-bit 2..5.");
#endif

#if HIL_N_OUT_TOTAL > 0
    ScopeQueue = xQueueCreate(STREAM_QUEUE_LENGTH, sizeof(ScopeSample));
#endif
#if HIL_N_OUT_TOTAL > 0 || HIL_LINK_WIFI
    xTaskCreatePinnedToCore(StreamTask, "tsk_scope", STREAM_TASK_STACK, NULL,
                            STREAM_TASK_PRIORITY, &handle_StreamTask, STREAM_TASK_CORE);
#endif
    xTaskCreatePinnedToCore(ModelTask, "tsk_xcos", MODEL_TASK_STACK, NULL,
                            MODEL_TASK_PRIORITY, &handle_ModelTask, MODEL_TASK_CORE);

    StartClock();
}

///////////////////////////////////////////////////////////////////////////////
// Commando's van de seriële poort (regel voor regel)

static void PrintParam(int i, Print &out)
{
    out.printf("#param %s %.6g %.6g %.6g\n", nodemcu_param_name(i),
                  nodemcu_param_get(i), nodemcu_param_min(i), nodemcu_param_max(i));
}

static void HandleCommand(char *line, Print &out)
{
    char *cmd = strtok(line, " \t");
    if (cmd == NULL)
    {
        return;
    }
    if (strcmp(cmd, "s") == 0)
    {
        PrintStats(out);
    }
    else if (strcmp(cmd, "p") == 0)
    {
        streamEnabled = !streamEnabled;
        out.printf("> streamen %s\n", streamEnabled ? "aan" : "uit");
    }
    else if (strcmp(cmd, "q") == 0)
    {
        stopRequested = true;
    }
    else if (strcmp(cmd, "list") == 0)
    {
        for (int i = 0; i < nodemcu_param_count(); i++)
        {
            PrintParam(i, out);
        }
        out.println("#end");
    }
    else if (strcmp(cmd, "get") == 0 || strcmp(cmd, "set") == 0)
    {
        char *name = strtok(NULL, " \t");
        char *val  = strtok(NULL, " \t");
        if (name == NULL || (cmd[0] == 's' && val == NULL))
        {
            out.println("#error gebruik: get <naam> | set <naam> <waarde>");
            return;
        }
        double applied = 0.0;
        if (cmd[0] == 's')
        {
            if (nodemcu_param_set(name, atof(val), &applied) != 0)
            {
                out.printf("#error onbekende parameter %s\n", name);
                return;
            }
            snprintf(lastParamMsg, sizeof(lastParamMsg), "%s=%.4g", name, applied);
            lastParamMs = millis();
        }
        for (int i = 0; i < nodemcu_param_count(); i++)
        {
            if (strcmp(nodemcu_param_name(i), name) == 0)
            {
                PrintParam(i, out);
                return;
            }
        }
        out.printf("#error onbekende parameter %s\n", name);
    }
    else
    {
        out.printf("#error onbekend commando %s\n", cmd);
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
                else if (linkIp[0] != '\0' && (now / 2000) % 2 == 0)
                {
                    snprintf(l3, sizeof(l3), "%s", linkIp);     // IP-adres voor nodemcu_connect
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

///////////////////////////////////////////////////////////////////////////////
// Heartbeat-led: laat met een knipperpatroon zien of het model live draait.
// (Bewust niet de heartbeat-library: die gebruikt ts_printf met een eigen
// taak; hier is alles een paar regels in loop().)

#ifdef LED_PIN_ESP32_BOARD
static void UpdateHeartbeat(void)
{
    static bool     init = false;
    static uint32_t lastCheckMs = 0, lastIsr = 0;
    static bool     clockAlive = false;
    uint32_t now = millis();

    if (!init)
    {
        pinMode(LED_PIN_ESP32_BOARD, OUTPUT);
        init = true;
    }

    // komen er klokpulsen binnen? (elke 500 ms bekijken)
    if (now - lastCheckMs >= 500)
    {
        portENTER_CRITICAL(&statsLock);
        uint32_t isr = isrCount;
        portEXIT_CRITICAL(&statsLock);
        clockAlive = (isr != lastIsr);
        lastIsr = isr;
        lastCheckMs = now;
    }

    bool on;
    switch (hilState)
    {
        case HIL_RUNNING:
            on = clockAlive ? ((now / 500) % 2 == 0)      // 1 Hz: live
                            : ((now / 100) % 2 == 0);     // 5 Hz: geen klok
            break;
        case HIL_STOPPED:
            on = (now % 2000) < 100;                      // kort flitsje
            break;
        default:
            on = true;                                    // opstarten
            break;
    }
    digitalWrite(LED_PIN_ESP32_BOARD, on ? HIGH : LOW);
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
                xSemaphoreTake(cmdMutex, portMAX_DELAY);
                HandleCommand(cmdBuf, Serial);
                xSemaphoreGive(cmdMutex);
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
#ifdef LED_PIN_ESP32_BOARD
    UpdateHeartbeat();
#endif
    delay(20);
}
