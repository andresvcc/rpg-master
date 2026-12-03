# IA sencilla y determinista. Solo lee el motor y propone la siguiente acción;
# no modifica el estado, así que sirve igual en cliente o en servidor.
extends RefCounted

const Data := preload("res://core/data.gd")

const PREFERRED_RANGE := {"roca": 1, "ascua": 4, "brisa": 6, "savia": 4,
	"bruma": 1, "trueno": 1, "furia": 1, "escarcha": 5,
	"espectro": 7, "hueso": 2, "aurora": 1, "jilguero": 4}
## Clases cuerpo a cuerpo: buscan el contacto en vez de huir de él.
const MELEE := ["roca", "furia", "trueno", "bruma", "aurora", "hueso"]

func next_action(eng, uid: int) -> Dictionary:
	var u: Dictionary = eng.unit(uid)
	# 1) Mejor lanzamiento desde la posición actual
	var best := _best_cast(eng, uid, u.pos)
	if best.score > 0.5:
		return {"type": "cast", "unit": uid, "ability": best.ability, "cell": best.cell}
	# 2) Moverse a una casilla desde la que se pueda lanzar algo bueno
	if u.mp > 0:
		var reach: Dictionary = eng.reachable(uid)
		var best_cell = null
		var best_score := 0.5
		var cells := reach.keys()
		cells.sort()  # orden estable => determinista
		for c in cells:
			if c == u.pos:
				continue
			var b := _best_cast(eng, uid, c)
			var s: float = b.score - reach[c].cost * 0.3 + _position_score(eng, u, c) * 0.2
			if b.score > 0.5 and s > best_score:
				best_score = s
				best_cell = c
		if best_cell != null:
			return {"type": "move", "unit": uid, "cell": best_cell}
		# 3) Recolocarse: acercarse o mantener distancia según el rol
		var cur := _position_score(eng, u, u.pos)
		var pos_cell = null
		var pos_best := cur + 0.01
		for c in cells:
			var s: float = _position_score(eng, u, c) - reach[c].cost * 0.01
			if s > pos_best:
				pos_best = s
				pos_cell = c
		if pos_cell != null and pos_cell != u.pos:
			return {"type": "move", "unit": uid, "cell": pos_cell}
	# 4) Atascado: abrir paso rompiendo obstáculos que estorban
	var brk := _best_cast(eng, uid, u.pos, true)
	if brk.score > 0.5:
		return {"type": "cast", "unit": uid, "ability": brk.ability, "cell": brk.cell}
	return {"type": "end_turn", "unit": uid}

func _position_score(eng, u: Dictionary, c: Vector2i) -> float:
	var nearest := 999
	for e in eng.living(1 - u.team):
		if eng.is_stealthed(e):
			continue
		nearest = mini(nearest, eng.dist(c, e.pos))
	if nearest == 999:
		return 0.0
	var ideal: int = PREFERRED_RANGE.get(u.cls, 3)
	if u.hp < u.max_hp * 0.35 and not (u.cls in ["roca", "furia", "aurora"]):
		ideal += 2
	# Con el paso de las rondas, todos se vuelven más agresivos (evita tablas eternas)
	ideal = maxi(1, ideal - maxi(0, int(eng.state.round) - 12) / 3)
	return -absf(nearest - ideal)

func _best_cast(eng, uid: int, origin: Vector2i, break_obstacles := false) -> Dictionary:
	var u: Dictionary = eng.unit(uid)
	var best := {"score": 0.0, "ability": "", "cell": origin}
	for ab_id in Data.CLASSES[u.cls].abilities:
		var ab: Dictionary = Data.ABILITIES[ab_id]
		if u.ap < ab.ap or int(u.cooldowns.get(ab_id, 0)) > 0:
			continue
		if not break_obstacles and not _anyone_near(eng, ab, origin):
			continue
		for cell in eng.target_cells(uid, ab_id, origin):
			if eng.cast_error(uid, ab_id, cell, origin, true) != "":
				continue
			var s := _score(eng, u, ab_id, ab, cell, origin, break_obstacles)
			if s > best.score:
				best = {"score": s, "ability": ab_id, "cell": cell}
	return best

## Poda rápida: ¿hay alguna unidad (o barril) al alcance posible de la habilidad?
func _anyone_near(eng, ab: Dictionary, origin: Vector2i) -> bool:
	if ab.target == "self" and not ab.has("area"):
		return true
	var reach: int = ab.range[1] * (2 if ab.get("cast", "any") in ["diag", "star"] else 1)
	if ab.has("area"):
		reach += int(ab.area.get("r", 1)) * 2
	reach += 2
	for t in eng.state.units:
		if t.alive and eng.dist(origin, t.pos) <= reach:
			return true
	return false

