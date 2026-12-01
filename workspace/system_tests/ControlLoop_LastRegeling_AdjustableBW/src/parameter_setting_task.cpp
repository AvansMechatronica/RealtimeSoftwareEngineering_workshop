/*
 * parameter_setting_task.cpp
 *
 * Created: 23-11-2023 13:20:17
 *  Author: rasmsmee
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from ParameterSettingTask.c)
 */ 

///////////////////////////////////////////////////////////////////////////////
// system includes

#include <Arduino.h>
#include <string.h>
#include <math.h>
#include <stdbool.h>

///////////////////////////////////////////////////////////////////////////////
// library & HAL includes

#include "ts_printf.h"
#include "bits.h"
#include "hardware_config.h"
#include "application_tasks.h"
#include "fmap.h"

///////////////////////////////////////////////////////////////////////////////
// application includes

#include "application_tasks.h"
#include "parameter_setting_task.h"

///////////////////////////////////////////////////////////////////////////////
// void ParameterSettingTask(void *pvParameters)

void ParameterSettingTask(void *pvParameters)
{
	uint32_t adcData = 0;
	uint8_t  adcChannel = 0;
	uint8_t  buttonNumber = 2;	// SW4 on the old board, button 2 on the NodeMCU32 board
	
	double   currentWblFactor  = -1.0;	// start with invalid value
	double   previousWblFactor =  0.0;
	
	ts_printf("> starting ParameterSettingTask\n");

		
	while(true)
	{
		adcData = hardwareConfig->adc.ReadRaw(adcChannel);
		currentWblFactor = fmap(adcData, ADC_MIN_VALUE, ADC_MAX_VALUE, WBLFACTOR_MIN, WBLFACTOR_MAX);
		if ( fabs(currentWblFactor - previousWblFactor) > WBLTHRESHOLD )
		{
			xQueueOverwrite(handle_ParameterQueue, &currentWblFactor);
			ts_printf("> wblFactor set to %.3f\n", currentWblFactor);
			previousWblFactor = currentWblFactor;
		}
		
		// pressing button 2 (SW4 on the old board) shows the current value of the WblFactor, 
		// it does not update the queue.
		// Show PREVIOUS value (previousWblFactor), as it might be not updated (yet)!!
		
		if (hardwareConfig->buttons.IsPressed(buttonNumber))
		{
			ts_printf("> current wblFactor = %.3f\n", previousWblFactor); 
			// wait until button released:
			while (hardwareConfig->buttons.IsPressed(buttonNumber))
			{
				vTaskDelay(1);
			}
		}

		// after first pass: let control thread know that valid 
		// data is available for use:
		xEventGroupSetBits( handle_ThreadEventGroup, BIT_1 ); 
	
		vTaskDelay(pdMS_TO_TICKS(10));
	}
}
