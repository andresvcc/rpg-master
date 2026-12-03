# Tablero 3D: casillas, isla flotante, obstáculos y resaltados.
extends Node3D

const Props := preload("res://game/props.gd")
const HL_SHADER := preload("res://game/highlight.gdshader")

var w := 0
var h := 0
var tile_heights := {}
var highlight_root: Node3D
var hl_pool: Array = []
var hl_used := 0
var brambles := {}
var props := {}

const TILE_SHADER := preload("res://game/tile.gdshader")
const EARTH_SHADER := preload("res://game/earth.gdshader")
const CLOUD_SHADER := preload("res://game/clouds.gdshader")
const GRID_SHADER := preload("res://game/grid.gdshader")
const WATER_SHADER := preload("res://game/water.gdshader")
const KayKit := preload("res://game/kaykit.gd")

const BORDER := 5        # casillas de bosque decorativo alrededor del tablero
const BLOCK := 0.468     # escala de los bloques KayKit (2,16 u -> ~1 casilla)

func build(state: Dictionary) -> void:
	w = state.w
	h = state.h
	var grass: Array = []
	var edge: Array = []
	var water: Array = []
	for y in range(-BORDER, h + BORDER):
		for x in range(-BORDER, w + BORDER):
			var c := Vector2i(x, y)
			var inside := x >= 0 and y >= 0 and x < w and y < h
			if inside and state.cells[y * w + x] == "void":
				water.append(c)
			elif inside:
				grass.append(c)
			else:
				edge.append(c)
			tile_heights[c] = 0.0
	# Terreno: bloques de hierba (tablero) y un anillo de bosque más oscuro alrededor
	_blocks("bits/grass", grass, func(c: Vector2i):
		var hv := hash(c)
		var k := 1.0 if (c.x + c.y) % 2 == 0 else 0.95
		var base := Color(1.0 * k, 0.9 * k, 0.78 * k)
		return base.lerp(Color(1.1, 0.95, 0.7), ((hv >> 4) & 15) / 60.0))
	_blocks("bits/grass", edge, func(c: Vector2i):
		var d := maxi(maxi(-c.x, c.x - w + 1), maxi(-c.y, c.y - h + 1))
		var k := 0.8 - d * 0.03
		return Color(k, k * 0.88, k * 0.72))
	# Agua: un poco más baja, con bloque de tierra debajo
	_blocks("bits/dirt", water, func(_c): return Color(0.75, 0.72, 0.7), -0.42)
	if not water.is_empty():
		var wm := MultiMesh.new()
		wm.transform_format = MultiMesh.TRANSFORM_3D
		var wp := PlaneMesh.new()
		wp.size = Vector2(1.0, 1.0)
		wm.mesh = wp
		wm.instance_count = water.size()
		for i in water.size():
			wm.set_instance_transform(i, Transform3D(Basis(), cell_to_world(water[i]) + Vector3(0, -0.16, 0)))
		var wmi := MultiMeshInstance3D.new()
		wmi.multimesh = wm
		var wmat := ShaderMaterial.new()
		wmat.shader = WATER_SHADER
		wmi.material_override = wmat
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wmi)
	# Rejilla sobre las casillas jugables
	var grid := MultiMeshInstance3D.new()
	var gm := MultiMesh.new()
	gm.transform_format = MultiMesh.TRANSFORM_3D
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	gm.mesh = plane
	gm.instance_count = grass.size()
	for i in grass.size():
		gm.set_instance_transform(i, Transform3D(Basis(), cell_to_world(grass[i]) + Vector3(0, 0.006, 0)))
	var gmat := ShaderMaterial.new()
	gmat.shader = GRID_SHADER
	grid.multimesh = gm
	grid.material_override = gmat
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grid)
	# Suelo lejano a ras del terreno (cuatro franjas alrededor del bosque del borde)
	var fm := Props.mat(Color("#2c5a22"), false)
	var x0: float = cell_to_world(Vector2i(-BORDER, 0)).x - 0.5
	var x1: float = cell_to_world(Vector2i(w + BORDER - 1, 0)).x + 0.5
	var z0: float = cell_to_world(Vector2i(0, -BORDER)).z - 0.5
	var z1: float = cell_to_world(Vector2i(0, h + BORDER - 1)).z + 0.5
	var R := 150.0
	for r in [[Vector2(-R, -R), Vector2(R, z0)], [Vector2(-R, z1), Vector2(R, R)], [Vector2(-R, z0), Vector2(x0, z1)], [Vector2(x1, z0), Vector2(R, z1)]]:
		var a2: Vector2 = r[0]
		var b2: Vector2 = r[1]
		var far := MeshInstance3D.new()
		var fp := PlaneMesh.new()
		fp.size = b2 - a2
		far.mesh = fp
		far.material_override = fm
		far.position = Vector3((a2.x + b2.x) * 0.5, -0.01, (a2.y + b2.y) * 0.5)
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(far)
	# Más bosque fuera del borde, sobre ese suelo (en MultiMesh)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 500:
		var px := rng.randf_range(-R * 0.3, R * 0.3)
		var pz := rng.randf_range(-R * 0.3, R * 0.3)
		if px > x0 - 0.5 and px < x1 + 0.5 and pz > z0 - 0.5 and pz < z1 + 0.5:
			continue
		_decor_add(KayKit.pick(KayKit.TREES, rng.randi()), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.4, 0.55)), Vector3(px, 0, pz)))

	# Obstáculos (todos destructibles) y decoración
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			var kind: String = state.cells[y * w + x]
			var hv := hash(c) & 0xFFFF
			var node: Node3D = _make_obstacle(kind, hv)
			if node:
				node.position = cell_to_world(c)
				node.rotation.y = (hv % 4) * PI * 0.5 + ((hv >> 3) % 7) * 0.05
				if kind == "tree":
					node.set_meta("tree", true)
				node.set_meta("kind", kind)
				add_child(node)
				props[c] = node
			elif kind == "floor" and hv % 100 < 22:
				var d: Array = KayKit.pick(KayKit.DECOR, hv >> 2)
				var pos := cell_to_world(c) + Vector3(((hv >> 5) % 5 - 2) * 0.12, 0, ((hv >> 8) % 5 - 2) * 0.12)
				_decor_add(d[0], Transform3D(Basis(Vector3.UP, hv * 0.37).scaled(Vector3.ONE * d[1]), pos))
	_decor()
	highlight_root = Node3D.new()
	add_child(highlight_root)

