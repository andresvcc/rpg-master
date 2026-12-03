# Blender (4.0) headless: ropa, pelo, cascos y sombreros hechos a medida de la base
# esculpida (assets/base/base_<m|f>.glb, de build_base.py).
#  - Ropa: copias de zonas del cuerpo infladas un poco hacia fuera, con grosor y
#    los mismos pesos que la piel, así se doblan igual que el cuerpo y no lo atraviesan.
#  - Pelo, cascos y capuchas: una rejilla alrededor de la cabeza que se pega a su forma
#    (rayos desde el centro), con el borde recortado a voluntad (flequillo en picos,
#    hueco para la cara...). Van enteros al hueso de la cabeza.
#  - Cada pieza lleva materiales con nombre de "papel" (tela, tela2, cuero, metal,
#    pelo, piel_animal, adorno) que el juego colorea según la paleta elegida.
# Uso: blender -b -P build_base_ropa.py -- base_<g>.glb salida.glb sufijo(m|f)
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT, SUF = argv
FEM = SUF == "f"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
body = [o for o in bpy.data.objects if o.name.startswith("cuerpo_base")][0]
for o in list(bpy.data.objects):
    if o not in (arm, body):
        bpy.data.objects.remove(o, do_unlink=True)
me = body.data
BH = {b.name: arm.matrix_world @ b.head_local for b in arm.data.bones}

# ---- datos del cuerpo: posiciones, normales suaves y pesos por vértice
bm0 = bmesh.new(); bm0.from_mesh(me)
bm0.verts.ensure_lookup_table(); bm0.faces.ensure_lookup_table()
bm0.normal_update()
gname = {g.index: g.name for g in body.vertex_groups}
W = []
for v in me.vertices:
    W.append({gname[g.group]: g.weight for g in v.groups if g.weight > 0.001})
def dom(i):
    w = W[i]
    return max(w, key=w.get) if w else ""
def part(i):
    b = dom(i).split(".")[0]
    return {"hips": "torso", "spine": "torso", "chest": "torso", "head": "head", "upperarm": "uarm", "lowerarm": "larm",
            "wrist": "larm", "hand": "hand", "handslot": "hand", "upperleg": "uleg", "lowerleg": "lleg", "foot": "foot",
            "toes": "foot"}.get(b, "")
CO = [v.co.copy() for v in bm0.verts]
NO = [v.normal.copy() for v in bm0.verts]
PART = [part(i) for i in range(len(CO))]
H = max(c.z for c in CO)
neck = BH["head"].z
crotch = BH["upperleg.l"].z
hipz = BH["hips"].z
knee = BH["lowerleg.l"].z
ankle = BH["foot.l"].z
elbow = BH["lowerarm.l"]
wrist = BH["wrist.l"]
print("cuello %.3f entrepierna %.3f cadera %.3f rodilla %.3f tobillo %.3f" % (neck, crotch, hipz, knee, ankle))

pieces = []     # (nombre, bmesh, pesos por vértice [dict], materiales)

# ---- ropa: zona del cuerpo inflada con grosor, recortada por planos (bordes limpios)
from mathutils.kdtree import KDTree
kd = KDTree(len(CO))
for i, c in enumerate(CO): kd.insert(c, i)
kd.balance()
def near(p):
    return kd.find(p)[1]

def shell(name, parts, cuts, off, mat, inner=0.35, off_fn=None):
    """parts: zonas del cuerpo que puede cubrir; cuts: [(punto, normal, filtro)] se
    quita lo que queda del lado de la normal (filtro(centro) limita a qué caras afecta)."""
    bm = bm0.copy()
    bm.verts.index_update(); bm.verts.ensure_lookup_table()
    assert len(bm.verts) == len(CO)
    wl = bm.verts.layers.int.new("src")
    for v in bm.verts: v[wl] = v.index
    ps = set(parts)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not all(PART[v.index] in ps for v in f.verts)], context="FACES_ONLY")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    for co, no, flt in cuts:
        fs = [f for f in bm.faces if flt is None or flt(f.calc_center_median())]
        if not fs: continue
        es = list({e for f in fs for e in f.edges}); vs = list({v for f in fs for v in f.verts})
        bmesh.ops.bisect_plane(bm, geom=fs + es + vs, dist=1e-5, plane_co=co, plane_no=no, clear_outer=True)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # las partes sueltas muy pequeñas (restos del recorte) fuera
    for v in bm.verts:
        src = v[wl] if 0 <= v[wl] < len(CO) and (CO[v[wl]] - v.co).length < 1e-4 else near(v.co)
        v[wl] = src
        o = off_fn(src, off) if off_fn else off
        v.co = v.co + NO[src] * o
    solidify(bm, wl, inner)
    pieces.append((name, bm, mat))
    return bm

def solidify(bm, wl, inner):
    """Cara interior pegada a la piel y borde cerrado: la pieza tiene grosor."""
    outer = list(bm.faces)
    if not outer:
        return
    imap = {}
    for v in list(bm.verts):
        src = v[wl]
        o = (v.co - CO[src]).dot(NO[src]) if src >= 0 else 0.0
        nv = bm.verts.new(CO[src] + NO[src] * o * inner if src >= 0 else v.co)
        nv[wl] = src
        imap[v] = nv
    for f in outer:
        try:
            bm.faces.new([imap[v] for v in reversed(f.verts)])
        except ValueError:
            pass
    for e in [e for e in bm.edges if e.is_boundary and e.verts[0] in imap and e.verts[1] in imap]:
        a, b = e.verts
        # sentido del borde según la cara exterior
        f = e.link_faces[0]
        vs = list(f.verts); ia = vs.index(a)
        if vs[(ia + 1) % len(vs)] != b:
            a, b = b, a
        try:
            bm.faces.new((b, a, imap[a], imap[b]))
        except ValueError:
            pass

def zone(parts, zmin=-9, zmax=9, extra=None):
    ps = set(parts)
    def k(i):
        if PART[i] not in ps:
            return False
        if not (zmin <= CO[i].z <= zmax):
            return False
        return extra(i) if extra else True
    return k

