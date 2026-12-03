# Motor de combate: estado + reglas + resolución de acciones.
# - Determinista: el azar sale de un xorshift32 guardado en el propio estado.
# - Serializable: to_dict()/from_dict() producen datos compatibles con JSON.
# - Sin nodos ni presentación: apply(action) devuelve una lista de eventos que la
#   capa visual (o un cliente remoto) reproduce. Pensado para portarse a un servidor.
extends RefCounted

const Data := preload("res://core/data.gd")

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const BLOCKERS := ["rock", "tree", "bramble", "stone", "crate", "barrel"]
const COLLISION_DAMAGE := 5  # por casilla de empuje no recorrida
const MAX_ROUNDS := 50      # al superarlo gana el equipo con más % de vida total

var state: Dictionary = {}

# =============================================================================
# Configuración
# =============================================================================

## teams: [[class_id, ...], [class_id, ...]]
func setup(teams: Array, seed_value: int, map_seed := -2) -> void:
	# por defecto el mapa sale de la misma semilla; -1 = mapa fijo
	var rows := Data.build_map_rows(seed_value if map_seed == -2 else map_seed)
	var w: int = rows[0].length()
	var h: int = rows.size()
	var cells: Array = []
	var starts: Array = [[], []]
	for y in h:
		for x in w:
			var c: String = rows[y][x]
			match c:
				"#": cells.append("rock")
				"T": cells.append("tree")
				"c": cells.append("crate")
				"b": cells.append("barrel")
				"o", "w": cells.append("void")
				_: cells.append("floor")
			if c == "A":
				starts[0].append(Vector2i(x, y))
			elif c == "B":
				starts[1].append(Vector2i(x, y))
	var s := seed_value & 0xFFFFFFFF
	if s == 0:
		s = 0x2545F491
	state = {
		"w": w, "h": h, "cells": cells, "starts": starts,
		"units": [], "order": [], "turn_idx": 0, "round": 0,
		"phase": "placement", "winner": -1, "rng": s,
		"ready": [false, false], "brambles": [], "obstacles": {},
	}
	# vida de los obstáculos rompibles, por clave "x,y" (compatible con JSON)
	for y in h:
		for x in w:
			var k: String = cells[y * w + x]
			if Data.OBSTACLE_HP.has(k):
				state.obstacles[_ck(Vector2i(x, y))] = Data.OBSTACLE_HP[k]
	for t in 2:
		for i in teams[t].size():
			var cls: String = teams[t][i]
			var def: Dictionary = Data.CLASSES[cls]
			var u := {
				"id": state.units.size(), "cls": cls, "team": t, "name": def.name,
				"pos": starts[t][i], "hp": def.hp, "max_hp": def.hp,
				"base_ap": def.ap, "base_mp": def.mp, "ap": def.ap, "mp": def.mp,
				"init": def.init, "alive": true, "statuses": [],
				"cooldowns": {}, "casts_turn": {}, "casts_target": {},
			}
			state.units.append(u)


# =============================================================================
# Consultas de tablero
# =============================================================================

func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < state.w and p.y < state.h

func cell_kind(p: Vector2i) -> String:
	if not in_bounds(p):
		return "void"
	for b in state.brambles:
		if b.pos == p:
			return b.get("kind", "bramble")
	return state.cells[p.y * state.w + p.x]

static func _ck(p: Vector2i) -> String:
	return "%d,%d" % [p.x, p.y]

func _bramble_at(p: Vector2i):
	for b in state.brambles:
		if b.pos == p:
			return b
	return null

## ¿Hay un obstáculo rompible en p? (todos los obstáculos lo son)
func is_breakable(p: Vector2i) -> bool:
	if not in_bounds(p):
		return false
	if _bramble_at(p) != null:
		return true
	return state.obstacles.has(_ck(p))

func obstacle_hp(p: Vector2i) -> int:
	var b = _bramble_at(p)
	if b != null:
		return int(b.get("hp", 1))
	return int(state.obstacles.get(_ck(p), 0))

func unit_at(p: Vector2i, ignore_id: int = -1) -> int:
	for u in state.units:
		if u.alive and u.pos == p and u.id != ignore_id:
			return u.id
	return -1

func is_walkable(p: Vector2i) -> bool:
	return cell_kind(p) == "floor"

func is_free(p: Vector2i, ignore_id: int = -1) -> bool:
	return is_walkable(p) and unit_at(p, ignore_id) == -1

func blocks_los(p: Vector2i, ignore_id: int = -1) -> bool:
	if cell_kind(p) in BLOCKERS:
		return true
	return unit_at(p, ignore_id) != -1

static func dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

func unit(id: int) -> Dictionary:
	return state.units[id]

func current_unit_id() -> int:
	if state.phase != "battle" or state.order.is_empty():
		return -1
	return state.order[state.turn_idx]

func living(team: int) -> Array:
	var out := []
	for u in state.units:
		if u.alive and u.team == team:
			out.append(u)
	return out

func is_enemy_adjacent(p: Vector2i, team: int, ignore_id: int = -1, skip_stealthed := false) -> bool:
	for d in DIRS:
		var id := unit_at(p + d, ignore_id)
		if id != -1 and state.units[id].team != team:
			if skip_stealthed and is_stealthed(state.units[id]):
				continue
			return true
	return false

