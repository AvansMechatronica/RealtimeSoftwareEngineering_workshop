///////////////////////////////////////////////////////////////////////////////
//
// xcos_model_glue.c
//
// Roept de door Xcos gegenereerde superblock-functie aan.
//
// De Xcos-codegeneratie ("Code generation" op een superblock) vervangt de
// superblock door een type-4 blok met computational function
// HIL_MODEL_NAME(scicos_block *, int flag). Wij roepen die hier aan met de
// standaard scicos-flags:
//   init : flag 4 (Initialization)
//   stap : flag 1 (OutputUpdate), daarna flag 2 (StateUpdate)
//   einde: flag 5 (Ending)
//
// TODO (bij eerste echte codegeneratie): controleer naam en signatuur van de
// gegenereerde functie en welke velden van scicos_block hij gebruikt
// (nevprt, work, ...). Pas dit bestand zo nodig aan; main.cpp blijft gelijk.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include <string.h>

#include "scicos_block4.h"
#include "nodemcu_target_config.h"
#include "xcos_model_glue.h"

// De superblock heeft geen data-poorten, alleen één activatie-ingang:
// alle I/O loopt via de NODEMCU_*-blokken binnen de superblock.
extern int HIL_MODEL_NAME(scicos_block *block, int flag);

// Gedeeld met scicos_rt_shim.c (get_scicos_time()).
double nodemcu_current_time = 0.0;

static scicos_block modelBlock;
static void        *modelWork = NULL;

static int call_model(int flag)
{
    return HIL_MODEL_NAME(&modelBlock, flag);
}

int xcos_model_init(void)
{
    memset(&modelBlock, 0, sizeof(modelBlock));
    modelBlock.nevprt = 1;          // geactiveerd via activatie-ingang 1
    modelBlock.work   = &modelWork;
    nodemcu_current_time = 0.0;
    return call_model(4);
}

int xcos_model_step(double t)
{
    int err;

    nodemcu_current_time = t;
    modelBlock.nevprt = 1;
    err = call_model(1);
    if (err == 0)
    {
        err = call_model(2);
    }
    return err;
}

void xcos_model_end(void)
{
    (void)call_model(5);
}
