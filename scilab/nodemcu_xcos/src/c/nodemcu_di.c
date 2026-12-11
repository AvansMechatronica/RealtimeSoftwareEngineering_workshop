///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_di.c - computational function voor blok NODEMCU_DI
//
// Parameters (gezet door macros/NODEMCU_DI.sci):
//   ipar[0..n-1]  ingangsbits (0..5 -> GPIO 36,39,34,35,32,33)
//
// Uitgang 1: [n x 1] double, 0.0 of 1.0 per bit
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include "nodemcu_blocks.h"
#include "nodemcu_hal.h"

void nodemcu_di(scicos_block *block, scicos_flag flag)
{
    int     nBits = GetNipar(block);
    int    *bits  = GetIparPtrs(block);
    double *y     = GetRealOutPortPtrs(block, 1);
    int     i;

    switch (flag)
    {
        case Initialization:
            nodemcu_hal_init();
            for (i = 0; i < nBits; i++)
            {
                y[i] = 0.0;
            }
            break;

        case OutputUpdate:
            for (i = 0; i < nBits; i++)
            {
                y[i] = nodemcu_di_read((uint8_t)bits[i]) ? 1.0 : 0.0;
            }
            break;

        default:
            break;
    }
}
