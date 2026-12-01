/*
 * application_tasks.cpp
 *
 * System test 001: limit switches (status inputs) and DAC outputs
 *
 * Created: 16-11-2022 19:36:36
 *  Authors: 	Roel Smeets & Gerard Harkema
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from main.c, Arduino DUE / Atmel Studio)
 */

///////////////////////////////////////////////////////////////////////////////
// system includes

#include <Arduino.h>
#include <string.h>

///////////////////////////////////////////////////////////////////////////////
// application includes

#include "application_tasks.h"
#include "hardware_config.h"
#include "ts_printf.h"

///////////////////////////////////////////////////////////////////////////////
// test selection
//
// On the old platform the test was selected by uncommenting one line in
// ApplicationTask(). Here the test is selected with ACTIVE_TEST:
//
//   1 = test_01_StatusInputTest              print status inputs (limit switches)
//   2 = test_02_DACTest_Serial               sawtooth on each DAC channel in turn
//   3 = test_03_DACTest_Parallel             sawtooth on all DAC channels
//   4 = test_04_DACTest_SetOutputVoltage     select output voltage with buttons
//   5 = test_05_DACTest_ToggleOutputVoltage  +2 V / 0 V / -2 V / 0 V

#ifndef ACTIVE_TEST
#define ACTIVE_TEST		5
#endif

///////////////////////////////////////////////////////////////////////////////
// #defines

#define BIT_LIMIT_LEFT		1	// bit positions in status input port
#define BIT_LIMIT_RIGHT		2
#define BIT_ATOM_ERROR		3
#define BIT_ESCON_OVERLOAD	4

///////////////////////////////////////////////////////////////////////////////
// application tasks handler declarations

static TaskHandle_t applicationTaskHandle = NULL;

///////////////////////////////////////////////////////////////////////////////
// hardware handle shared by all application tasks

HardwareConfig *hardwareConfig = NULL;

///////////////////////////////////////////////////////////////////////////////
// function prototypes

static void DisplayStatus(void);
static uint8_t GetButtonValue(void);

void test_01_StatusInputTest(void);
void test_02_DACTest_Serial(void);
void test_03_DACTest_Parallel(void);
void test_04_DACTest_SetOutputVoltage(void);
void test_05_DACTest_ToggleOutputVoltage(void);


///////////////////////////////////////////////////////////////////////////////
// void StartApplicationTasks(void)

void StartApplicationTasks(void)
{
	BaseType_t result = pdFAIL;

	hardwareConfig = ConfigureHardware();
	if (hardwareConfig == NULL)
	{
		ts_printf("Failed to configure hardware.\n");
		while(1);
	}

	result = xTaskCreate(ApplicationTask, "tsk_Application", 4 * (configMINIMAL_STACK_SIZE), hardwareConfig, 0, &applicationTaskHandle);
	if (result != pdPASS)
	{
		ts_printf("Failed to start ApplicationTask.\n");
	}
}


///////////////////////////////////////////////////////////////////////////////
// uint8_t GetButtonValue(void)
//
// The old RTSW board had 4 switches (switch_GetValue() returned 0, 1, 2, 4 or 8).
// The NodeMCU32 board has 3 buttons; they are returned as a bit mask:
// button 0 = 1, button 1 = 2, button 2 = 4. Value 8 no longer exists.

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
// void DisplayStatus(void)
//
// The old board also showed the inputs on its 8 LEDs (led_DisplayValue());
// that LED bar no longer exists, values are printed on the console only.

static void DisplayStatus(void)
{
	uint8_t portInValue = 0;
	uint8_t bitVal = 0;

	portInValue = hardwareConfig->dio.GetInput();

	ts_printf("digital input = 0x%02x\n", portInValue);

	bitVal = ((portInValue & (1 << BIT_LIMIT_LEFT)) == 0) ? 0 : 1;
	ts_printf("Limit Left:     %d\n", bitVal);

	bitVal = ((portInValue & (1 << BIT_LIMIT_RIGHT)) == 0) ? 0 : 1;
	ts_printf("Limit Right:    %d\n", bitVal);

	bitVal = ((portInValue & (1 << BIT_ATOM_ERROR)) == 0) ? 0 : 1;
	ts_printf("Atom Error:     %d\n", bitVal);

	bitVal = ((portInValue & (1 << BIT_ESCON_OVERLOAD)) == 0) ? 0 : 1;
	ts_printf("ESCON Overload: %d\n", bitVal);

	ts_printf("\n");
}


///////////////////////////////////////////////////////////////////////////////
// void test_01_StatusInputTest(void)

void test_01_StatusInputTest(void)
{
	ts_printf("> test_01_StatusInputTest started\n");

	while (true)
	{
		DisplayStatus();
		vTaskDelay(pdMS_TO_TICKS(500));
	}
}


///////////////////////////////////////////////////////////////////////////////
// void test_02_DACTest_Serial(void)
//
// sawtooth (0 .. DAC_MAX_VALUE) on each DAC channel, one channel after the other

