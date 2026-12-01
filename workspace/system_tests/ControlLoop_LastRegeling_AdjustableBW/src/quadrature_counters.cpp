/*
 * quadrature_counters.cpp
 *
 * Created: 23-11-2023 11:54:44
 *  Author: rasmsmee
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from QuadratureCounters.c)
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
// HAL includes for RTSW board


///////////////////////////////////////////////////////////////////////////////
// application includes

#include "quadrature_counters.h"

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
		ts_printf("%s channel %d: CNT = %8d\n", idString, qcChannel, qcCountRegister);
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
