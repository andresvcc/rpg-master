-- Simula un servidor de Roblox con varios jugadores: reloj virtual, eventos remotos (con las
-- mismas limitaciones que los de verdad) y un mundo aparte por cada jugador.
local roblox = require("@lune/roblox")
local Cargar = require("./cargar")
local Falso = require("./roblox_falso")
local Enum = roblox.Enum

local Simulador = {}

-- Reloj y tareas --------------------------------------------------------------------------
local ahora, orden = 0, 0
local dormidas: { any } = {}
Simulador.errores = {}
Simulador.destruidos = {}

local function reanudar(co: thread, ...: any)
	local ok, e = coroutine.resume(co, ...)
	if not ok and string.find(tostring(e), "Instance has been destroyed", 1, true) then
		-- en Roblox se pueden tocar objetos ya destruidos (no hacen nada); en Lune es un error
		Simulador.destruidos[string.match(debug.traceback(co), "src/[^\n]+") or "?"] = true
	elseif not ok then
		table.insert(Simulador.errores, tostring(e) .. "\n" .. debug.traceback(co))
	end
end
local function dormir(co: thread, s: number, ...: any)
	orden += 1
	table.insert(dormidas, { co = co, t = ahora + math.max(0, s), n = orden, args = table.pack(...) })
end
local task = {
	wait = function(s: number?)
		local t0 = ahora
		dormir(coroutine.running(), s or 0)
		coroutine.yield()
		return ahora - t0
	end,
	spawn = function(f: any, ...: any)
		local co = if type(f) == "thread" then f else coroutine.create(f)
		reanudar(co, ...)
		return co
	end,
	delay = function(s: number, f: any, ...: any)
		local co = coroutine.create(f)
		dormir(co, s, ...)
		return co
	end,
	defer = function(f: any, ...: any)
		local co = coroutine.create(f)
		dormir(co, 0, ...)
		return co
	end,
}
local reloj = setmetatable({
	clock = function()
		ahora += 2e-5 -- cada consulta gasta algo, para que la IA llegue a repartir su cálculo
		return ahora
	end,
}, { __index = os })
function Simulador.ahora()
	return ahora
end

-- Señales ---------------------------------------------------------------------------------
local function senal()
	local oyentes = {}
	local s = {}
	function s.Connect(_, f)
		local c = { Connected = true, f = f }
		function c.Disconnect(_)
			c.Connected = false
			local i = table.find(oyentes, c)
			if i then
				table.remove(oyentes, i)
			end
		end
		table.insert(oyentes, c)
		return c
	end
	function s.Once(self, f)
		local c
		c = self:Connect(function(...)
			c:Disconnect()
			f(...)
		end)
		return c
	end
	function s.Fire(_, ...)
		for _, c in table.clone(oyentes) do
			if c.Connected then
				task.spawn(c.f, ...)
			end
		end
	end
	function s.cuantos()
		return #oyentes
	end
	return s
end
Simulador.senal = senal

-- Lo que le falta a la librería de Lune ------------------------------------------------------
local extra: { [string]: any } = {}
local siguiente = 0
local function de(o: any): any
	local id = o:GetAttribute("_id")
	if id == nil then
		siguiente += 1
		id = siguiente
		o:SetAttribute("_id", id)
		extra[tostring(id)] = { senales = {} }
	end
	return extra[tostring(id)]
end
local function evento(clase: string, nombre: string)
	roblox.implementProperty(clase, nombre, function(o)
		local d = de(o)
		d.senales[nombre] = d.senales[nombre] or senal()
		return d.senales[nombre]
	end, function()
		error(nombre .. " es un evento")
	end)
end
evento("GuiButton", "Activated")
evento("GuiObject", "MouseEnter")
evento("GuiObject", "MouseLeave")
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(o, p)
	local d = de(o)
	d.senales["=" .. p] = d.senales["=" .. p] or senal()
	return d.senales["=" .. p]
end)
roblox.implementMethod("Model", "PivotTo", function(m, cf)
	local paso = cf * m.WorldPivot:Inverse()
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = paso * p.CFrame
		end
	end
	m.WorldPivot = cf
end)
roblox.implementMethod("Camera", "ScreenPointToRay", function(_, x, y)
	-- la prueba usa como "píxeles" las coordenadas del suelo
	return { Origin = roblox.Vector3.new(x, 100, y), Direction = roblox.Vector3.new(0, -1, 0) }
end)
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return 1700000000 + ahora
end)
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, partes, cfs)
	assert(#partes == #cfs, "BulkMoveTo con listas distintas")
	for i, p in partes do
		p.CFrame = cfs[i]
	end
end)

