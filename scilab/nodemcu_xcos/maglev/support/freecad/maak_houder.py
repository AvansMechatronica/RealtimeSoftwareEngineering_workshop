"""Maakt magneethouder.FCStd: standaard voor de elektromagneet van de zweefbal.

Alle maten staan in het rekenblad 'Maten' in het FreeCAD-bestand; pas ze daar aan
en druk op F5 (herberekenen). Dit script is alleen nodig om het bestand opnieuw op te bouwen.
Gebruik: freecadcmd maak_houder.py   (uitvoermap: omgevingsvariabele UIT, anders de huidige map)

Assen: z = 0 is de bovenkant van de basisplaat, het printbeen staat op +x.
"""
import os
import FreeCAD as App
import Draft
V, Rot = App.Vector, App.Rotation

UIT = os.environ.get('UIT', os.getcwd())
doc = App.newDocument('magneethouder')

# ------------------------------------------------------------------ rekenblad
MATEN = [
    # alias, waarde, toelichting
    ('# Magneet',),
    ('magneet_d', '=40 mm', 'diameter elektromagneet'),
    ('magneet_h', '=20 mm', 'hoogte elektromagneet'),
    ('magneet_z', '=100 mm', 'onderkant magneet boven de basisplaat'),
    ('draad_d', '=10 mm', 'diameter draaduitvoer, halverwege de magneethoogte'),
    ('draad_speling', '=1 mm', 'extra breedte uitsparing'),
    ('magneet_speling', '=0.8 mm', 'speling op de diameter'),
    ('# Basisplaat',),
    ('basis_d', '=120 mm', 'diameter'),
    ('basis_t', '=6 mm', 'dikte'),
    ('# Houderring en deksel',),
    ('ring_wand', '=3.6 mm', 'wanddikte ring'),
    ('rand_t', '=2 mm', 'dikte rand onder de magneet'),
    ('rand_b', '=2 mm', 'breedte rand: zover steekt hij onder de magneet'),
    ('rand_speling', '=0.5 mm', 'ruimte tussen magneet en rand'),
    ('deksel_t', '=5 mm', 'dikte deksel'),
    ('oor_b', '=20 mm', 'breedte bevestigingsoor'),
    ('oor_r', '=45 mm', 'buitenstraal oor'),
    ('dekselschroef_r', '=27.5 mm', 'steekstraal dekselschroeven'),
    ('# Benen',),
    ('been_b', '=14 mm', 'breedte'),
    ('been_t', '=9 mm', 'dikte van de boog'),
    ('voet_r', '=49 mm', 'straal hart been onderaan'),
    ('top_r', '=32 mm', 'straal hart been bovenaan'),
    ('boog_z', '=40 mm', 'hoogte waar het been het verst naar buiten staat'),
    ('voet_l', '=20 mm', 'lengte voet'),
    ('top_l', '=15 mm', 'lengte bovenkant'),
    ('verzonken_voet', '=1.5 mm', 'diepte voet in basisplaat'),
    ('pas', '=0.4 mm', 'speling van de uitsparingen (totaal)'),
    ('# Print (maglev.kicad_pcb v3)',),
    ('pcb_b', '=64 mm', 'breedte print'),
    ('pcb_h', '=50 mm', 'hoogte print'),
    ('gat_dx', '=57 mm', 'gatafstand horizontaal'),
    ('gat_dz', '=43 mm', 'gatafstand verticaal'),
    ('pcb_z', '=47 mm', 'hoogte hart print'),
    ('vlak_r', '=66 mm', 'straal montagevlak op het printbeen'),
    ('plaat_t', '=3 mm', 'dikte printplaatdrager'),
    ('afstandsbus', '=5 mm', 'hoogte afstandsbussen'),
    ('drager_dz', '=30 mm', 'afstand schroeven drager'),
    ('# Schroeven',),
    ('schroef', '=2.9 mm', 'doorlaatgat M2,5'),
    ('kop_d', '=5.6 mm', 'verzonken gat voor de schroefkop'),
    ('kop_t', '=2.6 mm', 'diepte verzonken gat'),
    ('moer', '=5.3 mm', 'sleutelwijdte moergleuf'),
    ('moer_t', '=2.4 mm', 'hoogte moergleuf'),
    ('m5', '=5.5 mm', 'doorlaatgat M5'),
    ('# Hall-sensoren H1 (onder) en H2 (boven)',),
    ('hall_b', '=4.5 mm', 'breedte uitsparing sensor'),
    ('hall_l', '=3.4 mm', 'lengte uitsparing sensor'),
    ('hall_vloer', '=0.6 mm', 'bodem onder H1'),
    ('hall_diep', '=1.9 mm', 'diepte uitsparing H2 in het deksel'),
    ('hall2_r', '=10 mm', 'afstand H2 tot het midden'),
    ('poot_b', '=3.6 mm', 'breedte goot bij de pootjes'),
    ('goot_b', '=5.4 mm', 'breedte goot voor drie draden'),
    ('brug_b', '=9 mm', 'breedte brug voor H1'),
    ('# Berekend (niet aanpassen)',),
    ('boring_r', '=(magneet_d + magneet_speling) / 2', 'binnenstraal ring'),
    ('ring_r', '=boring_r + ring_wand', 'buitenstraal ring'),
    ('ring_top', '=magneet_z + magneet_h', 'bovenkant ring'),
    ('ring_onder', '=magneet_z - rand_speling - rand_t', 'onderkant houderring'),
    ('oor_t', '=magneet_h / 2 - (draad_d + draad_speling) / 2', 'dikte oor: tot onderkant uitsparing'),
    ('boog_x', '=(voet_r^2 - top_r^2 + boog_z^2 - (magneet_z - boog_z)^2) / (2 * (voet_r - top_r))', 'middelpunt boog'),
    ('boog_r', '=sqrt((voet_r - boog_x)^2 + boog_z^2)', 'straal boog'),
]
sh = doc.addObject('Spreadsheet::Sheet', 'Maten')
rij = 1
for m in MATEN:
    if len(m) == 1:
        sh.set(f'A{rij}', m[0][2:]); sh.setStyle(f'A{rij}', 'bold')
    else:
        a, w, uitleg = m
        sh.set(f'A{rij}', a); sh.set(f'B{rij}', w); sh.setAlias(f'B{rij}', a); sh.set(f'C{rij}', uitleg)
    rij += 1
