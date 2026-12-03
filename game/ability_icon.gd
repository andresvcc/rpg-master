# Iconos de habilidad dibujados por código (sin texturas).
extends Control

const INK := Color(0.16, 0.10, 0.09)
const IconSvgs := preload("res://game/icon_svgs.gd")
static var _tex_cache := {}

static func svg_texture(id: String, px: int) -> Texture2D:
	var key := "%s@%d" % [id, px]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var tex: Texture2D = null
	if IconSvgs.SVG.has(id):
		var img := Image.new()
		if img.load_svg_from_string(IconSvgs.SVG[id], float(px) / 512.0) == OK:
			tex = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

var ab_id := ""
var disabled := false

const BG := {
	"golpe_escudo": "#4d7f8a", "embestida": "#7a6a4a", "bastion": "#5a7aa0", "garfio": "#6a5a7a",
	"chispa": "#b5462c", "estallido": "#c2601f", "quemadura": "#9c3326", "salto_igneo": "#8a3a5a",
	"flecha": "#3f7f5a", "rafaga": "#3d8a8a", "marca": "#a08a2a", "viento": "#4a8fa0",
	"espina": "#5a7a2a", "brote": "#3f9a5a", "raices": "#6b5a30", "zarzal": "#4a6a2a",
	"barrido": "#5d7f8f", "sacudida": "#7d6648", "rompemuros": "#86613f", "salto_aplastante": "#6e5f45",
	"desafio": "#8a4a3f", "relevo": "#5c6f99", "muro_piedra": "#6f7380", "egida": "#3f6fa3",
	"rayo_oblicuo": "#a3532a", "lengua_fuego": "#bf4a24", "abanico": "#c4572a", "meteoro": "#8f2f2a",
	"muro_llamas": "#b4402c", "nova": "#cc6b1f", "espejismo": "#7a4f99", "avivar": "#a83a3a",
	"tiro_cruzado": "#3f8a6a", "perforante": "#2f7a70", "explosiva": "#a8642a", "lluvia": "#4a7a4a",
	"cegadora": "#a8952f", "retirada": "#4f7f8f", "voltereta": "#4a8a7a", "corriente": "#3f7fa3",
	"pua_oblicua": "#677a2a", "torbellino": "#4f8a3f", "floracion": "#a35a8a", "savia_vital": "#3f8f6f",
	"corteza": "#7a5f3a", "liana": "#4f7a35", "bendicion": "#5f9a4a", "muro_raices": "#5f5030",
	"punalada": "#5a3a4a", "tajo_cruzado": "#6a3a55", "daga_veneno": "#4f7a2a", "cuchillo": "#5a4a6a",
	"abanico_dagas": "#6a4a7a", "nube_toxica": "#5a8a2f", "paso_sombrio": "#3f3a5a", "golpe_gracia": "#7a2a3a",
	"finta": "#4a5a7a", "zancadilla": "#6a5a3a", "acecho": "#4a3a5f", "cortina_humo": "#5f6070",
	"palma": "#a07a3a", "rafaga_punos": "#b0602a", "patada_giratoria": "#9a6a2f", "puno_viento": "#3f8a9a",
	"golpe_sismico": "#7a5a35", "punto_presion": "#8a6a8a", "carga_trueno": "#b59a2a", "mano_firme": "#6a7a8a",
	"salto_grulla": "#4a8aa0", "equilibrio": "#5a7aa0", "mano_sanadora": "#3f9a6a", "meditacion": "#8a5aa0",
	"hachazo": "#8a3a2a", "sed_sangre": "#9a1f2a", "remolino": "#7a4a3a", "partir": "#8a5030",
	"hacha_arrojadiza": "#7a5a3a", "cadena": "#5a5f6a", "quebrar_guardia": "#8a4a2a", "pisoton": "#6a5035",
	"caida_brutal": "#7a3f30", "frenesi": "#b02a2a", "grito_guerra": "#a5502a", "segundo_aliento": "#3f8f5a",
	"esquirla": "#3f7fa8", "lanza_hielo": "#2f6fa0", "congelar": "#4a8fb5", "rayo_helado": "#3a6fb0",
	"ventisca": "#5a8fb0", "estallido_glacial": "#2f5f9a", "anillo_gelido": "#4a7fa5", "prision_hielo": "#3a5f8a",
	"desvanecerse": "#2f2a45", "marca_presa": "#8a2a3a", "golpe_bajo": "#6a3f4a",
	"pared_hielo": "#5f8aa5", "bloque_hielo": "#6a9ab5", "armadura_hielo": "#3f6fa3", "patinar": "#4a9aaf",
	"disparo_preciso": "#4a5a6a", "tiro_rapido": "#5a6a5a", "virote_perforante": "#3f4f6a", "tiro_parabolico": "#5a5a7a",
	"tiro_pierna": "#6a5a3a", "disparo_aturdidor": "#3f6f8f", "ojo_muerto": "#7a6a2a", "apuntar": "#8a3a2a",
	"retroceso": "#4f6f7f", "lluvia_virotes": "#4a4a6a", "tiro_gracia": "#7a2a2a", "paso_atras": "#4a6a6a",
	"tajo_oxidado": "#7a5a3a", "colocar_barril": "#8a5a2a", "chispazo": "#b0702a", "patadon": "#6a5a4a",
	"bomba": "#a0402a", "metralla": "#8a4a30", "parapeto": "#7a6040", "polvorin": "#9a3a2a",
	"estallido_chatarra": "#6a6a6a", "gancho": "#5a5f6a", "coraza_chatarra": "#5f6a7a", "salto_propulsado": "#a5602a",
	"golpe_sagrado": "#a5852a", "martillo_luz": "#9a7a2a", "juicio": "#c09a2a", "consagrar": "#b08a3a",
	"carga_sagrada": "#8a6a2a", "imposicion_manos": "#3f9a6a", "aura_curativa": "#5aa56a", "escudo_fe": "#4a7fb0",
	"purificar": "#3f8fb0", "bendicion_vigor": "#5f9a4a", "intercepcion": "#6a7a9a", "baluarte_luz": "#a59a5a",
	"cuchillo_juglar": "#8a3a4a", "punal": "#7a3a45", "disonancia": "#8a4a8a", "gran_final": "#b0402a",
	"nana": "#3f4a8a", "burla": "#a0603a", "cancion_brio": "#b0902a", "himno_marcha": "#3f8a6a",
	"balada_valor": "#a0502a", "estribillo": "#3f9a7a", "trueque": "#6a4a8a", "juego_pies": "#9a4a5a",
}

