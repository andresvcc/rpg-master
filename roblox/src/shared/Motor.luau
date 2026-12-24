--!strict
--!optimize 2
--!native
-- Motor de combate: estado + reglas + resolución de acciones. Traducción fiel de
-- core/combat_engine.gd (pruebas/comparar.luau lo comprueba paso a paso).
-- - Determinista: el azar sale de un xorshift32 guardado en el propio estado.
-- - Sin nada de Roblox: aplicar(accion) devuelve una lista de eventos que la pantalla reproduce.
-- - Los ids de personaje y los equipos empiezan en 0, como en el original.
local Azar = require(script.Parent.Azar)
local Casilla = require(script.Parent.Casilla)
local Datos = require(script.Parent.Datos)
local Mapa = require(script.Parent.Mapa)

export type Accion = { type: string, unit: number?, team: number?, cell: number?, ability: string? }
export type Evento = { [string]: any }
export type Unidad = { [string]: any }

local de, xy, dist = Casilla.de, Casilla.xy, Casilla.dist

local DIRS = { 256, -256, 1, -1 }
local TAPAN = { rock = true, tree = true, bramble = true, stone = true, crate = true, barrel = true }
local DANO_CHOQUE = 5 -- por casilla de empuje no recorrida
local MAX_RONDAS = 50 -- al superarlo gana el equipo con más % de vida total
local LEJOS_DESDE = 4
local PURIFICABLES = { burn = true, poison = true, rooted = true, weak = true, marked = true, chill = true }
local TIPO_CASILLA = { ["#"] = "rock", T = "tree", c = "crate", b = "barrel", o = "void", w = "void" }

local Motor = {}
Motor.__index = Motor
Motor.PURIFICABLES = PURIFICABLES

export type Motor = typeof(setmetatable({} :: { state: any }, Motor))

-- =============================================================================
-- Configuración
-- =============================================================================

--- equipos: { { clase, ... }, { clase, ... } }
function Motor.nuevo(equipos: { { string } }, semilla: number): Motor
	local filas = Mapa.filas(semilla)
	local w, h = #filas[1], #filas
	local cells = {}
	local starts: { { number } } = { {}, {} }
	local obstacles = {}
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local ch = string.sub(filas[y + 1], x + 1, x + 1)
			local tipo = TIPO_CASILLA[ch] or "floor"
			cells[y * w + x + 1] = tipo
			if Datos.VIDA_OBSTACULO[tipo] then
				obstacles[de(x, y)] = Datos.VIDA_OBSTACULO[tipo]
			end
			if ch == "A" then
				table.insert(starts[1], de(x, y))
			elseif ch == "B" then
				table.insert(starts[2], de(x, y))
			end
		end
	end
	local rng = semilla % 4294967296
	if rng == 0 then
		rng = 0x2545F491
	end
	local units = {}
	for t = 1, 2 do
		for i, cls in equipos[t] do
			local def = Datos.CLASES[cls]
			table.insert(units, {
				id = #units, cls = cls, team = t - 1, name = def.name,
				pos = starts[t][i], hp = def.hp, max_hp = def.hp,
				base_ap = def.ap, base_mp = def.mp, ap = def.ap, mp = def.mp,
				init = def.init, alive = true, statuses = {},
				cooldowns = {}, casts_turn = {}, casts_target = {},
			})
		end
	end
	return setmetatable({
		state = {
			w = w, h = h, cells = cells, starts = starts,
			units = units, order = {}, turn_idx = 0, round = 0,
			phase = "placement", winner = -1, rng = rng,
			ready = { false, false }, brambles = {}, obstacles = obstacles,
		} :: any,
	}, Motor)
end

--- Envuelve un estado recibido por la red (para que el cliente pueda consultar las reglas).
function Motor.deEstado(estado: any): Motor
	return setmetatable({ state = estado }, Motor)
end

-- =============================================================================
-- Consultas de tablero
-- =============================================================================

function Motor.dentro(self: Motor, p: number): boolean
	local x, y = xy(p)
	return x >= 0 and y >= 0 and x < self.state.w and y < self.state.h
end

local function indice(self: Motor, p: number): number
	local x, y = xy(p)
	return y * self.state.w + x + 1
end

function Motor.zarzaEn(self: Motor, p: number): any
	local zarzas = self.state.brambles
	if #zarzas == 0 then
		return nil
	end
	for _, b in zarzas do
		if b.pos == p then
			return b
		end
	end
	return nil
end

function Motor.tipo(self: Motor, p: number): string
	local s = self.state
	local x, y = p // 256 - 64, p % 256 - 64
	if x < 0 or y < 0 or x >= s.w or y >= s.h then
		return "void"
	end
	local b = self:zarzaEn(p)
	if b then
		return b.kind or "bramble"
	end
	return s.cells[y * s.w + x + 1]
end

--- ¿Hay un obstáculo rompible en p? (todos los obstáculos lo son)
function Motor.rompible(self: Motor, p: number): boolean
	return self.state.obstacles[p] ~= nil or self:zarzaEn(p) ~= nil
end

function Motor.vidaObstaculo(self: Motor, p: number): number
	local b = self:zarzaEn(p)
	if b then
		return b.hp or 1
	end
	return self.state.obstacles[p] or 0
end

--- Id del personaje vivo que hay en p, o -1.
function Motor.unidadEn(self: Motor, p: number, ignorar: number?): number
	for _, u in self.state.units do
		if u.pos == p and u.alive and u.id ~= ignorar then
			return u.id
		end
	end
	return -1
end

function Motor.pisable(self: Motor, p: number): boolean
	return self:tipo(p) == "floor"
end

