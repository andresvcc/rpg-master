extends SceneTree
# Prueba del cuerpo base esculpido con las animaciones de KayKit. Uso: -- salida.png base.glb nodo
const RestFit := preload("res://game/rest_fit.gd")
var shots_override := []
func _init():
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var base_path: String = a[1]
	var node_name: String = a[2]
	var bg := ColorRect.new(); bg.color = Color(0.22, 0.17, 0.15); bg.size = Vector2(1600, 1600)
	root.add_child(bg)
	var grid := GridContainer.new(); grid.columns = 4
	root.add_child(grid)
	var base: Node = (load(base_path) as PackedScene).instantiate()
	var bsk: Skeleton3D = base.find_child("Skeleton3D", true, false)
	var bmi: MeshInstance3D = base.find_child(node_name, true, false)
	if OS.get_environment("HANDS") != "":
		shots_override = [["HREST", Vector3(0, 0, 1), 0.3], ["HREST", Vector3(0, 0, -1), 0.3], ["HREST", Vector3(0.6, 0.0, 1), 0.3], ["HIdle", Vector3(0, 0, 1), 0.3],
			["HIdle", Vector3(1, 0, 0), 0.3], ["HIdle", Vector3(0, 0, -1), 0.3], ["H1H_Melee_Attack_Chop", Vector3(0.7, 0, 1), 0.45], ["HSpellcast_Shoot", Vector3(0.7, 0, 1), 0.5]]
	var shots := [["CLOSE", Vector3(0, 0, 1), 0.3], ["CLOSE", Vector3(0.7, 0, 1), 0.3], ["CLOSE", Vector3(1, 0, 0), 0.3], ["REST", Vector3(0, 0, 1), 0.3], ["Idle", Vector3(0, 0, 1), 0.3], ["Walking_A", Vector3(0.7, 0, 1), 0.35],
		["1H_Melee_Attack_Chop", Vector3(0.7, 0, 1), 0.45], ["Idle", Vector3(-0.4, 0, -1), 0.3], ["Running_A", Vector3(1, 0, 0), 0.3],
		["Spellcast_Shoot", Vector3(0.7, 0, 1), 0.5], ["Hit_A", Vector3(0, 0, 1), 0.3]]
	if not shots_override.is_empty():
		shots = shots_override
	for sh in shots:
		var hands: bool = String(sh[0]).begins_with("H") and shots_override.size() > 0
		if hands:
			sh = [String(sh[0]).substr(1), sh[1], sh[2]]
		var svc := SubViewportContainer.new(); svc.stretch = true
		svc.custom_minimum_size = Vector2(380, 560)
		var vp := SubViewport.new(); vp.size = svc.custom_minimum_size
		vp.msaa_3d = Viewport.MSAA_4X
		vp.own_world_3d = true
		svc.add_child(vp); grid.add_child(svc)
		var rig: Node3D = (load("res://assets/characters/Barbarian.glb") as PackedScene).instantiate()
		vp.add_child(rig)
		for mi in rig.find_children("*", "MeshInstance3D", true, false):
			mi.get_parent().remove_child(mi); mi.free()
		var sk: Skeleton3D = rig.find_child("Skeleton3D", true, false)
		for src in [bmi, base.find_child(node_name.replace("cuerpo_base", "cara_anime"), true, false)]:
			if src == null: continue
			var m := MeshInstance3D.new(); m.mesh = src.mesh; m.skin = src.skin
			sk.add_child(m); m.skeleton = NodePath("..")
		var rf = RestFit.new()
		for i in bsk.get_bone_count():
			var n := bsk.get_bone_name(i)
			var j := sk.find_bone(n)
			if j >= 0:
				rf.rest_pos[n] = bsk.get_bone_rest(i).origin
				rf.kk_rest[n] = sk.get_bone_rest(j).origin
		rf.hip_ratio = rf.rest_pos["hips"].y / rf.kk_rest["hips"].y
		rf.arm_down = float(OS.get_environment("ARMDOWN")) if OS.get_environment("ARMDOWN") != "" else rf.arm_down
		rf.hand_twist = float(OS.get_environment("TWIST")) if OS.get_environment("TWIST") != "" else rf.hand_twist
		sk.add_child(rf)
		var d: Vector3 = sh[1]
		rig.rotation.y = atan2(d.x, d.z)
		var ap: AnimationPlayer = rig.find_child("AnimationPlayer", true, false)
		if sh[0] == "REST" or sh[0] == "CLOSE":
			sk.reset_bone_poses()
			ap.stop()
		else:
			ap.play(sh[0]); ap.seek(float(sh[2]) * ap.current_animation_length, true)
			ap.pause()
		var cam := Camera3D.new(); cam.fov = 30; vp.add_child(cam)
		if hands:
			cam.fov = 40
			cam.look_at_from_position(Vector3(0, 1.0, 2.6), Vector3(0, 0.95, 0))
		elif sh[0] == "CLOSE":
			cam.look_at_from_position(Vector3(0, 1.7, 2.6), Vector3(0, 1.62, 0))
		else:
			cam.look_at_from_position(Vector3(0, 1.3, 6.2), Vector3(0, 1.05, 0))
		var l := DirectionalLight3D.new(); vp.add_child(l); l.rotation_degrees = Vector3(-50, 30, 0)
		var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.ambient_light_color = Color(0.6, 0.6, 0.6); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; vp.add_child(env)
		var lb := Label.new(); lb.text = sh[0]; svc.add_child(lb)
	await create_timer(0.6).timeout
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
