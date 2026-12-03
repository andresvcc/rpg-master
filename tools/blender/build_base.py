# Blender (4.0) headless: convierte un cuerpo base esculpido (OBJ de ZBrush, pose A)
# en un personaje para Táctica con el esqueleto de KayKit.
#  1. escala y centra (pies en z=0, frente -Y), reduce polígonos
#  2. localiza articulaciones (piernas, hombros, manos, cuello) por cortes de la malla
#  3. arma un esqueleto provisional en pose A, pesa la malla y la lleva a pose T
#  4. esqueleto final: los huesos de KayKit (misma orientación) movidos a esas articulaciones
# Uso: blender -b -P build_base.py -- base.obj Knight.glb salida.glb sufijo(m|f)
import bpy, bmesh, sys, math, os
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
OBJ, KK, OUT, SUF = argv
H = 2.1                     # altura final (unidades del esqueleto de KayKit)
FACES = 6000

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=KK)
kk = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
for o in list(bpy.data.objects):
    if o.type != "ARMATURE":
        bpy.data.objects.remove(o, do_unlink=True)
kk.name = "Rig"
# solo deforman los huesos del cuerpo (no los de control IK de KayKit)
DEFORM = {"hips", "spine", "chest", "head"} | {b + "." + sd for b in ("upperarm", "lowerarm", "wrist", "hand", "handslot",
                                                                  "upperleg", "lowerleg", "foot", "toes") for sd in ("l", "r")}
for b in kk.data.bones:
    b.use_deform = b.name in DEFORM and not b.name.startswith("handslot")

bpy.ops.wm.obj_import(filepath=OBJ)
body = bpy.context.selected_objects[0]
bpy.context.view_layer.objects.active = body
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = body.data
zs = [v.co.z for v in me.vertices]
h0 = max(zs) - min(zs)
s = H / h0
xs = [v.co.x for v in me.vertices]
cx = (max(xs) + min(xs)) / 2
feet = [v.co for v in me.vertices if v.co.z < min(zs) + h0 * 0.08]
cy = sum(p.y for p in feet) / len(feet)
for v in me.vertices:
    v.co = Vector(((v.co.x - cx) * s, (v.co.y - cy) * s, (v.co.z - min(zs)) * s))

# islas: cuerpo (la mayor), cabeza (la más alta grande), manos y orejas
bm = bmesh.new(); bm.from_mesh(me)
seen = set(); isl = []
for v0 in bm.verts:
    if v0 in seen: continue
    st = [v0]; seen.add(v0); ids = []
    while st:
        v = st.pop(); ids.append(v.index)
        for e in v.link_edges:
            w = e.other_vert(v)
            if w not in seen: seen.add(w); st.append(w)
    isl.append(ids)
bm.free()
isl.sort(key=len, reverse=True)
co = [v.co.copy() for v in me.vertices]
def cen(ids): return sum((co[i] for i in ids), Vector()) / len(ids)
body_ids = isl[0]
rest = isl[1:]
head_ids = max(rest, key=lambda ids: cen(ids).z * (len(ids) > 2000))
hands = sorted(sorted([ids for ids in rest if ids is not head_ids], key=len, reverse=True)[:2], key=lambda ids: cen(ids).x)
small = [ids for ids in rest if ids is not head_ids and ids not in hands]
print("islas", len(body_ids), len(head_ids), [len(h) for h in hands], [len(x) for x in small])
hand_r, hand_l = cen(hands[0]), cen(hands[-1])          # -x = derecha del personaje (mira a -Y)
head_bot = min(co[i].z for i in head_ids)
head_c = cen(head_ids)
# cabeza algo más pequeña que la escultura (para compartir ropa y tocados con los
# esqueletos y que los sombreros no queden enormes): se escala desde la base del cráneo
HEAD = float(os.environ.get("HEAD", "0.8"))
if HEAD != 1.0:
    piv = Vector((0.0, head_c.y, head_bot))
    for ids in [head_ids] + small:
        for i in ids:
            p = piv + (co[i] - piv) * HEAD
            me.vertices[i].co = p
            co[i] = p
    head_c = cen(head_ids)
    print("cabeza escalada", HEAD)

# articulaciones
bco = [co[i] for i in body_ids]
def slice_(z0, z1): return [p for p in bco if z0 <= p.z < z1]
crotch = None
for k in range(10, 60):
    z = H * k / 100
    sl = slice_(z, z + H * 0.01)
    if any(abs(p.x) < H * 0.01 for p in sl):
        crotch = z; break