# ---- pelo y cascos: rejilla alrededor de la cabeza
head_ids = [i for i in range(len(CO)) if PART[i] == "head" and W[i].get("head", 0) > 0.99]
hbm = bmesh.new(); hbm.from_mesh(me)
hs = set(head_ids)
bmesh.ops.delete(hbm, geom=[v for v in hbm.verts if v.index not in hs], context="VERTS")
hbvh = BVHTree.FromBMesh(hbm)
hp = [v.co.copy() for v in hbm.verts]
hbm.free()
hz0, hz1 = min(p.z for p in hp), max(p.z for p in hp)
HH = hz1 - hz0
HC = Vector((0, sum(p.y for p in hp) / len(hp), hz0 + HH * 0.52))
hx = max(abs(p.x) for p in hp)
nose = min((p for p in hp if hz0 + HH * 0.15 < p.z < hz0 + HH * 0.5 and abs(p.x) < 0.05), key=lambda p: p.y)
EZ = nose.z + HH * 0.1          # altura de los ojos (como en build_base.py)
print("cabeza z %.3f-%.3f alto %.3f centro %s ojos %.3f" % (hz0, hz1, HH, HC, EZ))

def head_r(d):
    """Distancia del centro a la superficie de la cabeza en la dirección d."""
    hit = hbvh.ray_cast(HC + d * 3.0, -d)
    if hit[0] is not None:
        return (hit[0] - HC).length
    q, _n, _i, _d = hbvh.find_nearest(HC + d * 0.5)
    return (q - HC).length

def ddir(az, el):
    # az = 0 al frente (-Y), positivo hacia +X (izquierda del personaje)
    return Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))

def el_of(z, az):
    """Elevación a la que la superficie de la cabeza pasa por la altura z en ese azimut."""
    lo, hi = -1.5, 1.55
    for _ in range(30):
        m = (lo + hi) / 2
        d = ddir(az, m)
        if (HC + d * head_r(d)).z < z: lo = m
        else: hi = m
    return (lo + hi) / 2

def cap(name, hem_z, off, mat, cols=96, rows=26, drop=None, ridge=None, inner=0.08):
    """Casquete sobre la cabeza. hem_z(az) -> altura del borde; off(az, t) -> grosor
    (t = 0 en la coronilla, 1 en el borde). drop(az) -> cuánto cuelga por debajo
    de la cabeza (melena), en unidades."""
    bm = bmesh.new()
    wl = bm.verts.layers.int.new("src")
    grid_o, grid_i = [], []
    hem_el = [el_of(hem_z(2 * math.pi * c / cols - math.pi), 2 * math.pi * c / cols - math.pi) for c in range(cols)]
    for r in range(rows + 1):
        t = r / rows
        ro, ri = [], []
        for c in range(cols):
            az = 2 * math.pi * c / cols - math.pi
            el = math.pi / 2 - (math.pi / 2 - hem_el[c]) * t
            d = ddir(az, el)
            rs = head_r(d)
            o = off(az, t)
            po = HC + d * (rs + o)
            pi = HC + d * (rs + o * inner)
            ro.append(po); ri.append(pi)
        grid_o.append(ro); grid_i.append(ri)
    # melena: sigue cayendo en vertical desde el borde
    if drop:
        steps = 8
        for s in range(1, steps + 1):
            ro, ri = [], []
            for c in range(cols):
                az = 2 * math.pi * c / cols - math.pi
                dz = drop(az) * s / steps
                b_o, b_i = grid_o[rows][c], grid_i[rows][c]
                h = Vector((b_o.x - HC.x, b_o.y - HC.y, 0))
                flare = 1.0 + 0.12 * (s / steps) * (1 if dz > 0.01 else 0)
                taper = 1.0 - 0.6 * (s / steps) ** 2 * (1 if dz > 0.01 else 0)
                no = Vector((HC.x, HC.y, 0)) + h * flare
                ni = Vector((HC.x, HC.y, 0)) + Vector((b_i.x - HC.x, b_i.y - HC.y, 0)) * flare
                th = (no - ni) * taper
                ro.append(Vector((no.x, no.y, b_o.z - dz)))
                ri.append(Vector((no.x - th.x, no.y - th.y, b_i.z - dz)))
            grid_o.append(ro); grid_i.append(ri)
    nr = len(grid_o)
    VO = [[bm.verts.new(p) for p in row] for row in grid_o]
    VI = [[bm.verts.new(p) for p in row] for row in grid_i]
    for row in VO + VI:
        for v in row: v[wl] = -1
    def q(a, b, c_, d):
        try: bm.faces.new((a, b, c_, d))
        except ValueError: pass
    # caras hacia fuera por construcción (sin recalcular: la malla no es cerrada)
    for r in range(nr - 1):
        for c in range(cols):
            c2 = (c + 1) % cols
            q(VO[r][c], VO[r + 1][c], VO[r + 1][c2], VO[r][c2])
            q(VI[r][c], VI[r][c2], VI[r + 1][c2], VI[r + 1][c])
    for c in range(cols):
        c2 = (c + 1) % cols
        q(VO[nr - 1][c], VI[nr - 1][c], VI[nr - 1][c2], VO[nr - 1][c2])
    bmesh.ops.remove_doubles(bm, verts=VO[0] + VI[0], dist=1e-5)
    pieces.append((name, bm, mat))
    return bm

def smooth01(x):
    x = max(0.0, min(1.0, x)); return x * x * (3 - 2 * x)

def blend(az, table):
    """Interpola alturas por azimut. table: [(grados, valor)], simétrico en |az|."""
    a = abs(math.degrees(az))
    for (a0, v0), (a1, v1) in zip(table, table[1:]):
        if a0 <= a <= a1:
            t = smooth01((a - a0) / (a1 - a0)); return v0 + (v1 - v0) * t
    return table[-1][1]

def saw(az, n, width_deg):
    """Picos del flequillo: 1 en la punta, 0 entre picos (solo dentro de width_deg)."""
    a = math.degrees(az)
    if abs(a) > width_deg: return 0.0
    ph = (a + width_deg) / (2 * width_deg) * n
    f = ph - math.floor(ph)
    return (1 - abs(2 * f - 1)) ** 1.6

# ============================ PELO ============================
brow = EZ + HH * 0.2          # raíz del flequillo
tip = EZ + HH * 0.1           # puntas del flequillo (justo sobre los ojos)
ear = EZ - HH * 0.06
nape = hz0 + HH * 0.22
jaw = hz0 + HH * 0.12
def hair_off(base):
    def f(az, t):
        strands = 1 + 0.18 * math.cos(az * 14)
        crown = 1.15 - 0.35 * t
        taper = 1 - 0.75 * smooth01((t - 0.8) / 0.2)
        return base * HH * strands * crown * taper + 0.004
    return f

def bangs_hem(side_z, back_z, n=5, width=62):
    def f(az):
        base = blend(az, [(0, brow), (60, brow - HH * 0.05), (85, side_z), (120, back_z), (180, back_z)])
        return base - (brow - tip) * saw(az, n, width) * (1 if abs(math.degrees(az)) < width else 0)
    return f

