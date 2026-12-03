# Blender (4.0) headless: construye el vestuario intercambiable de Táctica.
# Importa el esqueleto de KayKit (Knight.glb), borra sus mallas y modela piezas
# low-poly enganchadas a huesos (cabeza, pecho, brazos). Las caras se colorean
# con una textura-paleta (wardrobe_palette.png) para que el juego pueda
# recolorearlas (primario / secundario / metal) igual que los cuerpos.
# Uso: blender -b -P build_wardrobe.py -- Knight.glb salida.glb paleta.png
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix, Euler

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT, PAL = argv[0], argv[1], argv[2]

# ---------------------------------------------------------------- paleta
# 8x8 casillas de 32 px. Las de las dos primeras filas las recolorea el juego.
SW = [
    # fila 0: primario (claro, medio, oscuro), secundario (claro, medio, oscuro), metal (claro, oscuro)
    "P_l", "P", "P_d", "S_l", "S", "S_d", "M_l", "M_d",
    # fila 1: fijos
    "gold", "gold_d", "steel", "steel_d", "wood", "wood_d", "leather", "leather_d",
    "fur", "fur_d", "white", "black", "red", "gem_r", "gem_b", "glass",
    "leaf", "leaf_d", "antler", "ice", "ice_l", "fire_y", "fire_o", "fire_r",
    "straw", "straw_d", "feather", "brass", "cream", "bone", "horn", "horn_d",
    "hair_r", "hair_r_d", "hair_b", "hair_b_d", "hair_k", "hair_k_d", "hair_y", "hair_y_d",
    "iris_b", "iris_b_d", "iris_g", "iris_g_d", "iris_a", "iris_a_d", "iris_v", "iris_v_d",
    "iris_r", "iris_r_d", "brow", "mouth", "blush",
]
COL = {
    "P_l": "#d8434a", "P": "#b3202a", "P_d": "#6e1219", "S_l": "#f3d27a", "S": "#e0a93a", "S_d": "#9a6a1c",
    "M_l": "#c9d1d5", "M_d": "#6f7a80",
    "gold": "#f2c443", "gold_d": "#b07a17", "steel": "#b9c3c8", "steel_d": "#5f6a70", "wood": "#a8693c", "wood_d": "#6a3e22",
    "leather": "#8c5634", "leather_d": "#5a3420", "fur": "#b89a74", "fur_d": "#7a6248", "white": "#f4f1ea", "black": "#26232a",
    "red": "#d83a3a", "gem_r": "#e0284a", "gem_b": "#2f8fe0", "glass": "#8fe3f0", "leaf": "#5fb34a", "leaf_d": "#2f7a35",
    "antler": "#e6d2b0", "ice": "#8fd4f0", "ice_l": "#e4f7ff", "fire_y": "#ffe14a", "fire_o": "#ff8a1e", "fire_r": "#e2362a",
    "straw": "#e8c56a", "straw_d": "#b08a3a", "feather": "#f7f3e6", "brass": "#d0a040", "cream": "#efe2c4", "bone": "#efe0c2",
    "horn": "#3a2a2a", "horn_d": "#1c1414",
    "hair_r": "#d4462e", "hair_r_d": "#8e2a1c", "hair_b": "#7a4a2a", "hair_b_d": "#4a2c18",
    "hair_k": "#2a2630", "hair_k_d": "#16141a", "hair_y": "#f0c860", "hair_y_d": "#b8893a",
    "iris_b": "#5ab4f0", "iris_b_d": "#1d4f9a", "iris_g": "#6fd08a", "iris_g_d": "#1f6e43",
    "iris_a": "#f3b24a", "iris_a_d": "#9a4f12", "iris_v": "#b58cf0", "iris_v_d": "#5a2f9a",
    "iris_r": "#f0707a", "iris_r_d": "#8e1f34", "brow": "#4a3226", "mouth": "#a8424a", "blush": "#f4a6a0",
}


def hex2rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


def write_palette(path):
    W = 256
    img = bpy.data.images.new("wardrobe_palette", W, W, alpha=True)
    px = [0.0] * (W * W * 4)
    for idx, name in enumerate(SW):
        cx, cy = idx % 8, idx // 8
        r, g, b = hex2rgb(COL[name])
        for y in range(32):
            # degradado vertical suave (más claro arriba), como las texturas de KayKit
            k = 1.08 - 0.22 * (y / 31.0)
            py = W - 1 - (cy * 32 + y)
            for x in range(32):
                i = (py * W + cx * 32 + x) * 4
                px[i:i + 4] = [min(1, r * k), min(1, g * k), min(1, b * k), 1.0]
    img.pixels = px
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    return img


def sw_uv(name, t):
    """UV dentro de la casilla de un color; t (0 arriba .. 1 abajo) para el degradado."""
    idx = SW.index(name)
    cx, cy = idx % 8, idx // 8
    u = (cx * 32 + 16) / 256
    v = 1 - (cy * 32 + 4 + 24 * max(0, min(1, t))) / 256
    return (u, v)

# ---------------------------------------------------------------- escena
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
for o in list(bpy.data.objects):
    if o.type != "ARMATURE":
        bpy.data.objects.remove(o, do_unlink=True)
pal_img = write_palette(PAL)
mat = bpy.data.materials.new("wardrobe")
mat.use_nodes = True
bsdf = mat.node_tree.nodes["Principled BSDF"]
tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = pal_img
tex.interpolation = "Closest"
mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 1.0


class Part:
    """Malla en construcción: bmesh + color por cara."""

    def __init__(self):
        self.bm = bmesh.new()
        self.col = self.bm.faces.layers.int.new("col")

    def _tag(self, faces, color):
        for f in faces:
            f[self.col] = SW.index(color)

    def add(self, geom_fn, color, M=Matrix(), **kw):
        before = set(self.bm.faces)
        geom_fn(self.bm, **kw)
        new = [f for f in self.bm.faces if f not in before]
        newv = {v for f in new for v in f.verts}
        bmesh.ops.transform(self.bm, matrix=M, verts=list(newv))
        self._tag(new, color)
        return new

    def finish(self, name, bone, recalc=True):
        bm = self.bm
        if recalc:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        uvl = bm.loops.layers.uv.new("UVMap")
        # degradado según la altura de cada vértice dentro de su color
        zs = [v.co.z for v in bm.verts]
        zmin, zmax = min(zs), max(zs)
        for f in bm.faces:
            name_c = SW[f[self.col]]
            for l in f.loops:
                t = 1 - (l.vert.co.z - zmin) / max(1e-4, zmax - zmin)
                l[uvl].uv = sw_uv(name_c, t)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = False
        me.materials.append(mat)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        mw = ob.matrix_world.copy()
        ob.parent = arm
        ob.parent_type = "BONE"
        ob.parent_bone = bone
        bpy.context.view_layer.update()
        # deshace la transformación del hueso para que la malla quede donde se modeló
        pb = arm.pose.bones[bone]
        bone_world = arm.matrix_world @ pb.matrix @ Matrix.Translation((0, pb.length, 0))
        ob.matrix_parent_inverse = bone_world.inverted()
        ob.matrix_world = mw
        return ob

