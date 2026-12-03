# Ranura de habilidad dibujada por código, con todos sus estados:
# normal, encima, seleccionada, sin PA, en recarga, límite por turno y bloqueada (turno ajeno).
extends Control

signal pressed(ab_id: String)
signal hovered(slot: Control, on: bool)

const AbilityIcon := preload("res://game/ability_icon.gd")
const INK := Color(0.13, 0.08, 0.07)
const GOLD := Color("#d9a65a")
const GOLD_HI := Color("#ffe08a")

var ab_id := ""
var key: String = "1"
var cost := 0
var state := "ready"      # ready | no_ap | cooldown | limit | locked
var cd_left := 0
var cd_max := 1
var selected := false
var hover := false
var icon: Control
var overlay: Control
var _t := 0.0
var _press := 0.0
var _sat_mat: ShaderMaterial

const SAT_SHADER := "shader_type canvas_item;\nuniform float sat = 1.0;\nuniform float bright = 1.0;\nvoid fragment() { vec4 c = COLOR; float l = dot(c.rgb, vec3(0.299, 0.587, 0.114)); COLOR = vec4(mix(vec3(l), c.rgb, sat) * bright, c.a); }"

func setup(id: String, k: String, ap_cost: int, px := 74) -> void:
	ab_id = id
	key = k
	cost = ap_cost
	custom_minimum_size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_STOP
	icon = AbilityIcon.new()
	var m := maxi(5, px / 9)
	icon.setup(id, px - m * 2)
	icon.position = Vector2(m, m)
	icon.size = Vector2(px - m * 2, px - m * 2)
	icon.custom_minimum_size = Vector2.ZERO
	var sh := Shader.new()
	sh.code = SAT_SHADER
	_sat_mat = ShaderMaterial.new()
	_sat_mat.shader = sh
	icon.material = _sat_mat
	add_child(icon)
	overlay = Control.new()
	overlay.anchor_right = 1.0
	overlay.anchor_bottom = 1.0
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(func(): draw_overlay(overlay))
	add_child(overlay)
	mouse_entered.connect(func():
		hover = true
		hovered.emit(self, true)
		_lift())
	mouse_exited.connect(func():
		hover = false
		hovered.emit(self, false)
		_lift())

func set_state(s: String, cd := 0, cdmax := 1, sel := false) -> void:
	state = s
	cd_left = cd
	cd_max = maxi(1, cdmax)
	selected = sel
	match s:
		"ready":
			_sat_mat.set_shader_parameter("sat", 1.0)
			_sat_mat.set_shader_parameter("bright", 1.0)
		"locked":
			_sat_mat.set_shader_parameter("sat", 0.75)
			_sat_mat.set_shader_parameter("bright", 0.8)
		"no_ap":
			_sat_mat.set_shader_parameter("sat", 0.15)
			_sat_mat.set_shader_parameter("bright", 0.75)
		_:
			_sat_mat.set_shader_parameter("sat", 0.0)
			_sat_mat.set_shader_parameter("bright", 0.55)
	_lift()
	queue_redraw()
	overlay.queue_redraw()

func usable() -> bool:
	return state == "ready"

func _lift() -> void:
	pivot_offset = size * 0.5
	var target := 1.0
	if selected:
		target = 1.1
	elif hover and state != "locked":
		target = 1.06
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(target, target), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		if state == "ready":
			_press = 1.0
			pressed.emit(ab_id)
		else:
			# pequeño "no" visual
			var tw := create_tween()
			tw.tween_property(self, "position:x", position.x + 4, 0.04)
			tw.tween_property(self, "position:x", position.x - 4, 0.06)
			tw.tween_property(self, "position:x", position.x, 0.04)
		accept_event()

func _process(dt: float) -> void:
	_t += dt
	_press = maxf(0.0, _press - dt * 6.0)
	if selected or hover or _press > 0.0:
		queue_redraw()

