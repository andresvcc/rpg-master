# Pantalla de selección de personajes y modo de juego.
extends Control

signal start_battle(config: Dictionary)

const Data := preload("res://core/data.gd")
const ModelActor := preload("res://game/model_actor.gd")
const HUD := preload("res://game/hud.gd")
const AbilityIcon := preload("res://game/ability_icon.gd")
const Portrait := preload("res://game/portrait.gd")
const Wardrobe := preload("res://game/wardrobe.gd")
const TEAM_SIZE := 3

var mode := "ai"   # ai | hotseat | demo
var picking_team := 0
var picks: Array = [[], []]
var cards := {}
var status_label: Label
var go_btn: Button
var mode_buttons := {}

func _ready() -> void:
	HUD.anchor(self, 0, 0, 1, 1, 0, 0, 0, 0)
	theme = HUD.make_theme()
	var bg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color("#f6c98b"))
	g.set_color(1, Color("#7a4a6e"))
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0)
	gt.fill_to = Vector2(0.5, 1)
	bg.texture = gt
	HUD.anchor(bg, 0, 0, 1, 1, 0, 0, 0, 0)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(bg)

	# Viñeta suave para dar profundidad al fondo
	var vig := ColorRect.new()
	HUD.anchor(vig, 0, 0, 1, 1, 0, 0, 0, 0)
	var vs := Shader.new()
	vs.code = "shader_type canvas_item;\nvoid fragment(){ vec2 d = UV - 0.5; COLOR = vec4(0.2, 0.08, 0.12, smoothstep(0.35, 0.85, length(d * vec2(1.2, 1.0))) * 0.55); }"
	var vm := ShaderMaterial.new()
	vm.shader = vs
	vig.material = vm
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)

	var v := VBoxContainer.new()
	HUD.anchor(v, 0, 0, 1, 1, 0, 18, 0, -16)
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(v)

	var title := Label.new()
	title.text = "TÁCTICA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color("#fff1c9"))
	title.add_theme_color_override("font_outline_color", Color("#6b3a22"))
	title.add_theme_constant_override("outline_size", 14)
	v.add_child(title)
	var sub := Label.new()
	sub.text = "Elige modo y 3 de los %d personajes · pasa el ratón por uno para ver su ficha" % Data.CLASSES.size()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color("#4a2a1c"))
	v.add_child(sub)

	var modes := HBoxContainer.new()
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	modes.add_theme_constant_override("separation", 8)
	v.add_child(modes)
	for m in [["ai", "Contra la IA"], ["hotseat", "Dos jugadores"], ["demo", "IA contra IA"]]:
		var b := Button.new()
		b.text = m[1]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(170, 38)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_set_mode.bind(m[0]))
		modes.add_child(b)
		mode_buttons[m[0]] = b

	# Centro: rejilla de personajes + ficha del personaje enfocado
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	var tiles := GridContainer.new()
	tiles.columns = 6
	tiles.add_theme_constant_override("h_separation", 10)
	tiles.add_theme_constant_override("v_separation", 10)
	row.add_child(tiles)
	for cls in Data.CLASSES:
		var card := _make_tile(cls)
		tiles.add_child(card)
		cards[cls] = card
	row.add_child(_make_detail())

	# Barra inferior: equipo elegido + botón (siempre visible)
	var bottom_panel := PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", HUD.panel_style(Color("#2e2019e6"), 14, Color("#c9965a")))
	bottom_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(bottom_panel)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 14)
	bottom_panel.add_child(bottom)
	team_box = HBoxContainer.new()
	team_box.add_theme_constant_override("separation", 8)
	bottom.add_child(team_box)
	status_label = Label.new()
	status_label.add_theme_color_override("font_color", Color("#f3e3c8"))
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.custom_minimum_size = Vector2(380, 0)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(status_label)
	go_btn = Button.new()
	go_btn.text = "¡Combatir!"
	go_btn.custom_minimum_size = Vector2(170, 48)
	go_btn.add_theme_font_size_override("font_size", 20)
	go_btn.pressed.connect(_on_go)
	bottom.add_child(go_btn)
	_set_mode("ai")

var team_box: HBoxContainer

const STAT_MAX := {"hp": 140, "ap": 11, "mp": 7, "init": 18}
const STAT_INFO := [["hp", "Vida", "#e8483f"], ["ap", "PA", "#f2b23a"], ["mp", "PM", "#3fb6d9"], ["init", "Iniciativa", "#b48ae0"]]

