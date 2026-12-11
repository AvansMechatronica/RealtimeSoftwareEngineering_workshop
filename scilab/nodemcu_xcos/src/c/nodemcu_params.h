///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_params.h
//
// Tabel met live instelbare parameters (blok NODEMCU_PARAM). Op het board
// past de seriële commando-afhandeling in main.cpp de waarden aan
// ("set Kp 0.5"); de modeltaak leest ze bij elke stap. Waarden zijn float,
// zodat lezen en schrijven op de ESP32 atomair is.
//
// Revision: V0.1
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#ifndef NODEMCU_PARAMS_H
#define NODEMCU_PARAMS_H

#ifdef __cplusplus
extern "C" {
#endif

#define NODEMCU_MAX_PARAMS      16
#define NODEMCU_PARAM_NAME_LEN  16      // inclusief afsluitende 0

// registreren (bij Initialization); bestaat de naam al, dan wordt dezelfde
// plaats hergebruikt. Geeft de index terug, of -1 als de tabel vol is.
int         nodemcu_param_register(const char *name, double init, double min, double max);

double      nodemcu_param_get(int index);

// waarde zetten op naam; wordt begrensd op [min, max].
// Geeft 0 terug als het gelukt is (applied = toegepaste waarde), -1 als de
// naam onbekend is.
int         nodemcu_param_set(const char *name, double value, double *applied);

int         nodemcu_param_count(void);
const char *nodemcu_param_name(int index);
double      nodemcu_param_min(int index);
double      nodemcu_param_max(int index);

#ifdef __cplusplus
}
#endif

#endif // NODEMCU_PARAMS_H
