# Pruebas de la lógica de combate (sin gráficos):
#   godot --headless --path . -s res://tests/run_tests.gd
extends SceneTree

const Engine_ := preload("res://core/combat_engine.gd")
const AI := preload("res://core/ai.gd")
const Data := preload("res://core/data.gd")

var failures := 0
var usage := {}

func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FALLO: ", msg)

func _init() -> void:
	test_map()
	test_los_and_ranges()
	test_rules()
	test_new_mechanics()
	test_new_classes()
	test_surrender()
	test_twelve_classes()
	test_push_crates()
	if OS.get_environment("QUICK") == "": test_full_games()
	test_determinism_and_serialization()
	print("\n%s (%d fallos)" % ["OK" if failures == 0 else "HAY FALLOS", failures])
	quit(1 if failures > 0 else 0)

func new_game(teams: Array, seed_value: int):
	var e = Engine_.new()
	e.setup(teams, seed_value)
	e.apply({"type": "ready", "team": 0})
	e.apply({"type": "ready", "team": 1})
	return e

func test_map() -> void:
	var rows := Data.build_map_rows()
	print("Mapa %dx%d" % [rows[0].length(), rows.size()])
	for r in rows:
		print("  ", r)
	var e = Engine_.new()
	e.setup([["roca"], ["ascua"]], 1)
	check(e.state.starts[0].size() >= 3 and e.state.starts[1].size() >= 3, "casillas de inicio suficientes")

func test_los_and_ranges() -> void:
	var e = new_game([["ascua"], ["roca"]], 7)
	# Coloca unidades a mano en un pasillo y pone una roca en medio
	var a: Dictionary = e.unit(0)
	var b: Dictionary = e.unit(1)
	a.pos = Vector2i(1, 5); b.pos = Vector2i(4, 5)
	check(e.has_los(a.pos, b.pos), "visión libre en línea")
	e.state.brambles.append({"pos": Vector2i(2, 5), "turns": 5, "owner": 1})
	check(not e.has_los(a.pos, b.pos), "la zarza bloquea la visión")
	check(not (b.pos in e.target_cells(0, "chispa")), "sin visión no hay objetivo")
	e.state.brambles.clear()
	check(b.pos in e.target_cells(0, "chispa"), "con visión sí hay objetivo")

func test_rules() -> void:
	var e = new_game([["brisa"], ["roca"]], 3)
	var cur: int = e.current_unit_id()
	check(cur == 0, "Brisa (iniciativa 18) empieza")
	var u: Dictionary = e.unit(0)
	var r: Dictionary = e.apply({"type": "cast", "unit": 0, "ability": "flecha", "cell": e.unit(1).pos})
	check(not r.ok, "Flecha a 9+ casillas sin visión/alcance debe fallar: " + str(r.error))
	r = e.apply({"type": "cast", "unit": 0, "ability": "viento", "cell": u.pos})
	check(r.ok and u.mp == u.base_mp + 2 and u.ap == u.base_ap - 2, "Viento a favor da +2 PM")
	r = e.apply({"type": "cast", "unit": 0, "ability": "viento", "cell": u.pos})
	check(not r.ok, "Viento a favor en recarga")
	r = e.apply({"type": "end_turn", "unit": 1})
	check(not r.ok, "no se puede pasar el turno de otro")
	# Empuje contra obstáculo
	var t: Dictionary = e.unit(1)
	u.pos = Vector2i(1, 5); t.pos = Vector2i(2, 5)
	var hp0: int = t.hp
	e.state.brambles.append({"pos": Vector2i(3, 5), "turns": 5, "owner": 0})
	r = e.apply({"type": "cast", "unit": 0, "ability": "rafaga", "cell": t.pos})
	check(r.ok, "ráfaga adyacente: " + str(r.error))
	var collided := false
	for ev in r.events:
		if ev.t == "damage" and ev.source == "collision":
			collided = true
	check(collided and t.hp < hp0, "el choque contra una zarza hace daño")

