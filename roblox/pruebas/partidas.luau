-- Juega partidas enteras con el servidor y los clientes de verdad sobre el simulador.
--   lune run pruebas/partidas [ia|linea|local|demo|abandono|todo] [semilla]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local S = require("./simulador")
local Falso = require("./roblox_falso")
local aux = Falso.nuevo()
local Datos, Motor, Red, IA, Casilla =
	aux.cargar("shared/Datos"), aux.cargar("shared/Motor"), aux.cargar("shared/Red"), aux.cargar("shared/IA"), aux.cargar("shared/Casilla")
local Enum, V3 = roblox.Enum, roblox.Vector3
local cual, semilla = process.args[1] or "todo", tonumber(process.args[2] or "1") :: number
local azar = math.random
math.randomseed(semilla)
local DT = 1 / 20

local function esperar(clientes: { any }, segundos: number, hasta: (() -> any)?): boolean
	local fin = S.ahora() + segundos
	while S.ahora() < fin do
		S.paso(DT, clientes)
		if hasta and hasta() then
			return true
		end
	end
	return hasta == nil
end

local function ultimo(c: any, que: string): any
	for i = #c.recibidos, 1, -1 do
		if c.recibidos[i].que == que then
			return c.recibidos[i].d
		end
	end
	return nil
end