-- Eventos remotos: copian las tablas como Roblox y avisan de lo que Roblox estropearía ----------
Simulador.mayor = 0
local function copiar(v: any, ruta: string): (any, number)
	local t = type(v)
	if t == "table" then
		assert(getmetatable(v) == nil, "tabla con metatabla en " .. ruta)
		local n, total, texto = 0, 0, false
		local r = {}
		local peso = 2
		for k, x in v do
			total += 1
			if type(k) == "string" then
				texto = true
			else
				assert(type(k) == "number", "clave rara en " .. ruta)
				n += 1
			end
			local c, p = copiar(x, ruta .. "." .. tostring(k))
			r[k] = c
			peso += p + (if type(k) == "string" then #k + 2 else 0)
		end
		assert(not (texto and n > 0), "tabla mixta en " .. ruta)
		assert(n == 0 or #v == n, "lista con huecos en " .. ruta)
		return r, peso
	end
	assert(t == "number" or t == "string" or t == "boolean" or t == "nil", `no se puede enviar {t} en {ruta}`)
	assert(v == v, "NaN en " .. ruta)
	return v, if t == "string" then #v + 2 elseif t == "number" then 9 else 1
end
local function enviar(s: any, retraso: number, ...: any)
	local args = table.pack(...)
	local copia, peso = {}, 0
	for i = 1, args.n do
		local c, p = copiar(args[i], "arg" .. i)
		copia[i] = c
		peso += p
	end
	Simulador.mayor = math.max(Simulador.mayor, peso)
	task.delay(retraso, function()
		s:Fire(table.unpack(copia, 1, args.n))
	end)
end

--- Como enviar, pero al servidor y con el jugador delante.
local alServidor = senal()
local function enviarDe(j: any, ...: any)
	local puente = senal()
	puente:Connect(function(...)
		alServidor:Fire(j, ...)
	end)
	enviar(puente, Simulador.RETRASO, ...)
end

-- Mundos ----------------------------------------------------------------------------------
local paraCliente: { [any]: any } = {}
local jugadores: { any } = {}
local seVa = senal()
local alCerrar: { any } = {}
Simulador.guardado = {}
Simulador.avisos = {}
Simulador.RETRASO = 0.06

local function azarNuevo(semilla: number?)
	local estado = (semilla or 1) * 7919 % 2147483647 + 1
	local r = {}
	function r.NextNumber(_, a: number?, b: number?)
		estado = estado * 48271 % 2147483647
		local f = estado / 2147483647
		return if a then a + (b :: number - a) * f else f
	end
	function r.NextInteger(_, a: number, b: number)
		return a + math.floor(r:NextNumber() * (b - a + 1))
	end
	return r
end

local function valor(f: number): number
	return f * f
end
local function mezclar(a: any, b: any, f: number): any
	if type(a) == "number" then
		return a + (b - a) * f
	end
	return a:Lerp(b, f)
end

local function mundo(raiz: string, servicios: any, ws: any, pantalla: any?)
	-- Lune no calcula el tamaño en pantalla: se le da hecho
	local instancia = setmetatable({ new = function(clase, padre)
		local o = roblox.Instance.new(clase, padre)
		if clase == "ScreenGui" or clase == "Frame" then
			o.AbsoluteSize = pantalla or roblox.Vector2.new(1280, 720)
		end
		return o
	end }, { __index = roblox.Instance })
	local nodo
	local cargar
	local g = {
		GetService = function(_, n)
			if n == "ReplicatedStorage" then
				return { WaitForChild = function(_, k)
					return if k == "Remotos" then servicios.Remotos else nodo("src/shared")
				end }
			end
			return servicios[n] or error("servicio sin imitar: " .. n)
		end,
		IsLoaded = function()
			return true
		end,
		BindToClose = function(_, f)
			table.insert(alCerrar, f)
		end,
	}
	local env: { [string]: any } = {
		Instance = instancia, Enum = Enum, workspace = ws, game = g, task = task, os = reloj, warn = function(...)
			table.insert(Simulador.avisos, table.concat({ ... } :: any, " "))
		end,
		Random = { new = azarNuevo },
		TweenInfo = { new = function(t, estilo, dir)
			return { t = t or 1, estilo = estilo, dir = dir }
		end },
	}
	for _, k in { "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "Rect", "NumberSequence", "ColorSequence", "ColorSequenceKeypoint" } do
		env[k] = (roblox :: any)[k]
	end
	cargar, nodo = Cargar.nuevo("src", env)
	return cargar(raiz)
end

function Simulador.servidor()
	local function almacen()
		return {
			GetAsync = function(_, k)
				task.wait(0.1)
				return Simulador.guardado[k]
			end,
			SetAsync = function(_, k, v)
				Simulador.guardado[k] = (copiar(v, k))
			end,
		}
	end
	mundo("server/Principal", {
		DataStoreService = { GetDataStore = almacen },
		Players = { PlayerRemoving = seVa, GetPlayers = function()
			return table.clone(jugadores)
		end },
		Remotos = { WaitForChild = function(_, k)
			if k == "Pedir" then
				return { OnServerEvent = alServidor }
			end
			return { FireClient = function(_, j, ...)
				assert(table.find(jugadores, j), "FireClient a un jugador que no está")
				enviar(paraCliente[j], Simulador.RETRASO, ...)
			end }
		end },
	}, roblox.Instance.new("Workspace"))
end

--- Entra un jugador. Devuelve con qué manejar su pantalla.
function Simulador.entrar(nombre: string, pantalla: any?, tactil: boolean?)
	local j: any = { Name = nombre, DisplayName = nombre, UserId = #nombre * 1000 + string.byte(nombre) }
	table.insert(jugadores, j)
	paraCliente[j] = senal()
	local ws = roblox.Instance.new("Workspace")
	ws.Name = "W" .. nombre
	local camara = roblox.Instance.new("Camera")
	camara.ViewportSize = pantalla or roblox.Vector2.new(1280, 720)
	camara.Parent = ws
	ws.CurrentCamera = camara
	local pg = roblox.Instance.new("Folder")
	local c: any = { jugador = j, ws = ws, gui = pg, camara = camara, render = senal(), latido = senal() }
	c.entrada = { InputBegan = senal(), InputChanged = senal(), InputEnded = senal(), TouchPinch = senal() }
	c.entrada.TouchEnabled, c.entrada.KeyboardEnabled = tactil == true, tactil ~= true
	c.entrada.IsKeyDown = function()
		return false
	end
	c.entrada.GetFocusedTextBox = function()
		return nil
	end
	c.tweens = {}
	c.recibidos = {}
	paraCliente[j]:Connect(function(que, d)
		table.insert(c.recibidos, { que = que, d = d, t = ahora })
	end)
	mundo("client/Principal", {
		Players = { LocalPlayer = { WaitForChild = function()
			return pg
		end } },
		StarterGui = { SetCoreGuiEnabled = function() end },
		RunService = { RenderStepped = c.render, Heartbeat = c.latido },
		UserInputService = c.entrada,
		TweenService = {
			GetValue = function(_, f)
				return valor(f)
			end,
			Create = function(_, o, info, metas)
				local tw = { Completed = senal() }
				function tw.Play(_)
					local desde = {}
					for k in metas do
						desde[k] = o[k]
					end
					table.insert(c.tweens, { o = o, t0 = ahora, dur = info.t, desde = desde, metas = metas, tw = tw })
				end
				return tw
			end,
		},
		Remotos = { WaitForChild = function(_, k)
			if k == "Aviso" then
				return { OnClientEvent = paraCliente[j] }
			end
			return { FireServer = function(_, ...)
				enviarDe(j, ...)
			end }
		end },
	}, ws, pantalla)
	function c.enviar(...: any)
		enviarDe(j, ...)
	end
	function c.buscar(n: string): any
		return pg:FindFirstChild(n, true)
	end
	function c.pulsar(n: string)
		local b = c.buscar(n)
		assert(b, "no existe el botón " .. n)
		local o = b
		while o and o:IsA("GuiObject") do
			assert(o.Visible, n .. " no se ve")
			o = o.Parent
		end
		b.Activated:Fire()
	end
	function c.fotograma(dt: number)
		for i = #c.tweens, 1, -1 do
			local t = c.tweens[i]
			local f = math.min(1, (ahora - t.t0) / t.dur)
			pcall(function() -- si el objeto ya no existe, Roblox no protesta
				for k, meta in t.metas do
					t.o[k] = mezclar(t.desde[k], meta, f)
				end
			end)
			if f >= 1 then
				table.remove(c.tweens, i)
				t.tw.Completed:Fire()
			end
		end
		c.render:Fire(dt)
		c.latido:Fire(dt)
	end
	return c
end

--- El jugador cierra el juego.
function Simulador.irse(c: any)
	seVa:Fire(c.jugador)
	table.remove(jugadores, table.find(jugadores, c.jugador))
	c.fuera = true
end

function Simulador.cerrar()
	for _, f in alCerrar do
		f()
	end
end

--- Avanza el tiempo un fotograma para todos.
function Simulador.paso(dt: number, clientes: { any })
	ahora += dt
	for _ = 1, 50 do
		local listas = {}
		for i = #dormidas, 1, -1 do
			if dormidas[i].t <= ahora then
				table.insert(listas, table.remove(dormidas, i))
			end
		end
		if #listas == 0 then
			break
		end
		table.sort(listas, function(a, b)
			return if a.t == b.t then a.n < b.n else a.t < b.t
		end)
		-- las que se vuelvan a dormir con 0 segundos esperan al fotograma siguiente
		for _, d in listas do
			reanudar(d.co, table.unpack(d.args, 1, d.args.n))
		end
		break
	end
	for _, c in clientes do
		if not c.fuera then
			c.fotograma(dt)
		end
	end
	if #Simulador.errores > 0 then
		error("fallo en el juego:\n" .. Simulador.errores[1])
	end
end

Simulador.volcar = Falso.volcar
return Simulador
