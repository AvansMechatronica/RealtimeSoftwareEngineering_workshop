#!/usr/bin/env python3
"""Maakt maglev.kicad_pcb uit de netlijst van maglev.kicad_sch (KiCad 7 pcbnew-API).

Stap 1 (deze file): footprints plaatsen, netten toewijzen, netklassen, omtrek, DSN-export.
Routeren gebeurt met Freerouting (zie maak_alles.sh), daarna finish_pcb.py.
Gebruik: python3 gen_pcb.py <map>
"""
import re, sys
import pcbnew

D = sys.argv[1] if len(sys.argv) > 1 else '.'
FPDIR = '/usr/share/kicad/footprints/'
W, H = 64.0, 50.0            # bordmaat [mm]
OX, OY = 100.0, 100.0        # oorsprong op het blad

def P(x, y):
    return pcbnew.VECTOR2I(pcbnew.FromMM(OX + x), pcbnew.FromMM(OY + y))

# ------------------------------------------------------------ netlijst lezen
net_txt = open(f'{D}/maglev.net').read()
comps = {}
for m in re.finditer(r'\(comp \(ref "([^"]+)"\)\s*\(value "([^"]*)"\)\s*\(footprint "([^"]*)"\)', net_txt):
    comps[m.group(1)] = (m.group(2), m.group(3))
padnet = {}
for m in re.finditer(r'\(net \(code "\d+"\) \(name "([^"]+)"\)(.*?)\)\s*\)\s*(?=\(net|\)\s*\)\s*$)', net_txt, re.S):
    name = m.group(1)
    for r, p in re.findall(r'\(ref "([^"]+)"\) \(pin "([^"]+)"', m.group(2)):
        padnet[(r, p)] = name

# ------------------------------------------------------------ plaatsing  (x, y, rotatie) van pad 1
PLACE = {
    'J3':  (14.0, 12.0, 0),     # DC-jack 12 V, opening aan de linkerrand
    'C3':  (20.0, 6.0, 0),
    'C4':  (30.0, 3.5, 0),
    'D1':  (30.0, 8.5, 0),      # vrijloopdiode
    'J2':  (53.0, 5.5, 180),    # spoel, schroefklem
    'Q1':  (50.0, 20.0, 270),   # MOSFET, koelblok naar de rechterrand
    'RS1':  (27.0, 41.5, 0),     # shunt 5 W
    'U1':  (24.0, 17.0, 0),
    'C6':  (36.0, 13.2, 0),
    'J1':  (3.0, 20.0, 0),      # RTSW-board, pin-header 1x05
    'R1':  (10.5, 20.7, 0),
    'R2':  (10.5, 23.8, 0),
    'C1':  (10.5, 26.9, 0),
    'D2':  (10.0, 31.8, 0),
    'R3':  (35.0, 17.0, 0),
    'R4':  (35.0, 20.5, 0),
    'R6':  (35.0, 24.0, 0),
    'C5':  (35.0, 27.5, 0),
    'C2':  (27.0, 28.0, 0),
    'R5':  (26.5, 31.5, 0),
    'U2':  (6.0, 37.8, 0),      # 78L05
    'C7':  (13.5, 37.3, 0),
    'C8':  (13.5, 40.8, 0),
    'J4':  (9.0, 46.0, 90),     # hall H1
    'J5':  (18.5, 46.0, 90),    # hall H2
}
HOLES = {'H1': (3.5, 3.5), 'H2': (W - 3.5, 3.5), 'H3': (3.5, H - 3.5), 'H4': (W - 3.5, H - 3.5)}

board = pcbnew.BOARD()
ds = board.GetDesignSettings()
ds.SetCopperLayerCount(2)

# netklassen
nets = {}
for n in sorted(set(padnet.values())):
    ni = pcbnew.NETINFO_ITEM(board, n)
    board.Add(ni)
    nets[n] = ni
ns = ds.m_NetSettings
dflt = ns.m_DefaultNetClass
dflt.SetClearance(pcbnew.FromMM(0.3)); dflt.SetTrackWidth(pcbnew.FromMM(0.4))
dflt.SetViaDiameter(pcbnew.FromMM(1.0)); dflt.SetViaDrill(pcbnew.FromMM(0.5))
pw = pcbnew.NETCLASS('Vermogen')
pw.SetClearance(pcbnew.FromMM(0.4)); pw.SetTrackWidth(pcbnew.FromMM(1.2))
pw.SetViaDiameter(pcbnew.FromMM(1.4)); pw.SetViaDrill(pcbnew.FromMM(0.8))
ns.m_NetClasses['Vermogen'] = pw
def load(fpid):
    lib, name = fpid.split(':')
    return pcbnew.FootprintLoad(FPDIR + lib + '.pretty', name)

