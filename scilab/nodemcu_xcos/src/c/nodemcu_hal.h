///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_hal.h
//
// Hardware Abstraction Layer (HAL) tussen de Xcos-computational functions en
// de hardware van het RTSW-board (ESP32 + MCP3208 + MCP4922 + LS7366R + DIO).
//
// De computational functions (nodemcu_*.c) praten ALLEEN met deze C-interface.
// Er zijn twee implementaties:
//
//   nodemcu_hal_sim.c          host (Scilab/Xcos-simulatie op de pc),
//                              geen hardware, eenvoudige loopback-model
//   target/esp32/src/
//     nodemcu_hal_esp32.cpp    ESP32, gebruikt workspace/libraries
//                              (adc_lib, dac_lib, qc_lib, dio_lib, pwm_lib, spi_lib)
//
// Een derde implementatie (bijv. host-side HIL via de seriele poort) kan later
// worden toegevoegd zonder de blokken aan te passen.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#ifndef NODEMCU_HAL_H
#define NODEMCU_HAL_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

///////////////////////////////////////////////////////////////////////////////
// Bereiken, gelijk aan de definities in workspace/libraries

#define NODEMCU_ADC_N_CHANNELS   8   // MCP3208: ch 0..3 = -10..+10 V, ch 4..7 = 0..2.5 V
#define NODEMCU_DAC_N_CHANNELS   4   // 2x MCP4922: -10..+10 V
#define NODEMCU_QC_N_CHANNELS    2   // LS7366R quadrature counters
#define NODEMCU_DI_N_BITS        6   // GPIO 36,39,34,35,32,33
#define NODEMCU_DO_N_BITS        6   // GPIO 25,26,27,14,12,13

#define NODEMCU_HBRIDGE_EN_IN_IN 1   // L298N: bits [EN IN1 IN2]
#define NODEMCU_HBRIDGE_IN_IN    2   // IBT-4: bits [IN1 IN2]
#define NODEMCU_HBRIDGE_IN_IN_EN 3   // IBT-2: bits [RPWM LPWM EN]

#define NODEMCU_DAC_MIN_VOLTAGE  (-10.0)
#define NODEMCU_DAC_MAX_VOLTAGE  (+10.0)

///////////////////////////////////////////////////////////////////////////////
// Initialisatie
//
// nodemcu_hal_init() mag vaker worden aangeroepen (elk blok roept hem aan bij
// flag Initialization); alleen de eerste aanroep initialiseert de hardware.

void    nodemcu_hal_init(void);

///////////////////////////////////////////////////////////////////////////////
// Analoge ingangen / uitgangen

double  nodemcu_adc_read_voltage(uint8_t channel);
void    nodemcu_dac_set_voltage(uint8_t channel, double voltage);

///////////////////////////////////////////////////////////////////////////////
// Quadrature counters (encoders)

void    nodemcu_qc_clear(uint8_t channel);
int32_t nodemcu_qc_read(uint8_t channel);

///////////////////////////////////////////////////////////////////////////////
// Digitale ingangen / uitgangen

int     nodemcu_di_read(uint8_t bit);              // 0 of 1
void    nodemcu_do_write(uint8_t bit, int value);  // value != 0 -> hoog

///////////////////////////////////////////////////////////////////////////////
// PWM op digitale uitgangen. Een bit dat als PWM is geïnitialiseerd, mag niet
// ook met nodemcu_do_write() worden aangestuurd. Mislukt de initialisatie, dan
// blijft de uitgang laag en meldt het board dat op de seriële poort.
//
// Een H-brug wordt na nodemcu_hbridge_init() aangeduid met zijn eerste bit.

void    nodemcu_pwm_init(uint8_t bit, double frequency, double maxDuty);
void    nodemcu_pwm_write(uint8_t bit, double duty);              // 0..1
void    nodemcu_hbridge_init(int type, const int *bits, double frequency, double maxDuty);
void    nodemcu_hbridge_write(uint8_t firstBit, double speed);    // -1..+1

///////////////////////////////////////////////////////////////////////////////
// Veilige toestand: alle DAC-uitgangen 0 V, alle digitale uitgangen en PWM laag.
// Wordt aangeroepen bij flag Ending en bij een overrun op het target.

void    nodemcu_hal_safe_state(void);

#ifdef __cplusplus
}
#endif

#endif // NODEMCU_HAL_H
