#!/bin/bash
# Bouwt het hele KiCad-project opnieuw: schema -> netlijst -> PCB -> Freerouting -> GND-vlak -> DRC -> fabricage.
# Vereist: KiCad 7 (kicad-cli + pcbnew-python), pip kiutils, Java 17+, freerouting-1.9.0.jar, xvfb-run.
set -e
D=${1:-.}; FR=${FR:-freerouting-1.9.0.jar}; S=$(dirname "$0")
python3 $S/gen_sch.py $D
python3 $S/gen_pro.py $D
kicad-cli sch export netlist -o $D/maglev.net $D/maglev.kicad_sch
python3 $S/gen_pcb.py $D
python3 - "$D" <<'P'
import sys, re, pcbnew
D = sys.argv[1]
b = pcbnew.LoadBoard(f'{D}/maglev.kicad_pcb')
pcbnew.ExportSpecctraDSN(b, f'{D}/maglev.dsn')
s = open(f'{D}/maglev.dsn').read()
pw = ['+12V', '/DRAIN', '/SRC', 'GND']           # netklasse Vermogen (1,2 mm)
m = re.search(r'\(class kicad_default ""([^(]*)', s)
s = s[:m.start(1)] + ' ' + ' '.join(n for n in m.group(1).split() if n not in pw) + '\n      ' + s[m.end(1):]
s = s.replace('(class Vermogen\n', '(class Vermogen ' + ' '.join(pw) + '\n', 1)
open(f'{D}/maglev.dsn', 'w').write(s)
P
xvfb-run -a java -jar $FR -de $D/maglev.dsn -do $D/maglev.ses -mp 30 > $D/freerouting.log 2>&1
python3 $S/finish_pcb.py $D
