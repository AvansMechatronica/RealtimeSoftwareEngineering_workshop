/*
 * main.cpp
 *
 * Test of pwm_lib: PWM control of actuators on the digital outputs (J9).
 *
 *   DO bit 0, 1, 2   L298N module: ENA, IN1, IN2
 *   DO bit 3, 4      IBT-4 module: IN1, IN2
 *   DO bit 5         lamp, or motor in one direction, via a MOSFET module
 *
 * With USE_IBT2 set to 1, bit 3, 4 and 5 drive an IBT-2 (BTS7960) module
 * instead of the IBT-4 and the lamp:
 *
 *   DO bit 3, 4, 5   IBT-2 module: RPWM, LPWM, R_EN and L_EN together
 *
 * Without any module connected you can follow the test on the six output LEDs
 * of the shield. Everything is off after start-up. Commands in the serial
 * monitor (115200 baud):
 *
 *   lamp <0..100>      intensity in %
 *   l298 <-100..100>   speed in %, the sign is the direction
 *   ibt4 <-100..100>   speed in %, the sign is the direction (IBT-2 with USE_IBT2)
 *   demo               lamp fades, both motors run forward and reverse
 *   stop               everything off
 *
 * Revision: V2.1
 * Modified: 20-12-2026
 */ 

///////////////////////////////////////////////////////////////////////////////
// system includes

#include <Arduino.h>
#include <stdlib.h>
#include <math.h>

///////////////////////////////////////////////////////////////////////////////
// application includes
#include "command_console.h"
#include "heartbeat.h"
#include "ts_printf.h"
#include "system_info.h"

///////////////////////////////////////////////////////////////////////////////
// HAL includes for RTSW board
#include "dio_lib.h"
#include "pwm_lib.h"

///////////////////////////////////////////////////////////////////////////////
// Configuration

#define BIT_L298_ENA	0
#define BIT_L298_IN1	1
#define BIT_L298_IN2	2
#define BIT_IBT4_IN1	3
#define BIT_IBT4_IN2	4
#define BIT_LAMP		5
#define BIT_IBT2_EN		5	// R_EN and L_EN, only with USE_IBT2
#define USE_IBT2		0	// 1: IBT-2 on bit 3, 4, 5 instead of IBT-4 and lamp

#define PWM_FREQUENCY	1000	// [Hz]
#define MAX_DUTY		1.0f	// lower this if the supply voltage is higher than the motor voltage

#define UPDATE_TIME_MS	20
#define MAX_STEP		0.02f	// per update: 0 to 100% in 1 second
#define DEMO_PERIOD_S	8.0f

///////////////////////////////////////////////////////////////////////////////
// Set points, written by the console commands and read by ActuatorTask

static volatile float lampTarget = 0.0f;	// 0 .. 1
static volatile float l298Target = 0.0f;	// -1 .. +1
static volatile float ibt4Target = 0.0f;	// -1 .. +1
static volatile bool demoActive = false;
static volatile bool stopRequested = false;

///////////////////////////////////////////////////////////////////////////////
// Ramp
//
// Moves value towards target with at most MAX_STEP. A motor that reverses at
// full speed draws a very large current; the ramp prevents that.

static float Ramp(float value, float target)
{
	return value + constrain(target - value, -MAX_STEP, MAX_STEP);
}

///////////////////////////////////////////////////////////////////////////////
// ActuatorTask
//
// The only task that uses the PWM objects.