legx = sum(abs(p.x) for p in slice_(H * 0.1, H * 0.15)) / max(1, len(slice_(H * 0.1, H * 0.15)))
neck = head_bot
torso_sl = [p for p in slice_(neck - H * 0.08, neck - H * 0.06) if abs(p.x) < abs(hand_l.x) * 0.6]
shx = max(abs(p.x) for p in torso_sl) * 0.75
shz = neck - H * 0.06
print("crotch %.3f legx %.3f neck %.3f sh (%.3f,%.3f) hand %s" % (crotch, legx, neck, shx, shz, hand_l))
J = {}
J["hips"] = Vector((0, 0, crotch + H * 0.03))
J["spine"] = Vector((0, 0, crotch + (neck - crotch) * 0.35))
J["chest"] = Vector((0, 0, crotch + (neck - crotch) * 0.68))
J["head"] = Vector((0, 0, neck))
def arm_line(sgn, sh, hd):
    """Línea media del brazo: centroides de la malla en tramos desde el hombro."""
    pts = [p for p in bco if sgn * p.x > shx * 0.9 and p.z < shz + 0.04 and p.z > crotch - 0.05
           and (p - sh).length < (hd - sh).length * 1.05]
    d = (hd - sh)
    bins = {}
    for p in pts:
        t = (p - sh).dot(d) / d.length_squared
        if 0.05 < t < 1.0:
            bins.setdefault(int(t * 14), []).append(p)
    return [sum(b, Vector()) / len(b) for k, b in sorted(bins.items()) if len(b) > 5]

for sd, sgn, hc in (("l", 1, hand_l), ("r", -1, hand_r)):
    sh = Vector((sgn * shx, 0, shz))
    hd = hc.copy()
    line = arm_line(sgn, sh, hd)
    sh = Vector((sgn * shx, line[0].y if line else 0, shz))
    wr = line[-1] if line else sh + (hd - sh) * 0.84
    chord = (wr - sh)
    el = max(line, key=lambda p: (p - sh).cross(chord.normalized()).length) if line else sh + chord * 0.5
    if (el - sh).length < chord.length * 0.3 or (el - sh).length > chord.length * 0.7:
        el = min(line, key=lambda p: abs((p - sh).length - chord.length * 0.5)) if line else sh + chord * 0.5
    print("brazo", sd, "hombro", sh, "codo", el, "muñeca", wr, "mano", hd); print("linea", [tuple(round(c, 3) for c in p) for p in line])
    J["upperarm." + sd] = sh
    J["lowerarm." + sd] = el
    J["wrist." + sd] = wr
    J["hand." + sd] = wr + (hd - wr) * 0.5
    J["handslot." + sd] = hd + (hd - wr).normalized() * 0.03
    J["upperleg." + sd] = Vector((sgn * legx, 0, crotch))
    ank = H * 0.055
    J["lowerleg." + sd] = Vector((sgn * legx, 0, (crotch + ank) / 2))
    J["foot." + sd] = Vector((sgn * legx, 0, ank))
    J["toes." + sd] = Vector((sgn * legx, -H * 0.05, H * 0.012))
# brazo en pose T: la mano pasa a la horizontal (dirección del brazo de KayKit)
kkb = kk.data.bones
def kk_dir(a, b): return (kkb[b].head_local - kkb[a].head_local).normalized()

CHAIN = {"upperarm": "lowerarm", "lowerarm": "wrist", "wrist": "hand", "hand": "handslot", "handslot": "handslot"}
# ---- 1) esqueleto provisional en pose A con los huesos de brazo y la malla pesada
def make_arm(name, joints, use_kk_orient):
    bpy.ops.object.select_all(action="DESELECT")
    if use_kk_orient:
        a = kk.copy(); a.data = kk.data.copy(); bpy.context.scene.collection.objects.link(a)
    else:
        a = kk.copy(); a.data = kk.data.copy(); bpy.context.scene.collection.objects.link(a)
    a.name = name
    bpy.context.view_layer.objects.active = a
    a.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = a.data.edit_bones
    # hijos para calcular la cola
    kids = {}
    for b in eb:
        if b.parent: kids.setdefault(b.parent.name, []).append(b.name)
    for b in eb:
        if b.name in joints:
            m = b.matrix.copy()
            L = b.length
            if not use_kk_orient:
                # orientar hacia el hijo de la cadena
                ch = [c for c in kids.get(b.name, []) if c in joints]
                if ch:
                    d = (joints[ch[0]] - joints[b.name])
                    if d.length > 1e-4:
                        b.head = joints[b.name]; b.tail = joints[b.name] + d; continue
            m.translation = joints[b.name]
            if use_kk_orient and b.name.split(".")[0] in CHAIN:
                # el brazo queda en pose A: el marco de KayKit se gira lo que va de su
                # tramo (pose T) al de la malla, así las animaciones lo llevan a su sitio
                sd = b.name.split(".")[1]
                nxt = CHAIN[b.name.split(".")[0]] + "." + sd
                cur = b.name
                if nxt == b.name:
                    cur = "hand." + sd
                q0 = kk_dir(cur, nxt)
                q = q0.rotation_difference((joints[nxt] - joints[cur]).normalized())
                m = Matrix.LocRotScale(joints[b.name], q.to_matrix() @ m.to_3x3(), None)
            b.matrix = m
            b.length = L * (H / 2.4)
    bpy.ops.object.mode_set(mode="OBJECT")
    return a

