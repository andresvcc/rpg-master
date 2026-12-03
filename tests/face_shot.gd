extends SceneTree
# Primeros planos de todas las caras: de frente, 3/4 y perfil. Uso: -- <salida.png> [pelo]
const MA := preload("res://game/model_actor.gd")
const W := preload("res://game/wardrobe.gd")
func _init():
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var hair: bool = a.size() > 1 and a[1] == "pelo"
	var bg := ColorRect.new(); bg.color = Color(0.3, 0.25, 0.22); bg.size = Vector2(1600, 1000)
	root.add_child(bg)
	var grid := GridContainer.new(); grid.columns = 6
	root.add_child(grid)
	var hairs := {"caballero": "rubio", "mago": "negro", "barbaro": "barba", "dama": "rubio", "maga": "negro", "picara": "melena", "barbara": "rubio"}
	for it in W.ITEMS.cara:
		for dir in [Vector3(0, 0, 1), Vector3(0.7, 0, 1), Vector3(1, 0, 0)]:
			var look := {"raza": it.get("raza", "humano"), "genero": it.get("genero", "masculino"), "cara": it.id, "pelo": hairs.get(it.id, "nada") if hair else "nada", "colores": "original"}
			if it.get("raza", "") == "esqueleto":
				look.torso = "huesos_guerrero"
			var svc := SubViewportContainer.new(); svc.stretch = true
			svc.custom_minimum_size = Vector2(240, 240)
			var vp := SubViewport.new(); vp.size = svc.custom_minimum_size
			vp.msaa_3d = Viewport.MSAA_4X
			svc.add_child(vp); grid.add_child(svc)
			var actor = MA.make_stage(vp, "roca", "bust", 1.0, look)
			actor.face_dir(dir, true)
			if dir.z == 1 and dir.x == 0:
				var lb := Label.new(); lb.text = it.name; lb.position = Vector2(4, 214)
				lb.add_theme_font_size_override("font_size", 15)
				svc.add_child(lb)
	await create_timer(0.4).timeout
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