static func rrect(r: Rect2, rad: float, seg := 5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [r.position + Vector2(r.size.x - rad, rad), r.position + Vector2(r.size.x - rad, r.size.y - rad),
		r.position + Vector2(rad, r.size.y - rad), r.position + Vector2(rad, rad)]
	for ci in 4:
		for i in seg + 1:
			var a := -PI * 0.5 + (ci + float(i) / seg) * PI * 0.5
			pts.append(corners[ci] + Vector2(cos(a), sin(a)) * rad)
	return pts

func _ring(r: Rect2, rad: float, col: Color, w: float) -> void:
	var p := rrect(r, rad)
	p.append(p[0])
	draw_polyline(p, col, w, true)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var rad := 14.0 * minf(1.0, size.x / 56.0)
	# brillo exterior animado si está seleccionada
	if selected:
		var pulse := 0.5 + 0.5 * sin(_t * 6.0)
		for i in 4:
			_ring(r.grow(2 + i * 3), rad + 2 + i * 3, Color(1.0, 0.82, 0.3, (0.85 - i * 0.2) * (0.55 + 0.45 * pulse)), 3.5)
	# sombra y hueco
	draw_colored_polygon(rrect(Rect2(r.position + Vector2(0, 4), r.size), rad), Color(0, 0, 0, 0.35))
	draw_colored_polygon(rrect(r, rad), INK)
	draw_colored_polygon(rrect(r.grow(-3), rad - 2), Color("#2a1b14"))
	# marco
	var rim := GOLD
	if state == "locked":
		rim = Color("#8a6a48")
	elif state in ["cooldown", "limit"]:
		rim = Color("#7a6550")
	elif state == "no_ap":
		rim = Color("#9a6a50")
	if hover and state != "locked":
		rim = rim.lerp(GOLD_HI, 0.7)
	if selected:
		rim = GOLD_HI
	_ring(r.grow(-2.5), rad - 1, rim, 3.5)
	# bisel: luz arriba
	var top := rrect(r.grow(-5), rad - 4)
	var hl := PackedVector2Array()
	for i in top.size():
		if top[i].y < size.y * 0.3:
			hl.append(top[i])
	if hl.size() > 1:
		draw_polyline(hl, Color(1, 1, 1, 0.18), 2.0, true)

## Capa superior (encima del icono): tecla, coste, recarga
func draw_overlay(ci: CanvasItem) -> void:
	var r := Rect2(Vector2.ZERO, size)
	var font := get_theme_default_font()
	# recarga: sector oscuro + número
	if state == "cooldown":
		var c := r.get_center()
		var frac := float(cd_left) / float(cd_max)
		var pts := PackedVector2Array([c])
		var steps := 32
		for i in steps + 1:
			var a := -PI * 0.5 + TAU * frac * i / steps
			pts.append(c + Vector2(cos(a), sin(a)) * size.x)
		var clip := rrect(r.grow(-6), 10)
		var inter := Geometry2D.intersect_polygons(pts, clip)
		for poly in inter:
			ci.draw_colored_polygon(poly, Color(0.05, 0.03, 0.03, 0.6))
		_text(ci, font, str(cd_left), c + Vector2(0, 11 * size.x / 74.0), int(30 * size.x / 74.0), Color.WHITE)
	elif state == "limit":
		ci.draw_colored_polygon(rrect(r.grow(-6), 10), Color(0.05, 0.03, 0.03, 0.45))
		var c2 := r.get_center()
		ci.draw_line(c2 + Vector2(-12, 0), c2 + Vector2(-3, 9), INK, 9.0)
		ci.draw_line(c2 + Vector2(-3, 9), c2 + Vector2(13, -9), INK, 9.0)
		ci.draw_line(c2 + Vector2(-12, 0), c2 + Vector2(-3, 9), Color("#cfe9a0"), 5.0)
		ci.draw_line(c2 + Vector2(-3, 9), c2 + Vector2(13, -9), Color("#cfe9a0"), 5.0)
	# tecla (arriba a la izquierda)
	var k := minf(1.0, size.x / 56.0)
	var kr := Rect2(Vector2(-5, -6) * k, Vector2(20, 20) * k)
	ci.draw_colored_polygon(rrect(kr, 5 * k), INK)
	ci.draw_colored_polygon(rrect(kr.grow(-2), 4 * k), Color("#4a3428"))
	_text(ci, font, key, kr.get_center() + Vector2(0, 5 * k), int(13 * k), Color("#fff3dc"))
	# coste en PA (sol abajo a la derecha)
	var sc := Vector2(size.x - 6 * k, size.y - 6 * k)
	var sun := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0 - PI * 0.5
		sun.append(sc + Vector2(cos(a), sin(a)) * (13.0 if i % 2 == 0 else 10.0) * k)
	var sun_col := Color("#f2b23a") if state != "no_ap" else Color("#e8483f")
	ci.draw_colored_polygon(sun, sun_col)
	var closed := sun.duplicate()
	closed.append(sun[0])
	ci.draw_polyline(closed, INK, 2.5, true)
	_text(ci, font, str(cost), sc + Vector2(0, 5 * k), int(14 * k), Color.WHITE)

func _text(ci: CanvasItem, font: Font, s: String, center: Vector2, fs: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := center - Vector2(w * 0.5, 0)
	ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, fs / 2), INK)
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
