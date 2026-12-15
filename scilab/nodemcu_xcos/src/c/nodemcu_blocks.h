///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_blocks.h
//
// Prototypes van de Xcos computational functions (type 4) van de
// NodeMCU-HIL-bibliotheek. Dezelfde bronbestanden worden gecompileerd:
//   - op de pc, door builder.sce (gelinkt met nodemcu_hal_sim.c), en
//   - op de ESP32, door PlatformIO in target/esp32 (met nodemcu_hal_esp32.cpp).
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#ifndef NODEMCU_BLOCKS_H
#define NODEMCU_BLOCKS_H

#include "scicos_block4.h"

#ifdef __cplusplus
extern "C" {
#endif

void nodemcu_adc(scicos_block *block, scicos_flag flag);
void nodemcu_dac(scicos_block *block, scicos_flag flag);
void nodemcu_enc(scicos_block *block, scicos_flag flag);
void nodemcu_di (scicos_block *block, scicos_flag flag);
void nodemcu_do (scicos_block *block, scicos_flag flag);
void nodemcu_pwm(scicos_block *block, scicos_flag flag);
void nodemcu_hbridge(scicos_block *block, scicos_flag flag);
void nodemcu_gen(scicos_block *block, scicos_flag flag);
void nodemcu_param(scicos_block *block, scicos_flag flag);
void nodemcu_comm(scicos_block *block, scicos_flag flag);

#ifdef __cplusplus
}
#endif

#endif // NODEMCU_BLOCKS_H