for ref, (val, fpid) in sorted(comps.items()):
    fp = load(fpid)
    fp.SetReference(ref)
    fp.SetValue(val)
    fp.SetFPIDAsString(fpid) if hasattr(fp, 'SetFPIDAsString') else fp.SetFPID(pcbnew.LIB_ID(*fpid.split(':')))
    board.Add(fp)
    if ref in PLACE:
        x, y, r = PLACE[ref]
        fp.SetOrientationDegrees(r)
        fp.SetPosition(P(x, y))
        if ref == 'C3':
            fp.Reference().SetPosition(P(x - 2.2, y + 4.2))
    elif ref in HOLES:
        fp.SetPosition(P(*HOLES[ref]))
        fp.Reference().SetVisible(False)
        fp.Value().SetVisible(False)
    else:
        print('niet geplaatst:', ref)
    for pad in fp.Pads():
        n = padnet.get((ref, pad.GetNumber()))
        if n:
            pad.SetNet(nets[n])
        if ref in ('U1', 'U2', 'J1', 'J4', 'J5') and n == 'GND':   # kleine pads tussen sporen: volle aansluiting op GND-vlak
            pad.SetZoneConnection(pcbnew.ZONE_CONNECTION_FULL)

# omtrek met afgeronde hoeken
R = 3.0
def seg(a, b):
    s = pcbnew.PCB_SHAPE(board); s.SetShape(pcbnew.SHAPE_T_SEGMENT)
    s.SetStart(P(*a)); s.SetEnd(P(*b)); s.SetLayer(pcbnew.Edge_Cuts); s.SetWidth(pcbnew.FromMM(0.1)); board.Add(s)
def arc(c, start, ang):
    s = pcbnew.PCB_SHAPE(board); s.SetShape(pcbnew.SHAPE_T_ARC)
    s.SetCenter(P(*c)); s.SetStart(P(*start)); s.SetArcAngleAndEnd(pcbnew.EDA_ANGLE(ang, pcbnew.DEGREES_T))
    s.SetLayer(pcbnew.Edge_Cuts); s.SetWidth(pcbnew.FromMM(0.1)); board.Add(s)
seg((R, 0), (W - R, 0)); seg((W, R), (W, H - R)); seg((W - R, H), (R, H)); seg((0, H - R), (0, R))
arc((R, R), (0, R), 90); arc((W - R, R), (W - R, 0), 90); arc((W - R, H - R), (W, H - R), 90); arc((R, H - R), (R, H), 90)

# tekst op de print
def txt(s, x, y, size=1.5, layer=pcbnew.F_SilkS):
    t = pcbnew.PCB_TEXT(board); t.SetText(s); t.SetPosition(P(x, y)); t.SetLayer(layer)
    t.SetTextSize(pcbnew.VECTOR2I(pcbnew.FromMM(size), pcbnew.FromMM(size))); t.SetTextThickness(pcbnew.FromMM(size * 0.15))
    board.Add(t)
txt('MAGLEV v3', 42.0, 48.4, 1.0)
# pinnamen bij de pin-headers
for i, n in enumerate(['DAC0', 'ADC4', 'ADC0', 'ADC1', 'GND']):
    txt(n, PLACE['J1'][0] + 4.0, PLACE['J1'][1] + 2.54 * i, 0.8)
for x0, h in [(PLACE['J4'][0], 'H1'), (PLACE['J5'][0], 'H2')]:
    for i, n in enumerate(['5V', 'G', 'OUT']):
        txt(n, x0 + 2.54 * i, PLACE['J4'][1] - 2.2, 0.8)
    txt(h, x0 - 2.3, PLACE['J4'][1] + 2.6, 0.9)
# omtrek koelblok (TO-220 kit 20 x 14,5 x 9,5 mm) achter Q1
KX, KY = PLACE['Q1'][0] + 4.0, PLACE['Q1'][1] + 2.54 - 10.0
for a, c in [((KX, KY), (KX + 9.5, KY)), ((KX + 9.5, KY), (KX + 9.5, KY + 20)), ((KX + 9.5, KY + 20), (KX, KY + 20)), ((KX, KY + 20), (KX, KY))]:
    sh = pcbnew.PCB_SHAPE(board); sh.SetShape(pcbnew.SHAPE_T_SEGMENT); sh.SetStart(P(*a)); sh.SetEnd(P(*c))
    sh.SetLayer(pcbnew.F_SilkS); sh.SetWidth(pcbnew.FromMM(0.12)); board.Add(sh)
txt('koelblok', KX + 4.75, KY + 10, 1.0)

board.SetFileName(f'{D}/maglev.kicad_pcb')
pcbnew.SaveBoard(f'{D}/maglev.kicad_pcb', board)
print('opgeslagen')
