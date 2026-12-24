--!strict
--!optimize 2
--!native
-- IA sencilla y determinista. Solo lee el motor y propone la siguiente acción; no toca el
-- estado. Traducción fiel de core/ai.gd: el orden de las sumas importa para que los
-- empates se resuelvan igual que en el original.
local Casilla = require(script.Parent.Casilla)
local Datos = require(script.Parent.Datos)
local Motor = require(script.Parent.Motor)

type Unidad = Motor.Unidad

local dist, distDiagonal = Casilla.dist, Casilla.distDiagonal

local IA = {}

local DISTANCIA_IDEAL = {
	roca = 1, ascua = 4, brisa = 6, savia = 4, bruma = 1, trueno = 1, furia = 1, escarcha = 5,
	espectro = 7, hueso = 2, aurora = 1, jilguero = 4,
}
--- Clases cuerpo a cuerpo: buscan el contacto en vez de huir de él.
local CUERPO = { roca = true, furia = true, trueno = true, bruma = true, aurora = true, hueso = true }
local DUROS = { roca = true, furia = true, aurora = true }

--- Distancia del enemigo más cercano a una unidad.
local function amenaza(m: Motor.Motor, t: Unidad): number
	local n = 99
	for _, e in m:vivos(1 - t.team) do
		n = math.min(n, dist(t.pos, e.pos))
	end
	return n
end

local function multDano(t: Unidad): number
	local m = 1.0
	for _, s in t.statuses do
		if s.id == "marked" then
			m += s.value / 100
		elseif s.id == "guard" then
			m -= s.value / 100
		end
	end
	return m
end

