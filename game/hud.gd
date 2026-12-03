# Interfaz de combate construida por código.
extends CanvasLayer

signal ability_pressed(ab_id: String)
signal end_turn_pressed
signal ready_pressed
signal restart_pressed
signal surrender_pressed

const Data := preload("res://core/data.gd")
const Portrait := preload("res://game/portrait.gd")
const AbilityIcon := preload("res://game/ability_icon.gd")
const Badge := preload("res://game/badge.gd")
const AbilitySlot := preload("res://game/ability_slot.gd")
const Engine_ := preload("res://core/combat_engine.gd")
const TEAM_COLORS := [Color("#3d8bff"), Color("#ff5a4a")]

var root: Control
var order_box: HBoxContainer
var round_label: Label
var bar: PanelContainer
var name_label: Label
var hp_bar: ProgressBar
var hp_label: Label
var ap_label: Label
var mp_label: Label
var ability_box: GridContainer
var end_btn: Button
var surrender_btn: Button
var _surrender_armed := false

func _on_surrender() -> void:
	if not _surrender_armed:
		_surrender_armed = true
		surrender_btn.text = "¿Seguro? Sí, rendirme"
		surrender_btn.custom_minimum_size = Vector2(190, 34)
		surrender_btn.size = Vector2(190, 34)
		surrender_btn.add_theme_stylebox_override("normal", panel_style(Color("#b0382c"), 12, Color("#ffd0c0")))
		await get_tree().create_timer(3.0).timeout
		if is_instance_valid(surrender_btn) and _surrender_armed:
			_surrender_armed = false
			surrender_btn.text = "Rendirse"
			surrender_btn.custom_minimum_size = Vector2(120, 34)
			surrender_btn.size = Vector2(120, 34)
			surrender_btn.add_theme_stylebox_override("normal", panel_style(Color("#4a2a24e6"), 12, Color("#a0644a")))
		return
	_surrender_armed = false
	surrender_btn.visible = false
	surrender_pressed.emit()
var tooltip: Label
var tooltip_panel: PanelContainer
var card: PanelContainer
var card_icon_box: Control
var card_title: Label
var card_cost: Label
var card_body: RichTextLabel
var _slots_uid := -1
var _slot_info := {}
var log_label: RichTextLabel
var hover_panel: PanelContainer
var hover_label: RichTextLabel
var banner: Label
var banner_panel: PanelContainer
var bar_portrait: Control
var bar_portrait_box: Control
var pips_label: RichTextLabel
var order_entries := {}
var order_ids: Array = []
var log_panel: PanelContainer
var _bar_uid := -1
var heart
var ap_badge
var mp_badge
var timer_badge
var place_panel: PanelContainer
var place_label: Label
var ready_btn: Button
var over_panel: PanelContainer
var over_label: Label
var ability_buttons := {}
var log_lines: Array = []

static func panel_style(col := Color("#3a2a22f0"), radius := 14, border := Color("#c9965a")) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(3)
	sb.border_color = border
	sb.shadow_color = Color(0.1, 0.05, 0.02, 0.35)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

