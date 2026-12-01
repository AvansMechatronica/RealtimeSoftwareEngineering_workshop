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
#include "control_task.h"

///////////////////////////////////////////////////////////////////////////////
// motor & position controller includes

#include "motor_control.h"
#include "position_controller.h"

///////////////////////////////////////////////////////////////////////////////
// function prototypes

static uint8_t GetButtonValue(void);

///////////////////////////////////////////////////////////////////////////////
// externals

extern QueueHandle_t handle_ControlParameterQueue;

///////////////////////////////////////////////////////////////////////////////
// semaphore to signal interrupt task

static SemaphoreHandle_t InterruptSemaphore = NULL;

///////////////////////////////////////////////////////////////////////////////
// 1 kHz clock

#define CLOCK_INTERVAL_US	1000	// 1 ms

static hw_timer_t *clockTimer = NULL;


///////////////////////////////////////////////////////////////////////////////
// void ClockInterruptHandler(void)
//
// invoked on every clock tick (1 ms) of the hardware timer.
// On the Arduino DUE this was an external 1 kHz clock on PIN_30; on the ESP32
// a hardware timer is used, as in examples/ControlLoop_LastRegeling_AdjustableBW.

volatile uint32_t g_InterruptCount = 0;

void IRAM_ATTR ClockInterruptHandler(void)
{
	if (InterruptSemaphore != NULL)
	{
		BaseType_t higherPriorityTaskWoken = pdFALSE;

		g_InterruptCount = g_InterruptCount + 1;
		xSemaphoreGiveFromISR(InterruptSemaphore, &higherPriorityTaskWoken);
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
// uint8_t GetButtonValue(void)
//
// The old RTSW board had 4 switches (GetButtonValue() returned a bit mask).
// The NodeMCU32 board has 3 buttons; they are returned as a bit mask:
// button 0 = 1, button 1 = 2, button 2 = 4.

static uint8_t GetButtonValue(void)
{
	uint8_t value = 0;

	for (uint8_t buttonNr = 0; buttonNr < N_BUTTONS; buttonNr++)
	{
		if (hardwareConfig->buttons.IsPressed(buttonNr))
		{
			value |= (1 << buttonNr);
		}
	}
	return value;
}

///////////////////////////////////////////////////////////////////////////////
//  void PositionControlTask(void)

 void PositionControlTask(void *pvParameters)
 {
	CONTROL_STRUCT_T controlData;
	uint32_t   itemsInQueue = 0;
	TickType_t ticksToWait  = 0;
	
	uint8_t	 qcDefaultMode = 0;
	uint8_t  qcChannel	   = 0;
	mode_register_t qcModeRegister = QC_MODE_REGISTER_0;

	float dacOutputVoltage = 0.0;
	uint8_t dacChannel = 0;

	uint32_t loopcount = 0;
		
		
	ts_printf("> ControlTask started\n");
	
	memset(&controlData, 0, sizeof(CONTROL_STRUCT_T));

	motor_DisableESCONController();
	
	dacOutputVoltage = 0.0;
	for (dacChannel = 0; dacChannel < N_DAC_CHANNELS; dacChannel++)
	{
		hardwareConfig->dac.SetOutputVoltage(dacChannel, dacOutputVoltage);
	}
	
	//qcdefaultMode = MODE_QC_2 | MODE_FREERUNNING | INDEX_RESETCNTR | INDEX_ASYNC | FILTERCLOCK_DIV_2;
	qcDefaultMode   = MODE_QC_1 | MODE_FREERUNNING | INDEX_RESETCNTR | INDEX_ASYNC | FILTERCLOCK_DIV_2;
		
	for (qcChannel = 0; qcChannel <= QC_MAX_CHANNEL; qcChannel++)
	{
		hardwareConfig->qc.WriteModeRegister(qcChannel, qcModeRegister, qcDefaultMode);
		hardwareConfig->qc.EnableCounter(qcChannel);
	}
		
	ctrl_InitializeConstants();
	  	
 	InterruptSemaphore = xSemaphoreCreateBinary();
	if ((InterruptSemaphore == NULL) || (StartClockTimer(CLOCK_INTERVAL_US) == false))
	{
		ts_printf("*** failed to start 1 kHz clock timer ***\n");
		vTaskDelete(NULL);
	}

	motor_EnableESCONController();
		 
	while (true)
	{
		// waits for periodic 1 ms interrupt timer tick to unblock this thread
		
		xSemaphoreTake(InterruptSemaphore, portMAX_DELAY);
		loopcount++;
		if ((loopcount % 1000) == 0)
		{
			ts_printf(".");
		}
		
		// see if we have any parameter changes to process from the user:
		
		itemsInQueue = uxQueueMessagesWaiting(handle_ControlParameterQueue);
		if (itemsInQueue != 0)
		{
			xQueueReceive(handle_ControlParameterQueue, &controlData, ticksToWait);
			ts_printf("> ADC0/1 = %4d, %4d. Button = %2d (seq = %ld)\n", 
							controlData.adcData[0], controlData.adcData[1], 
							controlData.buttonCode,
							controlData.sequenceNumber);
			// do something nice with the ADC values ;-) fmap perhaps?
		}
		
		ctrl_ExecuteController();

	 }


	/* Should never go here */
	vTaskDelete(NULL); 
 }
 
///////////////////////////////////////////////////////////////////////////////
// void ParameterControlTask(void *pvParameters)

void ParameterControlTask(void *pvParameters)
{
	CONTROL_STRUCT_T currentControlValue;
	CONTROL_STRUCT_T previousControlValue;
	uint8_t  buttonValue = 0;
	int32_t  threshold   = 5;
	uint32_t queueFreeSpace = 0;
		
	ts_printf("> ParameterControlTask started\n");

	memset(&currentControlValue,  0, sizeof(CONTROL_STRUCT_T));
	memset(&previousControlValue, 0, sizeof(CONTROL_STRUCT_T));
	
	while (true)
	{
		currentControlValue.adcData[0] = hardwareConfig->adc.ReadRaw(0);
		currentControlValue.adcData[1] = hardwareConfig->adc.ReadRaw(1);
		
		if ( abs((int32_t)currentControlValue.adcData[0] - (int32_t)previousControlValue.adcData[0]) > threshold ||
		     abs((int32_t)currentControlValue.adcData[1] - (int32_t)previousControlValue.adcData[1]) > threshold
		   )
		{
			queueFreeSpace = uxQueueSpacesAvailable(handle_ControlParameterQueue);
			if (queueFreeSpace == 0)
			{
				ts_printf("> *** control parameter queue full !!! ***\n");
			}
		
			buttonValue = GetButtonValue();
			
			currentControlValue.buttonCode = buttonValue;
			currentControlValue.sequenceNumber++;
			xQueueSend(handle_ControlParameterQueue, &currentControlValue, portMAX_DELAY);
			previousControlValue = currentControlValue;	// copies entire struct!
		}

		vTaskDelay(pdMS_TO_TICKS(10));
	}
	
	/* Should never go here */
	vTaskDelete(NULL);
}