func test_new_mechanics() -> void:
	var e = new_game([["ascua", "roca"], ["brisa", "savia"]], 5)
	var a: Dictionary = e.unit(0)
	var r_: Dictionary = e.unit(1)
	var b: Dictionary = e.unit(2)
	var s: Dictionary = e.unit(3)
	# Mapa despejado para probar con precisión
	for i in e.state.cells.size():
		e.state.cells[i] = "floor"
	e.state.obstacles = {}
	e.state.cells[2 * e.state.w + 6] = "crate"
	e.state.obstacles["6,2"] = 24
	a.pos = Vector2i(9, 9); r_.pos = Vector2i(1, 13); b.pos = Vector2i(12, 12); s.pos = Vector2i(18, 0)
	e.state.turn_idx = e.state.order.find(0)
	a.ap = 20
	# Diagonal: rayo oblicuo solo en diagonal
	var diag: Array = e.target_cells(0, "rayo_oblicuo")
	check(Vector2i(12, 12) in diag, "rayo oblicuo alcanza en diagonal")
	check(not (Vector2i(9, 12) in diag), "rayo oblicuo no alcanza en recta")
	var r: Dictionary = e.apply({"type": "cast", "unit": 0, "ability": "rayo_oblicuo", "cell": b.pos})
	check(r.ok and b.hp < b.max_hp, "rayo oblicuo daña: " + str(r.error))
	# Áreas orientadas: lengua de fuego (línea de 4 casillas) hacia el este
	var line: Array = e.area_cells("lengua_fuego", Vector2i(10, 9), a.pos)
	check(line == [Vector2i(10, 9), Vector2i(11, 9), Vector2i(12, 9), Vector2i(13, 9)], "línea orientada: %s" % [line])
	var cone: Array = e.area_cells("abanico", Vector2i(9, 8), a.pos)
	check(cone.size() == 9 and Vector2i(7, 6) in cone and Vector2i(11, 6) in cone, "cono hacia el norte: %s" % [cone])
	# Cajas: se pueden atacar y romper; luego se camina por ahí
	var crate := Vector2i(6, 2)
	check(e.cell_kind(crate) == "crate" and e.is_breakable(crate), "hay una caja rompible")
	check(not e.is_walkable(crate), "la caja bloquea el paso")
	a.pos = Vector2i(6, 4)
	b.pos = Vector2i(8, 4)
	var hits := 0
	while e.is_breakable(crate) and hits < 6:
		a.ap = 20
		a.casts_target = {}
		r = e.apply({"type": "cast", "unit": 0, "ability": "chispa", "cell": crate})
		check(r.ok, "chispa a la caja: " + str(r.error))
		hits += 1
	check(not e.is_breakable(crate) and e.is_walkable(crate), "la caja se rompe (%d golpes)" % hits)
	# Intercambio de posiciones
	var pa: Vector2i = a.pos
	var pb: Vector2i = b.pos
	a.ap = 20
	r = e.apply({"type": "cast", "unit": 0, "ability": "espejismo", "cell": b.pos})
	check(r.ok and a.pos == pb and b.pos == pa, "espejismo intercambia: " + str(r.error))
	# Escudo absorbe daño
	e.state.turn_idx = e.state.order.find(1)
	r_.ap = 20
	r_.pos = Vector2i(9, 10)
	r = e.apply({"type": "cast", "unit": 1, "ability": "egida", "cell": r_.pos})
	check(r.ok, "égida: " + str(r.error))
	var hp0: int = r_.hp
	e._deal_damage(r_, 10, 2, [])
	check(r_.hp == hp0, "el escudo absorbe 10 de daño")
	# Todo se puede romper: un árbol y un barril que explota
	e.state.cells[14 * e.state.w + 14] = "tree"
	e.state.obstacles["14,14"] = 40
	check(e.is_breakable(Vector2i(14, 14)), "los árboles se pueden romper")
	e.state.cells[3 * e.state.w + 20] = "barrel"
	e.state.obstacles["20,3"] = 16
	b.pos = Vector2i(21, 3)
	var bhp: int = b.hp
	var ev := []
	e._hit_obstacle(Vector2i(20, 3), 30, ev)
	check(e.cell_kind(Vector2i(20, 3)) == "floor" and b.hp < bhp, "el barril explota y daña al lado (%d -> %d)" % [bhp, b.hp])
	# Muro de piedra: 3 bloques perpendiculares
	r = e.apply({"type": "cast", "unit": 1, "ability": "muro_piedra", "cell": Vector2i(9, 12)})
	var stones := 0
	for br in e.state.brambles:
		if br.get("kind", "") == "stone":
			stones += 1
	check(r.ok and stones >= 2, "muro de piedra levanta bloques (%d) %s" % [stones, r.error])
	var wall_cell: Vector2i = e.state.brambles[e.state.brambles.size() - 1].pos
	e._hit_obstacle(wall_cell, 99, [])
	check(not e.is_breakable(wall_cell), "los muros de piedra también se rompen")
	# Serialización con obstáculos
	var e2 = Engine_.new()
	e2.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
	check(e2.state_hash() == e.state_hash() and not e2.is_breakable(crate), "serializa cajas y muros")