## Para moverse, un enemigo invisible no cuenta: ni bloquea el cálculo ni placa.
func _blind_free(n: Vector2i, u: Dictionary) -> bool:
	if not is_walkable(n):
		return false
	var id := unit_at(n, u.id)
	return id == -1 or (state.units[id].team != u.team and is_stealthed(state.units[id]))

## Línea de visión con recorrido "supercover" entre centros de casilla.
## Al pasar justo por una esquina solo se bloquea si ambas casillas bloquean.
func has_los(a: Vector2i, b: Vector2i, ignore_id: int = -1) -> bool:
	var dx := absi(b.x - a.x)
	var dy := absi(b.y - a.y)
	var sx := 1 if b.x > a.x else -1
	var sy := 1 if b.y > a.y else -1
	var x := a.x
	var y := a.y
	var err := dx - dy
	dx *= 2
	dy *= 2
	while not (x == b.x and y == b.y):
		if err > 0:
			x += sx
			err -= dy
		elif err < 0:
			y += sy
			err += dx
		else:
			var c1 := Vector2i(x + sx, y)
			var c2 := Vector2i(x, y + sy)
			var b1 := c1 != b and blocks_los(c1, ignore_id)
			var b2 := c2 != b and blocks_los(c2, ignore_id)
			if b1 and b2:
				return false
			x += sx
			y += sy
			err += dx - dy
		var p := Vector2i(x, y)
		if p != b and blocks_los(p, ignore_id):
			return false
	return true

## Casillas alcanzables con los PM actuales (Dijkstra).
## Zona de control: salir de una casilla adyacente a un enemigo cuesta 1 PM extra.
## Devuelve {Vector2i: {"cost": int, "prev": Vector2i}}
func reachable(uid: int, mp_override: int = -1) -> Dictionary:
	var u := unit(uid)
	var mp: int = u.mp if mp_override < 0 else mp_override
	var res := {u.pos: {"cost": 0, "prev": u.pos}}
	var frontier: Array = [u.pos]
	while not frontier.is_empty():
		# extrae el de menor coste (los mapas son pequeños, basta un barrido lineal)
		var best_i := 0
		for i in frontier.size():
			if res[frontier[i]].cost < res[frontier[best_i]].cost:
				best_i = i
		var cur: Vector2i = frontier[best_i]
		frontier.remove_at(best_i)
		var step := 2 if is_enemy_adjacent(cur, u.team, uid, true) else 1
		var ncost: int = res[cur].cost + step
		if ncost > mp:
			continue
		for d in DIRS:
			var n: Vector2i = cur + d
			if not _blind_free(n, u):
				continue
			if not res.has(n) or res[n].cost > ncost:
				res[n] = {"cost": ncost, "prev": cur}
				if not frontier.has(n):
					frontier.append(n)
	return res

func path_from(reach: Dictionary, target: Vector2i) -> Array:
	if not reach.has(target):
		return []
	var path := [target]
	var cur := target
	while reach[cur].prev != cur:
		cur = reach[cur].prev
		path.push_front(cur)
	return path

## Distancia de lanzamiento: en diagonal cuenta pasos diagonales.
static func cast_dist(ab: Dictionary, from: Vector2i, p: Vector2i) -> int:
	var shape: String = ab.get("cast", "line" if ab.get("line", false) else "any")
	if shape == "diag" or shape == "star":
		return maxi(absi(p.x - from.x), absi(p.y - from.y))
	return dist(from, p)

## ¿Está 'p' dentro del alcance (forma, distancia y visión) lanzando desde 'from'?
func in_range(uid: int, ab: Dictionary, from: Vector2i, p: Vector2i) -> bool:
	if not in_bounds(p) or cell_kind(p) == "void":
		return false
	var dx := absi(p.x - from.x)
	var dy := absi(p.y - from.y)
	var shape: String = ab.get("cast", "line" if ab.get("line", false) else "any")
	match shape:
		"line":
			if dx != 0 and dy != 0:
				return false
		"diag":
			if dx != dy:
				return false
		"star":
			if dx != 0 and dy != 0 and dx != dy:
				return false
	var d := cast_dist(ab, from, p)
	if d < ab.range[0] or d > ab.range[1]:
		return false
	if ab.los and d > 0 and not has_los(from, p, uid):
		return false
	return true

## Celdas objetivo válidas para una habilidad desde 'origin' (por defecto, la posición actual).
func target_cells(uid: int, ab_id: String, origin = null) -> Array:
	var u := unit(uid)
	var ab: Dictionary = Data.ABILITIES[ab_id]
	var from: Vector2i = u.pos if origin == null else origin
	if ab.target == "self":
		return [from]
	var out := []
	var rmax: int = ab.range[1]
	for y in range(from.y - rmax, from.y + rmax + 1):
		for x in range(from.x - rmax, from.x + rmax + 1):
			var p := Vector2i(x, y)
			if in_range(uid, ab, from, p):
				out.append(p)
	return out

## Dirección (normalizada a pasos de -1/0/1) del lanzador hacia la casilla.
static func dir8(from: Vector2i, to: Vector2i) -> Vector2i:
	var d := to - from
	if d == Vector2i.ZERO:
		return Vector2i(0, 1)
	var ax := absi(d.x)
	var ay := absi(d.y)
	if ax >= 2 * ay:
		return Vector2i(signi(d.x), 0)
	if ay >= 2 * ax:
		return Vector2i(0, signi(d.y))
	return Vector2i(signi(d.x), signi(d.y))

