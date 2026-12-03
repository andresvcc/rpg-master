extends SceneTree
# Muestra de combinaciones libres del vestuario. Uso: -- <salida.png>
const MA := preload("res://game/model_actor.gd")
const LOOKS := [
	["Esqueleto con armadura", "roca", {"raza": "esqueleto", "cara": "craneo_guerrero", "torso": "armadura", "brazos": "armadura", "piernas": "armadura", "tocado": "yelmo", "adorno": "penacho", "espalda": "capa_larga", "arma": "espada", "mano_izq": "escudo_torre", "colores": "carmesi"}],
	["Esqueleto con túnica", "ascua", {"raza": "esqueleto", "genero": "femenino", "cara": "calavera_mago", "torso": "tunica", "brazos": "tunica", "piernas": "tunica", "tocado": "sombrero_mago", "arma": "baston", "mano_izq": "libro", "colores": "violeta"}],
	["Humana con arma de hueso", "furia", {"raza": "humano", "genero": "femenino", "cara": "barbara", "pelo": "cresta", "torso": "pieles", "brazos": "pieles", "piernas": "pieles", "hombros": "pinchos", "arma": "hacha_hueso", "mano_izq": "escudo_hueso_grande", "colores": "ceniza"}],
	["Mismo traje, él", "brisa", {"raza": "humano", "genero": "masculino", "cara": "caballero", "pelo": "negro", "torso": "jubon", "brazos": "jubon", "piernas": "jubon", "tocado": "tricornio", "espalda": "carcaj", "arma": "ballesta", "colores": "azur"}],
	["Mismo traje, ella", "brisa", {"raza": "humano", "genero": "femenino", "cara": "dama", "pelo": "trenzas", "torso": "jubon", "brazos": "jubon", "piernas": "jubon", "tocado": "tricornio", "espalda": "carcaj", "arma": "ballesta", "colores": "azur"}],
	["Mezcla de piezas", "jilguero", {"raza": "humano", "genero": "masculino", "cara": "mago", "pelo": "mono", "torso": "armadura", "brazos": "pieles", "piernas": "tunica", "tocado": "cinta", "espalda": "alas", "hombros": "oro", "arma": "mandoble", "colores": "jade"}],
]
func _init():
	var out := "/tmp/mix.png"
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var bg := ColorRect.new(); bg.color = Color(0.22, 0.17, 0.15); bg.size = Vector2(1600, 900)
	root.add_child(bg)
	var grid := GridContainer.new(); grid.columns = 3
	root.add_child(grid)
	for l in LOOKS:
		var svc := SubViewportContainer.new(); svc.stretch = true
		svc.custom_minimum_size = Vector2(300, 410)
		var vp := SubViewport.new(); vp.size = svc.custom_minimum_size
		vp.msaa_3d = Viewport.MSAA_4X
		svc.add_child(vp); grid.add_child(svc)
		MA.make_stage(vp, l[1], "full", 1.0, l[2])
		var lb := Label.new(); lb.text = l[0]; lb.position = Vector2(10, 380)
		lb.add_theme_font_size_override("font_size", 18)
		svc.add_child(lb)
	await create_timer(1.2).timeout
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
