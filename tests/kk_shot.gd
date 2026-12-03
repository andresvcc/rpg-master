extends SceneTree
func _init():
	var a := OS.get_cmdline_user_args()
	var grid := GridContainer.new(); grid.columns = 4; root.add_child(grid)
	for f in ["Mage", "Knight", "Barbarian", "Rogue_KK"]:
		for v in [Vector3(0,0,1), Vector3(1,0,0)]:
			var svc := SubViewportContainer.new(); svc.stretch = true; svc.custom_minimum_size = Vector2(300, 400)
			var vp := SubViewport.new(); vp.size = svc.custom_minimum_size; vp.own_world_3d = true
			svc.add_child(vp); grid.add_child(svc)
			var rig: Node3D = (load("res://assets/characters/%s.glb" % f) as PackedScene).instantiate()
			vp.add_child(rig); rig.rotation.y = atan2(v.x, v.z)
			var ap: AnimationPlayer = rig.find_child("AnimationPlayer", true, false)
			ap.play(a[1]); ap.seek(0.3 * ap.current_animation_length, true); ap.pause()
			var cam := Camera3D.new(); cam.fov = 30; vp.add_child(cam)
			cam.look_at_from_position(Vector3(0, 1.4, 6.5), Vector3(0, 1.1, 0))
			var l := DirectionalLight3D.new(); vp.add_child(l); l.rotation_degrees = Vector3(-50, 30, 0)
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_png(a[0]); quit()