func test_push_crates() -> void:
	var e = new_game([["roca"], ["brisa"]], 4)
	var ro: Dictionary = e.unit(0)
	var bri: Dictionary = e.unit(1)
	for i in e.state.cells.size():
		e.state.cells[i] = "floor"
	e.state.obstacles = {}
	var W: int = e.state.w
	ro.pos = Vector2i(5, 5)
	bri.pos = Vector2i(5, 10)
	e.state.cells[6 * W + 5] = "crate"
	e.state.obstacles["5,6"] = Data.OBSTACLE_HP.crate
	e.state.turn_idx = e.state.order.find(0)
	ro.ap = 30
	# Golpe de escudo a una caja: no la rompe, la empuja 1
	var r: Dictionary = e.apply({"type": "cast", "unit": 0, "ability": "golpe_escudo", "cell": Vector2i(5, 6)})
	check(r.ok and e.cell_kind(Vector2i(5, 7)) == "crate" and e.cell_kind(Vector2i(5, 6)) == "floor", "golpe de escudo empuja la caja: " + str(r.error))
	# Brisa lanza la caja contra Roca con corriente (empuje 3): choca y le hace daño
	e.state.turn_idx = e.state.order.find(1)
	bri.ap = 30
	ro.pos = Vector2i(5, 4)
	bri.pos = Vector2i(5, 9)
	var hp0: int = ro.hp
	r = e.apply({"type": "cast", "unit": 1, "ability": "corriente", "cell": Vector2i(5, 7)})
	check(r.ok and ro.hp < hp0, "la caja empujada choca con Roca (%d -> %d) %s" % [hp0, ro.hp, r.error])
	# Barril al agua: se hunde
	e.state.cells[3 * W + 12] = "barrel"
	e.state.obstacles["12,3"] = Data.OBSTACLE_HP.barrel
	e.state.cells[5 * W + 12] = "void"
	ev = []
	e._push_obstacle(Vector2i(12, 3), Vector2i(0, 1), 3, ev)
	check(e.cell_kind(Vector2i(12, 3)) == "floor" and e.cell_kind(Vector2i(12, 4)) == "floor" and not e.state.obstacles.has("12,4"), "el barril cae al agua")

var ev := []

