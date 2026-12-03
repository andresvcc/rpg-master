# Captura rápida de la escena de combate (para iterar visuales):
#   godot --path . -s res://tests/still.gd -- --out=/tmp/still
extends SceneTree
func _init():
	var out := "/tmp/still"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var b = load("res://game/battle.gd").new()
	root.add_child(b)
	b.start({"teams": [["roca", "ascua", "savia"], ["brisa", "ascua", "roca"]], "controllers": ["human", "human"], "seed": 7})
	await create_timer(1.0).timeout
	await _shot(out + "/a_place.png")
	b._on_ready(); b._on_ready()
	await create_timer(2.5).timeout
	b.hover_cell = b.eng.unit(b.eng.current_unit_id()).pos + Vector2i(-2, 1)
	b._refresh_human()
	await _shot(out + "/b_move.png")
	var uid = b.eng.current_unit_id()
	b._on_ability_pressed(load("res://core/data.gd").CLASSES[b.eng.unit(uid).cls].abilities[0])
	# acerca un enemigo para mostrar la vista previa de daño
	b.eng.unit(1).pos = Vector2i(7, 3)
	b.views[1].position = b.board.cell_to_world(Vector2i(7, 3))
	var ab_id: String = load("res://core/data.gd").CLASSES[b.eng.unit(uid).cls].abilities[0]
	for c in b.eng.target_cells(uid, ab_id):
		if b.eng.cast_error(uid, ab_id, c) == "":
			b.hover_cell = c
	b._refresh_human()
	print("units ", b.eng.state.units.map(func(u): return [u.id, u.team, u.pos]), " cur ", uid, " ab ", ab_id)
	print("hover ", b.hover_cell, " previews ", b.preview_labels.size(), " ", b.eng.preview_cast(uid, ab_id, b.hover_cell))
	await _shot(out + "/c_target.png")
	quit()
func _shot(p):
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(p)
	print("shot ", p)
