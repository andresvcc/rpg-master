--!strict
-- Partidas en marcha. El servidor tiene el único estado bueno: comprueba cada acción con el
-- motor, reparte los eventos y juega los turnos de la IA. Cada partida es independiente.
local RS = game:GetService("ReplicatedStorage")
local Tactica = RS:WaitForChild("Tactica")
local Datos = require(Tactica:WaitForChild("Datos"))
local IA = require(Tactica:WaitForChild("IA"))
local Motor = require(Tactica:WaitForChild("Motor"))
local Red = require(Tactica:WaitForChild("Red"))
local Tiempos = require(Tactica:WaitForChild("Tiempos"))

local Partidas = {}
Partidas.__index = Partidas

local RESPIRO = 0.006 -- segundos de cálculo de IA por fotograma
local GRACIA = 1.5 -- margen por el retraso de la red
local MAX_ACCIONES_IA = 30 -- por turno, por si acaso

local numero = 0

--- equipos: { {clase,...}, {clase,...} }
--- jugadores: { Player?, Player? } quién maneja cada equipo (nil = IA). Puede ser el mismo en los dos.
--- opciones: { mira = quien lo ve sin jugar, aspectos = { {[clase]=aspecto}, {...} }, avisar(jugador, que, datos), alAcabar(partida) }
function Partidas.nueva(equipos: { { string } }, jugadores: { any }, opciones: any)
	numero += 1
	local self: any = setmetatable({
		numero = numero, m = Motor.nuevo(equipos, math.random(1, 2147483646)), jugadores = jugadores,
		op = opciones, viva = true, reloj = 0,
	}, Partidas)
	local aspectos = {}
	for _, u in self.m.state.units do
		table.insert(aspectos, opciones.aspectos[u.team + 1][u.cls])
	end
	local nombres = {}
	for e = 1, 2 do
		nombres[e] = if jugadores[e] then jugadores[e].DisplayName else (if e == 1 then "la IA azul" else "la IA")
	end
	if jugadores[1] ~= nil and jugadores[1] == jugadores[2] then
		nombres = { "Jugador 1", "Jugador 2" }
	end
	for _, j in self:publico() do
		opciones.avisar(j, "partida", {
			numero = numero, estado = Red.codificar(self.m.state), aspectos = aspectos, nombres = nombres,
			tuyos = { jugadores[1] == j, jugadores[2] == j },
		})
	end
	-- la IA no necesita recolocarse
	for e = 1, 2 do
		if jugadores[e] == nil then
			self:_aplicar({ type = "ready", team = e - 1 })
		end
	end
	if self.m.state.phase == "placement" and jugadores[2] and jugadores[1] ~= jugadores[2] then
		-- en línea, la colocación tiene un límite para que nadie se quede esperando
		task.delay(Tiempos.COLOCAR, function()
			for e = 0, 1 do
				if self.viva and self.m.state.phase == "placement" and not self.m.state.ready[e + 1] then
					self:_aplicar({ type = "ready", team = e })
				end
			end
		end)
	end
	return self
end

--- Jugadores que ven la partida, sin repetir.
function Partidas.publico(self: any): { any }
	local r = {}
	for _, j in { self.jugadores[1] or false, self.jugadores[2] or false, self.op.mira or false } do
		if j and not table.find(r, j) then
			table.insert(r, j)
		end
	end
	return r
end

--- Aplica una acción ya comprobada y la reparte. Devuelve lo que tarda en verse, o nil y el motivo.
function Partidas._aplicar(self: any, accion: any): (number?, string?)
	local m = self.m
	local antes = m:idActual()
	local ok, motivo, eventos = m:aplicar(accion)
	if not ok then
		return nil, motivo
	end
	local dura = Tiempos.deEventos(eventos)
	local id = m:idActual()
	if id ~= antes or #eventos == 0 then
		-- turno nuevo: el reloj empieza cuando acaba la animación
		self.limite = workspace:GetServerTimeNow() + dura + Tiempos.TURNO
	elseif self.limite then
		self.limite += dura -- el tiempo de ver las animaciones no se descuenta
	end
	local estado = Red.codificar(m.state)
	for _, j in self:publico() do
		self.op.avisar(j, "eventos", { numero = self.numero, eventos = eventos, estado = estado, limite = self.limite or 0 })
	end
	if m.state.phase == "ended" then
		self:cerrar()
	elseif m.state.phase == "battle" then
		if self.jugadores[m:unidad(id).team + 1] then
			self:_vigilarReloj()
		elseif id ~= antes then
			task.spawn(self._turnoIA, self, id, dura)
		end
	end
	return dura
