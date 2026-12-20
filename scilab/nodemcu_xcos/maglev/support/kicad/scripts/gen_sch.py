#!/usr/bin/env python3
"""Genereert maglev.kicad_sch (KiCad 7) voor de stroombron-driver van de zweefbal.

Elke pin krijgt een kort draadje met een netlabel of een voedingssymbool, zodat de
verbindingen eenduidig zijn. Netlijst = maglev_aansluitschema.py.
Gebruik: python3 gen_sch.py <uitvoermap>
"""
import copy, math, sys, uuid
from kiutils.schematic import Schematic
from kiutils.symbol import SymbolLib
from kiutils.items.schitems import (SchematicSymbol, LocalLabel, Connection, Text,
                                    SymbolProjectInstance, SymbolProjectPath)
from kiutils.items.common import Position, Property, Effects, Font, Justify, TitleBlock, PageSettings

OUT = sys.argv[1] if len(sys.argv) > 1 else '.'
PROJ = 'maglev'
SYMDIR = '/usr/share/kicad/symbols/'
U = lambda: str(uuid.uuid4())

# ---------------------------------------------------------------- bibliotheek
_libs = {}
def libsym(lib, name):
    if lib not in _libs:
        _libs[lib] = {s.entryName: s for s in SymbolLib.from_file(SYMDIR + lib + '.kicad_sym').symbols}
    s = _libs[lib][name]
    if s.extends:                       # afgeleid symbool platslaan
        base = copy.deepcopy(libsym(lib, s.extends))
        props = {p.key: p for p in s.properties}
        for p in base.properties:
            if p.key in props:
                p.value = props[p.key].value
        base.extends = None
        s = base
    s = copy.deepcopy(s)
    s.entryName = name
    for u in s.units:
        u.entryName = name
    s.libraryNickname = lib
    return s

sch = Schematic.create_new()
sch.version = 20230121
sch.generator = 'eeschema'
sch.uuid = U()
sch.paper = PageSettings(paperSize='A3')
sch.titleBlock = TitleBlock(title='Magnetische zweefbal - stroombron-driver', date='2026-12-20', revision='2',
                            company='RTSW-workshop',
                            comments={1: 'DAC0 -> 0..10 V  =>  I_spoel = 0,0425 A/V (0..0,43 A)',
                                      2: 'I_MEET (ADC4) = 5 ohm x I_spoel;  GND board en 12V-voeding doorverbonden'})
sch.sheetInstances = []
from kiutils.items.schitems import HierarchicalSheetInstance
sch.sheetInstances.append(HierarchicalSheetInstance(instancePath='/', page='1'))

_used = {}
def use(lib, name):
    key = lib + ':' + name
    if key not in _used:
        _used[key] = libsym(lib, name)
        sch.libSymbols.append(_used[key])
    return _used[key]

def eff(size=1.27, hide=False, just=None):
    e = Effects(font=Font(width=size, height=size), hide=hide)
    if just:
        e.justify = Justify(horizontally=just)
    return e

def rot(px, py, r):
    a = math.radians(r)
    return px * math.cos(a) - py * math.sin(a), px * math.sin(a) + py * math.cos(a)

def g(v):  # op 1,27-raster
    return round(v / 1.27) * 1.27