function Motor.libre(self: Motor, p: number, ignorar: number?): boolean
	return self:tipo(p) == "floor" and self:unidadEn(p, ignorar) == -1
end

function Motor.tapaVision(self: Motor, p: number, ignorar: number?): boolean
	return TAPAN[self:tipo(p)] == true or self:unidadEn(p, ignorar) ~= -1
end

function Motor.unidad(self: Motor, id: number): Unidad
	return self.state.units[id + 1]
end

function Motor.idActual(self: Motor): number
	local s = self.state
	if s.phase ~= "battle" or #s.order == 0 then
		return -1
	end
	return s.order[s.turn_idx + 1]
end

function Motor.vivos(self: Motor, equipo: number): { Unidad }
	local r = {}
	for _, u in self.state.units do
		if u.alive and u.team == equipo then
			table.insert(r, u)
		end
	end
	return r
end

function Motor.tieneEstado(u: Unidad, id: string): boolean
	for _, s in u.statuses do
		if s.id == id then
			return true
		end
	end
	return false
end

function Motor.invisible(u: Unidad): boolean
	return Motor.tieneEstado(u, "stealth")
end

function Motor.enemigoAlLado(self: Motor, p: number, equipo: number, ignorar: number?, saltarInvisibles: boolean?): boolean
	for _, d in DIRS do
		local id = self:unidadEn(p + d, ignorar)
		if id ~= -1 then
			local u = self:unidad(id)
			if u.team ~= equipo and not (saltarInvisibles and Motor.invisible(u)) then
				return true
			end
		end
	end
	return false
end

--- Línea de visión con recorrido "supercover" entre centros de casilla.
--- Al pasar justo por una esquina solo se bloquea si ambas casillas bloquean.
function Motor.hayVision(self: Motor, a: number, b: number, ignorar: number?): boolean
	local ax, ay = xy(a)
	local bx, by = xy(b)
	local dx, dy = math.abs(bx - ax), math.abs(by - ay)
	local sx = if bx > ax then 256 else -256
	local sy = if by > ay then 1 else -1
	local p = a
	local err = dx - dy
	dx *= 2
	dy *= 2
	while p ~= b do
		if err > 0 then
			p += sx
			err -= dy
		elseif err < 0 then
			p += sy
			err += dx
		else
			local c1, c2 = p + sx, p + sy
			if c1 ~= b and c2 ~= b and self:tapaVision(c1, ignorar) and self:tapaVision(c2, ignorar) then
				return false
			end
			p += sx + sy
			err += dx - dy
		end
		if p ~= b and self:tapaVision(p, ignorar) then
			return false
		end
	end
	return true
end

--- Casillas alcanzables con los PM actuales (Dijkstra): { [casilla] = { cost, prev } }.
--- Zona de control: salir de una casilla pegada a un enemigo cuesta 1 PM extra.
--- Un enemigo invisible no cuenta: ni bloquea el cálculo ni frena.
function Motor.alcanzables(self: Motor, id: number): { [number]: { cost: number, prev: number } }
	local u = self:unidad(id)
	local res = { [u.pos] = { cost = 0, prev = u.pos } }
	local frontera: { number } = { u.pos }
	while #frontera > 0 do
		local mejor = 1
		for i = 2, #frontera do
			if res[frontera[i]].cost < res[frontera[mejor]].cost then
				mejor = i
			end
		end
		local cur = table.remove(frontera, mejor) :: number
		local coste = res[cur].cost + (if self:enemigoAlLado(cur, u.team, id, true) then 2 else 1)
		if coste > u.mp then
			continue
		end
		for _, d in DIRS do
			local n = cur + d
			if not self:pisable(n) then
				continue
			end
			local otro = self:unidadEn(n, id)
			if otro ~= -1 then
				local o = self:unidad(otro)
				if o.team == u.team or not Motor.invisible(o) then
					continue
				end
			end
			if res[n] == nil or res[n].cost > coste then
				res[n] = { cost = coste, prev = cur }
				if not table.find(frontera, n) then
					table.insert(frontera, n)
				end
			end
		end
	end
	return res
end

function Motor.camino(alcance: { [number]: { cost: number, prev: number } }, destino: number): { number }
	if alcance[destino] == nil then
		return {}
	end
	local camino = { destino }
	local cur = destino
	while alcance[cur].prev ~= cur do
		cur = alcance[cur].prev
		table.insert(camino, 1, cur)
	end
	return camino
end

local function forma(ab: any): string
	return ab.cast or (if ab.line then "line" else "any")
end

--- ¿Está p dentro del alcance (forma, distancia y visión) lanzando desde 'desde'?
function Motor.enAlcance(self: Motor, id: number, ab: any, desde: number, p: number, sinVision: boolean?): boolean
	local px, py = xy(p)
	local fx, fy = xy(desde)
	local dx, dy = math.abs(px - fx), math.abs(py - fy)
	local f = forma(ab)
	if f == "line" and dx ~= 0 and dy ~= 0 then
		return false
	elseif f == "diag" and dx ~= dy then
		return false
	elseif f == "star" and dx ~= 0 and dy ~= 0 and dx ~= dy then
		return false
	end
	local d = if f == "diag" or f == "star" then math.max(dx, dy) else dx + dy
	if d < ab.range[1] or d > ab.range[2] then
		return false
	end
	if self:tipo(p) == "void" then
		return false
	end
	return not (ab.los and not sinVision and d > 0 and not self:hayVision(desde, p, id))
end