## Casillas afectadas. 'origin' es la posición del lanzador (orienta líneas y conos).
func area_cells(ab_id: String, center: Vector2i, origin = null) -> Array:
	var ab: Dictionary = Data.ABILITIES[ab_id]
	var area: Dictionary = ab.get("area", {"shape": "single"})
	var shape: String = area.shape
	if shape == "single":
		return [center]
	var r: int = area.get("r", 1)
	var out := []
	var from: Vector2i = center if origin == null else origin
	var dir := dir8(from, center)
	var perp := Vector2i(-dir.y, dir.x)
	match shape:
		"line":
			for i in r + 1:
				out.append(center + dir * i)
		"perp":
			for i in range(-r, r + 1):
				out.append(center + perp * i)
		"cone":
			for i in r + 1:
				for j in range(-i, i + 1):
					out.append(center + dir * i + perp * j)
		_:
			for y in range(center.y - r, center.y + r + 1):
				for x in range(center.x - r, center.x + r + 1):
					var p := Vector2i(x, y)
					var dx := absi(p.x - center.x)
					var dy := absi(p.y - center.y)
					var ok := false
					match shape:
						"circle": ok = dx + dy <= r
						"square": ok = true
						"cross": ok = dx == 0 or dy == 0
						"xcross": ok = dx == dy
						"ring": ok = dx + dy == r
					if ok:
						out.append(p)
	var res := []
	for p in out:
		if in_bounds(p) and not (p in res):
			res.append(p)
	return res

static func has_damage(ab: Dictionary) -> bool:
	for eff in ab.effects:
		if eff.type == "damage" or eff.type == "drain":
			return true
	return false

## Devuelve "" si se puede lanzar, o el motivo si no.
static func is_stealthed(t: Dictionary) -> bool:
	for s in t.statuses:
		if s.id == "stealth":
			return true
	return false

## Quita la invisibilidad (al atacar o al recibir daño).
func _reveal(t: Dictionary, ev: Array) -> void:
	for i in range(t.statuses.size() - 1, -1, -1):
		if t.statuses[i].id == "stealth":
			t.statuses.remove_at(i)
			ev.append({"t": "status_end", "unit": t.id, "status": "stealth"})

func cast_error(uid: int, ab_id: String, cell: Vector2i, origin = null, range_checked := false) -> String:
	var u := unit(uid)
	if not (ab_id in Data.CLASSES[u.cls].abilities):
		return "habilidad desconocida"
	var ab: Dictionary = Data.ABILITIES[ab_id]
	var from: Vector2i = u.pos if origin == null else origin
	if u.ap < ab.ap:
		return "PA insuficientes"
	if int(u.cooldowns.get(ab_id, 0)) > 0:
		return "en recarga"
	if ab.has("per_turn") and int(u.casts_turn.get(ab_id, 0)) >= ab.per_turn:
		return "límite por turno"
	if ab.target == "self":
		cell = from
	if not range_checked and not in_range(uid, ab, from, cell):
		return "fuera de alcance o sin visión"
	var tid := uid if cell == from else unit_at(cell, uid)
	# una unidad enemiga invisible no se puede señalar directamente
	if tid != -1 and tid != uid and unit(tid).team != u.team and is_stealthed(unit(tid)):
		return "objetivo invisible"
	match ab.target:
		"enemy":
			if tid == -1 and is_breakable(cell) and has_damage(ab):
				pass  # los ataques también rompen obstáculos
			elif tid == -1 or unit(tid).team == u.team:
				return "requiere un enemigo"
		"ally":
			if tid == -1 or unit(tid).team != u.team:
				return "requiere un aliado"
		"unit":
			if tid == -1 and is_pushable(cell) and has_push(ab):
				pass  # también se pueden empujar cajas y barriles
			elif tid == -1 or tid == uid:
				return "requiere una unidad"
		"empty":
			if not is_free(cell, uid) or cell == from:
				return "requiere una casilla libre"
		"cell":
			if cell == from and ab.range[0] > 0:
				return "elige otra casilla"
	if ab.get("clear_path", false):
		var step := (cell - from).sign()
		var p := from + step
		while p != cell:
			if not is_free(p, uid):
				return "camino bloqueado"
			p += step
	if ab.has("per_target") and tid != -1:
		var per: Dictionary = u.casts_target.get(ab_id, {})
		if int(per.get(str(tid), 0)) >= ab.per_target:
			return "límite por objetivo"
	return ""


## Previsualización (sin tocar el estado ni el RNG): efectos esperados sobre cada unidad.
## Devuelve [{"unit": id, "min": int, "max": int, "kind": "damage"|"heal"}]
func preview_cast(uid: int, ab_id: String, cell: Vector2i) -> Array:
	var u := unit(uid)
	var ab: Dictionary = Data.ABILITIES[ab_id]
	if ab.target == "self":
		cell = u.pos
	var out := []
	var dash := false
	for eff in ab.effects:
		if eff.type == "dash":
			dash = true
	var mult := _out_mult(u)
	for p in area_cells(ab_id, cell, u.pos):
		var id := unit_at(p)
		if dash and p == cell:
			continue
		if id == -1:
			continue
		var t := unit(id)
		var affects: String = ab.get("affects", "all")
		if affects == "enemies" and t.team == u.team:
			continue
		if affects == "allies" and t.team != u.team:
			continue
		for eff in ab.effects:
			if eff.type == "damage" or eff.type == "drain":
				var pct := 100
				for s in t.statuses:
					if s.id == "marked":
						pct += s.value
					elif s.id == "guard":
						pct -= s.value
				var fm := 100 + far_bonus_pct(eff, u.pos, t.pos)
				out.append({"unit": id, "min": maxi(1, (int(eff.min) * fm / 100 * mult / 100 * pct) / 100), "max": maxi(1, (int(eff.max) * fm / 100 * mult / 100 * pct) / 100), "kind": "damage"})
			elif eff.type == "heal":
				out.append({"unit": id, "min": mini(eff.min, t.max_hp - t.hp), "max": mini(eff.max, t.max_hp - t.hp), "kind": "heal"})
	return out

