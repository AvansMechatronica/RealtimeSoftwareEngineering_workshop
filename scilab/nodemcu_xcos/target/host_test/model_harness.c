// model_harness.c - draait het gegenereerde model (target/esp32/generated) op de
// pc met de simulatie-HAL en print de scope-uitgangen. Test de koppeling
// (xcos_model_glue.c) zonder board. Bouwen en draaien: ./run_tests.sh
#include <stdio.h>
#include "xcos_model_glue.h"
#include "nodemcu_target_config.h"
int main(void){
  int err = xcos_model_init(); printf("init %d\n", err);
  for (int k=0;k<3000;k++){
    err = xcos_model_step(k*HIL_CLOCK_PERIOD_S);
    if (err){ printf("step err %d at %d\n", err, k); return 1; }
    if (k%250==0 || k<5){ const double *o = xcos_model_outputs(); printf("k=%4d", k); for (int i = 0; i < HIL_N_OUT_TOTAL; i++) printf("  y%d=%.4f", i + 1, o[i]); printf("\n"); }
  }
  xcos_model_end(); printf("end ok\n"); return 0; }
