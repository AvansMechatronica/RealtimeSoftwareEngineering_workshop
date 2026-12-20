///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_hbridge.c - computational function voor blok NODEMCU_HBRIDGE
//
// Motor in twee richtingen via een H-brug op de digitale uitgangen.
//
// Parameters (gezet door macros/NODEMCU_HBRIDGE.sci):
//   ipar[0]       type: 1 = EN/IN1/IN2 (L298N), 2 = IN1/IN2 (IBT-4),
//                 3 = RPWM/LPWM/EN (IBT-2, BTS7960)
//   ipar[1..]     uitgangsbits: [EN IN1 IN2] bij type 1, [IN1 IN2] bij type 2,
//                 [RPWM LPWM EN] bij type 3
//   rpar[0]       ingangswaarde die bij 100 % hoort
//   rpar[1]       PWM-frequentie [Hz]
//   rpar[2]       maximale duty cycle (0..1)
//
// Ingang 1: double; snelheid = ingang / rpar[0], begrensd op -rpar[2]..rpar[2].
//           Het teken bepaalt de draairichting.
//
// Bij flag Ending gaan alle uitgangen van de brug laag (veilige toestand).
//
// Revision: V0.2
// Modified: 20-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include "nodemcu_blocks.h"
#include "nodemcu_hal.h"

void nodemcu_hbridge(scicos_block *block, scicos_flag flag)
{
    int    *ipar     = GetIparPtrs(block);
    int    *bits     = &ipar[1];
    double *rpar     = GetRparPtrs(block);
    double *u        = GetRealInPortPtrs(block, 1);
    uint8_t firstBit = (uint8_t)bits[0];

    switch (flag)
    {
        case Initialization:
            nodemcu_hal_init();
            nodemcu_hbridge_init(ipar[0], bits, rpar[1], rpar[2]);
            break;

        case OutputUpdate:
            nodemcu_hbridge_write(firstBit, u[0] / rpar[0]);
            break;

        case Ending:
            nodemcu_hbridge_write(firstBit, 0.0);
            break;

        default:
            break;
    }
}