# =============================================================================
# Acciones
# =============================================================================
# {"type": "place", "unit": id, "cell": Vector2i}
# {"type": "ready", "team": t}
# {"type": "move", "unit": id, "cell": Vector2i}
# {"type": "cast", "unit": id, "ability": String, "cell": Vector2i}
# {"type": "end_turn", "unit": id}

func apply(action: Dictionary) -> Dictionary:
	var ev: Array = []
	var err := ""
	match action.get("type", ""):
		"place": err = _place(action, ev)
		"ready": err = _ready_team(action, ev)
		"move": err = _move(action, ev)
		"cast": err = _cast(action, ev)
		"end_turn": err = _end_turn(action, ev)
		"surrender": err = _surrender(action, ev)
		_: err = "acción desconocida"
	return {"ok": err == "", "error": err, "events": ev}

func _place(a: Dictionary, ev: Array) -> String:
	if state.phase != "placement":
		return "no es fase de colocación"
	var u := unit(a.unit)
	var cell: Vector2i = a.cell
	if not (cell in state.starts[u.team]):
		return "casilla de inicio no válida"
	if state.ready[u.team]:
		return "equipo ya listo"
	var other := unit_at(cell)
	if other != -1:
		state.units[other].pos = u.pos
		ev.append({"t": "place", "unit": other, "cell": u.pos})
	u.pos = cell
	ev.append({"t": "place", "unit": u.id, "cell": cell})
	return ""

func _ready_team(a: Dictionary, ev: Array) -> String:
	if state.phase != "placement":
		return "no es fase de colocación"
	state.ready[a.team] = true
	ev.append({"t": "ready", "team": a.team})
	if state.ready[0] and state.ready[1]:
		_start_battle(ev)
	return ""

func _start_battle(ev: Array) -> void:
	state.phase = "battle"
	# Iniciativa descendente; empates se alternan por equipo y luego por id.
	var ids := []
	for u in state.units:
		ids.append(u.id)
	ids.sort_custom(func(x, y):
		var ux = state.units[x]
		var uy = state.units[y]
		if ux.init != uy.init:
			return ux.init > uy.init
		return x < y)
	state.order = ids
	state.turn_idx = 0
	state.round = 1
	ev.append({"t": "battle_start", "order": ids.duplicate()})
	_begin_turn(ev)

func _check_turn(a: Dictionary) -> String:
	if state.phase != "battle":
		return "el combate no está en curso"
	if int(a.get("unit", -1)) != current_unit_id():
		return "no es el turno de esa unidad"
	return ""

func _move(a: Dictionary, ev: Array) -> String:
	var e := _check_turn(a)
	if e != "":
		return e
	var u := unit(a.unit)
	var reach := reachable(u.id)
	var cell: Vector2i = a.cell
	if cell == u.pos or not reach.has(cell):
		return "casilla inalcanzable"
	var path := path_from(reach, cell)
	# si en el camino hay alguien invisible, tropieza con él: se para y lo descubre
	var stop := path.size() - 1
	var bumped := -1
	for i in range(1, path.size()):
		var id := unit_at(path[i], u.id)
		if id != -1:
			stop = i - 1
			bumped = id
			break
	if stop == 0 and bumped != -1:
		var t0 := unit(bumped)
		_reveal(t0, ev)
		ev.append({"t": "bump", "unit": u.id, "other": bumped})
		return ""
	path = path.slice(0, stop + 1)
	var dest: Vector2i = path[path.size() - 1]
	u.mp -= reach[dest].cost
	u.pos = dest
	ev.append({"t": "move", "unit": u.id, "path": path, "mp": u.mp})
	if bumped != -1:
		_reveal(unit(bumped), ev)
		ev.append({"t": "bump", "unit": u.id, "other": bumped})
	return ""