# ---- primitivas (todas en coordenadas del modelo: frente = -Y, arriba = Z)

def cyl(bm, r1=0.1, r2=0.1, h=0.2, seg=8, cap=True):
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=seg, radius1=r1, radius2=r2, depth=h)


def cone(bm, r=0.1, h=0.2, seg=8):
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=seg, radius1=r, radius2=0.0, depth=h)


def box(bm, sx=0.1, sy=0.1, sz=0.1):
    g = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=g["verts"])


def sphere(bm, r=0.1, sub=1):
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)


def uvsphere(bm, r=0.1, u=8, v=5):
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=r)


def torus(bm, R=0.4, r=0.05, seg=16, rseg=6, rfun=None, zfun=None):
    """Toro low-poly; rfun(theta) y zfun(theta) deforman el radio mayor y la altura."""
    verts = []
    for i in range(seg):
        th = 2 * math.pi * i / seg
        RR = rfun(th) if rfun else R
        zz = zfun(th) if zfun else 0.0
        ring = []
        for j in range(rseg):
            ph = 2 * math.pi * j / rseg
            d = RR + r * math.cos(ph)
            ring.append(bm.verts.new((d * math.cos(th), d * math.sin(th), zz + r * math.sin(ph))))
        verts.append(ring)
    for i in range(seg):
        a, b = verts[i], verts[(i + 1) % seg]
        for j in range(rseg):
            bm.faces.new((a[j], b[j], b[(j + 1) % rseg], a[(j + 1) % rseg]))


def loft(bm, rings, cap_start=True, cap_end=True):
    """Une anillos de vértices (listas de tuplas) en un tubo."""
    vr = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    for a, b in zip(vr, vr[1:]):
        for j in range(n):
            bm.faces.new((a[j], a[(j + 1) % n], b[(j + 1) % n], b[j]))
    if cap_start:
        bm.faces.new(list(reversed(vr[0])))
    if cap_end:
        bm.faces.new(vr[-1])


