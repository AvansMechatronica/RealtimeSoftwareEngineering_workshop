/*
 * application_tasks.cpp
 *
 * System test 030: adjustable control loop
 *
 * Created: 16-11-2022 19:36:36
 *  Authors: 	Roel Smeets & Gerard Harkema
 *  Revision: V2.0
 *  Modified: 01-12-2026 (StartApplicationTasks() ported from main.c, Arduino DUE / Atmel Studio)
 */ 

///////////////////////////////////////////////////////////////////////////////
// system includes

#include <Arduino.h>
#include <string.h>

///////////////////////////////////////////////////////////////////////////////
// application includes

#include "application_tasks.h"
#include "control_task.h"
#include "position_controller.h"
#include "hardware_config.h"
#include "motor_control.h"		// BIT_ESCON_POWERON
#include "ts_printf.h"

///////////////////////////////////////////////////////////////////////////////
// application tasks handler declarations

static TaskHandle_t controlTaskHandle			= NULL;
static TaskHandle_t parameterControlTaskHandle	= NULL;

///////////////////////////////////////////////////////////////////////////////
// queue declarations

QueueHandle_t handle_ControlParameterQueue	= NULL;

///////////////////////////////////////////////////////////////////////////////
// hardware handle shared by all application tasks

HardwareConfig *hardwareConfig = NULL;


///////////////////////////////////////////////////////////////////////////////
// void StartApplicationTasks(void)

void StartApplicationTasks(void)
{
	BaseType_t result = pdFAIL;
	uint8_t queueSize = 1;

	hardwareConfig = ConfigureHardware();
	if (hardwareConfig == NULL)
	{
		ts_printf("Failed to configure hardware.\n");
		while(1);
	}

	// switch on the ESCON power supply (output 1), as in examples/ControlLoop_LastRegeling_AdjustableBW
	hardwareConfig->dio.SetBit(BIT_ESCON_POWERON);

	handle_ControlParameterQueue = xQueueCreate(queueSize, sizeof(CONTROL_STRUCT_T));
	if (handle_ControlParameterQueue == NULL)
	{
		ts_printf("Failed to create control parameter queue.\n");
	}

	// stack sizes are larger than configMINIMAL_STACK_SIZE on the DUE:
	// ts_printf with floats needs more stack on the ESP32

	result = xTaskCreate(ParameterControlTask, "tsk_ParamCtrl", 4 * (configMINIMAL_STACK_SIZE), hardwareConfig, 0, &parameterControlTaskHandle);
	if (result != pdPASS)
	{
		ts_printf("Failed to start ParameterControlTask.\n");
	}

	result = xTaskCreate(PositionControlTask, "tsk_PosControl", 4 * (configMINIMAL_STACK_SIZE), hardwareConfig, 0, &controlTaskHandle);
	if (result != pdPASS)
	{
		ts_printf("Failed to start PositionControlTask.\n");
	}
}
