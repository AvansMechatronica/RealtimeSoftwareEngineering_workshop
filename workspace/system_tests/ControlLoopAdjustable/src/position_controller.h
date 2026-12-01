/*
 * position_controller.h
 *
 * Created: 18-9-2023 10:52:38
 *  Authors: 	Roel Smeets & Gerard Harkema
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from PositionController.h)
 */ 


#ifndef POSITIONCONTROLLER_H_
#define POSITIONCONTROLLER_H_

#include <stdint.h>

///////////////////////////////////////////////////////////////////////////////
// #defines

#define N_CONTROL_ADC_CHANNELS	2	// potentiometers used (N_ADC_CHANNELS is defined by adc_lib)

///////////////////////////////////////////////////////////////////////////////
// typedefs

typedef struct
{
	uint8_t	 buttonCode;
	uint32_t sequenceNumber;
	uint16_t adcData[N_CONTROL_ADC_CHANNELS];
} CONTROL_STRUCT_T;

///////////////////////////////////////////////////////////////////////////////
// function prototypes

void ctrl_InitializeConstants(void);
void ctrl_ExecuteController(void);

#endif /* POSITIONCONTROLLER_H_ */
