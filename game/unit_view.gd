# Vista 3D de una unidad: el paper-doll 2D se renderiza en un SubViewport y se
# muestra en un Sprite3D tipo billboard sobre el tablero 3D.
extends Node3D

const ModelActor := preload("res://game/model_actor.gd")
const VP_SIZE := 256
const PIXEL := 0.0079
const RES := 1.0
const TEAM_COLORS := [Color("#3d8bff"), Color("#ff5a4a")]

var uid := -1
var team := 0
var cls := ""
var doll: Node3D   # el personaje 3D animado (conserva el nombre por compatibilidad)
var overlay: Node2D
var sprite: Sprite3D
var ring: MeshInstance3D
var shadow: MeshInstance3D
var viewport: SubViewport
var hp := 1
var max_hp := 1
var shown_hp := 1.0
var statuses: Array = []
var active := false
var t := 0.0

func setup(u: Dictionary) -> void:
	uid = u.id
	team = u.team
	cls = u.cls
	hp = u.hp
	max_hp = u.max_hp
	shown_hp = hp
	viewport = SubViewport.new()
	viewport.size = Vector2i(VP_SIZE, VP_SIZE)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	doll = ModelActor.new()
	add_child(doll)
	doll.setup(cls)
	overlay = Node2D.new()
	overlay.draw.connect(_draw_overlay)
	overlay.scale = Vector2(RES, RES)
	viewport.add_child(overlay)

	sprite = Sprite3D.new()
	sprite.texture = viewport.get_texture()
	sprite.pixel_size = PIXEL
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.shaded = false
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.position = Vector3(0, (VP_SIZE * 0.5 - 18 * RES) * PIXEL + 0.22, 0)
	add_child(sprite)

	# Sombra suave + anillo de equipo
	shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 0.75)
	shadow.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://game/blob_shadow.gdshader")
	shadow.material_override = sm
	shadow.position.y = 0.012
	add_child(shadow)
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.36
	tm.outer_radius = 0.43
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = TEAM_COLORS[team]
	rm.emission_enabled = true
	rm.emission = TEAM_COLORS[team]
	rm.emission_energy_multiplier = 0.6
	ring.material_override = rm
	ring.scale = Vector3(1, 0.25, 1)
	ring.position.y = 0.02
	add_child(ring)

func _process(dt: float) -> void:
	t += dt
	if not _oriented and is_inside_tree():
		# al empezar, cada unidad mira hacia el centro del tablero
		_oriented = true
		var to_center := -global_position
		doll.face_dir(to_center if to_center.length() > 0.1 else Vector3(0, 0, 1), true)
	if doll.dead:
		return
	shown_hp = move_toward(shown_hp, hp, dt * maxf(20.0, absf(shown_hp - hp) * 4.0))
	var pulse := 1.0 + (sin(t * 6.0) * 0.08 if active else 0.0)
	ring.scale = Vector3(pulse, 0.25, pulse)
	overlay.queue_redraw()

func _draw_overlay() -> void:
	if doll.dead:
		return
	# Barra de vida dibujada en el propio viewport del personaje
	var w := 84.0
	var x := VP_SIZE / RES * 0.5 - w * 0.5
	var y: float = {"roca": 4.0, "ascua": 2.0, "brisa": 6.0, "savia": 4.0,
		"bruma": 4.0, "trueno": 5.0, "furia": 4.0, "escarcha": 2.0,
		"espectro": 4.0, "hueso": 6.0, "aurora": 4.0, "jilguero": 5.0}.get(cls, 4.0)
	overlay.draw_rect(Rect2(x - 3, y - 3, w + 6, 14), Color(0.08, 0.07, 0.1, 0.85))
	var frac := clampf(shown_hp / float(max_hp), 0.0, 1.0)
	var real := clampf(hp / float(max_hp), 0.0, 1.0)
	overlay.draw_rect(Rect2(x, y, w * frac, 8), Color(1, 1, 1, 0.9))
	overlay.draw_rect(Rect2(x, y, w * real, 8), TEAM_COLORS[team].lightened(0.15))
	# Iconos de estado
	var ix := x
	for s in statuses:
		var col := Color.WHITE
		match s.id:
			"burn": col = Color("#ff7a2e")
			"guard": col = Color("#9fb7c9")
			"marked": col = Color("#ffd23f")
			"inspired": col = Color("#ffe27a")
			"rooted": col = Color("#7ccf4f")
			"poison": col = Color("#a6e05a")
			"chill": col = Color("#8fd8ff")
			"might": col = Color("#ff5d4a")
			"shield": col = Color("#6fb6ff")
			"regen": col = Color("#7dff8f")
			"stealth": col = Color("#9a7ae0")
		overlay.draw_circle(Vector2(ix + 6, y + 20), 6, Color(0.08, 0.07, 0.1))
		overlay.draw_circle(Vector2(ix + 6, y + 20), 4.5, col)
		ix += 15

## Invisible: translúcida para su equipo; si el rival es humano y ella es de la IA, oculta.
var stealth_hidden := false
func set_stealth(on: bool, hidden: bool) -> void:
	stealth_hidden = on and hidden
	doll.set_ghost((1.0 if hidden else 0.6) if on else 0.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(sprite, "modulate:a", 0.0 if stealth_hidden else (0.55 if on else 1.0), 0.35)
	ring.visible = not stealth_hidden
	shadow.visible = not stealth_hidden

func set_active(v: bool) -> void:
	active = v

func face_world_dir(dir: Vector3, _cam: Camera3D = null) -> void:
	doll.face_dir(dir)

var _oriented := false
