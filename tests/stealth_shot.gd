# Captura de Bruma invisible (translúcida para su equipo).
extends SceneTree
func _init():
	await process_frame
	var b = load("res://game/battle.gd").new()
	root.add_child(b)
	b.start({"teams": [["bruma", "furia", "escarcha"], ["trueno", "roca", "ascua"]], "controllers": ["human", "human"], "seed": 7})
	await create_timer(0.8).timeout
	b._on_ready(); b._on_ready()
	await create_timer(2.5).timeout
	var u = b.eng.unit(0)
	b.eng.state.turn_idx = b.eng.state.order.find(0)
	u.ap = 20
	var r = b.eng.apply({"type": "cast", "unit": 0, "ability": "desvanecerse", "cell": u.pos})
	print("desv ", r.ok, r.error)
	b.play_events(r.events)
	b.cam_pivot.position = b.board.cell_to_world(u.pos)
	await create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/stealth.png")
	quit()