import os
if os.environ.get('JOINTS_ONLY'): sys.exit(0)
# pesos automáticos sobre la malla completa
def bind(mesh, arm):
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True); arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    # cabeza, manos y orejas: rígidas
    vg = {g.name: g for g in mesh.vertex_groups}
    def rigid(ids, bone):
        for g in mesh.vertex_groups:
            g.remove(ids)
        if bone not in vg:
            vg[bone] = mesh.vertex_groups.new(name=bone)
        vg[bone].add(ids, 1.0, "REPLACE")
    rigid(head_ids, "head")
    for ids in small: rigid(ids, "head")
    rigid(hands[0], "hand.r"); rigid(hands[-1], "hand.l")
    # los pesos automáticos cuelan el brazo en la cadera y la barriga (en pose A el brazo
    # pasa muy cerca): todo vértice lejos del hueso del brazo deja de seguirlo
    from mathutils.geometry import intersect_point_line
    def seg_d(p, a, b):
        q, t = intersect_point_line(p, a, b)
        t = max(0.0, min(1.0, t))
        return (p - (a + (b - a) * t)).length
    gi = {g.name: g.index for g in mesh.vertex_groups}
    armg = {gi[n]: n for n in gi if n.split(".")[0] in ("upperarm", "lowerarm", "wrist", "hand", "handslot")}
    fixed = 0
    for v in mesh.data.vertices:
        ws = {g.group: g.weight for g in v.groups}
        if not any(k in armg and w > 0 for k, w in ws.items()):
            continue
        sd = "l" if v.co.x > 0 else "r"
        d = min(seg_d(v.co, J["upperarm." + sd], J["lowerarm." + sd]), seg_d(v.co, J["lowerarm." + sd], J["wrist." + sd]),
                seg_d(v.co, J["wrist." + sd], J["handslot." + sd]))
        if d < 0.075:
            continue
        for k in list(ws):
            if k in armg:
                mesh.vertex_groups[k].remove([v.index]); ws.pop(k)
        tot = sum(ws.values())
        if tot < 1e-4:
            bone = "chest" if v.co.z > J["chest"].z else ("spine" if v.co.z > J["spine"].z else "hips")
            mesh.vertex_groups[gi[bone]].add([v.index], 1.0, "REPLACE")
        else:
            for k, w in ws.items():
                mesh.vertex_groups[k].add([v.index], w / tot, "REPLACE")
        fixed += 1
    print("pesos de brazo quitados del torso:", fixed)
# reducir polígonos
dec = body.modifiers.new("dec", "DECIMATE")
dec.ratio = FACES / len(me.polygons)
bpy.context.view_layer.objects.active = body
bpy.ops.object.modifier_apply(modifier="dec")
# recalcular islas tras reducir (por posición)
me = body.data
def nearest_island(p):
    if (p - head_c).length < (H * 0.25) and p.z > head_bot - 0.01: return "head"
    return None
bm = bmesh.new(); bm.from_mesh(me)
seen = set(); isl = []
for v0 in bm.verts:
    if v0 in seen: continue
    st = [v0]; seen.add(v0); ids = []
    while st:
        v = st.pop(); ids.append(v.index)
        for e in v.link_edges:
            w = e.other_vert(v)
            if w not in seen: seen.add(w); st.append(w)
    isl.append(ids)
bm.free()
isl.sort(key=len, reverse=True)
co = [v.co.copy() for v in me.vertices]
body_ids = isl[0]; rest = isl[1:]
head_ids = max(rest, key=lambda ids: cen(ids).z * (len(ids) > 50))
hands = sorted(sorted([ids for ids in rest if ids is not head_ids], key=len, reverse=True)[:2], key=lambda ids: cen(ids).x)
small = [ids for ids in rest if ids is not head_ids and ids not in hands]
for p in me.polygons: p.use_smooth = True