end

--- Si al jugador se le acaba el tiempo, pasa el turno solo.
function Partidas._vigilarReloj(self: any)
	self.reloj += 1
	local mio = self.reloj
	task.delay(self.limite - workspace:GetServerTimeNow() + GRACIA, function()
		if self.viva and self.reloj == mio and self.m.state.phase == "battle" then
			self:_aplicar({ type = "end_turn", unit = self.m:idActual() })
		end
	end)
end

function Partidas._turnoIA(self: any, id: number, espera: number)
	local m = self.m
	task.wait(espera + 0.35)
	local function sigue(): boolean
		return self.viva and m.state.phase == "battle" and m:idActual() == id
	end
	for n = 1, MAX_ACCIONES_IA + 1 do
		if not sigue() then
			return
		end
		local t0 = os.clock()
		local accion = if n > MAX_ACCIONES_IA then { type = "end_turn", unit = id } else IA.siguiente(m, id, function()
			if os.clock() - t0 > RESPIRO then
				task.wait()
				t0 = os.clock()
			end
		end)
		if not sigue() then
			return
		end
		local dura = self:_aplicar(accion)
		if dura == nil then
			warn("La IA propuso una acción no válida:", accion.type, accion.ability)
			dura = self:_aplicar({ type = "end_turn", unit = id })
		end
		if accion.type == "end_turn" then
			return
		end
		task.wait((dura or 0) + (if accion.type == "cast" then Tiempos.AVISO_LANZAR else Tiempos.AVISO_MOVER) + 0.15)
	end
end

local function esEntero(v: any): boolean
	return type(v) == "number" and v == math.floor(v) and math.abs(v) < 1e6
end

--- Acción pedida por un jugador. Nada de lo que llega se da por bueno.
function Partidas.pedir(self: any, jugador: any, a: any): string?
	local m = self.m
	if not self.viva or type(a) ~= "table" then
		return "el combate no está en curso"
	end
	local function esSuyo(equipo: number): boolean
		return self.jugadores[equipo + 1] == jugador
	end
	local limpia: any = { type = a.type }
	if a.type == "surrender" then
		-- se rinde su equipo (si maneja los dos, el que tiene el turno)
		local id = m:idActual()
		local equipo = if id >= 0 and esSuyo(m:unidad(id).team) then m:unidad(id).team elseif esSuyo(0) then 0 else 1
		if not esSuyo(equipo) then
			return "no juegas en este combate"
		end
		limpia.team = equipo
	elseif a.type == "ready" then
		if (a.team ~= 0 and a.team ~= 1) or not esSuyo(a.team) then
			return "ese equipo no es tuyo"
		end
		limpia.team = a.team
	elseif a.type == "place" or a.type == "move" or a.type == "cast" or a.type == "end_turn" then
		if not esEntero(a.unit) or a.unit < 0 or a.unit >= #m.state.units or not esSuyo(m:unidad(a.unit).team) then
			return "ese personaje no es tuyo"
		end
		limpia.unit = a.unit
		if a.type ~= "end_turn" then
			if not esEntero(a.cell) or not m:dentro(a.cell) then
				return "casilla no válida"
			end
			limpia.cell = a.cell
		end
		if a.type == "cast" then
			if type(a.ability) ~= "string" or Datos.HABILIDADES[a.ability] == nil then
				return "habilidad desconocida"
			end
			limpia.ability = a.ability
		end
	else
		return "acción desconocida"
	end
	local _, motivo = self:_aplicar(limpia)
	return motivo
end

--- Un jugador se va: si jugaba contra otro, pierde; si no, se acaba la partida.
function Partidas.abandonar(self: any, jugador: any)
	if not self.viva then
		return
	end
	local rival = if self.jugadores[1] == jugador then self.jugadores[2] else self.jugadores[1]
	local equipo = if self.jugadores[1] == jugador then 0 else 1
	if rival and rival ~= jugador then
		self.jugadores[equipo + 1] = nil -- ya no se le envía nada
		self:_aplicar({ type = "surrender", team = equipo })
	else
		self:cerrar()
	end
end

function Partidas.cerrar(self: any)
	if self.viva then
		self.viva = false
		self.op.alAcabar(self)
	end
end

return Partidas