sh.setColumnWidth('A', 140); sh.setColumnWidth('C', 380)
doc.recompute()
NAMEN = sorted((m[0] for m in MATEN if len(m) == 3), key=len, reverse=True)

import re
_pat = re.compile(r'\b(' + '|'.join(NAMEN) + r')\b')
def ex(s):
    return _pat.sub(r'Maten.\1', s)

# ------------------------------------------------------------------ bouwstenen
def zet(o, **kw):
    for k, e in kw.items():
        pad = {'x': 'Placement.Base.x', 'y': 'Placement.Base.y', 'z': 'Placement.Base.z'}.get(k, k)
        o.setExpression(pad, ex(e))

AS = {'z': Rot(), 'x': Rot(V(0, 1, 0), 90), 'y': Rot(V(1, 0, 0), -90), '-x': Rot(V(0, 1, 0), -90)}

def cil(naam, d, h, x='0 mm', y='0 mm', z='0 mm', richting='z'):
    o = doc.addObject('Part::Cylinder', naam)
    o.Placement.Rotation = AS[richting]
    zet(o, Radius=f'({d}) / 2', Height=h, x=x, y=y, z=z)
    return o

def blok(naam, x0, x1, y0, y1, z0, z1):
    o = doc.addObject('Part::Box', naam)
    zet(o, Length=f'({x1}) - ({x0})', Width=f'({y1}) - ({y0})', Height=f'({z1}) - ({z0})', x=x0, y=y0, z=z0)
    return o

def samen(naam, *d):
    o = doc.addObject('Part::MultiFuse', naam); o.Shapes = list(d); o.Refine = True
    return o

def min_(naam, a, *b):
    o = doc.addObject('Part::Cut', naam); o.Base = a
    o.Tool = b[0] if len(b) == 1 else samen(naam + '_weg', *b)
    o.Refine = True
    return o

def rond3(naam, o, start=0):
    """drie keer rondom de z-as; start = hoek van de eerste"""
    doc.recompute()
    a = Draft.make_polar_array(o, number=3, angle=360, center=V(0, 0, 0), use_link=False)
    a.Label = naam
    a.Fuse = False
    if start:
        a.Placement = App.Placement(V(0, 0, 0), Rot(V(0, 0, 1), start))
    return a