func test_twelve_classes() -> void:
	check(Data.CLASSES.size() == 12, "hay 12 clases")
	for c in Data.CLASSES:
		check(Data.CLASSES[c].abilities.size() == 12, "%s tiene 12 habilidades" % c)
		for a in Data.CLASSES[c].abilities:
			check(Data.ABILITIES.has(a), "existe la habilidad " + a)
	# Espectro: más daño de lejos
	var e = new_game([["espectro", "jilguero"], ["aurora", "hueso"]], 5)
	for i in e.state.cells.size():
		e.state.cells[i] = "floor"
	e.state.obstacles = {}
	var es: Dictionary = e.unit(0)
	var ji: Dictionary = e.unit(1)
	var au: Dictionary = e.unit(2)
	var hu: Dictionary = e.unit(3)
	es.pos = Vector2i(2, 2); ji.pos = Vector2i(3, 2); au.pos = Vector2i(2, 12); hu.pos = Vector2i(10, 10)
	check(e.far_bonus_pct({"far_bonus": 6}, es.pos, au.pos) == 36, "bonificación por distancia 6% x 6 casillas")
	e.state.turn_idx = e.state.order.find(0)
	es.ap = 30
	var hp0: int = au.hp
	var r: Dictionary = e.apply({"type": "cast", "unit": 0, "ability": "disparo_preciso", "cell": au.pos})
	check(r.ok and hp0 - au.hp >= 14, "disparo preciso de lejos hace más de 14 (%d) %s" % [hp0 - au.hp, r.error])
	# Jilguero inspira a Espectro: +2 PA en su próximo turno
	e.state.turn_idx = e.state.order.find(1)
	ji.ap = 30
	r = e.apply({"type": "cast", "unit": 1, "ability": "cancion_brio", "cell": es.pos})
	check(r.ok and has_status(es, "inspired"), "canción de brío inspira: " + str(r.error))
	ev = []
	e.state.turn_idx = e.state.order.find(0)
	e._begin_turn(ev)
	check(es.ap == es.base_ap + 2, "inspirado empieza con +2 PA (%d)" % es.ap)
	# Hueso coloca un barril y lo revienta con un chispazo
	e.state.turn_idx = e.state.order.find(3)
	hu.ap = 30
	r = e.apply({"type": "cast", "unit": 3, "ability": "colocar_barril", "cell": Vector2i(10, 8)})
	check(r.ok and e.cell_kind(Vector2i(10, 8)) == "barrel" and e.state.obstacles.has("10,8"), "colocar barril: " + str(r.error))
	check(not e.is_free(Vector2i(10, 8)), "el barril bloquea la casilla")
	r = e.apply({"type": "cast", "unit": 3, "ability": "chispazo", "cell": Vector2i(10, 8)})
	check(r.ok and e.cell_kind(Vector2i(10, 8)) == "floor", "el chispazo revienta el barril: " + str(r.error))
	r = e.apply({"type": "cast", "unit": 3, "ability": "polvorin", "cell": Vector2i(10, 7)})
	var n := 0
	for p in [Vector2i(10, 7), Vector2i(9, 7), Vector2i(11, 7), Vector2i(10, 6), Vector2i(10, 8)]:
		if e.cell_kind(p) == "barrel":
			n += 1
	check(r.ok and n == 5, "polvorín llena la cruz de barriles (%d)" % n)
	# Aurora purifica a Hueso
	e.state.turn_idx = e.state.order.find(2)
	au.ap = 30
	au.pos = Vector2i(9, 10)
	e._add_status(hu, "poison", 3, 4, 0, ev)
	e._add_status(hu, "rooted", 1, 2, 0, ev)
	e._add_status(hu, "might", 2, 10, 2, ev)
	r = e.apply({"type": "cast", "unit": 2, "ability": "purificar", "cell": hu.pos})
	check(r.ok and not has_status(hu, "poison") and not has_status(hu, "rooted") and has_status(hu, "might"), "purificar quita lo malo y deja lo bueno: " + str(r.error))

func has_status(u: Dictionary, id: String) -> bool:
	for s in u.statuses:
		if s.id == id:
			return true
	return false

func test_surrender() -> void:
	var e = new_game([["roca"], ["ascua"]], 3)
	var r: Dictionary = e.apply({"type": "surrender", "team": 0})
	check(r.ok and e.state.phase == "ended" and e.state.winner == 1, "rendirse da la victoria al rival")
	check(not e.apply({"type": "surrender", "team": 1}).ok, "no se puede rendir tras terminar")

