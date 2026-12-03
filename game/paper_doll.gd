# Personaje "paper-doll" 2D: todo se dibuja con formas vectoriales y se anima
# por código (seno, IK de dos huesos, muelles y squash & stretch).
# Acabado: contorno fino, sombreado de dos tonos (cel shading) con la luz
# arriba-delante, extremidades afinadas, ropa por capas y pelo con inercia.
# El origen (0,0) es el punto entre los pies; +x es "hacia delante".
extends Node2D

const OUTLINE := Color(0.13, 0.09, 0.12)
const AA := false                     # sin AA: el viewport se dibuja al doble y se suaviza al reducir
const OW := 1.7                      # medio grosor del contorno
const LIGHT := Vector2(0.55, -0.835) # dirección hacia la luz (arriba-delante)

const LOOKS := {
	"roca": {
		"skin": Color("#e2b28c"), "main": Color("#93a7b8"), "accent": Color("#2f9a8f"), "dark": Color("#566a7c"),
		"cloth": Color("#2f9a8f"), "cloth_d": Color("#1c5d58"), "trim": Color("#e3b450"), "leather": Color("#6e4a33"),
		"hair": Color("#4e3627"), "eye": Color("#3b6f93"),
		"thigh": 19, "shin": 19, "torso": 40, "head": 25, "upper": 19, "fore": 18, "w_hip": 38, "w_sh": 52, "limb": 15,
	},
	"ascua": {
		"skin": Color("#f4cba6"), "main": Color("#c73b32"), "accent": Color("#f4b23c"), "dark": Color("#6c1f27"),
		"cloth": Color("#c73b32"), "cloth_d": Color("#6c1f27"), "trim": Color("#f4b23c"), "leather": Color("#3b2a38"),
		"hair": Color("#ff7036"), "eye": Color("#d2522b"),
		"thigh": 18, "shin": 18, "torso": 34, "head": 24, "upper": 17, "fore": 16, "w_hip": 28, "w_sh": 32, "limb": 11,
	},
	"brisa": {
		"skin": Color("#cf9468"), "main": Color("#3f8c63"), "accent": Color("#ecd98d"), "dark": Color("#245840"),
		"cloth": Color("#3f8c63"), "cloth_d": Color("#245840"), "trim": Color("#ecd98d"), "leather": Color("#8f5f37"),
		"hair": Color("#5c3a24"), "eye": Color("#2f7f52"),
		"thigh": 20, "shin": 20, "torso": 34, "head": 23, "upper": 18, "fore": 17, "w_hip": 26, "w_sh": 32, "limb": 10,
	},
	"savia": {
		"skin": Color("#a8744c"), "main": Color("#8b6a3d"), "accent": Color("#7cc84d"), "dark": Color("#4d3a22"),
		"cloth": Color("#8b6a3d"), "cloth_d": Color("#4d3a22"), "trim": Color("#7cc84d"), "leather": Color("#5d4128"),
		"hair": Color("#3a2a1f"), "eye": Color("#5fae3c"),
		"thigh": 18, "shin": 18, "torso": 35, "head": 24, "upper": 17, "fore": 16, "w_hip": 30, "w_sh": 34, "limb": 11,
	},
}

const ANIM_LEN := {"cast": 0.7, "melee": 0.55, "shoot": 0.7, "buff": 0.8, "hit": 0.4}

var cls := "roca"
var look: Dictionary
var base_scale := 1.0
var facing := 1.0          # 1 = derecha, -1 = izquierda (se interpola para girar con estilo)
var facing_target := 1.0
var walking := false
var dead := false
var bust := false
var redraw_hz := 30.0      # el dibujo vectorial se rehace a 30 Hz (estilo animación y más barato)
var _redraw_acc := 0.0          # retrato: oculta el brazo delantero y el arma para despejar la cara

var t := 0.0
var anim := ""
var anim_t := 0.0
var walk_phase := 0.0
var flash := 0.0
var glow := 0.0
var death_t := 0.0

# Muelles (posición, velocidad)
var lean := 0.0
var lean_v := 0.0
var squash := 0.0
var squash_v := 0.0
var hair := 0.0
var hair_v := 0.0
var cloth := 0.0
var cloth_v := 0.0

var blink_timer := 2.0
var blink := 0.0
var time_offset := 0.0

func setup(class_id: String) -> void:
	cls = class_id
	look = LOOKS[cls]
	time_offset = float(class_id.hash() % 100) / 37.0 + randf() * 2.0
	t = time_offset
	_redraw_acc = randf() / redraw_hz   # repartir los redibujados entre fotogramas

func play(name: String) -> void:
	anim = name
	anim_t = 0.0
	if name == "hit":
		flash = 1.0
		lean_v -= 9.0
		squash_v += 6.0
		hair_v += 8.0
		cloth_v += 6.0
	elif name == "buff":
		squash_v += 5.0
		hair_v -= 4.0
	elif name == "melee":
		cloth_v -= 5.0

func impulse_squash(v: float) -> void:
	squash_v += v
	hair_v += v * 0.6

func set_facing(f: float) -> void:
	if f != 0.0 and signf(f) != facing_target:
		facing_target = signf(f)
		squash_v -= 3.0
		hair_v += 5.0
		cloth_v += 4.0

func die() -> void:
	dead = true
	death_t = 0.0

func _process(dt: float) -> void:
	t += dt
	if anim != "":
		anim_t += dt
		if anim_t >= ANIM_LEN.get(anim, 0.5):
			anim = ""
	if walking:
		walk_phase += dt * 11.0
	flash = maxf(0.0, flash - dt * 5.0)
	glow = maxf(0.0, glow - dt * 2.5)
	if dead:
		death_t += dt
	facing = move_toward(facing, facing_target, dt * 9.0)
	var lean_target := 0.08 if walking else 0.0
	lean_v += (lean_target - lean) * 160.0 * dt
	lean_v *= exp(-10.0 * dt)
	lean += lean_v * dt
	squash_v += (0.0 - squash) * 220.0 * dt
	squash_v *= exp(-9.0 * dt)
	squash += squash_v * dt
	# pelo y tela: muelles blandos que se retrasan respecto al cuerpo
	var wind := sin(t * 1.7) * 0.08 + sin(t * 2.9 + 1.0) * 0.04
	hair_v += ((-0.35 if walking else 0.0) + wind - hair) * 60.0 * dt
	hair_v *= exp(-5.0 * dt)
	hair += hair_v * dt
	cloth_v += ((-0.45 if walking else 0.0) + wind * 1.3 - cloth) * 40.0 * dt
	cloth_v *= exp(-4.0 * dt)
	cloth += cloth_v * dt
	blink_timer -= dt
	if blink_timer <= 0.0:
		blink = 0.13
		blink_timer = 2.2 + fmod(t * 7.31, 2.5)
	blink = maxf(0.0, blink - dt)
	var s := clampf(squash, -0.35, 0.35)
	scale = Vector2(facing * (1.0 + s * 0.6), 1.0 - s) * base_scale
	if dead:
		var k := clampf(death_t / 0.6, 0.0, 1.0)
		rotation = -k * k * 1.45 * signf(facing_target)
		modulate.a = 1.0 - clampf((death_t - 0.9) / 0.8, 0.0, 1.0)
	_redraw_acc += dt
	if _redraw_acc >= 1.0 / redraw_hz:
		_redraw_acc = fmod(_redraw_acc, 1.0 / redraw_hz)
		queue_redraw()

# --- color ---------------------------------------------------------------------

func _c(col: Color) -> Color:
	var out := col.lerp(Color(1, 1, 1, col.a), flash * 0.85)
	if dead:
		var g := out.get_luminance()
		out = out.lerp(Color(g, g, g, out.a), clampf(death_t * 2.0, 0.0, 0.8))
	return out

## Tono de sombra: más oscuro y un poco hacia el violeta (sombra "pintada", no gris).
static func _sh(col: Color) -> Color:
	return col.darkened(0.3).lerp(Color(0.24, 0.13, 0.3, col.a), 0.16)

static func _hi(col: Color) -> Color:
	return col.lightened(0.3).lerp(Color(1.0, 0.96, 0.85, col.a), 0.1)

# --- geometría -----------------------------------------------------------------

