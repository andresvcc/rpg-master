# Capturas del mapa grande: vista general, apuntado y obstáculos que se rompen.
extends SceneTree
func _init():
	var out := "/tmp/still3"
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var b = load("res://game/battle.gd").new()
	root.add_child(b)
	b.start({"teams": [["ascua", "brisa", "roca"], ["savia", "roca", "brisa"]], "controllers": ["human", "human"], "seed": 7})
	await create_timer(0.8).timeout
	b.cam_zoom = 27.0
	b._update_camera()
	await _shot(out + "/a_general.png")
	b.cam_zoom = 18.0
	b._update_camera()
	b._on_ready(); b._on_ready()
	await create_timer(2.5).timeout
	await _shot(out + "/b_turno.png")
	# romper un árbol, una roca y un barril cerca del personaje activo
	var u = b.eng.unit(b.eng.current_unit_id())
	var done := {}
	for kind in ["tree", "rock", "barrel", "crate"]:
		var best = null
		var bd := 999
		for y in b.eng.state.h:
			for x in b.eng.state.w:
				var c := Vector2i(x, y)
				if b.eng.cell_kind(c) == kind and b.eng.dist(c, u.pos) < bd:
					bd = b.eng.dist(c, u.pos); best = c
		if best != null:
			var ev := []
			b.eng._hit_obstacle(best, 999, ev)
			print(kind, " ", best, " ", ev.map(func(e): return e.t))
			b.play_events(ev)
			await create_timer(0.25).timeout
	await _shot(out + "/c_rotos.png")
	await create_timer(1.5).timeout
	await _shot(out + "/d_despues.png")
	quit()

func _shot(p):
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(p)
	print("shot ", p)