def groep(naam, *objs):
    g = doc.addObject('App::DocumentObjectGroup', naam)
    for o in objs: g.addObject(o)
    return g

# ------------------------------------------------------------------ basisplaat
plaat = cil('Plaat', 'basis_d', 'basis_t', z='-basis_t')
voetgat = samen('Voetuitsparing',
    blok('Voetkamer', 'voet_r - voet_l/2 - pas/2', 'voet_r + voet_l/2 + pas/2', '-been_b/2 - pas/2', 'been_b/2 + pas/2', '-verzonken_voet', '1 mm'),
    *[f for i, s in enumerate(('- 5 mm', '+ 5 mm')) for f in (
        cil(f'Voetgat{i}', 'schroef', 'basis_t + 1 mm', x=f'voet_r {s}', z='-basis_t - 0.5 mm'),
        cil(f'Voetkop{i}', 'kop_d', 'kop_t + 1 mm', x=f'voet_r {s}', z='-basis_t - 1 mm'))])
Basisplaat = min_('Basisplaat', plaat, rond3('Voetuitsparingen', voetgat))

# ------------------------------------------------------------------ benen
def moergleuf(naam, x, z0):
    return blok(naam, f'{x} - moer/2', f'{x} + moer/2', '-been_b/2 - 1 mm', 'moer / sqrt(3)', z0, f'{z0} + moer_t')

def been(n, met_print):
    boog = min_(f'{n}_Boog', cil(f'{n}_Buiten', '2 * boog_r + been_t', 'been_b', x='boog_x', y='-been_b/2', z='boog_z', richting='y'),
                cil(f'{n}_Binnen', '2 * boog_r - been_t', 'been_b + 2 mm', x='boog_x', y='-been_b/2 - 1 mm', z='boog_z', richting='y'))
    band = doc.addObject('Part::MultiCommon', f'{n}_Band')
    band.Shapes = [boog, blok(f'{n}_Grens', '10 mm', '150 mm', '-been_b/2', 'been_b/2', '0 mm', 'magneet_z')]
    delen = [band,
        blok(f'{n}_Voet', 'voet_r - voet_l/2', 'voet_r + voet_l/2', '-been_b/2', 'been_b/2', '-verzonken_voet', '9 mm'),
        blok(f'{n}_Kop', 'top_r + 0.5 mm - top_l/2', 'top_r + 0.5 mm + top_l/2', '-been_b/2', 'been_b/2', 'magneet_z - 10 mm', 'magneet_z')]
    weg = [cil(f'{n}_Gat1', 'schroef', '10 mm', x='voet_r - 5 mm', z='-verzonken_voet - 1 mm'),
           cil(f'{n}_Gat2', 'schroef', '10 mm', x='voet_r + 5 mm', z='-verzonken_voet - 1 mm'),
           moergleuf(f'{n}_Moer1', 'voet_r - 5 mm', '2 mm'), moergleuf(f'{n}_Moer2', 'voet_r + 5 mm', '2 mm'),
           cil(f'{n}_Gat3', 'schroef', '10 mm', x='top_r', z='magneet_z - 9 mm'),
           moergleuf(f'{n}_Moer3', 'top_r', 'magneet_z - 6 mm')]
    if met_print:
        delen.append(blok(f'{n}_Printvlak', 'boog_x + boog_r - 6 mm', 'vlak_r', '-been_b/2', 'been_b/2',
                          'pcb_z - drager_dz/2 - 7 mm', 'pcb_z + drager_dz/2 + 7 mm'))
        for i, s in enumerate(('-', '+')):
            z = f'pcb_z {s} drager_dz/2'
            weg += [cil(f'{n}_Printgat{i}', 'schroef', '12 mm', x='vlak_r + 1 mm', z=z, richting='-x'),
                    blok(f'{n}_Printmoer{i}', 'vlak_r - 4 mm - moer_t', 'vlak_r - 4 mm', '-been_b/2 - 1 mm', 'moer / sqrt(3)',
                         f'{z} - moer/2', f'{z} + moer/2')]
    return min_(n, samen(f'{n}_Vol', *delen), *weg)

BeenPrint = been('Been_print', True)
BeenA = been('Been', False)
doc.recompute()
BeenA.Placement = App.Placement(V(0, 0, 0), Rot(V(0, 0, 1), 120))
BeenB = doc.addObject('App::Link', 'Been_kopie'); BeenB.LinkedObject = BeenA
BeenB.LinkTransform = False
BeenB.Placement = App.Placement(V(0, 0, 0), Rot(V(0, 0, 1), 240))

