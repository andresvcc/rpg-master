# Escena de combate: conecta el motor (lógica pura) con la presentación 3D/2D.
# Toda acción pasa por engine.apply(); la escena solo reproduce los eventos devueltos.
extends Node3D

signal finished

const CombatEngine := preload("res://core/combat_engine.gd")
const AI := preload("res://core/ai.gd")
const Data := preload("res://core/data.gd")
const BoardView := preload("res://game/board_view.gd")
const UnitView := preload("res://game/unit_view.gd")
const FX := preload("res://game/fx.gd")
const HUD := preload("res://game/hud.gd")
const Props := preload("res://game/props.gd")

const C_MOVE := Color(0.2, 0.88, 0.45, 0.72)
const C_PATH := Color(0.85, 1.0, 0.7, 0.95)
const C_RANGE := Color(0.32, 0.58, 1.0, 0.82)
const C_NOLOS := Color(0.15, 0.12, 0.2, 0.45)
const C_AREA := Color(1.0, 0.25, 0.15, 0.9)
const C_HEAL := Color(1.0, 0.5, 0.85, 0.9)
const C_START := [Color(0.25, 0.55, 1.0, 0.82), Color(1.0, 0.3, 0.25, 0.82)]

var eng
var ai
var controllers: Array = ["human", "ai"]
var board
var fx
var hud
var views := {}
var cam: Camera3D
var cam_pivot: Node3D
var cam_yaw := 45.0
var cam_zoom := 14.0
var shake := 0.0

var busy := false
var mode := "idle"        # idle | place | move | target
var place_team := 0
var place_selected := -1
var selected_ability := ""
var hover_cell := Vector2i(-99, -99)
const TURN_TIME := 45.0
var turn_time := TURN_TIME
var timer_running := false
var active_uid := -1
var marker: Node3D
var _t := 0.0
var preview_labels: Array = []

# Capturas automáticas (modo demo)
var shots_dir := ""
var shot_count := 0
var cast_count := 0
var _shot_index := 2

func start(config: Dictionary) -> void:
	controllers = config.get("controllers", ["human", "ai"])
	shots_dir = config.get("shots_dir", "")
	eng = CombatEngine.new()
	eng.setup(config.teams, config.get("seed", 12345))
	ai = AI.new()
	_build_world()
	board = BoardView.new()
	add_child(board)
	board.build(eng.state)
	fx = FX.new()
	add_child(fx)
	for u in eng.state.units:
		var v = UnitView.new()
		add_child(v)
		v.setup(u)
		v.position = board.cell_to_world(u.pos)
		views[u.id] = v
	hud = HUD.new()
	add_child(hud)
	hud.ability_pressed.connect(_on_ability_pressed)
	hud.end_turn_pressed.connect(_on_end_turn)
	hud.ready_pressed.connect(_on_ready)
	hud.restart_pressed.connect(func(): finished.emit())
	hud.surrender_pressed.connect(_on_surrender)
	hud.update_order(eng, -1)
	_begin_placement()

# =============================================================================
# Mundo: cámara, luz, entorno
# =============================================================================

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://game/sky.gdshader")
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#c9b8d8")
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.04
	e.adjustment_contrast = 1.04
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -20, 0)
	sun.light_color = Color("#ffe6c4")
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.55
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	cam_pivot = Node3D.new()
	add_child(cam_pivot)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cam_zoom
	cam.near = 0.1
	cam.far = 120.0
	cam_pivot.add_child(cam)
	_update_camera()
	_build_marker()
	_build_petals()

func _build_marker() -> void:
	marker = Node3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.24
	cone.bottom_radius = 0.0
	cone.height = 0.42
	cone.radial_segments = 4
	cone.rings = 1
	var m := Props.mat(Color("#ffd23f"), true, 0.04)
	m.emission_enabled = true
	m.emission = Color("#ffb02e")
	m.emission_energy_multiplier = 0.35
	marker.add_child(Props.mesh_node(cone, m))
	marker.visible = false
	add_child(marker)

## Pétalos y motas que flotan sobre el tablero (ambiente)
func _build_petals() -> void:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.06)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	p.material_override = m
	p.amount = 36
	p.lifetime = 12.0
	p.preprocess = 12.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9, 0.5, 9)
	p.position = Vector3(-2, 6, -2)
	p.direction = Vector3(1, -0.3, 0.6)
	p.spread = 25
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.7
	p.gravity = Vector3(0, -0.25, 0)
	p.angular_velocity_min = -90
	p.angular_velocity_max = 90
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.75, 0.82, 0.0))
	g.add_point(0.15, Color(1.0, 0.78, 0.85, 0.9))
	g.add_point(0.85, Color(1.0, 0.95, 0.8, 0.85))
	g.set_color(g.get_point_count() - 1, Color(1.0, 1.0, 0.9, 0.0))
	p.color_ramp = g
	add_child(p)

## Vista isométrica: proyección ortográfica, 45º de giro y ~38º de inclinación.
func _update_camera() -> void:
	cam_pivot.rotation_degrees.y = cam_yaw
	var pitch := deg_to_rad(38.0)
	cam.position = Vector3(0, sin(pitch) * 40.0, cos(pitch) * 40.0)
	cam.look_at(cam_pivot.global_position + Vector3(0, 0.1, 0), Vector3.UP)
	cam.size = cam_zoom