func test_new_classes() -> void:
	var e = new_game([["bruma", "furia"], ["trueno", "escarcha"]], 9)
	var br: Dictionary = e.unit(0)
	var fu: Dictionary = e.unit(1)
	var tr: Dictionary = e.unit(2)
	var es: Dictionary = e.unit(3)
	for i in e.state.cells.size():
		e.state.cells[i] = "floor"
	e.state.obstacles = {}
	br.pos = Vector2i(5, 5); fu.pos = Vector2i(1, 1); tr.pos = Vector2i(8, 5); es.pos = Vector2i(20, 20)
	e.state.turn_idx = e.state.order.find(0)
	br.ap = 30
	# Paso sombrío: aparece a la espalda (lado opuesto)
	var r: Dictionary = e.apply({"type": "cast", "unit": 0, "ability": "paso_sombrio", "cell": tr.pos})
	check(r.ok and br.pos == Vector2i(9, 5), "paso sombrío a la espalda: %s %s" % [br.pos, r.error])
	# Veneno: daña al inicio de su turno
	r = e.apply({"type": "cast", "unit": 0, "ability": "daga_veneno", "cell": tr.pos})
	check(r.ok, "daga envenenada: " + str(r.error))
	var hp0: int = tr.hp
	var ev := []
	e.state.turn_idx = e.state.order.find(2)
	e._begin_turn(ev)
	check(tr.hp == hp0 - 6, "el veneno quita 6 al empezar el turno (%d -> %d)" % [hp0, tr.hp])
	# Helado: quita PA al empezar el turno
	tr.ap = 30
	e.state.turn_idx = e.state.order.find(3)
	es.ap = 20
	es.pos = Vector2i(9, 8)
	r = e.apply({"type": "cast", "unit": 3, "ability": "congelar", "cell": br.pos})
	check(r.ok, "congelar: " + str(r.error))
	e.state.turn_idx = e.state.order.find(0)
	e._begin_turn([])
	check(br.ap == br.base_ap - 2, "helado quita 2 PA (%d)" % br.ap)
	# Sed de sangre: cura al lanzador
	e.state.turn_idx = e.state.order.find(1)
	fu.ap = 20
	fu.pos = Vector2i(9, 4)
	fu.hp = 60
	r = e.apply({"type": "cast", "unit": 1, "ability": "sed_sangre", "cell": tr.pos})
	check(r.ok and fu.hp > 60, "sed de sangre cura al lanzador (%d) %s" % [fu.hp, r.error])
	# Hielo: bloque rompible
	e.state.turn_idx = e.state.order.find(3)
	es.ap = 20
	es.cooldowns = {}
	r = e.apply({"type": "cast", "unit": 3, "ability": "bloque_hielo", "cell": Vector2i(12, 8)})
	check(r.ok and e.is_breakable(Vector2i(12, 8)) and not e.is_walkable(Vector2i(12, 8)), "bloque de hielo: " + str(r.error))
	# Invisibilidad: no se la puede señalar; su ataque hace +50% y la revela
	e.state.turn_idx = e.state.order.find(0)
	br.ap = 30
	br.cooldowns = {}
	r = e.apply({"type": "cast", "unit": 0, "ability": "desvanecerse", "cell": br.pos})
	check(r.ok and e.is_stealthed(br), "desvanecerse la vuelve invisible: " + str(r.error))
	tr.ap = 30
	tr.cooldowns = {}
	check(e.cast_error(2, "palma", br.pos, tr.pos) == "objetivo invisible", "no se puede atacar a una unidad invisible: " + e.cast_error(2, "palma", br.pos, tr.pos))
	check(Engine_._out_mult(br) == 150, "ataque desde la sombra +50%%: %d" % Engine_._out_mult(br))
	tr.hp = tr.max_hp
	r = e.apply({"type": "cast", "unit": 0, "ability": "punalada", "cell": tr.pos})
	check(r.ok and not e.is_stealthed(br) and tr.max_hp - tr.hp >= 18, "emboscada: %d de daño y se revela %s" % [tr.max_hp - tr.hp, r.error])
	# Moverse a través de alguien invisible: se tropieza, se para y lo descubre
	e.state.turn_idx = e.state.order.find(0)
	br.cooldowns = {}
	br.ap = 30
	e.apply({"type": "cast", "unit": 0, "ability": "desvanecerse", "cell": br.pos})
	e.state.turn_idx = e.state.order.find(3)
	es.mp = 10
	fu.pos = Vector2i(1, 1)
	tr.pos = Vector2i(15, 15)
	es.pos = br.pos + Vector2i(0, 3)
	for yy in range(br.pos.y - 3, br.pos.y + 3):
		e.state.cells[yy * e.state.w + br.pos.x - 1] = "rock"
		e.state.cells[yy * e.state.w + br.pos.x + 1] = "rock"
	var reach: Dictionary = e.reachable(3)
	check(reach.has(br.pos), "el enemigo invisible no bloquea el cálculo de movimiento")
	r = e.apply({"type": "move", "unit": 3, "cell": br.pos + Vector2i(0, -2)})
	check(r.ok and not e.is_stealthed(br) and es.pos != br.pos and es.pos != br.pos + Vector2i(0, -1), "tropieza y la descubre: %s %s" % [es.pos, r.error])
	for yy in range(br.pos.y - 4, br.pos.y + 4):
		for xx in [br.pos.x - 1, br.pos.x + 1]:
			e.state.cells[yy * e.state.w + xx] = "floor"
	tr.pos = br.pos + Vector2i(1, 0)
	e.state.turn_idx = e.state.order.find(0)
	# Remate: doble daño con poca vida
	tr.hp = 20
	tr.statuses = []
	r = e.apply({"type": "cast", "unit": 0, "ability": "golpe_gracia", "cell": tr.pos})
	check(r.ok and not tr.alive, "golpe de gracia remata (vida %d) %s" % [tr.hp, r.error])
	# Cada clase: 12 habilidades existentes
	for c in Data.CLASSES:
		var abs: Array = Data.CLASSES[c].abilities
		check(abs.size() == 12, "%s tiene 12 habilidades" % c)
		for a in abs:
			check(Data.ABILITIES.has(a), "existe la habilidad " + a)