static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

static func _ik(root: Vector2, target: Vector2, l1: float, l2: float, bend: float) -> Array:
	var d := clampf(root.distance_to(target), absf(l1 - l2) + 0.5, l1 + l2 - 0.5)
	var dir := (target - root).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var a := acos(cos_a)
	var joint := root + dir.rotated(a * bend) * l1
	return [joint, root + dir * d]

static func _ellipse(center: Vector2, rx: float, ry: float, rot: float = 0.0, n: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts

## Cápsula afinada de a (radio ra) a b (radio rb).
static func _caps(a: Vector2, b: Vector2, ra: float, rb: float, n: int = 7) -> PackedVector2Array:
	var d := b - a
	if d.length() < 0.01:
		d = Vector2(0, 0.01)
	var ang := d.angle()
	var pts := PackedVector2Array()
	for i in n + 1:
		var th := ang + PI * 0.5 + PI * i / n
		pts.append(a + Vector2(cos(th), sin(th)) * ra)
	for i in n + 1:
		var th := ang - PI * 0.5 + PI * i / n
		pts.append(b + Vector2(cos(th), sin(th)) * rb)
	return pts

static func _xf(pts: PackedVector2Array, origin: Vector2, rot: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		out[i] = origin + pts[i].rotated(rot)
	return out

static func _shift(pts: PackedVector2Array, off: Vector2) -> PackedVector2Array:
	var out := pts.duplicate()
	for i in out.size():
		out[i] += off
	return out

## Curva cuadrática muestreada (para capas, bufandas, mechones).
static func _quad(a: Vector2, ctrl: Vector2, b: Vector2, n: int = 6) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var k := float(i) / n
		pts.append(a.lerp(ctrl, k).lerp(ctrl.lerp(b, k), k))
	return pts

# --- primitivas de dibujo --------------------------------------------------------

func _outline(pts: PackedVector2Array, w: float = OW) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, _c(OUTLINE), w * 2.0, AA)

func _fill(pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3:
		draw_colored_polygon(pts, _c(col))

## Forma con contorno y sombreado de dos tonos. sd = ancho de la sombra.
## hi > 0 añade un brillo de borde del lado de la luz.
func _shape(pts: PackedVector2Array, col: Color, sd: float = 3.0, hi: float = 0.0, outline: bool = true) -> void:
	if pts.size() < 3:
		return
	if outline:
		_outline(pts)
	_lit(pts, col, sd, hi)

func _lit(pts: PackedVector2Array, col: Color, sd: float, hi: float = 0.0) -> void:
	if sd <= 0.0:
		_fill(pts, col)
		return
	_fill(pts, _sh(col))
	for poly in Geometry2D.offset_polygon(pts, -sd * 0.55):
		_fill(_shift(poly, LIGHT * sd * 0.5), col)
	if hi > 0.0:
		for poly in Geometry2D.clip_polygons(pts, _shift(pts, -LIGHT * hi)):
			if Geometry2D.is_polygon_clockwise(poly):
				continue
			_fill(poly, _hi(col))

## Extremidad de dos segmentos con un solo contorno continuo.
func _limb2(a: Vector2, j: Vector2, b: Vector2, ra: float, rj: float, rb: float, c1: Color, c2: Color) -> void:
	_outline(_caps(a, j, ra, rj))
	_outline(_caps(j, b, rj * 0.96, rb))
	_lit_caps(a, j, ra, rj, c1, ra * 0.55)
	_lit_caps(j, b, rj * 0.96, rb, c2, rj * 0.5)

## Sombreado analítico de una cápsula (sin recortes de polígonos: mucho más barato).
func _lit_caps(a: Vector2, b: Vector2, ra: float, rb: float, col: Color, sd: float) -> void:
	_fill(_caps(a, b, ra, rb, 6), _sh(col))
	var d := minf(sd * 0.55, minf(ra, rb) * 0.45)
	var off := LIGHT * d * 0.9
	_fill(_caps(a + off, b + off, ra - d, rb - d, 6), col)

func _ball(c: Vector2, r: float, col: Color, sd: float = -1.0, hi: float = 0.0) -> void:
	var d := minf(r * 0.3 if sd < 0.0 else sd, r * 0.45) * 0.55
	draw_circle(c, r + OW, _c(OUTLINE))
	draw_circle(c, r, _c(_sh(col)))
	draw_circle(c + LIGHT * d * 0.9, r - d, _c(col))
	if hi > 0.0:
		draw_circle(c + LIGHT * (r - d) * 0.45, r * 0.28, _c(_hi(col)))

func _hand(p: Vector2, dir: Vector2, col: Color, r: float = 4.6) -> void:
	var d := dir.normalized() if dir.length() > 0.01 else Vector2.DOWN
	var pts := _ellipse(p + d * 1.0, r * 1.05, r * 0.92, d.angle(), 12)
	_shape(pts, col, 1.6)
	# pulgar
	var th := p + d.rotated(-1.1) * r * 0.85
	_shape(_ellipse(th, r * 0.45, r * 0.32, d.angle() - 0.9, 8), col, 0.0)

func _stroke(pts: PackedVector2Array, col: Color, w: float) -> void:
	draw_polyline(pts, _c(OUTLINE), w + OW * 2.0, AA)
	draw_polyline(pts, _c(col), w, AA)

# --- pose y dibujo -------------------------------------------------------------

func _draw() -> void:
	if look.is_empty():
		return
	var L := look
	var a := anim_t
	var breathe := sin(t * 2.4)
	var leg_len: float = L.thigh + L.shin
	var stride := 0.0
	var bob := breathe * 1.0
	if walking:
		bob = -absf(sin(walk_phase)) * 4.5
		stride = 1.0

	var anim_lean := 0.0
	var crouch := 0.0
	match anim:
		"melee":
			anim_lean = -0.25 * _ss(0.0, 0.18, a) + 0.55 * _ss(0.18, 0.28, a) - 0.3 * _ss(0.3, 0.55, a)
			crouch = 6.0 * _ss(0.0, 0.18, a) - 6.0 * _ss(0.28, 0.5, a)
		"cast":
			anim_lean = 0.12 * _ss(0.1, 0.3, a) - 0.12 * _ss(0.45, 0.7, a)
		"shoot":
			anim_lean = -0.08 * _ss(0.0, 0.3, a) + 0.08 * _ss(0.35, 0.6, a)
		"buff":
			crouch = 8.0 * _ss(0.0, 0.2, a) - 8.0 * _ss(0.2, 0.4, a)
		"hit":
			anim_lean = -0.18 * _ss(0.0, 0.08, a) * (1.0 - _ss(0.15, 0.4, a))
	var body_lean := lean + anim_lean

	var hip := Vector2(0, -leg_len + 2.0 + bob + crouch)
	var hip_b := hip + Vector2(-L.w_hip * 0.2, 0)
	var hip_f := hip + Vector2(L.w_hip * 0.2, 0)
	var foot_b := Vector2(-7, 0)
	var foot_f := Vector2(8, 0)
	if stride > 0.0:
		foot_b = Vector2(-sin(walk_phase) * 9.0, -maxf(0.0, cos(walk_phase)) * 7.0)
		foot_f = Vector2(sin(walk_phase) * 9.0, -maxf(0.0, -cos(walk_phase)) * 7.0)
	var leg_b := _ik(hip_b, foot_b, L.thigh, L.shin, -1.0)
	var leg_f := _ik(hip_f, foot_f, L.thigh, L.shin, -1.0)

	var up := Vector2(0, -1).rotated(body_lean)
	var neck: Vector2 = hip + up * L.torso
	var sh_b: Vector2 = neck + Vector2(-L.w_sh * 0.24, 7).rotated(body_lean)
	var sh_f: Vector2 = neck + Vector2(L.w_sh * 0.22, 7).rotated(body_lean)
	var head_tilt := body_lean * 0.5 + sin(t * 1.1) * 0.025
	if anim == "hit":
		head_tilt -= 0.25 * (1.0 - _ss(0.1, 0.4, a))
	var head_c: Vector2 = neck + up * (L.head * 0.82 + 2.0) + Vector2(2, breathe * 0.6)

	var arm_len: float = L.upper + L.fore
	var rest_b: Vector2 = sh_b + Vector2(-5 + sin(t * 1.3) * 1.5, arm_len * 0.93)
	var rest_f: Vector2 = sh_f + Vector2(5 + sin(t * 1.3 + 1.0) * 1.5, arm_len * 0.93)
	if walking:
		rest_b += Vector2(sin(walk_phase) * 9.0, -3)
		rest_f += Vector2(-sin(walk_phase) * 9.0, -3)
	var hand_b: Vector2 = rest_b
	var hand_f: Vector2 = rest_f
	match cls:
		"roca":
			hand_f = sh_f + Vector2(15, arm_len * 0.6)
		"savia":
			hand_f = sh_f + Vector2(19, arm_len * 0.62)
		"brisa":
			hand_f = sh_f + Vector2(21, arm_len * 0.7)
		"ascua":
			hand_f = sh_f + Vector2(15, arm_len * 0.74)
	match anim:
		"cast":
			var k := _ss(0.0, 0.25, a) * (1.0 - _ss(0.5, 0.7, a))
			hand_f = hand_f.lerp(sh_f + Vector2(arm_len * 0.95, -arm_len * 0.35), k)
			hand_b = hand_b.lerp(sh_b + Vector2(arm_len * 0.3, -arm_len * 0.15), k * 0.6)
			if a > 0.22 and a < 0.3:
				glow = 1.0
		"melee":
			var wind := _ss(0.0, 0.18, a) * (1.0 - _ss(0.18, 0.26, a))
			var strike := _ss(0.18, 0.26, a) * (1.0 - _ss(0.32, 0.55, a))
			hand_f = hand_f.lerp(sh_f + Vector2(-arm_len * 0.4, -arm_len * 0.7), wind)
			hand_f = hand_f.lerp(sh_f + Vector2(arm_len * 0.98, arm_len * 0.15), strike)
		"shoot":
			var aim := _ss(0.0, 0.2, a) * (1.0 - _ss(0.5, 0.7, a))
			var pull := _ss(0.1, 0.33, a) * (1.0 - _ss(0.33, 0.38, a))
			hand_f = hand_f.lerp(sh_f + Vector2(arm_len * 0.97, -3), aim)
			hand_b = hand_b.lerp(sh_f + Vector2(arm_len * (0.75 - 0.6 * pull), -3), aim)
		"buff":
			var k2 := _ss(0.0, 0.25, a) * (1.0 - _ss(0.55, 0.8, a))
			hand_f = hand_f.lerp(sh_f + Vector2(8, -arm_len * 0.95), k2)
			hand_b = hand_b.lerp(sh_b + Vector2(-8, -arm_len * 0.95), k2)
			if a > 0.2 and a < 0.3:
				glow = 1.0
	var arm_b := _ik(sh_b, hand_b, L.upper, L.fore, 1.0)
	var arm_f := _ik(sh_f, hand_f, L.upper, L.fore, 1.0)

	var lw: float = L.limb * 0.5

	# --- capa trasera: capa/carcaj, pelo largo, pierna y brazo de atrás
	_back_layer(neck, hip, body_lean, head_c)
	_leg(hip_b, leg_b[0], leg_b[1], lw, true)
	_arm(sh_b, arm_b[0], arm_b[1], lw, true)
	_hand_back_item(arm_b[1], arm_b[0])

	# --- pierna delantera, torso y cabeza
	_leg(hip_f, leg_f[0], leg_f[1], lw, false)
	_torso(hip, neck, body_lean)
	_head(head_c, head_tilt)

	# --- capa delantera
	if bust:
		_shoulder(sh_f, body_lean)
		return
	_arm(sh_f, arm_f[0], arm_f[1], lw, false)
	_shoulder(sh_f, body_lean)
	_hand_front_item(arm_f[1], sh_f, arm_b[1], arm_f[0])

# --- piernas -------------------------------------------------------------------

func _leg(h: Vector2, k: Vector2, f: Vector2, lw: float, back: bool) -> void:
	var L := look
	var dim := 0.82 if back else 1.0
	var pants: Color = L.cloth_d
	var boot: Color = L.leather
	match cls:
		"roca":
			pants = L.dark
			boot = L.main
		"ascua":
			pants = L.leather
			boot = Color("#2a1d28")
		"brisa":
			pants = Color("#6b5a44")
			boot = L.leather
		"savia":
			pants = L.cloth_d
			boot = Color("#4a3423")
	pants = pants.darkened(1.0 - dim)
	boot = boot.darkened(1.0 - dim)
	var knee_r := lw * 1.0
	# muslo + espinilla (la espinilla ya es la bota alta)
	var ankle := f + Vector2(0, -5)
	_limb2(h, k, ankle, lw * 1.25, knee_r, lw * 0.95, pants, boot)
	# pie / bota
	var toe := f + Vector2(10, 0)
	var heel := f + Vector2(-5, 0)
	var foot := PackedVector2Array([heel + Vector2(-1, -7), ankle + Vector2(4, -3), toe + Vector2(-3, -6),
		toe + Vector2(1, -3), toe + Vector2(1, 0), heel + Vector2(-1, 0)])
	_shape(foot, boot, 2.0)
	draw_line(heel + Vector2(0, -1), toe + Vector2(0, -1), _c(_sh(boot).darkened(0.25)), 2.0)
	# detalles por clase
	match cls:
		"roca":
			# rodillera
			_shape(_ellipse(k + Vector2(1.5, 0), lw * 1.05, lw * 0.95, 0.0, 10), L.main.darkened(1.0 - dim).lightened(0.08), 1.8, 1.2)
		"brisa", "ascua":
			# vuelta de la bota
			var cuff := _caps(ankle.lerp(k, 0.62) + Vector2(-0.5, 0), ankle.lerp(k, 0.48), lw * 1.2, lw * 1.15, 4)
			_shape(cuff, boot.lightened(0.12), 1.2)

# --- brazos --------------------------------------------------------------------

func _arm(s: Vector2, e: Vector2, h: Vector2, lw: float, back: bool) -> void:
	var L := look
	var dim := 0.8 if back else 1.0
	var sleeve: Color = L.cloth
	var fore: Color = L.skin
	match cls:
		"roca":
			sleeve = L.dark
			fore = L.main
		"ascua":
			sleeve = L.cloth
			fore = L.cloth
		"brisa":
			sleeve = L.cloth_d
			fore = L.skin
		"savia":
			sleeve = L.cloth
			fore = L.skin
	sleeve = sleeve.darkened(1.0 - dim)
	fore = fore.darkened(1.0 - dim)
	_limb2(s, e, h, lw * 1.12, lw * 0.92, lw * 0.78, sleeve, fore)
	match cls:
		"ascua":
			# manga acampanada con ribete
			var cuff := PackedVector2Array([e.lerp(h, 0.45) + (h - e).orthogonal().normalized() * lw * 1.1,
				h + (h - e).orthogonal().normalized() * lw * 1.45 + (h - e).normalized() * 1.0,
				h - (h - e).orthogonal().normalized() * lw * 1.45 + (h - e).normalized() * 1.0,
				e.lerp(h, 0.45) - (h - e).orthogonal().normalized() * lw * 1.1])
			_shape(cuff, L.cloth.darkened(1.0 - dim), 1.5)
			draw_line(cuff[1], cuff[2], _c(L.trim.darkened(1.0 - dim)), 2.4)
		"brisa":
			if not back:
				# brazal de cuero
				_shape(_caps(e.lerp(h, 0.3), e.lerp(h, 0.85), lw * 1.05, lw * 0.95, 4), L.leather, 1.4, 1.0)
				draw_line(e.lerp(h, 0.5) + (h - e).orthogonal().normalized() * lw, e.lerp(h, 0.5) - (h - e).orthogonal().normalized() * lw, _c(L.trim), 1.5)
		"roca":
			_shape(_caps(e.lerp(h, 0.25), e.lerp(h, 0.9), lw * 1.05, lw * 1.0, 4), L.main.darkened(1.0 - dim), 1.6, 1.2)
	var glove: Color = L.skin
	if cls == "roca":
		glove = L.leather
	elif cls == "brisa" and not back:
		glove = L.leather
	_hand(h, h - e, glove.darkened(1.0 - dim), lw * 0.95 + 1.5)

func _shoulder(s: Vector2, rot: float) -> void:
	var L := look
	match cls:
		"roca":
			# hombrera de dos placas
			var p1 := _xf(PackedVector2Array([Vector2(-11, -2), Vector2(-4, -9), Vector2(8, -8), Vector2(13, 0), Vector2(10, 6), Vector2(-9, 6)]), s + Vector2(1, 1), rot)
			_shape(p1, L.main, 2.6, 1.8)
			var p2 := _xf(PackedVector2Array([Vector2(-9, 4), Vector2(11, 4), Vector2(10, 10), Vector2(-7, 10)]), s + Vector2(1, 1), rot)
			_shape(p2, L.main.darkened(0.06), 2.0, 1.2)
			draw_circle(s + Vector2(-5, -2).rotated(rot), 1.6, _c(L.trim))
			draw_circle(s + Vector2(6, -3).rotated(rot), 1.6, _c(L.trim))
		"savia":
			# hombrera de hojas
			for i in 3:
				var ang := -0.6 + i * 0.55 + sin(t * 2.0 + i) * 0.05
				var p := s + Vector2(-6 + i * 6, -2 + i * 1.5).rotated(rot)
				_shape(_leaf(p, 9.0, 4.0, ang + PI * 0.55), L.accent.darkened(0.08 * i), 1.4)

# --- torso ---------------------------------------------------------------------

func _torso(hip: Vector2, neck: Vector2, rot: float) -> void:
	var L := look
	var h: float = L.torso
	var wh: float = L.w_hip * 0.5
	var ws: float = L.w_sh * 0.5
	var sway := sin(t * 3.0) * 1.2 + cloth * 6.0
	match cls:
		"roca":
			# cota (falda de malla) bajo el peto
			var skirt := _xf(PackedVector2Array([Vector2(-wh, -6), Vector2(wh, -6), Vector2(wh + 3, 12), Vector2(-wh - 3, 12)]), hip, rot)
			_shape(skirt, L.dark.darkened(0.05), 3.0)
			for i in 4:
				var y := -2.0 + i * 3.6
				draw_line(hip + Vector2(-wh, y).rotated(rot), hip + Vector2(wh + 1, y).rotated(rot), _c(_sh(L.dark).darkened(0.1)), 1.0)
			# tabardo de tela por delante
			var tab := _xf(PackedVector2Array([Vector2(-8, -h + 8), Vector2(10, -h + 8), Vector2(11, 15), Vector2(1 + sway * 0.4, 19), Vector2(-8, 15)]), hip, rot)
			# peto
			var chest := _xf(PackedVector2Array([Vector2(-ws + 4, -h + 2), Vector2(-4, -h - 1), Vector2(ws - 6, -h + 1), Vector2(ws - 1, -h + 10),
				Vector2(wh + 1, -12), Vector2(wh - 2, -3), Vector2(-wh + 2, -3), Vector2(-wh - 1, -12), Vector2(-ws + 1, -h + 10)]), hip, rot)
			_shape(chest, L.main, 4.5, 2.2)
			_shape(tab, L.cloth, 3.0)
			draw_line(tab[0].lerp(tab[4], 0.05), tab[1].lerp(tab[2], 0.05), _c(L.trim), 2.0)
			# emblema: montaña estilizada
			var em := hip + Vector2(1.5, -h * 0.55).rotated(rot)
			_shape(_xf(PackedVector2Array([Vector2(-5, 3), Vector2(0, -5), Vector2(5, 3)]), em, rot), L.trim, 0.0)
			# cinturón con hebilla
			var belt := _xf(PackedVector2Array([Vector2(-wh - 1, -9), Vector2(wh + 2, -9), Vector2(wh + 2, -3), Vector2(-wh - 1, -3)]), hip, rot)
			_shape(belt, L.leather, 1.5)
			_shape(_xf(PackedVector2Array([Vector2(-3, -10), Vector2(4, -10), Vector2(4, -2), Vector2(-3, -2)]), hip + Vector2(3, 0).rotated(rot), rot), L.trim, 1.0, 1.0)
			# gorjal
			_shape(_ellipse(neck + Vector2(0, 3).rotated(rot), 10, 5, rot, 12), L.main.lightened(0.05), 2.0, 1.4)
		"ascua":
			# túnica que cae hasta media pierna, con faldones que ondean
			var hem: float = (L.thigh + L.shin) * 0.62
			var robe := _xf(PackedVector2Array([Vector2(-ws + 2, -h + 3), Vector2(ws - 1, -h + 3), Vector2(wh + 2, -4),
				Vector2(wh + 8 + sway * 0.3, hem - 3), Vector2(wh + 4 + sway * 0.5, hem + 1), Vector2(2 + sway * 0.6, hem - 2),
				Vector2(-wh - 4 + sway, hem + 1), Vector2(-wh - 8 + sway * 1.2, hem - 4), Vector2(-wh - 1, -4)]), hip, rot)
			_shape(robe, L.cloth, 4.0)
			# ribete dorado del bajo
			var hem_line := PackedVector2Array([robe[3].lerp(robe[2], 0.08), robe[4], robe[5], robe[6], robe[7].lerp(robe[8], 0.08)])
			draw_polyline(hem_line, _c(L.trim), 2.4, AA)
			# solapa cruzada
			var lap := _xf(PackedVector2Array([Vector2(-3, -h + 3), Vector2(6, -h + 3), Vector2(wh, -6), Vector2(wh - 5, -6)]), hip, rot)
			_shape(lap, L.cloth_d, 1.5)
			draw_line(lap[1], lap[2], _c(L.trim), 2.0)
			# fajín con colas
			var sash := _xf(PackedVector2Array([Vector2(-wh - 1, -10), Vector2(wh + 1, -10), Vector2(wh + 2, -3), Vector2(-wh - 2, -3)]), hip, rot)
			_shape(sash, L.trim.darkened(0.1), 1.5)
			var knot := hip + Vector2(-wh + 1, -6).rotated(rot)
			var tail := _quad(knot, knot + Vector2(-6, 8), knot + Vector2(-9 + cloth * 18.0, 22), 5)
			_stroke(tail, L.trim.darkened(0.2), 3.5)
			# cuello alto
			var col := _xf(PackedVector2Array([Vector2(-9, 4), Vector2(-7, -5), Vector2(8, -6), Vector2(10, 4)]), neck, rot)
			_shape(col, L.cloth_d, 1.5)
			draw_polyline(PackedVector2Array([col[1], col[2]]), _c(L.trim), 2.0, AA)
		"brisa":
			# jubón de cuero con faldón partido
			var jer := _xf(PackedVector2Array([Vector2(-ws + 2, -h + 3), Vector2(ws - 1, -h + 3), Vector2(wh + 3, -4),
				Vector2(wh + 5, 12), Vector2(3, 9), Vector2(-wh - 4, 12), Vector2(-wh - 2, -4)]), hip, rot)
			_shape(jer, L.leather, 3.5)
			draw_line(jer[3].lerp(jer[4], 0.0), jer[4], _c(_sh(L.leather)), 1.2)
			# costuras
			var seam := _quad(hip + Vector2(1, -h + 6).rotated(rot), hip + Vector2(4, -h * 0.5).rotated(rot), hip + Vector2(3, 8).rotated(rot), 5)
			draw_polyline(seam, _c(_sh(L.leather).darkened(0.1)), 1.0, AA)
			# correa del carcaj en diagonal
			var s1 := hip + Vector2(-ws + 1, -h + 4).rotated(rot)
			var s2 := hip + Vector2(wh + 1, -5).rotated(rot)
			_stroke(PackedVector2Array([s1, s2]), Color("#5b3a22"), 3.0)
			draw_circle(s1.lerp(s2, 0.45), 2.2, _c(L.trim))
			# cinturón
			_shape(_xf(PackedVector2Array([Vector2(-wh - 2, -8), Vector2(wh + 3, -8), Vector2(wh + 3, -3), Vector2(-wh - 2, -3)]), hip, rot), Color("#4a2f1c"), 1.2)
			# capa corta sobre los hombros (manto con capucha caída)
			var mant := _xf(PackedVector2Array([Vector2(-ws - 2, -h + 1), Vector2(-4, -h - 4), Vector2(ws + 1, -h + 1),
				Vector2(ws - 2, -h + 12), Vector2(2, -h + 16), Vector2(-ws + 1, -h + 13)]), hip, rot)
			_shape(mant, L.cloth, 3.0, 1.5)
			draw_polyline(PackedVector2Array([mant[3], mant[4], mant[5]]), _c(L.cloth_d), 1.6, AA)
			# broche
			_ball(hip + Vector2(4, -h + 4).rotated(rot), 2.6, L.trim, 0.8, 1.0)
		"savia":
			# túnica larga con mandil de hojas
			var hem2: float = (L.thigh + L.shin) * 0.7
			var robe2 := _xf(PackedVector2Array([Vector2(-ws + 1, -h + 3), Vector2(ws - 1, -h + 3), Vector2(wh + 3, -4),
				Vector2(wh + 9 + sway * 0.3, hem2), Vector2(-wh - 9 + sway, hem2), Vector2(-wh - 2, -4)]), hip, rot)
			_shape(robe2, L.cloth, 4.0)
			# bajo festoneado (forma de hojas)
			for i in 6:
				var k := (i + 0.5) / 6.0
				var p: Vector2 = robe2[4].lerp(robe2[3], k)
				_shape(_ellipse(p + Vector2(0, 1), 3.8, 3.0, 0, 8), L.cloth_d if i % 2 == 0 else L.cloth.darkened(0.12), 0.0)
			# franja central
			var band := _xf(PackedVector2Array([Vector2(-2, -h + 4), Vector2(6, -h + 4), Vector2(9 + sway * 0.5, hem2 - 1), Vector2(-1 + sway * 0.5, hem2 - 1)]), hip, rot)
			_shape(band, L.accent.darkened(0.35), 1.5)
			for i in 3:
				var bp: Vector2 = band[0].lerp(band[3], 0.3 + i * 0.25) + Vector2(3, 0)
				_shape(_leaf(bp, 4.5, 2.2, -PI * 0.5 + 0.3), L.accent, 0.0)
			# cinturón de cuerda
			var r1 := hip + Vector2(-wh - 1, -6).rotated(rot)
			var r2 := hip + Vector2(wh + 2, -6).rotated(rot)
			_stroke(PackedVector2Array([r1, r2]), Color("#c9a86a"), 2.6)
			var kn := r1.lerp(r2, 0.7)
			_stroke(_quad(kn, kn + Vector2(1, 6), kn + Vector2(-2 + cloth * 10.0, 13), 4), Color("#c9a86a"), 2.0)
			# cuello de hojas
			for i in 4:
				var p2 := neck + Vector2(-8 + i * 5, 3 + absf(i - 1.5) * 1.5).rotated(rot)
				_shape(_leaf(p2, 6.5, 3.0, PI * 0.5 + (i - 1.5) * 0.4), L.accent.darkened(0.05 * i), 1.0)

static func _leaf(p: Vector2, length: float, width: float, ang: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 8
	for i in n + 1:
		var k := float(i) / n
		pts.append(Vector2(k * length, -sin(k * PI) * width))
	for i in range(n - 1, 0, -1):
		var k := float(i) / n
		pts.append(Vector2(k * length, sin(k * PI) * width * 0.8))
	return _xf(pts, p, ang)

# --- cabeza --------------------------------------------------------------------

## Silueta de la cabeza en tres cuartos: cráneo redondo y mentón hacia delante.
func _head_shape(c: Vector2, r: float, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 22
	for i in n:
		var th := TAU * i / n
		var x := cos(th) * r * 0.97
		var y := sin(th) * r
		if y > 0.0:
			var lower := sin(th)
			y *= 1.0 + 0.1 * lower
			x += lower * lower * r * 0.1 * (1.0 if x > -r * 0.2 else 0.3)
			if x > 0.0:
				x *= 1.0 - 0.18 * lower * lower   # la mandíbula se estrecha
		pts.append(c + Vector2(x, y).rotated(rot))
	return pts

func _head(c: Vector2, rot: float) -> void:
	var L := look
	var r: float = L.head
	var skin: Color = L.skin
	var hc: Color = L.hair
	var R := func(v: Vector2) -> Vector2: return c + v.rotated(rot)

	# --- pelo / capucha por detrás
	match cls:
		"ascua":
			_shape(_spiky(c, r * 1.0, PI * 0.65, PI * 1.45, 4, r * 0.55, rot, hair * 0.6, r * 0.35), hc.darkened(0.15), 3.0)
		"brisa":
			# coleta con dos segmentos y muelle
			var base: Vector2 = R.call(Vector2(-r * 0.85, -r * 0.35))
			var tip := base + Vector2(-r * 0.55, r * 0.4).rotated(hair)
			var tip2 := tip + Vector2(-r * 0.25, r * 0.55).rotated(hair * 1.7)
			var tail := PackedVector2Array()
			var tail_b := PackedVector2Array()
			var spine := [base, base.lerp(tip, 0.5), tip, tip.lerp(tip2, 0.5), tip2]
			var widths := [r * 0.26, r * 0.3, r * 0.25, r * 0.16, 0.5]
			for i in spine.size():
				var p: Vector2 = spine[i]
				var nxt: Vector2 = spine[mini(i + 1, spine.size() - 1)]
				var prv: Vector2 = spine[maxi(i - 1, 0)]
				var nrm := (nxt - prv).orthogonal().normalized()
				tail.append(p + nrm * widths[i])
				tail_b.append(p - nrm * widths[i])
			tail_b.reverse()
			tail.append_array(tail_b)
			_shape(tail, hc, 3.0, 1.5)
			_shape(_ellipse(base + Vector2(-1, 1), 3.2, 3.6, 0, 10), L.trim, 1.0)
		"savia":
			var back_hair := PackedVector2Array([R.call(Vector2(-r * 0.2, -r * 0.95)), R.call(Vector2(-r * 1.05, -r * 0.3)),
				R.call(Vector2(-r * 1.15 + hair * 4.0, r * 1.05)), R.call(Vector2(-r * 0.6 + hair * 6.0, r * 1.4)),
				R.call(Vector2(-r * 0.25, r * 0.9)), R.call(Vector2(0, 0))])
			_shape(back_hair, hc, 3.0)
		"roca":
			pass

	# --- cuello
	var neck_pts := _caps(c + Vector2(-r * 0.12, r * 0.55).rotated(rot), c + Vector2(-r * 0.18, r * 1.15).rotated(rot), r * 0.3, r * 0.33, 5)
	_shape(neck_pts, skin.darkened(0.12), 0.0)

	# --- cabeza
	var hs := _head_shape(c, r, rot)
	_outline(hs)
	_fill(hs, _sh(skin))
	for poly in Geometry2D.offset_polygon(hs, -r * 0.1):
		_fill(_shift(poly, Vector2(r * 0.13, -r * 0.06).rotated(rot)), skin)
	# oreja (lado de atrás en tres cuartos)
	var ear: Vector2 = R.call(Vector2(-r * 0.5, r * 0.18))
	_shape(_ellipse(ear, r * 0.14, r * 0.2, rot - 0.2, 10), skin, 1.0)
	draw_arc(ear + Vector2(0.5, 0), r * 0.07, -1.0, 1.2, 6, _c(_sh(skin)), 1.0, AA)
	_face(c, r, rot)

	# --- pelo delantero, cascos y sombreros
	match cls:
		"roca":
			# yelmo redondo con cresta, carrilleras y visera levantada
			var helm := PackedVector2Array()
			for i in 15:
				var ang := PI * 0.92 + PI * 1.16 * i / 14.0
				helm.append(Vector2(cos(ang) * (r + 3.5), sin(ang) * (r + 3.5) * 0.95 - r * 0.12))
			helm.append(Vector2(r * 0.95, -r * 0.05))
			helm.append(Vector2(r * 0.5, -r * 0.28))
			helm.append(Vector2(-r * 0.05, -r * 0.3))
			helm.append(Vector2(-r * 0.35, r * 0.05))
			helm.append(Vector2(-r * 0.7, r * 0.55))
			helm.append(Vector2(-r * 1.0, r * 0.4))
			_shape(_xf(helm, c, rot), L.main, 4.0, 2.4)
			# carrillera
			var cheek := _xf(PackedVector2Array([Vector2(-r * 0.32, -r * 0.05), Vector2(-r * 0.05, -r * 0.05), Vector2(-r * 0.02, r * 0.45), Vector2(-r * 0.3, r * 0.62)]), c, rot)
			_shape(cheek, L.main.darkened(0.08), 2.0, 1.2)
			draw_circle(R.call(Vector2(-r * 0.17, r * 0.12)), 1.6, _c(L.trim))
			# banda de latón
			var band := PackedVector2Array()
			for i in 9:
				var ang := PI * 1.02 + PI * 0.98 * i / 8.0
				band.append(R.call(Vector2(cos(ang) * (r + 3.5), sin(ang) * (r + 3.5) * 0.95 - r * 0.12) * 1.0))
			draw_polyline(band, _c(OUTLINE), 6.5, AA)
			draw_polyline(band, _c(L.trim), 3.2, AA)
			# cresta
			var crest := PackedVector2Array()
			for i in 9:
				var ang := PI * 1.15 + PI * 0.75 * i / 8.0
				crest.append(R.call(Vector2(cos(ang) * (r + 8.0), sin(ang) * (r + 7.0) - r * 0.12)))
			for i in range(8, -1, -1):
				var ang := PI * 1.15 + PI * 0.75 * i / 8.0
				crest.append(R.call(Vector2(cos(ang) * (r + 2.0), sin(ang) * (r + 2.0) - r * 0.12)))
			_shape(crest, L.cloth, 2.0, 1.5)
			# mechón de pelo que asoma
			_shape(_xf(PackedVector2Array([Vector2(r * 0.05, -r * 0.32), Vector2(r * 0.45, -r * 0.3), Vector2(r * 0.25, -r * 0.12)]), c, rot), L.hair, 0.0)
		"ascua":
			# melena de puntas encendidas que cae al frente
			var top := _spiky(c + Vector2(0, -r * 0.08).rotated(rot), r * 1.0, PI * 1.0, PI * 1.9, 4, r * 0.42, rot, hair * 0.5, r * 0.55)
			_shape(top, hc, 3.5, 2.0)
			var bang := _xf(PackedVector2Array([Vector2(-r * 0.15, -r * 0.9), Vector2(r * 0.75, -r * 0.72), Vector2(r * 1.1, -r * 0.2),
				Vector2(r * 0.78, -r * 0.36), Vector2(r * 0.6, -r * 0.18), Vector2(r * 0.42, -r * 0.42), Vector2(r * 0.1, -r * 0.3), Vector2(-r * 0.2, -r * 0.5)]), c, rot)
			_shape(bang, hc, 2.5, 1.5)
			# puntas de ascua
			for i in 3:
				var p: Vector2 = R.call(Vector2(-r * 0.9 + i * r * 0.45, -r * 1.3 + absf(i - 1) * r * 0.2))
				draw_circle(p, 2.0, _c(Color(1.0, 0.85, 0.35, 0.9)))
			# diadema dorada con gema
			var circ := PackedVector2Array()
			for i in 7:
				var ang := PI * 1.05 + PI * 0.75 * i / 6.0
				circ.append(R.call(Vector2(cos(ang) * r * 1.02, sin(ang) * r * 0.55 - r * 0.32)))
			_stroke(circ, L.trim, 2.4)
			_ball(circ[5], 2.6, Color("#ff4a3a"), 0.8, 1.0)
		"brisa":
			var cap := _spiky(c + Vector2(0, -r * 0.1).rotated(rot), r * 1.0, PI * 0.95, PI * 1.9, 5, r * 0.2, rot, hair * 0.3, r * 0.2)
			_shape(cap, hc, 3.0, 1.8)
			var bang := _xf(PackedVector2Array([Vector2(-r * 0.1, -r * 0.95), Vector2(r * 0.8, -r * 0.62), Vector2(r * 1.0, -r * 0.25),
				Vector2(r * 0.7, -r * 0.4), Vector2(r * 0.5, -r * 0.22), Vector2(r * 0.3, -r * 0.48), Vector2(r * 0.0, -r * 0.4)]), c, rot)
			_shape(bang, hc, 2.0, 1.2)
			# cinta con pluma
			var band := PackedVector2Array()
			for i in 7:
				var ang := PI * 1.0 + PI * 0.92 * i / 6.0
				band.append(R.call(Vector2(cos(ang) * r * 1.03, sin(ang) * r * 0.5 - r * 0.42)))
			_stroke(band, L.trim, 2.6)
			var fb: Vector2 = band[0] + Vector2(-1, 0)
			var feather := _leaf(fb, r * 0.95, r * 0.17, -PI * 0.85 + hair * 0.6)
			_shape(feather, Color("#e45a45"), 1.5)
			draw_line(fb, fb + Vector2(r * 0.9, 0).rotated(-PI * 0.85 + hair * 0.6), _c(Color("#fff1d0")), 1.0, AA)
		"savia":
			var top2 := _xf(PackedVector2Array([Vector2(-r * 1.08, r * 0.25), Vector2(-r * 0.95, -r * 0.65), Vector2(-r * 0.2, -r * 1.08),
				Vector2(r * 0.7, -r * 0.85), Vector2(r * 1.02, -r * 0.2), Vector2(r * 0.6, -r * 0.45), Vector2(r * 0.15, -r * 0.4),
				Vector2(-r * 0.25, -r * 0.2), Vector2(-r * 0.55, r * 0.1)]), c, rot)
			_shape(top2, hc, 3.0, 1.5)
			# corona de ramitas con hojas y una flor
			var twig_l: Vector2 = R.call(Vector2(-r * 0.35, -r * 0.9))
			var twig_r: Vector2 = R.call(Vector2(r * 0.35, -r * 0.95))
			_stroke(_quad(twig_l, twig_l + Vector2(-6, -8), twig_l + Vector2(-4, -17), 4), Color("#6b4a2a"), 2.4)
			_stroke(_quad(twig_r, twig_r + Vector2(4, -8), twig_r + Vector2(9, -14), 4), Color("#6b4a2a"), 2.4)
			for i in 5:
				var ang := -PI * 0.5 + (i - 2) * 0.5 + sin(t * 2.0 + i) * 0.08
				var p: Vector2 = R.call(Vector2(cos(-PI * 0.5 + (i - 2) * 0.42) * r * 0.95, sin(-PI * 0.5 + (i - 2) * 0.42) * r * 0.95 - r * 0.02))
				_shape(_leaf(p, 9.0, 3.6, ang), L.accent.darkened(0.06 * (i % 2)), 1.4)
			var fl: Vector2 = R.call(Vector2(r * 0.55, -r * 0.78))
			for i in 5:
				var pa := TAU * i / 5.0 + t * 0.3
				_shape(_ellipse(fl + Vector2(cos(pa), sin(pa)) * 2.6, 2.4, 1.8, pa, 8), Color("#ff8fb1"), 0.0)
			draw_circle(fl, 1.6, _c(Color("#ffe27a")))

## Mechones en punta a lo largo de un arco de la cabeza.
func _spiky(c: Vector2, r: float, a0: float, a1: float, n: int, spike: float, rot: float, sway: float, back_bias: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2 + 1:
		var k := float(i) / (n * 2)
		var ang := lerpf(a0, a1, k)
		var rr := r
		if i % 2 == 1:
			rr += spike * (0.75 + 0.25 * sin(i * 2.3))
		var p := Vector2(cos(ang), sin(ang)) * rr
		if i % 2 == 1:
			# las puntas se peinan hacia atrás y se balancean con el muelle
			p += Vector2(-back_bias * (0.4 + 0.6 * (1.0 - k)), back_bias * 0.25) + Vector2(-sway * 10.0, 0)
		pts.append(c + p.rotated(rot))
	pts.append(c + Vector2(r * 0.2, r * 0.1).rotated(rot))
	pts.append(c + Vector2(-r * 0.3, r * 0.2).rotated(rot))
	return pts

## Cara expresiva en tres cuartos: ojo cercano grande, ojo lejano estrecho,
## iris de dos tonos con brillos, párpado marcado, cejas, nariz y boca.
func _face(c: Vector2, r: float, rot: float) -> void:
	var L := look
	var hurt := anim == "hit" or flash > 0.35
	var focus := anim in ["cast", "melee", "shoot"]
	var happy := anim == "buff"
	var ink := _c(OUTLINE)
	var R := func(v: Vector2) -> Vector2: return c + v.rotated(rot)
	var eye_y := r * 0.14
	var eyes := [[Vector2(r * 0.3, eye_y), 1.0, 1.0], [Vector2(r * 0.79, eye_y - r * 0.01), 0.6, -1.0]]
	var stern := cls == "roca"
	for e in eyes:
		var p: Vector2 = R.call(e[0])
		var k: float = e[1]
		var side: float = e[2]
		var ew := r * 0.2 * k
		var eh := r * 0.27
		if stern:
			eh *= 0.88
		if dead:
			draw_line(p + Vector2(-ew, -ew), p + Vector2(ew, ew), ink, 2.2, AA)
			draw_line(p + Vector2(-ew, ew), p + Vector2(ew, -ew), ink, 2.2, AA)
			continue
		if hurt:
			var s := side
			draw_polyline(PackedVector2Array([p + Vector2(-ew * s, -eh * 0.5), p + Vector2(ew * s, 0), p + Vector2(-ew * s, eh * 0.5)]), ink, 2.2, AA)
		elif blink > 0.0 or happy:
			draw_arc(p + Vector2(0, eh * 0.25), ew * 1.05, PI * 1.12, PI * 1.88, 8, ink, 2.0, AA)
		else:
			# esclerótica con la parte de arriba recta (párpado)
			var sc := PackedVector2Array()
			for i in 13:
				var ang := PI * 1.12 + (TAU - PI * 0.24) * i / 12.0
				var v := Vector2(cos(ang) * ew, sin(ang) * eh)
				if v.y < -eh * 0.62:
					v.y = -eh * 0.62 - (v.y + eh * 0.62) * 0.15
				sc.append(p + v.rotated(rot))
			_fill(sc, Color("#fffaf2"))
			# iris de dos tonos, mirando al frente
			var ic := p + Vector2(ew * 0.22, eh * 0.08).rotated(rot)
			var iris := _ellipse(ic, ew * 0.7, eh * 0.72, rot, 14)
			var clipped := Geometry2D.intersect_polygons(iris, sc)
			var eye_col: Color = L.eye
			for poly in clipped:
				_fill(poly, eye_col.darkened(0.35))
				for q in Geometry2D.intersect_polygons(_ellipse(ic + Vector2(0, eh * 0.15), ew * 0.6, eh * 0.55, rot, 12), poly):
					_fill(q, eye_col)
			draw_circle(ic + Vector2(0, eh * 0.05), ew * 0.32, ink)
			draw_circle(ic + Vector2(-ew * 0.28, -eh * 0.3), maxf(1.1, ew * 0.28), _c(Color(1, 1, 1, 0.95)))
			draw_circle(ic + Vector2(ew * 0.25, eh * 0.3), maxf(0.6, ew * 0.13), _c(Color(1, 1, 1, 0.7)))
			# línea del párpado superior con rabito hacia atrás
			var lid := PackedVector2Array()
			for i in 7:
				var ang := PI * 1.1 + PI * 0.8 * i / 6.0
				lid.append(p + Vector2(cos(ang) * ew * 1.08, maxf(sin(ang) * eh, -eh * 0.68)).rotated(rot))
			if side > 0.0:
				lid.insert(0, p + Vector2(-ew * 1.35, -eh * 0.25).rotated(rot))
			draw_polyline(lid, ink, 2.4 if not stern else 2.8, AA)
			draw_line(p + Vector2(-ew * 0.6, eh * 0.95).rotated(rot), p + Vector2(ew * 0.5, eh * 0.95).rotated(rot), _c(Color(OUTLINE, 0.35)), 1.0, AA)
		# cejas: siempre presentes; se fruncen al concentrarse
		var bw := ew * 1.15
		var by := -eh * 1.05 - (2.0 if happy else 0.0)
		var tilt := 0.0
		if focus or stern:
			tilt = 2.2 * side
		if hurt:
			tilt = -2.0 * side
		var bthick := 2.8 if stern else 2.0
		var b0 := p + Vector2(-bw, by - tilt * 0.5).rotated(rot)
		var b1 := p + Vector2(0, by - 1.2).rotated(rot)
		var b2 := p + Vector2(bw, by + tilt * 0.5).rotated(rot)
		draw_polyline(PackedVector2Array([b0, b1, b2]), _c(L.hair.darkened(0.35)), bthick, AA)
	# nariz: pequeño trazo en el perfil
	var nose: Vector2 = R.call(Vector2(r * 0.88, r * 0.42))
	draw_line(nose, nose + Vector2(-2.0, 0.6).rotated(rot), _c(_sh(L.skin)), 1.4, AA)
	# mejilla
	draw_colored_polygon(_ellipse(R.call(Vector2(r * 0.42, r * 0.5)), r * 0.15, r * 0.09, rot, 10), Color(1.0, 0.42, 0.42, 0.28 * (1.0 - flash)))
	# boca
	var m: Vector2 = R.call(Vector2(r * 0.6, r * 0.7))
	if hurt or dead:
		draw_colored_polygon(_ellipse(m, r * 0.08, r * 0.1, rot, 10), ink)
	elif focus:
		draw_line(m + Vector2(-r * 0.12, 0.5), m + Vector2(r * 0.1, -0.5), ink, 1.8, AA)
	elif happy:
		var mo := PackedVector2Array([m + Vector2(-r * 0.14, -1), m + Vector2(r * 0.12, -1.5), m + Vector2(0, r * 0.12)])
		_fill(mo, Color("#7a2b2b"))
		draw_polyline(PackedVector2Array([mo[0], mo[1], mo[2], mo[0]]), ink, 1.4, AA)
	else:
		draw_arc(m + Vector2(0, -r * 0.08), r * 0.09, PI * 0.25, PI * 0.75, 6, ink, 1.4, AA)
	# barba de tres días para el guardián
	if stern and not dead:
		for i in 7:
			var sp: Vector2 = R.call(Vector2(r * (0.1 + i * 0.1), r * (0.78 - absf(i - 3) * 0.03)))
			draw_circle(sp, 0.7, _c(Color(L.hair, 0.55)))

# --- accesorios ----------------------------------------------------------------

func _back_layer(neck: Vector2, hip: Vector2, rot: float, head_c: Vector2) -> void:
	var L := look
	match cls:
		"roca":
			# capa corta que ondea
			var a := neck + Vector2(-12, 2).rotated(rot)
			var b := neck + Vector2(6, 2).rotated(rot)
			var hem := hip + Vector2(-8 + cloth * 10.0, 14).rotated(rot)
			var cape := PackedVector2Array([a, b])
			cape.append_array(_quad(hip + Vector2(-2, -6).rotated(rot), hem + Vector2(4, 0), hem + Vector2(-16 + cloth * 14.0, -2), 4))
			cape.append(hip + Vector2(-26 + cloth * 18.0, -10).rotated(rot))
			_shape(cape, L.cloth_d, 4.0)
			draw_polyline(PackedVector2Array([cape[cape.size() - 2], cape[cape.size() - 1]]), _c(L.trim.darkened(0.2)), 2.0, AA)
		"brisa":
			# carcaj de cuero con flechas emplumadas
			var a2 := hip + Vector2(-11, -L.torso * 0.15).rotated(rot)
			var b2 := hip + Vector2(-20, -L.torso * 1.05).rotated(rot)
			for i in 3:
				var tip := b2 + Vector2(-3 + i * 3.5, -11 - i * 1.5).rotated(rot - 0.35)
				draw_line(b2 + Vector2(-2 + i * 3, 0), tip, _c(Color("#8a6a45")), 1.6, AA)
				_shape(_leaf(tip, 7.0, 2.4, (tip - b2).angle()), Color("#e45a45") if i != 1 else Color("#f3ecd8"), 0.0)
			var q := _caps(a2, b2, 5.0, 6.5, 5)
			_shape(q, L.leather, 2.5, 1.4)
			draw_line(a2.lerp(b2, 0.82) + Vector2(-6, 0).rotated(rot), a2.lerp(b2, 0.82) + Vector2(6, 0).rotated(rot), _c(L.trim), 2.0, AA)
			# bufanda al viento (sale del cuello hacia atrás)
			var s0 := neck + Vector2(-4, 1).rotated(rot)
			var s1 := s0 + Vector2(-16, 4 + cloth * 8.0)
			var s2 := s1 + Vector2(-14 + cloth * 6.0, 8 + sin(t * 4.0) * 3.0)
			var scarf := PackedVector2Array([s0 + Vector2(0, -3), s1 + Vector2(0, -2), s2 + Vector2(0, -1), s2 + Vector2(-3, 4), s1 + Vector2(0, 3), s0 + Vector2(0, 3)])
			_shape(scarf, L.trim, 2.0)
		"ascua":
			# capucha caída a la espalda
			var hood := _xf(PackedVector2Array([Vector2(-14, -2), Vector2(4, -4), Vector2(2, 8), Vector2(-10 + cloth * 6.0, 14), Vector2(-18 + cloth * 8.0, 8)]), neck + Vector2(0, 4).rotated(rot), rot)
			_shape(hood, L.cloth_d, 3.0)
		"savia":
			# capa de musgo
			var cap2 := PackedVector2Array([neck + Vector2(-10, 2).rotated(rot), neck + Vector2(4, 2).rotated(rot),
				hip + Vector2(-6 + cloth * 6.0, 24).rotated(rot), hip + Vector2(-22 + cloth * 12.0, 20).rotated(rot)])
			_shape(cap2, Color("#3f6b33"), 3.5)

func _hand_back_item(hand: Vector2, elbow: Vector2) -> void:
	pass

func _hand_front_item(hand: Vector2, shoulder: Vector2, other_hand: Vector2, elbow: Vector2) -> void:
	var L := look
	match cls:
		"roca":
			# escudo redondo: borde de latón, esmalte, umbo con remaches
			var c := hand + Vector2(7, 0)
			var rim := _ellipse(c, 23, 25, 0, 26)
			_shape(rim, L.trim.darkened(0.1), 3.0, 1.8)
			var face := _ellipse(c, 19, 21, 0, 24)
			_lit(face, L.cloth, 5.0, 2.0)
			# cuarteles
			draw_line(c + Vector2(0, -21), c + Vector2(0, 21), _c(L.cloth_d), 2.0, AA)
			draw_line(c + Vector2(-19, 0), c + Vector2(19, 0), _c(L.cloth_d), 2.0, AA)
			for i in 8:
				var ang := TAU * i / 8.0 + 0.39
				draw_circle(c + Vector2(cos(ang) * 21.0, sin(ang) * 23.0), 1.3, _c(L.trim.lightened(0.3)))
			_ball(c, 7.0, L.main, 2.2, 1.8)
			draw_circle(c + Vector2(1.5, -2.0), 1.6, _c(Color(1, 1, 1, 0.8)))
			# brillo
			draw_arc(c, 16.0, PI * 1.2, PI * 1.55, 8, _c(Color(1, 1, 1, 0.35)), 2.2, AA)
		"ascua":
			# llama viva sobre la palma
			var c2 := hand + Vector2(5, -11)
			var flick := 1.0 + sin(t * 17.0) * 0.07 + sin(t * 9.0) * 0.06 + glow * 0.7
			draw_circle(c2, 15.0 * flick, Color(1.0, 0.38, 0.1, 0.18))
			draw_circle(c2, 11.0 * flick, Color(1.0, 0.45, 0.12, 0.3))
			var fl := _flame(c2 + Vector2(0, 4), 12.0 * flick)
			_outline(fl, 1.2)
			_fill(fl, Color(1.0, 0.42, 0.12))
			_fill(_flame(c2 + Vector2(0, 5), 8.0 * flick), Color(1.0, 0.72, 0.2))
			_fill(_flame(c2 + Vector2(0, 6), 4.6 * flick), Color(1.0, 0.96, 0.7))
		"brisa":
			# arco recurvo con empuñadura forrada; la cuerda va a la otra mano al tensar
			var top := hand + Vector2(-6, -36)
			var bot := hand + Vector2(-6, 36)
			var limb_top := _quad(hand + Vector2(1, -5), hand + Vector2(12, -24), top, 6)
			var limb_bot := _quad(hand + Vector2(1, 5), hand + Vector2(12, 24), bot, 6)
			var tip_t := top + Vector2(-4, -3)
			var tip_b := bot + Vector2(-4, 3)
			limb_top.append(tip_t)
			limb_bot.append(tip_b)
			for lb in [limb_top, limb_bot]:
				draw_polyline(lb, _c(OUTLINE), 7.0, AA)
				draw_polyline(lb, _c(Color("#8a5a2b")), 3.6, AA)
				draw_polyline(lb, _c(Color("#b07a40")), 1.4, AA)
			var string_mid := other_hand if anim == "shoot" and anim_t < 0.38 else hand + Vector2(-6, 0)
			draw_polyline(PackedVector2Array([tip_t, string_mid, tip_b]), _c(Color("#f3ecd8")), 1.3, AA)
			_shape(_caps(hand + Vector2(1, -6), hand + Vector2(1, 6), 3.0, 3.0, 4), Color("#3a2a1e"), 0.0)
			if anim == "shoot" and anim_t < 0.36:
				draw_line(string_mid, hand + Vector2(20, 0), _c(Color("#f3ecd8")), 2.0, AA)
				_shape(_xf(PackedVector2Array([Vector2(0, -3), Vector2(6, 0), Vector2(0, 3)]), hand + Vector2(20, 0), 0.0), Color("#c9ced6"), 0.0)
			_hand(hand, hand - elbow, L.leather, L.limb * 0.5 * 0.95 + 1.5)
		"savia":
			# bastón retorcido que acuna una semilla luminosa
			var top2 := hand + Vector2(4, -46)
			var bot2 := hand + Vector2(-3, 40)
			var shaft := PackedVector2Array()
			for i in 9:
				var k := float(i) / 8.0
				shaft.append(bot2.lerp(top2, k) + Vector2(sin(k * 9.0) * 1.6, 0))
			draw_polyline(shaft, _c(OUTLINE), 8.0, AA)
			draw_polyline(shaft, _c(Color("#6b4a2a")), 4.6, AA)
			draw_polyline(_shift(shaft, Vector2(1.2, 0)), _c(Color("#8d6a3e")), 1.4, AA)
			# espiral superior
			var sp := PackedVector2Array()
			for i in 14:
				var ang := -PI * 0.5 + i * 0.42
				var rr := 9.0 - i * 0.45
				sp.append(top2 + Vector2(cos(ang) * rr - 2.0, sin(ang) * rr - 6.0))
			draw_polyline(sp, _c(OUTLINE), 7.0, AA)
			draw_polyline(sp, _c(Color("#6b4a2a")), 3.6, AA)
			var seed := top2 + Vector2(-2, -6)
			var pulse := 1.0 + sin(t * 3.0) * 0.1 + glow * 0.6
			draw_circle(seed, 9.0 * pulse, Color(0.55, 1.0, 0.45, 0.2))
			_ball(seed, 4.2 * pulse, Color("#b6ff7a"), 1.2, 1.4)
			for i in 3:
				var ang2 := -1.0 + i * 1.0 + sin(t * 2.5 + i) * 0.12
				_shape(_leaf(top2 + Vector2(2, 6), 10.0, 3.6, ang2 + 0.4), L.accent.darkened(0.06 * i), 1.2)
			_hand(hand, hand - elbow, L.skin, L.limb * 0.5 * 0.95 + 1.5)

func _flame(c: Vector2, sz: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		var sa := sin(a)
		var x := cos(a) * sz * 0.55 * (1.0 - 0.75 * pow(maxf(0.0, -sa), 1.6))
		var y := sa * sz * 0.55 if sa > 0.0 else sa * sz * 1.25
		x += maxf(0.0, -sa) * maxf(0.0, -sa) * sz * (0.18 + sin(t * 11.0) * 0.08)
		pts.append(c + Vector2(x, y))
	return pts
