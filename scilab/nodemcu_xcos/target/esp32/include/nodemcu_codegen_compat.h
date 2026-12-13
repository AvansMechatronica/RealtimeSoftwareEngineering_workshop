///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_codegen_compat.h
//
// Wordt door nodemcu_prepare_target() bovenaan generated/<naam>.c gezet.
//
// De Xcos-codegeneratie reserveert in flag 4 (Initialization) voor elk intern
// blok geheugen voor de in- en uitgangen, ook als een blok er 0 heeft:
//     if ((blk.insz = malloc(3*sizeof(int)*0)) == NULL) return 0;
// Op de pc (glibc) geeft malloc(0) een geldige pointer terug. Op de ESP32
// geeft malloc(0) NULL; de gegenereerde code stopt dan stil met de
// initialisatie (return 0 = "geen fout"), de rest van de blokken blijft
// ongevuld en de eerste modelstap crasht (Guru Meditation, StoreProhibited).
// Daarom hier malloc/calloc die bij 0 bytes toch een klein blok geven.
//
///////////////////////////////////////////////////////////////////////////////

#ifndef NODEMCU_CODEGEN_COMPAT_H
#define NODEMCU_CODEGEN_COMPAT_H

#include <stdlib.h>
#include <string.h>
#include <stdio.h>

static inline void *nodemcu_malloc_nz(size_t n)
{
    return malloc(n > 0 ? n : 1);
}

static inline void *nodemcu_calloc_nz(size_t n, size_t s)
{
    return calloc(n > 0 ? n : 1, s > 0 ? s : 1);
}

#define malloc(n)     nodemcu_malloc_nz(n)
#define calloc(n, s)  nodemcu_calloc_nz((n), (s))

#endif // NODEMCU_CODEGEN_COMPAT_H
