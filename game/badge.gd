# Insignias dibujadas por código para la barra inferior: vida (corazón),
# PA (sol), PM (gota) y temporizador de turno (anillo).
extends Control

const INK := Color(0.16, 0.10, 0.09)

var shape := "heart"
var value := ""
var col := Color("#e8483f")
var frac := 1.0          # para el temporizador
var font_size := 22
var _label: Label

func setup(s: String, c: Color, px: int, fs := 22) -> void:
	shape = s
	col = c
	font_size = fs
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", fs)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_constant_override("outline_size", 7)
	_label.add_theme_color_override("font_outline_color", INK)
	_label.anchor_right = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_top = 3 if s == "heart" else 0
	add_child(_label)

func set_value(v: String, f := 1.0) -> void:
	value = v
	frac = f
	_label.text = v
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	match shape:
		"heart":
			var pts := PackedVector2Array()
			for i in 40:
				var t := TAU * i / 40.0
				var x := 16.0 * pow(sin(t), 3)
				var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
				pts.append(c + Vector2(x, y + 1.5) * r / 17.0)
			_shape(pts, col)
			draw_circle(c + Vector2(-r * 0.42, -r * 0.38), r * 0.18, Color(1, 1, 1, 0.35))
		"sun":
			var pts2 := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0 - PI * 0.5
				pts2.append(c + Vector2(cos(a), sin(a)) * r * (0.98 if i % 2 == 0 else 0.74))
			_shape(pts2, col)
			draw_circle(c + Vector2(-r * 0.25, -r * 0.3), r * 0.15, Color(1, 1, 1, 0.35))
		"drop":
			var pts3 := PackedVector2Array()
			for i in 24:
				var a := TAU * i / 24.0 - PI * 0.5
				var k := 1.0 - 0.45 * maxf(0.0, -sin(a)) * maxf(0.0, -sin(a)) * 0.9
				var p := Vector2(cos(a) * r * 0.78 * k, sin(a) * r * 0.9 + r * 0.06)
				if i == 0:
					p = Vector2(0, -r * 0.98)
				pts3.append(c + p)
			_shape(pts3, col)
			draw_circle(c + Vector2(-r * 0.25, -r * 0.05), r * 0.14, Color(1, 1, 1, 0.35))
		"timer":
			draw_circle(c, r, INK)
			draw_circle(c, r - 3, Color("#2a1d16"))
			var w := 6.0
			draw_arc(c, r - 7, -PI * 0.5, -PI * 0.5 + TAU * frac, 40, col if frac > 0.25 else Color("#e8483f"), w, true)

func _shape(pts: PackedVector2Array, fill: Color) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_colored_polygon(pts, fill)
	draw_polyline(closed, INK, 4.0, true)