def tufts(base, n, amp, side_extra=0.0):
    """Grosor del pelo con mechones (n por vuelta) y algo más de volumen a los lados."""
    def f(az, t):
        clump = max(0.0, math.cos(az * n)) * amp
        side = side_extra * abs(math.sin(az))
        crown = 1.1 - 0.4 * t
        taper = 1 - 0.7 * smooth01((t - 0.8) / 0.2)
        return (base + clump + side) * HH * crown * taper + 0.004
    return f
cap("pelo_corto", bangs_hem(ear - HH * 0.02, nape + HH * 0.04, n=5, width=60), tufts(0.06, 8, 0.025, 0.035), "pelo")
cap("pelo_melena", bangs_hem(jaw, hz0 + HH * 0.05, n=5, width=60), tufts(0.075, 8, 0.03, 0.035), "pelo",
    drop=lambda az: blend(az, [(0, 0.0), (75, 0.0), (110, HH * 0.18), (180, HH * 0.42)]))
cap("pelo_puntas", bangs_hem(ear, nape, n=7, width=70), tufts(0.06, 7, 0.07, 0.02), "pelo")

def tube(name, pts, radii, mat, segs=12, bone_c=None):
    """Tubo por una lista de puntos (coleta, trenza)."""
    bm = bmesh.new()
    wl = bm.verts.layers.int.new("src")
    rings = []
    for k, (p, r) in enumerate(zip(pts, radii)):
        t = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
        a = t.orthogonal().normalized(); b = t.cross(a)
        ring = [bm.verts.new(p + (a * math.cos(2 * math.pi * s / segs) + b * math.sin(2 * math.pi * s / segs)) * r) for s in range(segs)]
        for v in ring: v[wl] = -1
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for s in range(segs):
            bm.faces.new((r0[s], r0[(s + 1) % segs], r1[(s + 1) % segs], r1[s]))
    bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    pieces.append((name, bm, mat))
    return bm

# coleta: pelo corto + cola alta atrás
back_top = HC + ddir(math.pi, 0.5) * (head_r(ddir(math.pi, 0.5)) + HH * 0.05)
back_top = HC + ddir(math.pi, 0.75) * (head_r(ddir(math.pi, 0.75)) + HH * 0.06)
pts = [back_top + Vector((0, -0.03, 0))] + [back_top + Vector((0, 0.05 + 0.035 * k, 0.03 - 0.085 * k - 0.012 * k * k)) for k in range(1, 7)]
tube("pelo_coleta_cola", pts, [HH * r for r in (0.08, 0.12, 0.13, 0.12, 0.1, 0.07, 0.015)], "pelo")

# ============================ CASCOS Y SOMBREROS ============================
# yelmo: casco redondo que deja la cara al aire, con cresta baja y carrilleras
def ridge(az, w=7):
    a = 180 - abs(math.degrees(az))
    m = min(abs(math.degrees(az)), a)
    return max(0.0, 1 - min(abs(math.degrees(az)), 999) / w)
cap("yelmo", lambda az: blend(az, [(0, brow + HH * 0.03), (38, brow), (62, EZ - HH * 0.1), (95, jaw + HH * 0.04), (130, nape - HH * 0.04), (180, nape - HH * 0.04)]),
    lambda az, t: HH * 0.05 + 0.004, "metal", inner=0.3)
# cresta del yelmo: aleta fina de delante a atrás
def crest():
    bm = bmesh.new(); wl = bm.verts.layers.int.new("src")
    prof = []
    for k in range(21):
        el = math.radians(60 + 120 * k / 20)    # de la frente a la nuca por arriba
        d = Vector((0, -math.cos(el), math.sin(el)))
        r = head_r(d) + HH * 0.05
        h = HH * 0.07 * math.sin(math.pi * k / 20) ** 0.6
        prof.append((HC + d * r, HC + d * (r + h)))
    L, R = [], []
    for lo, hi in prof:
        for x, col in ((0.012, L), (-0.012, R)):
            col.append((bm.verts.new(lo + Vector((x, 0, 0))), bm.verts.new(hi + Vector((x * 0.5, 0, 0)))))
    for i in range(len(prof) - 1):
        for col in (L, R):
            bm.faces.new((col[i][0], col[i + 1][0], col[i + 1][1], col[i][1]))
        bm.faces.new((L[i][1], L[i + 1][1], R[i + 1][1], R[i][1]))
    bm.faces.new((L[0][0], L[0][1], R[0][1], R[0][0])); bm.faces.new((L[-1][0], R[-1][0], R[-1][1], L[-1][1]))
    for v in bm.verts: v[wl] = -1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    pieces.append(("yelmo_cresta", bm, "adorno"))
crest()
# capucha: holgada, con punta hacia atrás; deja la cara al aire
def hood_off(az, t):
    back = max(0.0, -math.cos(az))
    return HH * (0.05 + 0.03 * t + 0.1 * back ** 3 * max(0.0, 1 - abs(t - 0.25) / 0.25)) + 0.006
cap("capucha", lambda az: blend(az, [(0, brow + HH * 0.07), (30, brow + HH * 0.02), (55, EZ - HH * 0.05), (80, jaw - HH * 0.04), (110, hz0 - HH * 0.04), (180, hz0 - HH * 0.06)]),
    hood_off, "tela2", inner=0.3,
    drop=lambda az: blend(az, [(0, 0.0), (55, 0.0), (100, HH * 0.05), (180, HH * 0.1)]))

def lathe(name, prof, mat, segs=40, base=None, tilt=0.0, warp=None, rot=None):
    """Sólido de revolución (sombreros). prof: [(radio, altura)] de fuera a dentro.
    warp(a, r, z) -> (r, z) deforma por ángulo (a = 0 al frente); rot gira la pieza."""
    bm = bmesh.new()
    wl = bm.verts.layers.int.new("src")
    rings = []
    for k, (r0, z0) in enumerate(prof):
        ring = []
        for s in range(segs):
            a = 2 * math.pi * s / segs
            r, z = warp(a, r0, z0) if warp else (r0, z0)
            # a = 0 mira al frente (-Y)
            p = Vector((r * math.sin(a), -r * math.cos(a) * 1.04, z))
            # punta doblada hacia atrás
            bend = tilt * max(0.0, z - prof[0][1]) ** 2
            p.y += bend
            if rot is not None:
                p = rot @ p
            v = bm.verts.new(base + p); v[wl] = -1; ring.append(v)
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for s in range(segs):
            try: bm.faces.new((r0[s], r0[(s + 1) % segs], r1[(s + 1) % segs], r1[s]))
            except ValueError: pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    pieces.append((name, bm, mat))
    return bm

