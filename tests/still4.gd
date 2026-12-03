# Capturas de los 4 personajes nuevos: hielo, veneno, paso sombrío, remolino.
extends SceneTree
func _init():
	var out := "/tmp/still4"
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var b = load("res://game/battle.gd").new()
	root.add_child(b)
	b.start({"teams": [["escarcha", "bruma", "furia"], ["trueno", "roca", "ascua"]], "controllers": ["human", "human"], "seed": 7})
	await create_timer(0.8).timeout
	b._on_ready(); b._on_ready()
	await create_timer(2.5).timeout
	var spots := {0: Vector2i(8, 9), 1: Vector2i(10, 8), 2: Vector2i(7, 7), 3: Vector2i(11, 5), 4: Vector2i(8, 5), 5: Vector2i(13, 9)}
	for id in spots:
		b.eng.unit(id).pos = spots[id]
		b.views[id].position = b.board.cell_to_world(spots[id])
	await _aim(b, "escarcha", "lanza_hielo", Vector2i(11, 6), out + "/a_lanza.png")
	await _aim(b, "furia", "remolino", Vector2i(7, 7), out + "/b_remolino.png")
	var slot = b.hud.ability_buttons.values()[1]
	b.hud._on_slot_hover(slot, true)
	await _shot(out + "/c_card.png")
	b.hud._on_slot_hover(slot, false)
	# Escarcha: pared de hielo y congelar
	var es = b.eng.unit(_id(b, "escarcha"))
	_turn(b, es)
	_play(b, {"type": "cast", "unit": es.id, "ability": "pared_hielo", "cell": Vector2i(8, 7)})
	await create_timer(1.2).timeout
	_play(b, {"type": "cast", "unit": es.id, "ability": "congelar", "cell": Vector2i(13, 9)})
	await create_timer(1.4).timeout
	for c in [Vector2i(9, 10), Vector2i(10, 10), Vector2i(11, 10)]:
		b.board.spawn_bramble(c, "ice")
	b.cam_zoom = 9.0
	await create_timer(1.0).timeout
	await _shot(out + "/d_hielo.png")
	# Bruma: paso sombrío a la espalda del monje y daga envenenada
	var br = b.eng.unit(_id(b, "bruma"))
	_turn(b, br)
	_play(b, {"type": "cast", "unit": br.id, "ability": "paso_sombrio", "cell": Vector2i(11, 5)})
	await create_timer(1.2).timeout
	_play(b, {"type": "cast", "unit": br.id, "ability": "daga_veneno", "cell": Vector2i(11, 5)})
	await create_timer(1.6).timeout
	await _shot(out + "/e_bruma.png")
	quit()

func _turn(b, u):
	b.eng.state.turn_idx = b.eng.state.order.find(u.id)
	u.ap = 30
	u.cooldowns = {}

func _play(b, act):
	var r = b.eng.apply(act)
	print(act.ability, " ", r.ok, " ", r.error)
	b.play_events(r.events)

func _id(b, cls: String) -> int:
	for u in b.eng.state.units:
		if u.cls == cls:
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