static func anchor(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, orr: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob

static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 18
	th.set_stylebox("panel", "PanelContainer", panel_style())
	var b := panel_style(Color("#6b4a33"), 12, Color("#e0b373"))
	var bh := panel_style(Color("#86603f"), 12, Color("#ffe0a3"))
	var bp := panel_style(Color("#f2b84b"), 12, Color("#fff1c9"))
	var bd := panel_style(Color("#3f2f26"), 12, Color("#6e5440"))
	th.set_stylebox("normal", "Button", b)
	th.set_stylebox("hover", "Button", bh)
	th.set_stylebox("pressed", "Button", bp)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("disabled", "Button", bd)
	th.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	th.set_color("font_pressed_color", "Button", Color("#3a1f10"))
	th.set_color("font_color", "Button", Color("#fff3dc"))
	th.set_color("font_hover_color", "Button", Color("#ffffff"))
	th.set_color("font_color", "Label", Color("#fff3dc"))
	th.set_color("default_color", "RichTextLabel", Color("#fff3dc"))
	var pb := panel_style(Color("#2a1d16"), 6, Color(0, 0, 0, 0))
	pb.shadow_size = 0
	pb.content_margin_top = 0
	pb.content_margin_bottom = 0
	th.set_stylebox("background", "ProgressBar", pb)
	var pf := panel_style(Color("#6fd65a"), 6, Color(0, 0, 0, 0))
	pf.shadow_size = 0
	th.set_stylebox("fill", "ProgressBar", pf)
	return th

func _ready() -> void:
	root = Control.new()
	anchor(root, 0, 0, 1, 1, 0, 0, 0, 0)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	add_child(root)

	# Orden de turnos (arriba): retratos animados
	var top := PanelContainer.new()
	anchor(top, 0.5, 0, 0.5, 0, 0, 10, 0, 10)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 10)
	top.add_child(top_h)
	round_label = Label.new()
	round_label.text = "Ronda 1"
	round_label.add_theme_font_size_override("font_size", 14)
	round_label.add_theme_color_override("font_color", Color("#f2c27a"))
	round_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_h.add_child(round_label)
	order_box = HBoxContainer.new()
	order_box.add_theme_constant_override("separation", 6)
	top_h.add_child(order_box)

	# Barra de acciones (abajo): compacta, con insignias e iconos
	bar = PanelContainer.new()
	anchor(bar, 0.5, 1, 0.5, 1, 0, -6, 0, -6)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bar)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 7)
	bar.add_child(bh)
	bar_portrait_box = CenterContainer.new()
	bar_portrait_box.custom_minimum_size = Vector2(54, 54)
	bh.add_child(bar_portrait_box)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_child(info)
	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 13)
	info.add_child(name_label)
	var badges := HBoxContainer.new()
	badges.add_theme_constant_override("separation", 4)
	info.add_child(badges)
	heart = Badge.new()
	heart.setup("heart", Color("#e8483f"), 46, 14)
	badges.add_child(heart)
	ap_badge = Badge.new()
	ap_badge.setup("sun", Color("#f2b23a"), 36, 15)
	ap_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badges.add_child(ap_badge)
	mp_badge = Badge.new()
	mp_badge.setup("drop", Color("#3fb6d9"), 36, 15)
	mp_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badges.add_child(mp_badge)
	hp_bar = ProgressBar.new()
	hp_label = Label.new()
	ap_label = Label.new()
	mp_label = Label.new()
	bh.add_child(VSeparator.new())
	var tray := PanelContainer.new()
	var ts := panel_style(Color("#20150f"), 16, Color("#5c4130"))
	ts.shadow_size = 0
	ts.content_margin_left = 8
	ts.content_margin_right = 10
	ts.content_margin_top = 6
	ts.content_margin_bottom = 6
	tray.add_theme_stylebox_override("panel", ts)
	bh.add_child(tray)
	ability_box = GridContainer.new()
	ability_box.columns = 6
	ability_box.add_theme_constant_override("h_separation", 6)
	ability_box.add_theme_constant_override("v_separation", 6)
	tray.add_child(ability_box)
	bh.add_child(VSeparator.new())
	timer_badge = Badge.new()
	timer_badge.setup("timer", Color("#7fd65a"), 42, 14)
	timer_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(timer_badge)
	end_btn = Button.new()
	end_btn.text = "FIN DE TURNO"
	end_btn.custom_minimum_size = Vector2(112, 44)
	end_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	end_btn.add_theme_font_size_override("font_size", 14)
	end_btn.add_theme_constant_override("outline_size", 5)
	end_btn.add_theme_color_override("font_outline_color", Color("#24461a"))
	end_btn.add_theme_stylebox_override("normal", panel_style(Color("#5cb23f"), 14, Color("#d9f5a0")))
	end_btn.add_theme_stylebox_override("hover", panel_style(Color("#6fc94f"), 14, Color("#f0ffd0")))
	end_btn.add_theme_stylebox_override("pressed", panel_style(Color("#f2b84b"), 14, Color("#fff1c9")))
	end_btn.add_theme_stylebox_override("disabled", panel_style(Color("#3d4a32"), 14, Color("#5c6b4a")))
	end_btn.pressed.connect(func(): end_turn_pressed.emit())
	bh.add_child(end_btn)
	# Rendirse: arriba a la izquierda, pide confirmación con un segundo clic
	surrender_btn = Button.new()
	surrender_btn.text = "Rendirse"
	surrender_btn.custom_minimum_size = Vector2(120, 34)
	surrender_btn.add_theme_font_size_override("font_size", 14)
	surrender_btn.add_theme_stylebox_override("normal", panel_style(Color("#4a2a24e6"), 12, Color("#a0644a")))
	surrender_btn.add_theme_stylebox_override("hover", panel_style(Color("#6a3328"), 12, Color("#ff9a7a")))
	surrender_btn.add_theme_stylebox_override("pressed", panel_style(Color("#8a2a24"), 12, Color("#ffd0c0")))
	anchor(surrender_btn, 0, 0, 0, 0, 14, 14, 134, 48)
	surrender_btn.pressed.connect(_on_surrender)
	add_child(surrender_btn)

	tooltip_panel = PanelContainer.new()
	anchor(tooltip_panel, 0.5, 1, 0.5, 1, 0, -100, 0, -100)
	tooltip_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tooltip_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tooltip_panel.visible = false
	tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tooltip_panel)
	tooltip = Label.new()
	tooltip.add_theme_font_size_override("font_size", 16)
	tooltip_panel.add_child(tooltip)

	# Ficha de habilidad (aparece sobre la ranura bajo el ratón)
	card = PanelContainer.new()
	var cs := panel_style(Color("#2e2019f7"), 14, Color("#d9a65a"))
	cs.content_margin_left = 10
	cs.content_margin_right = 10
	cs.content_margin_top = 7
	cs.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", cs)
	card.custom_minimum_size = Vector2(250, 0)
	card.visible = false
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 10)
	cv.add_child(ch)
	card_icon_box = Control.new()
	card_icon_box.custom_minimum_size = Vector2(32, 32)
	ch.add_child(card_icon_box)
	card_title = Label.new()
	card_title.add_theme_font_size_override("font_size", 17)
	card_title.add_theme_color_override("font_color", Color("#ffe08a"))
	card_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ch.add_child(card_title)
	card_cost = Label.new()
	card_cost.add_theme_font_size_override("font_size", 14)
	card_cost.add_theme_color_override("font_color", Color("#ffd04a"))
	card_cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ch.add_child(card_cost)
	cv.add_child(HSeparator.new())
	card_body = RichTextLabel.new()
	card_body.bbcode_enabled = true
	card_body.fit_content = true
	card_body.scroll_active = false
	card_body.custom_minimum_size = Vector2(240, 0)
	card_body.add_theme_font_size_override("normal_font_size", 13)
	card_body.add_theme_font_size_override("bold_font_size", 13)
	card_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(card_body)

	# Registro de combate (derecha): crece con su contenido
	log_panel = PanelContainer.new()
	anchor(log_panel, 1, 0, 1, 0, -316, 96, -16, 96)
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_theme_stylebox_override("panel", panel_style(Color("#2a1d16c8"), 12, Color("#c9965a80")))
	log_panel.visible = false
	root.add_child(log_panel)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.fit_content = true
	log_label.custom_minimum_size = Vector2(240, 0)
	log_label.scroll_active = false
	log_label.add_theme_font_size_override("normal_font_size", 12)
	log_label.add_theme_font_size_override("bold_font_size", 12)
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_child(log_label)

	# Info de la unidad bajo el cursor (izquierda)
	hover_panel = PanelContainer.new()
	anchor(hover_panel, 0, 0, 0, 0, 16, 104, 296, 104)
	hover_panel.visible = false
	hover_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hover_panel)
	hover_label = RichTextLabel.new()
	hover_label.bbcode_enabled = true
	hover_label.fit_content = true
	hover_label.add_theme_font_size_override("normal_font_size", 15)
	hover_label.add_theme_font_size_override("bold_font_size", 16)
	hover_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_panel.add_child(hover_label)

	var help := Label.new()
	help.text = "Clic: mover / lanzar · 1-0, -, =: habilidades\nClic dcho/Esc: cancelar · Q/E: girar · Rueda: zoom\nWASD/flechas o botón central: mover la cámara"
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_color", Color("#fff3dc"))
	help.add_theme_constant_override("outline_size", 4)
	help.add_theme_color_override("font_outline_color", Color("#3a2a22"))
	anchor(help, 0, 1, 0, 1, 16, -18, 16, -18)
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.modulate.a = 0.8
	root.add_child(help)

	# Cartel (cinta) de turno
	banner_panel = PanelContainer.new()
	anchor(banner_panel, 0.5, 0.5, 0.5, 0.5, 0, -250, 0, -250)
	banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var rib := panel_style(Color("#f2c27a"), 26, Color("#6b3a22"))
	rib.set_border_width_all(4)
	rib.content_margin_left = 34
	rib.content_margin_right = 34
	rib.content_margin_top = 6
	rib.content_margin_bottom = 6
	banner_panel.add_theme_stylebox_override("panel", rib)
	banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_panel.modulate.a = 0.0
	root.add_child(banner_panel)
	banner = Label.new()
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 34)
	banner.add_theme_constant_override("outline_size", 10)
	banner.add_theme_color_override("font_outline_color", Color("#3a1f10"))
	banner_panel.add_child(banner)

	# Colocación
	place_panel = PanelContainer.new()
	anchor(place_panel, 0.5, 1, 0.5, 1, 0, -16, 0, -16)
	place_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	place_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	place_panel.visible = false
	root.add_child(place_panel)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 16)
	place_panel.add_child(ph)
	place_label = Label.new()
	place_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ph.add_child(place_label)
	ready_btn = Button.new()
	ready_btn.text = "¡Listo!"
	ready_btn.custom_minimum_size = Vector2(140, 52)
	ready_btn.pressed.connect(func(): ready_pressed.emit())
	ph.add_child(ready_btn)

	# Fin de partida
	over_panel = PanelContainer.new()
	anchor(over_panel, 0.5, 0.5, 0.5, 0.5, 0, 40, 0, 40)
	over_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	over_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	over_panel.visible = false
	var ovs := panel_style(Color("#3a2a22f5"), 22, Color("#f2c27a"))
	ovs.set_border_width_all(5)
	ovs.content_margin_left = 40
	ovs.content_margin_right = 40
	ovs.content_margin_top = 22
	ovs.content_margin_bottom = 22
	over_panel.add_theme_stylebox_override("panel", ovs)
	root.add_child(over_panel)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 18)
	over_panel.add_child(ov)
	over_label = Label.new()
	over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_label.add_theme_font_size_override("font_size", 56)
	over_label.add_theme_constant_override("outline_size", 12)
	over_label.add_theme_color_override("font_outline_color", Color("#3a1f10"))
	ov.add_child(over_label)
	var again := Button.new()
	again.text = "Volver a elegir personajes"
	again.custom_minimum_size = Vector2(320, 56)
	again.pressed.connect(func(): restart_pressed.emit())
	ov.add_child(again)