func _make_obstacle(kind: String, hv: int) -> Node3D:
	match kind:
		"tree":
			var n := KayKit.make(KayKit.pick(KayKit.TREES_BOARD, hv), 0.36 + (hv % 5) * 0.015)
			return n
		"rock":
			var r: Array = KayKit.pick(KayKit.ROCKS, hv)
			return KayKit.make(r[0], r[1])
		"crate":
			var r: Array = KayKit.pick(KayKit.CRATES, hv)
			return KayKit.make(r[0], r[1])
		"barrel":
			var r: Array = KayKit.pick(KayKit.BARRELS, hv)
			return KayKit.make(r[0], r[1])
	return null

## Bloques KayKit en MultiMesh, con color por instancia que multiplica la textura.
func _blocks(path: String, cells: Array, col_fn: Callable, top := 0.0) -> void:
	if cells.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mesh: Mesh = KayKit.mesh(path)
	mm.mesh = mesh
	mm.instance_count = cells.size()
	for i in cells.size():
		var c: Vector2i = cells[i]
		var p := cell_to_world(c)
		p.y = top - BLOCK
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * BLOCK), p))
		mm.set_instance_color(i, col_fn.call(c))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/kaykit/bits/block_bits_texture.png")
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mmi.material_override = m
	add_child(mmi)

## Bosque decorativo alrededor del tablero (no jugable). Todo en MultiMesh: miles de
## árboles y arbustos con muy pocas llamadas de dibujo.
func _decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in range(-BORDER, h + BORDER):
		for x in range(-BORDER, w + BORDER):
			if x >= -1 and y >= -1 and x <= w and y <= h:
				continue
			var r := rng.randf()
			var path := ""
			var scl := 1.0
			if r < 0.34:
				path = KayKit.pick(KayKit.TREES, rng.randi())
				scl = rng.randf_range(0.36, 0.5)
			elif r < 0.62:
				var d: Array = KayKit.pick(KayKit.BORDER, rng.randi())
				path = d[0]
				scl = d[1]
			if path != "":
				var p := cell_to_world(Vector2i(x, y)) + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
				_decor_add(path, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scl), p))
	# La franja pegada al tablero: solo arbustos bajos, para no tapar casillas
	for y in range(-1, h + 1):
		for x in range(-1, w + 1):
			if x >= 0 and y >= 0 and x < w and y < h:
				continue
			if rng.randf() < 0.35:
				var d: Array = KayKit.pick(KayKit.DECOR, rng.randi())
				_decor_add(d[0], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * d[1] * 1.2), cell_to_world(Vector2i(x, y))))
	for path in _decor_xf:
		add_child(KayKit.scatter(path, _decor_xf[path]))
	_decor_xf.clear()

