extends SceneTree
func _init() -> void:
	await process_frame
	var s = load("res://game/main.tscn").instantiate()
	root.add_child(s)
	for i in 90:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/select.png")
	quit()