func _cast(a: Dictionary, ev: Array) -> String:
	var e := _check_turn(a)
	if e != "":
		return e
	var u := unit(a.unit)
	var ab_id: String = a.ability
	var cell: Vector2i = a.cell
	if Data.ABILITIES.get(ab_id, {}).get("target", "") == "self":
		cell = u.pos
	e = cast_error(u.id, ab_id, cell)
	if e != "":
		return e
	var ab: Dictionary = Data.ABILITIES[ab_id]
	var main_target := unit_at(cell)
	u.ap -= ab.ap
	u.casts_turn[ab_id] = int(u.casts_turn.get(ab_id, 0)) + 1
	if main_target != -1:
		var per: Dictionary = u.casts_target.get(ab_id, {})
		per[str(main_target)] = int(per.get(str(main_target), 0)) + 1
		u.casts_target[ab_id] = per
	if ab.has("cooldown"):
		u.cooldowns[ab_id] = ab.cooldown
	ev.append({"t": "cast", "unit": u.id, "ability": ab_id, "cell": cell, "from": u.pos, "ap": u.ap})

	var ambush := is_stealthed(u) and has_damage(ab)
	if ambush:
		ev.append({"t": "ambush", "unit": u.id})
	var origin: Vector2i = u.pos
	# el área se calcula una vez, orientada desde la posición inicial del lanzador
	var area := area_cells(ab_id, cell, origin)
	for eff in ab.effects:
		match eff.type:
			"dash", "teleport":
				var from: Vector2i = u.pos
				u.pos = cell
				ev.append({"t": eff.type, "unit": u.id, "from": from, "to": cell})
			"mp":
				u.mp += eff.value
				ev.append({"t": "stat", "unit": u.id, "mp": u.mp, "ap": u.ap, "delta_mp": eff.value})
			"bramble":
				var kind: String = eff.get("kind", "bramble")
				for p in area:
					if is_free(p) and p != u.pos:
						state.brambles.append({"pos": p, "turns": eff.turns, "owner": u.id, "kind": kind, "hp": int(Data.OBSTACLE_HP.get(kind, 20))})
						ev.append({"t": "spawn", "kind": kind, "cell": p})
			"swap":
				var tid := unit_at(cell, u.id)
				if tid != -1:
					var t := unit(tid)
					var a_from: Vector2i = u.pos
					u.pos = t.pos
					t.pos = a_from
					ev.append({"t": "swap", "unit": u.id, "other": tid, "a": u.pos, "b": t.pos})
			"retreat":
				_slide(u, dir8(cell, u.pos), eff.dist, ev, "dash")
			"behind":
				# aparece a la espalda del objetivo (lado opuesto al lanzador)
				var tb := unit_at(cell, u.id)
				if tb != -1:
					var dst: Vector2i = cell + dir8(u.pos, cell)
					if is_free(dst):
						var bf: Vector2i = u.pos
						u.pos = dst
						ev.append({"t": "teleport", "unit": u.id, "from": bf, "to": dst})
			"spawn_obstacle":
				# coloca obstáculos permanentes (barriles o cajas) en las casillas libres del área
				var okind: String = eff.get("kind", "crate")
				for p in area:
					if is_free(p) and p != u.pos:
						state.cells[p.y * state.w + p.x] = okind
						state.obstacles[_ck(p)] = int(Data.OBSTACLE_HP.get(okind, 6))
						ev.append({"t": "obstacle_spawn", "cell": p, "kind": okind})
			"approach":
				var d := dir8(u.pos, cell)
				var n := maxi(0, cast_dist({"cast": "star"}, u.pos, cell) - 1)
				_slide(u, d, n, ev, "dash")
			_:
				if (eff.type == "damage" or eff.type == "drain") and ab.get("affects", "all") != "allies":
					_damage_obstacles(area, eff, ev, has_push(ab))
				var center: Vector2i = u.pos if ab.target == "self" else cell
				for tid in _affected_units(u, ab, area):
					if not state.units[tid].alive:
						continue
					_apply_unit_effect(u, tid, eff, origin, center, ev)
				if eff.type == "push" and ab.get("affects", "all") != "allies":
					for p in area:
						if is_pushable(p):
							var src: Vector2i = center if eff.get("from", "caster") == "center" else origin
							if p != src:
								_push_obstacle(p, dir8(src, p), eff.dist, ev)
	if ambush:
		_reveal(u, ev)
	_check_victory(ev)
	return ""

## Mueve a la unidad en línea recta hasta n casillas (se detiene al chocar). Sin daño.
func _slide(t: Dictionary, dir: Vector2i, n: int, ev: Array, kind := "dash") -> void:
	var from: Vector2i = t.pos
	for i in n:
		var nxt: Vector2i = t.pos + dir
		if not is_free(nxt, t.id):
			break
		t.pos = nxt
	if t.pos != from:
		ev.append({"t": kind, "unit": t.id, "from": from, "to": t.pos})

func _damage_obstacles(area: Array, eff: Dictionary, ev: Array, skip_pushable := false) -> void:
	for p in area:
		if skip_pushable and is_pushable(p):
			continue  # las habilidades que empujan desplazan cajas y barriles en vez de romperlos
		if is_breakable(p):
			var amt := _roll(eff.min, eff.max) * int(eff.get("obstacle_mult", 1))
			_hit_obstacle(p, amt, ev)

func _hit_obstacle(p: Vector2i, amt: int, ev: Array) -> void:
	var b = _bramble_at(p)
	if b != null:
		b.hp = maxi(0, int(b.get("hp", 1)) - amt)
		ev.append({"t": "obstacle_damage", "cell": p, "amount": amt, "hp": b.hp})
		if b.hp <= 0:
			state.brambles.erase(b)
			ev.append({"t": "obstacle_break", "cell": p, "kind": b.get("kind", "bramble")})
		return
	var k := _ck(p)
	if not state.obstacles.has(k):
		return
	var kind: String = state.cells[p.y * state.w + p.x]
	var hp: int = maxi(0, int(state.obstacles[k]) - amt)
	state.obstacles[k] = hp
	ev.append({"t": "obstacle_damage", "cell": p, "amount": amt, "hp": hp})
	if hp <= 0:
		state.obstacles.erase(k)
		state.cells[p.y * state.w + p.x] = "floor"
		ev.append({"t": "obstacle_break", "cell": p, "kind": kind})
		if kind == "barrel":
			_barrel_blast(p, ev)

