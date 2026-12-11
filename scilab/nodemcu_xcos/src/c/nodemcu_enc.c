///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_enc.c - computational function voor blok NODEMCU_ENC
//
// Parameters (gezet door macros/NODEMCU_ENC.sci):
//   ipar[0]   quadrature-counter kanaal (0..1)
//   ipar[1]   1 = teller op 0 zetten bij start, 0 = niet
//   rpar[0]   schaalfactor (bijv. 2*pi/(4*pulsen_per_omw) voor radialen)
//
// Uitgang 1: [1 x 1] double, positie = telwaarde * schaalfactor
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include "nodemcu_blocks.h"
#include "nodemcu_hal.h"

void nodemcu_enc(scicos_block *block, scicos_flag flag)
{
    int    *ipar    = GetIparPtrs(block);
    double *rpar    = GetRparPtrs(block);
    double *y       = GetRealOutPortPtrs(block, 1);
    uint8_t channel = (uint8_t)ipar[0];
    int     reset   = ipar[1];
    double  scale   = rpar[0];

    switch (flag)
    {
        case Initialization:
            nodemcu_hal_init();
            if (reset)
            {
                nodemcu_qc_clear(channel);
            }
            y[0] = 0.0;
            break;

        case OutputUpdate:
            y[0] = (double)nodemcu_qc_read(channel) * scale;
            break;

        default:
            break;
    }
}
