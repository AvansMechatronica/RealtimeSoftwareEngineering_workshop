/*
 * application_tasks.cpp
 *
 * System test 025: control loop (LastRegeling)
 *
 * Created: 10-9-2023 09:48:15
 *  Authors: 	Roel Smeets & Gerard Harkema
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from ApplicationTask.c, Arduino DUE / Atmel Studio)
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
// position controller includes

#include "position_controller.h"

///////////////////////////////////////////////////////////////////////////////
// typedefs

typedef enum
{
	MOVE_LEFT,
	MOVE_RIGHT,
} motor_direction_t;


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

void ControlLoop(void);
void ClockInterruptHandler(void);
bool StartClockTimer(uint32_t intervalUs);

bool IsInputBitSet(uint8_t bitNumber);
bool IsAtLimit(motor_direction_t direction);
bool MotorMove(motor_direction_t direction);
void MotorStop(void);
void MotorGotoHomePosition(motor_direction_t direction);
bool Overload(void);
void EnableESCONController(void);
void DisableESCONController(void);
void DisplayStatus(void);
void QCEncodersSetup(void);
void QCEncodersShowCount(const char *idString);
void QCEncodersClearCount(void);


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

	// switch on the ESCON power supply (output 1), as in examples/ControlLoop_LastRegeling_AdjustableBW
	hardwareConfig->dio.SetBit(BIT_ESCON_POWERON);

	result = xTaskCreate(ApplicationTask, "tsk_Application", 4 * (configMINIMAL_STACK_SIZE), hardwareConfig, 0, &applicationTaskHandle);
	if (result != pdPASS)
	{
		ts_printf("Failed to start ApplicationTask.\n");
	}
}


///////////////////////////////////////////////////////////////////////////////
// bool IsInputBitSet(uint8_t bitNumber)
//
// replaces port_IsBitSet() of the old library; reads the bit via GetInput()

bool IsInputBitSet(uint8_t bitNumber)
{
	return ((hardwareConfig->dio.GetInput() & (1 << bitNumber)) != 0);
}


///////////////////////////////////////////////////////////////////////////////
// void DisplayStatus(void)
//
// The old board also showed the inputs on its 8 LEDs (led_DisplayValue());
// that LED bar no longer exists, values are printed on the console only.

void DisplayStatus(void)
{
	uint8_t bitVal = 0;
	bool isSet = false;
	uint8_t portInValue = 0;

	// non-inverting input port, pull-up resistors

	portInValue = hardwareConfig->dio.GetInput();

	ts_printf("digital input = 0x%02x\n", portInValue);

	isSet = IsInputBitSet(BIT_LIMIT_LEFT);
	bitVal = isSet? 1 : 0;
	ts_printf("Limit Left:     %d\n", bitVal);

	isSet = IsInputBitSet(BIT_LIMIT_RIGHT);
	bitVal = isSet? 1 : 0;
	ts_printf("Limit Right:    %d\n", bitVal);

	isSet = IsInputBitSet(BIT_ATOM_ERROR);
	bitVal = isSet? 1 : 0;
	ts_printf("Atom Error:     %d\n", bitVal);

	isSet = IsInputBitSet(BIT_ESCON_OVERLOAD);
	bitVal = isSet? 1 : 0;
	ts_printf("ESCON Overload: %d\n", bitVal);

	ts_printf("\n");
}


///////////////////////////////////////////////////////////////////////////////
// bool Overload(void)

bool Overload(void)
{
	bool overload = true;

	overload = IsInputBitSet(BIT_ESCON_OVERLOAD);

	return overload;
}


///////////////////////////////////////////////////////////////////////////////
// bool IsAtLimit(motor_direction_t direction)

bool IsAtLimit(motor_direction_t direction)
{
	bool atLimit = true;	// safe: assume at limit

	if (direction == MOVE_LEFT)
	{
		atLimit = IsInputBitSet(BIT_LIMIT_LEFT);
	}
	else if (direction == MOVE_RIGHT)
	{
		atLimit = IsInputBitSet(BIT_LIMIT_RIGHT);
	}

	return atLimit;
}


///////////////////////////////////////////////////////////////////////////////
// bool MotorMove(motor_direction_t direction)
//
// returns false if motor already at limit: movement NOT allowed
// returns true if motor not at limit: movement IS allowed

bool MotorMove(motor_direction_t direction)
{
	bool alreadyAtLimit = true;
	float dacOutputVoltage_1 =  -2.5;
	float dacOutputVoltage_2 =   3.0;

	alreadyAtLimit = IsAtLimit(direction);

	// only move motor if NOT at limit:
	if (alreadyAtLimit == false)
	{
		if (direction == MOVE_LEFT)
		{
			hardwareConfig->dac.SetOutputVoltageAll(dacOutputVoltage_1);
		}
		else if (direction == MOVE_RIGHT)
		{
			hardwareConfig->dac.SetOutputVoltageAll(dacOutputVoltage_2);
		}
	}
	else	// safe default action if already at limit: stop
	{
		MotorStop();
	}

	return alreadyAtLimit;
}


///////////////////////////////////////////////////////////////////////////////
// void MotorStop(void)
//
// stop motor, set DAC output channels to 0 Volt

void MotorStop(void)
{
	hardwareConfig->dac.SetOutputVoltageAll(0.0);
}


///////////////////////////////////////////////////////////////////////////////
// void MotorGotoHomePosition(motor_direction_t direction)
//
// go to home position, either left or right

void MotorGotoHomePosition(motor_direction_t direction)
{
	MotorMove(direction);
	while (IsAtLimit(direction) == false)
	{
		vTaskDelay(1);	// keep going, poll the limit switch every tick
	}
	vTaskDelay(pdMS_TO_TICKS(500));		// if bouncing, still go home...
	MotorStop();
	vTaskDelay(pdMS_TO_TICKS(1000));	// allow for mechanical debounce...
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
// void QCEncodersSetup(void)

void QCEncodersSetup(void)
{
	uint8_t qcChannel     = 0;
	uint8_t	qcDefaultMode = 0;
	mode_register_t qcModeRegister = QC_MODE_REGISTER_0;

	qcDefaultMode = MODE_QC_4 | MODE_FREERUNNING | INDEX_DISABLE | INDEX_ASYNC | FILTERCLOCK_DIV_2;

	for (qcChannel = 0; qcChannel <= QC_MAX_CHANNEL; qcChannel++)
	{
		hardwareConfig->qc.WriteModeRegister(qcChannel, qcModeRegister, qcDefaultMode);
		hardwareConfig->qc.EnableCounter(qcChannel);
		hardwareConfig->qc.ClearCountRegister(qcChannel);
	}
}


///////////////////////////////////////////////////////////////////////////////
// void QCEncodersShowCount(const char *idString)

void QCEncodersShowCount(const char *idString)
{
	int32_t qcCountRegister = 0;
	uint8_t qcChannel = 0;

	for (qcChannel = 0; qcChannel <= QC_MAX_CHANNEL; qcChannel++)
	{
		qcCountRegister = hardwareConfig->qc.ReadCountRegister(qcChannel);
		ts_printf("%s >>> channel %d: CNT = %8ld\n", idString, qcChannel, qcCountRegister);
	}
}


///////////////////////////////////////////////////////////////////////////////
// void QCEncodersClearCount(void)

void QCEncodersClearCount(void)
{
	uint8_t qcChannel = 0;

	for (qcChannel = 0; qcChannel <= QC_MAX_CHANNEL; qcChannel++)
	{
		hardwareConfig->qc.ClearCountRegister(qcChannel);
	}
}


///////////////////////////////////////////////////////////////////////////////
// clock interrupt handling, 1 kHz
//
// On the Arduino DUE an external 1 kHz clock on PIN_30 generated the control
// loop tick (interrupt_AttachHandler(ClockInterruptHandler, PIN_30, ...)).
// On the ESP32 a hardware timer generates the 1 ms tick instead, in the same
// way as in examples/ControlLoop_LastRegeling_AdjustableBW (control_task.cpp).

#define CLOCK_INTERVAL_US	1000	// 1 kHz control loop tick

static SemaphoreHandle_t InterruptSemaphore = NULL;
static hw_timer_t *clockTimer = NULL;
static volatile uint32_t g_InterruptCount = 0;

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
//  void ControlLoop(void)

void ControlLoop(void)
{
	ts_printf("> Control Loop started\n");

	QCEncodersSetup();
	EnableESCONController();

	MotorGotoHomePosition(MOVE_LEFT);
	QCEncodersClearCount();
	QCEncodersShowCount("HOME counts >>>");

	ctrl_SetupConfiguration();

	// setup 1 ms timer tick handler:

	InterruptSemaphore = xSemaphoreCreateBinary();
	if ((InterruptSemaphore == NULL) || (StartClockTimer(CLOCK_INTERVAL_US) == false))
	{
		ts_printf("*** failed to start 1 kHz clock timer ***\n");
		MotorStop();
		DisableESCONController();
		while (true)
		{
			vTaskDelay(pdMS_TO_TICKS(1000));
		}
	}

	ts_printf("> Control Loop running\n");

	while (true)
	{
		// wait for 1 ms timer tick to unblock this thread
		xSemaphoreTake(InterruptSemaphore, portMAX_DELAY);
		ctrl_ExecuteControllerMotorRegeling();
	}
}

// test_07_InterruptTest was commented out in the original and is not ported;
// see workspace/assignments/5_1_button_interrupts for interrupts on the ESP32.


///////////////////////////////////////////////////////////////////////////////
// void ApplicationTask(void *pvParameters)

void ApplicationTask(void *pvParameters)
{
	ts_printf("> ApplicationTask started\n");

	while (true)
	{
		ControlLoop();
	}

	/* Should never go here */
	vTaskDelete(NULL);
}