## Un barril roto explota y daña todo lo que tiene alrededor (también otros obstáculos).
func _barrel_blast(c: Vector2i, ev: Array) -> void:
	ev.append({"t": "blast", "cell": c})
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p := c + Vector2i(dx, dy)
			if p == c:
				continue
			var amt := _roll(Data.BARREL_BLAST.min, Data.BARREL_BLAST.max)
			var id := unit_at(p)
			if id != -1:
				_deal_damage(unit(id), amt, -1, ev, "blast")
			elif is_breakable(p):
				_hit_obstacle(p, amt, ev)

func _affected_units(caster: Dictionary, ab: Dictionary, area: Array) -> Array:
	var out := []
	var affects: String = ab.get("affects", "all")
	for p in area:
		var id := unit_at(p)
		if id == -1:
			continue
		var t: int = state.units[id].team
		if affects == "enemies" and t == caster.team:
			continue
		if affects == "allies" and t != caster.team:
			continue
		# el propio lanzador no se golpea con sus áreas centradas en sí mismo
		if id == caster.id and affects != "allies" and ab.target != "ally":
			if ab.has("area") and (ab.target == "self" or _is_dash(ab)):
				continue
		out.append(id)
	return out

static func _is_dash(ab: Dictionary) -> bool:
	for eff in ab.effects:
		if eff.type == "dash" or eff.type == "teleport":
			return true
	return false

func _apply_unit_effect(caster: Dictionary, tid: int, eff: Dictionary, origin: Vector2i, cell: Vector2i, ev: Array) -> void:
	var t := unit(tid)
	match eff.type:
		"damage":
			var dmg := _roll(eff.min, eff.max)
			# francotirador: más daño cuanto más lejos esté el objetivo
			dmg = (dmg * (100 + far_bonus_pct(eff, origin, t.pos))) / 100
			# remate: daño doble a objetivos por debajo de cierto % de vida
			if eff.has("execute") and t.hp * 100 <= t.max_hp * int(eff.execute):
				dmg *= 2
				ev.append({"t": "execute", "unit": t.id})
			_deal_damage(t, dmg, caster.id, ev)
		"drain":
			# daño que cura al lanzador un % de lo infligido
			var dealt := _deal_damage(t, _roll(eff.min, eff.max), caster.id, ev)
			var back := mini((dealt * int(eff.pct)) / 100, caster.max_hp - caster.hp)
			if back > 0 and caster.alive:
				caster.hp += back
				ev.append({"t": "heal", "unit": caster.id, "amount": back, "hp": caster.hp})
		"heal":
			var amt := mini(_roll(eff.min, eff.max), t.max_hp - t.hp)
			t.hp += amt
			ev.append({"t": "heal", "unit": tid, "amount": amt, "hp": t.hp})
		"status":
			_add_status(t, eff.id, eff.turns, eff.value, caster.id, ev)
		"cleanse":
			# purificar: quita los estados perjudiciales
			var keep := []
			for s in t.statuses:
				if s.id in CLEANSABLE:
					ev.append({"t": "status_end", "unit": t.id, "status": s.id})
				else:
					keep.append(s)
			t.statuses = keep
		"push":
			var src: Vector2i = cell if eff.get("from", "caster") == "center" else origin
			_push(t, dir8(src, t.pos) if t.pos != src else Vector2i.ZERO, eff.dist, ev)
		"pull":
			var dst: Vector2i = cell if eff.get("to", "caster") == "center" else origin
			_pull(t, dst, eff.dist, ev)

const CLEANSABLE := ["burn", "poison", "rooted", "weak", "marked", "chill"]
const FAR_FROM := 4

## Bonificación (%) por distancia de un daño con "far_bonus": por cada casilla más allá de 4.
static func far_bonus_pct(eff: Dictionary, from: Vector2i, to: Vector2i) -> int:
	if not eff.has("far_bonus"):
		return 0
	return int(eff.far_bonus) * maxi(0, dist(from, to) - FAR_FROM)

## Multiplicador (%) del daño que inflige una unidad según sus estados.
static func _out_mult(u: Dictionary) -> int:
	var m := 100
	for s in u.statuses:
		if s.id == "might":
			m += int(s.value)
		elif s.id == "stealth":
			m += 50
		elif s.id == "weak":
			m -= int(s.value)
	return maxi(10, m)

func _deal_damage(t: Dictionary, base: int, src: int, ev: Array, source := "attack") -> int:
	if not t.alive:
		return 0
	if src >= 0 and source == "attack":
		base = (base * _out_mult(unit(src))) / 100
	var pct := 100
	for s in t.statuses:
		if s.id == "marked":
			pct += s.value
		elif s.id == "guard":
			pct -= s.value
	var amt := maxi(1, (base * pct) / 100)
	# el escudo absorbe primero
	var absorbed := 0
	for s in t.statuses:
		if s.id == "shield" and s.value > 0:
			absorbed = mini(int(s.value), amt)
			s.value -= absorbed
			amt -= absorbed
	if absorbed > 0:
		ev.append({"t": "absorb", "unit": t.id, "amount": absorbed})
		if amt <= 0:
			return 0
	t.hp = maxi(0, t.hp - amt)
	if src != t.id:
		_reveal(t, ev)
	ev.append({"t": "damage", "unit": t.id, "amount": amt, "hp": t.hp, "src": src, "source": source})
	if t.hp <= 0:
		t.alive = false
		ev.append({"t": "death", "unit": t.id})
	return amt