func set_placement(on: bool, text := "") -> void:
	place_panel.visible = on
	bar.visible = not on
	place_label.text = text

func update_order(eng, cur: int) -> void:
	round_label.text = "Ronda %d" % maxi(1, eng.state.round)
	var ids: Array = eng.state.order if not eng.state.order.is_empty() else range(eng.state.units.size())
	if ids != order_ids:
		for c in order_box.get_children():
			c.queue_free()
		order_entries.clear()
		order_ids = ids.duplicate()
		for id in ids:
			var u: Dictionary = eng.unit(id)
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 3)
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var p = Portrait.new()
			p.setup(u.cls, TEAM_COLORS[u.team], 40, 1.0 if u.team == 0 else -1.0)
			v.add_child(p)
			var hb := ProgressBar.new()
			hb.show_percentage = false
			hb.custom_minimum_size = Vector2(50, 6)
			var fill := panel_style(TEAM_COLORS[u.team].lightened(0.15), 3, Color(0, 0, 0, 0))
			fill.shadow_size = 0
			fill.content_margin_top = 0
			fill.content_margin_bottom = 0
			hb.add_theme_stylebox_override("fill", fill)
			v.add_child(hb)
			order_box.add_child(v)
			order_entries[id] = {"box": v, "portrait": p, "hp": hb}
	for id in ids:
		var u: Dictionary = eng.unit(id)
		var e: Dictionary = order_entries[id]
		e.hp.max_value = u.max_hp
		e.hp.value = u.hp
		e.portrait.set_dead(not u.alive)
		var is_cur: bool = id == cur
		e.portrait.set_frame(Color("#ffe08a") if is_cur else TEAM_COLORS[u.team], 5 if is_cur else 3)
		e.box.pivot_offset = Vector2(25, 28)
		var tw := create_tween()
		tw.tween_property(e.box, "scale", Vector2(1.18, 1.18) if is_cur else Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _pips(n: int, full: int, col: String) -> String:
	var out := ""
	for i in maxi(n, full):
		out += "[color=%s]●[/color]" % (col if i < n else "#5a4535")
	return out

func update_bar(eng, uid: int, interactive: bool, selected: String) -> void:
	if uid < 0:
		bar.visible = false
		return
	bar.visible = true
	var u: Dictionary = eng.unit(uid)
	if uid != _bar_uid:
		_bar_uid = uid
		for c in bar_portrait_box.get_children():
			c.queue_free()
		var p = Portrait.new()
		p.setup(u.cls, TEAM_COLORS[u.team], 50)
		bar_portrait_box.add_child(p)
	name_label.text = "%s%s" % [u.name, "  · IA" if not interactive else ""]
	name_label.add_theme_color_override("font_color", TEAM_COLORS[u.team].lightened(0.5))
	heart.set_value(str(u.hp))
	ap_badge.set_value(str(u.ap))
	mp_badge.set_value(str(u.mp))
	if _slots_uid != uid:
		_slots_uid = uid
		for c in ability_box.get_children():
			c.queue_free()
		ability_buttons.clear()
		var k := 0
		for ab_id in Data.CLASSES[u.cls].abilities:
			var slot = AbilitySlot.new()
			slot.setup(ab_id, KEY_LABELS[k], Data.ABILITIES[ab_id].ap, 44)
			slot.pressed.connect(func(id): ability_pressed.emit(id))
			slot.hovered.connect(_on_slot_hover)
			ability_box.add_child(slot)
			ability_buttons[ab_id] = slot
			k += 1
	_slot_info.clear()
	for ab_id in Data.CLASSES[u.cls].abilities:
		var ab: Dictionary = Data.ABILITIES[ab_id]
		var cd: int = int(u.cooldowns.get(ab_id, 0))
		var st := "ready"
		var why := ""
		if not interactive:
			st = "locked"
			why = "Turno de otro personaje"
		elif cd > 0:
			st = "cooldown"
			why = "En recarga: %d turno%s más" % [cd, "" if cd == 1 else "s"]
		elif ab.has("per_turn") and int(u.casts_turn.get(ab_id, 0)) >= ab.per_turn:
			st = "limit"
			why = "Ya usada %d vez%s este turno" % [ab.per_turn, "" if ab.per_turn == 1 else "es"]
		elif u.ap < ab.ap:
			st = "no_ap"
			why = "Faltan %d PA" % (ab.ap - u.ap)
		ability_buttons[ab_id].set_state(st, cd, int(ab.get("cooldown", 1)), selected == ab_id)
		_slot_info[ab_id] = why
	end_btn.disabled = not interactive
	timer_badge.visible = interactive

func set_timer(secs: float, total: float) -> void:
	timer_badge.set_value("%d" % ceili(secs), clampf(secs / total, 0.0, 1.0))

const KEY_LABELS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
const CAST_TEXT := {"line": " · en línea recta", "diag": " · [color=#ffd04a]en diagonal[/color]", "star": " · en recta o diagonal"}
const SHAPE_TEXT := {"circle": "círculo de radio %d", "cross": "cruz de radio %d", "xcross": "aspa diagonal de radio %d",
	"square": "cuadrado de %d casillas alrededor", "ring": "anillo a %d casillas", "line": "línea de %d casillas más",
	"perp": "fila perpendicular (%d a cada lado)", "cone": "cono de %d de largo"}

const SHORT_CAST := {"line": " recta", "diag": " [color=#ffd04a]diagonal[/color]", "star": " recta/diag."}
const SHORT_SHAPE := {"circle": "círculo %d", "cross": "cruz %d", "xcross": "aspa %d", "square": "cuadrado %d",
	"ring": "anillo %d", "line": "línea +%d", "perp": "fila ±%d", "cone": "cono %d"}

const TARGET_TEXT := {"enemy": "un enemigo", "ally": "un aliado o a sí mismo", "unit": "cualquier personaje",
	"cell": "cualquier casilla", "empty": "una casilla libre", "self": "sí mismo"}

func _on_slot_hover(slot: Control, on: bool) -> void:
	if not on:
		card.visible = false
		return
	var ab_id: String = slot.ab_id
	var ab: Dictionary = Data.ABILITIES[ab_id]
	for c in card_icon_box.get_children():
		c.queue_free()
	var ic = AbilityIcon.new()
	ic.setup(ab_id, 32)
	ic.anchor_right = 1.0
	ic.anchor_bottom = 1.0
	card_icon_box.add_child(ic)
	card_title.text = ab.name
	card_cost.text = "%d PA" % ab.ap
	# Ficha compacta: descripción y una línea de datos con lo esencial
	var lines := []
	lines.append(ab.desc)
	var facts := []
	if ab.target == "self":
		facts.append("[color=#9fd3ff]Propio[/color]")
	else:
		var r: Array = ab.range
		var rt := ("%d–%d" % [r[0], r[1]]) if r[0] != r[1] else str(r[1])
		facts.append("[color=#9fd3ff]Alc %s%s[/color]" % [rt, SHORT_CAST.get(ab.get("cast", "any"), "")])
		if not ab.los:
			facts.append("[color=#b8f08a]sin visión[/color]")
	if ab.has("area") and ab.area.shape != "single":
		var at: String = SHORT_SHAPE[ab.area.shape] % ab.area.r
		if ab.get("affects", "all") == "all" and Engine_.has_damage(ab):
			at = "[color=#ff9a7a]%s, también aliados[/color]" % at
		facts.append(at)
	for eff in ab.effects:
		if eff.has("obstacle_mult"):
			facts.append("[color=#e8c29a]x%d a obstáculos[/color]" % eff.obstacle_mult)
	if ab.has("cooldown"):
		facts.append("rec. %d" % ab.cooldown)
	if ab.has("per_turn"):
		facts.append("%d/turno" % ab.per_turn)
	if ab.has("per_target"):
		facts.append("%d/objetivo" % ab.per_target)
	lines.append("[color=#c9b49a]" + " · ".join(facts) + "[/color]")
	var why: String = _slot_info.get(ab_id, "")
	if why != "":
		lines.append("[color=#ff7b6b][b]%s[/b][/color]" % why)
	card_body.text = "\n".join(lines)
	card.visible = true
	card.reset_size()
	await get_tree().process_frame
	card.reset_size()
	var sr: Rect2 = slot.get_global_rect()
	var pos := Vector2(sr.get_center().x - card.size.x * 0.5, sr.position.y - card.size.y - 18)
	var vw := root.size.x
	pos.x = clampf(pos.x, 10, vw - card.size.x - 10)
	card.position = pos

func show_tooltip(text: String) -> void:
	tooltip_panel.visible = text != ""
	tooltip.text = text

func show_hover(eng, uid: int) -> void:
	if uid < 0:
		hover_panel.visible = false
		return
	var u: Dictionary = eng.unit(uid)
	var col: String = TEAM_COLORS[u.team].lightened(0.4).to_html(false)
	var txt := "[b][color=#%s]%s[/color][/b] · %s\n♥ %d/%d   PA %d   PM %d   Inic. %d" % [col, u.name, Data.CLASSES[u.cls].role, u.hp, u.max_hp, u.ap, u.mp, u.init]
	for s in u.statuses:
		txt += "\n[color=#ffd04a]• %s[/color] (%d t)" % [Data.STATUS_NAMES.get(s.id, s.id), s.turns]
	hover_label.text = txt
	hover_panel.visible = true

func add_log(text: String) -> void:
	log_lines.append(text)
	while log_lines.size() > 9:
		log_lines.pop_front()
	log_label.text = "\n".join(log_lines)
	log_panel.visible = true
	log_panel.reset_size()

func show_banner(text: String, col := Color.WHITE) -> void:
	banner.text = text
	banner.add_theme_color_override("font_color", col)
	banner_panel.reset_size()
	banner_panel.pivot_offset = banner_panel.size * 0.5
	banner_panel.modulate.a = 0.0
	banner_panel.scale = Vector2(0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(banner_panel, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(banner_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.75)
	tw.tween_property(banner_panel, "modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(banner_panel, "scale", Vector2(1.08, 1.08), 0.25)

func show_game_over(text: String, col: Color) -> void:
	over_label.text = text
	over_label.add_theme_color_override("font_color", col)
	over_panel.visible = true
	over_panel.pivot_offset = over_panel.size * 0.5
	over_panel.scale = Vector2(0.5, 0.5)
	create_tween().tween_property(over_panel, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bar.visible = false
