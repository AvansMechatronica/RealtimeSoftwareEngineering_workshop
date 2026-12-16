"""Maak 3D-printbare globe (2 helften + uitlijnring) voor de magnetische zweefbal.

Hoogtedata: ETOPO5 op 1 graad (etopo60, uit CRAN-pakket 'cyclones'),
kustlijnen: 1 km landmasker (pip-pakket global-land-mask).
Oceanen vlak op straal R; land steekt naar buiten uit.

Gebruik:  python maak_globe.py [uitvoermap]
"""
import sys, os
import numpy as np
import trimesh
import manifold3d as m3d
from global_land_mask import globe as glm

# ---------------- parameters (mm) ----------------
R        = 20.0    # straal oceaanoppervlak (globe Ø40 mm)
WAND     = 1.0     # wanddikte onder oceaan
LAND0    = 0.5     # minimale landhoogte (kustrand)
LANDMAX  = 1.5     # extra hoogte bij hoogste berg (Everest)
GAMMA    = 0.6     # <1: laaggebergte relatief hoger (beter zichtbaar)
SUBDIV   = 7       # icosfeer-verfijning (7 -> ~0,17 mm ribben)

MAG_D, MAG_H = 10.0, 5.0      # neodymium-magneet 10x5
MAG_SPEL     = 0.2            # diameterspeling holte
HUID         = 0.6            # min. materiaal tussen magneet en buitenkant
BUIS_WAND    = 0.8            # wand van de magneetbuis

RING_SPEL  = 0.15             # radiale speling ring in de wand
RING_WAND  = 0.8
RING_H     = 5.0              # 2,5 mm in elke helft

uit = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(uit, exist_ok=True)
hier = os.path.dirname(os.path.abspath(__file__))

# ---------------- hoogtekaart ----------------
d = np.load(os.path.join(hier, "etopo60.npz"))
ex, ey, ez = d["x"] % 360.0, d["y"], d["z"]          # ez[lon, lat]
order = np.argsort(ex); ex, ez = ex[order], ez[order]

def hoogte(lat, lon):
    """bilineaire interpolatie in de 1-graad grid (lon 0..360, lat -90..90)."""
    lo = lon % 360.0
    fi = (lo - ex[0]) % 360.0          # ex = 0.5, 1.5, ...
    i0 = np.floor(fi).astype(int) % 360; i1 = (i0 + 1) % 360; ti = fi - np.floor(fi)
    fj = np.clip(lat - ey[0], 0, len(ey) - 1)
    j0 = np.clip(np.floor(fj).astype(int), 0, len(ey) - 2); tj = fj - j0
    j1 = j0 + 1
    return ((ez[i0, j0] * (1 - ti) + ez[i1, j0] * ti) * (1 - tj)
            + (ez[i0, j1] * (1 - ti) + ez[i1, j1] * ti) * tj)

# ---------------- buitenoppervlak ----------------
ico = trimesh.creation.icosphere(subdivisions=SUBDIV, radius=1.0)
v = ico.vertices
lat = np.degrees(np.arcsin(np.clip(v[:, 2], -1, 1)))
lon = np.degrees(np.arctan2(v[:, 1], v[:, 0]))
land = glm.is_land(np.clip(lat, -89.999, 89.999), lon)
land |= lat < -78.0                                 # Antarctica (ijsplaten) helemaal land
h = np.clip(hoogte(lat, lon), 0, None) / 5700.0
dr = np.where(land, LAND0 + LANDMAX * np.clip(h, 0, 1) ** GAMMA, 0.0)
# kleine eilandjes van 1 vertex weg: vertex land maar alle buren zee -> zee
buren = ico.vertex_neighbors
los = np.array([land[i] and not land[b].any() for i, b in enumerate(buren)])
dr[los] = 0.0
verts = v * (R + dr)[:, None]

def to_manifold(vs, fs):
    return m3d.Manifold(m3d.Mesh(vert_properties=np.asarray(vs, np.float32),
                                 tri_verts=np.asarray(fs, np.uint32)))

buiten = to_manifold(verts, ico.faces)
binnen = m3d.Manifold.sphere(R - WAND, 256)
schaal = buiten - binnen

GROOT = 200.0
noord_ruimte = m3d.Manifold.cube([GROOT, GROOT, GROOT / 2]).translate([-GROOT / 2, -GROOT / 2, 0])
zuid_ruimte = noord_ruimte.mirror([0, 0, 1])

# ---------------- magneetbuis noordhelft ----------------
ri = (MAG_D + MAG_SPEL) / 2
ro = ri + BUIS_WAND
# bovenkant holte: buitenoppervlak op straal ri moet nog HUID dik zijn
z_top = np.sqrt(R**2 - ri**2) - HUID
buis = m3d.Manifold.cylinder(R, ro, ro, 128)                    # z = 0 .. R
holte = m3d.Manifold.cylinder(z_top + 1, ri, ri, 128).translate([0, 0, -1])
buis = (buis ^ m3d.Manifold.sphere(R - WAND / 2, 256)) - holte   # buis tot in de wand

noord = ((schaal ^ noord_ruimte) + (buis ^ noord_ruimte)) - holte
zuid = (schaal ^ zuid_ruimte).rotate([180, 0, 0])               # print met evenaar op bed

# ---------------- uitlijnring ----------------
r_o = R - WAND - RING_SPEL
ring = (m3d.Manifold.cylinder(RING_H, r_o, r_o, 256)
        - m3d.Manifold.cylinder(RING_H + 2, r_o - RING_WAND, r_o - RING_WAND, 256).translate([0, 0, -1]))

def opslaan(man, naam):
    mm = man.to_mesh()
    t = trimesh.Trimesh(mm.vert_properties[:, :3], mm.tri_verts, process=True)
    t.export(os.path.join(uit, naam))
    print(f"{naam}: {len(t.faces)} driehoeken, watertight={t.is_watertight}, "
          f"volume={t.volume/1000:.2f} cm3 (~{t.volume/1000*1.24:.1f} g PLA massief), "
          f"maat={np.round(t.extents,2)} mm")
    return t

tn = opslaan(noord, "globe_noord.stl")
tz = opslaan(zuid, "globe_zuid.stl")
tr = opslaan(ring, "globe_uitlijnring.stl")
print(f"holte: Ø{2*ri:.1f} mm, van evenaar tot z={z_top:.2f} mm "
      f"(magneet-bovenkant {R - z_top:.2f} mm onder de noordpool)")
