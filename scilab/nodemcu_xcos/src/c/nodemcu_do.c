///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_do.c - computational function voor blok NODEMCU_DO
//
// Parameters (gezet door macros/NODEMCU_DO.sci):
//   ipar[0..n-1]  uitgangsbits (0..5 -> GPIO 25,26,27,14,12,13)
//   rpar[0]       drempel: ingang > drempel -> uitgang hoog
//
// Ingang 1: [n x 1] double
//
// Bij flag Ending worden de aangestuurde bits laag gemaakt (veilige toestand,
// zodat aangesloten apparatuur uitgaat).
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include "nodemcu_blocks.h"
#include "nodemcu_hal.h"

void nodemcu_do(scicos_block *block, scicos_flag flag)
{
    int     nBits     = GetNipar(block);
    int    *bits      = GetIparPtrs(block);
    double *rpar      = GetRparPtrs(block);
    double *u         = GetRealInPortPtrs(block, 1);
    double  threshold = rpar[0];
    int     i;

    switch (flag)
    {
        case Initialization:
            nodemcu_hal_init();
            for (i = 0; i < nBits; i++)
            {
                nodemcu_do_write((uint8_t)bits[i], 0);
            }
            break;

        case OutputUpdate:
            for (i = 0; i < nBits; i++)
            {
                nodemcu_do_write((uint8_t)bits[i], u[i] > threshold);
            }
            break;

        case Ending:
            for (i = 0; i < nBits; i++)
            {
                nodemcu_do_write((uint8_t)bits[i], 0);
            }
            break;

        default:
            break;
    }
}