func _process(dt: float) -> void:
	_t += dt
	shake = maxf(0.0, shake - dt * 2.2)
	_pan_keys(dt)
	cam.h_offset = randf_range(-1, 1) * shake * shake * 0.25
	cam.v_offset = randf_range(-1, 1) * shake * shake * 0.25
	# Obstáculos semitransparentes si tapan a alguien
	var pts := []
	for id in views:
		if views[id].visible and not views[id].doll.dead and not _hidden(id):
			pts.append(views[id].position)
	board.update_occlusion(pts, cam, dt)
	# Marcador flotante sobre la unidad activa
	if active_uid >= 0 and views.has(active_uid) and not views[active_uid].doll.dead and eng.state.phase == "battle" and not _hidden(active_uid):
		marker.visible = true
		marker.position = views[active_uid].position + Vector3(0, 2.95 + sin(_t * 4.0) * 0.1, 0)
		marker.rotation.y = _t * 1.6
	else:
		marker.visible = false
	# Temporizador del turno humano
	if timer_running and not busy and (mode == "move" or mode == "target"):
		turn_time -= dt
		hud.set_timer(turn_time, TURN_TIME)
		if turn_time <= 0.0:
			timer_running = false
			_on_end_turn()

## ¿Hay que ocultar del todo a esta unidad (invisible y del bando que no mira)?
func _hidden(uid: int) -> bool:
	return views.has(uid) and views[uid].stealth_hidden

## Equipo que está mirando la pantalla (-1: nadie, demo IA contra IA).
func _viewer_team() -> int:
	var humans := controllers.count("human")
	if humans == 1:
		return controllers.find("human")
	if humans == 2 and eng.current_unit_id() >= 0:
		return int(eng.unit(eng.current_unit_id()).team)
	return -1

func _refresh_stealth() -> void:
	var viewer := _viewer_team()
	for id in views:
		var u: Dictionary = eng.unit(id)
		if u.alive and eng.is_stealthed(u):
			views[id].set_stealth(true, viewer >= 0 and viewer != u.team)

func add_shake(v: float) -> void:
	shake = minf(1.2, shake + v)

# =============================================================================
# Colocación
# =============================================================================

func _begin_placement() -> void:
	place_team = 0
	_next_placement_team()

func _next_placement_team() -> void:
	while place_team < 2 and controllers[place_team] == "ai":
		place_team += 1
	if place_team < 2:
		mode = "place"
		place_selected = -1
		var both: bool = controllers[0] == "human" and controllers[1] == "human"
		var label := ("Jugador %d: " % (place_team + 1)) if both else ""
		hud.set_placement(true, label + "Elige un personaje y luego una casilla de inicio. Pulsa ¡Listo! al terminar.")
		_refresh_placement_highlights()
		return
	# Todos los humanos están listos: la IA confirma y empieza el combate
	mode = "idle"
	hud.set_placement(false)
	if shots_dir != "":
		_refresh_placement_highlights()
		hud.set_placement(true, "Elige un personaje y luego una casilla de inicio. Pulsa ¡Listo! al terminar.")
		await _wait(1.2)
		await _maybe_shot("colocacion")
		hud.set_placement(false)
	for t in 2:
		if not eng.state.ready[t]:
			_pending_events.append_array(eng.apply({"type": "ready", "team": t}).events)
	board.clear_highlights()
	_play_and_continue(_pending_events)

func _refresh_placement_highlights() -> void:
	board.clear_highlights()
	for t in 2:
		board.highlight(eng.state.starts[t], C_START[t], t == place_team)
	if place_selected >= 0:
		board.highlight([eng.unit(place_selected).pos], Color(1, 1, 1, 0.6), true, 0.02)

var _pending_events: Array = []

func _on_ready() -> void:
	if mode != "place":
		return
	_pending_events.append_array(eng.apply({"type": "ready", "team": place_team}).events)
	place_team += 1
	board.clear_highlights()
	_next_placement_team()

# =============================================================================
# Bucle de turnos
# =============================================================================

func _play_and_continue(events: Array) -> void:
	busy = true
	mode = "idle"
	board.clear_highlights()
	await play_events(events)
	busy = false
	_begin_control()

func _begin_control() -> void:
	if eng.state.phase == "ended":
		return
	var uid: int = eng.current_unit_id()
	if uid < 0:
		return
	var u: Dictionary = eng.unit(uid)
	hud.update_order(eng, uid)
	if controllers[u.team] == "ai":
		hud.update_bar(eng, uid, false, "")
		_run_ai_turn(uid)
	else:
		mode = "move"
		selected_ability = ""
		turn_time = TURN_TIME
		timer_running = true
		hud.set_timer(turn_time, TURN_TIME)
		_refresh_human()

