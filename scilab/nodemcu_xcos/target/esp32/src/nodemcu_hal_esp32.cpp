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
#include "pwm_lib.h"
#include "spi_lib.h"
#include "qc_7366_lib.h"
#include "dac_4922_lib.h"
#include "adc_3208_lib.h"

static dio_device dio;
static spi_device spiBus;
static qc7366     qc;
static dac4922    dac;
static adc3208    adc;
static pwm_output pwm[NODEMCU_DO_N_BITS];      // index = DO-bit
static h_bridge   bridge[NODEMCU_DO_N_BITS];   // index = eerste bit van de brug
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

extern "C" void nodemcu_pwm_init(uint8_t bit, double frequency, double maxDuty)
{
    if (bit >= NODEMCU_DO_N_BITS
        || !pwm[bit].Init(bit, (uint32_t)(frequency + 0.5), (float)maxDuty))
    {
        Serial.printf("> FOUT: PWM op DO-bit %d kan niet worden gestart\n", bit);
    }
}

extern "C" void nodemcu_pwm_write(uint8_t bit, double duty)
{
    if (bit < NODEMCU_DO_N_BITS)
    {
        pwm[bit].SetDuty((float)duty);
    }
}

extern "C" void nodemcu_hbridge_init(int type, const int *bits, double frequency, double maxDuty)
{
    uint32_t f = (uint32_t)(frequency + 0.5);
    bool     ok = false;

    if (bits[0] >= 0 && bits[0] < NODEMCU_DO_N_BITS)
    {
        h_bridge &b = bridge[bits[0]];
        if (type == NODEMCU_HBRIDGE_EN_IN_IN)
        {
            ok = b.InitEnInIn(bits[0], bits[1], bits[2], f, (float)maxDuty);
        }
        else if (type == NODEMCU_HBRIDGE_IN_IN_EN)
        {
            ok = b.InitInInEn(bits[0], bits[1], bits[2], f, (float)maxDuty);
        }
        else
        {
            ok = b.InitInIn(bits[0], bits[1], f, (float)maxDuty);
        }
    }
    if (!ok)
    {
        Serial.printf("> FOUT: H-brug met eerste DO-bit %d kan niet worden gestart\n", bits[0]);
    }
}

extern "C" void nodemcu_hbridge_write(uint8_t firstBit, double speed)
{
    if (firstBit < NODEMCU_DO_N_BITS)
    {
        bridge[firstBit].SetSpeed((float)speed);
    }
}

extern "C" void nodemcu_hal_safe_state(void)
{
    if (!halInitialised)
    {
        return;
    }
    dac.SetOutputVoltageAll(0.0f);
    for (int i = 0; i < NODEMCU_DO_N_BITS; i++)
    {
        bridge[i].Stop();   // doet niets als de brug of PWM niet in gebruik is
        pwm[i].Stop();
    }
    dio.SetOutput(0);       // PWM-pinnen reageren hier niet op
}
