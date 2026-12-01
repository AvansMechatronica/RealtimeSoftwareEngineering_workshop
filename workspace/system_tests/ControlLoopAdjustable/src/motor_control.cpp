/*
 * MotroControl.c
 *
 * Created: 28-9-2023 15:37:48
 *  Author: rasmsmee
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from MotorControl.c)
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


#include "motor_control.h"

///////////////////////////////////////////////////////////////////////////////
// void motor_DisplayStatus(void)

void motor_DisplayStatus(void)
{
	uint8_t portInValue = 0;
	uint8_t bitVal		= 0;
	bool isSet			= false;
	
	// non-inverting input port, pull-up resistors
	
	portInValue = hardwareConfig->dio.GetInput();
	
	//led_DisplayValue(portInValue >> 1);	// no LED bar on the ESP32 board	// using bits 1..4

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
// bool motor_HasOverload(void)

bool motor_HasOverload(void)
{
	bool overload = true;

	overload = IsInputBitSet(BIT_ESCON_OVERLOAD);
	
	return overload;
}


///////////////////////////////////////////////////////////////////////////////
// bool motor_IsAtLimit(motor_direction_t direction)

bool motor_IsAtLimit(motor_direction_t direction)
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
	
	if (atLimit)
	{
		//led_DisplayValue(0x0F);	// no LED bar on the ESP32 board
	}
	
	return atLimit;
}


///////////////////////////////////////////////////////////////////////////////
// bool motor_Move(motor_direction_t direction)
//
// returns false if motor already at limit: movement NOT allowed
// returns true if motor not at limit: movement IS allowed

bool motor_Move(motor_direction_t direction)
{
	bool alreadyAtLimit = true;
	uint8_t dacChannel  = 0;
	float dacOutputVoltage_1 =  -4.0;
	float dacOutputVoltage_2 =   6.0;
	
	alreadyAtLimit = motor_IsAtLimit(direction);
	
	// only move motor if NOT at limit:
	if (alreadyAtLimit == false)
	{
		// TODO: start motor in correct direction with DAC...
		if (direction == MOVE_LEFT)
		{
			//led_DisplayValue(0x08);	// no LED bar on the ESP32 board
			for (dacChannel = 0; dacChannel <= DAC_MAX_CHANNEL; dacChannel++)
			{
				hardwareConfig->dac.SetOutputVoltage(dacChannel, dacOutputVoltage_1);
			}
		}
		else if (direction == MOVE_RIGHT)
		{
			//led_DisplayValue(0x01);	// no LED bar on the ESP32 board
			for (dacChannel = 0; dacChannel <= DAC_MAX_CHANNEL; dacChannel++)
			{
				hardwareConfig->dac.SetOutputVoltage(dacChannel, dacOutputVoltage_2);
			}
		}
	}
	else	// safe default action if already at limit: stop
	{
		motor_Stop();
	}
	
	return alreadyAtLimit;
}


///////////////////////////////////////////////////////////////////////////////
// void motor_Stop(void)
//
// stop motor, set DAC output channel 0 to 0 Volt

void motor_Stop(void)
{
	uint8_t dacChannel  = 0;
	float	dacValue	= 0.0;
	
	for (dacChannel = 0; dacChannel <= DAC_MAX_CHANNEL; dacChannel++)
	{
		hardwareConfig->dac.SetOutputVoltage(dacChannel, dacValue);
	}
	
	//led_DisplayValue(0x00);	// no LED bar on the ESP32 board
}


///////////////////////////////////////////////////////////////////////////////
// void motor_EnableESCONController(void)
//
//enable ESCON controller via output port bit 0

void motor_EnableESCONController(void)
{
	hardwareConfig->dio.SetBit(BIT_ESCON_ENABLE);
}

///////////////////////////////////////////////////////////////////////////////
// void motor_DisableESCONController(void)
//
// disable ESCON controller via output port bit 0

void motor_DisableESCONController(void)
{
	hardwareConfig->dio.ClearBit(BIT_ESCON_ENABLE);
}