void ActuatorTask(void *pvParameters)
{
	(void)pvParameters;
	dio_device dio;
	pwm_output lamp;
	h_bridge l298;
	h_bridge ibt4;
	float lampValue = 0.0f;
	float l298Value = 0.0f;
	float ibt4Value = 0.0f;
	float demoTime = 0.0f;

	dio.Init();
	dio.SetOutput(0);
	bool ok = l298.InitEnInIn(BIT_L298_ENA, BIT_L298_IN1, BIT_L298_IN2, PWM_FREQUENCY, MAX_DUTY);
#if USE_IBT2
	ok = ibt4.InitInInEn(BIT_IBT4_IN1, BIT_IBT4_IN2, BIT_IBT2_EN, PWM_FREQUENCY, MAX_DUTY) && ok;
#else
	ok = lamp.Init(BIT_LAMP, PWM_FREQUENCY) && ok;
	ok = ibt4.InitInIn(BIT_IBT4_IN1, BIT_IBT4_IN2, PWM_FREQUENCY, MAX_DUTY) && ok;
#endif
	ts_printf("> ActuatorTask started, PWM init %s\n", ok ? "ok" : "FAILED");

	while (true)
	{
		if (demoActive)
		{
			float phase = 2.0f * PI * demoTime / DEMO_PERIOD_S;
			lampTarget = 0.5f - 0.5f * cosf(phase);
			l298Target = sinf(phase);
			ibt4Target = -sinf(phase);
			demoTime = fmodf(demoTime + UPDATE_TIME_MS / 1000.0f, DEMO_PERIOD_S);
		}
		else
		{
			demoTime = 0.0f;
		}

		lampValue = Ramp(lampValue, lampTarget);
		l298Value = Ramp(l298Value, l298Target);
		ibt4Value = Ramp(ibt4Value, ibt4Target);

		if (stopRequested)
		{
			// no ramp: everything off at once
			stopRequested = false;
			demoActive = false;
			lampTarget = 0.0f;
			l298Target = 0.0f;
			ibt4Target = 0.0f;
			lampValue = l298Value = ibt4Value = 0.0f;
		}

		lamp.SetDuty(lampValue);
		l298.SetSpeed(l298Value);
		ibt4.SetSpeed(ibt4Value);

		vTaskDelay(pdMS_TO_TICKS(UPDATE_TIME_MS));
	}
}

///////////////////////////////////////////////////////////////////////////////
// Console commands

// reads a percentage and writes it as a fraction to target
static void SetTarget(const char *name, const char *args, float minimum, volatile float *target)
{
	char *end = NULL;
	float percentage = strtof(args, &end);

	if (end == args || !(percentage >= minimum && percentage <= 100.0f))
	{
		ts_printf("Usage: %s <%d..100>\n", name, (int)minimum);
		return;
	}
	demoActive = false;
	*target = percentage / 100.0f;
	ts_printf("%s: %d%%\n", name, (int)lroundf(percentage));
}

static void HandleLamp(const char *args)
{
	SetTarget("lamp", args, 0.0f, &lampTarget);
}

static void HandleL298(const char *args)
{
	SetTarget("l298", args, -100.0f, &l298Target);
}

static void HandleIbt4(const char *args)
{
	SetTarget("ibt4", args, -100.0f, &ibt4Target);
}

static void HandleDemo(const char *args)
{
	(void)args;
	demoActive = true;
	ts_printf("demo started, 'stop' to end\n");
}

static void HandleStop(const char *args)
{
	(void)args;
	stopRequested = true;
	ts_printf("stopped\n");
}

///////////////////////////////////////////////////////////////////////////////
// setup

void setup (void)
{
	Serial.begin(115200);
	delay(1000);
	Serial.println("System initializing");
	StartTsPrintfTask(NULL);

	StartHeartbeatTask(LED_PIN_ESP32_BOARD);
	RegisterSystemInfoCommands();

	command_console::RegisterCommand("lamp", &HandleLamp, "Lamp intensity 0..100 %");
	command_console::RegisterCommand("l298", &HandleL298, "L298N motor speed -100..100 %");
	command_console::RegisterCommand("ibt4", &HandleIbt4, "IBT-4 motor speed -100..100 %");
	command_console::RegisterCommand("demo", &HandleDemo, "Fade the lamp, run both motors forward and reverse");
	command_console::RegisterCommand("stop", &HandleStop, "Everything off");

	if (xTaskCreate(ActuatorTask, "tsk_Actuator", 4096, NULL, 2, NULL) != pdPASS)
	{
		ts_printf("Unable to start ActuatorTask\n");
	}

	StartCommandConsoleTask(NULL);
}

void loop(void)
{
	// Application work is performed by FreeRTOS tasks.
	delay(500);
}
