# Props 3D generados por código con estilo "toon": formas redondeadas, colores
# cálidos y saturados, sombreado por bandas y contorno oscuro (casco invertido).
# Se pueden sustituir por modelos CC0 (.glb) sin tocar la lógica.
extends RefCounted

const OUTLINE_COL := Color(0.16, 0.10, 0.09)


static func outline_mat(amount := 0.035) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = OUTLINE_COL
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	m.grow = true
	m.grow_amount = amount
	return m

static func mat(col: Color, outline := true, outline_amount := 0.035) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if outline:
		m.next_pass = outline_mat(outline_amount)
	return m

## Deforma una malla de forma consistente y recalcula normales suaves.
static func smooth(mesh: Mesh, jitter := 0.0, seed_value := 0) -> ArrayMesh:
	var arr := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if jitter > 0.0:
		for i in verts.size():
			var v := verts[i]
			var h := hash(Vector3i(roundi(v.x * 100), roundi(v.y * 100), roundi(v.z * 100))) ^ seed_value
			var r := Vector3(((h & 255) / 255.0) - 0.5, (((h >> 8) & 255) / 255.0) - 0.5, (((h >> 16) & 255) / 255.0) - 0.5)
			verts[i] = v + r * jitter
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for v in verts:
		st.add_vertex(v)
	for i in idx:
		st.add_index(i)
	st.generate_normals()
	return st.commit()

## Sombreado plano (aspecto facetado) para piedras.
static func flat(mesh: Mesh, jitter := 0.0, seed_value := 0) -> ArrayMesh:
	var arr := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if jitter > 0.0:
		for i in verts.size():
			var v := verts[i]
			var h := hash(Vector3i(roundi(v.x * 100), roundi(v.y * 100), roundi(v.z * 100))) ^ seed_value
			var r := Vector3(((h & 255) / 255.0) - 0.5, (((h >> 8) & 255) / 255.0) - 0.5, (((h >> 16) & 255) / 255.0) - 0.5)
			verts[i] = v + r * jitter
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	if idx.is_empty():
		for v in verts:
			st.add_vertex(v)
	else:
		for i in idx:
			st.add_vertex(verts[i])
	st.generate_normals()
	return st.commit()