func _score(eng, u: Dictionary, ab_id: String, ab: Dictionary, cell: Vector2i, origin: Vector2i, break_obstacles := false) -> float:
	var score := 0.0
	var enemies_near := 99
	var nearest_enemy = null
	for e in eng.living(1 - u.team):
		if eng.is_stealthed(e):
			continue
		var d: int = eng.dist(origin, e.pos)
		if d < enemies_near:
			enemies_near = d
			nearest_enemy = e
	var affects: String = ab.get("affects", "all")
	var self_area: bool = ab.has("area") and (ab.target == "self" or eng._is_dash(ab))
	var area: Array = eng.area_cells(ab_id, cell, origin)
	var targets := []
	for p in area:
		var id: int = u.id if p == origin else eng.unit_at(p, u.id)
		if id == -1 or (self_area and id == u.id):
			continue
		var t: Dictionary = eng.unit(id)
		# la IA no "ve" a los enemigos invisibles
		if t.team != u.team and eng.is_stealthed(t):
			continue
		if affects == "enemies" and t.team != 1 - u.team:
			continue
		if affects == "allies" and t.team != u.team:
			continue
		targets.append(t)
	var tgt: Dictionary = {}
	var tid: int = u.id if cell == origin else eng.unit_at(cell, u.id)
	if tid != -1:
		tgt = eng.unit(tid)
	for eff in ab.effects:
		match eff.type:
			"damage", "drain":
				if eff.type == "drain" and u.hp < u.max_hp * 0.8:
					score += minf((eff.min + eff.max) * 0.25, u.max_hp - u.hp) * 0.6
				for t in targets:
					var avg: float = (eff.min + eff.max) * 0.5 * _dmg_mult(t) * eng._out_mult(u) / 100.0
					avg *= (100 + eng.far_bonus_pct(eff, origin, t.pos)) / 100.0
					if eff.has("execute") and t.hp * 100 <= t.max_hp * int(eff.execute):
						avg *= 2.0
					if t.team == u.team:
						score -= avg * 1.8
					else:
						score += minf(avg, t.hp)
						if avg >= t.hp:
							score += 30.0
				var dmg_obs: float = (eff.min + eff.max) * 0.5 * eff.get("obstacle_mult", 1)
				var pusher: bool = eng.has_push(ab)
				for p in area:
					if not eng.is_breakable(p) or (pusher and eng.is_pushable(p)):
						continue
					# Barril que va a explotar: cuenta el daño a los que tiene al lado
					if eng.cell_kind(p) == "barrel" and dmg_obs >= eng.obstacle_hp(p):
						for e in eng.state.units:
							if e.alive and e.pos != p and maxi(absi(e.pos.x - p.x), absi(e.pos.y - p.y)) <= 1:
								score += 9.0 if e.team != u.team else -14.0
					# Romper obstáculos que estorban el camino hacia el enemigo
					elif break_obstacles and targets.is_empty() and nearest_enemy != null:
						if eng.dist(p, nearest_enemy.pos) < enemies_near and enemies_near > 3:
							score += 0.6 + (2.0 if dmg_obs >= eng.obstacle_hp(p) else dmg_obs / 30.0)
			"heal":
				for t in targets:
					if t.team == u.team:
						var missing: int = t.max_hp - t.hp
						if missing > 10:
							score += minf((eff.min + eff.max) * 0.5, missing) * 1.1
			"status":
				for t in targets:
					var enemy: bool = t.team != u.team
					if _has_status(t, eff.id):
						continue
					match eff.id:
						"burn", "poison": score += (eff.value * eff.turns * 0.7) if enemy else -12.0
						"chill": score += 9.0 if enemy else -9.0
						"stealth":
							# invisible antes de lanzarse sobre alguien (y si no, para esconderse)
							if not enemy:
								score += 14.0 if enemies_near >= 2 and enemies_near <= u.mp + 6 else 4.0
						"rooted": score += 8.0 if enemy else -8.0
						"weak": score += 9.0 if enemy and eng.dist(t.pos, origin) <= 6 else 0.0
						"marked": score += 9.0 if enemy and eng.living(u.team).size() > 1 else 0.0
						"guard": score += 10.0 if enemies_near <= 3 else 0.0
						"might": score += 10.0 if enemies_near <= 7 and u.ap - ab.ap >= 3 else 0.0
						"shield", "regen":
							if not enemy and _threat(eng, t) <= 4:
								var hurt: bool = t.hp < t.max_hp * 0.7
								score += (eff.value * 0.5 if eff.id == "shield" else eff.value * 1.2) + (6.0 if hurt else 0.0)
						"inspired":
							if not enemy and t.id != u.id:
								score += 9.0
						"haste":
							if not enemy and t.id != u.id and _threat(eng, t) > 4:
								score += 5.0
			"push":
				# Lanzar una caja o un barril contra un enemigo
				for p in area:
					if not eng.is_pushable(p):
						continue
					var src: Vector2i = cell if eff.get("from", "caster") == "center" else origin
					if p == src:
						continue
					var d: Vector2i = eng.dir8(src, p)
					var q: Vector2i = p + d
					for i in int(eff.dist) + 1:
						var hid: int = eng.unit_at(q)
						if hid != -1:
							var ht: Dictionary = eng.unit(hid)
							if not (ht.team != u.team and eng.is_stealthed(ht)):
								score += (8.0 + (6.0 if eng.cell_kind(p) == "barrel" else 0.0)) * (1.0 if ht.team != u.team else -1.5)
							break
						if not eng.is_free(q):
							break
						q += d
				for t in targets:
					if t.team != u.team:
						score += 2.0
						if not (u.cls in MELEE) and eng.dist(t.pos, origin) <= 2:
							score += 4.0
			"pull":
				for t in targets:
					if t.team != u.team and u.cls in MELEE and u.ap - ab.ap >= 3:
						score += 7.0
					elif t.team != u.team and ab.area.shape != "single" if ab.has("area") else false:
						score += 2.0
			"mp":
				score += 4.0 if enemies_near > u.mp + 5 else 0.0
			"swap":
				if tgt.is_empty():
					continue
				if tgt.team == u.team:
					# Roca se cambia por un aliado herido y amenazado
					if u.cls == "roca" and tgt.hp < tgt.max_hp * 0.5 and _threat(eng, tgt) <= 2:
						score += 16.0
				elif not (u.cls in MELEE) and enemies_near <= 1:
					score += 3.0
			"retreat":
				if enemies_near <= 2:
					score += 6.0
			"teleport", "dash":
				if targets.is_empty() and not (u.cls in MELEE):
					# Huida: saltar lejos del cuerpo a cuerpo
					if enemies_near <= 1 and not eng.is_enemy_adjacent(cell, u.team, u.id):
						score += 7.0
			"behind":
				# la asesina se cuela a la espalda si luego puede golpear
				if not tgt.is_empty() and tgt.team != u.team and eng.dist(origin, tgt.pos) > 1 and u.ap - ab.ap >= 3:
					score += 8.0
			"approach":
				if not tgt.is_empty() and tgt.team != u.team and enemies_near > 5:
					score += 3.0
			"cleanse":
				for t in targets:
					if t.team == u.team:
						for s in t.statuses:
							if s.id in eng.CLEANSABLE:
								score += 6.0
			"spawn_obstacle":
				# barriles junto a enemigos (para hacerlos estallar) o cajas que corten el paso
				var kind: String = eff.get("kind", "crate")
				for p in area:
					if not eng.is_free(p):
						continue
					for e in eng.state.units:
						if not e.alive or (e.team != u.team and eng.is_stealthed(e)):
							continue
						var near: bool = maxi(absi(e.pos.x - p.x), absi(e.pos.y - p.y)) <= 1
						if kind == "barrel" and near:
							score += 2.5 if e.team != u.team else -3.0
						elif kind == "crate" and e.team != u.team and e.cls in MELEE and eng.dist(e.pos, origin) <= 4:
							if eng.dist(p, e.pos) == 1 and eng.dist(p, origin) < eng.dist(e.pos, origin):
								score += 3.0
			"bramble":
				# Cerrar el paso al guerrero enemigo que se acerca
				for e in eng.living(1 - u.team):
					if e.cls in MELEE and eng.dist(e.pos, origin) <= 4:
						for p in area:
							if eng.dist(p, e.pos) == 1 and eng.dist(p, origin) < eng.dist(e.pos, origin):
								score += 2.0
	return score

func _has_status(t: Dictionary, id: String) -> bool:
	for s in t.statuses:
		if s.id == id:
			return true
	return false

## Distancia del enemigo más cercano a una unidad.
func _threat(eng, t: Dictionary) -> int:
	var n := 99
	for e in eng.living(1 - t.team):
		n = mini(n, eng.dist(t.pos, e.pos))
	return n

func _dmg_mult(t: Dictionary) -> float:
	var m := 1.0
	for s in t.statuses:
		if s.id == "marked":
			m += s.value / 100.0
		elif s.id == "guard":
			m -= s.value / 100.0
	return m