void test_02_DACTest_Serial(void)
{
	uint16_t dacValue	= 0;
	uint8_t  dacChannel = 0;
	uint32_t cycle		= 0;

	ts_printf("> test_02_DACTest_Serial started\n");

	while (true)
	{
		for (dacChannel = 0; dacChannel <= DAC_MAX_CHANNEL; dacChannel++)
		{
			for (dacValue = 0; dacValue <= DAC_MAX_VALUE; dacValue++)
			{
				hardwareConfig->dac.Write(dacChannel, dacValue);
			}
		}

		// replaces led_DisplayValue(ledValue++): progress on the console
		if ((++cycle % 100) == 0)
		{
			ts_printf("> DAC serial: %lu cycles\n", cycle);
		}
	}
}


///////////////////////////////////////////////////////////////////////////////
// void test_03_DACTest_Parallel(void)
//
// same sawtooth on all DAC channels; the old library had dac_WriteAll(),
// here the channels are written one after the other

void test_03_DACTest_Parallel(void)
{
	uint16_t dacValue	= 0;
	uint8_t  dacChannel = 0;
	uint32_t cycle		= 0;

	ts_printf("> test_03_DACTest_Parallel started\n");

	while (true)
	{
		for (dacValue = 0; dacValue <= DAC_MAX_VALUE; dacValue++)
		{
			for (dacChannel = 0; dacChannel <= DAC_MAX_CHANNEL; dacChannel++)
			{
				hardwareConfig->dac.Write(dacChannel, dacValue);
			}
		}

		if ((++cycle % 100) == 0)
		{
			ts_printf("> DAC parallel: %lu cycles\n", cycle);
		}
	}
}


///////////////////////////////////////////////////////////////////////////////
// void test_04_DACTest_SetOutputVoltage(void)
//
// select the output voltage of all DAC channels with the buttons:
//   no button = 0 V, button 0 = +9.5 V, button 1 = -9.5 V, button 2 = +5.0 V
// (the fourth switch of the old board, -5.0 V, no longer exists)

void test_04_DACTest_SetOutputVoltage(void)
{
	uint8_t buttonValue = 0;
	uint8_t lastButtonValue = 0xFF;
	float dacOutputVoltage = 0.0;

	ts_printf("> test_04_DACTest_SetOutputVoltage started\n");

	while (true)
	{
		buttonValue = GetButtonValue();

		switch (buttonValue)
		{
			case 0:
			dacOutputVoltage = 0.0;
			break;

			case 1:
			dacOutputVoltage = 9.5;
			break;

			case 2:
			dacOutputVoltage = -9.5;
			break;

			case 4:
			dacOutputVoltage = 5.0;
			break;

			case 8:		// not reachable with 3 buttons, kept from the original
			dacOutputVoltage = -5.0;
			break;

			default:
			dacOutputVoltage = 0.0;
			break;
		}

		hardwareConfig->dac.SetOutputVoltageAll(dacOutputVoltage);

		// replaces led_DisplayValue(switchValue): print only on change
		if (buttonValue != lastButtonValue)
		{
			ts_printf("> buttons = 0x%02x, DAC = %.2f V\n", buttonValue, dacOutputVoltage);
			lastButtonValue = buttonValue;
		}

		vTaskDelay(pdMS_TO_TICKS(10));
	}
}


///////////////////////////////////////////////////////////////////////////////
// void test_05_DACTest_ToggleOutputVoltage(void)
//
// every second: +2 V, 0 V, -2 V, 0 V on all DAC channels, status printed per cycle

void test_05_DACTest_ToggleOutputVoltage(void)
{
	float dacOutputVoltage_1 = 2.0;
	float dacOutputVoltage_2 = -2.0;

	ts_printf("> test_05_DACTest_ToggleOutputVoltage started\n");

	while (true)
	{
		DisplayStatus();

		hardwareConfig->dac.SetOutputVoltageAll(dacOutputVoltage_1);
		vTaskDelay(pdMS_TO_TICKS(1000));

		hardwareConfig->dac.SetOutputVoltageAll(0.0);
		vTaskDelay(pdMS_TO_TICKS(1000));

		hardwareConfig->dac.SetOutputVoltageAll(dacOutputVoltage_2);
		vTaskDelay(pdMS_TO_TICKS(1000));

		hardwareConfig->dac.SetOutputVoltageAll(0.0);
		vTaskDelay(pdMS_TO_TICKS(1000));
	}
}

// test_07_InterruptTest was commented out in the original and is not ported;
// see workspace/assignments/5_1_button_interrupts for interrupts on the ESP32.


///////////////////////////////////////////////////////////////////////////////
// void ApplicationTask(void *pvParameters)

void ApplicationTask(void *pvParameters)
{
	ts_printf("> ApplicationTask started, test %d\n", ACTIVE_TEST);

	while (true)
	{
#if   (ACTIVE_TEST == 1)
		test_01_StatusInputTest();
#elif (ACTIVE_TEST == 2)
		test_02_DACTest_Serial();
#elif (ACTIVE_TEST == 3)
		test_03_DACTest_Parallel();
#elif (ACTIVE_TEST == 4)
		test_04_DACTest_SetOutputVoltage();
#elif (ACTIVE_TEST == 5)
		test_05_DACTest_ToggleOutputVoltage();
#else
#error "ACTIVE_TEST must be 1..5"
#endif
	}

	/* Should never go here */
	vTaskDelete(NULL);
}
