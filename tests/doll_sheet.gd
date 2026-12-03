# Render de los 4 personajes en primer plano (idle + poses) para revisar el arte.
extends SceneTree
const PaperDoll := preload("res://game/paper_doll.gd")
func _init() -> void:
	await process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#e9d3b0")
	bg.size = Vector2(1600, 900)
	vp.add_child(bg)
	var poses := ["", "walk", "cast", "hit"]
	var classes := ["roca", "ascua", "brisa", "savia"]
	var dolls := []
	for ci in 4:
		for pi in 4:
			var d = PaperDoll.new()
			d.setup(classes[ci])
			d.base_scale = 1.55
			d.position = Vector2(110 + ci * 400 + pi * 92 * (1 if pi < 1 else 1), 0)
			vp.add_child(d)
			dolls.append([d, poses[pi]])
	# disposición: fila superior idle grande, fila inferior poses
	for i in dolls.size():
		var d = dolls[i][0]
		var ci := i / 4
		var pi := i % 4
		if pi == 0:
			d.base_scale = 2.3
			d.position = Vector2(200 + ci * 400, 470)
		else:
			d.base_scale = 1.15
			d.position = Vector2(80 + ci * 400 + (pi - 1) * 125, 860)
			d.set_facing(1.0 if pi != 3 else -1.0)
			d.facing = d.facing_target
	for f in 30:
		await process_frame
	for e in dolls:
		var d = e[0]
		match e[1]:
			"walk": d.walking = true
			"cast": d.play("melee" if d.cls == "roca" else ("shoot" if d.cls == "brisa" else "cast"))
			"hit": d.play("hit")
	for f in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "/tmp/dolls.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			path = a.substr(6)
	vp.get_texture().get_image().save_png(path)
	quit()
