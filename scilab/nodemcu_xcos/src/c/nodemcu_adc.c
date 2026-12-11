///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_adc.c - computational function voor blok NODEMCU_ADC
//
// Parameters (gezet door macros/NODEMCU_ADC.sci):
//   ipar[0..n-1]  ADC-kanalen (0..7)
//
// Uitgang 1: [n x 1] double, spanning in volt per kanaal
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include "nodemcu_blocks.h"
#include "nodemcu_hal.h"

void nodemcu_adc(scicos_block *block, scicos_flag flag)
{
    int     nChannels = GetNipar(block);
    int    *channels  = GetIparPtrs(block);
    double *y         = GetRealOutPortPtrs(block, 1);
    int     i;

    switch (flag)
    {
        case Initialization:
            nodemcu_hal_init();
            for (i = 0; i < nChannels; i++)
            {
                y[i] = 0.0;
            }
            break;

        case OutputUpdate:
            // Wordt aangeroepen op elke activatie (= elke klok-interrupt).
            for (i = 0; i < nChannels; i++)
            {
                y[i] = nodemcu_adc_read_voltage((uint8_t)channels[i]);
            }
            break;

        default:
            break;
    }
}
