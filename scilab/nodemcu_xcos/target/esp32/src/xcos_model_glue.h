///////////////////////////////////////////////////////////////////////////////
//
// xcos_model_glue.h
//
// Vaste interface tussen main.cpp en de door Xcos gegenereerde modelcode.
// main.cpp kent alleen deze drie functies; xcos_model_glue.c vertaalt ze naar
// de aanroepen van de gegenereerde superblock-functie.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#ifndef XCOS_MODEL_GLUE_H
#define XCOS_MODEL_GLUE_H

#ifdef __cplusplus
extern "C" {
#endif

int  xcos_model_init(void);       // 0 = ok
int  xcos_model_step(double t);   // één activatie (= één klok-interrupt), 0 = ok
void xcos_model_end(void);

// Uitgangen van de superblock na de laatste stap, achter elkaar per poort
// (HIL_N_OUT_TOTAL waarden). Dit zijn de signalen die in Xcos op de scopes
// staan; main.cpp streamt ze naar de seriële poort.
const double *xcos_model_outputs(void);

#ifdef __cplusplus
}
#endif

#endif // XCOS_MODEL_GLUE_H