# radio de la cabeza a la altura de la frente
crown_z = brow + HH * 0.08
rr = max(head_r(ddir(math.radians(a), el_of(crown_z, math.radians(a)))) * math.cos(el_of(crown_z, math.radians(a))) for a in range(0, 360, 30))
hb = Vector((0, HC.y + 0.01, crown_z))
R = rr + HH * 0.12       # el sombrero va sobre el pelo
TOPH = hz1 + HH * 0.13 - crown_z   # alto de la copa para tapar coronilla y pelo
lathe("sombrero_mago_ala", [(R * 1.5, 0.0), (R * 1.52, 0.012), (R * 1.3, 0.02), (R, 0.025), (R * 0.98, 0.0), (R * 1.3, -0.005), (R * 1.5, 0.0)], "tela", base=hb)
lathe("sombrero_mago_copa", [(R * 0.99, 0.0), (R * 0.99, 0.02), (R * 0.85, HH * 0.25), (R * 0.6, HH * 0.5), (R * 0.32, HH * 0.75), (R * 0.1, HH * 0.95), (0.0, HH * 1.02)], "tela",
      base=hb + Vector((0, 0, 0.02)), tilt=0.9)
lathe("sombrero_mago_cinta", [(R * 1.0, 0.0), (R * 1.0, HH * 0.08), (R * 0.97, HH * 0.08), (R * 0.97, 0.0)], "adorno", base=hb + Vector((0, 0, 0.025)))


# ---- tocados a medida (todos pegados al hueso de la cabeza)
def head_pt(az, z, off=0.0):
    el = el_of(z, az)
    d = ddir(az, el)
    return HC + d * (head_r(d) + off)

def band(name, z, h, off, mat, segs=56, thick=0.01):
    """Cinta que rodea la cabeza siguiendo su forma (corona, diadema, gafas)."""
    bm = bmesh.new(); wl = bm.verts.layers.int.new("src")
    rows = []
    for zz, oo in ((z, off), (z + h, off), (z + h, off - thick), (z, off - thick)):
        rows.append([bm.verts.new(head_pt(2 * math.pi * k / segs, zz, oo)) for k in range(segs)])
    for v in bm.verts: v[wl] = -1
    for i in range(4):
        a, b = rows[i], rows[(i + 1) % 4]
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    pieces.append((name, bm, mat))
    return rows

def cone(name, base_c, axis, r, length, mat, segs=10, bend=None, rings=6):
    """Cono (pinchos, cuernos). bend(t) -> desplazamiento lateral a lo largo."""
    pts = []; radii = []
    for k in range(rings + 1):
        t = k / rings
        p = base_c + axis.normalized() * length * t
        if bend: p = p + bend(t)
        pts.append(p); radii.append(max(r * (1 - t) ** 0.9, 0.0015))
    return tube(name, pts, radii, mat, segs=segs)

def blob(name, c, rx, ry, rz, mat, rot=None):
    bm = bmesh.new(); wl = bm.verts.layers.int.new("src")
    res = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0)
    for v in res["verts"]:
        p = Vector((v.co.x * rx, v.co.y * ry, v.co.z * rz))
        if rot is not None: p = rot @ p
        v.co = c + p; v[wl] = -1
    pieces.append((name, bm, mat))

def merge(names, into, mat):
    """Junta varias piezas en una (una sola malla por tocado y material)."""
    bms = [b for n, b, m in pieces if n in names]
    out = bmesh.new(); wl = out.verts.layers.int.new("src")
    for b in bms:
        tmp = bpy.data.meshes.new("tmp"); b.to_mesh(tmp); out.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    for v in out.verts: v[wl] = -1
    pieces[:] = [x for x in pieces if x[0] not in names]
    pieces.append((into, out, mat))

top_z = hz1
front_z = brow + HH * 0.03
# corona dorada con cinco puntas
CZ = crown_z + TOPH * 0.3
band("toc_corona_aro", CZ, HH * 0.07, HH * 0.13, "adorno")
for i, a in enumerate((-60, -30, 0, 30, 60)):
    az = math.radians(a)
    p = head_pt(az, CZ + HH * 0.06, HH * 0.125)
    cone("toc_corona_p%d" % i, p, Vector((0, 0, 1)) + (p - HC).normalized() * 0.25, HH * 0.035, HH * (0.13 if a == 0 else 0.09), "adorno")
merge([n for n, b, m in pieces if n.startswith("toc_corona_")], "toc_corona", "adorno")
# corona de hielo: aro fino y cristales altos
band("toc_hielo_aro", CZ, HH * 0.04, HH * 0.13, "cristal")
for i, a in enumerate((-70, -40, -15, 0, 15, 40, 70)):
    az = math.radians(a)
    p = head_pt(az, CZ + HH * 0.03, HH * 0.125)
    h = HH * (0.22 if a == 0 else 0.15 if abs(a) < 30 else 0.1)
    cone("toc_hielo_p%d" % i, p, Vector((0, 0, 1)) + (p - HC).normalized() * 0.35, HH * 0.03, h, "cristal", segs=6, rings=3)
merge([n for n, b, m in pieces if n.startswith("toc_hielo_")], "toc_corona_hielo", "cristal")
# diadema de tela con dos cintas atrás
band("toc_cinta_aro", front_z + HH * 0.04, HH * 0.06, HH * 0.11, "tela")
back = head_pt(math.pi, front_z + HH * 0.07, HH * 0.11)
for i, sx in enumerate((-1, 1)):
    tube("toc_cinta_c%d" % i, [back + Vector((sx * 0.01 * k, 0.012 * k, -0.035 * k)) for k in range(6)], [HH * 0.02] * 5 + [0.003], "tela", segs=6)
merge([n for n, b, m in pieces if n.startswith("toc_cinta_")], "toc_cinta", "tela")
# gafas de aviador sobre la frente
band("toc_gafas_aro", front_z + HH * 0.07, HH * 0.05, HH * 0.11, "cuero")
for i, a in enumerate((-22, 22)):
    az = math.radians(a)
    p = head_pt(az, front_z + HH * 0.095, HH * 0.115)
    n = (p - HC); n.z = 0; n.normalize()
    tube("toc_gafas_l%d" % i, [p - n * 0.01, p + n * 0.035, p + n * 0.04], [HH * 0.1, HH * 0.1, HH * 0.085], "metal", segs=14)
