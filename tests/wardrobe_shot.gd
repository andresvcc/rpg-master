extends SceneTree
# Capturas de la pantalla de selección y del vestuario. Uso: -- <carpeta>
func _init() -> void:
	var out := "/tmp"
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	await process_frame
	var s = load("res://game/main.tscn").instantiate()
	root.add_child(s)
	for i in 60:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/seleccion.png")
	var sel = s.current
	sel._focus("escarcha")
	sel._open_wardrobe("escarcha")
	for i in 40:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/vestuario.png")
	# cambio de raza y de piezas
	sel._cycle_piece("raza", 1)
	sel._cycle_piece("tocado", 1)
	sel._cycle_piece("espalda", 1)
	for i in 40:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/vestuario_cambio.png")
	quit()
