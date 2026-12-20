///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_hal_sim.c
//
// Host-implementatie van nodemcu_hal.h, gebruikt bij simulatie in Xcos op de
// pc. Er is geen hardware; dit is een eenvoudig loopback-model zodat een
// diagram zonder board kan worden getest:
//
//   ADC kanaal k (k = 0..3)  <- laatste waarde van DAC kanaal k
//   ADC kanaal k (k = 4..7)  <- 0 V
//   DI bit k                 <- laatste waarde van DO bit k; bij een PWM-uitgang
//                               1 als de duty cycle 50 % of meer is
//   QC kanaal k              <- integraal van DAC kanaal k (zeer grof
//                               "motormodel": counts += gain * spanning)
//                               plus die van H-brug k (100 % telt als 10 V).
//                               H-brug 0 heeft eerste bit 0 of 1, H-brug 1
//                               heeft eerste bit 2 of 3.
//
// Pas dit model gerust aan per practicumopdracht.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include "nodemcu_hal.h"

#define SIM_QC_COUNTS_PER_VOLT_PER_STEP  1.0
#define SIM_HBRIDGE_VOLTAGE              10.0

static int     simInitialised = 0;
static double  simDac[NODEMCU_DAC_N_CHANNELS];
static int     simDo[NODEMCU_DO_N_BITS];
static double  simQc[NODEMCU_QC_N_CHANNELS];
static double  simPwmMax[NODEMCU_DO_N_BITS];        // maximale duty per bit
static int     simBridgeType[NODEMCU_DO_N_BITS];    // index = eerste bit
static int     simBridgeBits[NODEMCU_DO_N_BITS][3];
static double  simBridgeSpeed[NODEMCU_DO_N_BITS];   // -1..+1

void nodemcu_hal_init(void)
{
    int i;

    if (simInitialised)
    {
        return;
    }
    for (i = 0; i < NODEMCU_DAC_N_CHANNELS; i++) simDac[i] = 0.0;
    for (i = 0; i < NODEMCU_DO_N_BITS; i++)      simDo[i]  = 0;
    for (i = 0; i < NODEMCU_QC_N_CHANNELS; i++)  simQc[i]  = 0.0;
    for (i = 0; i < NODEMCU_DO_N_BITS; i++)      simBridgeSpeed[i] = 0.0;
    simInitialised = 1;
}

double nodemcu_adc_read_voltage(uint8_t channel)
{
    if (channel < NODEMCU_DAC_N_CHANNELS)
    {
        return simDac[channel];
    }
    return 0.0;
}

void nodemcu_dac_set_voltage(uint8_t channel, double voltage)
{
    if (channel < NODEMCU_DAC_N_CHANNELS)
    {
        simDac[channel] = voltage;
    }
}

void nodemcu_qc_clear(uint8_t channel)
{
    if (channel < NODEMCU_QC_N_CHANNELS)
    {
        simQc[channel] = 0.0;
    }
}

int32_t nodemcu_qc_read(uint8_t channel)
{
    if (channel >= NODEMCU_QC_N_CHANNELS)
    {
        return 0;
    }
    // Elke leesactie is een tijdstap van het grove motormodel.
    simQc[channel] += SIM_QC_COUNTS_PER_VOLT_PER_STEP
        * (simDac[channel] + SIM_HBRIDGE_VOLTAGE
           * (simBridgeSpeed[2 * channel] + simBridgeSpeed[2 * channel + 1]));
    return (int32_t)simQc[channel];
}

int nodemcu_di_read(uint8_t bit)
{
    return (bit < NODEMCU_DO_N_BITS) ? simDo[bit] : 0;
}

void nodemcu_do_write(uint8_t bit, int value)
{
    if (bit < NODEMCU_DO_N_BITS)
    {
        simDo[bit] = (value != 0);
    }
}

void nodemcu_pwm_init(uint8_t bit, double frequency, double maxDuty)
{
    (void)frequency;
    if (bit < NODEMCU_DO_N_BITS)
    {
        simPwmMax[bit] = maxDuty;
        simDo[bit] = 0;
    }
}

static double SimLimitDuty(double duty, double maxDuty)
{
    if (!(duty > 0.0))      // ook bij NaN
    {
        return 0.0;
    }
    return (duty > maxDuty) ? maxDuty : duty;
}

void nodemcu_pwm_write(uint8_t bit, double duty)
{
    if (bit < NODEMCU_DO_N_BITS)
    {
        simDo[bit] = (SimLimitDuty(duty, simPwmMax[bit]) >= 0.5);
    }
}

void nodemcu_hbridge_init(int type, const int *bits, double frequency, double maxDuty)
{
    int n = (type == NODEMCU_HBRIDGE_IN_IN) ? 2 : 3;
    int i;

    for (i = 0; i < n; i++)
    {
        if (bits[i] < 0 || bits[i] >= NODEMCU_DO_N_BITS)
        {
            return;
        }
    }
    for (i = 0; i < n; i++)
    {
        nodemcu_pwm_init((uint8_t)bits[i], frequency, maxDuty);
        simBridgeBits[bits[0]][i] = bits[i];
    }
    simBridgeType[bits[0]] = type;
    simBridgeSpeed[bits[0]] = 0.0;
}

void nodemcu_hbridge_write(uint8_t firstBit, double speed)
{
    double duty;
    int   *bits;

    if (firstBit >= NODEMCU_DO_N_BITS)
    {
        return;
    }
    bits = simBridgeBits[firstBit];
    duty = SimLimitDuty(speed < 0.0 ? -speed : speed, simPwmMax[firstBit]);
    simBridgeSpeed[firstBit] = (speed < 0.0) ? -duty : duty;

    if (simBridgeType[firstBit] == NODEMCU_HBRIDGE_EN_IN_IN)
    {
        simDo[bits[0]] = (duty >= 0.5);
        simDo[bits[1]] = (speed > 0.0);
        simDo[bits[2]] = (speed < 0.0);
    }
    else
    {
        simDo[bits[0]] = (speed > 0.0 && duty >= 0.5);
        simDo[bits[1]] = (speed < 0.0 && duty >= 0.5);
        if (simBridgeType[firstBit] == NODEMCU_HBRIDGE_IN_IN_EN)
        {
            simDo[bits[2]] = 1;     // brug aan zolang het model draait
        }
    }
}

void nodemcu_hal_safe_state(void)
{
    int i;
    for (i = 0; i < NODEMCU_DAC_N_CHANNELS; i++) simDac[i] = 0.0;
    for (i = 0; i < NODEMCU_DO_N_BITS; i++)      simDo[i]  = 0;
    for (i = 0; i < NODEMCU_DO_N_BITS; i++)      simBridgeSpeed[i] = 0.0;
    // Volgende simulatierun begint weer schoon.
    simInitialised = 0;
}
