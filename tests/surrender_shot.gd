# Comprueba el botón de rendirse: confirmación y vuelta a la selección.
extends SceneTree
func _init() -> void:
	await process_frame
	var m = load("res://game/main.tscn").instantiate()
	root.add_child(m)
	await create_timer(1.0).timeout
	m._start_battle({"teams": [["bruma", "furia", "escarcha"], ["trueno", "roca", "ascua"]], "controllers": ["human", "ai"], "seed": 5})
	await create_timer(3.0).timeout
	var b = m.current
	b.hud._on_surrender()
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/surr1.png")
	b.hud._on_surrender()
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/surr2.png")
	await create_timer(3.5).timeout
	print("pantalla actual: ", m.current.get_script().resource_path)
	quit()