func _add_status(t: Dictionary, id: String, turns: int, value: int, src: int, ev: Array) -> void:
	for s in t.statuses:
		if s.id == id:
			s.turns = maxi(s.turns, turns)
			s.value = maxi(s.value, value)
			ev.append({"t": "status", "unit": t.id, "status": id, "turns": s.turns})
			return
	t.statuses.append({"id": id, "turns": turns, "value": value, "src": src})
	ev.append({"t": "status", "unit": t.id, "status": id, "turns": turns})

func _push_dir(from: Vector2i, to: Vector2i) -> Vector2i:
	var d := to - from
	if d == Vector2i.ZERO:
		return Vector2i.ZERO
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))

func _push(t: Dictionary, dir: Vector2i, n: int, ev: Array) -> void:
	if dir == Vector2i.ZERO:
		return
	var path := [t.pos]
	var remaining := n
	while remaining > 0:
		var nxt: Vector2i = t.pos + dir
		if not is_free(nxt):
			break
		t.pos = nxt
		path.append(nxt)
		remaining -= 1
	ev.append({"t": "push", "unit": t.id, "path": path, "collide": remaining > 0})
	if remaining > 0:
		var hit := unit_at(t.pos + dir)
		_deal_damage(t, COLLISION_DAMAGE * remaining, -1, ev, "collision")
		if hit != -1:
			_deal_damage(unit(hit), (COLLISION_DAMAGE * remaining) / 2, -1, ev, "collision")
		elif is_breakable(t.pos + dir):
			_hit_obstacle(t.pos + dir, COLLISION_DAMAGE * remaining * 2, ev)

static func has_push(ab: Dictionary) -> bool:
	for eff in ab.effects:
		if eff.type == "push":
			return true
	return false

func is_pushable(p: Vector2i) -> bool:
	return in_bounds(p) and state.obstacles.has(_ck(p)) and _bramble_at(p) == null \
		and state.cells[p.y * state.w + p.x] in Data.PUSHABLE

## Empuja una caja o un barril. Si cae al agua se hunde; si choca, hace daño
## (a la unidad contra la que choca y al propio objeto: un barril puede estallar).
func _push_obstacle(p: Vector2i, dir: Vector2i, n: int, ev: Array) -> void:
	if dir == Vector2i.ZERO or not is_pushable(p):
		return
	var kind: String = state.cells[p.y * state.w + p.x]
	var hp: int = state.obstacles[_ck(p)]
	var cur := p
	var path := [p]
	var remaining := n
	var sink := false
	while remaining > 0:
		var nxt: Vector2i = cur + dir
		if in_bounds(nxt) and state.cells[nxt.y * state.w + nxt.x] == "void" and _bramble_at(nxt) == null:
			cur = nxt
			path.append(nxt)
			sink = true
			break
		if not is_free(nxt):
			break
		cur = nxt
		path.append(nxt)
		remaining -= 1
	state.obstacles.erase(_ck(p))
	state.cells[p.y * state.w + p.x] = "floor"
	if sink:
		ev.append({"t": "obstacle_move", "from": p, "to": cur, "kind": kind, "path": path, "sink": true})
		return
	state.cells[cur.y * state.w + cur.x] = kind
	state.obstacles[_ck(cur)] = hp
	ev.append({"t": "obstacle_move", "from": p, "to": cur, "kind": kind, "path": path, "sink": false})
	if remaining > 0:
		var ahead: Vector2i = cur + dir
		var hit := unit_at(ahead)
		if hit != -1:
			_deal_damage(unit(hit), COLLISION_DAMAGE * (remaining + 1), -1, ev, "collision")
		elif is_breakable(ahead):
			_hit_obstacle(ahead, COLLISION_DAMAGE * remaining * 2, ev)
		_hit_obstacle(cur, COLLISION_DAMAGE * remaining * 2, ev)

func _pull(t: Dictionary, toward: Vector2i, n: int, ev: Array) -> void:
	if t.pos == toward:
		return
	var dir := dir8(t.pos, toward)
	var path := [t.pos]
	for i in n:
		var nxt: Vector2i = t.pos + dir
		if nxt == toward or not is_free(nxt):
			break
		t.pos = nxt
		path.append(nxt)
	if path.size() > 1:
		ev.append({"t": "push", "unit": t.id, "path": path, "collide": false})

func _end_turn(a: Dictionary, ev: Array) -> String:
	var e := _check_turn(a)
	if e != "":
		return e
	ev.append({"t": "end_turn", "unit": a.unit})
	_advance(ev)
	return ""

func _advance(ev: Array) -> void:
	if state.phase != "battle":
		return
	var n: int = state.order.size()
	for i in n:
		state.turn_idx += 1
		if state.turn_idx >= n:
			state.turn_idx = 0
			state.round += 1
			if state.round > MAX_ROUNDS:
				_end_by_rounds(ev)
				return
		if state.units[state.order[state.turn_idx]].alive:
			break
	_begin_turn(ev)