# ------------------------------------------------------------------ houderring
oor = min_('Oor', blok('Oorblok', 'boring_r - 1 mm', 'oor_r', '-oor_b/2', 'oor_b/2', 'ring_onder', 'magneet_z + oor_t'),
    # ruimer dan de kop, omdat de schuine boog hier iets breder is
    blok('Oorkamer', 'top_r - top_l/2 - pas/2', 'top_r + 10.5 mm', '-been_b/2 - pas/2', 'been_b/2 + pas/2', 'ring_onder - 1 mm', 'magneet_z'),
    cil('Oorgat', 'schroef', 'oor_t + 2 mm', x='top_r', z='magneet_z - 1 mm'),
    cil('Oorkop', 'kop_d', 'kop_t + 1 mm', x='top_r', z='magneet_z + oor_t - kop_t'))
nok = min_('Nok', cil('Nokcil', '10 mm', 'ring_top - ring_onder', x='dekselschroef_r', z='ring_onder'),
    cil('Nokgat', 'schroef', '12 mm', x='dekselschroef_r', z='ring_top - 11 mm'),
    blok('Nokmoer', 'dekselschroef_r - moer / sqrt(3)', 'dekselschroef_r + 10 mm', '-moer/2', 'moer/2', 'ring_top - 6.5 mm', 'ring_top - 6.5 mm + moer_t'))
# De ringwand sluit bij de oren en nokken aan; ook daar loopt de moergleuf door.
ringwand = min_('Ringwand', cil('Ringbuiten', '2 * ring_r', 'ring_top - ring_onder', z='ring_onder'),
    rond3('Nokmoeren', blok('Nokmoer2', 'dekselschroef_r - moer / sqrt(3)', 'dekselschroef_r + 10 mm', '-moer/2', 'moer/2', 'ring_top - 6.5 mm', 'ring_top - 6.5 mm + moer_t'), 60),
    rond3('Nokgaten', cil('Nokgat2', 'schroef', '12 mm', x='dekselschroef_r', z='ring_top - 11 mm'), 60))
Ring_open = min_('Ring_open', samen('Ring_vol', ringwand, rond3('Oren', oor), rond3('Nokken', nok, 60)),
    cil('Boring', '2 * boring_r', 'magneet_h + rand_speling + 1 mm', z='magneet_z - rand_speling'),
    cil('Randopening', 'magneet_d - 2 * rand_b', 'rand_t + 2 mm', z='ring_onder - 1 mm'),
    cil('Draadrond', 'draad_d + draad_speling', '40 mm', z='magneet_z + magneet_h/2', richting='x'),
    blok('Draadsleuf', '0 mm', '40 mm', '-(draad_d + draad_speling)/2', '(draad_d + draad_speling)/2', 'magneet_z + magneet_h/2', 'ring_top + 1 mm'))

# H1 ligt in een brug onder de pool. De draden lopen door de ringwand naar buiten, naast het printbeen.
H1_HOEK = App.Placement(V(0, 0, 0), Rot(V(0, 0, 1), -37))
brug = blok('Hallbrug', '-boring_r', 'boring_r', '-brug_b/2', 'brug_b/2', 'ring_onder', 'ring_onder + rand_t')
brug_in = doc.addObject('Part::MultiCommon', 'Hallbrug_rond')
brug_in.Shapes = [brug, cil('Brugrond', '2 * boring_r', '10 mm', z='ring_onder')]
brug_in.Placement = H1_HOEK
goot = samen('H1_goot',
    blok('H1_kamer', '-hall_l/2', 'hall_l/2', '-hall_b/2', 'hall_b/2', 'ring_onder + hall_vloer', 'magneet_z'),
    blok('H1_poten', '0 mm', '10 mm', '-poot_b/2', 'poot_b/2', 'ring_onder + hall_vloer', 'magneet_z'),
    blok('H1_draden', '8 mm', 'ring_r + 3 mm', '-goot_b/2', 'goot_b/2', 'ring_onder + hall_vloer', 'magneet_z + 0.6 mm'))
goot.Placement = H1_HOEK
Houderring = min_('Houderring', samen('Ring_met_brug', Ring_open, brug_in), goot)

