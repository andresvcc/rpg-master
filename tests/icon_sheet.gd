extends SceneTree
func _init():
	await process_frame
	var Data = load("res://core/data.gd")
	var bg := ColorRect.new(); bg.color = Color("#2a1d16"); bg.size = Vector2(1600, 900); root.add_child(bg)
	var i := 0
	for cls in Data.CLASSES:
		for ab in Data.CLASSES[cls].abilities:
			var s = load("res://game/ability_slot.gd").new()
			s.setup(ab, i % 4 + 1, Data.ABILITIES[ab].ap, 96)
			s.position = Vector2(60 + (i % 4) * 130, 40 + (i / 4) * 130)
			root.add_child(s)
			s.set_state("ready")
			i += 1
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(Rect2i(0, 0, 620, 580)).save_png("/tmp/icons.png")
	quit()