local function elegirEquipo(c: any)
	local bolsa = table.clone(Datos.ORDEN)
	for _ = 1, 3 do
		c.pulsar(table.remove(bolsa, azar(#bolsa)))
	end
end

--- Clic (o toque) en una casilla, con las mismas señales que mandaría Roblox.
local function clic(c: any, m: any, casilla: number, tactil: boolean?)
	local x, y = Casilla.xy(casilla)
	local en = V3.new((x - (m.state.w - 1) / 2) * 4, (y - (m.state.h - 1) / 2) * 4, 0)
	local e = { UserInputType = if tactil then Enum.UserInputType.Touch else Enum.UserInputType.MouseMovement, Position = en, Delta = V3.new(0, 0, 0) }
	if tactil then
		for _ = 1, 2 do
			c.entrada.InputBegan:Fire(e, false)
			c.entrada.InputEnded:Fire(e, false)
		end
	else
		c.entrada.InputChanged:Fire(e, false)
		c.entrada.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton1, Position = en }, false)
	end
end

--- Segundo en el que el cliente habrá terminado de enseñar todo lo recibido.
local Tiempos = aux.cargar("shared/Tiempos")
local function libre(c: any): number
	c.vistos, c.libre = c.vistos or 0, c.libre or 0
	for i = c.vistos + 1, #c.recibidos do
		local r = c.recibidos[i]
		if r.que == "eventos" then
			c.libre = math.max(c.libre, r.t) + Tiempos.deEventos(r.d.eventos) + #r.d.eventos * DT + Tiempos.AVISO_LANZAR + 0.2
		end
	end
	c.vistos = #c.recibidos
	return c.libre
end

local contador = { acciones = 0, rechazos = 0, partidas = 0 }

--- Juega por un cliente usando su pantalla. Devuelve si ha hecho algo.
local function jugar(c: any, tactil: boolean?): boolean
	local estado = (ultimo(c, "eventos") or ultimo(c, "partida")).estado
	local inicio = ultimo(c, "partida")
	local m = Motor.deEstado(Red.decodificar(estado))
	local id = m:idActual()
	if m.state.phase ~= "battle" or not inicio.tuyos[m:unidad(id).team + 1] then
		return false
	end
	local a = IA.siguiente(m, id)
	contador.acciones += 1
	if a.type == "end_turn" then
		c.pulsar("FinTurno")
	elseif a.type == "move" then
		clic(c, m, a.cell, tactil)
	else
		c.pulsar(a.ability)
		if Datos.HABILIDADES[a.ability].target ~= "self" then
			clic(c, m, a.cell, tactil)
		end
	end
	return true
end

--- Comprueba que lo que se ve coincide con el estado del servidor.
local function comprobar(c: any)
	local d = ultimo(c, "eventos")
	if d == nil then
		return
	end
	local s = Red.decodificar(d.estado)
	local combate = c.ws:FindFirstChild("Combate")
	assert(combate, "no hay tablero")
	-- barrera de obstáculos: tantos modelos como dice el estado
	local n = 0
	for _, o in combate.Tablero:GetChildren() do
		if o.ClassName == "Model" then
			n += 1
		end
	end
	local debe = #s.brambles
	for _ in s.obstacles do
		debe += 1
	end
	assert(n == debe, `obstáculos: se ven {n} y son {debe}`)
	-- personajes: en su casilla
	local i = 0
	for _, o in combate:GetChildren() do
		if o:IsA("Model") then
			i += 1
			local u = s.units[i]
			if u.alive then
				local x, y = Casilla.xy(u.pos)
				local en = V3.new((x - (s.w - 1) / 2) * 4, 0, (y - (s.h - 1) / 2) * 4)
				local cerca = math.huge
				for _, p in o:GetDescendants() do
					if p:IsA("BasePart") then
						local q = p.CFrame.Position
						cerca = math.min(cerca, (V3.new(q.X, 0, q.Z) - en).Magnitude)
					end
				end
				assert(cerca < 1.2, `{u.name} no está en su casilla ({cerca})`)
			end
		end
	end
	assert(i == #s.units, `personajes: {i}`)
end

local function terminada(c: any): boolean
	local d = ultimo(c, "eventos")
	return d ~= nil and d.estado.phase == "ended"
end

local function partida(clientes: { any }, jugadores: { any }, tactil: boolean?)
	contador.partidas += 1
	local t0 = S.ahora()
	local vista = 0
	while not terminada(clientes[1]) do
		assert(S.ahora() - t0 < 7200, "la partida no acaba")
		local hizo = false
		for _, c in jugadores do
			local antes = #c.recibidos
			if S.ahora() > libre(c) and jugar(c, tactil) then
				hizo = true
				esperar(clientes, 8, function()
					return #c.recibidos > antes
				end)
				assert(#c.recibidos > antes, "el servidor no contesta a la acción")
				if c.recibidos[#c.recibidos].que == "rechazada" then
					contador.rechazos += 1
					error("rechazada: " .. c.recibidos[#c.recibidos].d.motivo)
				end
			end
		end
		-- cuando se ha visto todo, la pantalla y el servidor tienen que coincidir
		esperar(clientes, 0.2)
		if hizo or #jugadores == 0 then
			local cuenta = #clientes[1].recibidos
			if esperar(clientes, 20, function()
				return S.ahora() > libre(clientes[1])
			end) and #clientes[1].recibidos == cuenta then
				comprobar(clientes[1])
				vista += 1
			end
		end
	end
	esperar(clientes, 14)
	for _, c in if #jugadores > 0 then jugadores else clientes do
		assert(c.buscar("Final"), "no sale el cartel final")
	end
	comprobar(clientes[1])
	return vista, S.ahora() - t0
end

local PRUEBA: { [string]: () -> () } = {}
S.servidor()

local function nuevo(nombre: string, ...: any): any
	local c = S.entrar(nombre, ...)
	assert(esperar({ c }, 3, function()
		return c.buscar("Combatir")
	end), "no sale la selección")
	return c
end

function PRUEBA.ia()
	local c = nuevo("Ana" .. semilla)
	elegirEquipo(c)
	c.pulsar("Combatir")
	esperar({ c }, 1)
	c.pulsar("Listo")
	local n, t = partida({ c }, { c })
	print(`ia: {n} comprobaciones, {math.floor(t)} s de juego`)
	c.pulsar("Volver")
	esperar({ c }, 0.5)
	assert(c.buscar("Combatir") and not c.ws:FindFirstChild("Combate"), "no vuelve a la selección")
	assert(c.render.cuantos() == 0 and c.latido.cuantos() == 0, "quedan conexiones")
	-- otra seguida, y rendirse
	elegirEquipo(c)
	c.pulsar("Combatir")
	esperar({ c }, 1)
	c.pulsar("Listo")
	esperar({ c }, 4)
	c.pulsar("Rendirse")
	c.pulsar("Rendirse")
	esperar({ c }, 30, function()
		return c.buscar("Final")
	end)
	assert(terminada(c), "rendirse no acaba la partida")
	S.irse(c)
end

function PRUEBA.movil()
	local c = nuevo("Movil" .. semilla, roblox.Vector2.new(812, 375), true)
	elegirEquipo(c)
	c.pulsar("Combatir")
	esperar({ c }, 1)
	c.pulsar("Listo")
	local n = partida({ c }, { c }, true)
	print(`móvil: {n} comprobaciones`)
	S.irse(c)
end

function PRUEBA.demo()
	local c = nuevo("Dani" .. semilla)
	c.pulsar("demo")
	elegirEquipo(c)
	c.pulsar("Combatir")
	esperar({ c }, 1)
	local _, t = partida({ c }, {})
	print(`demo: {math.floor(t)} s de juego`)
	S.irse(c)
end

PRUEBA["local"] = function()
	local c = nuevo("Leo" .. semilla)
	c.pulsar("local")
	elegirEquipo(c)
	c.pulsar("Combatir")
	elegirEquipo(c)
	c.pulsar("Combatir")
	esperar({ c }, 1)
	-- recolocar a uno antes de empezar
	local m = Motor.deEstado(Red.decodificar(ultimo(c, "partida").estado))
	local libre
	for _, q in m.state.starts[1] do
		if m:unidadEn(q) < 0 then
			libre = q
		end
	end
	clic(c, m, m:unidad(0).pos)
	clic(c, m, libre)
	esperar({ c }, 1)
	assert(ultimo(c, "eventos").estado.units[1].pos == libre, "no recoloca")
	c.pulsar("Listo")
	esperar({ c }, 1)
	c.pulsar("Listo")
	local n = partida({ c }, { c })
	print(`local: {n} comprobaciones`)
	S.irse(c)
end

function PRUEBA.linea()
	local a, b, x = nuevo("Eva" .. semilla), nuevo("Bruno" .. semilla), nuevo("Xan" .. semilla)
	local todos = { a, b, x }
	-- el tercero juega a la vez contra la IA: las partidas no se mezclan
	elegirEquipo(x)
	x.pulsar("Combatir")
	for _, c in { a, b } do
		c.pulsar("linea")
		elegirEquipo(c)
		c.pulsar("Combatir")
		esperar(todos, 0.5)
	end
	assert(ultimo(a, "partida") and ultimo(b, "partida"), "no empareja")
	assert(ultimo(a, "partida").numero == ultimo(b, "partida").numero, "partidas distintas")
	a.pulsar("Listo")
	-- b no pulsa: a los 60 s empieza solo
	esperar(todos, 62)
	assert(ultimo(a, "eventos").estado.phase == "battle", "la colocación no caduca")
	local n = partida({ a, b, x }, { a, b })
	print(`línea: {n} comprobaciones`)
	S.irse(a)
	S.irse(b)
	S.irse(x)
end

function PRUEBA.abandono()
	local a, b = nuevo("Iris" .. semilla), nuevo("Hugo" .. semilla)
	for _, c in { a, b } do
		c.pulsar("linea")
		elegirEquipo(c)
		c.pulsar("Combatir")
		esperar({ a, b }, 0.5)
	end
	a.pulsar("Listo")
	esperar({ a, b }, 0.2)
	b.pulsar("Listo")
	esperar({ a, b }, 3)
	-- el reloj pasa el turno solo
	local turno = ultimo(a, "eventos").estado.turn_idx
	esperar({ a, b }, 50)
	assert(ultimo(a, "eventos").estado.turn_idx ~= turno, "el turno no caduca")
	-- trampas: mover a uno del rival, basura, otra partida...
	local antes = #a.recibidos
	for _, basura in { { type = "end_turn", unit = 3 }, { type = "move", unit = 5, cell = 1e300 }, { type = "cast", unit = "x" }, { type = "ready", team = 1 }, {}, { type = "place", unit = 1, cell = 2.5 } } do
		a.enviar("accion", basura)
	end
	a.enviar("accion", "hola")
	a.enviar("jugar", { modo = "ia", equipos = { { "nadie" } } })
	a.enviar("vestir", { clase = "roca", aspecto = { pelo = "mentira" } })
	a.enviar(5)
	esperar({ a, b }, 1)
	for i = antes + 1, #a.recibidos do
		assert(a.recibidos[i].que == "rechazada", "coló una trampa")
	end
	-- uno se va: gana el otro
	S.irse(b)
	esperar({ a, b }, 20, function()
		return a.buscar("Final")
	end)
	assert(terminada(a), "irse no termina la partida")
	-- vestuario: se cambia, se guarda y sigue ahí al volver
	a.pulsar("Volver")
	esperar({ a }, 0.3)
	a.pulsar("Vestuario")
	a.pulsar("peloDespues")
	a.pulsar("Al azar")
	esperar({ a }, 0.5)
	a.pulsar("Listo")
	esperar({ a }, 0.5)
	S.irse(a)
	local vuelve = S.entrar("Iris" .. semilla)
	esperar({ vuelve }, 1)
	local v1 = S.guardado["j" .. a.jugador.UserId]
	local v2 = ultimo(vuelve, "aspectos")
	assert(v1, "no guarda el vestuario")
	for k, v in v1.roca do
		assert(v2.roca[k] == v, "el vestuario no vuelve igual")
	end
	S.irse(vuelve)
	print("abandono, reloj, trampas y vestuario: bien")
end

for _, n in if cual == "todo" then { "ia", "movil", "demo", "local", "linea", "abandono" } else string.split(cual, ",") do
	local t = os.clock()
	PRUEBA[n]()
	print(string.format("  %s OK en %.0f s", n, os.clock() - t))
end
S.cerrar()
for donde in S.destruidos do
	print("toca algo ya destruido (inofensivo en Roblox):", donde)
end
for _, a in S.avisos do
	print("aviso:", a)
end
print(`OK: {contador.partidas} partidas, {contador.acciones} acciones con la interfaz, mensaje mayor ~{S.mayor} bytes, avisos {#S.avisos}`)