_pwr = [0]
def place(lib, name, ref, value, x, y, r=0, unit=1, fp='', ofs=None, pwr=False):
    x, y = round(x, 3), round(y, 3)
    s = use(lib, name)
    ss = SchematicSymbol(libraryNickname=lib, entryName=name, position=Position(x, y, r), unit=unit,
                         inBom=not pwr, onBoard=not pwr, uuid=U())
    hide_ref = pwr
    rx, ry = ofs if ofs else (3.0, -1.5)
    ss.properties = [
        Property(key='Reference', value=ref, id=0, position=Position(round(x + rx, 3), round(y + ry, 3), 0), effects=eff(hide=hide_ref, just='left')),
        Property(key='Value', value=value, id=1, position=Position(round(x + rx, 3), round(y + ry + 2.5, 3), 0), effects=eff(just='left')),
        Property(key='Footprint', value=fp, id=2, position=Position(x, y, 0), effects=eff(hide=True)),
        Property(key='Datasheet', value='', id=3, position=Position(x, y, 0), effects=eff(hide=True)),
    ]
    for u in s.units:
        for p in u.pins:
            ss.pins[p.number] = U()
    ss.instances = [SymbolProjectInstance(name=PROJ, paths=[SymbolProjectPath(sheetInstancePath='/' + sch.uuid, reference=ref, unit=unit)])]
    sch.schematicSymbols.append(ss)
    return ss

def pins_of(lib, name, unit):
    s = use(lib, name)
    out = {}
    for u in s.units:
        if u.unitId in (0, unit):
            for p in u.pins:
                out[p.number] = p
    return out

def wire(x1, y1, x2, y2):
    sch.graphicalItems.append(Connection(type='wire', points=[Position(x1, y1), Position(x2, y2)], uuid=U()))

def power(net, x, y, d):
    """voedingssymbool met de pin in (x,y); d = richting naar buiten (graden, scherm-ccw)."""
    _pwr[0] += 1
    if net == 'GND':
        r = (d - 270) % 360
    else:
        r = (d - 90) % 360
    ox, oy = {0: (2.5, 0), 90: (-2, -4), 180: (-6, 0), 270: (-2, 5)}[d]
    place('power', net, '#PWR%02d' % _pwr[0], net, x, y, r, pwr=True, ofs=(ox, oy - 2.5))

def label(net, x, y, d):
    lb = LocalLabel(text=net, position=Position(x, y, d), uuid=U(), effects=eff(just='left' if d in (0, 90) else 'right'))
    sch.labels.append(lb)

POWER = {'GND', '+12V', '+5V'}

def part(lib, name, ref, value, x, y, nets, r=0, unit=1, fp='', stub=2.54, ofs=None, upright=False):
    """plaatst een symbool en hangt aan elke pin een draadje + label/voedingssymbool."""
    place(lib, name, ref, value, x, y, r, unit, fp, ofs=ofs)
    pins = pins_of(lib, name, unit)
    for num, net in nets.items():
        p = pins[num]
        px, py = rot(p.position.X, p.position.Y, r)
        sx, sy = x + px, y - py                     # bibliotheek-y omhoog, schema-y omlaag
        d = (int(p.position.angle or 0) + r + 180) % 360
        if net is None:
            continue
        sx, sy = round(sx, 3), round(sy, 3)
        ex = sx + stub * round(math.cos(math.radians(d)))
        ey = sy - stub * round(math.sin(math.radians(d)))
        ex, ey = round(ex, 3), round(ey, 3)
        wire(sx, sy, ex, ey)
        if net in POWER and upright and d in (0, 180):
            up = 90 if net != 'GND' else 270
            ey2 = round(ey + (-2.54 if up == 90 else 2.54), 3)
            wire(ex, ey, ex, ey2)
            power(net, ex, ey2, up)
        elif net in POWER:
            power(net, ex, ey, d)
        else:
            label(net, ex, ey, d)

def note(txt, x, y, size=2.0):
    sch.texts.append(Text(text=txt.replace('\n', '\\n'), position=Position(x, y, 0), effects=eff(size, just='left'), uuid=U()))

# ---------------------------------------------------------------- footprints
FP_R = 'Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P7.62mm_Horizontal'
FP_PH = 'Connector_PinHeader_2.54mm:PinHeader_1x%02d_P2.54mm_Vertical'
FP_RS = 'Resistor_THT:R_Axial_Power_L25.0mm_W9.0mm_P27.94mm'
FP_C = 'Capacitor_THT:C_Disc_D5.0mm_W2.5mm_P5.00mm'
FP_CP = 'Capacitor_THT:CP_Radial_D10.0mm_P5.00mm'
FP_TB = 'TerminalBlock_Phoenix:TerminalBlock_Phoenix_MKDS-1,5-%d-5.08_1x%02d_P5.08mm_Horizontal'