def tube_path(bm, pts, radii, seg=6):
    """Tubo que sigue una lista de puntos (cuernos, astas, colas)."""
    rings = []
    for i, p in enumerate(pts):
        p = Vector(p)
        d = (Vector(pts[min(i + 1, len(pts) - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
        x = d.cross(up).normalized()
        y = d.cross(x).normalized()
        r = radii[i]
        rings.append([tuple(p + r * (math.cos(2 * math.pi * k / seg) * x + math.sin(2 * math.pi * k / seg) * y)) for k in range(seg)])
    loft(bm, rings)


def sheet(bm, rows, thick=0.03):
    """Lámina con grosor a partir de filas de puntos (capas, alas): rows[i][j]."""
    nr, nc = len(rows), len(rows[0])
    top = [[bm.verts.new(p) for p in r] for r in rows]
    # normal aproximada: se desplaza la cara de abajo a lo largo de la normal local
    bot = []
    for i in range(nr):
        row = []
        for j in range(nc):
            p = Vector(rows[i][j])
            a = Vector(rows[min(i + 1, nr - 1)][j]) - Vector(rows[max(i - 1, 0)][j])
            b = Vector(rows[i][min(j + 1, nc - 1)]) - Vector(rows[i][max(j - 1, 0)])
            n = a.cross(b).normalized()
            row.append(bm.verts.new(tuple(p - n * thick)))
        bot.append(row)
    for i in range(nr - 1):
        for j in range(nc - 1):
            bm.faces.new((top[i][j], top[i][j + 1], top[i + 1][j + 1], top[i + 1][j]))
            bm.faces.new((bot[i][j], bot[i + 1][j], bot[i + 1][j + 1], bot[i][j + 1]))
    # bordes
    for i in range(nr - 1):
        for j in (0, nc - 1):
            bm.faces.new((top[i][j], top[i + 1][j], bot[i + 1][j], bot[i][j]))
    for j in range(nc - 1):
        for i in (0, nr - 1):
            bm.faces.new((top[i][j], bot[i][j], bot[i][j + 1], top[i][j + 1]))


T = Matrix.Translation
def R(x=0, y=0, z=0):
    return Euler((math.radians(x), math.radians(y), math.radians(z))).to_matrix().to_4x4()
def S(x, y=None, z=None):
    return Matrix.Diagonal((x, x if y is None else y, x if z is None else z, 1))

HEAD_TOP = 2.28   # coronilla de las cabezas humanas de KayKit
items = []

# ================================================================ CABEZA
# --- corona
p = Part()
p.add(cyl, "gold", T((0, 0, 2.12)), r1=0.47, r2=0.49, h=0.14, seg=16)
for i in range(8):
    th = 2 * math.pi * i / 8 + math.pi / 8
    pos = (0.47 * math.cos(th), 0.47 * math.sin(th), 2.27)
    p.add(cone, "gold", T(pos) @ R(0, 0, math.degrees(th)), r=0.085, h=0.2, seg=4)
    p.add(sphere, "gold_d" if i % 2 else "gold", T((0.47 * math.cos(th), 0.47 * math.sin(th), 2.38)), r=0.035, sub=1)
p.add(box, "gem_r", T((0, -0.5, 2.12)) @ R(0, 45, 0), sx=0.1, sy=0.05, sz=0.1)
p.add(box, "gem_b", T((0.35, -0.36, 2.12)) @ R(0, 45, 45), sx=0.07, sy=0.04, sz=0.07)
p.add(box, "gem_b", T((-0.35, -0.36, 2.12)) @ R(0, 45, -45), sx=0.07, sy=0.04, sz=0.07)
items.append(p.finish("cab_corona", "head"))

# --- corona de hielo
p = Part()
p.add(cyl, "ice", T((0, 0, 2.08)), r1=0.47, r2=0.5, h=0.12, seg=12)
spikes = [(0, 0.42), (30, 0.3), (-30, 0.3), (60, 0.24), (-60, 0.24), (110, 0.2), (-110, 0.2), (160, 0.18), (-160, 0.18)]
for ang, hgt in spikes:
    th = math.radians(ang - 90)
    pos = Vector((0.46 * math.cos(th), 0.46 * math.sin(th), 2.14 + hgt / 2))
    tilt = R(0, 0, ang) @ R(-14, 0, 0)
    p.add(cone, "ice_l" if hgt > 0.25 else "ice", T(pos) @ tilt, r=0.07 + hgt * 0.12, h=hgt + 0.12, seg=4)
items.append(p.finish("cab_corona_hielo", "head"))

# --- corona de hojas con astas
p = Part()
for i in range(14):
    th = 2 * math.pi * i / 14
    pos = (0.5 * math.cos(th), 0.5 * math.sin(th), 2.08 + 0.03 * math.sin(3 * th))
    p.add(sphere, "leaf" if i % 2 else "leaf_d", T(pos) @ R(0, 0, math.degrees(th)) @ R(35, 0, 0) @ S(0.06, 0.15, 0.09), r=1.0, sub=1)
p.add(sphere, "red", T((0.18, -0.5, 2.14)) @ S(0.05), r=1.0, sub=1)
p.add(sphere, "red", T((-0.22, -0.48, 2.1)) @ S(0.045), r=1.0, sub=1)
for side in (1, -1):
    main = [(side * 0.38, 0.05, 2.12), (side * 0.5, 0.08, 2.32), (side * 0.6, 0.1, 2.52), (side * 0.66, 0.16, 2.72), (side * 0.7, 0.24, 2.9)]
    p.add(tube_path, "antler", pts=main, radii=[0.05, 0.045, 0.04, 0.032, 0.02])
    br1 = [(side * 0.52, 0.08, 2.36), (side * 0.66, -0.06, 2.48), (side * 0.78, -0.12, 2.62)]
    p.add(tube_path, "antler", pts=br1, radii=[0.035, 0.028, 0.016])
    br2 = [(side * 0.64, 0.14, 2.66), (side * 0.82, 0.12, 2.76), (side * 0.92, 0.1, 2.9)]
    p.add(tube_path, "antler", pts=br2, radii=[0.03, 0.022, 0.014])
items.append(p.finish("cab_astas", "head"))

# --- cuernos de fuego (demonio)
p = Part()
for side in (1, -1):
    pts = [(side * 0.36, -0.05, 2.0), (side * 0.56, -0.02, 2.12), (side * 0.7, 0.04, 2.3), (side * 0.72, 0.08, 2.5), (side * 0.64, 0.1, 2.68)]
    p.add(tube_path, "horn", pts=pts[:3], radii=[0.11, 0.09, 0.075], seg=7)
    p.add(tube_path, "fire_r", pts=pts[2:4], radii=[0.075, 0.05], seg=7)
    p.add(cone, "fire_y", T(pts[4]) @ R(-15, side * -30, 0), r=0.05, h=0.18, seg=7)
    p.add(cyl, "horn_d", T((side * 0.38, -0.05, 2.0)) @ R(0, side * 70, 0), r1=0.13, r2=0.12, h=0.08, seg=7)
items.append(p.finish("cab_cuernos", "head"))

# --- sombrero de paja (kasa)
p = Part()
p.add(cone, "straw", T((0, 0, 2.27)), r=0.98, h=0.42, seg=14)
p.add(cyl, "straw_d", T((0, 0, 2.05)), r1=0.98, r2=0.98, h=0.03, seg=14)
p.add(cyl, "P", T((0, 0, 2.17)), r1=0.5, r2=0.47, h=0.09, seg=14)
p.add(sphere, "straw_d", T((0, 0, 2.5)), r=0.06, sub=1)
items.append(p.finish("cab_paja", "head"))

# --- tricornio
p = Part()
p.add(cyl, "P_d", T((0, 0, 2.22)), r1=0.46, r2=0.4, h=0.32, seg=12)
p.add(torus, "P", T((0, 0, 2.08)), r=0.07, seg=24, rseg=5,
      rfun=lambda th: 0.56 + 0.18 * max(0, math.cos(3 * (th + math.pi / 2))),
      zfun=lambda th: 0.05 + 0.2 * max(0, math.cos(3 * (th + math.pi / 2))))
p.add(torus, "S", T((0, 0, 2.12)), r=0.025, seg=24, rseg=4,
      rfun=lambda th: 0.63 + 0.18 * max(0, math.cos(3 * (th + math.pi / 2))),
      zfun=lambda th: 0.07 + 0.22 * max(0, math.cos(3 * (th + math.pi / 2))))
p.add(cyl, "P", T((0, 0, 2.04)), r1=0.6, r2=0.6, h=0.05, seg=12)
p.add(sphere, "S", T((0.0, -0.78, 2.32)) @ S(0.06), r=1.0, sub=1)
items.append(p.finish("cab_tricornio", "head"))

# --- boina de juglar (ladeada)
p = Part()
p.add(uvsphere, "P", T((0.08, 0.04, 2.24)) @ R(0, 12, 0) @ S(0.62, 0.6, 0.26), r=1.0, u=12, v=6)
p.add(torus, "S", T((0, 0, 2.08)) @ R(0, 8, 0), R=0.48, r=0.06, seg=14, rseg=5)
p.add(sphere, "S_d", T((0.5, 0.0, 2.2)), r=0.07, sub=1)
items.append(p.finish("cab_boina", "head"))

# --- gorro de arquero (punta hacia atrás)
p = Part()
rings = []
for k in range(7):
    t = k / 6
    c = Vector((0, 0.05 + 0.7 * t * t, 2.0 + 0.55 * t))
    rx, ry = 0.52 * (1 - t) + 0.02, 0.56 * (1 - t) + 0.02
    rings.append([tuple(c + Vector((rx * math.cos(a), ry * math.sin(a), 0))) for a in [2 * math.pi * j / 10 for j in range(10)]])
p.add(loft, "P", rings=rings)
p.add(torus, "P_d", T((0, 0.04, 2.02)), R=0.55, r=0.06, seg=12, rseg=5,
      zfun=lambda th: 0.08 * max(0, -math.sin(th)))
items.append(p.finish("cab_gorro_arquero", "head"))

# --- gafas de artificiero con gorro de cuero
p = Part()
p.add(uvsphere, "leather", T((0, 0.02, 1.98)) @ S(0.56, 0.56, 0.42), r=1.0, u=12, v=7)
p.add(box, "leather_d", T((0, 0.02, 1.9)), sx=1.16, sy=1.16, sz=0.06)
for side in (1, -1):
    p.add(cyl, "brass", T((side * 0.2, -0.53, 2.13)) @ R(90, 0, 0), r1=0.13, r2=0.12, h=0.12, seg=10)
    p.add(cyl, "glass", T((side * 0.2, -0.6, 2.13)) @ R(90, 0, 0), r1=0.1, r2=0.1, h=0.03, seg=10)
p.add(torus, "black", T((0, 0.0, 2.13)), R=0.54, r=0.03, seg=14, rseg=4)
items.append(p.finish("cab_gafas", "head"))

# --- cinta de monje / guerrero
p = Part()
p.add(torus, "P", T((0, 0, 1.98)) @ R(-6, 0, 0), R=0.5, r=0.06, seg=16, rseg=5)
p.add(tube_path, "P", pts=[(0.05, 0.5, 2.0), (0.14, 0.7, 1.85), (0.22, 0.85, 1.7)], radii=[0.06, 0.05, 0.04], seg=4)
p.add(tube_path, "P_d", pts=[(-0.05, 0.5, 2.0), (-0.1, 0.72, 1.82), (-0.08, 0.86, 1.62)], radii=[0.06, 0.05, 0.04], seg=4)
p.add(box, "S", T((0, -0.53, 1.99)), sx=0.14, sy=0.05, sz=0.12)
items.append(p.finish("cab_cinta", "head"))

# ================================================================ ADORNOS (se colocan sobre lo alto de la cabeza/sombrero)
# Se modelan con la base en el origen; el juego los sube hasta lo alto del tocado.
def adorno(name, build):
    p = Part()
    build(p)
    return p.finish(name, "head")

def b_penacho(p):
    for i in range(7):
        t = i / 6
        y = -0.25 + 0.55 * t
        z = 0.12 + 0.18 * math.sin(math.pi * t) - 0.1 * t
        p.add(sphere, "P" if i % 2 else "P_l", T((0, y, z)) @ R(25 + 30 * t, 0, 0) @ S(0.05, 0.12, 0.2), r=1.0, sub=1)
    p.add(cyl, "S", T((0, -0.22, 0.02)), r1=0.06, r2=0.05, h=0.08, seg=6)
items.append(adorno("ado_penacho", b_penacho))

def b_pluma(p):
    pts = [(0.15, 0.0, 0.0), (0.22, 0.12, 0.2), (0.26, 0.3, 0.38), (0.25, 0.5, 0.5)]
    p.add(tube_path, "S_d", pts=pts, radii=[0.015, 0.014, 0.012, 0.005], seg=4)
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        m = (Vector(a) + Vector(b)) / 2
        p.add(sphere, "feather" if i != 1 else "S", T(m) @ R(-40 - 15 * i, 0, 0) @ S(0.03, 0.08, 0.16), r=1.0, sub=1)
items.append(adorno("ado_pluma", b_pluma))

def b_aureola(p):
    p.add(torus, "gold", T((0, 0.05, 0.32)) @ R(-12, 0, 0), R=0.36, r=0.035, seg=20, rseg=5)
items.append(adorno("ado_aureola", b_aureola))

def b_llama(p):
    p.add(cone, "fire_r", T((0, 0, 0.18)), r=0.16, h=0.3, seg=7)
    p.add(cone, "fire_o", T((0.02, -0.02, 0.26)) @ R(0, 0, 25), r=0.12, h=0.3, seg=6)
    p.add(cone, "fire_y", T((0.0, -0.03, 0.33)) @ R(0, 0, 50), r=0.07, h=0.24, seg=5)
    p.add(cone, "fire_o", T((0.12, 0.04, 0.12)) @ R(0, 25, 0), r=0.06, h=0.18, seg=5)
    p.add(cone, "fire_o", T((-0.12, 0.02, 0.12)) @ R(0, -25, 0), r=0.06, h=0.18, seg=5)
items.append(adorno("ado_llama", b_llama))

def b_copo(p):
    for a in (0, 60, 120):
        p.add(box, "ice_l", T((0, 0, 0.3)) @ R(0, a, 0), sx=0.04, sy=0.04, sz=0.44)
        p.add(box, "ice", T((0, 0, 0.3)) @ R(0, a, 0) @ T((0, 0, 0.16)) @ R(0, 45, 0), sx=0.03, sy=0.035, sz=0.12)
        p.add(box, "ice", T((0, 0, 0.3)) @ R(0, a, 0) @ T((0, 0, -0.16)) @ R(0, 45, 0), sx=0.03, sy=0.035, sz=0.12)
    p.add(sphere, "ice_l", T((0, 0, 0.3)), r=0.06, sub=1)
items.append(adorno("ado_copo", b_copo))

# ================================================================ ESPALDA (hueso del pecho)
def cape_rows(top_w, bot_w, z_top, z_bot, y_top, y_bot, n=6, m=7, curve=0.12):
    rows = []
    for i in range(n):
        t = i / (n - 1)
        w = top_w + (bot_w - top_w) * t
        z = z_top + (z_bot - z_top) * t
        y = y_top + (y_bot - y_top) * (t ** 1.3)
        row = []
        for j in range(m):
            s = j / (m - 1) * 2 - 1
            # curvatura que abraza la espalda y ondas en el borde
            yy = y - curve * (1 - s * s) * (0.5 + t) * -1 + 0.03 * math.sin(s * 5) * t
            row.append((s * w, yy, z))
        rows.append(row)
    return rows

p = Part()
p.add(sheet, "P", rows=cape_rows(0.36, 0.62, 1.22, 0.12, 0.3, 0.62), thick=0.035)
p.add(torus, "S", T((0, 0.1, 1.22)) @ S(1.0, 0.72, 1.0), R=0.38, r=0.045, seg=14, rseg=5)
for side in (1, -1):
    p.add(cyl, "S", T((side * 0.3, -0.18, 1.18)) @ R(90, 0, 0), r1=0.08, r2=0.08, h=0.05, seg=8)
items.append(p.finish("esp_capa_larga", "chest"))

p = Part()
p.add(sheet, "P", rows=cape_rows(0.36, 0.5, 1.22, 0.5, 0.3, 0.52), thick=0.035)
p.add(torus, "fur", T((0, 0.08, 1.24)) @ S(1.0, 0.78, 1.0), R=0.36, r=0.11, seg=12, rseg=6)
for i in range(10):
    th = 2 * math.pi * i / 10
    p.add(sphere, "fur_d" if i % 2 else "fur", T((0.38 * math.cos(th), 0.08 + 0.3 * math.sin(th), 1.3)), r=0.08, sub=1)
items.append(p.finish("esp_manto_piel", "chest"))

p = Part()  # carcaj con flechas
q = T((0.08, 0.42, 0.95)) @ R(-10, 0, -28)
p.add(cyl, "leather", q, r1=0.13, r2=0.15, h=0.7, seg=8)
p.add(cyl, "leather_d", q @ T((0, 0, 0.3)), r1=0.16, r2=0.16, h=0.07, seg=8)
p.add(cyl, "leather_d", q @ T((0, 0, -0.32)), r1=0.14, r2=0.14, h=0.05, seg=8)
for i, (dx, dy) in enumerate([(0.05, 0.03), (-0.05, 0.02), (0.0, -0.05), (0.06, -0.04)]):
    p.add(cyl, "wood", q @ T((dx, dy, 0.48)), r1=0.015, r2=0.015, h=0.3, seg=4)
    p.add(box, "feather" if i % 2 else "red", q @ T((dx, dy, 0.6)), sx=0.025, sy=0.1, sz=0.14)
p.add(box, "leather_d", T((0, 0.0, 1.0)) @ R(0, 35, 0), sx=0.8, sy=0.86, sz=0.05)
items.append(p.finish("esp_carcaj", "chest"))

p = Part()  # mochila de bombas
p.add(box, "leather", T((0, 0.48, 0.92)), sx=0.5, sy=0.26, sz=0.5)
p.add(box, "leather_d", T((0, 0.62, 0.86)), sx=0.38, sy=0.06, sz=0.26)
p.add(box, "brass", T((0, 0.66, 0.86)), sx=0.08, sy=0.03, sz=0.08)
for (x, z, r) in [(-0.16, 1.28, 0.15), (0.14, 1.26, 0.13), (0.0, 1.4, 0.12)]:
    p.add(sphere, "black", T((x, 0.48, z)), r=r, sub=2)
    p.add(cyl, "brass", T((x, 0.48, z + r)), r1=0.035, r2=0.035, h=0.05, seg=6)
    p.add(cone, "fire_o", T((x, 0.48, z + r + 0.08)), r=0.03, h=0.1, seg=5)
for side in (1, -1):
    p.add(box, "leather_d", T((side * 0.2, 0.05, 1.05)), sx=0.06, sy=0.7, sz=0.06)
items.append(p.finish("esp_mochila", "chest"))

p = Part()  # laúd a la espalda
q = T((0.02, 0.44, 0.85)) @ R(0, 0, 0) @ R(0, -35, 0)
p.add(uvsphere, "wood", q @ S(0.26, 0.1, 0.32), r=1.0, u=10, v=6)
p.add(cyl, "wood_d", q @ T((0, -0.1, 0.02)) @ R(90, 0, 0), r1=0.07, r2=0.07, h=0.02, seg=8)
p.add(box, "wood_d", q @ T((0, 0, 0.55)), sx=0.08, sy=0.05, sz=0.55)
p.add(box, "wood", q @ T((0, 0.02, 0.88)) @ R(-25, 0, 0), sx=0.1, sy=0.05, sz=0.16)
p.add(box, "leather_d", T((0, 0.0, 1.0)) @ R(0, -35, 0), sx=0.8, sy=0.86, sz=0.05)
items.append(p.finish("esp_laud", "chest"))

p = Part()  # alas
for side in (1, -1):
    rows = []
    for i in range(4):
        t = i / 3
        row = []
        for j in range(5):
            s = j / 4
            x = side * (0.12 + 0.95 * s)
            z = 1.05 + 0.5 * s - 0.6 * t * (1 - 0.35 * s) + 0.25 * math.sin(math.pi * s)
            y = 0.42 + 0.18 * s
            row.append((x, y, z))
        rows.append(row)
    p.add(sheet, "feather", rows=rows, thick=0.04)
    for j in range(4):
        s = (j + 0.5) / 4
        x = side * (0.12 + 0.95 * s)
        z = 1.05 + 0.5 * s - 0.6 * (1 - 0.35 * s) + 0.25 * math.sin(math.pi * s) - 0.08
        p.add(sphere, "cream", T((x, 0.42 + 0.18 * s, z)) @ S(0.09, 0.04, 0.16), r=1.0, sub=1)
items.append(p.finish("esp_alas", "chest"))

# ================================================================ HOMBRERAS (hueso del brazo)
def pauldron(name, kind):
    for side, bone in ((1, "upperarm.l"), (-1, "upperarm.r")):
        p = Part()
        c = Vector((side * 0.3, 0.0, 1.17))
        if kind == "fur":
            p.add(uvsphere, "fur", T(c) @ S(0.24, 0.26, 0.17), r=1.0, u=10, v=6)
            for k in range(6):
                th = 2 * math.pi * k / 6
                p.add(sphere, "fur_d" if k % 2 else "fur", T(c + Vector((0.2 * math.cos(th), 0.22 * math.sin(th), 0.04))), r=0.08, sub=1)
            p.add(cone, "bone", T(c + Vector((side * 0.06, 0, 0.2))) @ R(0, side * 25, 0), r=0.06, h=0.22, seg=6)
        else:
            metal, trim = {"acero": ("M_l", "S"), "oro": ("gold", "white"), "pinchos": ("M_d", "black")}[kind]
            rings = []
            for k in range(5):
                a = math.radians(5 + 80 * k / 4)
                rr = 0.26 * math.sin(a) + 0.02
                zz = 0.2 * math.cos(a)
                rings.append([tuple(c + Vector((rr * math.cos(t2) * 1.0, rr * math.sin(t2) * 1.1, zz - 0.06))) for t2 in [2 * math.pi * j / 10 for j in range(10)]])
            p.add(loft, metal, rings=rings, cap_start=True, cap_end=False)
            p.add(torus, trim, T(c + Vector((0, 0, -0.08))) @ S(1, 1.1, 1), R=0.27, r=0.03, seg=10, rseg=4)
            if kind == "pinchos":
                for (dx, dy) in [(0.05, 0.0), (0.12, -0.1), (0.12, 0.1)]:
                    p.add(cone, "steel", T(c + Vector((side * dx, dy, 0.14))) @ R(0, side * 35, 0), r=0.05, h=0.22, seg=5)
            else:
                p.add(sphere, trim, T(c + Vector((0, 0, 0.15))), r=0.045, sub=1)
        items.append(p.finish(f"hom_{name}{'_l' if side > 0 else '_r'}", bone))

pauldron("acero", "acero")
pauldron("oro", "oro")
pauldron("piel", "fur")
pauldron("pinchos", "pinchos")

# ================================================================ PELO NUEVO (rígido, hueso de la cabeza)
p = Part()  # cresta
for i in range(9):
    t = i / 8
    y = -0.42 + 0.9 * t
    z = 2.2 + 0.12 * math.sin(math.pi * t) - 0.25 * t * t
    p.add(cone, "hair_r" if i % 2 else "hair_r_d", T((0, y, z)) @ R(-20 + 60 * t, 0, 0), r=0.1, h=0.36 - 0.12 * t, seg=4)
items.append(p.finish("pelo_cresta", "head"))

p = Part()  # coleta
p.add(uvsphere, "hair_b", T((0, 0.04, 2.02)) @ S(0.5, 0.52, 0.29), r=1.0, u=12, v=6)
p.add(torus, "hair_b_d", T((0, 0.5, 2.02)) @ R(70, 0, 0), R=0.08, r=0.04, seg=8, rseg=4)
p.add(tube_path, "hair_b", pts=[(0, 0.55, 2.0), (0, 0.72, 1.8), (0, 0.76, 1.55), (0, 0.7, 1.35)], radii=[0.11, 0.12, 0.09, 0.03], seg=7)
items.append(p.finish("pelo_coleta", "head"))

p = Part()  # moño
p.add(uvsphere, "hair_k", T((0, 0.04, 2.02)) @ S(0.5, 0.52, 0.28), r=1.0, u=12, v=6)
p.add(uvsphere, "hair_k", T((0, 0.08, 2.38)), r=0.17, u=8, v=5)
p.add(torus, "S", T((0, 0.08, 2.27)), R=0.12, r=0.035, seg=8, rseg=4)
p.add(cyl, "wood", T((0, 0.08, 2.4)) @ R(0, 70, 0), r1=0.015, r2=0.015, h=0.55, seg=4)
items.append(p.finish("pelo_mono", "head"))

p = Part()  # trenzas
p.add(uvsphere, "hair_y", T((0, 0.05, 2.02)) @ S(0.5, 0.52, 0.29), r=1.0, u=12, v=6)
for side in (1, -1):
    for k in range(5):
        z = 1.86 - 0.13 * k
        p.add(sphere, "hair_y" if k % 2 else "hair_y_d", T((side * (0.5 + 0.02 * k), 0.12, z)), r=0.085 - 0.006 * k, sub=1)
    p.add(cyl, "S", T((side * 0.6, 0.12, 1.2)), r1=0.05, r2=0.05, h=0.06, seg=6)
items.append(p.finish("pelo_trenzas", "head"))

# ================================================================ CARAS Y PELO DE KAYKIT
# Se separa el pelo (casilla 1 de la textura) de cada cabeza humana: queda una
# cara "calva" (el hueco se cierra) y el pelo como pieza aparte. Ambas siguen
# pesadas al esqueleto común.
import os
CHAR_DIR = os.path.dirname(SRC)
HEADS = [("Knight", "Knight_Head", "knight"), ("Mage", "Mage_Head", "mage"),
         ("Rogue_KK", "Rogue_Head", "rogue"), ("Barbarian", "Barbarian_Head", "barbarian"),
         ("Rogue_Hooded", "Rogue_Head_Hooded", "hooded")]


def anime_head(bm, uvb, dl, gi, ez, hair_bvh):
    """Cabeza anime: superelipsoide con la mitad de abajo estrechada hacia una barbilla
    pequeña. La parte alta (cráneo) lleva la marca de UV que la separa luego en
    craneo_<tag>, para ocultarla bajo yelmos."""
    cen = Vector((0.0, -0.02, ez + 0.04))
    RX, RY, RZU, RZD = 0.465, 0.43, 0.42, 0.36
    pexp = 2.35
    res = bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=22, radius=1.0)
    for vv in res["verts"]:
        d = vv.co.copy()
        n = (abs(d.x) ** pexp + abs(d.y) ** pexp + abs(d.z) ** pexp) ** (1 / pexp)
        d = d / max(n, 1e-6)
        x, y, z = d.x * RX, d.y * (RY + (0.04 if d.y < 0 else 0.0)), d.z * (RZU if d.z > 0 else RZD)
        if d.z < 0:
            s = -d.z
            x *= 1 - 0.42 * s ** 1.5                     # mandíbula estrecha
            if d.y < 0:
                z -= 0.07 * s * (-d.y)                   # barbilla un poco más abajo
                y *= 1 - 0.12 * s                        # y algo recogida
            else:
                y *= 1 - 0.45 * s                        # nuca hacia el cuello
                z += 0.10 * s * d.y
        p = cen + Vector((x, y, z))
        if hair_bvh is not None and d.y > -0.55:
            dirv = (p - cen).normalized()
            hit = hair_bvh.ray_cast(cen, dirv, (p - cen).length * 1.2)
            if hit[0] is not None:
                p = cen + dirv * min((p - cen).length, (hit[0] - cen).length - 0.02)
        vv.co = p
        vv[dl][gi] = 1.0
    vset = set(res["verts"])
    for f in bm.faces:
        if all(vv in vset for vv in f.verts):
            f.smooth = True
            c = (sum((vv.co for vv in f.verts), Vector()) / len(f.verts)) - cen
            scalp = c.z > 0.16 and c.y > -0.25
            for l in f.loops:
                l[uvb].uv = (0.06, 0.905) if scalp else (0.06, 0.9)
    # orejas pequeñas
    for side in (1, -1):
        e = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=1.0)
        for vv in e["verts"]:
            pe = Vector((side * (RX * 0.9 + vv.co.x * 0.04), 0.03 + vv.co.y * 0.07, ez - 0.03 + vv.co.z * 0.1))
            if hair_bvh is not None:
                dirv = (pe - cen).normalized()
                hit = hair_bvh.ray_cast(cen, dirv, (pe - cen).length * 1.2)
                if hit[0] is not None:
                    pe = cen + dirv * min((pe - cen).length, (hit[0] - cen).length - 0.02)
            vv.co = pe
            vv[dl][gi] = 1.0
        es = set(e["verts"])
        for f in bm.faces:
            if all(vv in es for vv in f.verts):
                f.smooth = True
                for l in f.loops:
                    l[uvb].uv = (0.06, 0.9)

extra = []
for fname, head, tag in HEADS:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CHAR_DIR, fname + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    src = [o for o in new if o.name.startswith(head)][0]
    other_arm = [o for o in new if o.type == "ARMATURE"][0]
    for o in new:
        if o is not src and o is not other_arm:
            bpy.data.objects.remove(o, do_unlink=True)
    mw = src.matrix_world.copy()
    src.parent = arm
    src.matrix_world = mw
    for m in src.modifiers:
        if m.type == "ARMATURE":
            m.object = arm
    bpy.data.objects.remove(other_arm, do_unlink=True)
    head_bb = (Vector([min(v.co[i] for v in src.data.vertices) for i in range(3)]),
               Vector([max(v.co[i] for v in src.data.vertices) for i in range(3)]))
    hair = src.copy()
    hair.data = src.data.copy()
    bpy.context.scene.collection.objects.link(hair)
    src.name = "cara_" + tag
    hair.name = "pelo_" + tag

    def cell_of(me, poly, uvl):
        u = sum(uvl.data[i].uv[0] for i in poly.loop_indices) / poly.loop_total
        v = sum(uvl.data[i].uv[1] for i in poly.loop_indices) / poly.loop_total
        return min(3, int((1 - v) * 4)) * 8 + min(7, int(u * 8))

    # pelo original como BVH: el cráneo liso no debe asomar por fuera de él
    from mathutils.bvhtree import BVHTree
    bmh = bmesh.new()
    bmh.from_mesh(src.data)
    uvh = bmh.loops.layers.uv.active
    bmesh.ops.delete(bmh, geom=[f for f in bmh.faces if (min(3, int((1 - sum(l[uvh].uv[1] for l in f.loops) / len(f.loops)) * 4)) * 8
                                                     + min(7, int(sum(l[uvh].uv[0] for l in f.loops) / len(f.loops) * 8))) != 1
                                    or (f.calc_center_median().z < 1.75 and f.calc_center_median().y < -0.25)], context="FACES")
    hair_bvh = BVHTree.FromBMesh(bmh)
    bmh.free()

    for ob, keep_hair in (((src, False), (hair, True)) if tag != "hooded" else ()):
        me = ob.data
        uvl = me.uv_layers.active
        bm = bmesh.new()
        bm.from_mesh(me)
        uvb = bm.loops.layers.uv.active
        kill = []
        for f in bm.faces:
            u = sum(l[uvb].uv[0] for l in f.loops) / len(f.loops)
            v = sum(l[uvb].uv[1] for l in f.loops) / len(f.loops)
            is_hair = (min(3, int((1 - v) * 4)) * 8 + min(7, int(u * 8))) == 1
            if is_hair != keep_hair:
                kill.append(f)
        if keep_hair:
            # las cejas de KayKit son islas del color del pelo delante de la cara: fuera
            # (la cara anime lleva sus propias cejas finas)
            eyez = [f.calc_center_median().z for f in bm.faces
                    if (min(3, int((1 - sum(l[uvb].uv[1] for l in f.loops) / len(f.loops)) * 4)) * 8
                        + min(7, int(sum(l[uvb].uv[0] for l in f.loops) / len(f.loops) * 8))) == 2
                    and f.calc_center_median().y < -0.2]
            if eyez:
                ezc = sum(eyez) / len(eyez)
                keep = set(bm.faces) - set(kill)
                seen = set()
                for f0 in keep:
                    if f0 in seen:
                        continue
                    isl, stack = [], [f0]
                    seen.add(f0)
                    while stack:
                        f = stack.pop()
                        isl.append(f)
                        for e in f.edges:
                            for g in e.link_faces:
                                if g in keep and g not in seen:
                                    seen.add(g)
                                    stack.append(g)
                    cc = sum((f.calc_center_median() for f in isl), Vector()) / len(isl)
                    if len(isl) < 400 and cc.y < -0.25 and ezc + 0.02 < cc.z < ezc + 0.25:
                        kill += isl
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        if False:
            # cráneo liso de piel (superelipsoide) que rellena lo que tapaba el pelo
            dl = bm.verts.layers.deform.verify()
            gi = ob.vertex_groups["head"].index
            mn, mx = head_bb
            c = (mn + mx) / 2
            rad = (mx - mn) / 2
            cen = Vector((c.x, c.y + rad.y * 0.12, c.z + rad.z * 0.02))
            rr = Vector((rad.x * 0.93, rad.y * 0.86, rad.z * 0.93))
            res = bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=1.0)
            pexp = 2.6
            for vv in res["verts"]:
                d = vv.co.copy()
                n = (abs(d.x) ** pexp + abs(d.y) ** pexp + abs(d.z) ** pexp) ** (1 / pexp)
                d = d / max(n, 1e-6)
                pp = Vector((cen.x + d.x * rr.x, cen.y + d.y * rr.y, cen.z + d.z * rr.z))
                dirv = (pp - cen).normalized()
                hit = hair_bvh.ray_cast(cen, dirv, (pp - cen).length * 1.2)
                if hit[0] is not None:
                    pp = cen + dirv * min((pp - cen).length, (hit[0] - cen).length - 0.025)
                vv.co = pp
                vv[dl][gi] = 1.0
            vset = set(res["verts"])
            for f in bm.faces:
                if all(vv in vset for vv in f.verts):
                    f.smooth = False
                    for l in f.loops:
                        l[uvb].uv = (0.06, 0.94)   # casilla 0: piel
        bm.to_mesh(me)
        bm.free()
    # el pelo y la barba de KayKit se estrechan como la mandíbula de la cabeza anime
    if tag != "hooded":
        for v in hair.data.vertices:
            if v.co.z < 1.646:
                sj = min(1.0, (1.646 - v.co.z) / 0.36)
                v.co.x *= 1 - 0.42 * sj ** 1.5
    # nariz pequeña y brillo en los ojos para dar más vida a la cara
    bm = bmesh.new()
    bm.from_mesh(src.data)
    uvb = bm.loops.layers.uv.active
    dl = bm.verts.layers.deform.verify()
    gi = src.vertex_groups["head"].index
    eyes = {1: [], -1: []}
    for f in bm.faces:
        u = sum(l[uvb].uv[0] for l in f.loops) / len(f.loops)
        v = sum(l[uvb].uv[1] for l in f.loops) / len(f.loops)
        if (min(3, int((1 - v) * 4)) * 8 + min(7, int(u * 8))) == 2:
            c = f.calc_center_median()
            if c.y < -0.2:
                eyes[1 if c.x > 0 else -1] += [vv.co.copy() for vv in f.verts]
    allp = eyes[1] + eyes[-1]
    if allp:
        # ---- cabeza anime nueva: se quitan la piel, la nariz, las orejas y los ojos de
        # KayKit y se pone una cabeza lisa de cráneo redondo, mandíbula estrecha y
        # barbilla pequeña. El resto de la malla (capucha...) se conserva.
        ez = sum(q.z for q in allp) / len(allp)
        kill = []
        for f in bm.faces:
            u = sum(l[uvb].uv[0] for l in f.loops) / len(f.loops)
            v = sum(l[uvb].uv[1] for l in f.loops) / len(f.loops)
            if tag != "hooded" or (min(3, int((1 - v) * 4)) * 8 + min(7, int(u * 8))) in (0, 2):
                kill.append(f)   # (pendientes y demás detalles de la cabeza vieja ya no encajan)
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        bmesh.ops.delete(bm, geom=[vv for vv in bm.verts if not vv.link_faces], context="VERTS")
        anime_head(bm, uvb, dl, gi, ez, None if tag == "hooded" else hair_bvh)
    bm.to_mesh(src.data)
    bm.free()
    # ---- ojos anime (calcomanías proyectadas sobre la cara) -----------------
    # Los ojos originales (casilla 2) se pintan de piel y se sustituyen por capas
    # planas pegadas a la superficie: blanco, iris, pupila, brillos, pestañas,
    # ceja, boca y rubor. Un juego por estilo (f/m) y color de iris.
    from mathutils.bvhtree import BVHTree
    allp_e = eyes[1] + eyes[-1]
    bm = bmesh.new()
    bm.from_mesh(src.data)
    uvb = bm.loops.layers.uv.active
    eye_f = set()
    for f in bm.faces:
        u = sum(l[uvb].uv[0] for l in f.loops) / len(f.loops)
        v = sum(l[uvb].uv[1] for l in f.loops) / len(f.loops)
        if (min(3, int((1 - v) * 4)) * 8 + min(7, int(u * 8))) == 2:
            for l in f.loops:
                l[uvb].uv = (0.06, 0.92)
            if f.calc_center_median().y < -0.2:
                eye_f.add(f)
    # aplanar los ojos en relieve de KayKit y casi toda la nariz: la cara anime es lisa
    # los ojos de KayKit son islas sueltas sobre la cara: se quitan
    bmesh.ops.delete(bm, geom=list(eye_f), context="FACES")
    # sombreado suave en toda la cara
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(src.data)
    bvh = BVHTree.FromBMesh(bm)
    bm.free()

    def surf(x, z, off):
        hit = bvh.ray_cast(Vector((x, -3.0, z)), Vector((0, 1, 0)))
        if hit[0] is not None:
            return Vector((x, hit[0].y - off, z))
        q, n, _i, _d = bvh.find_nearest(Vector((x, -0.3, z)))
        return q + n * off

    def decal(part, color, pts2d, off):
        # anillos concéntricos proyectados uno a uno: la calcomanía sigue la curva de la cara
        bmx = part.bm
        cx = sum(p[0] for p in pts2d) / len(pts2d)
        cz = sum(p[1] for p in pts2d) / len(pts2d)
        rings = []
        for t in (0.34, 0.67, 1.0):
            rings.append([bmx.verts.new(surf(cx + (x - cx) * t, cz + (z - cz) * t, off)) for x, z in pts2d])
        cv = bmx.verts.new(surf(cx, cz, off))
        n = len(pts2d)
        faces = []
        for k in range(n):
            faces.append(bmx.faces.new((cv, rings[0][k], rings[0][(k + 1) % n])))
            for r in range(2):
                a, b = rings[r], rings[r + 1]
                faces.append(bmx.faces.new((a[k], b[k], b[(k + 1) % n], a[(k + 1) % n])))
        for ff in faces:
            ff.normal_update()
        if sum(ff.normal.y for ff in faces) > 0:
            for ff in faces:
                ff.normal_flip()
        for ff in faces:
            ff[part.col] = SW.index(color)

    def ellipse(cx, cz, rx, rz, n=16, a0=0.0, a1=2 * math.pi):
        return [(cx + rx * math.cos(a0 + (a1 - a0) * k / (n - 1 if a1 - a0 < 6.28 else n)),
                 cz + rz * math.sin(a0 + (a1 - a0) * k / (n - 1 if a1 - a0 < 6.28 else n))) for k in range(n)]

    def band(cx, cz, rx, rz, a0, a1, th_in, th_out, n=12, flick=0.0, side=1):
        """Arco grueso (pestañas, cejas, boca): de a0 a a1 sobre una elipse."""
        outer, inner = [], []
        for k in range(n):
            t = k / (n - 1)
            a = a0 + (a1 - a0) * t
            w = math.sin(math.pi * t) ** 0.5
            ro = (rx + th_out * w, rz + th_out * w)
            ri = (rx - th_in * w, rz - th_in * w)
            outer.append((cx + ro[0] * math.cos(a), cz + ro[1] * math.sin(a)))
            inner.append((cx + ri[0] * math.cos(a), cz + ri[1] * math.sin(a)))
        pts = outer + list(reversed(inner))
        if flick:
            # rabillo hacia fuera y arriba
            ox, oz = outer[0] if side * math.cos(a0) > 0 else outer[-1]
            pts.insert(0 if side * math.cos(a0) > 0 else len(outer), (ox + side * flick, oz + flick * 0.5))
        return pts

    allp = eyes[1] + eyes[-1]
    if allp:
        ez0 = sum(q.z for q in allp) / len(allp)
        for style in ("f", "m"):
            for ic in ("b", "g", "a", "v", "r"):
                p = Part()
                H = (0.25 if style == "f" else 0.21) * (0.88 if tag == "hooded" else 1.0)
                W = 0.19 * (0.92 if tag == "hooded" else 1.0)
                for side, pts in eyes.items():
                    if not pts:
                        continue
                    cx = sum(q.x for q in pts) / len(pts) * 1.04
                    cz = ez0 + (0.015 if tag != "hooded" else -0.02)
                    decal(p, "white", ellipse(cx, cz, W / 2, H / 2, 20), 0.003)
                    decal(p, "iris_%s_d" % ic, ellipse(cx - side * 0.004, cz - 0.006, W * 0.34, H * 0.42, 18), 0.0045)
                    decal(p, "iris_" + ic, ellipse(cx - side * 0.004, cz - 0.03, W * 0.27, H * 0.25, 16), 0.006)
                    decal(p, "black", ellipse(cx - side * 0.004, cz - 0.002, W * 0.13, H * 0.2, 12), 0.0075)
                    decal(p, "white", ellipse(cx + side * 0.022, cz + 0.035, W * 0.12, H * 0.11, 10), 0.009)
                    decal(p, "white", ellipse(cx - side * 0.03, cz - 0.045, W * 0.06, H * 0.05, 8), 0.009)
                    # pestañas: arco superior grueso con rabillo
                    a0, a1 = (math.radians(5), math.radians(175))
                    decal(p, "black", band(cx, cz + 0.004, W / 2 + 0.006, H / 2, a0, a1, 0.012, 0.022 if style == "f" else 0.014,
                                           14, flick=0.035 if style == "f" else 0.0, side=side), 0.0095)
                    # línea inferior corta
                    decal(p, "black", band(cx, cz, W / 2, H / 2, math.radians(-15) if side > 0 else math.radians(-135),
                                           math.radians(-45) if side > 0 else math.radians(-165), 0.004, 0.006, 6), 0.0085)
                    # ceja
                    bz = cz + H / 2 + 0.06
                    decal(p, "brow", band(cx + side * 0.012, bz - (0.22 if style == "m" else 0.12), W * (0.62 if style == "m" else 0.56), 0.22 if style == "m" else 0.12,
                                          math.radians(68 if style == "m" else 58), math.radians(112 if style == "m" else 122), 0.008 if style == "m" else 0.005, 0.016 if style == "m" else 0.009, 10), 0.008)
                    # rubor
                    decal(p, "blush", ellipse(cx + side * 0.03, cz - H / 2 - 0.05, 0.05, 0.022, 12), 0.005)
                # boca pequeña
                mz = ez0 - 0.23
                decal(p, "mouth", band(0, mz + 0.03, 0.035, 0.03, math.radians(200), math.radians(340), 0.004, 0.007, 8), 0.006)
                extra.append(p.finish("ojos_%s_%s_%s" % (tag, style, ic), "head", recalc=False))
    if tag != "hooded":
        # el cráneo liso va aparte: se oculta bajo yelmos y capuchas
        sk_ob = src.copy()
        sk_ob.data = src.data.copy()
        bpy.context.scene.collection.objects.link(sk_ob)
        sk_ob.name = "craneo_" + tag
        for ob, keep in ((src, False), (sk_ob, True)):
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            uvb = bm.loops.layers.uv.active
            kill = [f for f in bm.faces if all(abs(l[uvb].uv[0] - 0.06) < 1e-4 and abs(l[uvb].uv[1] - 0.905) < 1e-4 for l in f.loops) != keep]
            bmesh.ops.delete(bm, geom=kill, context="FACES")
            bm.to_mesh(ob.data)
            bm.free()
        extra.append(sk_ob)
    if tag == "hooded":
        bpy.data.objects.remove(hair, do_unlink=True)
        extra.append(src)
    else:
        extra += [src, hair]
    # variante femenina: la misma cara con pestañas
    fem = src.copy()
    fem.data = src.data.copy()
    bpy.context.scene.collection.objects.link(fem)
    fem.name = "cara_" + tag + "_f"
    gi = fem.vertex_groups["head"].index
    bm = bmesh.new()
    bm.from_mesh(fem.data)
    uvb = bm.loops.layers.uv.active
    dl = bm.verts.layers.deform.verify()
    eyes = {1: [], -1: []}
    for f in bm.faces:
        u = sum(l[uvb].uv[0] for l in f.loops) / len(f.loops)
        v = sum(l[uvb].uv[1] for l in f.loops) / len(f.loops)
        if (min(3, int((1 - v) * 4)) * 8 + min(7, int(u * 8))) == 2:
            c = f.calc_center_median()
            if c.y < -0.2:
                eyes[1 if c.x > 0 else -1] += [vv.co.copy() for vv in f.verts]
    bm.to_mesh(fem.data)
    bm.free()
    extra.append(fem)

# ---------------------------------------------------------------- exportar
for o in bpy.data.objects:
    o.select_set(o in items or o in extra or o == arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_animations=False,
                          export_skins=True, export_apply=False, export_image_format="NONE" if False else "AUTO")
print("OK", len(items), "piezas ->", OUT)
