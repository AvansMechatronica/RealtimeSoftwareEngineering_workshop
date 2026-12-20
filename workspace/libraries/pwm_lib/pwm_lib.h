///////////////////////////////////////////////////////////////////////////////
//
// pwm_lib.h
//
// PWM control of actuators on the digital outputs (OUT_0 .. OUT_5, J9) of the
// RTSW board:
//
//   pwm_output   one output, duty cycle 0 .. 1
//                lamp, or motor in one direction (via a MOSFET module)
//   h_bridge     motor in two directions, speed -1 .. +1
//                  H_BRIDGE_EN_IN_IN  L298N: PWM on ENA, direction on IN1/IN2
//                  H_BRIDGE_IN_IN     IBT-4: PWM on IN1 (forward) or IN2 (reverse)
//                  H_BRIDGE_IN_IN_EN  IBT-2 (BTS7960): PWM on RPWM (forward) or
//                                     LPWM (reverse), R_EN and L_EN on one output
//
// All bit numbers are DO bits 0 .. 5, as in dio_lib. The PWM signal is made by
// the LEDC hardware of the ESP32, so it costs no processor time.
//
// Revision: 	V2.1
// Modified: 	20-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#ifndef PWM_LIB_H
#define PWM_LIB_H

#include <Arduino.h>

///////////////////////////////////////////////////////////////////////////////
// system #includes

#include <inttypes.h>

///////////////////////////////////////////////////////////////////////////////
// #define's

#define PWM_MIN_FREQUENCY		10		// [Hz]
#define PWM_MAX_FREQUENCY		40000	// [Hz]
#define PWM_DEFAULT_FREQUENCY	1000	// [Hz]

#define PWM_CLOCK_FREQUENCY		80000000	// [Hz] APB clock of the LEDC timers
#define PWM_MAX_RESOLUTION		14			// [bits]

///////////////////////////////////////////////////////////////////////////////
// pwm_output: PWM on one digital output

class pwm_output
{
public:
	// maxDuty limits the duty cycle, for example 0.5 for a 6 V motor on 12 V.
	// Call Init() after dio_device::Init(). Returns false if the bit number,
	// frequency or maxDuty is invalid, or if the output already is a PWM output.
	bool Init(uint8_t bitNumber, uint32_t frequency = PWM_DEFAULT_FREQUENCY, float maxDuty = 1.0f);
	void SetDuty(float duty);		// 0 .. 1, limited to 0 .. maxDuty
	float GetDuty(void);			// duty cycle after limiting
	void Stop(void);				// output low
private:
	bool isInitialised = false;
	uint8_t pin = 0;
	uint8_t resolution = 0;
	float maxDuty = 1.0f;
	float duty = 0.0f;
};

///////////////////////////////////////////////////////////////////////////////
// h_bridge: motor in two directions

enum h_bridge_type
{
	H_BRIDGE_EN_IN_IN = 1,	// L298N
	H_BRIDGE_IN_IN = 2,		// IBT-4, or L298N with the ENA jumper placed
	H_BRIDGE_IN_IN_EN = 3,	// IBT-2 (BTS7960)
};

class h_bridge
{
public:
	// L298N (one channel): enable input ENA and direction inputs IN1 and IN2
	bool InitEnInIn(uint8_t bitEn, uint8_t bitIn1, uint8_t bitIn2,
		uint32_t frequency = PWM_DEFAULT_FREQUENCY, float maxDuty = 1.0f);
	// IBT-4: inputs IN1 and IN2
	bool InitInIn(uint8_t bitIn1, uint8_t bitIn2,
		uint32_t frequency = PWM_DEFAULT_FREQUENCY, float maxDuty = 1.0f);
	// IBT-2: inputs RPWM and LPWM, and one output for R_EN and L_EN together
	bool InitInInEn(uint8_t bitRpwm, uint8_t bitLpwm, uint8_t bitEn,
		uint32_t frequency = PWM_DEFAULT_FREQUENCY, float maxDuty = 1.0f);

	// -1 .. +1, limited to -maxDuty .. +maxDuty. IBT-2: enables the bridge;
	// at 0 both motor terminals are connected to GND (brake).
	void SetSpeed(float speed);
	float GetSpeed(void);			// speed after limiting
	void Stop(void);				// all inputs low; IBT-2: bridge off, motor runs out
private:
	bool isInitialised = false;
	h_bridge_type type = H_BRIDGE_IN_IN;
	pwm_output pwm1;				// ENA (EN_IN_IN) or IN1 (IN_IN)
	pwm_output pwm2;				// IN2 (IN_IN) or LPWM (IN_IN_EN)
	uint8_t bitIn1 = 0;
	uint8_t bitIn2 = 0;
	uint8_t bitEn = 0;				// IN_IN_EN
	float speed = 0.0f;
};

#endif	// PWM_LIB_H
