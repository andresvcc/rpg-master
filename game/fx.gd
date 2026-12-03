# Efectos visuales generados por código: proyectiles, partículas, números flotantes.
extends Node3D

const Props := preload("res://game/props.gd")

func _glow_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	return m

func burst(pos: Vector3, col: Color, amount := 24, speed := 3.0, size := 0.12, gravity := -4.0, life := 0.7, up := 0.4) -> void:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	p.material_override = _glow_mat(Color.WHITE)
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = life
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var g := Gradient.new()
	g.set_color(0, col.lightened(0.4))
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = g
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curve
	p.position = pos + Vector3(0, up, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

func ring(pos: Vector3, col: Color, radius := 1.2, dur := 0.45) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	tm.rings = 24
	tm.ring_segments = 4
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.05, 0)
	mi.scale = Vector3(0.2, 0.1, 0.2)
	add_child(mi)
	var tw := create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(radius * 2.0, 0.1, radius * 2.0), dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(mi.queue_free)

## Proyectil en arco. Devuelve cuando llega.
func projectile(from: Vector3, to: Vector3, kind: String) -> void:
	var node := Node3D.new()
	var col := Color("#ff8a2a")
	var dur := 0.35
	var arc := 0.8
	match kind:
		"fire_bolt", "explosion":
			var s := SphereMesh.new()
			s.radius = 0.13 if kind == "fire_bolt" else 0.2
			s.height = s.radius * 2.0
			s.radial_segments = 8
			s.rings = 4
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color("#ffd27a")
			node.add_child(Props.mesh_node(s, m))
			var halo := s.duplicate()
			halo.radius *= 1.8
			halo.height *= 1.8
			var hm := m.duplicate()
			hm.albedo_color = Color(1.0, 0.4, 0.1, 0.4)
			hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			node.add_child(Props.mesh_node(halo, hm))
			arc = 1.3 if kind == "explosion" else 0.5
			dur = 0.5 if kind == "explosion" else 0.32
		"arrow", "wind":
			var b := BoxMesh.new()
			b.size = Vector3(0.05, 0.05, 0.6)
			var m2 := StandardMaterial3D.new()
			m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m2.albedo_color = Color("#f6efe0") if kind == "arrow" else Color(0.8, 1.0, 0.95, 0.8)
			node.add_child(Props.mesh_node(b, m2))
			col = Color("#ffffff") if kind == "arrow" else Color("#bff5e6")
			arc = 0.35
			dur = 0.25
		"ice", "poison":
			var s3 := SphereMesh.new()
			s3.radius = 0.12
			s3.height = 0.24
			s3.radial_segments = 6
			s3.rings = 3
			var m4 := StandardMaterial3D.new()
			m4.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m4.albedo_color = Color("#d8f4ff") if kind == "ice" else Color("#b6f05a")
			node.add_child(Props.mesh_node(s3, m4, Vector3.ZERO, Vector3(0.7, 0.7, 1.8) if kind == "ice" else Vector3.ONE))
			col = Color("#8fd8ff") if kind == "ice" else Color("#8fd03a")
			arc = 0.4 if kind == "ice" else 0.8
			dur = 0.3 if kind == "ice" else 0.38
		"thorn", "heal":
			var s2 := SphereMesh.new()
			s2.radius = 0.1
			s2.height = 0.2
			var m3 := StandardMaterial3D.new()
			m3.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m3.albedo_color = Color("#a8f07a")
			node.add_child(Props.mesh_node(s2, m3))
			col = Color("#8be05a")
			arc = 0.7
			dur = 0.35
	add_child(node)
	var trail := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	trail.mesh = q
	trail.material_override = _glow_mat(Color.WHITE)
	trail.amount = 30
	trail.lifetime = 0.35
	trail.gravity = Vector3(0, 0.5, 0)
	trail.initial_velocity_max = 0.3
	trail.spread = 180
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, Color(col.r, col.g, col.b, 0))
	trail.color_ramp = g
	trail.local_coords = false
	node.add_child(trail)
	trail.emitting = true
	var steps := 1.0
	var tw := create_tween()
	tw.tween_method(func(k: float):
		var p := from.lerp(to, k) + Vector3(0, sin(k * PI) * arc, 0)
		var ahead := from.lerp(to, minf(k + 0.05, 1.0)) + Vector3(0, sin(minf(k + 0.05, 1.0) * PI) * arc, 0)
		node.position = p
		var d := ahead - p
		if d.length() > 0.001:
			node.look_at(ahead, Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.FORWARD)
	, 0.0, steps, dur)
	await tw.finished
	trail.emitting = false
	for c in node.get_children():
		if c is MeshInstance3D:
			c.visible = false
	get_tree().create_timer(0.5).timeout.connect(node.queue_free)