func _make_tile(cls: String) -> PanelContainer:
	var def: Dictionary = Data.CLASSES[cls]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(150, 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_focus(cls)
			_toggle(cls))
	card.mouse_entered.connect(_focus.bind(cls))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, 150)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	# se renderiza a 2,5x y se muestra reducido: nítido también en pantallas HiDPI
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.size = Vector2i(315, 375)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	top.add_child(vp)
	var tex := TextureRect.new()
	tex.texture = vp.get_texture()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.size = Vector2(126, 150)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(tex)
	var doll = ModelActor.make_stage(vp, cls, "full")
	card.set_meta("doll", doll)
	card.set_meta("vp", vp)
	var badge := Label.new()
	badge.position = Vector2(96, -2)
	badge.custom_minimum_size = Vector2(32, 32)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 22)
	badge.add_theme_constant_override("outline_size", 8)
	badge.add_theme_color_override("font_outline_color", Color("#2a1810"))
	top.add_child(badge)
	card.set_meta("badge", badge)
	var name_l := Label.new()
	name_l.text = def.name
	name_l.add_theme_font_size_override("font_size", 19)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var role := Label.new()
	role.text = def.role
	role.add_theme_font_size_override("font_size", 13)
	role.add_theme_color_override("font_color", Color("#e8c29a"))
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(role)
	return card

# --- ficha de detalle ---------------------------------------------------------
var focused := ""
var d_name: Label
var d_role: Label
var d_desc: Label
var d_bars := {}
var d_nums := {}
var d_icons: GridContainer
var d_info: RichTextLabel

func _make_detail() -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := HUD.panel_style(Color("#2e2019ee"), 16, Color("#c9965a"))
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(420, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	d_name = Label.new()
	d_name.add_theme_font_size_override("font_size", 28)
	head.add_child(d_name)
	d_role = Label.new()
	d_role.add_theme_font_size_override("font_size", 16)
	d_role.add_theme_color_override("font_color", Color("#e8c29a"))
	d_role.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(d_role)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var wb := Button.new()
	wb.text = "Vestuario"
	wb.tooltip_text = "Cambiar cuerpo, pelo, ropa, armas y colores"
	wb.custom_minimum_size = Vector2(110, 34)
	wb.add_theme_font_size_override("font_size", 15)
	wb.pressed.connect(func(): _open_wardrobe(focused))
	head.add_child(wb)
	d_desc = Label.new()
	d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_desc.custom_minimum_size = Vector2(388, 40)
	d_desc.add_theme_font_size_override("font_size", 14)
	d_desc.add_theme_color_override("font_color", Color("#f3e3c8"))
	v.add_child(d_desc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 3)
	v.add_child(grid)
	for st in STAT_INFO:
		var l := Label.new()
		l.text = st[1]
		l.custom_minimum_size = Vector2(80, 0)
		l.add_theme_font_size_override("font_size", 13)
		grid.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = STAT_MAX[st[0]]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(250, 10)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("#1e1410")
		bg.set_corner_radius_all(5)
		var fg := StyleBoxFlat.new()
		fg.bg_color = Color(st[2])
		fg.set_corner_radius_all(5)
		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fg)
		grid.add_child(bar)
		d_bars[st[0]] = bar
		var n := Label.new()
		n.add_theme_font_size_override("font_size", 13)
		n.add_theme_color_override("font_color", Color(st[2]).lightened(0.3))
		grid.add_child(n)
		d_nums[st[0]] = n
	var sep := Label.new()
	sep.text = "Habilidades (pasa el ratón por encima)"
	sep.add_theme_font_size_override("font_size", 12)
	sep.add_theme_color_override("font_color", Color("#bfa58a"))
	v.add_child(sep)
	d_icons = GridContainer.new()
	d_icons.columns = 6
	d_icons.add_theme_constant_override("h_separation", 6)
	d_icons.add_theme_constant_override("v_separation", 6)
	d_icons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(d_icons)
	d_info = RichTextLabel.new()
	d_info.bbcode_enabled = true
	d_info.scroll_active = false
	d_info.custom_minimum_size = Vector2(388, 58)
	d_info.add_theme_font_size_override("normal_font_size", 13)
	d_info.add_theme_font_size_override("bold_font_size", 14)
	v.add_child(d_info)
	_focus(Data.CLASSES.keys()[0])
	return panel

