extends SceneTree
# Prueba de la base vestida. Uso: -- salida.png g conjunto[,conjunto...] [anim] [vista]
# vista: f (frente), q (3/4), p (perfil), b (espalda)
const BaseBody := preload("res://game/base_body.gd")

const SETS := {
	"desnudo": {"p": [], "w": []},
	"t1": {"p": ["camisa_larga"], "w": []},
	"h_corto": {"p": ["pelo_corto", "camisa"], "w": []},
	"h_melena": {"p": ["pelo_melena", "camisa"], "w": []},
	"h_puntas": {"p": ["pelo_puntas", "camisa"], "w": []},
	"h_coleta": {"p": ["pelo_corto", "pelo_coleta_cola", "camisa"], "w": []},
	"h_yelmo": {"p": ["yelmo", "yelmo_cresta", "peto", "hombrera_l", "hombrera_r"], "w": []},
	"h_capucha": {"p": ["capucha", "camisa"], "w": []},
	"h_sombrero": {"p": ["pelo_melena", "camisa", "sombrero_mago_ala", "sombrero_mago_copa", "sombrero_mago_cinta"], "w": []},
	"t2": {"p": ["peto", "camisa_larga"], "w": []},
	"caballero": {"p": ["camisa_larga", "pantalon", "peto", "faldar", "brazales", "grebas", "guantes", "hombrera_l", "hombrera_r", "yelmo", "yelmo_cresta"],
		"c": {"tela": Color(0.2, 0.3, 0.6), "tela2": Color(0.3, 0.3, 0.38), "pelo": Color(0.95, 0.78, 0.4)}, "w": [["Knight", "1H_Sword"], ["Knight", "Round_Shield"]]},
	"mago": {"p": ["pelo_melena", "camisa_larga", "falda_larga", "cinturon", "botas", "sombrero_mago_ala", "sombrero_mago_copa", "sombrero_mago_cinta"],
		"c": {"tela": Color(0.35, 0.22, 0.6), "pelo": Color(0.2, 0.18, 0.25), "cuero": Color(0.35, 0.2, 0.12)}, "w": [["Mage", "2H_Staff"]]},
	"picaro": {"p": ["camisa_larga", "falda_corta", "pantalon", "botas", "cinturon", "guantes", "capucha"],
		"c": {"tela": Color(0.2, 0.42, 0.25), "tela2": Color(0.28, 0.22, 0.18), "pelo": Color(0.75, 0.3, 0.15)}, "w": [["Rogue_KK", "Knife"], ["Rogue_KK", "Knife_Offhand"]]},
	"barbaro": {"p": ["pelo_coleta_cola", "pelo_puntas", "chaleco", "pantalon", "botas", "cinturon", "brazales"],
		"c": {"tela2": Color(0.45, 0.3, 0.18), "pelo": Color(0.6, 0.25, 0.12), "metal": Color(0.5, 0.45, 0.4)}, "w": [["Barbarian", "2H_Axe"]]},
	"arquera": {"p": ["pelo_melena", "camisa", "falda_corta", "pantalon", "botas", "cinturon"],
		"c": {"tela": Color(0.75, 0.55, 0.2), "tela2": Color(0.3, 0.25, 0.2), "pelo": Color(0.95, 0.85, 0.6)}, "w": [["Rogue_KK", "2H_Crossbow"]]},
}

func _init():
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var g: String = a[1]
	var sets: PackedStringArray = a[2].split(",")
	var anim: String = a[3] if a.size() > 3 else "Idle"
	var views: String = a[4] if a.size() > 4 else "fqpb"
	var bg := ColorRect.new(); bg.color = Color(0.22, 0.17, 0.15); bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	var grid := GridContainer.new(); grid.columns = sets.size() if views.length() == 1 else views.length()
	root.add_child(grid)
	for s in sets:
		for v in views:
			var an := anim
			var vv := v
			var svc := SubViewportContainer.new(); svc.stretch = true
			svc.custom_minimum_size = Vector2(340, 520) if OS.get_environment("CLOSE") == "" else Vector2(340, 420)
			var vp := SubViewport.new(); vp.size = svc.custom_minimum_size
			vp.msaa_3d = Viewport.MSAA_4X
			vp.own_world_3d = true
			svc.add_child(vp); grid.add_child(svc)
			var rig: Node3D = (load("res://assets/characters/Barbarian.glb") as PackedScene).instantiate()
			vp.add_child(rig)
			for mi in rig.find_children("*", "MeshInstance3D", true, false):
				mi.get_parent().remove_child(mi); mi.free()
			var sk: Skeleton3D = rig.find_child("Skeleton3D", true, false)
			var st: Dictionary = SETS[s] if SETS.has(s) else {"p": s.split("+"), "w": [], "c": {"tela": Color(0.3, 0.35, 0.65), "pelo": Color(0.95, 0.75, 0.4)}}
			var skull: bool = "calavera_hueco" in st.p
			var cc: Dictionary = st.get("c", {})
			if skull:
				cc["piel"] = BaseBody.BONE
			BaseBody.dress(sk, g, st.p, cc, st.w, Callable(), [], not skull)
			var d: Vector3 = {"f": Vector3(0, 0, 1), "q": Vector3(0.7, 0, 1), "p": Vector3(1, 0, 0), "b": Vector3(-0.3, 0, -1)}[vv]
			rig.rotation.y = atan2(d.x, d.z)
			var ap: AnimationPlayer = rig.find_child("AnimationPlayer", true, false)
			var parts := an.split("@")
			if parts[0] == "REST":
				ap.stop(); sk.reset_bone_poses()
			else:
				ap.play(parts[0]); ap.seek((float(parts[1]) if parts.size() > 1 else 0.3) * ap.current_animation_length, true)
			ap.pause()
			var cam := Camera3D.new(); cam.fov = 30; vp.add_child(cam)
			if OS.get_environment("CLOSE") == "2":
				cam.look_at_from_position(Vector3(0, 1.0, 2.6), Vector3(0, 0.9, 0))
			elif OS.get_environment("CLOSE") != "":
				cam.look_at_from_position(Vector3(0, 1.85, 4.2), Vector3(0, 1.62, 0))
			else:
				cam.look_at_from_position(Vector3(0, 1.35, 6.0), Vector3(0, 1.08, 0))
			var l := DirectionalLight3D.new(); vp.add_child(l); l.rotation_degrees = Vector3(-50, 30, 0)
			var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.ambient_light_color = Color(0.6, 0.6, 0.6); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; vp.add_child(env)
			var lb := Label.new(); lb.text = "%s" % [s.split("+")[0]]; svc.add_child(lb)
	await create_timer(0.6).timeout
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