static func mesh_node(mesh: Mesh, m: Material, pos := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.scale = scl
	return mi

static func sphere(r: float, h: float, seg := 12, rings := 6) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	s.radial_segments = seg
	s.rings = rings
	return s

static func make_rock(seed_value: int) -> Node3D:
	var root := Node3D.new()
	var tones := [Color("#8f877c"), Color("#827f8e"), Color("#9a8b74")]
	var m := mat(tones[seed_value % 3])
	root.add_child(mesh_node(flat(sphere(0.4, 0.66, 8, 5), 0.14, seed_value), m, Vector3(0, 0.26, 0), Vector3(1.05, 0.95, 0.92)))
	root.add_child(mesh_node(flat(sphere(0.2, 0.34, 7, 4), 0.08, seed_value + 7), m, Vector3(0.3, 0.12, 0.2)))
	# musgo y una florecilla encima
	root.add_child(mesh_node(smooth(sphere(0.26, 0.14, 10, 4), 0.04, seed_value), mat(Color("#7fc24a"), false), Vector3(-0.04, 0.55, 0.0)))
	if seed_value % 2 == 0:
		root.add_child(_flower(Color("#ffd447"), Vector3(0.05, 0.6, 0.06), 0.6))
	root.rotation.y = (seed_value % 12) * 0.5
	return root

## Bloque de piedra elevado (obstáculo que corta la visión), con losa superior y escombros.
static func make_block(seed_value: int) -> Node3D:
	var root := Node3D.new()
	var tall := seed_value % 3 == 0
	var h := 0.95 if tall else 0.6
	var tones := [Color("#ad9278"), Color("#9c8670"), Color("#b89c7c")]
	var body := BoxMesh.new()
	body.size = Vector3(0.9, h, 0.9)
	root.add_child(mesh_node(body, mat(tones[seed_value % 3]), Vector3(0, h * 0.5, 0)))
	var slab := BoxMesh.new()
	slab.size = Vector3(0.96, 0.12, 0.96)
	root.add_child(mesh_node(slab, mat(tones[seed_value % 3].lightened(0.18)), Vector3(0, h + 0.03, 0)))
	if tall:
		var cap := BoxMesh.new()
		cap.size = Vector3(0.5, 0.25, 0.45)
		var cm := mesh_node(cap, mat(tones[(seed_value + 1) % 3].lightened(0.1)), Vector3(0.12, h + 0.2, -0.08))
		cm.rotation.y = 0.3
		root.add_child(cm)
	# grietas y musgo
	var crack := mat(Color("#6e4a33"), false)
	var cr := mesh_node(BoxMesh.new(), crack, Vector3(0.452, h * 0.55, 0.1), Vector3(0.01, h * 0.45, 0.04))
	root.add_child(cr)
	root.add_child(mesh_node(smooth(sphere(0.18, 0.08, 8, 3), 0.03, seed_value), mat(Color("#7fae4a"), false), Vector3(-0.22, h + 0.1, 0.2)))
	var peb := make_pebbles(seed_value)
	peb.position = Vector3(0.45, 0, 0.45)
	root.add_child(peb)
	root.rotation.y = (seed_value % 4) * PI * 0.5
	return root

static func make_pebbles(seed_value: int) -> Node3D:
	var root := Node3D.new()
	var m := mat(Color("#a8835e"))
	for i in 3:
		var r := 0.06 + ((seed_value >> i) % 3) * 0.025
		root.add_child(mesh_node(flat(sphere(r, r * 1.4, 6, 3), r * 0.4, seed_value + i), m, Vector3((i - 1) * 0.13, r * 0.5, ((seed_value + i) % 3 - 1) * 0.1)))
	return root

static func make_tree(seed_value: int, scale_f := 1.0) -> Node3D:
	var root := Node3D.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.09
	trunk.bottom_radius = 0.15
	trunk.height = 0.8
	trunk.radial_segments = 8
	trunk.rings = 1
	root.add_child(mesh_node(trunk, mat(Color("#8a5a35")), Vector3(0, 0.4, 0)))
	# copa "esponjosa": varias esferas suaves, algunas de otoño para dar calidez
	var palettes := [
		[Color("#5fb34a"), Color("#7fcf55"), Color("#4c9c40")],
		[Color("#e59a3a"), Color("#f2b84b"), Color("#d47a2e")],
		[Color("#4fae6a"), Color("#6fc777"), Color("#3f9358")],
	]
	var pal: Array = palettes[seed_value % 3]
	var blobs := [[Vector3(0, 1.0, 0), 0.5], [Vector3(0.28, 0.85, 0.1), 0.34], [Vector3(-0.25, 0.88, -0.08), 0.36], [Vector3(0.05, 1.32, 0.02), 0.34]]
	for i in blobs.size():
		var b: Array = blobs[i]
		var r: float = b[1]
		root.add_child(mesh_node(smooth(sphere(r, r * 1.8, 12, 6), r * 0.12, seed_value + i), mat(pal[i % 3]), b[0]))
	root.scale = Vector3.ONE * scale_f * (0.9 + (seed_value % 4) * 0.06)
	root.rotation.y = seed_value * 0.7
	return root

static func make_bramble(seed_value: int) -> Node3D:
	var root := Node3D.new()
	var thorn_m := mat(Color("#5d7f2e"))
	var leaf_m := mat(Color("#8fd65a"))
	for i in 7:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.08
		cone.height = 0.55 + (i % 3) * 0.15
		cone.radial_segments = 6
		cone.rings = 1
		var ang := i * TAU / 7.0 + seed_value
		var mi := mesh_node(cone, thorn_m, Vector3(cos(ang) * 0.22, cone.height * 0.4, sin(ang) * 0.22))
		mi.rotation = Vector3(sin(ang) * 0.5, 0, -cos(ang) * 0.5)
		root.add_child(mi)
	root.add_child(mesh_node(smooth(sphere(0.3, 0.42, 10, 5), 0.08, seed_value), leaf_m, Vector3(0, 0.16, 0)))
	root.add_child(_flower(Color("#ff7aa8"), Vector3(0.1, 0.36, 0.05), 0.9))
	return root

## Caja de madera rompible (con flejes metálicos).
static func make_crate(seed_value: int) -> Node3D:
	var root := Node3D.new()
	var wood: Color = [Color("#c98a4b"), Color("#b97a3f"), Color("#d39555")][seed_value % 3]
	var body := BoxMesh.new()
	body.size = Vector3(0.74, 0.66, 0.74)
	root.add_child(mesh_node(body, mat(wood), Vector3(0, 0.33, 0)))
	var plank := mat(wood.darkened(0.25), false)
	for side in [-1, 1]:
		# tablas cruzadas en dos caras
		var d := mesh_node(BoxMesh.new(), plank, Vector3(0, 0.33, side * 0.375), Vector3(0.09, 0.84, 0.02))
		d.rotation.z = 0.78 * side
		root.add_child(d)
		var d2 := mesh_node(BoxMesh.new(), plank, Vector3(side * 0.375, 0.33, 0), Vector3(0.02, 0.84, 0.09))
		d2.rotation.x = 0.78 * side
		root.add_child(d2)
	var band := mat(Color("#6d6a73"), false)
	for y in [0.08, 0.58]:
		root.add_child(mesh_node(BoxMesh.new(), band, Vector3(0, y, 0), Vector3(0.78, 0.06, 0.78)))
	root.rotation.y = (seed_value % 5) * 0.12
	return root

## Bloque de piedra temporal (muro levantado por Roca).
static func make_stone_wall(seed_value: int) -> Node3D:
	var root := Node3D.new()
	var col: Color = [Color("#9ea3ad"), Color("#8f95a1"), Color("#a9adb6")][seed_value % 3]
	root.add_child(mesh_node(flat(_box(0.82, 0.8, 0.5), 0.05, seed_value), mat(col), Vector3(0, 0.4, 0)))
	root.add_child(mesh_node(flat(_box(0.5, 0.3, 0.42), 0.05, seed_value + 3), mat(col.lightened(0.12)), Vector3(0.1, 0.92, 0.0)))
	root.add_child(mesh_node(smooth(sphere(0.14, 0.07, 8, 3), 0.03, seed_value), mat(Color("#7fae4a"), false), Vector3(-0.25, 0.82, 0.12)))
	return root

## Bloque de hielo (Escarcha): cristales translúcidos azulados.
static func make_ice_block(seed_value: int) -> Node3D:
	var root := Node3D.new()
	var m := mat(Color(0.42, 0.72, 0.95, 0.88))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.15, 0.35, 0.6)
	m.emission_energy_multiplier = 0.2
	var m2 := m.duplicate()
	m2.albedo_color = Color(0.62, 0.86, 1.0, 0.92)
	root.add_child(mesh_node(flat(_box(0.8, 0.78, 0.7), 0.06, seed_value), m, Vector3(0, 0.39, 0)))
	for i in 2:
		var a := (seed_value + i * 2.1)
		var c := mesh_node(flat(_box(0.22, 0.34 + 0.1 * i, 0.22), 0.03, seed_value + i), m2,
			Vector3(cos(a) * 0.2, 0.86 + 0.04 * i, sin(a) * 0.16))
		c.rotation = Vector3(0.25 * cos(a), a, 0.25 * sin(a))
		root.add_child(c)
	return root

