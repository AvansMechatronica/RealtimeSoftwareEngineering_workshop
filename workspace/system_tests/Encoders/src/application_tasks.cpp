/*
 * application_tasks.cpp
 *
 * System test 002: quadrature encoders (LS7366R counters)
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
//   1 = test_01_StatusInputTest           print status inputs (limit switches)
//   2 = test_02_QuadratureCountTest       print count registers (x1 mode)
//   3 = test_03_QuadratureCountIndexTest  print count registers + index (x4 mode)
//   4 = test_04_QuadratureIndexOnlyTest   print count only when index is seen

#ifndef ACTIVE_TEST
#define ACTIVE_TEST		4
#endif

///////////////////////////////////////////////////////////////////////////////
// #defines

#define BIT_LIMIT_LEFT		1	// bit positions in status input port
#define BIT_LIMIT_RIGHT		2
#define BIT_ATOM_ERROR		3
#define BIT_ESCON_OVERLOAD	4

#define BIT_ESCON_ENABLE	0	// bit positions in control output port
#define BIT_ESCON_POWERON	1

///////////////////////////////////////////////////////////////////////////////
// application tasks handler declarations

static TaskHandle_t applicationTaskHandle = NULL;

///////////////////////////////////////////////////////////////////////////////
// hardware handle shared by all application tasks

HardwareConfig *hardwareConfig = NULL;

///////////////////////////////////////////////////////////////////////////////
// function prototypes

void EnableESCONController(void);
void DisableESCONController(void);

void test_01_StatusInputTest(void);
void test_02_QuadratureCountTest(void);
void test_03_QuadratureCountIndexTest(void);
void test_04_QuadratureIndexOnlyTest(void);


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
// void EnableESCONController(void)
//
// enable ESCON controller via output port bit 0

void EnableESCONController(void)
{
	hardwareConfig->dio.SetBit(BIT_ESCON_ENABLE);
}


///////////////////////////////////////////////////////////////////////////////
// void DisableESCONController(void)
//
// disable ESCON controller via output port bit 0

void DisableESCONController(void)
{
	hardwareConfig->dio.ClearBit(BIT_ESCON_ENABLE);
}


///////////////////////////////////////////////////////////////////////////////
// void test_01_StatusInputTest(void)
//
// The old board also showed the inputs on its 8 LEDs (led_DisplayValue());
// that LED bar no longer exists, values are printed on the console only.

void test_01_StatusInputTest(void)
{
	uint8_t portInValue = 0;
	uint8_t bitVal = 0;

	ts_printf("> test_01_StatusInputTest started\n");

	while (true)
	{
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

		vTaskDelay(pdMS_TO_TICKS(500));
	}
}


///////////////////////////////////////////////////////////////////////////////
// void test_02_QuadratureCountTest(void)

void test_02_QuadratureCountTest(void)
{
	int32_t qcCountRegister = 0;
	uint8_t qcChannel = 0;
	uint8_t qcDefaultMode = 0;
	mode_register_t qcModeRegister = QC_MODE_REGISTER_0;

	ts_printf("> Quadrature count test started\n");

	DisableESCONController();

	//qcDefaultMode = MODE_QC_2 | MODE_FREERUNNING | INDEX_RESETCNTR | INDEX_ASYNC | FILTERCLOCK_DIV_2;
	qcDefaultMode   = MODE_QC_1 | MODE_FREERUNNING | INDEX_DISABLE | INDEX_ASYNC | FILTERCLOCK_DIV_2;

	for (qcChannel = 0; qcChannel <= QC_MAX_CHANNEL; qcChannel++)
	{
		hardwareConfig->qc.WriteModeRegister(qcChannel, qcModeRegister, qcDefaultMode);
		hardwareConfig->qc.EnableCounter(qcChannel);
	}

	while (true)
	{
		for (qcChannel = 0; qcChannel <= QC_MAX_CHANNEL; qcChannel++)
		{
			qcCountRegister = hardwareConfig->qc.ReadCountRegister(qcChannel);
			ts_printf("channel %d: CNT = %8ld\n", qcChannel, qcCountRegister);
		}

		vTaskDelay(pdMS_TO_TICKS(500));
	}
}


///////////////////////////////////////////////////////////////////////////////
// void test_03_QuadratureCountIndexTest(void)

void test_03_QuadratureCountIndexTest(void)
{
	int32_t qcCountRegister = 0;
	uint8_t qcChannel = 0;
	uint8_t qcDefaultMode = 0;
	mode_register_t qcModeRegister = QC_MODE_REGISTER_0;

	ts_printf("> Quadrature count index test started\n");

	DisableESCONController();

	//qcDefaultMode = MODE_QC_2 | MODE_FREERUNNING | INDEX_RESETCNTR | INDEX_ASYNC | FILTERCLOCK_DIV_2;
	qcDefaultMode   = MODE_QC_4 | MODE_FREERUNNING | INDEX_DISABLE | INDEX_ASYNC | FILTERCLOCK_DIV_2;

	for (qcChannel = 0; qcChannel <= QC_MAX_CHANNEL; qcChannel++)
	{
		hardwareConfig->qc.WriteModeRegister(qcChannel, qcModeRegister, qcDefaultMode);
		hardwareConfig->qc.EnableCounter(qcChannel);
	}

	while (true)
	{
		for (qcChannel = 0; qcChannel <= QC_MAX_CHANNEL; qcChannel++)
		{
			qcCountRegister = hardwareConfig->qc.ReadCountRegister(qcChannel);
			ts_printf("channel %d: CNT = %8ld\n", qcChannel, qcCountRegister);

			if (hardwareConfig->qc.IsIndexSet(qcChannel))
			{
				ts_printf("> channel %d: index bit is set, clearing status...\n", qcChannel);
				hardwareConfig->qc.ClearStatusRegister(qcChannel);
			}
		}

		vTaskDelay(pdMS_TO_TICKS(500));
	}
}


///////////////////////////////////////////////////////////////////////////////
// void test_04_QuadratureIndexOnlyTest(void)
//
// the counter is reset on every index pulse; the count is printed when the
// index bit is seen. Polling interval is 1 tick (1 ms), as in the original.

void test_04_QuadratureIndexOnlyTest(void)
{
	int32_t qcCountRegister = 0;
	uint8_t qcChannel = 0;
	uint8_t qcDefaultMode = 0;
	mode_register_t qcModeRegister = QC_MODE_REGISTER_0;

	ts_printf("> Quadrature INDEX ONLY test started\n");

	DisableESCONController();

	//qcDefaultMode = MODE_QC_2 | MODE_FREERUNNING | INDEX_RESETCNTR | INDEX_ASYNC | FILTERCLOCK_DIV_2;
	qcDefaultMode   = MODE_QC_4 | MODE_FREERUNNING | INDEX_RESETCNTR | INDEX_ASYNC | FILTERCLOCK_DIV_2;

	for (qcChannel = 0; qcChannel <= QC_MAX_CHANNEL; qcChannel++)
	{
		hardwareConfig->qc.WriteModeRegister(qcChannel, qcModeRegister, qcDefaultMode);
		hardwareConfig->qc.EnableCounter(qcChannel);
	}

	while (true)
	{
		for (qcChannel = 0; qcChannel <= QC_MAX_CHANNEL; qcChannel++)
		{
			if (hardwareConfig->qc.IsIndexSet(qcChannel))
			{
				qcCountRegister = hardwareConfig->qc.ReadCountRegister(qcChannel);
				ts_printf("> channel %d: index bit is set, CNT = %08ld\n", qcChannel, qcCountRegister);
				hardwareConfig->qc.ClearStatusRegister(qcChannel);
				ts_printf("> channel %d: status register cleared\n", qcChannel);
			}
		}

		vTaskDelay(1);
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
		test_02_QuadratureCountTest();
#elif (ACTIVE_TEST == 3)
		test_03_QuadratureCountIndexTest();
#elif (ACTIVE_TEST == 4)
		test_04_QuadratureIndexOnlyTest();
#else
#error "ACTIVE_TEST must be 1..4"
#endif
	}

	/* Should never go here */
	vTaskDelete(NULL);
}