var _decor_xf := {}

func _decor_add(path: String, xf: Transform3D) -> void:
	if not _decor_xf.has(path):
		_decor_xf[path] = []
	_decor_xf[path].append(xf)

func _process(_dt: float) -> void:
	if not _splinters.is_empty():
		_update_splinters(_dt)

func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x - w * 0.5 + 0.5, tile_heights.get(c, 0.0), c.y - h * 0.5 + 0.5)

func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x + w * 0.5), floori(p.z + h * 0.5))

# --- resaltados ---------------------------------------------------------------

func clear_highlights() -> void:
	for i in hl_used:
		hl_pool[i].visible = false
	hl_used = 0

func highlight(cells: Array, col: Color, pulse := false, y := 0.015) -> void:
	for c in cells:
		var mi: MeshInstance3D
		if hl_used < hl_pool.size():
			mi = hl_pool[hl_used]
		else:
			mi = MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(0.94, 0.94)
			mi.mesh = pm
			var sm := ShaderMaterial.new()
			sm.shader = HL_SHADER
			mi.material_override = sm
			highlight_root.add_child(mi)
			hl_pool.append(mi)
		hl_used += 1
		mi.visible = true
		mi.position = cell_to_world(c) + Vector3(0, y, 0)
		var mat: ShaderMaterial = mi.material_override
		mat.set_shader_parameter("color", col)
		mat.set_shader_parameter("pulse", 1.0 if pulse else 0.0)
		mi.sorting_offset = y * 100.0

# --- obstáculos temporales ----------------------------------------------------

func spawn_bramble(c: Vector2i, kind := "bramble") -> void:
	if brambles.has(c):
		brambles[c].queue_free()
	var b: Node3D
	match kind:
		"stone": b = Props.make_stone_wall(c.x * 7 + c.y)
		"ice": b = Props.make_ice_block(c.x * 7 + c.y)
		_: b = Props.make_bramble(c.x * 7 + c.y)
	b.rotation.y = randf() * 0.4
	b.position = cell_to_world(c)
	b.scale = Vector3(0.01, 0.01, 0.01)
	add_child(b)
	brambles[c] = b
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func despawn_bramble(c: Vector2i) -> void:
	if not brambles.has(c):
		return
	var b: Node3D = brambles[c]
	brambles.erase(c)
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector3(0.01, 0.01, 0.01), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(b.queue_free)

