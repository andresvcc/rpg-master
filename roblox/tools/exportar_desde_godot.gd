# Exporta desde el juego de Godot lo que necesita la versión de Roblox:
#   godot --headless --path . -s res://roblox/tools/exportar_desde_godot.gd
# - src/shared/Datos.luau: personajes, habilidades y constantes de core/data.gd
# - pruebas/referencia.json: partidas jugadas con el motor original, para comprobar
#   que el motor de Luau da exactamente los mismos resultados paso a paso.
extends SceneTree

const Motor := preload("res://core/combat_engine.gd")
const IA := preload("res://core/ai.gd")
const Data := preload("res://core/data.gd")

func _init() -> void:
	_datos()
	_referencia()
	quit(0)

# --- Datos.luau -----------------------------------------------------------------

func _lua(v, ind := 1) -> String:
	var t := "\t".repeat(ind)
	if v is String or v is StringName:
		return "\"%s\"" % String(v).c_escape()
	if v is Dictionary:
		var simple := true
		for k in v:
			if v[k] is Dictionary or v[k] is Array:
				simple = false
		var partes := []
		for k in v:
			partes.append("%s = %s" % [k, _lua(v[k], ind + 1)])
		if simple and ind > 2:
			return "{ " + ", ".join(partes) + " }"
		return "{\n" + t + (",\n" + t).join(partes) + ",\n" + "\t".repeat(ind - 1) + "}"
	if v is Array:
		return "{ " + ", ".join(v.map(func(x): return _lua(x, ind + 1))) + " }"
	return str(v)

func _datos() -> void:
	var s := "--!strict\n-- GENERADO por roblox/tools/exportar_desde_godot.gd a partir de core/data.gd. No lo edites a mano.\n"
	s += "local Datos = {}\n\n"
	s += "Datos.ORDEN = %s\n\n" % _lua(Data.CLASSES.keys())
	s += "Datos.CLASES = %s :: { [string]: any }\n\n" % _lua(Data.CLASSES)
	s += "Datos.HABILIDADES = %s :: { [string]: any }\n\n" % _lua(Data.ABILITIES)
	s += "Datos.ESTADOS = %s :: { [string]: string }\n\n" % _lua(Data.STATUS_NAMES)
	s += "Datos.VIDA_OBSTACULO = %s :: { [string]: number }\n\n" % _lua(Data.OBSTACLE_HP)
	s += "Datos.EMPUJABLE = { crate = true, barrel = true } :: { [string]: boolean }\n\n"
	s += "Datos.EXPLOSION_BARRIL = %s\n\n" % _lua(Data.BARREL_BLAST, 3)
	s += "Datos.MAPA_FIJO = {\n"
	for r in Data.MAP_TOP:
		s += "\t\"%s\",\n" % r
	s += "}\n\nreturn Datos\n"
	var f := FileAccess.open("res://roblox/src/shared/Datos.luau", FileAccess.WRITE)
	f.store_string(s)

# --- Partidas de referencia --------------------------------------------------------

static func _cod(p: Vector2i) -> int:
	return (p.x + 64) * 256 + (p.y + 64)

## Texto canónico: mismo resultado que canon() en pruebas/comun.luau
static func _canon(v) -> String:
	if v is Vector2i:
		return str(_cod(v))
	if v is Dictionary:
		if v.is_empty():
			return "[]"
		var o := {}
		for k in v:
			o[str(_cod(k)) if k is Vector2i else str(k)] = v[k]
		var ks := o.keys()
		ks.sort()
		return "{" + ",".join(ks.map(func(k): return k + ":" + _canon(o[k]))) + "}"
	if v is Array:
		return "[" + ",".join(v.map(func(x): return _canon(x))) + "]"
	if v is bool:
		return "t" if v else "f"
	return str(v)

static func _hash(s: String) -> int:
	var h := 5381
	for b in s.to_utf8_buffer():
		h = (h * 33 + b) & 0xFFFFFFFF
	return h

func _estado(e) -> Dictionary:
	var s: Dictionary = e.state.duplicate()
	var obs := {}
	for k in s.obstacles:
		var xy: PackedStringArray = String(k).split(",")
		obs[Vector2i(int(xy[0]), int(xy[1]))] = s.obstacles[k]
	s.obstacles = obs
	return s

var _az := 1
func _azar(n: int) -> int:
	_az = (_az * 1103515245 + 12345) & 0x7FFFFFFF
	return (_az >> 8) % n

## Acción legal al azar (para probar las habilidades que la IA usa poco).
func _accion_azar(e, uid: int) -> Dictionary:
	var u: Dictionary = e.unit(uid)
	for intento in 8:
		if _azar(3) > 0:
			var abs_: Array = Data.CLASSES[u.cls].abilities
			var ab: String = abs_[_azar(abs_.size())]
			var ok := []
			for c in e.target_cells(uid, ab):
				if e.cast_error(uid, ab, c) == "":
					ok.append(c)
			if not ok.is_empty():
				return {"type": "cast", "unit": uid, "ability": ab, "cell": ok[_azar(ok.size())]}
		else:
			var reach: Array = e.reachable(uid).keys()
			var c: Vector2i = reach[_azar(reach.size())]
			if c != u.pos:
				return {"type": "move", "unit": uid, "cell": c}
	return {"type": "end_turn", "unit": uid}

func _partida(equipos: Array, semilla: int, con_ia: bool) -> Dictionary:
	var e = Motor.new()
	e.setup(equipos, semilla)
	var ia = IA.new()
	var pasos := []
	e.apply({"type": "ready", "team": 0})
	e.apply({"type": "ready", "team": 1})
	if not con_ia:
		# todos juntos en el centro: más choques, áreas y empujes
		var i := 0
		for y in range(9, 14):
			for x in range(13, 18):
				if i < e.state.units.size() and e.is_free(Vector2i(x, y)) and (x + y) % 2 == 0:
					e.state.units[i].pos = Vector2i(x, y)
					i += 1
	var ini := _hash(_canon(_estado(e)))
	var n := 0
	while e.state.phase == "battle" and n < (3000 if con_ia else 400):
		var uid: int = e.current_unit_id()
		var a: Dictionary = ia.next_action(e, uid) if con_ia else _accion_azar(e, uid)
		var r: Dictionary = e.apply(a)
		assert(r.ok)
		var h := _hash(_canon(r.events) + _canon(_estado(e)))
		pasos.append([a.type, a.get("ability", ""), _cod(a.get("cell", Vector2i.ZERO)), h])
		n += 1
	return {"equipos": equipos, "semilla": semilla, "ia": con_ia, "inicio": ini, "pasos": pasos, "ganador": e.state.winner, "ronda": e.state.round}

func _referencia() -> void:
	var ids: Array = Data.CLASSES.keys()
	var partidas := []
	for g in 48:
		_az = g * 7919 + 13
		var t := [[], []]
		for k in 2:
			var bolsa := ids.duplicate()
			for j in 3:
				t[k].append(bolsa.pop_at(_azar(bolsa.size())))
		partidas.append(_partida(t, 1000 + g * 44497, g % 2 == 0))
	var usadas := {}
	for p in partidas:
		for q in p.pasos:
			usadas[q[1]] = true
	var faltan := Data.ABILITIES.keys().filter(func(a): return not usadas.has(a))
	print("Habilidades sin cubrir: ", faltan)
	var f := FileAccess.open("res://roblox/pruebas/referencia.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"partidas": partidas}))
	print("Partidas de referencia: ", partidas.size())
