extends SceneTree
# Cuerpo entero grande, de frente, 3/4, perfil y espalda. Uso: -- <salida.png> clase [clase...] [sin]
const MA := preload("res://game/model_actor.gd")
const W := preload("res://game/wardrobe.gd")
func _init():
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var bare := "sin" in args
	var bg := ColorRect.new(); bg.color = Color(0.22, 0.17, 0.15); bg.size = Vector2(1600, 2000)
	root.add_child(bg)
	var grid := GridContainer.new(); grid.columns = 4
	root.add_child(grid)
	for c in args.slice(1):
		if c == "sin":
			continue
		for dir in [Vector3(0, 0, 1), Vector3(0.7, 0, 1), Vector3(1, 0, 0), Vector3(-0.4, 0, -1)]:
			var svc := SubViewportContainer.new(); svc.stretch = true
			svc.custom_minimum_size = Vector2(380, 560)
			var vp := SubViewport.new(); vp.size = svc.custom_minimum_size
			vp.msaa_3d = Viewport.MSAA_4X
			svc.add_child(vp); grid.add_child(svc)
			var look: Dictionary = W.get_loadout(c)
			if bare:
				for k in ["tocado", "adorno", "espalda", "hombros", "arma", "mano_izq"]:
					look[k] = "nada"
			var a = MA.make_stage(vp, c, "full", 1.0, look)
			a.face_dir(dir, true)
	await create_timer(1.2).timeout
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
