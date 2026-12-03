# Capturas de cerca de la barra de habilidades en sus distintos estados.
extends SceneTree
var b
func _init():
	await process_frame
	var out := "/tmp/bar"
	DirAccess.make_dir_recursive_absolute(out)
	b = load("res://game/battle.gd").new()
	root.add_child(b)
	b.start({"teams": [["roca", "ascua", "savia"], ["brisa", "ascua", "roca"]], "controllers": ["human", "human"], "seed": 7})
	await create_timer(0.5).timeout
	b._on_ready(); b._on_ready()
	await create_timer(2.5).timeout
	var uid = b.eng.current_unit_id()   # Brisa
	var u = b.eng.unit(uid)
	var slots = b.hud.ability_buttons
	# 1) normal + encima de la 1
	slots["flecha"].hover = true; slots["flecha"]._lift(); b.hud._on_slot_hover(slots["flecha"], true)
	await _shot(out + "/1_normal_hover.png")
	b.hud._on_slot_hover(slots["flecha"], false); slots["flecha"].hover = false; slots["flecha"]._lift()
	# 2) seleccionada (apuntando con ráfaga)
	b._on_ability_pressed("rafaga")
	await _shot(out + "/2_seleccionada.png")
	b._cancel()
	# 3) recarga + límite + sin PA, con ficha explicando el motivo
	u.cooldowns["viento"] = 2
	u.casts_turn["rafaga"] = 1
	u.ap = 2
	b._refresh_human()
	slots["flecha"].hover = true; slots["flecha"]._lift(); b.hud._on_slot_hover(slots["flecha"], true)
	await _shot(out + "/3_estados.png")
	b.hud._on_slot_hover(slots["flecha"], false); slots["flecha"].hover = false; slots["flecha"]._lift()
	# 4) turno de la IA (bloqueada)
	b.hud.update_bar(b.eng, uid, false, "")
	await _shot(out + "/4_bloqueada.png")
	quit()
func _shot(p):
	await create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	img.save_png(p)
	print("shot ", p)