func _focus(cls: String) -> void:
	if cls == focused or d_name == null:
		return
	focused = cls
	var def: Dictionary = Data.CLASSES[cls]
	d_name.text = def.name
	d_role.text = def.role
	d_desc.text = def.desc
	for k in d_bars:
		d_bars[k].value = def[k]
		d_nums[k].text = str(def[k])
	for c in d_icons.get_children():
		c.queue_free()
	d_info.text = "[color=#bfa58a]%d habilidades. Cada una indica su coste en PA.[/color]" % def.abilities.size()
	for ab_id in def.abilities:
		var ab: Dictionary = Data.ABILITIES[ab_id]
		var holder := PanelContainer.new()
		var hs := HUD.panel_style(Color("#20150f"), 8, Color("#6b4a32"))
		hs.content_margin_left = 2
		hs.content_margin_right = 2
		hs.content_margin_top = 2
		hs.content_margin_bottom = 2
		holder.add_theme_stylebox_override("panel", hs)
		holder.mouse_filter = Control.MOUSE_FILTER_PASS
		var ic = AbilityIcon.new()
		ic.setup(ab_id, 50)
		holder.add_child(ic)
		holder.mouse_entered.connect(func():
			hs.border_color = Color("#ffd04a")
			d_info.text = "[b][color=#ffe08a]%s[/color][/b]  [color=#f2b23a]%d PA[/color]\n[color=#f3e3c8]%s[/color]" % [ab.name, ab.ap, ab.desc])
		holder.mouse_exited.connect(func():
			hs.border_color = Color("#6b4a32"))
		d_icons.add_child(holder)
	_refresh_tiles()

func _set_mode(m: String) -> void:
	mode = m
	picking_team = 0
	picks = [[], []]
	for k in mode_buttons:
		mode_buttons[k].button_pressed = k == m
	_refresh()

func _toggle(cls: String) -> void:
	var p: Array = picks[picking_team]
	if cls in p:
		p.erase(cls)
	elif p.size() < TEAM_SIZE:
		p.append(cls)
		cards[cls].get_meta("doll").play("buff")
	_refresh()

func _refresh_tiles() -> void:
	var p: Array = picks[picking_team]
	var col: Color = HUD.TEAM_COLORS[picking_team]
	for cls in cards:
		var card: PanelContainer = cards[cls]
		var sel: bool = cls in p
		var foc: bool = cls == focused
		var border := col if sel else (Color("#ffe08a") if foc else Color("#c9965a"))
		var sb := HUD.panel_style(Color("#4a3428f5") if sel or foc else Color("#3a2a22e6"), 14, border)
		sb.set_border_width_all(4 if sel else (3 if foc else 2))
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 6
		sb.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", sb)
		var badge: Label = card.get_meta("badge")
		badge.text = str(p.find(cls) + 1) if sel else ""
		badge.add_theme_color_override("font_color", col.lightened(0.5))

func _refresh() -> void:
	var p: Array = picks[picking_team]
	var col: Color = HUD.TEAM_COLORS[picking_team]
	_refresh_tiles()
	for c in team_box.get_children():
		c.queue_free()
	for i in TEAM_SIZE:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(52, 52)
		slot.add_theme_stylebox_override("panel", HUD.panel_style(Color("#1e1410"), 26, col if i < p.size() else Color("#5a4030")))
		if i < p.size():
			var pt = Portrait.new()
			pt.setup(p[i], col, 46)
			slot.add_child(pt)
		team_box.add_child(slot)
	var who := ""
	if mode == "hotseat":
		who = "Jugador %d — " % (picking_team + 1)
	elif mode == "demo":
		who = "Equipo azul (IA) — "
	var names := p.map(func(c): return Data.CLASSES[c].name)
	status_label.text = "%sElegidos %d de %d: %s" % [who, p.size(), TEAM_SIZE, ", ".join(names) if not names.is_empty() else "haz clic en los personajes"]
	go_btn.disabled = p.size() != TEAM_SIZE
	go_btn.text = "Siguiente" if mode == "hotseat" and picking_team == 0 else "¡Combatir!"

func _random_team(seed_value: int) -> Array:
	var ids: Array = Data.CLASSES.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	return ids.slice(0, TEAM_SIZE)

func _on_go() -> void:
	if mode == "hotseat" and picking_team == 0:
		picking_team = 1
		_refresh()
		return
	var seed_value := int(Time.get_unix_time_from_system()) & 0x7FFFFFFF
	var teams: Array = [picks[0].duplicate(), picks[1].duplicate()]
	var controllers := ["human", "ai"]
	match mode:
		"ai":
			teams[1] = _random_team(seed_value)
		"hotseat":
			controllers = ["human", "human"]
		"demo":
			teams[1] = _random_team(seed_value)
			controllers = ["ai", "ai"]
	start_battle.emit({"teams": teams, "controllers": controllers, "seed": seed_value})

## Usado por el modo de capturas automáticas
func auto_pick(team: Array) -> void:
	_set_mode("demo")
	for c in team:
		_toggle(c)


