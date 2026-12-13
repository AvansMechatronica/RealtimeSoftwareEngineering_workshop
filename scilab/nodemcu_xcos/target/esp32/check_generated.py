# check_generated.py - PlatformIO pre-script
#
# Zorgt dat de door Xcos gegenereerde superblock-code (generated/<naam>.c)
# begint met #include "nodemcu_codegen_compat.h". nodemcu_prepare_target()
# doet dat zelf, maar een Scilab-sessie met een oude versie van de toolbox
# (macros/*.bin niet opnieuw gebouwd) slaat het over. Zonder die header crasht
# het model op de ESP32 bij de eerste stap (malloc(0) geeft NULL).
import os

Import("env")  # noqa: F821  (PlatformIO)

INCLUDE = '#include "nodemcu_codegen_compat.h"'
gendir = os.path.join(env.subst("$PROJECT_DIR"), "generated")  # noqa: F821

if os.path.isdir(gendir):
    for name in sorted(os.listdir(gendir)):
        if not name.endswith(".c") or name == "hil_model_data.c" or name.endswith(("_Cblocks.c", "_void_io.c")):
            continue
        path = os.path.join(gendir, name)
        with open(path, encoding="utf-8", errors="replace") as f:
            text = f.read()
        if INCLUDE in text or "Code_Generation toolbox of Xcos" not in text:
            continue
        with open(path, "w", encoding="utf-8") as f:
            f.write("/* toegevoegd door check_generated.py */\n" + INCLUDE + "\n" + text)
        print("check_generated.py: %s aangevuld met %s" % (name, INCLUDE))
