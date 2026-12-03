# Partida IA vs IA con los personajes nuevos, para detectar errores en tiempo de ejecución.
extends SceneTree
func _init():
	await process_frame
	var b = load("res://game/battle.gd").new()
	root.add_child(b)
	b.start({"teams": [["espectro", "aurora", "jilguero"], ["hueso", "furia", "ascua"]], "controllers": ["ai", "ai"], "seed": 21})
	await create_timer(1.0).timeout
	b._on_ready(); b._on_ready()
	for i in 30:
		await create_timer(5.0).timeout
		print("t=", (i + 1) * 5, " ronda ", b.eng.state.round, " fase ", b.eng.state.phase)
		if i == 4:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/demo_new.png")
		if b.eng.state.phase == "ended":
			break
	quit()
