///////////////////////////////////////////////////////////////////////////////
//
// hil_model_data.h
//
// Parameters en begintoestand van het uit Xcos gegenereerde superblock-blok.
// De waarden staan in generated/hil_model_data.c, geschreven door
// nodemcu_prepare_target() uit <naam>_c.sci.
//
// Revision: V0.2
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#ifndef HIL_MODEL_DATA_H
#define HIL_MODEL_DATA_H

#ifdef __cplusplus
extern "C" {
#endif

extern double HIL_RPAR[];
extern int    HIL_IPAR[];
extern double HIL_Z[];          // discrete toestand + werkruimte van de blokken
extern const int HIL_NRPAR;
extern const int HIL_NIPAR;
extern const int HIL_NZ;

extern const int HIL_OZ_N;      // object-toestanden (o.a. buffers van de links)
extern void *HIL_OZ_PTR[];
extern int   HIL_OZ_SZ[];       // eerst N x rijen, dan N x kolommen
extern int   HIL_OZ_TYP[];

extern const int HIL_OPAR_N;    // object-parameters (bijv. constanten)
extern void *HIL_OPAR_PTR[];
extern int   HIL_OPAR_SZ[];
extern int   HIL_OPAR_TYP[];

#ifdef __cplusplus
}
#endif

#endif // HIL_MODEL_DATA_H
