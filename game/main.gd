# Flujo principal: selección de personajes -> combate -> selección...
# Argumentos de usuario (después de "--"):
#   --shots=<carpeta>  juega IA contra IA y guarda capturas automáticamente
#   --seed=<n>         semilla fija para el combate
extends Node

const SelectScreen := preload("res://game/select_screen.gd")
const Battle := preload("res://game/battle.gd")

var current: Node
var shots_dir := ""
var fixed_seed := -1

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
			DirAccess.make_dir_recursive_absolute(shots_dir)
		elif a.begins_with("--seed="):
			fixed_seed = int(a.substr(7))
	_show_select()

func _show_select() -> void:
	if current:
		current.queue_free()
	var s = SelectScreen.new()
	add_child(s)
	current = s
	s.start_battle.connect(_start_battle)
	if shots_dir != "":
		_auto_demo(s)

func _auto_demo(s) -> void:
	s.auto_pick(["roca", "ascua", "savia"])
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir + "/01_seleccion.png")
	print("captura: ", shots_dir + "/01_seleccion.png")
	var seed_value := fixed_seed if fixed_seed >= 0 else 2024
	_start_battle({"teams": [["roca", "ascua", "savia"], ["brisa", "ascua", "roca"]], "controllers": ["ai", "ai"], "seed": seed_value})

func _start_battle(config: Dictionary) -> void:
	if fixed_seed >= 0:
		config.seed = fixed_seed
	config.shots_dir = shots_dir
	if current:
		current.queue_free()
	var b = Battle.new()
	add_child(b)
	current = b
	b.finished.connect(_show_select)
	b.start(config)
