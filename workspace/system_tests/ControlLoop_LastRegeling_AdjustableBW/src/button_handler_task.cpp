/*
 * button_handler_task.cpp
 *
 * Created: 23-11-2023 13:11:18
 *  Author: rasmsmee
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from ButtonHandlerTask.c)
 */ 

///////////////////////////////////////////////////////////////////////////////
// system includes

#include <Arduino.h>
#include <string.h>

///////////////////////////////////////////////////////////////////////////////
// FreeRTOS includes

#include "ts_printf.h"
#include "bits.h"
#include "hardware_config.h"
#include "application_tasks.h"


///////////////////////////////////////////////////////////////////////////////
// other includes

#include "button_handler_task.h"
#include "application_tasks.h"


///////////////////////////////////////////////////////////////////////////////
// void ButtonHandlerTask(void *pvParameters)

void ButtonHandlerTask(void *pvParameters)
{
	uint8_t buttonNumber = 0;	// 0 == SW1
	
	ts_printf("> starting ButtonHandlerTask\n");

	// signal to control thread that ButtonHandlerTask is up and running:
	xEventGroupSetBits( handle_ThreadEventGroup, BIT_0 );
	
	while(true)
	{
		if (hardwareConfig->buttons.IsPressed(buttonNumber))
		{
			// wait until button released:
			while (hardwareConfig->buttons.IsPressed(buttonNumber))
			{
				vTaskDelay(1);
			}
			ts_printf("> restart button SW%d pressed!\n", buttonNumber + 1);
			xSemaphoreGive(handle_RestartSemaphore);
		}
		vTaskDelay(pdMS_TO_TICKS(10));
	}
}