func _begin_turn(ev: Array) -> void:
	var u := unit(current_unit_id())
	u.ap = u.base_ap
	u.mp = u.base_mp
	u.casts_turn = {}
	u.casts_target = {}
	for k in u.cooldowns.keys():
		u.cooldowns[k] = maxi(0, int(u.cooldowns[k]) - 1)
	# Zarzas propias caducan al inicio del turno del creador
	var keep := []
	for b in state.brambles:
		if b.owner == u.id:
			b.turns -= 1
			if b.turns <= 0:
				ev.append({"t": "despawn", "kind": b.get("kind", "bramble"), "cell": b.pos})
				continue
		keep.append(b)
	state.brambles = keep
	ev.append({"t": "turn_start", "unit": u.id, "round": state.round})
	# Estados
	var remaining := []
	for s in u.statuses:
		match s.id:
			"burn", "poison":
				_deal_damage(u, s.value, s.src, ev, s.id)
			"chill":
				u.ap = maxi(0, u.ap - s.value)
				ev.append({"t": "stat", "unit": u.id, "mp": u.mp, "ap": u.ap, "delta_mp": 0, "delta_ap": -s.value})
			"rooted":
				u.mp = maxi(0, u.mp - s.value)
				ev.append({"t": "stat", "unit": u.id, "mp": u.mp, "ap": u.ap, "delta_mp": -s.value})
			"inspired":
				u.ap += s.value
				ev.append({"t": "stat", "unit": u.id, "mp": u.mp, "ap": u.ap, "delta_mp": 0, "delta_ap": s.value})
			"haste":
				u.mp += s.value
				ev.append({"t": "stat", "unit": u.id, "mp": u.mp, "ap": u.ap, "delta_mp": s.value})
			"regen":
				var amt := mini(int(s.value), u.max_hp - u.hp)
				if amt > 0 and u.alive:
					u.hp += amt
					ev.append({"t": "heal", "unit": u.id, "amount": amt, "hp": u.hp})
		s.turns -= 1
		if s.turns > 0:
			remaining.append(s)
		else:
			ev.append({"t": "status_end", "unit": u.id, "status": s.id})
	u.statuses = remaining
	_check_victory(ev)
	if state.phase == "battle" and not u.alive:
		_advance(ev)

func _end_by_rounds(ev: Array) -> void:
	var pct := [0.0, 0.0]
	for t in 2:
		var hp := 0
		var mx := 0
		for u in state.units:
			if u.team == t:
				mx += u.max_hp
				hp += u.hp if u.alive else 0
		pct[t] = float(hp) / maxf(1.0, mx)
	state.phase = "ended"
	state.winner = 0 if pct[0] >= pct[1] else 1
	ev.append({"t": "game_over", "winner": state.winner, "reason": "rounds"})

## Un equipo se rinde: gana el otro y termina el combate.
func _surrender(a: Dictionary, ev: Array) -> String:
	if state.phase == "ended":
		return "el combate ya terminó"
	var t: int = int(a.get("team", -1))
	if t != 0 and t != 1:
		return "equipo no válido"
	state.phase = "ended"
	state.winner = 1 - t
	ev.append({"t": "game_over", "winner": state.winner, "reason": "surrender", "team": t})
	return ""

func _check_victory(ev: Array) -> void:
	if state.phase != "battle":
		return
	var a := living(0).size()
	var b := living(1).size()
	if a == 0 or b == 0:
		state.phase = "ended"
		state.winner = 1 if a == 0 else 0
		ev.append({"t": "game_over", "winner": state.winner})

# xorshift32: misma secuencia en cualquier lenguaje (fácil de portar a TS/Colyseus)
func _roll(lo: int, hi: int) -> int:
	var x: int = state.rng
	x ^= (x << 13) & 0xFFFFFFFF
	x ^= x >> 17
	x ^= (x << 5) & 0xFFFFFFFF
	x &= 0xFFFFFFFF
	state.rng = x
	return lo + x % (hi - lo + 1)


# =============================================================================
# Serialización (JSON-friendly: Vector2i -> [x, y])
# =============================================================================

func to_dict() -> Dictionary:
	return _encode(state)

func from_dict(d: Dictionary) -> void:
	state = _decode_state(d)

func duplicate_engine():
	var e = get_script().new()
	e.state = state.duplicate(true)
	return e

func state_hash() -> int:
	return JSON.stringify(to_dict()).hash()

static func _encode(v):
	if v is Vector2i:
		return [v.x, v.y]
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _encode(v[k])
		return o
	if v is Array:
		var a := []
		for x in v:
			a.append(_encode(x))
		return a
	return v

static func _v(a) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

static func _decode_state(d: Dictionary) -> Dictionary:
	var s: Dictionary = d.duplicate(true)
	for k in ["w", "h", "turn_idx", "round", "winner", "rng"]:
		s[k] = int(s[k])
	s.starts = [s.starts[0].map(_v), s.starts[1].map(_v)]
	s.order = s.order.map(func(x): return int(x))
	for b in s.brambles:
		b.pos = _v(b.pos)
		b.turns = int(b.turns)
		b.owner = int(b.owner)
		b.hp = int(b.get("hp", 20))
	var obs := {}
	for k in s.get("obstacles", {}):
		obs[k] = int(s.obstacles[k])
	s.obstacles = obs
	for u in s.units:
		u.pos = _v(u.pos)
		for k in ["id", "team", "hp", "max_hp", "base_ap", "base_mp", "ap", "mp", "init"]:
			u[k] = int(u[k])
		for st in u.statuses:
			for k in ["turns", "value", "src"]:
				st[k] = int(st[k])
		for k in u.cooldowns:
			u.cooldowns[k] = int(u.cooldowns[k])
		for k in u.casts_turn:
			u.casts_turn[k] = int(u.casts_turn[k])
		for k in u.casts_target:
			var per: Dictionary = u.casts_target[k]
			for t in per:
				per[t] = int(per[t])
	return s
