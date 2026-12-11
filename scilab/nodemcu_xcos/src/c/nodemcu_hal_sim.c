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
//   DI bit k                 <- laatste waarde van DO bit k
//   QC kanaal k              <- integraal van DAC kanaal k (zeer grof
//                               "motormodel": counts += gain * spanning)
//
// Pas dit model gerust aan per practicumopdracht.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include "nodemcu_hal.h"

#define SIM_QC_COUNTS_PER_VOLT_PER_STEP  1.0

static int     simInitialised = 0;
static double  simDac[NODEMCU_DAC_N_CHANNELS];
static int     simDo[NODEMCU_DO_N_BITS];
static double  simQc[NODEMCU_QC_N_CHANNELS];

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
    simQc[channel] += SIM_QC_COUNTS_PER_VOLT_PER_STEP * simDac[channel];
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

void nodemcu_hal_safe_state(void)
{
    int i;
    for (i = 0; i < NODEMCU_DAC_N_CHANNELS; i++) simDac[i] = 0.0;
    for (i = 0; i < NODEMCU_DO_N_BITS; i++)      simDo[i]  = 0;
    // Volgende simulatierun begint weer schoon.
    simInitialised = 0;
}
