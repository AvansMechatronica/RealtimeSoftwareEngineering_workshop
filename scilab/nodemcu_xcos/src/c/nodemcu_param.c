///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_param.c - computational function voor blok NODEMCU_PARAM
//
// Een parameter met een naam die je op het board live kunt veranderen
// (vanuit Scilab met nodemcu_set / nodemcu_live, of in de seriële monitor
// met "set <naam> <waarde>"). In de simulatie op de pc is het gewoon de
// beginwaarde.
//
// Parameters (gezet door macros/NODEMCU_PARAM.sci):
//   ipar[0]       modus: 0 = constante (y = p), 1 = versterking (y = p * u)
//   ipar[1]       lengte n van de naam
//   ipar[2..n+1]  naam als ASCII-codes
//   rpar[0..2]    beginwaarde, minimum, maximum
//
// Revision: V0.1
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include <stdint.h>

#include "nodemcu_blocks.h"
#include "nodemcu_params.h"

void nodemcu_param(scicos_block *block, scicos_flag flag)
{
    int    *ipar = GetIparPtrs(block);
    double *rpar = GetRparPtrs(block);
    int     mode = ipar[0];
    double *y    = GetRealOutPortPtrs(block, 1);
    int     i;

    if (flag == Initialization)
    {
        char name[NODEMCU_PARAM_NAME_LEN];
        int  n = ipar[1];
        if (n > NODEMCU_PARAM_NAME_LEN - 1)
        {
            n = NODEMCU_PARAM_NAME_LEN - 1;
        }
        for (i = 0; i < n; i++)
        {
            name[i] = (char)ipar[2 + i];
        }
        name[n] = '\0';
        // index bewaren in de werkruimte van het blok (+1, zodat 0 "leeg" is)
        *block->work = (void *)(intptr_t)(nodemcu_param_register(name, rpar[0], rpar[1], rpar[2]) + 1);
    }

    if (flag == Initialization || flag == OutputUpdate || flag == ReInitialization)
    {
        int    idx = (int)(intptr_t)(*block->work) - 1;
        double p   = (idx >= 0) ? nodemcu_param_get(idx) : rpar[0];

        if (mode == 1)
        {
            double *u = GetRealInPortPtrs(block, 1);
            int     n = block->insz[0] * block->insz[block->nin];
            for (i = 0; i < n; i++)
            {
                y[i] = p * u[i];
            }
        }
        else
        {
            y[0] = p;
        }
    }
}