func play_ai_game(seed_value: int, teams: Array, snapshot_at := -1):
	var e = new_game(teams, seed_value)
	var ai = AI.new()
	var steps := 0
	var snap = null
	while e.state.phase == "battle" and steps < 3000:
		var uid: int = e.current_unit_id()
		var act: Dictionary = ai.next_action(e, uid)
		if act.type == "cast":
			usage[act.ability] = int(usage.get(act.ability, 0)) + 1
		var r: Dictionary = e.apply(act)
		if not r.ok:
			# Una acción ilegal de la IA es un error; pasamos turno para no colgar
			failures += 1
			printerr("IA propuso acción ilegal: ", act, " -> ", r.error)
			e.apply({"type": "end_turn", "unit": uid})
		steps += 1
		if steps == snapshot_at:
			snap = JSON.stringify(e.to_dict())
	return {"engine": e, "steps": steps, "snap": snap}

func test_full_games() -> void:
	var ids := Data.CLASSES.keys()
	var wins := [0, 0]
	var rounds := 0
	var t0 := Time.get_ticks_msec()
	for g in 60:
		seed(g * 7919 + 13)
		var t1 := ids.duplicate(); t1.shuffle()
		var t2 := ids.duplicate(); t2.shuffle()
		var res = play_ai_game(1000 + g, [t1.slice(0, 3), t2.slice(0, 3)])
		var e = res.engine
		check(e.state.phase == "ended", "la partida %d termina (pasos %d, ronda %d)" % [g, res.steps, e.state.round])
		if e.state.round > 25:
			print("  partida larga %d: %s vivos %s" % [g, [t1.slice(0, 3), t2.slice(0, 3)], e.state.units.filter(func(u): return u.alive).map(func(u): return [u.cls, u.team, u.hp, u.pos])])
		if e.state.winner >= 0:
			wins[e.state.winner] += 1
		rounds += e.state.round
	var unused := []
	for ab in Data.ABILITIES:
		if not usage.has(ab):
			unused.append(ab)
	print("Uso de habilidades: ", usage)
	print("Sin usar por la IA: ", unused)
	print("60 partidas IA vs IA: victorias %s, rondas medias %.1f, %d ms" % [wins, rounds / 60.0, Time.get_ticks_msec() - t0])

func test_determinism_and_serialization() -> void:
	var teams := [["roca", "ascua", "savia"], ["brisa", "ascua", "roca"]]
	var a = play_ai_game(42, teams, 40)
	var b = play_ai_game(42, teams)
	check(a.engine.state_hash() == b.engine.state_hash(), "misma semilla => mismo resultado")
	# Reanudar desde una instantánea JSON debe dar el mismo final
	var e = Engine_.new()
	e.from_dict(JSON.parse_string(a.snap))
	var ai = AI.new()
	var steps := 0
	while e.state.phase == "battle" and steps < 3000:
		e.apply(ai.next_action(e, e.current_unit_id()))
		steps += 1
	check(e.state_hash() == a.engine.state_hash(), "reanudar desde JSON reproduce la partida")
	print("Determinismo y serialización comprobados (ganador %d, ronda %d)" % [a.engine.state.winner, a.engine.state.round])
