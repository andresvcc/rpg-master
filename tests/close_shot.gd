extends SceneTree
# Primer plano grande de varias caras con pelo y ojos. Uso: -- <salida.png> cara:pelo:ojos ...
const MA := preload("res://game/model_actor.gd")
const W := preload("res://game/wardrobe.gd")
func _init():
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var bg := ColorRect.new(); bg.color = Color(0.3, 0.25, 0.22); bg.size = Vector2(1600, 1600)
	root.add_child(bg)
	var grid := GridContainer.new(); grid.columns = 4
	root.add_child(grid)
	for spec in a.slice(1):
		var p: PackedStringArray = spec.split(":")
		var dirs := [Vector3(0, 0, 1), Vector3(0.6, 0, 1), Vector3(1, 0, 0), Vector3(-0.5, 0, -1)]
		var cls := "roca"
		if p.size() == 1:
			cls = p[0]
			dirs = [Vector3(0, 0, 1), Vector3(0.6, 0, 1)]
		for dir in dirs:
			var look := {}
			if p.size() == 1:
				look = W.get_loadout(cls)
			else:
				var it: Dictionary = W.item("cara", p[0])
				look = {"raza": it.get("raza", "humano"), "genero": it.get("genero", "masculino"), "cara": p[0], "pelo": p[1], "ojos": p[2], "colores": "original", "tocado": "nada", "adorno": "nada"}
			var svc := SubViewportContainer.new(); svc.stretch = true
			svc.custom_minimum_size = Vector2(380, 380)
			var vp := SubViewport.new(); vp.size = svc.custom_minimum_size
			vp.msaa_3d = Viewport.MSAA_4X
			svc.add_child(vp); grid.add_child(svc)
			var actor = MA.make_stage(vp, cls, "bust", 1.0, look)
			actor.face_dir(dir, true)
	await create_timer(0.4).timeout
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