func _run_ai_turn(uid: int) -> void:
	busy = true
	mode = "idle"
	await _wait(0.35)
	var guard := 0
	while eng.state.phase == "battle" and eng.current_unit_id() == uid and guard < 30:
		guard += 1
		var act: Dictionary = ai.next_action(eng, uid)
		if act.type == "cast" and _hidden(uid):
			await _wait(0.3)
		elif act.type == "cast":
			_preview_cast(uid, act.ability, act.cell)
			hud.update_bar(eng, uid, false, act.ability)
			cast_count += 1
			if cast_count in [3, 9]:
				await _wait(0.2)
				_maybe_shot("apuntando")
			await _wait(0.55)
		elif act.type == "move" and not _hidden(uid):
			var reach: Dictionary = eng.reachable(uid)
			board.clear_highlights()
			board.highlight(reach.keys(), C_MOVE)
			board.highlight(eng.path_from(reach, act.cell), C_PATH, false, 0.02)
			await _wait(0.35)
		_clear_preview()
		var r: Dictionary = eng.apply(act)
		if not r.ok:
			push_warning("IA: acción rechazada %s (%s)" % [act, r.error])
			r = eng.apply({"type": "end_turn", "unit": uid})
		board.clear_highlights()
		await play_events(r.events)
		hud.update_bar(eng, eng.current_unit_id(), false, "")
		await _wait(0.15)
	busy = false
	_begin_control()

## Pausa de impacto: congela un instante y da un pequeño golpe de cámara.
func _hit_stop(secs: float) -> void:
	var prev := Engine.time_scale
	Engine.time_scale = 0.05
	cam.size = cam_zoom * 0.975
	await get_tree().create_timer(secs, true, false, true).timeout
	Engine.time_scale = prev
	var tw := create_tween()
	tw.tween_property(cam, "size", cam_zoom, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _preview_cast(uid: int, ab_id: String, cell: Vector2i) -> void:
	board.clear_highlights()
	board.highlight(eng.target_cells(uid, ab_id), C_RANGE)
	board.highlight(eng.area_cells(ab_id, cell, eng.unit(uid).pos), _area_color(ab_id), true, 0.02)
	_show_preview(uid, ab_id, cell)

## Etiquetas sobre las unidades con el daño/curación esperados
func _show_preview(uid: int, ab_id: String, cell: Vector2i) -> void:
	_clear_preview()
	for e in eng.preview_cast(uid, ab_id, cell):
		if _hidden(e.unit):
			continue
		var l := Label3D.new()
		var heal: bool = e.kind == "heal"
		var txt := ("+%d" if heal else "-%d") % e.min
		if e.max != e.min:
			txt = ("+%d~%d" if heal else "-%d~%d") % [e.min, e.max]
		var hp: int = eng.unit(e.unit).hp
		if not heal and e.min >= hp:
			txt += "  ☠"
		elif not heal and e.max >= hp:
			txt += "  ?"
		l.text = txt
		l.font_size = 60
		l.outline_size = 16
		l.modulate = Color("#7dff8f") if heal else Color("#ffd04a")
		l.outline_modulate = Color("#2a1d16")
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.pixel_size = 0.0065
		l.position = views[e.unit].position + Vector3(0, 2.85, 0)
		add_child(l)
		preview_labels.append(l)

func _clear_preview() -> void:
	for l in preview_labels:
		l.queue_free()
	preview_labels.clear()

func _refresh_human() -> void:
	var uid: int = eng.current_unit_id()
	if uid < 0:
		return
	hud.update_bar(eng, uid, true, selected_ability)
	board.clear_highlights()
	_clear_preview()
	if eng.in_bounds(hover_cell) and eng.cell_kind(hover_cell) != "void":
		board.highlight([hover_cell], Color(1, 1, 1, 0.35), false, 0.03)
	if mode == "move":
		var reach: Dictionary = eng.reachable(uid)
		board.highlight(reach.keys(), C_MOVE)
		if reach.has(hover_cell) and hover_cell != eng.unit(uid).pos:
			board.highlight(eng.path_from(reach, hover_cell), C_PATH, false, 0.02)
	elif mode == "target":
		var valid: Array = eng.target_cells(uid, selected_ability)
		board.highlight(_blocked_cells(uid, selected_ability, valid), C_NOLOS)
		board.highlight(valid, C_RANGE)
		if hover_cell in valid and eng.cast_error(uid, selected_ability, hover_cell) == "":
			board.highlight(eng.area_cells(selected_ability, hover_cell, eng.unit(uid).pos), _area_color(selected_ability), true, 0.02)
			_show_preview(uid, selected_ability, hover_cell)

## Color del área: verde-rosa para habilidades de apoyo, rojo para ataques.
func _area_color(ab_id: String) -> Color:
	var ab: Dictionary = Data.ABILITIES[ab_id]
	if ab.get("affects", "") == "allies" or ab.target == "ally":
		return C_HEAL
	return C_AREA

## Casillas a distancia correcta pero sin línea de visión (en gris, para que se entienda)
func _blocked_cells(uid: int, ab_id: String, valid: Array) -> Array:
	var ab: Dictionary = Data.ABILITIES[ab_id]
	if not ab.los:
		return []
	var no_los := ab.duplicate()
	no_los.los = false
	var from: Vector2i = eng.unit(uid).pos
	var out := []
	for y in eng.state.h:
		for x in eng.state.w:
			var p := Vector2i(x, y)
			if p in valid or not eng.in_range(uid, no_los, from, p):
				continue
			if eng.is_walkable(p) or eng.unit_at(p) != -1:
				out.append(p)
	return out

const ABILITY_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]

