# Blender (4.0) headless: versiones esbeltas de los cuerpos de KayKit (torso, brazos,
# piernas) para el estilo anime de Táctica. Cada vértice se acerca al eje de su hueso
# (media ponderada por los pesos), así la ropa sigue pegada al esqueleto común.
# Variante masculina (nombre igual) y femenina (sufijo _f: talle y brazos más finos).
# Uso: blender -b -P slim_bodies.py -- carpeta_characters salida.glb
import bpy, sys, os
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
CH, OUT = argv[0], argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(CH, "Knight.glb"))
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
for o in list(bpy.data.objects):
    if o.type != "ARMATURE":
        bpy.data.objects.remove(o, do_unlink=True)

# factor por hueso: (ancho x, fondo y) respecto al eje; las extremidades usan el mismo en ambos
TORSO = {"hips", "spine", "chest"}
SLIM = {
    "m": {"hips": (0.92, 0.94), "spine": (0.86, 0.9), "chest": (0.88, 0.92),
          "upperarm": 0.8, "lowerarm": 0.82, "wrist": 0.86, "hand": 0.86,
          "upperleg": 0.84, "lowerleg": 0.86, "foot": 0.95, "toes": 0.95},
    "f": {"hips": (0.9, 0.92), "spine": (0.78, 0.86), "chest": (0.82, 0.88),
          "upperarm": 0.74, "lowerarm": 0.76, "wrist": 0.8, "hand": 0.8,
          "upperleg": 0.8, "lowerleg": 0.82, "foot": 0.9, "toes": 0.9},
}
bones = {b.name: (arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones}


def kind(bname):
    return bname.split(".")[0]


def slim_point(p, bname, sl):
    h, t = bones[bname]
    k = kind(bname)
    if k in TORSO:
        fx, fy = sl[k]
        # eje vertical del tronco (x = 0, y = la del hueso)
        return Vector((p.x * fx, h.y + (p.y - h.y) * fy, p.z))
    f = sl.get(k, 1.0)
    ax = t - h
    L2 = max(ax.length_squared, 1e-8)
    s = max(-0.5, min(1.5, (p - h).dot(ax) / L2))
    foot = h + ax * s
    return foot + (p - foot) * f


PIECES = {"Knight": ["Knight_Body", "Knight_ArmLeft", "Knight_ArmRight", "Knight_LegLeft", "Knight_LegRight"],
          "Mage": ["Mage_Body", "Mage_ArmLeft", "Mage_ArmRight", "Mage_LegLeft", "Mage_LegRight"],
          "Rogue_KK": ["Rogue_Body", "Rogue_ArmLeft", "Rogue_ArmRight", "Rogue_LegLeft", "Rogue_LegRight"],
          "Barbarian": ["Barbarian_Body", "Barbarian_ArmLeft", "Barbarian_ArmRight", "Barbarian_LegLeft", "Barbarian_LegRight"]}
out = []
for fname, names in PIECES.items():
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CH, fname + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    other = [o for o in new if o.type == "ARMATURE"][0]
    keep = [o for o in new if o.type == "MESH" and o.name.split(".")[0] in names]
    for o in new:
        if o is not other and o not in keep:
            bpy.data.objects.remove(o, do_unlink=True)
    for o in keep:
        o.name = o.name.split(".")[0]
        mw = o.matrix_world.copy()
        o.parent = arm
        o.matrix_world = mw
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.object = arm
    bpy.data.objects.remove(other, do_unlink=True)
    for o in keep:
        base_name = o.name
        fem = o.copy()
        fem.data = o.data.copy()
        bpy.context.scene.collection.objects.link(fem)
        fem.name = base_name + "_f"
        for ob, g in ((o, "m"), (fem, "f")):
            gnames = {vg.index: vg.name for vg in ob.vertex_groups}
            mw = ob.matrix_world
            mwi = mw.inverted()
            for v in ob.data.vertices:
                ws = [(gnames[e.group], e.weight) for e in v.groups if e.weight > 0 and gnames.get(e.group) in bones]
                tot = sum(w for _, w in ws)
                if tot <= 0:
                    continue
                p = mw @ v.co
                q = Vector()
                for bn, w in ws:
                    q += slim_point(p, bn, SLIM[g]) * (w / tot)
                v.co = mwi @ q
        out += [o, fem]

for o in bpy.data.objects:
    o.select_set(o in out or o == arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_animations=False,
                          export_skins=True, export_apply=False)
print("OK", len(out), "mallas ->", OUT)
