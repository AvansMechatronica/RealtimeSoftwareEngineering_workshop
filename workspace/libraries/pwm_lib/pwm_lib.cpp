///////////////////////////////////////////////////////////////////////////////
//
// pwm_lib.cpp
//
// Revision: 	V2.1
// Modified: 	20-12-2026
//
///////////////////////////////////////////////////////////////////////////////

///////////////////////////////////////////////////////////////////////////////
// system #includes

#include <math.h>
#include "esp32-hal-periman.h"

///////////////////////////////////////////////////////////////////////////////
// application #includes

#include "dio_lib.h"
#include "pwm_lib.h"

///////////////////////////////////////////////////////////////////////////////
// bool pwm_output::Init(uint8_t bitNumber, uint32_t frequency, float maxDuty)

bool pwm_output::Init(uint8_t bitNumber, uint32_t frequency, float maxDuty)
{
	int16_t gpioNumber = dio_device().GetGPIONumberOutput(bitNumber);

	if (gpioNumber < 0 || frequency < PWM_MIN_FREQUENCY || frequency > PWM_MAX_FREQUENCY
		|| !(maxDuty > 0.0f && maxDuty <= 1.0f))
	{
		return false;
	}

	if (isInitialised)
	{
		// Init() again, for example with another frequency
		ledcDetach(pin);
		isInitialised = false;
	}

	if (perimanGetPinBusType(gpioNumber) == ESP32_BUS_TYPE_LEDC)
	{
		return false;	// already in use by another pwm_output
	}

	// highest resolution that the LEDC timer can make at this frequency
	resolution = PWM_MAX_RESOLUTION;
	while (((uint64_t)frequency << resolution) > PWM_CLOCK_FREQUENCY)
	{
		resolution--;
	}

	if (!ledcAttach(gpioNumber, frequency, resolution))
	{
		return false;
	}

	pin = gpioNumber;
	this->maxDuty = maxDuty;
	isInitialised = true;
	Stop();

	return true;
}

///////////////////////////////////////////////////////////////////////////////
// void pwm_output::SetDuty(float duty)

void pwm_output::SetDuty(float duty)
{
	if (!isInitialised)
	{
		return;
	}

	if (!(duty > 0.0f))		// also true for NaN
	{
		duty = 0.0f;
	}
	if (duty > maxDuty)
	{
		duty = maxDuty;
	}
	this->duty = duty;

	ledcWrite(pin, (uint32_t)lroundf(duty * (float)(1UL << resolution)));
}

///////////////////////////////////////////////////////////////////////////////
// float pwm_output::GetDuty(void)

float pwm_output::GetDuty(void)
{
	return duty;
}

///////////////////////////////////////////////////////////////////////////////
// void pwm_output::Stop(void)

void pwm_output::Stop(void)
{
	SetDuty(0.0f);
}

///////////////////////////////////////////////////////////////////////////////
// bool h_bridge::InitEnInIn(...)

bool h_bridge::InitEnInIn(uint8_t bitEn, uint8_t bitIn1, uint8_t bitIn2, uint32_t frequency, float maxDuty)
{
	dio_device dio;
	int16_t gpioIn1 = dio.GetGPIONumberOutput(bitIn1);
	int16_t gpioIn2 = dio.GetGPIONumberOutput(bitIn2);

	isInitialised = false;
	if (gpioIn1 < 0 || gpioIn2 < 0 || bitEn == bitIn1 || bitEn == bitIn2 || bitIn1 == bitIn2)
	{
		return false;
	}
	if (!pwm1.Init(bitEn, frequency, maxDuty))
	{
		return false;
	}

	type = H_BRIDGE_EN_IN_IN;
	this->bitIn1 = bitIn1;
	this->bitIn2 = bitIn2;
	pinMode(gpioIn1, OUTPUT);
	pinMode(gpioIn2, OUTPUT);
	isInitialised = true;
	Stop();

	return true;
}

///////////////////////////////////////////////////////////////////////////////
// bool h_bridge::InitInIn(...)

bool h_bridge::InitInIn(uint8_t bitIn1, uint8_t bitIn2, uint32_t frequency, float maxDuty)
{
	isInitialised = false;
	if (bitIn1 == bitIn2
		|| !pwm1.Init(bitIn1, frequency, maxDuty)
		|| !pwm2.Init(bitIn2, frequency, maxDuty))
	{
		return false;
	}

	type = H_BRIDGE_IN_IN;
	this->bitIn1 = bitIn1;
	this->bitIn2 = bitIn2;
	isInitialised = true;
	Stop();

	return true;
}

///////////////////////////////////////////////////////////////////////////////
// bool h_bridge::InitInInEn(...)

bool h_bridge::InitInInEn(uint8_t bitRpwm, uint8_t bitLpwm, uint8_t bitEn, uint32_t frequency, float maxDuty)
{
	dio_device dio;
	int16_t gpioEn = dio.GetGPIONumberOutput(bitEn);

	isInitialised = false;
	if (gpioEn < 0 || bitEn == bitRpwm || bitEn == bitLpwm
		|| !InitInIn(bitRpwm, bitLpwm, frequency, maxDuty))
	{
		isInitialised = false;
		return false;
	}

	type = H_BRIDGE_IN_IN_EN;
	this->bitEn = bitEn;
	pinMode(gpioEn, OUTPUT);
	Stop();

	return true;
}

///////////////////////////////////////////////////////////////////////////////
// void h_bridge::SetSpeed(float speed)

void h_bridge::SetSpeed(float speed)
{
	if (!isInitialised)
	{
		return;
	}

	bool forward = (speed > 0.0f);
	bool reverse = (speed < 0.0f);		// both false for 0 and NaN
	float duty = (forward || reverse) ? fabsf(speed) : 0.0f;

	if (type == H_BRIDGE_EN_IN_IN)
	{
		dio_device dio;

		// first switch off, then on: never both direction inputs high
		if (!forward)
		{
			dio.ClearBit(bitIn1);
		}
		if (!reverse)
		{
			dio.ClearBit(bitIn2);
		}
		if (forward)
		{
			dio.SetBit(bitIn1);
		}
		if (reverse)
		{
			dio.SetBit(bitIn2);
		}
		pwm1.SetDuty(duty);
		this->speed = reverse ? -pwm1.GetDuty() : pwm1.GetDuty();
	}
	else
	{
		pwm_output &active = reverse ? pwm2 : pwm1;
		pwm_output &other = reverse ? pwm1 : pwm2;

		other.Stop();
		active.SetDuty(duty);
		this->speed = reverse ? -active.GetDuty() : active.GetDuty();
		if (type == H_BRIDGE_IN_IN_EN)
		{
			dio_device().SetBit(bitEn);		// after the PWM inputs are set
		}
	}
}

///////////////////////////////////////////////////////////////////////////////
// float h_bridge::GetSpeed(void)

float h_bridge::GetSpeed(void)
{
	return speed;
}

///////////////////////////////////////////////////////////////////////////////
// void h_bridge::Stop(void)

void h_bridge::Stop(void)
{
	if (isInitialised && type == H_BRIDGE_IN_IN_EN)
	{
		dio_device().ClearBit(bitEn);		// bridge off first
	}
	SetSpeed(0.0f);
	if (isInitialised && type == H_BRIDGE_IN_IN_EN)
	{
		dio_device().ClearBit(bitEn);		// SetSpeed() enabled it again
	}
}
