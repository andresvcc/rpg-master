# Capturas de las mecánicas nuevas: diagonal, conos, cajas, barra de 12.
extends SceneTree
const Data := preload("res://core/data.gd")
func _init():
	var out := "/tmp/still2"
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var b = load("res://game/battle.gd").new()
	root.add_child(b)
	b.start({"teams": [["ascua", "brisa", "roca"], ["savia", "roca", "brisa"]], "controllers": ["human", "human"], "seed": 7})
	await create_timer(0.8).timeout
	b._on_ready(); b._on_ready()
	await create_timer(2.5).timeout
	var uid: int = b.eng.current_unit_id()
	print("cur ", uid, " ", b.eng.unit(uid).cls)
	# Coloca a todos para una escena clara
	var spots := {0: Vector2i(8, 9), 1: Vector2i(5, 11), 2: Vector2i(9, 7), 3: Vector2i(11, 5), 4: Vector2i(9, 4), 5: Vector2i(13, 9)}
	for id in spots:
		b.eng.unit(id).pos = spots[id]
		b.views[id].position = b.board.cell_to_world(spots[id])
	await _aim(b, "brisa", "tiro_cruzado", Vector2i(11, 5), out + "/a_diag.png")
	await _aim(b, "ascua", "abanico", Vector2i(8, 8), out + "/b_cone.png")
	await _aim(b, "brisa", "perforante", Vector2i(6, 11), out + "/c_line.png")
	await _aim(b, "roca", "muro_piedra", Vector2i(9, 5), out + "/d_wall.png")
	# Ficha de una habilidad
	var slot = b.hud.ability_buttons.values()[4]
	b.hud._on_slot_hover(slot, true)
	await _shot(out + "/e_card.png")
	b.hud._on_slot_hover(slot, false)
	# Romper una caja (6,11)/(7,11) con ascua
	var u = b.eng.unit(_id(b, "ascua"))
	b.eng.state.turn_idx = b.eng.state.order.find(u.id)
	u.ap = 30
	u.pos = Vector2i(7, 9); b.views[u.id].position = b.board.cell_to_world(u.pos)
	var r = b.eng.apply({"type": "cast", "unit": u.id, "ability": "chispa", "cell": Vector2i(7, 11)})
	print("hit crate ", r.ok, " ", r.error)
	b.play_events(r.events)
	await create_timer(0.9).timeout
	u.casts_target = {}
	r = b.eng.apply({"type": "cast", "unit": u.id, "ability": "estallido", "cell": Vector2i(6, 11)})
	print("estallido ", r.ok, " ", r.error, " ", r.events.map(func(e): return e.t))
	b.play_events(r.events)
	await create_timer(1.0).timeout
	await _shot(out + "/f_break.png")
	quit()

func _id(b, cls: String) -> int:
	for u in b.eng.state.units:
		if u.cls == cls and u.team == 0:
			return u.id
	return -1

func _aim(b, cls: String, ab: String, cell: Vector2i, path: String) -> void:
	var id := _id(b, cls)
	b.eng.state.turn_idx = b.eng.state.order.find(id)
	b.eng.unit(id).ap = 10
	b.mode = "move"
	b.selected_ability = ""
	b._on_ability_pressed(ab)
	b.hover_cell = cell
	b._refresh_human()
	print(ab, " err ", b.eng.cast_error(id, ab, cell))
	await _shot(path)

func _shot(p):
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(p)
	print("shot ", p)
