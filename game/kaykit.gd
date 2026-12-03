# Carga de modelos KayKit (CC0, Kay Lousberg): bosque, mazmorra y bloques.
# Cada instancia lleva su propio material (para poder hacerla transparente) y contorno.
extends RefCounted

const Props := preload("res://game/props.gd")
const BASE := "res://assets/kaykit/"

static var _scenes := {}
static var _meshes := {}

const TREES := [
	"forest/Tree_1_A_Color1", "forest/Tree_1_B_Color1", "forest/Tree_1_C_Color1", "forest/Tree_2_A_Color1",
	"forest/Tree_2_B_Color1", "forest/Tree_2_C_Color1", "forest/Tree_2_D_Color1", "forest/Tree_2_E_Color1",
	"forest/Tree_3_A_Color1", "forest/Tree_3_B_Color1", "forest/Tree_3_C_Color1", "forest/Tree_4_A_Color1",
	"forest/Tree_4_B_Color1", "forest/Tree_4_C_Color1"]
## Árboles que caben bien en una casilla del tablero (los grandes van al bosque de fuera).
const TREES_BOARD := ["forest/Tree_1_A_Color1", "forest/Tree_1_B_Color1", "forest/Tree_2_A_Color1", "forest/Tree_2_B_Color1",
	"forest/Tree_3_A_Color1", "forest/Tree_3_B_Color1", "forest/Tree_4_A_Color1", "forest/Tree_4_B_Color1"]
const ROCKS := [
	["forest/Rock_1_D_Color1", 0.79], ["forest/Rock_1_E_Color1", 0.84], ["forest/Rock_1_F_Color1", 0.92],
	["forest/Rock_1_G_Color1", 0.53], ["forest/Rock_1_H_Color1", 0.6], ["forest/Rock_1_I_Color1", 0.46],
	["forest/Rock_2_C_Color1", 0.71], ["forest/Rock_2_D_Color1", 0.54], ["forest/Rock_3_E_Color1", 0.78],
	["forest/Rock_3_F_Color1", 0.77], ["forest/Rock_3_G_Color1", 0.49], ["forest/Rock_3_H_Color1", 0.47],
	["forest/Rock_3_I_Color1", 0.48], ["forest/Rock_3_J_Color1", 0.47]]
const CRATES := [["dungeon/box_large", 0.46], ["dungeon/box_small_decorated", 0.5], ["dungeon/crates_stacked", 0.36]]
const BARRELS := [["dungeon/barrel_large", 0.36], ["dungeon/keg", 0.35], ["dungeon/barrel_small_stack", 0.4]]
const DECOR := [
	["forest/Grass_1_A_Color1", 0.7], ["forest/Grass_1_B_Color1", 0.7], ["forest/Grass_1_C_Color1", 0.6],
	["forest/Grass_2_A_Color1", 0.7], ["forest/Grass_2_B_Color1", 0.6], ["forest/Grass_2_C_Color1", 0.45],
	["forest/Bush_1_A_Color1", 1.0], ["forest/Bush_1_B_Color1", 0.55], ["forest/Bush_2_A_Color1", 0.7],
	["forest/Bush_4_A_Color1", 0.6], ["forest/Rock_1_A_Color1", 0.45],
	["forest/Rock_2_A_Color1", 1.0]]
const BORDER := [
	["forest/Bush_1_C_Color1", 0.8], ["forest/Bush_1_D_Color1", 0.65], ["forest/Bush_1_E_Color1", 0.65],
	["forest/Bush_1_F_Color1", 0.45], ["forest/Bush_2_B_Color1", 1.0], ["forest/Bush_2_C_Color1", 0.75],
	["forest/Bush_2_D_Color1", 0.65], ["forest/Bush_2_E_Color1", 0.45], ["forest/Bush_2_F_Color1", 0.5],
	["forest/Bush_3_A_Color1", 0.9], ["forest/Bush_3_B_Color1", 0.6], ["forest/Bush_3_C_Color1", 0.45],
	["forest/Bush_4_B_Color1", 0.9], ["forest/Bush_4_C_Color1", 0.6], ["forest/Bush_4_D_Color1", 0.6],
	["forest/Bush_4_E_Color1", 0.4], ["forest/Rock_1_J_Color1", 0.3], ["forest/Rock_1_K_Color1", 0.3],
	["forest/Rock_1_L_Color1", 0.3], ["forest/Rock_1_N_Color1", 0.32], ["forest/Rock_1_O_Color1", 0.32],
	["forest/Rock_2_E_Color1", 0.32], ["forest/Rock_2_F_Color1", 0.28], ["forest/Rock_2_G_Color1", 0.3],
	["forest/Rock_3_K_Color1", 0.4], ["forest/Rock_3_M_Color1", 0.3], ["forest/Rock_3_P_Color1", 0.3],
	["forest/Rock_3_R_Color1", 0.24], ["forest/Tree_Bare_1_A_Color1", 0.45], ["forest/Tree_Bare_1_B_Color1", 0.4],
	["forest/Tree_Bare_1_C_Color1", 0.3], ["forest/Tree_Bare_2_A_Color1", 0.4], ["forest/Tree_Bare_2_B_Color1", 0.33],
	["forest/Tree_Bare_2_C_Color1", 0.3]]

static func scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(BASE + path + ".gltf")
	return _scenes[path]

## Primera malla de un modelo (para MultiMesh) y su transformación local.
static func mesh(path: String) -> Mesh:
	return _mesh_info(path)[0]

static func mesh_xform(path: String) -> Transform3D:
	return _mesh_info(path)[1]

static func _mesh_info(path: String) -> Array:
	if not _meshes.has(path):
		var n: Node3D = scene(path).instantiate()
		var mis := n.find_children("*", "MeshInstance3D", true, false)
		if mis.is_empty():
			_meshes[path] = [null, Transform3D()]
		else:
			var mi: MeshInstance3D = mis[0]
			var t := mi.transform
			var p := mi.get_parent()
			while p != null and p != n:
				t = (p as Node3D).transform * t
				p = p.get_parent()
			_meshes[path] = [mi.mesh, t]
		n.free()
	return _meshes[path]

## Muchas copias de un modelo en un solo MultiMesh (decoración barata).
static func scatter(path: String, xforms: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(path)
	mm.instance_count = xforms.size()
	var local := mesh_xform(path)
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i] * local)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi

## Instancia un modelo a escala 'scl'. Con 'unique' cada malla recibe su propio material.
static func make(path: String, scl: float, outline := true, unique := true) -> Node3D:
	var root := Node3D.new()
	var n: Node3D = scene(path).instantiate()
	n.scale = Vector3.ONE * scl
	root.add_child(n)
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		if not unique and not outline:
			continue
		var src: Material = mi.mesh.surface_get_material(0)
		if src is StandardMaterial3D:
			var m: StandardMaterial3D = src.duplicate() if unique else src
			if outline:
				m.next_pass = Props.outline_mat(0.022 / scl)
			mi.material_override = m
	return root

static func pick(list: Array, seed_value: int):
	return list[absi(seed_value) % list.size()]
