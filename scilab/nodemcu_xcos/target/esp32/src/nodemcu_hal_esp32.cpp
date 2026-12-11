///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_hal_esp32.cpp
//
// ESP32-implementatie van nodemcu_hal.h op basis van workspace/libraries.
// Zelfde initialisatievolgorde als ConfigureHardware() in de
// ControlLoop-voorbeelden.
//
// Alle functies worden alleen vanuit de modeltaak aangeroepen (één taak),
// dus er is hier geen extra locking nodig; spi_lib serialiseert de SPI-bus.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include <Arduino.h>

#include "nodemcu_hal.h"

#include "dio_lib.h"
#include "spi_lib.h"
#include "qc_7366_lib.h"
#include "dac_4922_lib.h"
#include "adc_3208_lib.h"

static dio_device dio;
static spi_device spiBus;
static qc7366     qc;
static dac4922    dac;
static adc3208    adc;
static bool       halInitialised = false;

extern "C" void nodemcu_hal_init(void)
{
    if (halInitialised)
    {
        return;
    }
    dio.Init();
    spiBus.Init();
    qc.Init(&spiBus);
    dac.Init(&spiBus);      // zet alle DAC-kanalen op 0 V
    adc.Init(&spiBus);
    halInitialised = true;
}

extern "C" double nodemcu_adc_read_voltage(uint8_t channel)
{
    if (channel >= NODEMCU_ADC_N_CHANNELS)
    {
        return 0.0;
    }
    return adc.ReadVoltage(channel);
}

extern "C" void nodemcu_dac_set_voltage(uint8_t channel, double voltage)
{
    if (channel >= NODEMCU_DAC_N_CHANNELS)
    {
        return;
    }
    dac.SetOutputVoltage(channel, (float)voltage);
}

extern "C" void nodemcu_qc_clear(uint8_t channel)
{
    if (channel < NODEMCU_QC_N_CHANNELS)
    {
        qc.ClearCountRegister(channel);
    }
}

extern "C" int32_t nodemcu_qc_read(uint8_t channel)
{
    if (channel >= NODEMCU_QC_N_CHANNELS)
    {
        return 0;
    }
    return qc.ReadCountRegister(channel);
}

extern "C" int nodemcu_di_read(uint8_t bit)
{
    return dio.IsBitSet(bit) ? 1 : 0;
}

extern "C" void nodemcu_do_write(uint8_t bit, int value)
{
    if (value)
    {
        dio.SetBit(bit);
    }
    else
    {
        dio.ClearBit(bit);
    }
}

extern "C" void nodemcu_hal_safe_state(void)
{
    if (!halInitialised)
    {
        return;
    }
    dac.SetOutputVoltageAll(0.0f);
    dio.SetOutput(0);
}