# ------------------------------------------------------------------ deksel
deksel_vol = samen('Deksel_vol', cil('Dekselschijf', '2 * ring_r', 'deksel_t', z='ring_top'),
    rond3('Dekselnokken', cil('Dekselnok', '10 mm', 'deksel_t', x='dekselschroef_r', z='ring_top'), 60))
Deksel = min_('Deksel', deksel_vol,
    cil('M5gat', 'm5', 'deksel_t + 2 mm', z='ring_top - 1 mm'),
    rond3('Dekselgaten', samen('Dekselgat', cil('Dekselboor', 'schroef', 'deksel_t + 2 mm', x='dekselschroef_r', z='ring_top - 1 mm'),
        cil('Dekselkop', 'kop_d', 'kop_t + 1 mm', x='dekselschroef_r', z='ring_top + deksel_t - kop_t')), 60),
    # H2 ligt aan de onderkant van het deksel, op de spoel; draden naar de draaduitsparing
    blok('H2_kamer', 'hall2_r - hall_l/2', 'hall2_r + hall_l/2', '-hall_b/2', 'hall_b/2', 'ring_top - 1 mm', 'ring_top + hall_diep'),
    blok('H2_poten', 'hall2_r', 'hall2_r + 8 mm', '-poot_b/2', 'poot_b/2', 'ring_top - 1 mm', 'ring_top + hall_diep'),
    blok('H2_draden', 'hall2_r + 7 mm', 'ring_r + 1 mm', '-goot_b/2', 'goot_b/2', 'ring_top - 1 mm', 'ring_top + hall_diep'))

# ------------------------------------------------------------------ printdrager
bus, gaten = [], []
for i, (sy, sz) in enumerate((('-', '-'), ('+', '-'), ('-', '+'), ('+', '+'))):
    y, z = f'0 mm {sy} gat_dx/2', f'pcb_z {sz} gat_dz/2'
    bus.append(cil(f'Bus{i}', '7 mm', 'afstandsbus + 1 mm', x='vlak_r + plaat_t - 1 mm', y=y, z=z, richting='x'))
    gaten.append(cil(f'Busgat{i}', 'schroef', '20 mm', x='vlak_r - 1 mm', y=y, z=z, richting='x'))
    p = doc.addObject('Part::Prism', f'Busmoer{i}'); p.Polygon = 6; p.Placement.Rotation = AS['x']
    zet(p, Circumradius='moer / sqrt(3)', Height='3.6 mm', x='vlak_r - 1 mm', y=y, z=z)
    gaten.append(p)
for i, s in enumerate(('-', '+')):
    z = f'pcb_z {s} drager_dz/2'
    gaten += [cil(f'Dragergat{i}', 'schroef', '10 mm', x='vlak_r - 1 mm', z=z, richting='x'),
              cil(f'Dragerkop{i}', 'kop_d', '3 mm', x='vlak_r + plaat_t - 1 mm', z=z, richting='x'),
              blok(f'Venster{i}', 'vlak_r - 1 mm', 'vlak_r + 5 mm', f'0 mm {s} 17 mm - 7 mm', f'0 mm {s} 17 mm + 7 mm', 'pcb_z - 15 mm', 'pcb_z + 15 mm')]
Printdrager = min_('Printdrager', samen('Drager_vol',
    blok('Dragerplaat', 'vlak_r', 'vlak_r + plaat_t', '-pcb_b/2', 'pcb_b/2', 'pcb_z - pcb_h/2', 'pcb_z + pcb_h/2'), *bus), *gaten)

# ------------------------------------------------------------------ referentie (niet printen)
Magneet = min_('Ref_magneet', samen('Ref_magneet_vol', cil('RefMag', 'magneet_d', 'magneet_h', z='magneet_z'),
    cil('RefDraad', 'draad_d', 'magneet_d/2 + 4 mm', z='magneet_z + magneet_h/2', richting='x')),
    cil('RefM5', '4.2 mm', '15 mm', z='ring_top - 15 mm'))
Globe = doc.addObject('Part::Sphere', 'Ref_globe'); zet(Globe, Radius='20 mm', z='magneet_z - 10 mm - 20 mm')
def opprint(naam, x0, x1, y0, y1, h):   # printcoordinaten zoals in KiCad, y naar beneden
    f = 'vlak_r + plaat_t + afstandsbus'
    return blok(naam, f + ' + 1.6 mm', f + f' + 1.6 mm + {h} mm', f'{x0} mm - pcb_b/2', f'{x1} mm - pcb_b/2',
                f'pcb_z + pcb_h/2 - {y1} mm', f'pcb_z + pcb_h/2 - {y0} mm')