# ---------------------------------------------------------------- schema
# 1. aansluiting RTSW-board
note('Aansluiting RTSW-board', 25, 40, 2.5)
part('Connector_Generic', 'Conn_01x05', 'J1', 'RTSW-board', 45, 60,
     {'1': 'DAC0', '2': 'I_MEET', '3': 'HALL1', '4': 'HALL2', '5': 'GND'},
     fp=FP_PH % 5, ofs=(4, -8), stub=7.62)
note('1 DAC 0  (0..10 V)\n2 ADC 4  (stroom)\n3 ADC 0  (H1)\n4 ADC 1  (H2)\n5 GND', 62, 56, 1.5)

# 2. hall-sensoren (op de spoel, via kabel)
note('Hall-sensoren SS49E (op de spoel)', 25, 95, 2.5)
part('Connector_Generic', 'Conn_01x03', 'J4', 'H1 onder spoel', 45, 110,
     {'1': '+5V', '2': 'GND', '3': 'HALL1'}, fp=FP_PH % 3, ofs=(4, -6), stub=7.62)
part('Connector_Generic', 'Conn_01x03', 'J5', 'H2 op spoel', 45, 140,
     {'1': '+5V', '2': 'GND', '3': 'HALL2'}, fp=FP_PH % 3, ofs=(4, -6), stub=7.62)
note('1 VCC  2 GND  3 OUT', 36, 152, 1.5)

# 3. voeding 12 V
note('Voeding 12 V / 2 A', 25, 175, 2.5)
part('Connector', 'Barrel_Jack', 'J3', 'DC-jack 12V', 40, 200, {'1': '+12V', '2': 'GND'},
     fp='Connector_BarrelJack:BarrelJack_Horizontal', ofs=(-6, -8), stub=7.62, upright=True)
part('Device', 'C_Polarized', 'C3', '1000u 25V', 75, 200, {'1': '+12V', '2': 'GND'}, fp=FP_CP)
part('Device', 'C', 'C4', '100n', 95, 200, {'1': '+12V', '2': 'GND'}, fp=FP_C)
# PWR_FLAGs voor ERC
for i, (net, x) in enumerate([('+12V', 115), ('GND', 130), ('+5V', 145)]):
    place('power', 'PWR_FLAG', '#FLG%02d' % (i + 1), 'PWR_FLAG', x, 195, 0, pwr=True, ofs=(-3, -5))
    wire(x, 195, x, 200)
    power(net, x, 200, 270)

# 3b. 5V-regelaar voor de hall-sensoren
note('5V-regelaar hall-sensoren', 175, 175, 2.5)
part('Regulator_Linear', 'L78L05_TO92', 'U2', '78L05', 202, 200, {'3': '+12V', '1': '+5V', '2': 'GND'},
     fp='Package_TO_SOT_THT:TO-92_Inline_Wide', ofs=(-4, -6), upright=True)
part('Device', 'C', 'C7', '100n', 180, 202, {'1': '+12V', '2': 'GND'}, fp=FP_C)
part('Device', 'C', 'C8', '1u', 225, 202, {'1': '+5V', '2': 'GND'}, fp=FP_C)

# 4. ingangsdeler
note('Ingangsdeler + beveiliging', 95, 40, 2.5)
part('Device', 'R', 'R1', '10k', 105, 60, {'1': 'DAC0', '2': 'VREF'}, fp=FP_R)
part('Device', 'R', 'R2', '2k7', 120, 60, {'1': 'VREF', '2': 'GND'}, fp=FP_R)
part('Device', 'C', 'C1', '10n', 135, 60, {'1': 'VREF', '2': 'GND'}, fp=FP_C)
part('Diode', '1N5822', 'D2', '1N5822', 152.4, 60, {'1': 'VREF', '2': 'GND'}, ofs=(-3, -5),
     fp='Diode_THT:D_DO-201AD_P12.70mm_Horizontal')
