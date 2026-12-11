///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_dac.c - computational function voor blok NODEMCU_DAC
//
// Parameters (gezet door macros/NODEMCU_DAC.sci):
//   ipar[0..n-1]  DAC-kanalen (0..3)
//
// Ingang 1: [n x 1] double, gewenste spanning in volt (wordt begrensd op
//           -10..+10 V)
//
// Bij flag Ending gaan alle aangestuurde kanalen naar 0 V (veilige toestand).
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include "nodemcu_blocks.h"
#include "nodemcu_hal.h"

void nodemcu_dac(scicos_block *block, scicos_flag flag)
{
    int     nChannels = GetNipar(block);
    int    *channels  = GetIparPtrs(block);
    double *u         = GetRealInPortPtrs(block, 1);
    int     i;

    switch (flag)
    {
        case Initialization:
            nodemcu_hal_init();
            for (i = 0; i < nChannels; i++)
            {
                nodemcu_dac_set_voltage((uint8_t)channels[i], 0.0);
            }
            break;

        case OutputUpdate:
            for (i = 0; i < nChannels; i++)
            {
                double v = u[i];
                if (v > NODEMCU_DAC_MAX_VOLTAGE) v = NODEMCU_DAC_MAX_VOLTAGE;
                if (v < NODEMCU_DAC_MIN_VOLTAGE) v = NODEMCU_DAC_MIN_VOLTAGE;
                nodemcu_dac_set_voltage((uint8_t)channels[i], v);
            }
            break;

        case Ending:
            for (i = 0; i < nChannels; i++)
            {
                nodemcu_dac_set_voltage((uint8_t)channels[i], 0.0);
            }
            break;

        default:
            break;
    }
}
