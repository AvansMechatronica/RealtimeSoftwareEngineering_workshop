#!/usr/bin/env python3
"""Leest de Freerouting-sessie (maglev.ses) in, legt GND-vlakken op beide lagen, vult ze,
draait DRC en slaat het bord op. Gebruik: python3 finish_pcb.py <map>"""
import sys
import pcbnew

D = sys.argv[1] if len(sys.argv) > 1 else '.'
b = pcbnew.LoadBoard(f'{D}/maglev.kicad_pcb')
ns = b.GetDesignSettings().m_NetSettings
pw = ns.m_NetClasses['Vermogen']
for n in ['+12V', 'GND', '/DRAIN', '/SRC']:
    b.FindNet(n).SetNetClass(pw)

def import_ses(path):
    """Sporen en vias uit een Specctra-sessie (Freerouting) op het bord zetten."""
    import re
    txt = open(path).read()
    res = 10000.0                                   # (resolution um 10) -> 1e-4 mm
    pt = lambda x, y: pcbnew.VECTOR2I(pcbnew.FromMM(int(x) / res), pcbnew.FromMM(-int(y) / res))
    body = txt[txt.index('(network_out'):]
    nets = [(m.start(), m.group(1)) for m in re.finditer(r'\(net\s+("[^"]+"|\S+)', body)]
    nets.append((len(body), None))
    nt = nv = 0
    for (a, name), (e, _) in zip(nets, nets[1:]):
        net = b.FindNet(name.strip('"'))
        chunk = body[a:e]
        for layer, w, coords in re.findall(r'\(path\s+(\S+)\s+(\d+)\s+([-\d\s]+)\)', chunk):
            c = coords.split()
            pts = [pt(c[i], c[i + 1]) for i in range(0, len(c), 2)]
            for p1, p2 in zip(pts, pts[1:]):
                t = pcbnew.PCB_TRACK(b)
                t.SetStart(p1); t.SetEnd(p2); t.SetWidth(pcbnew.FromMM(int(w) / res))
                t.SetLayer(b.GetLayerID(layer)); t.SetNet(net); b.Add(t); nt += 1
        for m in re.finditer(r'\(via\s+"?Via\[0-1\]_(\d+):(\d+)_um"?\s+(-?\d+)\s+(-?\d+)', chunk):
            v = pcbnew.PCB_VIA(b)
            v.SetPosition(pt(m.group(3), m.group(4)))
            v.SetWidth(pcbnew.FromMM(int(m.group(1)) / 1000)); v.SetDrill(pcbnew.FromMM(int(m.group(2)) / 1000))
            v.SetNet(net); b.Add(v); nv += 1
    print('sporen', nt, 'vias', nv)

for t in list(b.GetTracks()):
    b.Remove(t)
import_ses(f'{D}/maglev.ses')

# GND-vlak op beide lagen
bb = b.GetBoardEdgesBoundingBox()
gnd = b.FindNet('GND')
for layer in (pcbnew.F_Cu, pcbnew.B_Cu):
    z = pcbnew.ZONE(b)
    z.SetLayer(layer)
    z.SetNet(gnd)
    z.SetLocalClearance(pcbnew.FromMM(0.4))
    z.SetMinThickness(pcbnew.FromMM(0.3))
    z.SetPadConnection(pcbnew.ZONE_CONNECTION_THERMAL)
    z.SetThermalReliefGap(pcbnew.FromMM(0.4))
    z.SetThermalReliefSpokeWidth(pcbnew.FromMM(0.6))
    z.SetIsFilled(False)
    ol = z.Outline()
    ol.NewOutline()
    for x, y in [(bb.GetLeft(), bb.GetTop()), (bb.GetRight(), bb.GetTop()),
                 (bb.GetRight(), bb.GetBottom()), (bb.GetLeft(), bb.GetBottom())]:
        ol.Append(x, y)
    z.SetZoneName('GND_' + ('F' if layer == pcbnew.F_Cu else 'B'))
    b.Add(z)

pcbnew.ZONE_FILLER(b).Fill(b.Zones())
pcbnew.SaveBoard(f'{D}/maglev.kicad_pcb', b)
ok = pcbnew.WriteDRCReport(b, f'{D}/maglev_drc.rpt', pcbnew.EDA_UNITS_MILLIMETRES, True)
print('DRC-rapport:', ok)
