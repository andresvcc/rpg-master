extends SceneTree
# Bases masculina y femenina sin equipo, 4 vistas. Uso: -- <salida.png> torso
const MA := preload("res://game/model_actor.gd")
func _init():
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var torso: String = args[1] if args.size() > 1 else "jubon"
	var bg := ColorRect.new(); bg.color = Color(0.22, 0.17, 0.15); bg.size = Vector2(1600, 1600)
	root.add_child(bg)
	var grid := GridContainer.new(); grid.columns = 4
	root.add_child(grid)
	var looks := [
		{"raza": "humano", "genero": "masculino", "cara": "caballero", "ojos": "azul", "pelo": "rubio"},
		{"raza": "humano", "genero": "femenino", "cara": "picara", "ojos": "verde", "pelo": "melena"},
	]
	for lk in looks:
		for k in ["tocado", "adorno", "espalda", "hombros", "arma", "mano_izq"]:
			lk[k] = "nada"
		lk.torso = torso; lk.brazos = torso; lk.piernas = torso; lk.colores = "original"
		for dir in [Vector3(0, 0, 1), Vector3(0.7, 0, 1), Vector3(1, 0, 0), Vector3(-0.4, 0, -1)]:
			var svc := SubViewportContainer.new(); svc.stretch = true
			svc.custom_minimum_size = Vector2(380, 600)
			var vp := SubViewport.new(); vp.size = svc.custom_minimum_size
			vp.msaa_3d = Viewport.MSAA_4X
			svc.add_child(vp); grid.add_child(svc)
			var a = MA.make_stage(vp, "brisa", "full", 1.0, lk)
			a.face_dir(dir, true)
	await create_timer(1.2).timeout
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
