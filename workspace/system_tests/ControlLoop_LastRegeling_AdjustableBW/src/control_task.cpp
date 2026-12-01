/*
 * control_task.cpp
 *
 * Created: 10-9-2023 09:48:15
 *  Author: rasmsmee
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from ControlTask.c)
 */ 

///////////////////////////////////////////////////////////////////////////////
// system includes

#include <Arduino.h>
#include <string.h>

///////////////////////////////////////////////////////////////////////////////
// application includes

#include "ts_printf.h"
#include "bits.h"
#include "hardware_config.h"
#include "application_tasks.h"

///////////////////////////////////////////////////////////////////////////////
// HAL includes for RTSW board


///////////////////////////////////////////////////////////////////////////////
// position controller & application includes

#include "position_controller_load.h"
#include "motor_control.h"
#include "quadrature_counters.h"
#include "button_handler_task.h"
#include "control_task.h"


///////////////////////////////////////////////////////////////////////////////
// file globals

static SemaphoreHandle_t TimerInterruptSemaphore = NULL;


///////////////////////////////////////////////////////////////////////////////
// #defines

#define CLOCK_INTERVAL_US	1000	// 1 kHz control loop tick, must match Ts of the controller


///////////////////////////////////////////////////////////////////////////////
// file globals (timer)

static hw_timer_t *clockTimer = NULL;


///////////////////////////////////////////////////////////////////////////////
// void ClockInterruptHandler(void)
//
// invoked on every clock tick (1 ms) of the hardware timer.
// On the Arduino DUE this was an external 1 kHz clock on PIN_30; on the ESP32
// a hardware timer is used, as in examples/ControlLoop_LastRegeling_AdjustableBW.

void IRAM_ATTR ClockInterruptHandler(void)
{
	if (TimerInterruptSemaphore != NULL)
	{
		BaseType_t higherPriorityTaskWoken = pdFALSE;

		xSemaphoreGiveFromISR(TimerInterruptSemaphore, &higherPriorityTaskWoken);
		if (higherPriorityTaskWoken == pdTRUE)
		{
			portYIELD_FROM_ISR();
		}
	}
}


///////////////////////////////////////////////////////////////////////////////
// bool StartClockTimer(uint32_t intervalUs)
//
// starts a hardware timer that calls ClockInterruptHandler every intervalUs

bool StartClockTimer(uint32_t intervalUs)
{
	// 1 MHz timer clock so each alarm tick is one microsecond.
	clockTimer = timerBegin(1000000);
	if (clockTimer == NULL)
	{
		return false;
	}

	timerAttachInterrupt(clockTimer, &ClockInterruptHandler);
	timerAlarm(clockTimer, intervalUs, true, 0);

	return true;
}


///////////////////////////////////////////////////////////////////////////////
// void ControlTask(void *pvParameters)

void ControlTask(void *pvParameters)
{

	EventBits_t uxBits = 0;
	BaseType_t waitForAllbits = pdTRUE;
	BaseType_t clearAllbits	  = pdFALSE;
	TickType_t ticksToWait	  = portMAX_DELAY;
	
	double wblFactor = 0.0;
	
	ts_printf("> starting ControlTask (load)\n");

	motor_DisableESCONController();

	// setup 1 ms timer tick handler (hardware timer instead of external clock):

	TimerInterruptSemaphore = xSemaphoreCreateBinary();
	if ((TimerInterruptSemaphore == NULL) || (StartClockTimer(CLOCK_INTERVAL_US) == false))
	{
		ts_printf("*** failed to start 1 kHz clock timer ***\n");
		vTaskDelete(NULL);
	}

	ts_printf("> ControlTask waiting for helper tasks...\n");

	// wait for ButtonHandlerTask and ParameterSettingTask to get up and running:
	uxBits = xEventGroupWaitBits(handle_ThreadEventGroup, BIT_1 | BIT_0,
								 clearAllbits, waitForAllbits, ticksToWait);	

	ts_printf("> helper tasks running, ControlTask started, event group = 0x%04x\n", uxBits);
	
	QCEncodersSetup();
	
	motor_EnableESCONController(); 
	motor_GotoHomePosition(MOVE_LEFT); 

	QCEncodersClearCount();
	QCEncodersShowCount("> Initial home");

	ts_printf("> ready\n");
	ts_printf("> press button SW1 to start (watch your fingers...)\n");
	
	ticksToWait = portMAX_DELAY;
	xSemaphoreTake(handle_RestartSemaphore, ticksToWait);	// wait for SW1 first button press
	
	while (true)
	{
		motor_GotoHomePosition(MOVE_LEFT);

		QCEncodersClearCount();
		QCEncodersShowCount("> HOME");
		
		// always leave parameter value in queue! So use xQueuePeek
		ticksToWait = 0;
		xQueuePeek(handle_ParameterQueue, &wblFactor, ticksToWait);
		ts_printf("> running with wblFactor: %.3f\n", wblFactor);
		
		posctrlLoad_InitParameters(wblFactor);
		ControlLoop();	// this loop exits by pressing button SW1
	}
	
	/* Should never go here */
	vTaskDelete(NULL);
}


///////////////////////////////////////////////////////////////////////////////
//  void ControlLoop(void)

void ControlLoop(void)
{
	ts_printf("> enter Control Loop (load)\n");

	BaseType_t restart = pdFALSE;
	BaseType_t ticksToWait = 0;
	bool continueControlLoop = true;
	
	while (continueControlLoop)
	{
		// wait for periodic 1 ms timer tick to unblock this thread and
		// run the motion controller:
		xSemaphoreTake(TimerInterruptSemaphore, portMAX_DELAY);
		posctrlLoad_RunController();
		
		// check restart semaphore here, invoked by button press
		restart = xSemaphoreTake(handle_RestartSemaphore, ticksToWait);
		if (restart == pdTRUE)
		{
			continueControlLoop = false;
		}

		vTaskDelay(0);
	}

	ts_printf("> exit Control Loop (load)\n");
}