note('VREF = U_DAC x 2,7/12,7  (0..2,1 V)', 95, 80, 1.5)

# 5. stroomregelaar
note('Stroombron: LM358 + IRLZ44N', 175, 40, 2.5)
part('Amplifier_Operational', 'LM358', 'U1', 'LM358', 190, 60, {'3': 'VREF', '2': 'FB', '1': 'OPOUT'}, unit=1,
     fp='Package_DIP:DIP-8_W7.62mm', ofs=(0, -8))
part('Device', 'C', 'C2', '10n', 215, 60, {'1': 'FB', '2': 'OPOUT'}, fp=FP_C)
part('Device', 'R', 'R3', '150', 230, 60, {'1': 'OPOUT', '2': 'GATE'}, fp=FP_R)
part('Device', 'R', 'R4', '10k', 245, 60, {'1': 'GATE', '2': 'GND'}, fp=FP_R)
part('Transistor_FET', 'IRLZ44N', 'Q1', 'IRLZ44N', 265, 60, {'1': 'GATE', '2': 'DRAIN', '3': 'SRC'},
     fp='Package_TO_SOT_THT:TO-220-3_Vertical', ofs=(6, -1.5))
note('Q1 op koelblok', 262, 74, 1.5)

part('Device', 'R', 'R5', '1k', 190, 95, {'1': 'SRC', '2': 'FB'}, fp=FP_R)
part('Device', 'R', 'RS1', '5R 5W', 210, 95, {'1': 'SRC', '2': 'GND'}, fp=FP_RS)
part('Device', 'R', 'R6', '1k', 230, 95, {'1': 'SRC', '2': 'I_MEET'}, fp=FP_R)
part('Device', 'C', 'C5', '10n', 245, 95, {'1': 'I_MEET', '2': 'GND'}, fp=FP_C)
note('U(RS1) = VREF  =>  I = VREF / 5 ohm', 175, 112, 1.5)

# 6. spoel
note('Elektromagneet 12 V (~21 ohm)', 175, 130, 2.5)
part('Connector_Generic', 'Conn_01x02', 'J2', 'Spoel', 190, 150, {'1': '+12V', '2': 'DRAIN'},
     fp=FP_TB % (2, 2), ofs=(4, -5), stub=7.62)
part('Diode', '1N5822', 'D1', '1N5822', 220, 150, {'1': '+12V', '2': 'DRAIN'}, ofs=(-3, -5),
     fp='Diode_THT:D_DO-201AD_P12.70mm_Horizontal')
note('D1 = vrijloopdiode over de spoel', 175, 165, 1.5)

# 7. opamp-voeding en tweede helft
note('LM358 voeding / ongebruikte helft', 290, 40, 2.5)
part('Amplifier_Operational', 'LM358', 'U1', 'LM358', 305, 65, {'8': '+12V', '4': 'GND'}, unit=3, ofs=(3, -1.5))
part('Device', 'C', 'C6', '100n', 320, 65, {'1': '+12V', '2': 'GND'}, fp=FP_C)
part('Amplifier_Operational', 'LM358', 'U1', 'LM358', 305, 100, {'5': 'GND', '6': 'U1B', '7': 'U1B'}, unit=2, ofs=(0, -8))

# 8. montagegaten
note('Montagegaten M3', 290, 130, 2.5)
for i in range(4):
    place('Mechanical', 'MountingHole', 'H%d' % (i + 1), 'M3', 295 + i * 15, 145,
          fp='MountingHole:MountingHole_3.2mm_M3', ofs=(-3, 4))

sch.to_file(f'{OUT}/{PROJ}.kicad_sch')
print('ok')
