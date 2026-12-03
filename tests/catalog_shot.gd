extends SceneTree
# Catálogo: cada pieza de un hueco puesta sobre el mismo personaje. Uso: -- <salida.png> <hueco> <clase>
const MA := preload("res://game/model_actor.gd")
const W := preload("res://game/wardrobe.gd")
func _init():
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]; var slot: String = a[1]; var cls: String = a[2]
	var bg := ColorRect.new(); bg.color = Color(0.22, 0.17, 0.15); bg.size = Vector2(1600, 900)
	root.add_child(bg)
	var grid := GridContainer.new(); grid.columns = 6
	root.add_child(grid)
	var base_look := W.get_loadout(cls)
	for k in ["tocado", "adorno", "espalda", "hombros", "arma", "mano_izq"]:
		base_look[k] = "nada"
	var items: Array = W.ITEMS[slot].filter(func(it): return it.id != "nada")
	for it in items.slice(0, 18):
		var look := base_look.duplicate(); look[slot] = it.id
		for tag in ["raza", "genero"]:
			if it.has(tag):
				look[tag] = it[tag]
		if slot == "cara":
			look["pelo"] = "nada"
			if it.get("raza", "") == "esqueleto":
				look["torso"] = "huesos_guerrero"; look["brazos"] = "huesos_guerrero"; look["piernas"] = "huesos_guerrero"
		var svc := SubViewportContainer.new(); svc.stretch = true
		svc.custom_minimum_size = Vector2(250, 270)
		var vp := SubViewport.new(); vp.size = svc.custom_minimum_size
		vp.msaa_3d = Viewport.MSAA_4X
		svc.add_child(vp); grid.add_child(svc)
		MA.make_stage(vp, cls, "full", 1.0, look)
		var lb := Label.new(); lb.text = it.name; lb.position = Vector2(8, 242)
		lb.add_theme_font_size_override("font_size", 17)
		svc.add_child(lb)
	await create_timer(1.2).timeout
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