# =============================================================================
# Entrada del jugador
# =============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q:
				_rotate_camera(90.0)
			KEY_E:
				_rotate_camera(-90.0)
			KEY_ESCAPE:
				_cancel()
			KEY_SPACE:
				_on_end_turn()
			_:
				var i: int = ABILITY_KEYS.find(event.keycode)
				var uid: int = eng.current_unit_id()
				if i >= 0 and uid >= 0:
					var abs_: Array = Data.CLASSES[eng.unit(uid).cls].abilities
					if i < abs_.size():
						_on_ability_pressed(abs_[i])
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_zoom = clampf(cam_zoom - 0.8, 7.0, 32.0)
			_update_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_zoom = clampf(cam_zoom + 0.8, 7.0, 32.0)
			_update_camera()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_drag = true
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_click(_mouse_cell(event.position))
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		_drag = false
	elif event is InputEventMouseMotion and _drag:
		_pan(Vector2(-event.relative.x, event.relative.y))
	elif event is InputEventMouseMotion:
		var c := _mouse_cell(event.position)
		if c != hover_cell:
			hover_cell = c
			var id: int = eng.unit_at(c)
			hud.show_hover(eng, id)
			if not busy and (mode == "move" or mode == "target"):
				_refresh_human()

func _clamp_pivot(p: Vector3) -> Vector3:
	var hw: float = eng.state.w * 0.5
	var hh: float = eng.state.h * 0.5
	return Vector3(clampf(p.x, -hw, hw), 0, clampf(p.z, -hh, hh))

## Desplazar la cámara (WASD / flechas / arrastrar con botón central).
func _pan(screen_delta: Vector2) -> void:
	var yaw := deg_to_rad(cam_yaw)
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var k := cam_zoom / 900.0
	cam_pivot.position = _clamp_pivot(cam_pivot.position + right * screen_delta.x * k + fwd * screen_delta.y * k)

var _drag := false

func _pan_keys(dt: float) -> void:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y -= 1
	if v != Vector2.ZERO:
		_pan(v * dt * 900.0 * 0.9)