merge([n for n, b, m in pieces if n.startswith("toc_gafas_")], "toc_gafas", "cuero")
# cuernos ígneos: salen de lo alto de la frente y se curvan hacia atrás
def horn(name, sd, mat, up=0.32, out=0.18, back=0.12, r=0.06, el=50):
    az = math.radians(35 * sd)
    p = head_pt(az, HC.z + HH * 0.3, HH * 0.04)
    pts = []; radii = []
    for k in range(8):
        t = k / 7
        pts.append(p + Vector((sd * HH * out * t, HH * back * t * t, HH * up * math.sin(t * 1.4))))
        radii.append(HH * r * (1 - t) ** 0.8 + 0.002)
    tube(name, pts, radii, mat, segs=10)
horn("toc_cuernos_l", 1, "cuerno", up=0.42, out=0.22, back=0.16, r=0.075); horn("toc_cuernos_r", -1, "cuerno", up=0.42, out=0.22, back=0.16, r=0.075)
merge(["toc_cuernos_l", "toc_cuernos_r"], "toc_cuernos", "cuerno")
# astas con hojas
def antler(sd):
    az = math.radians(30 * sd)
    p = head_pt(az, HC.z + HH * 0.32, HH * 0.06)
    main = [p + Vector((sd * HH * 0.18 * t, HH * 0.05 * t, HH * 0.5 * t)) for t in (0, 0.25, 0.5, 0.75, 1.0)]
    tube("toc_astas_m%d" % sd, main, [HH * 0.04, HH * 0.036, HH * 0.03, HH * 0.025, 0.004], "cuero", segs=8)
    for t0, dx, dz in ((0.4, 0.2, 0.17), (0.7, -0.03, 0.2)):
        b0 = main[0].lerp(main[-1], t0)
        tube("toc_astas_b%d_%d" % (sd, int(t0 * 10)), [b0, b0 + Vector((sd * HH * dx * 0.5, 0, HH * dz * 0.5)), b0 + Vector((sd * HH * dx, 0, HH * dz))], [HH * 0.02, HH * 0.016, 0.003], "cuero", segs=8)
    for k, (dx, dz) in enumerate(((0.02, 0.05), (-0.03, 0.08))):
        blob("toc_astas_h%d_%d" % (sd, k), p + Vector((sd * HH * (0.06 + dx), -HH * 0.03, HH * dz)), HH * 0.06, HH * 0.02, HH * 0.035, "hoja",
             rot=Matrix.Rotation(sd * 0.6, 3, "Y"))
antler(1); antler(-1)
merge([n for n, b, m in pieces if n.startswith("toc_astas_") and m == "cuero"], "toc_astas", "cuero")
merge([n for n, b, m in pieces if n.startswith("toc_astas_h")], "toc_astas_hojas", "hoja")
# sombrero de paja: ala ancha y copa baja
lathe("toc_paja_ala", [(R * 1.7, -0.01), (R * 1.7, 0.0), (R * 1.2, 0.022), (R * 0.98, 0.03), (R * 0.97, 0.005), (R * 1.2, -0.003), (R * 1.7, -0.01)], "paja", base=hb + Vector((0, 0, 0.01)),
      warp=lambda a, r, z: (r, z - 0.03 * max(0.0, r - R) / R * (1 + 0.5 * math.cos(a))))
lathe("toc_paja_copa", [(R * 0.99, 0.0), (R * 0.99, TOPH * 0.7), (R * 0.9, TOPH * 0.95), (R * 0.6, TOPH * 1.02), (0.0, TOPH * 1.05)], "paja", base=hb + Vector((0, 0, 0.02)))
lathe("toc_paja_cinta", [(R * 1.0, 0.0), (R * 1.0, HH * 0.05), (R * 0.98, HH * 0.05), (R * 0.98, 0.0)], "tela", base=hb + Vector((0, 0, 0.03)))
merge(["toc_paja_ala", "toc_paja_copa"], "toc_paja", "paja")
pieces[:] = [(("toc_paja_cinta" if n == "toc_paja_cinta" else n), b, m) for n, b, m in pieces]
# tricornio: ala levantada en tres picos
def tri_warp(a, r, z):
    up = max(0.0, math.cos(1.5 * a)) ** 0 if False else (0.5 + 0.5 * math.cos(3 * a)) ** 3
    k = max(0.0, r - R) / (R * 0.6)
    return (r * (1 + 0.15 * up * k), z + HH * 0.16 * k * (1 - up * 0.6))
lathe("toc_tricornio", [(R * 1.6, 0.0), (R * 1.6, 0.012), (R * 1.0, 0.02), (R * 0.98, TOPH * 0.8), (R * 0.8, TOPH * 1.0), (0.0, TOPH * 1.03), (R * 0.97, 0.0), (R * 1.6, 0.0)],
      "tela2", base=hb + Vector((0, 0, 0.0)), warp=tri_warp)
# boina ladeada
lathe("toc_boina", [(R * 1.02, 0.0), (R * 1.15, TOPH * 0.5), (R * 1.25, TOPH * 0.8), (R * 0.7, TOPH * 1.02), (0.0, TOPH * 1.05), (R * 0.97, 0.0)],
      "tela", base=hb + Vector((0, 0, 0.01)), rot=Matrix.Rotation(0.3, 3, "Y") @ Matrix.Rotation(-0.12, 3, "X"))
# gorro de arquero: punta larga hacia atrás y pluma
lathe("toc_arquero_gorro", [(R * 1.05, 0.0), (R * 1.05, TOPH * 0.35), (R * 0.95, TOPH * 0.8), (R * 0.6, TOPH * 1.15), (0.0, TOPH * 1.45), (R * 0.97, 0.0)],
      "tela", base=hb + Vector((0, 0.01, 0.0)), tilt=1.0)
lathe("toc_arquero_ala", [(R * 1.25, 0.0), (R * 1.25, 0.012), (R * 1.0, 0.016), (R * 0.98, 0.0)], "tela2", base=hb,
      warp=lambda a, r, z: (r * (1 + 0.25 * max(0.0, math.cos(a))), z + HH * 0.05 * max(0.0, math.cos(a)) * max(0.0, r - R) / R * 4))
pl = head_pt(math.radians(70), front_z + HH * 0.12, HH * 0.16)
tube("toc_arquero_pluma", [pl + Vector((0, 0.02 * k, HH * 0.06 * k)) + Vector((0.006 * k * k, 0.012 * k * k, 0)) for k in range(6)],
     [HH * 0.012, HH * 0.03, HH * 0.035, HH * 0.03, HH * 0.02, 0.002], "adorno", segs=6)