--- Casillas objetivo válidas para una habilidad desde 'origen' (por defecto, donde está).
--- 'soloOcupadas' se salta las casillas sin nadie ni nada que romper (lo usa la IA para ir rápido).
function Motor.objetivos(self: Motor, id: number, abId: string, origen: number?, sinVision: boolean?, soloOcupadas: boolean?): { number }
	local ab = Datos.HABILIDADES[abId]
	local desde = origen or self:unidad(id).pos
	if ab.target == "self" then
		return { desde }
	end
	local r = {}
	local fx, fy = xy(desde)
	local rmax = ab.range[2]
	for y = math.max(0, fy - rmax), math.min(self.state.h - 1, fy + rmax) do
		for x = math.max(0, fx - rmax), math.min(self.state.w - 1, fx + rmax) do
			local p = de(x, y)
			if soloOcupadas and p ~= desde and self:unidadEn(p) == -1 and not self:rompible(p) then
				continue
			end
			if self:enAlcance(id, ab, desde, p, sinVision) then
				table.insert(r, p)
			end
		end
	end
	return r
end

--- Dirección (pasos de -1/0/1) de una casilla hacia otra: dx, dy.
local function dir8xy(desde: number, hasta: number): (number, number)
	local fx, fy = xy(desde)
	local hx, hy = xy(hasta)
	local dx, dy = hx - fx, hy - fy
	if dx == 0 and dy == 0 then
		return 0, 1
	end
	if math.abs(dx) >= 2 * math.abs(dy) then
		return math.sign(dx), 0
	end
	if math.abs(dy) >= 2 * math.abs(dx) then
		return 0, math.sign(dy)
	end
	return math.sign(dx), math.sign(dy)
end

function Motor.dir8(desde: number, hasta: number): number
	local dx, dy = dir8xy(desde, hasta)
	return dx * 256 + dy
end
local dir8 = Motor.dir8

--- Casillas afectadas. 'origen' es la posición del lanzador (orienta líneas y conos).
function Motor.area(self: Motor, abId: string, centro: number, origen: number?): { number }
	local area = Datos.HABILIDADES[abId].area
	if area == nil or area.shape == "single" then
		return { centro }
	end
	local f: string = area.shape
	local r: number = area.r or 1
	local dx, dy = dir8xy(origen or centro, centro)
	local dir, perp = dx * 256 + dy, -dy * 256 + dx
	local todas = {}
	if f == "line" then
		for i = 0, r do
			table.insert(todas, centro + dir * i)
		end
	elseif f == "perp" then
		for i = -r, r do
			table.insert(todas, centro + perp * i)
		end
	elseif f == "cone" then
		for i = 0, r do
			for j = -i, i do
				table.insert(todas, centro + dir * i + perp * j)
			end
		end
	else
		for y = -r, r do
			for x = -r, r do
				local ax, ay = math.abs(x), math.abs(y)
				if f == "square"
					or (f == "circle" and ax + ay <= r)
					or (f == "cross" and (x == 0 or y == 0))
					or (f == "xcross" and ax == ay)
					or (f == "ring" and ax + ay == r)
				then
					table.insert(todas, centro + x * 256 + y)
				end
			end
		end
	end
	local res = {}
	local vistas = {}
	for _, p in todas do
		if self:dentro(p) and not vistas[p] then
			vistas[p] = true
			table.insert(res, p)
		end
	end
	return res
end

local function tieneEfecto(ab: any, a: string, b: string?): boolean
	for _, ef in ab.effects do
		if ef.type == a or ef.type == b then
			return true
		end
	end
	return false
end

function Motor.haceDano(ab: any): boolean
	return tieneEfecto(ab, "damage", "drain")
end

function Motor.empuja(ab: any): boolean
	return tieneEfecto(ab, "push")
end

function Motor.esCarga(ab: any): boolean
	return tieneEfecto(ab, "dash", "teleport")
end

function Motor.empujable(self: Motor, p: number): boolean
	return self:dentro(p) and self.state.obstacles[p] ~= nil and self:zarzaEn(p) == nil
		and Datos.EMPUJABLE[self.state.cells[indice(self, p)]] == true
end

--- Devuelve "" si se puede lanzar, o el motivo si no.
function Motor.errorLanzar(self: Motor, id: number, abId: string, casilla: number, origen: number?, alcanceVisto: boolean?): string
	local u = self:unidad(id)
	if not table.find(Datos.CLASES[u.cls].abilities, abId) then
		return "habilidad desconocida"
	end
	local ab = Datos.HABILIDADES[abId]
	local desde: number = origen or u.pos
	if u.ap < ab.ap then
		return "PA insuficientes"
	end
	if (u.cooldowns[abId] or 0) > 0 then
		return "en recarga"
	end
	if ab.per_turn and (u.casts_turn[abId] or 0) >= ab.per_turn then
		return "límite por turno"
	end
	if ab.target == "self" then
		casilla = desde
	end
	if not alcanceVisto and not self:enAlcance(id, ab, desde, casilla) then
		return "fuera de alcance o sin visión"
	end
	local tid = if casilla == desde then id else self:unidadEn(casilla, id)
	local t: Unidad? = if tid ~= -1 then self:unidad(tid) else nil
	-- una unidad enemiga invisible no se puede señalar directamente
	if t and tid ~= id and t.team ~= u.team and Motor.invisible(t) then
		return "objetivo invisible"
	end
	if ab.target == "enemy" then
		if t == nil and self:rompible(casilla) and Motor.haceDano(ab) then
			-- los ataques también rompen obstáculos
		elseif t == nil or t.team == u.team then
			return "requiere un enemigo"
		end
	elseif ab.target == "ally" then
		if t == nil or t.team ~= u.team then
			return "requiere un aliado"
		end
	elseif ab.target == "unit" then
		if t == nil and self:empujable(casilla) and Motor.empuja(ab) then
			-- también se pueden empujar cajas y barriles
		elseif t == nil or tid == id then
			return "requiere una unidad"
		end
	elseif ab.target == "empty" then
		if not self:libre(casilla, id) or casilla == desde then
			return "requiere una casilla libre"
		end
	elseif ab.target == "cell" then
		if casilla == desde and ab.range[1] > 0 then
			return "elige otra casilla"
		end
	end
	if ab.clear_path then
		local cx, cy = xy(casilla)
		local fx, fy = xy(desde)
		local paso = math.sign(cx - fx) * 256 + math.sign(cy - fy)
		local p = desde + paso
		while p ~= casilla do
			if not self:libre(p, id) then
				return "camino bloqueado"
			end
			p += paso
		end
	end
	if ab.per_target and tid ~= -1 then
		local por = u.casts_target[abId]
		if por and (por[tostring(tid)] or 0) >= ab.per_target then
			return "límite por objetivo"
		end
	end
	return ""