# ---- manos: se cambian por esferas (más simple y el arma se sujeta sin problemas)
BALL = float(os.environ.get("BALL", "1.8"))
bm = bmesh.new(); bm.from_mesh(me)
bm.verts.ensure_lookup_table()
kill = set(hands[0]) | set(hands[-1])
bvs = [bm.verts[i].co.copy() for i in body_ids]
balls = []
for sd in ("l", "r"):
    wr = J["wrist." + sd]; d = (J["handslot." + sd] - wr).normalized()
    ring = [(c - wr) - d * (c - wr).dot(d) for c in bvs if abs((c - wr).dot(d)) < 0.012 and (c - wr).length < 0.06]
    rw = sum(v.length for v in ring) / max(len(ring), 1)
    r = rw * BALL
    c = wr + d * r * 0.75
    print("bola", sd, "muñeca r %.4f" % rw, "radio %.4f" % r, "centro", c, len(ring))
    balls.append((sd, c, r))
    # el arma se sujeta en el centro de la bola
    J["hand." + sd] = wr + d * r * 0.35
    J["handslot." + sd] = c
bmesh.ops.delete(bm, geom=[bm.verts[i] for i in kill], context="VERTS")
ball_ids = {}
for sd, c, r in balls:
    res = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=r, matrix=Matrix.Translation(c))
    ball_ids[sd] = res["verts"]
for f in bm.faces: f.smooth = True
bm.verts.index_update()
bm.to_mesh(me)
hands = [[v.index for v in ball_ids["r"]], [v.index for v in ball_ids["l"]]]
nb = len(me.vertices) - sum(len(h) for h in hands)
bm.free()
# los índices cambiaron: recalcular cabeza, cuerpo y orejas por islas
bm = bmesh.new(); bm.from_mesh(me)
seen = set(); isl = []
for v0 in bm.verts:
    if v0 in seen: continue
    st = [v0]; seen.add(v0); ids = []
    while st:
        v = st.pop(); ids.append(v.index)
        for e in v.link_edges:
            w = e.other_vert(v)
            if w not in seen: seen.add(w); st.append(w)
    isl.append(ids)
bm.free()
isl.sort(key=len, reverse=True)
hs = set(hands[0]) | set(hands[1])
isl = [i for i in isl if i[0] not in hs]
co = [v.co.copy() for v in me.vertices]
body_ids = isl[0]; rest = isl[1:]
head_ids = max(rest, key=lambda ids: cen(ids).z * (len(ids) > 50))
small = [ids for ids in rest if ids is not head_ids]
for p in me.polygons: p.use_smooth = True

# ---- cara anime: capas planas proyectadas sobre la cabeza (ojos, pestañas, cejas, rubor)
from mathutils.bvhtree import BVHTree
hbm = bmesh.new(); hbm.from_mesh(me)
hset = set(head_ids)
bmesh.ops.delete(hbm, geom=[v for v in hbm.verts if v.index not in hset], context="VERTS")
hbvh = BVHTree.FromBMesh(hbm)
hp = [v.co.copy() for v in hbm.verts]
hbm.free()
hz0, hz1 = min(p.z for p in hp), max(p.z for p in hp)
hx = max(abs(p.x) for p in hp)
nose = min((p for p in hp if hz0 + (hz1 - hz0) * 0.15 < p.z < hz0 + (hz1 - hz0) * 0.5), key=lambda p: p.y)
HH = hz1 - hz0
ez = nose.z + HH * 0.1
print("cabeza", hz0, hz1, "nariz", nose)

def surf(x, z, off):
    hit = hbvh.ray_cast(Vector((x, -5.0, z)), Vector((0, 1, 0)))
    if hit[0] is not None:
        return Vector((x, hit[0].y - off, z))
    q, n, _i, _d = hbvh.find_nearest(Vector((x, -1.0, z)))
    return q + n * off
COLS = {"white": (1, 1, 1), "black": (0.05, 0.04, 0.05), "iris": (0.33, 0.7, 0.94), "iris_d": (0.11, 0.3, 0.6),
        "brow": (0.29, 0.2, 0.15), "blush": (0.96, 0.62, 0.6), "mouth": (0.66, 0.26, 0.29)}