static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	b.subdivide_width = 2
	b.subdivide_height = 2
	b.subdivide_depth = 1
	return b

## Astillas que salen volando al romper una caja.
static func make_splinters(seed_value: int, col := Color("#c98a4b")) -> Node3D:
	var root := Node3D.new()
	var m := mat(col, false)
	for i in 8:
		var mi := mesh_node(BoxMesh.new(), m, Vector3.ZERO, Vector3(0.06, 0.2, 0.04))
		var ang := i * TAU / 8.0 + seed_value
		mi.set_meta("vel", Vector3(cos(ang) * 1.6, 2.2 + (i % 3) * 0.6, sin(ang) * 1.6))
		mi.position = Vector3(0, 0.35, 0)
		root.add_child(mi)
	return root

static func _flower(col: Color, pos: Vector3, s := 1.0) -> Node3D:
	var f := Node3D.new()
	var pm := mat(col, false)
	for i in 5:
		var a := i * TAU / 5.0
		f.add_child(mesh_node(sphere(0.045, 0.03, 6, 2), pm, Vector3(cos(a) * 0.05, 0, sin(a) * 0.05)))
	f.add_child(mesh_node(sphere(0.035, 0.04, 6, 2), mat(Color("#fff2b0"), false), Vector3(0, 0.01, 0)))
	f.position = pos
	f.scale = Vector3.ONE * s
	return f

## Decoración no bloqueante sobre una casilla (flores, matas de hierba, setas).
static func make_decor(seed_value: int) -> Node3D:
	var root := Node3D.new()
	var kind: int = [2, 2, 2, 0, 1, 0, 4, 4, 3, 2][seed_value % 10]
	var off := Vector3(((seed_value >> 3) % 5 - 2) * 0.09, 0, ((seed_value >> 6) % 5 - 2) * 0.09)
	match kind:
		0, 1:
			var cols := [Color("#ffd447"), Color("#ff7aa8"), Color("#ffffff"), Color("#b58cff")]
			for i in 2 + seed_value % 2:
				root.add_child(_flower(cols[(seed_value + i) % 4], off + Vector3(i * 0.12 - 0.1, 0.03, (i % 2) * 0.1), 0.8))
		2:
			var gm := mat(Color("#6fb842"), false)
			for i in 4:
				var blade := CylinderMesh.new()
				blade.top_radius = 0.0
				blade.bottom_radius = 0.025
				blade.height = 0.16 + (i % 2) * 0.05
				blade.radial_segments = 4
				var mi := mesh_node(blade, gm, off + Vector3(i * 0.04 - 0.06, blade.height * 0.5, (i % 2) * 0.03))
				mi.rotation.z = (i - 1.5) * 0.25
				root.add_child(mi)
		4:
			var pb := make_pebbles(seed_value)
			pb.position = off
			root.add_child(pb)
		3:
			root.add_child(mesh_node(CylinderMesh.new(), mat(Color("#f3ead8"), false), off + Vector3(0, 0.05, 0), Vector3(0.05, 0.05, 0.05)))
			root.add_child(mesh_node(smooth(sphere(0.08, 0.08, 10, 4)), mat(Color("#e2553f")), off + Vector3(0, 0.11, 0)))
	return root
