# Retrato animado: el mismo modelo 3D del personaje, encuadrado en la cabeza.
extends PanelContainer

const ModelActor := preload("res://game/model_actor.gd")
const VP := 160

var doll: Node3D
var vp: SubViewport

func setup(cls: String, frame_col: Color, px: int = 56, facing := 1.0) -> void:
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = frame_col.darkened(0.55)
	sb.set_corner_radius_all(px / 2)
	sb.set_border_width_all(3)
	sb.border_color = frame_col
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	add_theme_stylebox_override("panel", sb)
	var inner := px - 4
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.size = Vector2i(VP, VP)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var tr := TextureRect.new()
	tr.texture = vp.get_texture()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(inner, inner)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() { vec4 c = texture(TEXTURE, UV); float d = distance(UV, vec2(0.5)); COLOR = vec4(c.rgb, c.a * (1.0 - smoothstep(0.47, 0.5, d))); }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	tr.material = sm
	add_child(tr)
	vp.own_world_3d = true
	doll = ModelActor.make_stage(vp, cls, "bust", facing)

func set_dead(v: bool) -> void:
	modulate = Color(0.45, 0.42, 0.42, 0.85) if v else Color.WHITE
	doll.set_process(not v)

func set_frame(col: Color, width := 3) -> void:
	var sb: StyleBoxFlat = get_theme_stylebox("panel").duplicate()
	sb.border_color = col
	sb.set_border_width_all(width)
	add_theme_stylebox_override("panel", sb)