func _rotate_camera(deg: float) -> void:
	cam_yaw += deg
	var tw := create_tween()
	tw.tween_property(cam_pivot, "rotation_degrees:y", cam_yaw, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _mouse_cell(screen: Vector2) -> Vector2i:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return Vector2i(-99, -99)
	var t := -o.y / d.y
	return board.world_to_cell(o + d * t)

func _cancel() -> void:
	if mode == "target":
		mode = "move"
		selected_ability = ""
		_refresh_human()
	elif mode == "place":
		place_selected = -1
		_refresh_placement_highlights()

func _click(c: Vector2i) -> void:
	if busy:
		return
	match mode:
		"place":
			var id: int = eng.unit_at(c)
			if id != -1 and eng.unit(id).team == place_team:
				place_selected = id
			elif place_selected != -1:
				var r: Dictionary = eng.apply({"type": "place", "unit": place_selected, "cell": c})
				if r.ok:
					play_events(r.events)
				place_selected = -1
			_refresh_placement_highlights()
		"move":
			var uid: int = eng.current_unit_id()
			var r: Dictionary = eng.apply({"type": "move", "unit": uid, "cell": c})
			if r.ok:
				_human_events(r.events)
		"target":
			var uid2: int = eng.current_unit_id()
			var r2: Dictionary = eng.apply({"type": "cast", "unit": uid2, "ability": selected_ability, "cell": c})
			if r2.ok:
				selected_ability = ""
				mode = "move"
				_human_events(r2.events)
			else:
				hud.show_tooltip("No se puede: " + ("no hay objetivo" if r2.error == "objetivo invisible" else r2.error))

func _human_events(events: Array) -> void:
	busy = true
	board.clear_highlights()
	_clear_preview()
	await play_events(events)
	busy = false
	var uid: int = eng.current_unit_id()
	if eng.state.phase == "battle" and uid >= 0 and controllers[eng.unit(uid).team] == "human" and not _turn_changed(events):
		mode = "move"
		_refresh_human()
	else:
		_begin_control()

func _turn_changed(events: Array) -> bool:
	for e in events:
		if e.t == "turn_start":
			return true
	return false

func _on_ability_pressed(ab_id: String) -> void:
	if busy or (mode != "move" and mode != "target"):
		return
	var uid: int = eng.current_unit_id()
	if uid < 0 or controllers[eng.unit(uid).team] != "human":
		return
	if selected_ability == ab_id:
		_cancel()
		return
	var ab: Dictionary = Data.ABILITIES[ab_id]
	if ab.target == "self":
		var r: Dictionary = eng.apply({"type": "cast", "unit": uid, "ability": ab_id, "cell": eng.unit(uid).pos})
		if r.ok:
			_human_events(r.events)
		else:
			hud.show_tooltip("No se puede: " + r.error)
		return
	selected_ability = ab_id
	mode = "target"
	_refresh_human()

func _on_end_turn() -> void:
	if busy or (mode != "move" and mode != "target"):
		return
	var uid: int = eng.current_unit_id()
	if uid < 0 or controllers[eng.unit(uid).team] != "human":
		return
	var r: Dictionary = eng.apply({"type": "end_turn", "unit": uid})
	if r.ok:
		mode = "idle"
		_human_events(r.events)

# =============================================================================
# Reproducción de eventos
# =============================================================================

func play_events(events: Array) -> void:
	for ev in events:
		await _play_event(ev)
	for id in views:
		views[id].statuses = eng.unit(id).statuses.duplicate(true)
		views[id].hp = eng.unit(id).hp

func _uname(id: int) -> String:
	var u: Dictionary = eng.unit(id)
	var col: String = HUD.TEAM_COLORS[u.team].lightened(0.4).to_html(false)
	return "[color=#%s]%s[/color]" % [col, u.name]

func _wp(c: Vector2i) -> Vector3:
	return board.cell_to_world(c)

func _play_event(ev: Dictionary) -> void:
	match ev.t:
		"place":
			var v = views[ev.unit]
			var tw := create_tween()
			tw.tween_property(v, "position", _wp(ev.cell), 0.18).set_trans(Tween.TRANS_QUAD)
			v.doll.impulse_squash(4.0)
		"battle_start":
			hud.set_placement(false)
			hud.show_banner("¡A luchar!", Color("#ffe08a"))
			hud.add_log("[b]Comienza el combate[/b]")
			add_shake(0.3)
			await _wait(0.6)
			_maybe_shot("inicio")
		"turn_start":
			active_uid = ev.unit
			_refresh_stealth()
			for id in views:
				views[id].set_active(id == ev.unit)
			hud.update_order(eng, ev.unit)
			var u: Dictionary = eng.unit(ev.unit)
			hud.show_banner("Turno de %s" % u.name, HUD.TEAM_COLORS[u.team].lightened(0.45))
			hud.add_log("— Ronda %d: turno de %s" % [ev.round, _uname(ev.unit)])
			views[ev.unit].doll.impulse_squash(-4.0)
			# la cámara se desplaza suavemente hacia la unidad activa (salvo si está oculta)
			var target: Vector3 = _clamp_pivot(views[ev.unit].position if not _hidden(ev.unit) else cam_pivot.position)
			var tw := create_tween()
			tw.tween_property(cam_pivot, "position", Vector3(target.x, 0, target.z), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			await _wait(0.25)
		"move":
			var v = views[ev.unit]
			v.doll.walking = true
			var path: Array = ev.path
			for i in range(1, path.size()):
				var to := _wp(path[i])
				v.face_world_dir(to - v.position, cam)
				var tw := create_tween()
				tw.tween_property(v, "position", to, 0.2)
				await tw.finished
			v.doll.walking = false
			v.doll.impulse_squash(3.0)
		"cast":
			_spawn_logged = false
			await _play_cast(ev)
		"dash":
			var v = views[ev.unit]
			v.doll.impulse_squash(-6.0)
			var tw := create_tween()
			tw.tween_property(v, "position", _wp(ev.to), 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			await tw.finished
			fx.burst(_wp(ev.to), Color("#d8c7a8"), 22, 2.5, 0.16, -5.0, 0.6, 0.1)
			add_shake(0.5)
			v.doll.impulse_squash(7.0)
		"teleport" when _hidden(ev.unit):
			views[ev.unit].position = _wp(ev.to)
		"teleport":
			var v = views[ev.unit]
			fx.burst(_wp(ev.from), Color("#ff8a2a"), 30, 2.5, 0.14, 2.0)
			var tw := create_tween()
			tw.tween_property(v, "scale", Vector3(0.05, 1.6, 0.05), 0.15)
			await tw.finished
			v.position = _wp(ev.to)
			fx.burst(_wp(ev.to), Color("#ffb53b"), 30, 2.5, 0.14, 2.0)
			var tw2 := create_tween()
			tw2.tween_property(v, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			await tw2.finished
		"damage":
			var v = views[ev.unit]
			v.hp = ev.hp
			v.doll.play("hit")
			var col := Color("#ff5d4a")
			if ev.source == "burn":
				col = Color("#ff9a3a")
				fx.burst(v.position, Color("#ff6a1a"), 18, 1.5, 0.14, 2.5, 0.6, 0.6)
			elif ev.source == "poison":
				col = Color("#a6e05a")
				fx.impact(v.position, "poison")
			fx.float_text(v.position, "-%d" % ev.amount, col, 64 if ev.amount < 15 else 80)
			add_shake(0.15 + minf(ev.amount, 25) * 0.012)
			if ev.amount >= 12 and ev.source == "attack":
				await _hit_stop(0.07)
			var why: String = {"burn": " (quemadura)", "poison": " (veneno)", "collision": " (choque)", "blast": " (explosión)"}.get(ev.source, "")
			hud.add_log("  %s pierde [color=#ff7b6b]%d[/color] PV%s" % [_uname(ev.unit), ev.amount, why])
			await _wait(0.12)
		"heal" when _hidden(ev.unit):
			views[ev.unit].hp = ev.hp
			hud.add_log("  %s recupera [color=#7dff8f]%d[/color] PV" % [_uname(ev.unit), ev.amount])
		"status" when _hidden(ev.unit):
			views[ev.unit].statuses = eng.unit(ev.unit).statuses.duplicate(true)
		"stat" when _hidden(ev.unit):
			pass
		"heal":
			var v = views[ev.unit]
			v.hp = ev.hp
			fx.float_text(v.position, "+%d" % ev.amount, Color("#7dff8f"))
			hud.add_log("  %s recupera [color=#7dff8f]%d[/color] PV" % [_uname(ev.unit), ev.amount])
		"status":
			var v = views[ev.unit]
			v.statuses = eng.unit(ev.unit).statuses.duplicate(true)
			var nm: String = Data.STATUS_NAMES.get(ev.status, ev.status)
			fx.float_text(v.position + Vector3(0, 0.45, 0), nm, Color("#ffd04a"), 44)
			hud.add_log("  %s: [color=#ffd04a]%s[/color] (%d t)" % [_uname(ev.unit), nm, ev.turns])
			if ev.status == "guard":
				fx.impact(v.position, "buff")
			elif ev.status == "stealth":
				fx.burst(v.position, Color("#4a3a6a"), 40, 1.8, 0.2, 1.0, 0.9, 0.4)
				_refresh_stealth()
				await _wait(0.3)
		"status_end":
			views[ev.unit].statuses = eng.unit(ev.unit).statuses.duplicate(true)
			if ev.status == "stealth":
				var v = views[ev.unit]
				v.set_stealth(false, false)
				fx.burst(v.position, Color("#4a3a6a"), 26, 1.6, 0.16, 1.0, 0.7, 0.3)
				hud.add_log("  [color=#c9a8ff]%s sale de las sombras[/color]" % _uname(ev.unit))
		"bump":
			var ov = views[ev.other]
			fx.float_text(ov.position + Vector3(0, 0.55, 0), "¡Descubierta!", Color("#c9a8ff"), 50)
			hud.add_log("  [color=#c9a8ff]%s tropieza con %s, que estaba oculta[/color]" % [_uname(ev.unit), _uname(ev.other)])
			add_shake(0.3)
			await _wait(0.3)
		"ambush":
			var v = views[ev.unit]
			v.set_stealth(true, false)
			fx.float_text(v.position + Vector3(0, 0.55, 0), "¡Emboscada!", Color("#c9a8ff"), 52)
			hud.add_log("  [color=#c9a8ff]¡Ataque desde las sombras! (+50%)[/color]")
		"execute":
			fx.float_text(views[ev.unit].position + Vector3(0, 0.55, 0), "¡Remate!", Color("#ff6a6a"), 52)
		"stat":
			var v = views[ev.unit]
			var d: int = ev.delta_mp
			if ev.has("delta_ap"):
				var dap: int = int(ev.delta_ap)
				fx.float_text(v.position + Vector3(0, 0.45, 0), ("+%d PA" if dap > 0 else "%d PA") % dap, Color("#9fdcff") if dap < 0 else Color("#ffe27a"), 44)
				if dap > 0:
					fx.burst(v.position, Color("#ffe9a8"), 20, 2.0, 0.1, 1.5, 0.6, 0.2)
				else:
					fx.impact(v.position, "ice")
				await _wait(0.2)
				return
			fx.float_text(v.position + Vector3(0, 0.45, 0), ("+%d PM" if d > 0 else "%d PM") % d, Color("#6fd3ff"), 44)
			if d > 0:
				fx.burst(v.position, Color("#bff5e6"), 20, 2.0, 0.1, 1.5, 0.6, 0.2)
			else:
				fx.impact(v.position, "thorn")
			await _wait(0.2)
		"push":
			var v = views[ev.unit]
			var path: Array = ev.path
			v.doll.impulse_squash(-5.0)
			for i in range(1, path.size()):
				var tw := create_tween()
				tw.tween_property(v, "position", _wp(path[i]), 0.1)
				await tw.finished
				fx.burst(_wp(path[i]), Color("#d8c7a8"), 6, 1.0, 0.1, -3.0, 0.4, 0.05)
			if ev.collide:
				var last: Vector2i = path[path.size() - 1]
				var prev: Vector2i = path[path.size() - 2] if path.size() > 1 else last
				var dir := last - prev
				if dir == Vector2i.ZERO:
					dir = _guess_push_dir(ev.unit)
				board.wobble_prop(last + dir)
				var bump := create_tween()
				bump.tween_property(v, "position", _wp(last) + Vector3(dir.x, 0, dir.y) * 0.25, 0.06)
				bump.tween_property(v, "position", _wp(last), 0.12)
				add_shake(0.5)
				v.doll.impulse_squash(8.0)
				await bump.finished
		"spawn":
			var stone: bool = ev.kind == "stone"
			board.spawn_bramble(ev.cell, ev.kind)
			fx.burst(_wp(ev.cell), {"stone": Color("#b9bcc4"), "ice": Color("#cfefff")}.get(ev.kind, Color("#7ccf4f")), 20, 2.5, 0.14)
			if stone:
				add_shake(0.25)
			if not _spawn_logged:
				_spawn_logged = true
				hud.add_log({"stone": "  Se alza un muro de piedra", "ice": "  Se alza hielo"}.get(ev.kind, "  Brota un zarzal"))
			await _wait(0.12)
		"despawn":
			board.despawn_bramble(ev.cell)
		"swap":
			var va = views[ev.unit]
			var vb = views[ev.other]
			fx.burst(va.position, Color("#c99bff"), 22, 2.2, 0.12, 2.0)
			fx.burst(vb.position, Color("#c99bff"), 22, 2.2, 0.12, 2.0)
			var tw := create_tween().set_parallel(true)
			tw.tween_property(va, "scale", Vector3(0.05, 1.5, 0.05), 0.14)
			tw.tween_property(vb, "scale", Vector3(0.05, 1.5, 0.05), 0.14)
			await tw.finished
			va.position = _wp(ev.a)
			vb.position = _wp(ev.b)
			var tw2 := create_tween().set_parallel(true)
			tw2.tween_property(va, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw2.tween_property(vb, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			hud.add_log("  %s y %s intercambian posiciones" % [_uname(ev.unit), _uname(ev.other)])
			await tw2.finished
		"absorb":
			var v = views[ev.unit]
			v.statuses = eng.unit(ev.unit).statuses.duplicate(true)
			fx.float_text(v.position + Vector3(0, 0.3, 0), "(%d)" % ev.amount, Color("#9fd3ff"), 52)
			fx.impact(v.position, "buff")
			hud.add_log("  El escudo de %s absorbe [color=#9fd3ff]%d[/color]" % [_uname(ev.unit), ev.amount])
		"obstacle_damage":
			board.wobble_prop(ev.cell)
			fx.burst(_wp(ev.cell) + Vector3(0, 0.4, 0), Color("#c98a4b"), 10, 1.8, 0.08, 0.0, 0.5, 0.15)
			fx.float_text(_wp(ev.cell), "-%d" % ev.amount, Color("#e8c29a"), 48)
			await _wait(0.08)
		"obstacle_spawn":
			board.spawn_prop(ev.cell, ev.kind)
			await _wait(0.3)
			fx.burst(_wp(ev.cell), Color("#d8c7a8"), 14, 1.6, 0.1, -3.0, 0.4, 0.05)
			add_shake(0.15)
			hud.add_log("  %s" % ("Aparece un barril explosivo" if ev.kind == "barrel" else "Aparece una caja"))
		"obstacle_move":
			await board.move_prop(ev.path, ev.sink)
			var last: Vector2i = ev.to
			if ev.sink:
				fx.burst(_wp(last), Color("#9fd8ff"), 30, 2.5, 0.12, -3.0, 0.7, 0.2)
				hud.add_log("  [color=#9fd8ff]%s cae al agua[/color]" % ("El barril" if ev.kind == "barrel" else "La caja"))
			else:
				fx.burst(_wp(last), Color("#d8c7a8"), 10, 1.2, 0.1, -3.0, 0.4, 0.05)
		"obstacle_break":
			var kind: String = ev.get("kind", "crate")
			board.break_prop(ev.cell, kind)
			add_shake(0.45)
			var names := {"tree": "Un árbol cae", "rock": "Una roca se hace añicos", "crate": "Una caja se rompe",
				"barrel": "Un barril revienta", "bramble": "La zarza se deshace", "stone": "El muro de piedra se derrumba", "ice": "El hielo se hace añicos"}
			hud.add_log("  [color=#e8c29a]%s: el paso queda libre[/color]" % names.get(kind, "Un obstáculo se rompe"))
			await _wait(0.35 if kind == "tree" else 0.2)
		"blast":
			var bp := _wp(ev.cell)
			fx.impact(bp, "explosion")
			fx.burst(bp + Vector3(0, 0.4, 0), Color("#ff8a2a"), 40, 4.0, 0.16, -3.0, 0.7, 0.4)
			add_shake(1.0)
			hud.add_log("  [color=#ff9a3a][b]¡El barril explota![/b][/color]")
			await _hit_stop(0.08)
		"death":
			var v = views[ev.unit]
			v.doll.die()
			v.set_active(false)
			hud.add_log("  [b]%s cae derrotado[/b]" % _uname(ev.unit))
			fx.burst(v.position, Color("#e8e0ff"), 30, 2.0, 0.16, 1.0, 1.2, 0.5)
			add_shake(0.6)
			var tw := create_tween()
			tw.tween_interval(1.6)
			tw.tween_property(v.ring, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
			tw.tween_callback(v.hide)
			await _wait(0.6)
		"end_turn":
			views[ev.unit].set_active(false)
			active_uid = -1
			timer_running = false
		"game_over":
			if ev.get("reason", "") == "surrender":
				hud.add_log("[b]El equipo %s se rinde[/b]" % ("azul" if ev.team == 0 else "rojo"))
			_game_over(ev.winner)

var _spawn_logged := false

func _guess_push_dir(uid: int) -> Vector2i:
	return Vector2i(1, 0)

func _play_cast(ev: Dictionary) -> void:
	var ab: Dictionary = Data.ABILITIES[ev.ability]
	var v = views[ev.unit]
	var from := _wp(ev.from)
	var to := _wp(ev.cell)
	if _hidden(ev.unit):
		# oculta y sin atacar: nada que delate su posición (ni animación ni proyectil)
		if not CombatEngine.has_damage(ab):
			hud.add_log("%s usa [b]%s[/b]" % [_uname(ev.unit), ab.name])
			if ev.cell != ev.from and ab.target != "self":
				fx.impact(to, "buff")
			await _wait(0.3)
			return
	hud.add_log("%s usa [b]%s[/b]" % [_uname(ev.unit), ab.name])
	hud.update_bar(eng, ev.unit, false, "")
	if to.distance_to(from) > 0.1:
		v.face_world_dir(to - from, cam)
	var anim: String = ab.get("anim", "cast")
	v.doll.play(anim)
	match anim:
		"melee":
			await _wait(0.18)
			if ev.ability != "embestida":
				var dir := (to - from).normalized()
				var tw := create_tween()
				tw.tween_property(v, "position", from + dir * 0.35, 0.08)
				tw.tween_property(v, "position", from, 0.2)
				await _wait(0.08)
				fx.impact(to, "melee")
				add_shake(0.35)
		"buff":
			await _wait(0.25)
			fx.impact(from, "buff")
			await _wait(0.2)
		_:
			await _wait(0.26)
	var kind: String = ab.get("fx", "")
	if kind != "":
		var up := Vector3(0, 1.0, 0)
		if kind == "heal" and ev.cell == ev.from:
			fx.impact(to, "heal")
		else:
			await fx.projectile(from + up, to + Vector3(0, 0.8, 0), kind)
			fx.impact(to, kind)
		if kind == "explosion":
			add_shake(0.9)
		if cast_count in [3, 9] or (kind == "explosion" and _shot_index < 7):
			_maybe_shot("impacto")
	if ab.has("area") and ab.area.shape != "single" and kind != "heal":
		var cells: Array = eng.area_cells(ev.ability, ev.cell, ev.from)
		var col: Color = Color("#ff8a2a") if kind in ["fire", "explosion"] else ({"ice": Color("#bfeaff"), "poison": Color("#9ad84a")}.get(kind, Color("#e8e0c8")))
		for c in cells:
			if c != ev.from:
				fx.burst(_wp(c), col, 8, 1.6, 0.1, 1.5, 0.45, 0.1)
	if ev.ability == "garfio" or ev.ability == "liana":
		await fx.projectile(from + Vector3(0, 1.0, 0), to + Vector3(0, 0.8, 0), "arrow")
	elif ev.ability == "zarzal":
		fx.impact(to, "thorn")

## El jugador se rinde: termina el combate y vuelve a la selección.
var _surrendered := false
func _on_surrender() -> void:
	if _surrendered:
		return
	_surrendered = true
	var team := 0
	if controllers.count("human") == 1:
		team = controllers.find("human")
	elif eng.state.phase == "battle":
		team = int(eng.unit(eng.current_unit_id()).team)
	var r: Dictionary = eng.apply({"type": "surrender", "team": team})
	if r.ok:
		hud.show_banner("Te rindes", Color("#ff9a7a"))
		play_events(r.events)
	await _wait(2.2)
	finished.emit()

func _game_over(winner: int) -> void:
	mode = "idle"
	board.clear_highlights()
	var text := ""
	var col := Color("#ffe08a")
	var humans := controllers.count("human")
	if humans == 1:
		var human_team := controllers.find("human")
		text = "¡Victoria!" if winner == human_team else "Derrota"
		col = Color("#ffe08a") if winner == human_team else Color("#ff7b6b")
	else:
		text = "Gana el equipo %s" % ("azul" if winner == 0 else "rojo")
		col = HUD.TEAM_COLORS[winner].lightened(0.4)
	hud.add_log("[b]Fin del combate[/b]")
	hud.show_game_over(text, col)
	_celebrate(winner)
	await _wait(1.8)
	_maybe_shot("final")
	if shots_dir != "":
		await _wait(0.5)
		get_tree().quit()

func _celebrate(winner: int) -> void:
	var confetti := [Color("#ffd23f"), Color("#ff7aa8"), Color("#6fd3ff"), Color("#7ccf4f"), Color("#ffffff")]
	for k in 4:
		for id in views:
			var v = views[id]
			if v.doll.dead or v.team != winner:
				continue
			v.doll.play("buff")
			v.doll.impulse_squash(5.0)
			fx.burst(v.position + Vector3(0, 1.6, 0), confetti[(k + id) % confetti.size()], 26, 3.2, 0.12, -3.0, 1.4, 0.4)
		await _wait(0.9)

# =============================================================================
# Capturas
# =============================================================================

func _maybe_shot(tag: String) -> void:
	if shots_dir == "" or (shot_count >= 9 and tag != "final"):
		return
	shot_count += 1
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%02d_%s.png" % [shots_dir, _shot_index, tag]
	_shot_index += 1
	img.save_png(path)
	print("captura: ", path)
