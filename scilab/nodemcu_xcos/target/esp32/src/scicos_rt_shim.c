///////////////////////////////////////////////////////////////////////////////
//
// scicos_rt_shim.c
//
// Minimale vervanging van de scicos-runtimefuncties die gegenereerde code en
// computational functions aanroepen. Op de pc komen deze uit libscicos; op
// de ESP32 is die bibliotheek er niet.
//
// Alle functies zijn "weak": als de gegenereerde code zelf een versie
// meebrengt, wint die.
//
// TODO (bij eerste echte codegeneratie): na een linkerfout "undefined
// reference to ..." de ontbrekende functie hier toevoegen.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include <stdlib.h>
#include <stdio.h>

extern double nodemcu_current_time;     // xcos_model_glue.c

static int blockError = 0;

__attribute__((weak)) double get_scicos_time(void)
{
    return nodemcu_current_time;
}

__attribute__((weak)) void set_block_error(int err)
{
    blockError = err;
}

__attribute__((weak)) int get_block_error(void)
{
    return blockError;
}

__attribute__((weak)) int get_phase_simulation(void)
{
    return 1;   // discrete fase; zero-crossings worden niet ondersteund
}

__attribute__((weak)) void do_cold_restart(void)
{
}

__attribute__((weak)) void *scicos_malloc(size_t size)
{
    // Alleen tijdens Initialization gebruiken, nooit in de realtime-stap!
    return malloc(size > 0 ? size : 1);   // malloc(0) geeft op de ESP32 NULL
}

__attribute__((weak)) void scicos_free(void *p)
{
    free(p);
}

__attribute__((weak)) void scicos_print(const char *msg)
{
    printf("%s", msg);
}
