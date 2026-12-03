# Captura: Roca empuja una caja con Golpe de escudo.
extends SceneTree
func _init():
	await process_frame
	var b = load("res://game/battle.gd").new()
	root.add_child(b)
	b.start({"teams": [["roca", "brisa", "escarcha"], ["trueno", "furia", "ascua"]], "controllers": ["human", "human"], "seed": 7})
	await create_timer(0.8).timeout
	b._on_ready(); b._on_ready()
	await create_timer(2.5).timeout
	var e = b.eng
	var target := Vector2i(-1, -1)
	for y in e.state.h:
		for x in e.state.w:
			var c := Vector2i(x, y)
			if e.is_pushable(c) and e.cell_kind(c) == "crate" and e.is_free(c + Vector2i(1, 0)) and e.is_free(c - Vector2i(1, 0)) and e.is_free(c - Vector2i(2, 0)) and e.is_free(c + Vector2i(2, 0)):
				target = c
				break
		if target.x >= 0:
			break
	print("caja ", target)
	var u = e.unit(0)
	e.state.turn_idx = e.state.order.find(0)
	u.ap = 20
	u.pos = target - Vector2i(1, 0)
	b.views[0].position = b.board.cell_to_world(u.pos)
	b.cam_pivot.position = b.board.cell_to_world(target)
	await create_timer(1.0).timeout
	var r = e.apply({"type": "cast", "unit": 0, "ability": "golpe_escudo", "cell": target})
	print("push ", r.ok, " ", r.error, " ", r.events.map(func(x): return x.t))
	await b.play_events(r.events)
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/push.png")
	print("ahora en ", target + Vector2i(1, 0), ": ", e.cell_kind(target + Vector2i(1, 0)))
	quit()