## Aparece un obstáculo nuevo (barril o caja colocados por una habilidad).
func spawn_prop(c: Vector2i, kind: String) -> void:
	if props.has(c):
		return
	var hv := (hash(c) + props.size() * 31) & 0xFFFF
	var node: Node3D = _make_obstacle(kind, hv)
	if node == null:
		return
	node.position = cell_to_world(c) + Vector3(0, 1.6, 0)
	node.rotation.y = (hv % 4) * PI * 0.5
	node.set_meta("kind", kind)
	add_child(node)
	props[c] = node
	var tw := create_tween()
	tw.tween_property(node, "position:y", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(node, "scale", Vector3(1.2, 0.75, 1.2), 0.06)
	tw.tween_property(node, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Una caja o un barril empujado: se desliza casilla a casilla (y se hunde si cae al agua).
func move_prop(path: Array, sink: bool) -> void:
	var from: Vector2i = path[0]
	var n: Node3D = props.get(from, null)
	if n == null:
		return
	props.erase(from)
	var tw := create_tween()
	for i in range(1, path.size()):
		var target := cell_to_world(path[i])
		tw.tween_property(n, "position:x", target.x, 0.11)
		tw.parallel().tween_property(n, "position:z", target.z, 0.11)
		tw.parallel().tween_property(n, "rotation:y", n.rotation.y + 0.25, 0.11)
	if sink:
		tw.tween_property(n, "position:y", -0.9, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(n, "rotation:z", 0.6, 0.45)
		tw.tween_callback(func():
			_fade.erase(n)
			n.queue_free())
	else:
		var last: Vector2i = path[path.size() - 1]
		props[last] = n
	await tw.finished

## Una caja se rompe: desaparece con un "pop" y suelta astillas.
func break_prop(c: Vector2i, kind := "crate") -> void:
	if brambles.has(c):
		despawn_bramble(c)
		_spawn_debris(c, {"stone": Color("#9ea3ad"), "ice": Color("#c8ecff")}.get(kind, Color("#5d7f2e")))
		return
	var n: Node3D = props.get(c, null)
	if n == null:
		return
	props.erase(c)
	_fade.erase(n)
	var tw := create_tween()
	if kind == "tree":
		# el árbol cae hacia un lado y se hunde
		var side := 1.0 if (c.x + c.y) % 2 == 0 else -1.0
		tw.tween_property(n, "rotation:z", side * 1.45, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(n, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
	else:
		tw.tween_property(n, "scale", Vector3(1.25, 0.6, 1.25), 0.07)
		tw.tween_property(n, "scale", Vector3(0.01, 0.01, 0.01), 0.14)
	tw.tween_callback(n.queue_free)
	var cols := {"tree": Color("#7a4a2a"), "rock": Color("#9a9ea6"), "barrel": Color("#8a5a32"), "crate": Color("#c98a4b")}
	_spawn_debris(c, cols.get(kind, Color("#c98a4b")))
	if kind == "rock":
		var rub := KayKit.make("forest/Rock_2_A_Color1", 1.6, false, false)
		rub.position = cell_to_world(c) + Vector3(0.15, 0, -0.1)
		add_child(rub)
		var rub2 := KayKit.make("forest/Rock_1_A_Color1", 0.5, false, false)
		rub2.position = cell_to_world(c) + Vector3(-0.2, 0, 0.15)
		add_child(rub2)

func _spawn_debris(c: Vector2i, col: Color) -> void:
	var sp := Props.make_splinters(c.x + c.y * 3, col)
	sp.position = cell_to_world(c)
	add_child(sp)
	_splinters.append({"node": sp, "t": 0.0})

var _splinters: Array = []

func _update_splinters(dt: float) -> void:
	for i in range(_splinters.size() - 1, -1, -1):
		var e: Dictionary = _splinters[i]
		e.t += dt
		var sp: Node3D = e.node
		for mi in sp.get_children():
			var v: Vector3 = mi.get_meta("vel")
			v.y -= 9.0 * dt
			mi.set_meta("vel", v)
			mi.position += v * dt
			mi.rotation += Vector3(7, 5, 3) * dt
			if mi.position.y < 0.03:
				mi.position.y = 0.03
				mi.set_meta("vel", Vector3.ZERO)
		if e.t > 1.4:
			sp.scale = Vector3.ONE * maxf(0.01, 1.0 - (e.t - 1.4) * 3.0)
		if e.t > 1.75:
			sp.queue_free()
			_splinters.remove_at(i)

func wobble_prop(c: Vector2i) -> void:
	var n: Node3D = props.get(c, brambles.get(c, null))
	if n == null:
		return
	var tw := create_tween()
	tw.tween_property(n, "rotation:z", 0.12, 0.06)
	tw.tween_property(n, "rotation:z", -0.08, 0.08)
	tw.tween_property(n, "rotation:z", 0.0, 0.12)

# --- transparencia de obstáculos que tapan personajes -------------------------

var _fade := {}   # Node3D -> alfa actual

func _materials(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D and n.material_override is StandardMaterial3D:
		out.append(n.material_override)
		if n.material_override.next_pass:
			out.append(n.material_override.next_pass)
	for c in n.get_children():
		out.append_array(_materials(c))
	return out

## Hace semitransparentes los props que quedan delante de algún punto (personajes).
func update_occlusion(points: Array, cam: Camera3D, dt: float) -> void:
	var fwd := -cam.global_transform.basis.z
	var nodes: Array = props.values() + brambles.values()
	for n in nodes:
		if not is_instance_valid(n):
			continue
		var base: Vector3 = n.global_position
		var height := 2.0 if n.has_meta("tree") else 0.9
		var a := cam.unproject_position(base + Vector3(0, -0.1, 0))
		var b := cam.unproject_position(base + Vector3(0, height, 0))
		var half := absf(cam.unproject_position(base + cam.global_transform.basis.x * 0.6).x - a.x)
		var rect := Rect2(Vector2(a.x - half, b.y), Vector2(half * 2.0, a.y - b.y))
		var hide := false
		for p in points:
			var pp: Vector3 = p
			if (pp - base).dot(fwd) <= 0.05:
				continue  # el personaje está delante del objeto
			var sp := cam.unproject_position(pp + Vector3(0, 0.9, 0))
			if rect.grow(6.0).has_point(sp):
				hide = true
				break
		var cur: float = _fade.get(n, 1.0)
		var target := 0.28 if hide else 1.0
		if is_equal_approx(cur, target):
			continue
		cur = move_toward(cur, target, dt * 4.0)
		_fade[n] = cur
		for m in _materials(n):
			var sm: StandardMaterial3D = m
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if cur < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
			sm.albedo_color.a = cur if sm.cull_mode != BaseMaterial3D.CULL_FRONT else cur * cur
