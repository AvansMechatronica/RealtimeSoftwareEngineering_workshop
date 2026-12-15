///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_pwm.c - computational function voor blok NODEMCU_PWM
//
// PWM op digitale uitgangen, één richting: lamp, of motor via een MOSFET-module.
//
// Parameters (gezet door macros/NODEMCU_PWM.sci):
//   ipar[0..n-1]  uitgangsbits (0..5 -> GPIO 25,26,27,14,12,13)
//   rpar[0]       ingangswaarde die bij 100 % hoort
//   rpar[1]       PWM-frequentie [Hz]
//   rpar[2]       maximale duty cycle (0..1)
//
// Ingang 1: [n x 1] double; duty = ingang / rpar[0], begrensd op 0..rpar[2]
//
// Bij flag Ending gaan de uitgangen laag (veilige toestand).
//
// Revision: V0.1
// Modified: 15-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include "nodemcu_blocks.h"
#include "nodemcu_hal.h"

void nodemcu_pwm(scicos_block *block, scicos_flag flag)
{
    int     nBits = GetNipar(block);
    int    *bits  = GetIparPtrs(block);
    double *rpar  = GetRparPtrs(block);
    double *u     = GetRealInPortPtrs(block, 1);
    int     i;

    switch (flag)
    {
        case Initialization:
            nodemcu_hal_init();
            for (i = 0; i < nBits; i++)
            {
                nodemcu_pwm_init((uint8_t)bits[i], rpar[1], rpar[2]);
            }
            break;

        case OutputUpdate:
            for (i = 0; i < nBits; i++)
            {
                nodemcu_pwm_write((uint8_t)bits[i], u[i] / rpar[0]);
            }
            break;

        case Ending:
            for (i = 0; i < nBits; i++)
            {
                nodemcu_pwm_write((uint8_t)bits[i], 0.0);
            }
            break;

        default:
            break;
    }
}
