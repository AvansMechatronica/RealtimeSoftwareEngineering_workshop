///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_gen.c - computational function voor blok NODEMCU_GEN
//
// Signaalgenerator op de klok. De fase loopt per activatie (klokflank) op
// met f * T, met T de klokperiode. Zo is de golfvorm op de pc en op het
// board gelijk, zonder afhankelijkheid van de simulatietijd.
// Gebruikt geen hardware.
//
// Parameters (gezet door macros/NODEMCU_GEN.sci):
//   ipar[0]  golfvorm: 1 = sinus, 2 = blok, 3 = driehoek, 4 = zaagtand
//   rpar[0]  amplitude [V]
//   rpar[1]  frequentie [Hz]
//   rpar[2]  offset [V]
//   rpar[3]  beginfase [perioden, 0..1]
//   rpar[4]  klokperiode T [s]
// Toestand:
//   z[0]     fase [perioden, 0..1)
//
// Uitgang 1: [1 x 1] double
//
// Revision: V0.2
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include <math.h>

#include "nodemcu_blocks.h"

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

void nodemcu_gen(scicos_block *block, scicos_flag flag)
{
    int    *ipar   = GetIparPtrs(block);
    double *rpar   = GetRparPtrs(block);
    double *z      = block->z;
    double *y      = GetRealOutPortPtrs(block, 1);
    int     shape  = ipar[0];
    double  A      = rpar[0];
    double  f      = rpar[1];
    double  offset = rpar[2];
    double  phase0 = rpar[3];
    double  T      = rpar[4];
    double  frac, v;

    switch (flag)
    {
        case Initialization:
            z[0] = phase0 - floor(phase0);
            /* fall through: beginwaarde op de uitgang zetten */
        case OutputUpdate:
            frac = z[0];
            switch (shape)
            {
                case 2:     // blok
                    v = (frac < 0.5) ? A : -A;
                    break;
                case 3:     // driehoek, begint op -A
                    v = (frac < 0.5) ? (-A + 4.0 * A * frac) : (3.0 * A - 4.0 * A * frac);
                    break;
                case 4:     // zaagtand van -A naar +A
                    v = -A + 2.0 * A * frac;
                    break;
                default:    // sinus
                    v = A * sin(2.0 * M_PI * frac);
                    break;
            }
            y[0] = v + offset;
            break;

        case StateUpdate:
            z[0] += f * T;
            z[0] -= floor(z[0]);
            break;

        default:
            break;
    }
}