func setup(id: String, px := 44) -> void:
	ab_id = id
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _poly(pts: Array, col: Color, outline := true) -> void:
	var pv := PackedVector2Array(pts)
	if outline:
		var closed := pv.duplicate()
		closed.append(pv[0])
		draw_polyline(closed, INK, 3.5, true)
	draw_colored_polygon(pv, col)

func _line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	if col != INK:
		draw_line(a, b, INK, w + 3.0, true)
	draw_line(a, b, col, w, true)

func _arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w: float) -> void:
	if col != INK:
		draw_arc(c, r, a0, a1, n, INK, w + 3.0, true)
	draw_arc(c, r, a0, a1, n, col, w, true)

func _pline(p: PackedVector2Array, col: Color, w: float) -> void:
	draw_polyline(p, INK, w + 3.0, true)
	draw_polyline(p, col, w, true)

func _flame_pts(c: Vector2, sz: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		var sa := sin(a)
		var x := cos(a) * sz * 0.55 * (1.0 - 0.75 * pow(maxf(0.0, -sa), 1.6))
		var y := sa * sz * 0.55 if sa > 0.0 else sa * sz * 1.2
		x += maxf(0.0, -sa) * maxf(0.0, -sa) * sz * 0.18
		pts.append(c + Vector2(x, y))
	return pts

func _flame(c: Vector2, sz: float, col: Color, inner: Color) -> void:
	_poly(_flame_pts(c, sz), col)
	draw_colored_polygon(_flame_pts(c + Vector2(0, sz * 0.2), sz * 0.55), inner)

func _rrect(r: Rect2, rad: float, seg := 5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [r.position + Vector2(r.size.x - rad, rad), r.position + Vector2(r.size.x - rad, r.size.y - rad),
		r.position + Vector2(rad, r.size.y - rad), r.position + Vector2(rad, rad)]
	for ci in 4:
		for i in seg + 1:
			var a := -PI * 0.5 + (ci + float(i) / seg) * PI * 0.5
			pts.append(corners[ci] + Vector2(cos(a), sin(a)) * rad)
	return pts

func _draw() -> void:
	var sz := size
	var c := sz * 0.5
	var s := minf(sz.x, sz.y) * 0.5
	var bg := Color(BG.get(ab_id, "#555555"))
	if disabled:
		bg = bg.darkened(0.5)
	# fondo: losa redondeada con degradado vertical y luz central
	var r := Rect2(Vector2.ZERO, sz)
	var bgp := _rrect(r, s * 0.32)
	var cols := PackedColorArray()
	for p in bgp:
		var k0 := p.y / sz.y
		cols.append(bg.lightened(0.28).lerp(bg.darkened(0.35), k0))
	draw_polygon(bgp, cols)
	for i in 6:
		draw_circle(c + Vector2(0, -s * 0.05), s * (0.85 - i * 0.12), Color(1, 0.95, 0.8, 0.035))
	var gloss := _rrect(Rect2(Vector2(s * 0.12, s * 0.08), Vector2(sz.x - s * 0.24, sz.y * 0.4)), s * 0.25)
	draw_colored_polygon(gloss, Color(1, 1, 1, 0.07))
	var k := s * 0.66
	var light := Color("#fff3dc")
	var tex := svg_texture(ab_id, int(s * 1.5))
	if tex:
		var ts := Vector2(tex.get_width(), tex.get_height())
		var tp := c - ts * 0.5
		draw_texture(tex, tp + Vector2(s * 0.05, s * 0.08), Color(0.08, 0.05, 0.04, 0.6))
		draw_texture(tex, tp, light if not disabled else light.darkened(0.3))
		return
	match ab_id:
		"golpe_escudo":
			var sc := c + Vector2(-k * 0.2, k * 0.05)
			draw_circle(sc, k * 0.8, INK)
			draw_circle(sc, k * 0.68, Color("#7d8a96"))
			draw_circle(sc, k * 0.52, Color("#3fb0a3"))
			draw_arc(sc, k * 0.52, PI * 1.1, PI * 1.6, 8, Color(1, 1, 1, 0.5), 3.0)
			draw_circle(sc, k * 0.2, INK)
			draw_circle(sc, k * 0.14, light)
			for i in 3:
				var a := -0.7 + i * 0.7
				_line(c + Vector2(k * 0.62, 0) + Vector2(cos(a), sin(a)) * k * 0.15, c + Vector2(k * 0.62, 0) + Vector2(cos(a), sin(a)) * k * 0.5, Color("#ffe08a"), 3.5)
		"embestida":
			for i in 3:
				var o := Vector2(-k * 0.7 + i * k * 0.55, 0)
				_pline(PackedVector2Array([c + o + Vector2(-k * 0.2, -k * 0.5), c + o + Vector2(k * 0.25, 0), c + o + Vector2(-k * 0.2, k * 0.5)]), light if i == 2 else Color(light, 0.5 + i * 0.2), 5.0)
		"bastion":
			_poly([c + Vector2(-k * 0.7, -k * 0.7), c + Vector2(k * 0.7, -k * 0.7), c + Vector2(k * 0.6, k * 0.2), c + Vector2(0, k * 0.85), c + Vector2(-k * 0.6, k * 0.2)], Color("#9fb7c9"))
			_line(c + Vector2(0, -k * 0.45), c + Vector2(0, k * 0.45), Color("#5a7aa0"), 4.0)
			_line(c + Vector2(-k * 0.35, -k * 0.05), c + Vector2(k * 0.35, -k * 0.05), Color("#5a7aa0"), 4.0)
		"garfio":
			for i in 4:
				var p := c + Vector2(k * 0.75, -k * 0.75).lerp(Vector2(-k * 0.05, k * 0.05), i / 3.0)
				draw_circle(p, k * 0.14, INK)
				draw_circle(p, k * 0.09, Color("#c9c3b5"))
			_arc(c + Vector2(-k * 0.3, k * 0.3), k * 0.5, PI * 0.05, PI * 1.25, 14, Color("#e0dccf"), 5.0)
			_poly([c + Vector2(-k * 0.82, k * 0.12), c + Vector2(-k * 0.95, -k * 0.25), c + Vector2(-k * 0.62, -k * 0.05)], Color("#e0dccf"))
		"chispa":
			_flame(c + Vector2(0, k * 0.2), k * 0.8, Color("#ffb53b"), Color("#fff2b0"))
		"estallido":
			var pts := []
			for i in 16:
				var a := TAU * i / 16.0
				pts.append(c + Vector2(cos(a), sin(a)) * k * (1.0 if i % 2 == 0 else 0.5))
			_poly(pts, Color("#ffb53b"))
			draw_circle(c, k * 0.3, Color("#fff2b0"))
		"quemadura":
			_flame(c + Vector2(-k * 0.2, k * 0.25), k * 0.75, Color("#ff7a2e"), Color("#ffd27a"))
			for i in 2:
				draw_circle(c + Vector2(k * 0.55, -k * 0.4 + i * k * 0.5), k * 0.15, Color("#ffd27a"))
		"salto_igneo":
			for i in 5:
				var a := PI + PI * i / 4.0
				draw_circle(c + Vector2(cos(a) * k * 0.75, sin(a) * k * 0.6 + k * 0.3), 2.5 + i * 0.6, light)
			_flame(c + Vector2(k * 0.55, k * 0.35), k * 0.45, Color("#ffb53b"), Color("#fff2b0"))
		"flecha":
			var a0 := c + Vector2(-k * 0.8, k * 0.8)
			var a1 := c + Vector2(k * 0.75, -k * 0.75)
			_line(a0, a1, INK, 6.0)
			_line(a0, a1, Color("#e9d8b0"), 3.0)
			_poly([a1 + Vector2(k * 0.1, -k * 0.1), a1 + Vector2(-k * 0.45, -k * 0.05), a1 + Vector2(k * 0.05, k * 0.45)], Color("#c9c3b5"))
			_poly([a0, a0 + Vector2(-k * 0.05, -k * 0.4), a0 + Vector2(k * 0.25, -k * 0.15)], Color("#e9654a"))
			_poly([a0, a0 + Vector2(k * 0.4, k * 0.05), a0 + Vector2(k * 0.15, -k * 0.25)], Color("#e9654a"))
		"rafaga":
			# flecha empujada por ráfagas de viento
			_arc(c + Vector2(-k * 0.15, -k * 0.2), k * 0.45, PI * 0.95, PI * 1.75, 10, light, 3.5)
			_arc(c + Vector2(-k * 0.15, k * 0.2), k * 0.45, PI * 0.25, PI * 1.05, 10, light, 3.5)
			_line(c + Vector2(-k * 0.85, 0), c + Vector2(k * 0.55, 0), Color("#e9d8b0"), 4.0)
			_poly([c + Vector2(k * 0.95, 0), c + Vector2(k * 0.45, -k * 0.32), c + Vector2(k * 0.45, k * 0.32)], Color("#c9c3b5"))
			for i in 3:
				_line(c + Vector2(-k * 0.95, (i - 1) * k * 0.55), c + Vector2(-k * 0.6, (i - 1) * k * 0.55), Color(light, 0.9), 2.5)
		"marca":
			_arc(c, k * 0.75, 0, TAU, 20, light, 4.0)
			_arc(c, k * 0.38, 0, TAU, 14, Color("#ffd23f"), 4.0)
			draw_circle(c, k * 0.12, Color("#e9654a"))
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_line(c + d * k * 0.55, c + d * k * 0.95, light, 3.0)
		"viento":
			_poly([c + Vector2(-k * 0.7, k * 0.7), c + Vector2(k * 0.2, -k * 0.6), c + Vector2(k * 0.7, -k * 0.8), c + Vector2(k * 0.5, -k * 0.2)], Color("#f3ecd8"))
			_line(c + Vector2(-k * 0.7, k * 0.7), c + Vector2(k * 0.55, -k * 0.65), Color("#a7c4c9"), 2.0)
			_arc(c + Vector2(-k * 0.3, k * 0.1), k * 0.6, PI * 0.6, PI * 1.1, 8, light, 3.0)
		"espina":
			for i in 3:
				var bx := -k * 0.6 + i * k * 0.6
				_poly([c + Vector2(bx - k * 0.22, k * 0.7), c + Vector2(bx + k * 0.22, k * 0.7), c + Vector2(bx + k * 0.05, -k * (0.4 + (i % 2) * 0.45))], Color("#9bd45a"))
		"brote":
			_line(c + Vector2(0, k * 0.8), c + Vector2(0, -k * 0.1), INK, 6.0)
			_line(c + Vector2(0, k * 0.8), c + Vector2(0, -k * 0.1), Color("#7ccf4f"), 3.0)
			_poly([c + Vector2(0, -k * 0.1), c + Vector2(-k * 0.75, -k * 0.45), c + Vector2(-k * 0.2, -k * 0.85)], Color("#9be36a"))
			_poly([c + Vector2(0, -k * 0.1), c + Vector2(k * 0.75, -k * 0.45), c + Vector2(k * 0.2, -k * 0.85)], Color("#7ccf4f"))
			draw_circle(c + Vector2(k * 0.55, k * 0.45), k * 0.2, Color("#ff8fb1"))
		"raices":
			for i in 3:
				var x0 := -k * 0.5 + i * k * 0.5
				var pts2 := PackedVector2Array([c + Vector2(x0, -k * 0.8), c + Vector2(x0 + k * 0.2, -k * 0.2), c + Vector2(x0 - k * 0.15, k * 0.3), c + Vector2(x0 + k * 0.1, k * 0.8)])
				draw_polyline(pts2, INK, 7.0)
				draw_polyline(pts2, Color("#b08a52"), 4.0)
		"zarzal":
			draw_circle(c + Vector2(0, k * 0.2), k * 0.62, INK)
			draw_circle(c + Vector2(0, k * 0.2), k * 0.5, Color("#5d9a3a"))
			for i in 6:
				var a := TAU * i / 6.0 - PI * 0.5
				var base := c + Vector2(0, k * 0.2) + Vector2(cos(a), sin(a)) * k * 0.45
				_poly([base + Vector2(cos(a + 1.4), sin(a + 1.4)) * 4.0, base + Vector2(cos(a), sin(a)) * k * 0.4, base + Vector2(cos(a - 1.4), sin(a - 1.4)) * 4.0], Color("#c9e07a"))
			draw_circle(c + Vector2(k * 0.15, 0), k * 0.15, Color("#ff7aa8"))
