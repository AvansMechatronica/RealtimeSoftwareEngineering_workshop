#!/bin/bash
# run_tests.sh - pc-tests voor het ESP32-target
#
#  1. compare_std_blocks: eigen standaardblokken vs. Scilab (vereist Scilab)
#  2. model_harness:      gegenereerd model + koppeling op de pc, met de
#                         simulatie-HAL (vereist nodemcu_prepare_target eerst)
#
# Gebruik: SCILAB=~/scilab ./run_tests.sh
# Windows: in Git Bash of MSYS2 met gcc; deel 1 wordt dan overgeslagen.
set -e
cd "$(dirname "$0")"
SCILAB=${SCILAB:-$HOME/scilab}
T=../esp32
OUT=$(mktemp -d)
LIBS="-L$SCILAB/lib/scilab -Wl,--allow-shlib-undefined -Wl,-rpath,$SCILAB/lib/scilab:$SCILAB/lib/thirdparty -lsciscicos_blocks-cli -lscilab-cli"

echo "== 1. standaardblokken vergelijken met Scilab"
if [ -f "$SCILAB/lib/scilab/libsciscicos_blocks-cli.so" ]; then
    echo 'double nodemcu_current_time = 0;' > "$OUT/tglob.c"
    gcc -Wall -Wno-unused -DNM_STD_TEST -I$T/include compare_std_blocks.c "$OUT/tglob.c" \
        $T/src/scicos_std_blocks.c $T/src/scicos_rt_shim.c $LIBS -lm -o "$OUT/compare"
    "$OUT/compare" | tail -5
else
    echo "   overgeslagen: Scilab-bibliotheek niet gevonden in $SCILAB/lib/scilab"
    echo "   (alleen op Linux; zet SCILAB=<map van Scilab>)"
fi

echo "== 2. gegenereerd model op de pc (simulatie-HAL)"
if ! ls $T/generated/*.c > /dev/null 2>&1; then
    echo "   overgeslagen: voer eerst nodemcu_prepare_target() uit"
    exit 0
fi
gcc -Wall -Wno-unused -I$T/include -I$T/src -I../../src/c model_harness.c \
    $T/generated/*.c ../../src/c/*.c $T/src/xcos_model_glue.c $T/src/scicos_rt_shim.c \
    $T/src/scicos_std_blocks.c -lm -o "$OUT/harness"
"$OUT/harness"
rm -rf "$OUT"