dbm = bmesh.new()
dcol = dbm.faces.layers.int.new("c")
names = list(COLS)
def decal(color, pts2d, off):
    cx = sum(p[0] for p in pts2d) / len(pts2d); cz = sum(p[1] for p in pts2d) / len(pts2d)
    rings = [[dbm.verts.new(surf(cx + (x - cx) * t, cz + (z - cz) * t, off)) for x, z in pts2d] for t in (0.34, 0.67, 1.0)]
    cv = dbm.verts.new(surf(cx, cz, off)); n = len(pts2d); fs = []
    for k in range(n):
        fs.append(dbm.faces.new((cv, rings[0][k], rings[0][(k + 1) % n])))
        for r in range(2):
            a, b = rings[r], rings[r + 1]
            fs.append(dbm.faces.new((a[k], b[k], b[(k + 1) % n], a[(k + 1) % n])))
    for f in fs: f.normal_update()
    if sum(f.normal.y for f in fs) > 0:
        for f in fs: f.normal_flip()
    for f in fs: f[dcol] = names.index(color)
def ellipse(cx, cz, rx, rz, n=18):
    return [(cx + rx * math.cos(2 * math.pi * k / n), cz + rz * math.sin(2 * math.pi * k / n)) for k in range(n)]
def band(cx, cz, rx, rz, a0, a1, ti, to, n=12):
    o, i = [], []
    for k in range(n):
        t = k / (n - 1); a = a0 + (a1 - a0) * t; w = math.sin(math.pi * t) ** 0.5
        o.append((cx + (rx + to * w) * math.cos(a), cz + (rz + to * w) * math.sin(a)))
        i.append((cx + (rx - ti * w) * math.cos(a), cz + (rz - ti * w) * math.sin(a)))
    return o + list(reversed(i))
fem = SUF == "f"
W = HH * 0.2; Hh = HH * (0.26 if fem else 0.22)
o = HH * 0.004
for side in (1, -1):
    cx = side * hx * 0.36; cz = ez
    decal("white", ellipse(cx, cz, W / 2, Hh / 2, 22), o)
    decal("iris_d", ellipse(cx - side * W * 0.03, cz - Hh * 0.03, W * 0.34, Hh * 0.42), o * 1.5)
    decal("iris", ellipse(cx - side * W * 0.03, cz - Hh * 0.14, W * 0.27, Hh * 0.25), o * 2)
    decal("black", ellipse(cx - side * W * 0.03, cz - Hh * 0.01, W * 0.13, Hh * 0.2, 12), o * 2.5)
    decal("white", ellipse(cx + side * W * 0.12, cz + Hh * 0.17, W * 0.12, Hh * 0.11, 10), o * 3)
    decal("white", ellipse(cx - side * W * 0.16, cz - Hh * 0.21, W * 0.06, Hh * 0.05, 8), o * 3)
    decal("black", band(cx, cz + Hh * 0.02, W / 2 + W * 0.03, Hh / 2, math.radians(5), math.radians(175), W * 0.035, W * (0.08 if fem else 0.05), 14), o * 3.2)
    decal("brow", band(cx + side * W * 0.06, cz + Hh / 2 + HH * 0.06 - HH * 0.2, W * 0.62, HH * 0.2, math.radians(70), math.radians(110), W * 0.03, W * 0.06, 10), o)
    decal("blush", ellipse(cx + side * W * 0.15, cz - Hh / 2 - HH * 0.06, W * 0.28, HH * 0.025, 12), o)
decal("mouth", band(0, nose.z - HH * 0.075 + W * 0.12, W * 0.16, W * 0.12, math.radians(205), math.radians(335), W * 0.015, W * 0.03, 8), o)
dme = bpy.data.meshes.new("cara_" + SUF); dbm.to_mesh(dme)
for nm in names:
    m = bpy.data.materials.new(nm); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs[0].default_value = COLS[nm] + (1,)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
    dme.materials.append(m)
for poly, f in zip(dme.polygons, dbm.faces): poly.material_index = f[dcol]
dbm.free()
deco = bpy.data.objects.new("cara_anime_" + SUF, dme); bpy.context.scene.collection.objects.link(deco)

# ---- 2) esqueleto final con la orientación de KayKit
fin = make_arm("RigBase", J, True)
bind(body, fin)
body.name = "cuerpo_base_" + SUF
deco.parent = fin
md = deco.modifiers.new("arm", "ARMATURE"); md.object = fin
deco.vertex_groups.new(name="head").add(list(range(len(deco.data.vertices))), 1.0, "REPLACE")
mat = bpy.data.materials.new("piel")
mat.use_nodes = True
mat.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (0.96, 0.75, 0.61, 1)
me.materials.clear(); me.materials.append(mat)
for o in bpy.data.objects:
    o.select_set(o in (fin, body, deco))
bpy.context.view_layer.objects.active = fin
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_animations=False, export_skins=True)
print("OK", len(me.polygons), "caras ->", OUT)
