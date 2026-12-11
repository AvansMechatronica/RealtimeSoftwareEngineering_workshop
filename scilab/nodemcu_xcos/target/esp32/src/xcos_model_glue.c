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

// De superblock heeft één activatie-ingang en geen data-ingangen: alle I/O
// loopt via de NODEMCU_*-blokken. De data-UITgangen zijn de signalen die in
// Xcos naar de scopes gaan; die vangen we hier op.
extern int HIL_MODEL_NAME(scicos_block *block, int flag);

#ifndef HIL_N_OUT_PORTS
#define HIL_N_OUT_PORTS   0
#define HIL_OUT_SIZES     {0}
#define HIL_N_OUT_TOTAL   0
#endif

#define OUT_BUF_LEN   (HIL_N_OUT_TOTAL > 0 ? HIL_N_OUT_TOTAL : 1)
#define PORT_ARR_LEN  (HIL_N_OUT_PORTS > 0 ? HIL_N_OUT_PORTS : 1)

static double  outBuf[OUT_BUF_LEN];
static void   *outPtrs[PORT_ARR_LEN];
static int     outSz[3 * PORT_ARR_LEN];   // rijen | kolommen | type (scicos-indeling)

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
    static const int sizes[PORT_ARR_LEN] = HIL_OUT_SIZES;
    int i, offset = 0;

    memset(&modelBlock, 0, sizeof(modelBlock));
    memset(outBuf, 0, sizeof(outBuf));
    for (i = 0; i < HIL_N_OUT_PORTS; i++)
    {
        outPtrs[i] = &outBuf[offset];
        outSz[i] = sizes[i];                        // rijen
        outSz[HIL_N_OUT_PORTS + i] = 1;             // kolommen
        outSz[2 * HIL_N_OUT_PORTS + i] = 10;        // SCSREAL_N (double)
        offset += sizes[i];
    }
    modelBlock.nout   = HIL_N_OUT_PORTS;
    modelBlock.outsz  = outSz;
    modelBlock.outptr = outPtrs;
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

const double *xcos_model_outputs(void)
{
    return outBuf;
}

void xcos_model_end(void)
{
    (void)call_model(5);
}
