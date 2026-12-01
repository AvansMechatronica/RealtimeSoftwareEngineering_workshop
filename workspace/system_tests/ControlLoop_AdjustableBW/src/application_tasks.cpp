/*
 * application_tasks.cpp
 *
 * Created: 27-11-2023 14:57:44
 *  Authors: 	Roel Smeets & Gerard Harkema
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from ApplicationTasks.c)
 */ 

///////////////////////////////////////////////////////////////////////////////
// system includes

#include <Arduino.h>
#include <string.h>

///////////////////////////////////////////////////////////////////////////////
// application includes

#include "application_tasks.h"
#include "button_handler_task.h"
#include "control_task.h"
#include "parameter_setting_task.h"
#include "hardware_config.h"
#include "motor_control.h"		// BIT_ESCON_POWERON
#include "ts_printf.h"


///////////////////////////////////////////////////////////////////////////////
// application tasks handler declarations

static TaskHandle_t controlTaskHandle			= NULL;
static TaskHandle_t buttonHandlerTaskHandle		= NULL;
static TaskHandle_t parameterSettingTaskHandle	= NULL;


///////////////////////////////////////////////////////////////////////////////
// global handles & objects

EventGroupHandle_t	handle_ThreadEventGroup = NULL;
SemaphoreHandle_t	handle_RestartSemaphore = NULL;
QueueHandle_t		handle_ParameterQueue	= NULL;

///////////////////////////////////////////////////////////////////////////////
// hardware handle shared by all application tasks

HardwareConfig *hardwareConfig = NULL;


///////////////////////////////////////////////////////////////////////////////
// void StartApplicationTasks(void)

void StartApplicationTasks(void)
{
	BaseType_t result = pdFAIL;
	UBaseType_t parameterQueueSize = 1;

	// queue for bandwidth parameter passing
	handle_ParameterQueue = xQueueCreate(parameterQueueSize, sizeof(double));
	if (handle_ParameterQueue == NULL)
	{
		ts_printf("Failed to create parameter queue.\n");
	}

	// restart button semaphore
	handle_RestartSemaphore = xSemaphoreCreateBinary();
	if (handle_RestartSemaphore == NULL)
	{
		ts_printf("Failed to create restart semaphore.\n");
	}

	// event group to wait for parameter setting task & button handler task before
	// running the control task on startup
	handle_ThreadEventGroup = xEventGroupCreate();
	if (handle_ThreadEventGroup == NULL)
	{
		ts_printf("Failed to create event group.\n");
	}

	hardwareConfig = ConfigureHardware();
	if (hardwareConfig == NULL)
	{
		ts_printf("Failed to configure hardware.\n");
		while(1);
	}

	// switch on the ESCON power supply (output 1), as in examples/ControlLoop_LastRegeling_AdjustableBW
	hardwareConfig->dio.SetBit(BIT_ESCON_POWERON);

	// stack sizes are larger than configMINIMAL_STACK_SIZE on the DUE:
	// ts_printf with floats needs more stack on the ESP32

	result = xTaskCreate(ControlTask, "tsk_Control", 4 * (configMINIMAL_STACK_SIZE), hardwareConfig, 0, &controlTaskHandle);
	if (result != pdPASS)
	{
		ts_printf("Failed to start ControlTask.\n");
	}

	result = xTaskCreate(ButtonHandlerTask, "tsk_Button", 4 * (configMINIMAL_STACK_SIZE), hardwareConfig, 0, &buttonHandlerTaskHandle);
	if (result != pdPASS)
	{
		ts_printf("Failed to start ButtonHandlerTask.\n");
	}

	result = xTaskCreate(ParameterSettingTask, "tsk_ParamHandler", 4 * (configMINIMAL_STACK_SIZE), hardwareConfig, 0, &parameterSettingTaskHandle);
	if (result != pdPASS)
	{
		ts_printf("Failed to start ParameterSettingTask.\n");
	}
}