# gorro de oso: casquete de piel con orejas y hocico
cap("gorro_oso", lambda az: blend(az, [(0, brow + HH * 0.01), (45, brow - HH * 0.04), (80, EZ - HH * 0.02), (120, nape), (180, nape)]),
    lambda az, t: HH * 0.07 + 0.004, "piel_animal", inner=0.3)
for sd in (1, -1):
    blob("gorro_oso_oreja%d" % sd, head_pt(math.radians(55 * sd), HC.z + HH * 0.36, HH * 0.06), HH * 0.11, HH * 0.055, HH * 0.11, "piel_animal")
blob("gorro_oso_hocico", head_pt(0, front_z + HH * 0.13, HH * 0.1), HH * 0.07, HH * 0.06, HH * 0.05, "cuero")
merge([n for n, b, m in pieces if n.startswith("gorro_oso")], "gorro_oso", "piel_animal")
# yelmo vikingo: el yelmo con dos cuernos de hueso
horn("yelmo_vikingo_l", 1, "hueso", up=0.25, out=0.28, back=0.0, r=0.07)
horn("yelmo_vikingo_r", -1, "hueso", up=0.25, out=0.28, back=0.0, r=0.07)
merge(["yelmo_vikingo_l", "yelmo_vikingo_r"], "yelmo_vikingo", "hueso")
# sombrero de brujo: más ancho y con la punta caída
lathe("sombrero_brujo_ala", [(R * 1.6, -0.01), (R * 1.62, 0.004), (R * 1.3, 0.02), (R, 0.025), (R * 0.98, 0.0), (R * 1.3, -0.006), (R * 1.6, -0.01)], "tela", base=hb,
      warp=lambda a, r, z: (r, z - 0.04 * max(0.0, r - R * 1.3) / R * (0.5 + 0.5 * math.sin(a * 2))))
lathe("sombrero_brujo_copa", [(R * 0.99, 0.0), (R * 0.99, 0.02), (R * 0.8, HH * 0.3), (R * 0.45, HH * 0.6), (R * 0.15, HH * 0.85), (0.0, HH * 0.9)], "tela",
      base=hb + Vector((0, 0, 0.02)), tilt=2.2)
lathe("sombrero_brujo_cinta", [(R * 1.0, 0.0), (R * 1.0, HH * 0.09), (R * 0.97, HH * 0.09), (R * 0.97, 0.0)], "tela2", base=hb + Vector((0, 0, 0.025)))

# ---- calavera: cuencas, nariz y dientes pintados sobre la misma cabeza (esqueletos)
def surf(x, z, off):
    hit = hbvh.ray_cast(Vector((x, -5.0, z)), Vector((0, 1, 0)))
    if hit[0] is not None:
        return Vector((x, hit[0].y - off, z))
    q, n, _i, _d = hbvh.find_nearest(Vector((x, -1.0, z)))
    return q + n * off
DEC = {}
def decal(name, pts2d, off, mat, surf_fn=surf):
    if name not in DEC:
        b = bmesh.new(); b.verts.layers.int.new("src"); DEC[name] = (b, mat)
    bm = DEC[name][0]; wl = bm.verts.layers.int.get("src")
    cx = sum(p[0] for p in pts2d) / len(pts2d); cz = sum(p[1] for p in pts2d) / len(pts2d)
    rings = [[bm.verts.new(surf_fn(cx + (x - cx) * t, cz + (z - cz) * t, off)) for x, z in pts2d] for t in (0.34, 0.67, 1.0)]
    cv = bm.verts.new(surf_fn(cx, cz, off)); n = len(pts2d); fs = []
    for k in range(n):
        fs.append(bm.faces.new((cv, rings[0][k], rings[0][(k + 1) % n])))
        for r in range(2):
            a, b = rings[r], rings[r + 1]
            fs.append(bm.faces.new((a[k], b[k], b[(k + 1) % n], a[(k + 1) % n])))
    for f in fs: f.normal_update()
    if sum(f.normal.y for f in fs) > 0:
        for f in fs: f.normal_flip()
    for v in bm.verts: v[wl] = -1
def ellipse(cx, cz, rx, rz, n=18, sq=1.0):
    out = []
    for k in range(n):
        a = 2 * math.pi * k / n
        c, s_ = math.cos(a), math.sin(a)
        out.append((cx + rx * math.copysign(abs(c) ** sq, c), cz + rz * math.copysign(abs(s_) ** sq, s_)))
    return out
o = HH * 0.004
for sd in (1, -1):
    cx = sd * hx * 0.34
    decal("calavera_hueco", ellipse(cx, EZ - HH * 0.01, HH * 0.13, HH * 0.13, 22, 0.85), o, "hueco")
    decal("calavera_brillo", ellipse(cx - sd * HH * 0.02, EZ - HH * 0.02, HH * 0.035, HH * 0.045, 12), o * 2, "brillo")
    decal("calavera_sombra", ellipse(sd * hx * 0.5, EZ - HH * 0.2, HH * 0.06, HH * 0.035, 12), o, "sombra")
# nariz: corazón invertido
decal("calavera_hueco", [(0, nose.z - HH * 0.05), (HH * 0.035, nose.z + HH * 0.0), (HH * 0.02, nose.z + HH * 0.035), (0, nose.z + HH * 0.015),
                         (-HH * 0.02, nose.z + HH * 0.035), (-HH * 0.035, nose.z + HH * 0.0)], o, "hueco")
# boca: franja oscura y dientes
mz = nose.z - HH * 0.11
decal("calavera_hueco", ellipse(0, mz, HH * 0.14, HH * 0.05, 20, 0.6), o, "hueco")
for k in range(-3, 4):
    decal("calavera_diente", ellipse(k * HH * 0.037, mz, HH * 0.015, HH * 0.038, 8, 0.7), o * 2, "diente")
for name, (b, mat) in DEC.items():
    pieces.append((name, b, mat))

# costillas pintadas sobre el pecho (se ven sin ropa o con chaleco)
tbm = bmesh.new(); tbm.from_mesh(me)
ts = set(i for i in range(len(CO)) if PART[i] == "torso")
bmesh.ops.delete(tbm, geom=[v for v in tbm.verts if v.index not in ts], context="VERTS")
tbvh = BVHTree.FromBMesh(tbm); tbm.free()
def tsurf(x, z, off):
    hit = tbvh.ray_cast(Vector((x, -5.0, z)), Vector((0, 1, 0)))
    if hit[0] is not None:
        return Vector((x, hit[0].y - off, z))
    q, n, _i, _d = tbvh.find_nearest(Vector((x, -1.0, z)))
    return q + n * off
