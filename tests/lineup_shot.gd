extends SceneTree
# Render: los 12 personajes de cuerpo entero (2 filas x 6). Uso: -- <salida.png>
const MA := preload("res://game/model_actor.gd")
func _init():
	var out := "/tmp/lineup.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var bare := args.size() > 1 and args[1] == "sin"
	var bg := ColorRect.new(); bg.color = Color(0.22, 0.17, 0.15); bg.size = Vector2(1500, 900)
	root.add_child(bg)
	var grid := GridContainer.new(); grid.columns = 6
	root.add_child(grid)
	for c in ["roca","ascua","brisa","savia","bruma","trueno","furia","escarcha","espectro","hueso","aurora","jilguero"]:
		var svc := SubViewportContainer.new(); svc.stretch = true
		svc.custom_minimum_size = Vector2(250, 440)
		var vp := SubViewport.new(); vp.size = svc.custom_minimum_size
		vp.msaa_3d = Viewport.MSAA_4X
		svc.add_child(vp); grid.add_child(svc)
		var look := {}
		if bare:
			look = load("res://game/wardrobe.gd").get_loadout(c)
			for k in ["tocado", "adorno", "espalda", "hombros", "arma", "mano_izq"]:
				look[k] = "nada"
		var a = MA.make_stage(vp, c, "full", 1.0, look)
		var l := Label.new(); l.text = c.capitalize(); l.position = Vector2(10, 390)
		l.add_theme_font_size_override("font_size", 22)
		svc.add_child(l)
	await create_timer(1.2).timeout
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
