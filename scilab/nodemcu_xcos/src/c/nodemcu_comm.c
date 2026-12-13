///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_comm.c - computational function voor blok NODEMCU_COMM
//
// NODEMCU_COMM is een configuratieblok (live verbinding: USB, WiFi-netwerk of
// hotspot). Het rekent niets; nodemcu_prepare_target() leest de instellingen
// uit het diagram. Deze lege functie bestaat alleen omdat Xcos voor elk blok
// een computational function verwacht.
//
// Revision: V0.1
// Modified: 13-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include "nodemcu_blocks.h"

void nodemcu_comm(scicos_block *block, scicos_flag flag)
{
    (void)block;
    (void)flag;
}