func impact(pos: Vector3, kind: String) -> void:
	match kind:
		"fire_bolt":
			burst(pos, Color("#ff7a2a"), 20, 2.5, 0.14)
		"explosion":
			burst(pos, Color("#ff6a1a"), 60, 4.5, 0.2, -3.0, 0.9)
			burst(pos, Color("#ffd27a"), 30, 2.0, 0.28, 1.0, 0.6)
			ring(pos, Color(1.0, 0.6, 0.2, 0.8), 1.5)
		"arrow":
			burst(pos, Color("#ffffff"), 12, 2.0, 0.08)
		"wind":
			burst(pos, Color("#bff5e6"), 26, 3.5, 0.1, 0.0)
			ring(pos, Color(0.8, 1.0, 0.95, 0.7), 0.9, 0.3)
		"thorn":
			burst(pos, Color("#7ccf4f"), 18, 2.5, 0.12)
			_spikes(pos)
		"ice":
			burst(pos, Color("#bfeaff"), 26, 2.8, 0.1, -2.0, 0.6)
			ring(pos, Color(0.7, 0.9, 1.0, 0.8), 0.9, 0.35)
		"poison":
			burst(pos, Color("#8fd03a"), 24, 1.4, 0.16, 1.5, 0.9, 0.3)
		"heal":
			burst(pos, Color("#8dff9a"), 26, 1.5, 0.12, 2.5, 0.9, 0.2)
			ring(pos, Color(0.5, 1.0, 0.6, 0.8), 0.8, 0.6)
		"melee":
			burst(pos, Color("#fff4c2"), 14, 3.0, 0.1)
		"buff":
			ring(pos, Color(0.7, 0.85, 1.0, 0.9), 0.9, 0.5)
			burst(pos, Color("#cfe4ff"), 16, 1.2, 0.1, 2.0, 0.8, 0.1)

func _spikes(pos: Vector3) -> void:
	for i in 5:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.07
		cone.height = 0.6
		cone.radial_segments = 5
		var mi := Props.mesh_node(Props.flat(cone), Props.mat(Color("#4e7a2e")))
		var ang := i * TAU / 5.0
		mi.position = pos + Vector3(cos(ang) * 0.25, -0.3, sin(ang) * 0.25)
		mi.rotation = Vector3(sin(ang) * 0.4, 0, -cos(ang) * 0.4)
		add_child(mi)
		var tw := create_tween()
		tw.tween_property(mi, "position:y", pos.y + 0.25, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.35)
		tw.tween_property(mi, "position:y", pos.y - 0.4, 0.25)
		tw.tween_callback(mi.queue_free)

func float_text(pos: Vector3, text: String, col: Color, size := 64) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 14
	l.modulate = col
	l.outline_modulate = Color(0.08, 0.06, 0.1)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.006
	l.position = pos + Vector3(0, 2.0, 0)
	l.scale = Vector3.ONE * 0.3
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 1.15, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector3.ONE, 0.08)
	tw.parallel().tween_property(l, "position:y", l.position.y + 0.7, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.35)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.35)
	tw.tween_callback(l.queue_free)