DEC.clear()
chz = BH["chest"].z
for k in range(4):
    z = chz + 0.11 - k * 0.055
    for sd in (1, -1):
        pts = []
        top = [(sd * (0.025 + 0.13 * t), z - 0.035 * t * t) for t in [i / 7 for i in range(8)]]
        bot = [(x, zz - 0.016 * (1 - abs(x) / 0.2)) for x, zz in reversed(top)]
        decal("costillas", top + bot, 0.004, "sombra", surf_fn=tsurf)
decal("costillas", ellipse(0, chz + 0.03, 0.012, 0.11, 10), 0.004, "sombra", surf_fn=tsurf)
for name, (b, mat) in DEC.items():
    pieces.append((name, b, mat))

# ============================ ROPA ============================
waist = hipz + (BH["spine"].z - hipz) * 0.6
neckline = neck - 0.015
UP, DOWN = Vector((0, 0, 1)), Vector((0, 0, -1))
from mathutils.geometry import intersect_point_line
def near_arm(p, sd, lim=0.085):
    """¿Está p junto al brazo (y no en el costado del cuerpo)?"""
    best = 9.0
    for a_, b_ in (("upperarm", "lowerarm"), ("lowerarm", "wrist"), ("wrist", "handslot")):
        A, B = BH[a_ + "." + sd], BH[b_ + "." + sd]
        q, t = intersect_point_line(p, A, B)
        t = max(0.0, min(1.0, t))
        best = min(best, (p - (A + (B - A) * t)).length)
    return best < lim and (p.x > 0) == (sd == "l")
def arm_cut(bone_a, bone_b, t, keep_shoulder=True):
    """Corte perpendicular al brazo entre dos articulaciones, en los dos lados."""
    out = []
    for sd, sg in (("l", 1), ("r", -1)):
        a_, b_ = BH[bone_a + "." + sd], BH[bone_b + "." + sd]
        d = (b_ - a_).normalized()
        out.append((a_ + (b_ - a_) * t, d if keep_shoulder else -d, (lambda sd: lambda c: near_arm(c, sd))(sd)))
    return out
def leg_cut(z, keep_up=True):
    return [(Vector((0, 0, z)), DOWN if keep_up else UP, lambda c: abs(c.z - z) < 0.2 and c.z < crotch + 0.05)]
TOP = (Vector((0, 0, neckline)), UP, None)
def above(z): return (Vector((0, 0, z)), DOWN, None)

# camisa de manga corta y camisa de manga larga
shell("camisa", ["torso", "uarm", "larm", "uleg"], [TOP, above(waist - 0.03)] + arm_cut("upperarm", "lowerarm", 0.72), 0.008, "tela")
shell("camisa_larga", ["torso", "uarm", "larm", "uleg"], [TOP, above(waist - 0.03)] + arm_cut("lowerarm", "wrist", 0.9), 0.009, "tela",
      off_fn=lambda i, o: o + 0.012 * max(0.0, 1 - abs(CO[i].z - wrist.z) / 0.08) * (1 if PART[i] == "larm" else 0))
# chaleco abierto (sin mangas, abierto por delante)
shell("chaleco", ["torso", "uarm", "uleg"], [TOP, above(waist - 0.02), (Vector((0, -0.05, 0)), Vector((0, -1, 0)), lambda c: abs(c.x) < 0.045)] + arm_cut("upperarm", "lowerarm", 0.12),
      0.018, "piel_animal", inner=0.3)
# pantalón y calzas cortas
shell("pantalon", ["torso", "uleg", "lleg"], [above(ankle + 0.05), (Vector((0, 0, waist)), UP, None)], 0.007, "tela2")
# botas
shell("botas", ["lleg", "foot"], [(Vector((0, 0, ankle + 0.17)), UP, None)], 0.016, "cuero",
      off_fn=lambda i, o: o + 0.008 * smooth01((CO[i].z - ankle - 0.08) / 0.08))
# guantes (bola de la mano y muñeca)
shell("guantes", ["hand", "larm"], arm_cut("lowerarm", "wrist", 0.55, keep_shoulder=False), 0.01, "cuero")
# cinturón
shell("cinturon", ["torso", "uleg"], [above(waist - 0.035), (Vector((0, 0, waist + 0.025)), UP, None)], 0.02, "cuero", inner=0.3)
# armadura: peto, brazales, grebas
shell("peto", ["torso", "uleg", "uarm"], [(Vector((0, 0, neckline - 0.015)), UP, None), above(waist - 0.03)] + arm_cut("upperarm", "lowerarm", 0.08),
      0.028, "metal", inner=0.25)
shell("brazales", ["larm", "uarm"], arm_cut("lowerarm", "wrist", 0.85) + [(c, -n, f) for c, n, f in arm_cut("upperarm", "lowerarm", 0.9)], 0.018, "metal", inner=0.3)
shell("grebas", ["lleg", "foot", "uleg"], [(Vector((0, 0, knee + 0.05)), UP, None)], 0.022, "metal", inner=0.3)

# faldas: campana alrededor de la cadera, pesada a la cadera y a los muslos
torso_ring = [CO[i] for i in range(len(CO)) if PART[i] in ("torso", "uleg") and abs(CO[i].z - (waist - 0.03)) < 0.02]
CY = sum(p.y for p in torso_ring) / len(torso_ring)
def body_r(az, z, band=0.025):
    best = 0.0
    for i in range(len(CO)):
        p = CO[i]
        if PART[i] not in ("torso", "uleg", "lleg") or abs(p.z - z) > band: continue
        a = math.atan2(p.x, -(p.y - CY))
        if abs((a - az + math.pi) % (2 * math.pi) - math.pi) < 0.25:
            best = max(best, math.hypot(p.x, p.y - CY))
    return best