# --- vestuario ------------------------------------------------------------------
var w_layer: Control
var w_cls := ""
var w_vp: SubViewport
var w_actor: Node3D
var w_values := {}
var w_title: Label
var w_yaw := 0.0
var w_drag := false

func _open_wardrobe(cls: String) -> void:
	if w_layer != null:
		w_layer.queue_free()
	w_cls = cls
	w_layer = Control.new()
	HUD.anchor(w_layer, 0, 0, 1, 1, 0, 0, 0, 0)
	add_child(w_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.04, 0.05, 0.72)
	HUD.anchor(dim, 0, 0, 1, 1, 0, 0, 0, 0)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	w_layer.add_child(dim)
	var center := CenterContainer.new()
	HUD.anchor(center, 0, 0, 1, 1, 0, 0, 0, 0)
	w_layer.add_child(center)
	var panel := PanelContainer.new()
	var sb := HUD.panel_style(Color("#2e2019f5"), 18, Color("#c9965a"))
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	w_title = Label.new()
	w_title.add_theme_font_size_override("font_size", 26)
	col.add_child(w_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	# vista previa grande (se gira arrastrando)
	var pv := PanelContainer.new()
	pv.add_theme_stylebox_override("panel", HUD.panel_style(Color("#1e1410"), 14, Color("#6b4a32")))
	row.add_child(pv)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(330, 460)
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			w_drag = e.pressed
		elif e is InputEventMouseMotion and w_drag:
			w_yaw += e.relative.x * 0.012)
	pv.add_child(holder)
	w_vp = SubViewport.new()
	w_vp.transparent_bg = true
	w_vp.size = Vector2i(660, 920)
	w_vp.msaa_3d = Viewport.MSAA_4X
	w_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(w_vp)
	var tex := TextureRect.new()
	tex.texture = w_vp.get_texture()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.size = Vector2(330, 460)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tex)
	# huecos en dos columnas
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	row.add_child(grid)
	w_values.clear()
	for slot in Wardrobe.SLOTS:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		grid.add_child(box)
		var l := Label.new()
		l.text = Wardrobe.SLOT_NAMES[slot]
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", Color("#bfa58a"))
		box.add_child(l)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		box.add_child(h)
		var prev := Button.new()
		prev.text = "◀"
		prev.custom_minimum_size = Vector2(32, 32)
		prev.pressed.connect(_cycle_piece.bind(slot, -1))
		h.add_child(prev)
		var val := Label.new()
		val.custom_minimum_size = Vector2(170, 32)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val.add_theme_font_size_override("font_size", 15)
		val.clip_text = true
		h.add_child(val)
		var nxt := Button.new()
		nxt.text = "▶"
		nxt.custom_minimum_size = Vector2(32, 32)
		nxt.pressed.connect(_cycle_piece.bind(slot, 1))
		h.add_child(nxt)
		w_values[slot] = val
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 10)
	col.add_child(bottom)
	for bdef in [["Al azar", func(): Wardrobe.randomize_look(w_cls); _wardrobe_changed()],
			["Restablecer", func(): Wardrobe.reset(w_cls); _wardrobe_changed()],
			["Listo", func(): w_layer.queue_free(); w_layer = null]]:
		var b := Button.new()
		b.text = bdef[0]
		b.custom_minimum_size = Vector2(130, 40)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(bdef[1])
		bottom.add_child(b)
	_wardrobe_changed(false)

func _cycle_piece(slot: String, step: int) -> void:
	Wardrobe.cycle(w_cls, slot, step)
	_wardrobe_changed()

## Vuelve a montar la vista previa, la tarjeta y los retratos del personaje.
func _wardrobe_changed(update_card := true) -> void:
	var look := Wardrobe.get_loadout(w_cls)
	w_title.text = "Vestuario de %s" % Data.CLASSES[w_cls].name
	for slot in w_values:
		var it := Wardrobe.item(slot, look[slot])
		var val: Label = w_values[slot]
		val.text = it.name
		val.add_theme_color_override("font_color", Color(it.swatch).lightened(0.25) if it.has("swatch") else Color("#f3e3c8"))
	for c in w_vp.get_children():
		c.queue_free()
	w_actor = ModelActor.make_stage(w_vp, w_cls, "full")
	if update_card:
		var vp: SubViewport = cards[w_cls].get_meta("vp")
		for c in vp.get_children():
			c.queue_free()
		cards[w_cls].set_meta("doll", ModelActor.make_stage(vp, w_cls, "full"))
		_refresh()

func _process(dt: float) -> void:
	if w_layer != null and is_instance_valid(w_actor) and w_actor.model != null:
		if not w_drag:
			w_yaw += dt * 0.6
		w_actor.model.rotation.y = w_yaw
		w_actor.yaw_target = w_yaw