end

--- Bonificación (%) por distancia: por cada casilla más allá de 4.
function Motor.bonoLejos(ef: any, desde: number, hasta: number): number
	if ef.far_bonus == nil then
		return 0
	end
	return ef.far_bonus * math.max(0, dist(desde, hasta) - LEJOS_DESDE)
end

--- Multiplicador (%) del daño que inflige una unidad según sus estados.
function Motor.multSalida(u: Unidad): number
	local m = 100
	for _, s in u.statuses do
		if s.id == "might" then
			m += s.value
		elseif s.id == "stealth" then
			m += 50
		elseif s.id == "weak" then
			m -= s.value
		end
	end
	return math.max(10, m)
end

local function multEntrada(u: Unidad): number
	local pct = 100
	for _, s in u.statuses do
		if s.id == "marked" then
			pct += s.value
		elseif s.id == "guard" then
			pct -= s.value
		end
	end
	return pct
end

--- Efectos esperados sobre cada unidad, sin tocar el estado ni el azar:
--- { { unit, min, max, kind = "damage" | "heal" } }
function Motor.prever(self: Motor, id: number, abId: string, casilla: number): { any }
	local u = self:unidad(id)
	local ab = Datos.HABILIDADES[abId]
	if ab.target == "self" then
		casilla = u.pos
	end
	local res = {}
	local carga = tieneEfecto(ab, "dash")
	local mult = Motor.multSalida(u)
	local afecta = ab.affects or "all"
	for _, p in self:area(abId, casilla, u.pos) do
		local tid = self:unidadEn(p)
		if tid == -1 or (carga and p == casilla) then
			continue
		end
		local t = self:unidad(tid)
		if (afecta == "enemies" and t.team == u.team) or (afecta == "allies" and t.team ~= u.team) then
			continue
		end
		for _, ef in ab.effects do
			if ef.type == "damage" or ef.type == "drain" then
				local pct = multEntrada(t)
				local fm = 100 + Motor.bonoLejos(ef, u.pos, t.pos)
				local function calc(v: number): number
					return math.max(1, v * fm // 100 * mult // 100 * pct // 100)
				end
				table.insert(res, { unit = tid, min = calc(ef.min), max = calc(ef.max), kind = "damage" })
			elseif ef.type == "heal" then
				local falta = t.max_hp - t.hp
				table.insert(res, { unit = tid, min = math.min(ef.min, falta), max = math.min(ef.max, falta), kind = "heal" })
			end
		end
	end
	return res
end

-- =============================================================================
-- Resolución (funciones internas)
-- =============================================================================

local function tirar(self: Motor, lo: number, hi: number): number
	local x = Azar.siguiente(self.state.rng)
	self.state.rng = x
	return lo + x % (hi - lo + 1)
end

--- Quita la invisibilidad (al atacar o al recibir daño).
local function revelar(t: Unidad, ev: { Evento })
	for i = #t.statuses, 1, -1 do
		if t.statuses[i].id == "stealth" then
			table.remove(t.statuses, i)
			table.insert(ev, { t = "status_end", unit = t.id, status = "stealth" })
		end
	end
end

local function danar(self: Motor, t: Unidad, base: number, src: number, ev: { Evento }, origen: string?): number
	if not t.alive then
		return 0
	end
	local fuente = origen or "attack"
	if src >= 0 and fuente == "attack" then
		base = base * Motor.multSalida(self:unidad(src)) // 100
	end
	local cant = math.max(1, base * multEntrada(t) // 100)
	-- el escudo absorbe primero
	local absorbido = 0
	for _, s in t.statuses do
		if s.id == "shield" and s.value > 0 then
			absorbido = math.min(s.value, cant)
			s.value -= absorbido
			cant -= absorbido
		end
	end
	if absorbido > 0 then
		table.insert(ev, { t = "absorb", unit = t.id, amount = absorbido })
		if cant <= 0 then
			return 0
		end
	end
	t.hp = math.max(0, t.hp - cant)
	if src ~= t.id then
		revelar(t, ev)
	end
	table.insert(ev, { t = "damage", unit = t.id, amount = cant, hp = t.hp, src = src, source = fuente })
	if t.hp <= 0 then
		t.alive = false
		table.insert(ev, { t = "death", unit = t.id })
	end
	return cant
end

local golpearObstaculo: (self: Motor, p: number, cant: number, ev: { Evento }) -> ()

--- Un barril roto explota y daña todo lo que tiene alrededor (también otros obstáculos).
local function explotarBarril(self: Motor, c: number, ev: { Evento })
	table.insert(ev, { t = "blast", cell = c })
	for dy = -1, 1 do
		for dx = -1, 1 do
			if dx == 0 and dy == 0 then
				continue
			end
			local p = c + dx * 256 + dy
			local cant = tirar(self, Datos.EXPLOSION_BARRIL.min, Datos.EXPLOSION_BARRIL.max)
			local id = self:unidadEn(p)
			if id ~= -1 then
				danar(self, self:unidad(id), cant, -1, ev, "blast")
			elseif self:rompible(p) then
				golpearObstaculo(self, p, cant, ev)
			end
		end
	end
end

function golpearObstaculo(self: Motor, p: number, cant: number, ev: { Evento })
	local s = self.state
	local b = self:zarzaEn(p)
	if b then
		b.hp = math.max(0, (b.hp or 1) - cant)
		table.insert(ev, { t = "obstacle_damage", cell = p, amount = cant, hp = b.hp })
		if b.hp <= 0 then
			table.remove(s.brambles, table.find(s.brambles, b))
			table.insert(ev, { t = "obstacle_break", cell = p, kind = b.kind or "bramble" })
		end
		return
	end
	if s.obstacles[p] == nil then
		return
	end
	local tipo = s.cells[indice(self, p)]
	local hp = math.max(0, s.obstacles[p] - cant)
	s.obstacles[p] = hp
	table.insert(ev, { t = "obstacle_damage", cell = p, amount = cant, hp = hp })
	if hp <= 0 then
		s.obstacles[p] = nil
		s.cells[indice(self, p)] = "floor"
		table.insert(ev, { t = "obstacle_break", cell = p, kind = tipo })
		if tipo == "barrel" then
			explotarBarril(self, p, ev)
		end
	end
end

local function danarObstaculos(self: Motor, area: { number }, ef: any, ev: { Evento }, saltarEmpujables: boolean)
	for _, p in area do
		-- las habilidades que empujan desplazan cajas y barriles en vez de romperlos
		if saltarEmpujables and self:empujable(p) then
			continue
		end
		if self:rompible(p) then
			golpearObstaculo(self, p, tirar(self, ef.min, ef.max) * (ef.obstacle_mult or 1), ev)
		end
	end
end

local function ponerEstado(t: Unidad, id: string, turnos: number, valor: number, src: number, ev: { Evento })
	for _, s in t.statuses do
		if s.id == id then
			s.turns = math.max(s.turns, turnos)
			s.value = math.max(s.value, valor)
			table.insert(ev, { t = "status", unit = t.id, status = id, turns = s.turns })
			return
		end
	end
	table.insert(t.statuses, { id = id, turns = turnos, value = valor, src = src })
	table.insert(ev, { t = "status", unit = t.id, status = id, turns = turnos })
end

local function empujar(self: Motor, t: Unidad, dir: number, n: number, ev: { Evento })
	if dir == 0 then
		return
	end
	local camino = { t.pos }
	local quedan = n
	while quedan > 0 do
		local sig = t.pos + dir
		if not self:libre(sig) then
			break
		end
		t.pos = sig
		table.insert(camino, sig)
		quedan -= 1
	end
	table.insert(ev, { t = "push", unit = t.id, path = camino, collide = quedan > 0 })
	if quedan > 0 then
		local delante = t.pos + dir
		local golpeado = self:unidadEn(delante)
		danar(self, t, DANO_CHOQUE * quedan, -1, ev, "collision")
		if golpeado ~= -1 then
			danar(self, self:unidad(golpeado), DANO_CHOQUE * quedan // 2, -1, ev, "collision")
		elseif self:rompible(delante) then
			golpearObstaculo(self, delante, DANO_CHOQUE * quedan * 2, ev)
		end
	end
end

--- Empuja una caja o un barril. Si cae al agua se hunde; si choca, hace daño
--- (a la unidad contra la que choca y al propio objeto: un barril puede estallar).
local function empujarObstaculo(self: Motor, p: number, dir: number, n: number, ev: { Evento })
	if dir == 0 or not self:empujable(p) then
		return
	end
	local s = self.state
	local tipo = s.cells[indice(self, p)]
	local hp = s.obstacles[p]
	local cur = p
	local camino = { p }
	local quedan = n
	local hunde = false
	while quedan > 0 do
		local sig = cur + dir
		if self:dentro(sig) and s.cells[indice(self, sig)] == "void" and self:zarzaEn(sig) == nil then
			cur = sig
			table.insert(camino, sig)
			hunde = true
			break
		end
		if not self:libre(sig) then
			break
		end
		cur = sig
		table.insert(camino, sig)
		quedan -= 1
	end
	s.obstacles[p] = nil
	s.cells[indice(self, p)] = "floor"
	table.insert(ev, { t = "obstacle_move", from = p, to = cur, kind = tipo, path = camino, sink = hunde })
	if hunde then
		return
	end
	s.cells[indice(self, cur)] = tipo
	s.obstacles[cur] = hp
	if quedan > 0 then
		local delante = cur + dir
		local golpeado = self:unidadEn(delante)
		if golpeado ~= -1 then
			danar(self, self:unidad(golpeado), DANO_CHOQUE * (quedan + 1), -1, ev, "collision")
		elseif self:rompible(delante) then
			golpearObstaculo(self, delante, DANO_CHOQUE * quedan * 2, ev)
		end
		golpearObstaculo(self, cur, DANO_CHOQUE * quedan * 2, ev)
	end
end

local function atraer(self: Motor, t: Unidad, hacia: number, n: number, ev: { Evento })
	if t.pos == hacia then
		return
	end
	local dir = dir8(t.pos, hacia)
	local camino = { t.pos }
	for _ = 1, n do
		local sig = t.pos + dir
		if sig == hacia or not self:libre(sig) then
			break
		end
		t.pos = sig
		table.insert(camino, sig)
	end
	if #camino > 1 then
		table.insert(ev, { t = "push", unit = t.id, path = camino, collide = false })
	end
end

--- Mueve a la unidad en línea recta hasta n casillas (se detiene al chocar). Sin daño.
local function deslizar(self: Motor, t: Unidad, dir: number, n: number, ev: { Evento })
	local desde = t.pos
	for _ = 1, n do
		if not self:libre(t.pos + dir, t.id) then
			break
		end
		t.pos += dir
	end
	if t.pos ~= desde then
		table.insert(ev, { t = "dash", unit = t.id, from = desde, to = t.pos })
	end
end

local function comprobarVictoria(self: Motor, ev: { Evento })
	local s = self.state
	if s.phase ~= "battle" then
		return
	end
	local a, b = #self:vivos(0), #self:vivos(1)
	if a == 0 or b == 0 then
		s.phase = "ended"
		s.winner = if a == 0 then 1 else 0
		table.insert(ev, { t = "game_over", winner = s.winner })
	end
end

local function finPorRondas(self: Motor, ev: { Evento })
	local pct = { 0, 0 }
	for t = 0, 1 do
		local hp, mx = 0, 0
		for _, u in self.state.units do
			if u.team == t then
				mx += u.max_hp
				hp += if u.alive then u.hp else 0
			end
		end
		pct[t + 1] = hp / math.max(1, mx)
	end
	self.state.phase = "ended"
	self.state.winner = if pct[1] >= pct[2] then 0 else 1
	table.insert(ev, { t = "game_over", winner = self.state.winner, reason = "rounds" })
end

local avanzar: (self: Motor, ev: { Evento }) -> ()

local function empezarTurno(self: Motor, ev: { Evento })
	local s = self.state
	local u = self:unidad(self:idActual())
	u.ap = u.base_ap
	u.mp = u.base_mp
	u.casts_turn = {}
	u.casts_target = {}
	for k, v in u.cooldowns do
		u.cooldowns[k] = math.max(0, v - 1)
	end
	-- las zarzas propias caducan al inicio del turno de su creador
	local quedan = {}
	for _, b in s.brambles do
		if b.owner == u.id then
			b.turns -= 1
			if b.turns <= 0 then
				table.insert(ev, { t = "despawn", kind = b.kind or "bramble", cell = b.pos })
				continue
			end
		end
		table.insert(quedan, b)
	end
	s.brambles = quedan
	table.insert(ev, { t = "turn_start", unit = u.id, round = s.round })

	local function stat(dmp: number, dap: number?)
		table.insert(ev, { t = "stat", unit = u.id, mp = u.mp, ap = u.ap, delta_mp = dmp, delta_ap = dap })
	end
	-- El veneno o la quemadura pueden quitar la invisibilidad de esta misma lista mientras
	-- se recorre: se avanza por índice, igual que en el original.
	local siguen = {}
	local lista = u.statuses
	local i = 1
	while i <= #lista do
		local e = lista[i]
		if e.id == "burn" or e.id == "poison" then
			danar(self, u, e.value, e.src, ev, e.id)
		elseif e.id == "chill" then
			u.ap = math.max(0, u.ap - e.value)
			stat(0, -e.value)
		elseif e.id == "rooted" then
			u.mp = math.max(0, u.mp - e.value)
			stat(-e.value)
		elseif e.id == "inspired" then
			u.ap += e.value
			stat(0, e.value)
		elseif e.id == "haste" then
			u.mp += e.value
			stat(e.value)
		elseif e.id == "regen" then
			local cant = math.min(e.value, u.max_hp - u.hp)
			if cant > 0 and u.alive then
				u.hp += cant
				table.insert(ev, { t = "heal", unit = u.id, amount = cant, hp = u.hp })
			end
		end
		e.turns -= 1
		if e.turns > 0 then
			table.insert(siguen, e)
		else
			table.insert(ev, { t = "status_end", unit = u.id, status = e.id })
		end
		i += 1
	end
	u.statuses = siguen
	comprobarVictoria(self, ev)
	if s.phase == "battle" and not u.alive then
		avanzar(self, ev)
	end
end

function avanzar(self: Motor, ev: { Evento })
	local s = self.state
	if s.phase ~= "battle" then
		return
	end
	local n = #s.order
	for _ = 1, n do
		s.turn_idx += 1
		if s.turn_idx >= n then
			s.turn_idx = 0
			s.round += 1
			if s.round > MAX_RONDAS then
				finPorRondas(self, ev)
				return
			end
		end
		if self:unidad(s.order[s.turn_idx + 1]).alive then
			break
		end
	end
	empezarTurno(self, ev)
end

local function afectadas(self: Motor, lanzador: Unidad, ab: any, area: { number }): { number }
	local r = {}
	local afecta = ab.affects or "all"
	for _, p in area do
		local id = self:unidadEn(p)
		if id == -1 then
			continue
		end
		local equipo = self:unidad(id).team
		if (afecta == "enemies" and equipo == lanzador.team) or (afecta == "allies" and equipo ~= lanzador.team) then
			continue
		end
		-- el propio lanzador no se golpea con sus áreas centradas en sí mismo
		if id == lanzador.id and afecta ~= "allies" and ab.target ~= "ally" and ab.area
			and (ab.target == "self" or Motor.esCarga(ab))
		then
			continue
		end
		table.insert(r, id)
	end
	return r
end

local function aplicarEfecto(self: Motor, lanzador: Unidad, tid: number, ef: any, origen: number, centro: number, ev: { Evento })
	local t = self:unidad(tid)
	if ef.type == "damage" then
		local dmg = tirar(self, ef.min, ef.max)
		-- francotirador: más daño cuanto más lejos esté el objetivo
		dmg = dmg * (100 + Motor.bonoLejos(ef, origen, t.pos)) // 100
		-- remate: daño doble a objetivos por debajo de cierto % de vida
		if ef.execute and t.hp * 100 <= t.max_hp * ef.execute then
			dmg *= 2
			table.insert(ev, { t = "execute", unit = t.id })
		end
		danar(self, t, dmg, lanzador.id, ev)
	elseif ef.type == "drain" then
		-- daño que cura al lanzador un % de lo infligido
		local hecho = danar(self, t, tirar(self, ef.min, ef.max), lanzador.id, ev)
		local cura = math.min(hecho * ef.pct // 100, lanzador.max_hp - lanzador.hp)
		if cura > 0 and lanzador.alive then
			lanzador.hp += cura
			table.insert(ev, { t = "heal", unit = lanzador.id, amount = cura, hp = lanzador.hp })
		end
	elseif ef.type == "heal" then
		local cant = math.min(tirar(self, ef.min, ef.max), t.max_hp - t.hp)
		t.hp += cant
		table.insert(ev, { t = "heal", unit = tid, amount = cant, hp = t.hp })
	elseif ef.type == "status" then
		ponerEstado(t, ef.id, ef.turns, ef.value, lanzador.id, ev)
	elseif ef.type == "cleanse" then
		local siguen = {}
		for _, s in t.statuses do
			if PURIFICABLES[s.id] then
				table.insert(ev, { t = "status_end", unit = t.id, status = s.id })
			else
				table.insert(siguen, s)
			end
		end
		t.statuses = siguen
	elseif ef.type == "push" then
		local src = if ef.from == "center" then centro else origen
		empujar(self, t, if t.pos ~= src then dir8(src, t.pos) else 0, ef.dist, ev)
	elseif ef.type == "pull" then
		atraer(self, t, if ef.to == "center" then centro else origen, ef.dist, ev)
	end
end

-- =============================================================================
-- Acciones
-- =============================================================================
-- { type = "place", unit, cell }  { type = "ready", team }  { type = "move", unit, cell }
-- { type = "cast", unit, ability, cell }  { type = "end_turn", unit }  { type = "surrender", team }

local ACCIONES: { [string]: (self: Motor, a: any, ev: { Evento }) -> string } = {}

function ACCIONES.place(self, a, ev)
	local s = self.state
	if s.phase ~= "placement" then
		return "no es fase de colocación"
	end
	local u = self:unidad(a.unit)
	if not table.find(s.starts[u.team + 1], a.cell) then
		return "casilla de inicio no válida"
	end
	if s.ready[u.team + 1] then
		return "equipo ya listo"
	end
	local otro = self:unidadEn(a.cell)
	if otro ~= -1 then
		self:unidad(otro).pos = u.pos
		table.insert(ev, { t = "place", unit = otro, cell = u.pos })
	end
	u.pos = a.cell
	table.insert(ev, { t = "place", unit = u.id, cell = a.cell })
	return ""
end

function ACCIONES.ready(self, a, ev)
	local s = self.state
	if s.phase ~= "placement" then
		return "no es fase de colocación"
	end
	s.ready[a.team + 1] = true
	table.insert(ev, { t = "ready", team = a.team })
	if not (s.ready[1] and s.ready[2]) then
		return ""
	end
	s.phase = "battle"
	-- iniciativa descendente; los empates, por id
	local ids = {}
	for _, u in s.units do
		table.insert(ids, u.id)
	end
	table.sort(ids, function(x, y)
		local ix, iy = self:unidad(x).init, self:unidad(y).init
		if ix ~= iy then
			return ix > iy
		end
		return x < y
	end)
	s.order = ids
	s.turn_idx = 0
	s.round = 1
	table.insert(ev, { t = "battle_start", order = table.clone(ids) })
	empezarTurno(self, ev)
	return ""
end

local function errorTurno(self: Motor, a: any): string
	if self.state.phase ~= "battle" then
		return "el combate no está en curso"
	end
	if a.unit ~= self:idActual() then
		return "no es el turno de esa unidad"
	end
	return ""
end

function ACCIONES.move(self, a, ev)
	local e = errorTurno(self, a)
	if e ~= "" then
		return e
	end
	local u = self:unidad(a.unit)
	local alcance = self:alcanzables(u.id)
	if a.cell == u.pos or alcance[a.cell] == nil then
		return "casilla inalcanzable"
	end
	local camino = Motor.camino(alcance, a.cell)
	-- si en el camino hay alguien invisible, tropieza con él: se para y lo descubre
	local hasta = #camino
	local tropiezo = -1
	for i = 2, #camino do
		local id = self:unidadEn(camino[i], u.id)
		if id ~= -1 then
			hasta = i - 1
			tropiezo = id
			break
		end
	end
	if hasta == 1 and tropiezo ~= -1 then
		revelar(self:unidad(tropiezo), ev)
		table.insert(ev, { t = "bump", unit = u.id, other = tropiezo })
		return ""
	end
	local recorrido = table.move(camino, 1, hasta, 1, {})
	local destino = recorrido[hasta]
	u.mp -= alcance[destino].cost
	u.pos = destino
	table.insert(ev, { t = "move", unit = u.id, path = recorrido, mp = u.mp })
	if tropiezo ~= -1 then
		revelar(self:unidad(tropiezo), ev)
		table.insert(ev, { t = "bump", unit = u.id, other = tropiezo })
	end
	return ""
end

function ACCIONES.cast(self, a, ev)
	local e = errorTurno(self, a)
	if e ~= "" then
		return e
	end
	local s = self.state
	local u = self:unidad(a.unit)
	local abId: string = a.ability
	local ab = Datos.HABILIDADES[abId]
	if ab == nil then
		return "habilidad desconocida"
	end
	local casilla: number = if ab.target == "self" then u.pos else a.cell
	e = self:errorLanzar(u.id, abId, casilla)
	if e ~= "" then
		return e
	end
	local principal = self:unidadEn(casilla)
	u.ap -= ab.ap
	u.casts_turn[abId] = (u.casts_turn[abId] or 0) + 1
	if principal ~= -1 then
		local por = u.casts_target[abId] or {}
		por[tostring(principal)] = (por[tostring(principal)] or 0) + 1
		u.casts_target[abId] = por
	end
	if ab.cooldown then
		u.cooldowns[abId] = ab.cooldown
	end
	table.insert(ev, { t = "cast", unit = u.id, ability = abId, cell = casilla, from = u.pos, ap = u.ap })

	local emboscada = Motor.invisible(u) and Motor.haceDano(ab)
	if emboscada then
		table.insert(ev, { t = "ambush", unit = u.id })
	end
	local origen: number = u.pos
	-- el área se calcula una vez, orientada desde la posición inicial del lanzador
	local area = self:area(abId, casilla, origen)
	local aEnemigos = ab.affects ~= "allies"
	for _, ef in ab.effects do
		if ef.type == "dash" or ef.type == "teleport" then
			local desde = u.pos
			u.pos = casilla
			table.insert(ev, { t = ef.type, unit = u.id, from = desde, to = casilla })
		elseif ef.type == "mp" then
			u.mp += ef.value
			table.insert(ev, { t = "stat", unit = u.id, mp = u.mp, ap = u.ap, delta_mp = ef.value })
		elseif ef.type == "bramble" then
			local tipo = ef.kind or "bramble"
			for _, p in area do
				if self:libre(p) and p ~= u.pos then
					table.insert(s.brambles, { pos = p, turns = ef.turns, owner = u.id, kind = tipo, hp = Datos.VIDA_OBSTACULO[tipo] or 20 })
					table.insert(ev, { t = "spawn", kind = tipo, cell = p })
				end
			end
		elseif ef.type == "swap" then
			local tid = self:unidadEn(casilla, u.id)
			if tid ~= -1 then
				local t = self:unidad(tid)
				u.pos, t.pos = t.pos, u.pos
				table.insert(ev, { t = "swap", unit = u.id, other = tid, a = u.pos, b = t.pos })
			end
		elseif ef.type == "retreat" then
			deslizar(self, u, dir8(casilla, u.pos), ef.dist, ev)
		elseif ef.type == "behind" then
			-- aparece a la espalda del objetivo (lado opuesto al lanzador)
			if self:unidadEn(casilla, u.id) ~= -1 then
				local destino = casilla + dir8(u.pos, casilla)
				if self:libre(destino) then
					local desde = u.pos
					u.pos = destino
					table.insert(ev, { t = "teleport", unit = u.id, from = desde, to = destino })
				end
			end
		elseif ef.type == "spawn_obstacle" then
			-- obstáculos permanentes (barriles o cajas) en las casillas libres del área
			local tipo = ef.kind or "crate"
			for _, p in area do
				if self:libre(p) and p ~= u.pos then
					s.cells[indice(self, p)] = tipo
					s.obstacles[p] = Datos.VIDA_OBSTACULO[tipo] or 6
					table.insert(ev, { t = "obstacle_spawn", cell = p, kind = tipo })
				end
			end
		elseif ef.type == "approach" then
			local n = math.max(0, Casilla.distDiagonal(u.pos, casilla) - 1)
			deslizar(self, u, dir8(u.pos, casilla), n, ev)
		else
			if (ef.type == "damage" or ef.type == "drain") and aEnemigos then
				danarObstaculos(self, area, ef, ev, Motor.empuja(ab))
			end
			local centro: number = if ab.target == "self" then u.pos else casilla
			for _, tid in afectadas(self, u, ab, area) do
				if self:unidad(tid).alive then
					aplicarEfecto(self, u, tid, ef, origen, centro, ev)
				end
			end
			if ef.type == "push" and aEnemigos then
				local src = if ef.from == "center" then centro else origen
				for _, p in area do
					if p ~= src and self:empujable(p) then
						empujarObstaculo(self, p, dir8(src, p), ef.dist, ev)
					end
				end
			end
		end
	end
	if emboscada then
		revelar(u, ev)
	end
	comprobarVictoria(self, ev)
	return ""
end

function ACCIONES.end_turn(self, a, ev)
	local e = errorTurno(self, a)
	if e ~= "" then
		return e
	end
	table.insert(ev, { t = "end_turn", unit = a.unit })
	avanzar(self, ev)
	return ""
end

--- Un equipo se rinde: gana el otro y termina el combate.
function ACCIONES.surrender(self, a, ev)
	local s = self.state
	if s.phase == "ended" then
		return "el combate ya terminó"
	end
	if a.team ~= 0 and a.team ~= 1 then
		return "equipo no válido"
	end
	s.phase = "ended"
	s.winner = 1 - a.team
	table.insert(ev, { t = "game_over", winner = s.winner, reason = "surrender", team = a.team })
	return ""
end

function Motor.aplicar(self: Motor, accion: Accion): (boolean, string, { Evento })
	local ev: { Evento } = {}
	local f = ACCIONES[accion.type]
	local err = if f then f(self, accion, ev) else "acción desconocida"
	return err == "", err, ev
end

return Motor