Print = min_('Ref_print', blok('RefPcb', 'vlak_r + plaat_t + afstandsbus', 'vlak_r + plaat_t + afstandsbus + 1.6 mm', '-pcb_b/2', 'pcb_b/2', 'pcb_z - pcb_h/2', 'pcb_z + pcb_h/2'),
    *[cil(f'RefPcbgat{i}', '3.2 mm', '20 mm', x='vlak_r', y=f'0 mm {a} gat_dx/2', z=f'pcb_z {b} gat_dz/2', richting='x') for i, (a, b) in enumerate((('-', '-'), ('+', '-'), ('-', '+'), ('+', '+')))])
Delen = samen('Ref_onderdelen', opprint('RefJ3', 0, 14, 7.5, 16.5, 11), opprint('RefC3', 17.5, 27.5, 1, 11, 20), opprint('RefJ2', 45.3, 55.6, 0.8, 10.8, 10),
    opprint('RefKoel', 54, 63.5, 12.5, 32.5, 20), opprint('RefRS1', 28.3, 53.6, 36.9, 46, 9), opprint('RefU1', 25, 31, 16, 26, 7),
    opprint('RefJ1', 1.7, 4.3, 18.7, 31.5, 8.5), opprint('RefJ45', 7.7, 25, 44.7, 47.3, 8.5))
H1 = samen('Ref_H1', blok('RefH1lijf', '-1.5 mm', '1.5 mm', '-2 mm', '2 mm', 'magneet_z - 1.6 mm', 'magneet_z'),
    blok('RefH1poten', '1.4 mm', '9 mm', '-1.5 mm', '1.5 mm', 'magneet_z - 1 mm', 'magneet_z - 0.6 mm'),
    blok('RefH1draad', '8.5 mm', '32 mm', '-2.2 mm', '2.2 mm', 'magneet_z - 1.5 mm', 'magneet_z - 0.1 mm'))
H1.Placement = H1_HOEK
H2 = samen('Ref_H2', blok('RefH2lijf', 'hall2_r - 1.5 mm', 'hall2_r + 1.5 mm', '-2 mm', '2 mm', 'ring_top', 'ring_top + 1.6 mm'),
    blok('RefH2poten', 'hall2_r + 1.4 mm', 'hall2_r + 8 mm', '-1.5 mm', '1.5 mm', 'ring_top + 0.6 mm', 'ring_top + 1 mm'),
    blok('RefH2draad', 'hall2_r + 7.5 mm', '30 mm', '-2.2 mm', '2.2 mm', 'ring_top + 0.1 mm', 'ring_top + 1.5 mm'))
groep('Referentie_niet_printen', H1, H2, Magneet, Globe, Print, Delen)
groep('Printonderdelen', Basisplaat, BeenPrint, BeenA, BeenB, Houderring, Deksel, Printdrager)
doc.recompute()
fout = [o.Name for o in doc.Objects if not o.isValid()]
print('ongeldig:', fout)

KLEUR = {'Basisplaat': (.20, .28, .36), 'Been_print': (.93, .49, .13), 'Been': (.20, .45, .62), 'Houderring': (.20, .28, .36),
         'Deksel': (.20, .45, .62), 'Printdrager': (.85, .85, .82), 'Ref_magneet': (.62, .64, .67), 'Ref_globe': (.35, .65, .85),
         'Ref_H1': (.95, .80, .10), 'Ref_H2': (.95, .80, .10),
         'Ref_print': (.70, .10, .10), 'Ref_onderdelen': (.15, .15, .15)}
if App.GuiUp:
    zicht = set(KLEUR) | {'Been_kopie'}
    for o in doc.Objects:
        if hasattr(o, 'ViewObject') and o.ViewObject and o.TypeId != 'App::DocumentObjectGroup' and 'Visibility' in o.ViewObject.PropertiesList:
            o.ViewObject.Visibility = o.Name in zicht
        if o.Name in KLEUR:
            o.ViewObject.ShapeColor = KLEUR[o.Name]
    Globe.ViewObject.Transparency = 50
doc.saveAs(os.path.join(UIT, 'magneethouder.FCStd'))