def skirt(name, z_top, z_bot, flare, mat, off=0.014, segs=40, rows=10, thick=0.01, hem_wave=0.0):
    bm = bmesh.new(); wl = bm.verts.layers.int.new("src")
    prof = [body_r(2 * math.pi * k / segs - math.pi, z_top) for k in range(segs)]
    # a lo largo de la falda el contorno no puede quedar dentro del cuerpo
    outer, inner_ = [], []
    for r in range(rows + 1):
        t = r / rows
        z = z_top + (z_bot - z_top) * t
        ro, ri = [], []
        need = [body_r(2 * math.pi * k / segs - math.pi, z) for k in range(segs)] if r else prof
        for k in range(segs):
            az = 2 * math.pi * k / segs - math.pi
            rr = max(prof[k] * (1 + flare * t ** 1.2), need[k] * 1.05) + off
            zz = z + hem_wave * math.sin(az * 9) * (t ** 3)
            pt = Vector((math.sin(az) * rr, CY - math.cos(az) * rr, zz))
            pi = Vector((math.sin(az) * (rr - thick), CY - math.cos(az) * (rr - thick), zz))
            ro.append(bm.verts.new(pt)); ri.append(bm.verts.new(pi))
        outer.append(ro); inner_.append(ri)
    for row in outer + inner_:
        for v in row: v[wl] = -2
    for r in range(rows):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((outer[r][k], outer[r][k2], outer[r + 1][k2], outer[r + 1][k]))
            bm.faces.new((inner_[r][k], inner_[r + 1][k], inner_[r + 1][k2], inner_[r][k2]))
    for k in range(segs):
        k2 = (k + 1) % segs
        bm.faces.new((outer[rows][k], outer[rows][k2], inner_[rows][k2], inner_[rows][k]))
        bm.faces.new((outer[0][k], inner_[0][k], inner_[0][k2], outer[0][k2]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    pieces.append((name, bm, mat))
    SKIRTS[name] = (z_top, z_bot)
SKIRTS = {}
skirt("falda_corta", waist - 0.01, (crotch + knee) / 2 + 0.02, 0.35, "tela", hem_wave=0.006)
skirt("falda_larga", waist - 0.01, ankle + 0.03, 0.9, "tela", rows=14)
skirt("faldar", waist - 0.01, crotch - 0.07, 0.35, "metal", off=0.03, thick=0.014)

# hombreras: medias esferas sobre los hombros (al hueso del brazo)
def pauldron(name, sd, sgn, mat):
    """Cúpula sobre el hombro, alineada con el brazo."""
    bm = bmesh.new(); wl = bm.verts.layers.int.new("src")
    sh = BH["upperarm." + sd]; el_ = BH["lowerarm." + sd]
    ax = (el_ - sh).normalized()
    # radio: lo que mide el brazo alrededor del hombro
    ring = [CO[i] for i in range(len(CO)) if PART[i] == "uarm" and (CO[i].x * sgn > 0) and abs((CO[i] - sh).dot(ax) - 0.03) < 0.015]
    ra = max(((c - sh) - ax * (c - sh).dot(ax)).length for c in ring) if ring else 0.05
    r = ra + 0.03
    c = sh + ax * 0.03
    res = bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=r)
    up = -ax
    rot = Vector((0, 0, 1)).rotation_difference(up).to_matrix().to_4x4()
    for v in res["verts"]:
        p = v.co.copy()
        if p.z < -r * 0.05:
            p.z = -r * 0.05 + (p.z + r * 0.05) * 0.15
        p.z *= 0.8
        v.co = c + (rot @ p)
        v[wl] = -1
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    pieces.append((name, bm, mat))
pauldron("hombrera_l", "l", 1, "metal")
pauldron("hombrera_r", "r", -1, "metal")

# ============================ EXPORTAR ============================
def nearest_weights(p):
    best = min(range(len(CO)), key=lambda i: (CO[i] - p).length_squared)
    return W[best]
def skirt_w(name, p):
    z0, z1 = SKIRTS[name]
    t = max(0.0, min(1.0, (z0 - p.z) / max(z0 - z1, 1e-3)))
    side = smooth01(p.x / 0.16 * 0.5 + 0.5)
    leg = 0.75 * t ** 0.8
    w = {"hips": 1 - leg}
    if leg * side > 0.001: w["upperleg.l"] = leg * side
    if leg * (1 - side) > 0.001: w["upperleg.r"] = leg * (1 - side)
    return w
RIGID = {"pelo", "yelmo", "capucha", "sombrero", "toc", "gorro", "calavera"}
mats = {}
def matfor(nm):
    if nm not in mats:
        m = bpy.data.materials.new(nm); m.use_nodes = True
        col = {"tela": (0.6, 0.2, 0.2), "tela2": (0.25, 0.25, 0.35), "cuero": (0.4, 0.25, 0.15), "metal": (0.7, 0.72, 0.75),
               "pelo": (0.85, 0.65, 0.3), "adorno": (0.9, 0.75, 0.2), "piel_animal": (0.5, 0.38, 0.25),
               "cristal": (0.7, 0.9, 1.0), "cuerno": (0.35, 0.12, 0.1), "hoja": (0.3, 0.6, 0.25), "paja": (0.9, 0.78, 0.45),
               "hueso": (0.93, 0.9, 0.8), "hueco": (0.08, 0.06, 0.08), "brillo": (1.0, 0.85, 0.2), "diente": (0.95, 0.93, 0.85),
               "sombra": (0.55, 0.5, 0.45)}[nm]
        m.node_tree.nodes["Principled BSDF"].inputs[0].default_value = col + (1,)
        mats[nm] = m
    return mats[nm]
objs = []
for name, bm, mat in pieces:
    wl = bm.verts.layers.int.get("src")
    bm.verts.ensure_lookup_table()
    pw = []
    rigid_bone = None
    if name.split("_")[0] in RIGID: rigid_bone = "head"
    if name.startswith("hombrera"): rigid_bone = "upperarm." + name[-1]
    if name == "costillas": rigid_bone = "chest"
    for v in bm.verts:
        if rigid_bone:
            pw.append({rigid_bone: 1.0}); continue
        s = v[wl]
        if s == -2:
            pw.append(skirt_w(name, v.co)); continue
        if s < 0:
            s = kd.find(v.co)[1]
        pw.append(W[s])
    for f in bm.faces: f.smooth = True
    # la copia del cuerpo trae sus pesos (con los índices de grupo del cuerpo): fuera
    for lay in list(bm.verts.layers.deform.values()):
        bm.verts.layers.deform.remove(lay)
    m = bpy.data.meshes.new(name + "_" + SUF)
    bm.to_mesh(m); bm.free()
    m.materials.append(matfor(mat))
    o = bpy.data.objects.new(name + "_" + SUF, m)
    bpy.context.scene.collection.objects.link(o)
    groups = {}
    for vi, w in enumerate(pw):
        for g, x in w.items():
            if g not in groups: groups[g] = o.vertex_groups.new(name=g)
            groups[g].add([vi], x, "REPLACE")
    o.parent = arm
    md = o.modifiers.new("arm", "ARMATURE"); md.object = arm
    objs.append(o)
    print("pieza", o.name, len(m.vertices), "vértices")
bpy.data.objects.remove(body, do_unlink=True)
for o in bpy.data.objects:
    o.select_set(o in objs or o == arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_animations=False, export_skins=True)
print("OK ->", OUT)