local function puntosPosicion(m: Motor.Motor, u: Unidad, c: number): number
	local cerca = 999
	for _, e in m:vivos(1 - u.team) do
		if not Motor.invisible(e) then
			cerca = math.min(cerca, dist(c, e.pos))
		end
	end
	if cerca == 999 then
		return 0
	end
	local ideal = DISTANCIA_IDEAL[u.cls] or 3
	if u.hp < u.max_hp * 0.35 and not DUROS[u.cls] then
		ideal += 2
	end
	-- con el paso de las rondas, todos se vuelven más agresivos (evita tablas eternas)
	ideal = math.max(1, ideal - math.max(0, m.state.round - 12) // 3)
	return -math.abs(cerca - ideal)
end

--- Poda rápida: ¿hay alguna unidad al alcance posible de la habilidad?
local function alguienCerca(m: Motor.Motor, ab: any, origen: number): boolean
	if ab.target == "self" and ab.area == nil then
		return true
	end
	local alcance = ab.range[2] * (if ab.cast == "diag" or ab.cast == "star" then 2 else 1)
	if ab.area then
		alcance += (ab.area.r or 1) * 2
	end
	alcance += 2
	for _, t in m.state.units do
		if t.alive and dist(origen, t.pos) <= alcance then
			return true
		end
	end
	return false
end

-- Puntos que aporta cada estado: (contexto, objetivo, efecto) -> puntos
type Contexto = { m: Motor.Motor, u: Unidad, ab: any, origen: number, enemigoCerca: number }
local ESTADOS: { [string]: (c: Contexto, t: Unidad, ef: any, enemigo: boolean) -> number } = {}

function ESTADOS.burn(_, _, ef, enemigo)
	return if enemigo then ef.value * ef.turns * 0.7 else -12
end
ESTADOS.poison = ESTADOS.burn
function ESTADOS.chill(_, _, _, enemigo)
	return if enemigo then 9 else -9
end
function ESTADOS.stealth(c, _, _, enemigo)
	-- invisible antes de lanzarse sobre alguien (y si no, para esconderse)
	if enemigo then
		return 0
	end
	return if c.enemigoCerca >= 2 and c.enemigoCerca <= c.u.mp + 6 then 14 else 4
end
function ESTADOS.rooted(_, _, _, enemigo)
	return if enemigo then 8 else -8
end
function ESTADOS.weak(c, t, _, enemigo)
	return if enemigo and dist(t.pos, c.origen) <= 6 then 9 else 0
end
function ESTADOS.marked(c, _, _, enemigo)
	return if enemigo and #c.m:vivos(c.u.team) > 1 then 9 else 0
end
function ESTADOS.guard(c)
	return if c.enemigoCerca <= 3 then 10 else 0
end
function ESTADOS.might(c)
	return if c.enemigoCerca <= 7 and c.u.ap - c.ab.ap >= 3 then 10 else 0
end
function ESTADOS.shield(c, t, ef, enemigo)
	if enemigo or amenaza(c.m, t) > 4 then
		return 0
	end
	return ef.value * (if ef.id == "shield" then 0.5 else 1.2) + (if t.hp < t.max_hp * 0.7 then 6 else 0)
end
ESTADOS.regen = ESTADOS.shield
function ESTADOS.inspired(c, t, _, enemigo)
	return if not enemigo and t.id ~= c.u.id then 9 else 0
end
function ESTADOS.haste(c, t, _, enemigo)
	return if not enemigo and t.id ~= c.u.id and amenaza(c.m, t) > 4 then 5 else 0
end

local function puntuar(m: Motor.Motor, u: Unidad, abId: string, ab: any, casilla: number, origen: number, romper: boolean): number
	local puntos = 0.0
	local cerca = 99
	local masCercano: Unidad? = nil
	for _, e in m:vivos(1 - u.team) do
		if not Motor.invisible(e) then
			local d = dist(origen, e.pos)
			if d < cerca then
				cerca = d
				masCercano = e
			end
		end
	end
	local contexto: Contexto = { m = m, u = u, ab = ab, origen = origen, enemigoCerca = cerca }
	local afecta = ab.affects or "all"
	local areaPropia = ab.area ~= nil and (ab.target == "self" or Motor.esCarga(ab))
	local area = m:area(abId, casilla, origen)
	local objetivos: { Unidad } = {}
	for _, p in area do
		local id = if p == origen then u.id else m:unidadEn(p, u.id)
		if id == -1 or (areaPropia and id == u.id) then
			continue
		end
		local t = m:unidad(id)
		-- la IA no "ve" a los enemigos invisibles
		if t.team ~= u.team and Motor.invisible(t) then
			continue
		end
		if (afecta == "enemies" and t.team == u.team) or (afecta == "allies" and t.team ~= u.team) then
			continue
		end
		table.insert(objetivos, t)
	end
	local tid = if casilla == origen then u.id else m:unidadEn(casilla, u.id)
	local blanco: Unidad? = if tid ~= -1 then m:unidad(tid) else nil
	for _, ef in ab.effects do
		local tipo = ef.type
		if tipo == "damage" or tipo == "drain" then
			if tipo == "drain" and u.hp < u.max_hp * 0.8 then
				puntos += math.min((ef.min + ef.max) * 0.25, u.max_hp - u.hp) * 0.6
			end
			for _, t in objetivos do
				local media = (ef.min + ef.max) * 0.5 * multDano(t) * Motor.multSalida(u) / 100
				media *= (100 + Motor.bonoLejos(ef, origen, t.pos)) / 100
				if ef.execute and t.hp * 100 <= t.max_hp * ef.execute then
					media *= 2
				end
				if t.team == u.team then
					puntos -= media * 1.8
				else
					puntos += math.min(media, t.hp)
					if media >= t.hp then
						puntos += 30
					end
				end
			end
			local danoObs = (ef.min + ef.max) * 0.5 * (ef.obstacle_mult or 1)
			local empuja = Motor.empuja(ab)
			for _, p in area do
				if not m:rompible(p) or (empuja and m:empujable(p)) then
					continue
				end
				if m:tipo(p) == "barrel" and danoObs >= m:vidaObstaculo(p) then
					-- barril que va a explotar: cuenta el daño a los que tiene al lado
					for _, e in m.state.units do
						if e.alive and e.pos ~= p and distDiagonal(e.pos, p) <= 1 then
							puntos += if e.team ~= u.team then 9 else -14
						end
					end
				elseif romper and #objetivos == 0 and masCercano then
					-- romper obstáculos que estorban el camino hacia el enemigo
					if dist(p, masCercano.pos) < cerca and cerca > 3 then
						puntos += 0.6 + (if danoObs >= m:vidaObstaculo(p) then 2 else danoObs / 30)
					end
				end
			end
		elseif tipo == "heal" then
			for _, t in objetivos do
				local falta = t.max_hp - t.hp
				if t.team == u.team and falta > 10 then
					puntos += math.min((ef.min + ef.max) * 0.5, falta) * 1.1
				end
			end
		elseif tipo == "status" then
			local f = ESTADOS[ef.id]
			for _, t in objetivos do
				if f and not Motor.tieneEstado(t, ef.id) then
					puntos += f(contexto, t, ef, t.team ~= u.team)
				end
			end
		elseif tipo == "push" then
			-- lanzar una caja o un barril contra un enemigo
			local src = if ef.from == "center" then casilla else origen
			for _, p in area do
				if p == src or not m:empujable(p) then
					continue
				end
				local d = Motor.dir8(src, p)
				local q = p + d
				for _ = 0, ef.dist do
					local hid = m:unidadEn(q)
					if hid ~= -1 then
						local ht = m:unidad(hid)
						if not (ht.team ~= u.team and Motor.invisible(ht)) then
							puntos += (8 + (if m:tipo(p) == "barrel" then 6 else 0)) * (if ht.team ~= u.team then 1 else -1.5)
						end
						break
					end
					if not m:libre(q) then
						break
					end
					q += d
				end
			end
			for _, t in objetivos do
				if t.team ~= u.team then
					puntos += 2
					if not CUERPO[u.cls] and dist(t.pos, origen) <= 2 then
						puntos += 4
					end
				end
			end
		elseif tipo == "pull" then
			for _, t in objetivos do
				if t.team ~= u.team and CUERPO[u.cls] and u.ap - ab.ap >= 3 then
					puntos += 7
				elseif t.team ~= u.team and ab.area and ab.area.shape ~= "single" then
					puntos += 2
				end
			end
		elseif tipo == "mp" then
			puntos += if cerca > u.mp + 5 then 4 else 0
		elseif tipo == "swap" then
			if blanco == nil then
				continue
			end
			if blanco.team == u.team then
				-- Roca se cambia por un aliado herido y amenazado
				if u.cls == "roca" and blanco.hp < blanco.max_hp * 0.5 and amenaza(m, blanco) <= 2 then
					puntos += 16
				end
			elseif not CUERPO[u.cls] and cerca <= 1 then
				puntos += 3
			end
		elseif tipo == "retreat" then
			if cerca <= 2 then
				puntos += 6
			end
		elseif tipo == "teleport" or tipo == "dash" then
			-- huida: saltar lejos del cuerpo a cuerpo
			if #objetivos == 0 and not CUERPO[u.cls] and cerca <= 1 and not m:enemigoAlLado(casilla, u.team, u.id) then
				puntos += 7
			end
		elseif tipo == "behind" then
			-- la asesina se cuela a la espalda si luego puede golpear
			if blanco and blanco.team ~= u.team and dist(origen, blanco.pos) > 1 and u.ap - ab.ap >= 3 then
				puntos += 8
			end
		elseif tipo == "approach" then
			if blanco and blanco.team ~= u.team and cerca > 5 then
				puntos += 3
			end
		elseif tipo == "cleanse" then
			for _, t in objetivos do
				if t.team == u.team then
					for _, s in t.statuses do
						if Motor.PURIFICABLES[s.id] then
							puntos += 6
						end
					end
				end
			end
		elseif tipo == "spawn_obstacle" then
			-- barriles junto a enemigos (para hacerlos estallar) o cajas que corten el paso
			local clase = ef.kind or "crate"
			for _, p in area do
				if not m:libre(p) then
					continue
				end
				for _, e in m.state.units do
					if not e.alive or (e.team ~= u.team and Motor.invisible(e)) then
						continue
					end
					if clase == "barrel" and distDiagonal(e.pos, p) <= 1 then
						puntos += if e.team ~= u.team then 2.5 else -3
					elseif clase == "crate" and e.team ~= u.team and CUERPO[e.cls] and dist(e.pos, origen) <= 4 then
						if dist(p, e.pos) == 1 and dist(p, origen) < dist(e.pos, origen) then
							puntos += 3
						end
					end
				end
			end
		elseif tipo == "bramble" then
			-- cerrar el paso al guerrero enemigo que se acerca
			for _, e in m:vivos(1 - u.team) do
				if CUERPO[e.cls] and dist(e.pos, origen) <= 4 then
					for _, p in area do
						if dist(p, e.pos) == 1 and dist(p, origen) < dist(e.pos, origen) then
							puntos += 2
						end
					end
				end
			end
		end
	end
	return puntos
end

type Lanzamiento = { puntos: number, ability: string, cell: number }

local function mejorLanzamiento(m: Motor.Motor, id: number, origen: number, romper: boolean): Lanzamiento
	local u = m:unidad(id)
	local mejor: Lanzamiento = { puntos = 0, ability = "", cell = origen }
	for _, abId in Datos.CLASES[u.cls].abilities do
		local ab = Datos.HABILIDADES[abId]
		if u.ap < ab.ap or (u.cooldowns[abId] or 0) > 0 then
			continue
		end
		if not romper and not alguienCerca(m, ab, origen) then
			continue
		end
		local aAlguien = ab.target == "enemy" or ab.target == "ally" or ab.target == "unit"
		for _, casilla in m:objetivos(id, abId, origen, false, aAlguien) do
			if m:errorLanzar(id, abId, casilla, origen, true) == "" then
				local p = puntuar(m, u, abId, ab, casilla, origen, romper)
				if p > mejor.puntos then
					mejor = { puntos = p, ability = abId, cell = casilla }
				end
			end
		end
	end
	return mejor
end

--- Siguiente acción de la unidad 'id'. 'respirar' (opcional) se llama a menudo para que el
--- servidor pueda repartir el cálculo entre varios fotogramas.
function IA.siguiente(m: Motor.Motor, id: number, respirar: (() -> ())?): Motor.Accion
	local u = m:unidad(id)
	local pausa = respirar or function() end
	-- 1) Mejor lanzamiento desde la posición actual
	local mejor = mejorLanzamiento(m, id, u.pos, false)
	if mejor.puntos > 0.5 then
		return { type = "cast", unit = id, ability = mejor.ability, cell = mejor.cell }
	end
	-- 2) Moverse a una casilla desde la que se pueda lanzar algo bueno
	if u.mp > 0 then
		local alcance = m:alcanzables(id)
		local casillas: { number } = {}
		for c in alcance do
			table.insert(casillas, c)
		end
		table.sort(casillas) -- orden estable => determinista
		local destino: number? = nil
		local mejorPuntos = 0.5
		for _, c in casillas do
			if c == u.pos then
				continue
			end
			pausa()
			local b = mejorLanzamiento(m, id, c, false)
			local p = b.puntos - alcance[c].cost * 0.3 + puntosPosicion(m, u, c) * 0.2
			if b.puntos > 0.5 and p > mejorPuntos then
				mejorPuntos = p
				destino = c
			end
		end
		if destino then
			return { type = "move", unit = id, cell = destino }
		end
		-- 3) Recolocarse: acercarse o mantener distancia según el rol
		mejorPuntos = puntosPosicion(m, u, u.pos) + 0.01
		for _, c in casillas do
			local p = puntosPosicion(m, u, c) - alcance[c].cost * 0.01
			if p > mejorPuntos then
				mejorPuntos = p
				destino = c
			end
		end
		if destino and destino ~= u.pos then
			return { type = "move", unit = id, cell = destino }
		end
	end
	-- 4) Atascado: abrir paso rompiendo obstáculos que estorban
	local abrir = mejorLanzamiento(m, id, u.pos, true)
	if abrir.puntos > 0.5 then
		return { type = "cast", unit = id, ability = abrir.ability, cell = abrir.cell }
	end
	return { type = "end_turn", unit = id }
end

return IA
