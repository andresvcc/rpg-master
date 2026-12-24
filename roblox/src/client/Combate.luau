--!strict
-- Pantalla de combate. El servidor manda: aquí solo se piden acciones, se reproducen los
-- eventos que devuelve y se consultan las reglas (alcance, previsión) sobre una copia del estado.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Tactica = RS:WaitForChild("Tactica")
local Datos = require(Tactica:WaitForChild("Datos"))
local Motor = require(Tactica:WaitForChild("Motor"))
local Red = require(Tactica:WaitForChild("Red"))
local Tiempos = require(Tactica:WaitForChild("Tiempos"))
local Actor = require(script.Parent.Actor)
local Efectos = require(script.Parent.Efectos)
local HUD = require(script.Parent.HUD)
local Tablero = require(script.Parent.Tablero)
local UI = require(script.Parent.UI)

local V, hex, rad = Vector3.new, Color3.fromHex, math.rad
local Tecla = Enum.KeyCode
local TECLAS = {
	Tecla.One, Tecla.Two, Tecla.Three, Tecla.Four, Tecla.Five, Tecla.Six,
	Tecla.Seven, Tecla.Eight, Tecla.Nine, Tecla.Zero, Tecla.Minus, Tecla.Equals,
}
local PAN = {
	[Tecla.W] = Vector2.new(0, 1), [Tecla.Up] = Vector2.new(0, 1), [Tecla.S] = Vector2.new(0, -1), [Tecla.Down] = Vector2.new(0, -1),
	[Tecla.A] = Vector2.new(-1, 0), [Tecla.Left] = Vector2.new(-1, 0), [Tecla.D] = Vector2.new(1, 0), [Tecla.Right] = Vector2.new(1, 0),
}
local CAMPO = 22 -- campo de visión estrecho: casi isométrico
local INCLINA = rad(40)

local MOVER, CAMINO, ALCANCE, SIN_VISION = hex("33e073"), hex("d9ffb3"), hex("5294ff"), hex("26202e")
local AREA, CURA, BLANCO = hex("ff4026"), hex("ff80d9"), hex("ffffff")

local Combate = {}
Combate.__index = Combate

--- datos: lo que manda el servidor al empezar (ver server/Partidas.luau).
--- pedir(accion): envía una acción. alSalir(): vuelve a la selección.
function Combate.nuevo(datos: any, gui: any, pedir: (any) -> (), alSalir: () -> ())
	local m = Motor.deEstado(Red.decodificar(datos.estado))
	local self: any = setmetatable({
		datos = datos, m = m, nuevo = m, pedir = pedir, alSalir = alSalir, cola = {}, conexiones = {}, avisos = {},
		modo = "espera", ocupado = false, vivo = true, activo = -1, limite = 0,
		centro = V(0, 0, 0), giro = 45, giroMeta = 45, zoom = 58, temblor = 0, toques = 0,
	}, Combate)
	self.mundo = Instance.new("Folder")
	self.mundo.Name = "Combate"
	self.mundo.Parent = workspace
	self.tablero = Tablero.nuevo(m.state, self.mundo)
	self.fx = Efectos.nuevo(self.mundo)
	self.actores = {}
	for i, u in m.state.units do
		self.actores[u.id] = Actor.nuevo(u, datos.aspectos[i], self.tablero:aMundo(u.pos), self.mundo)
	end
	self.marca = Tablero.pieza(self.mundo, "bola", V(0.9, 1.3, 0.9), CFrame.new(0, -20, 0), hex("ffd23f"), Enum.Material.Neon)
	self.hud = HUD.nuevo(gui, {
		habilidad = function(id)
			self:elegirHabilidad(id)
		end,
		finTurno = function()
			self:finTurno()
		end,
		listo = function()
			if self.modo == "colocar" then
				self:_pedir({ type = "ready", team = self.colocando })
			end
		end,
		rendirse = function()
			pedir({ type = "surrender" })
		end,
		salir = function()
			alSalir()
		end,
		girar = function(s)
			self.giroMeta += 90 * s
		end,
		zoom = function(s)
			self:_zoom(-8 * s)
		end,
	}, datos.aspectos)
	if not (datos.tuyos[1] or datos.tuyos[2]) then
		self.hud.rendirse.Text = "Salir"
		self.hud.rendirse.Activated:Connect(alSalir)
	end
	if self.hud.bajo then
		self.zoom = 42
	end
	self.hud:ponerOrden(m, -1)
	-- la cámara empieza mirando a los tuyos
	local suma, n = V(0, 0, 0), 0
	for _, u in m.state.units do
		if datos.tuyos[u.team + 1] then
			suma += self.tablero:aMundo(u.pos)
			n += 1
		end
	end
	if n > 0 then
		self.centro = suma / n
	end
	self:_entrada()
	self:_conectar(RunService.RenderStepped, function(dt)
		self:_fotograma(dt)
	end)
	self:_decidir()
	return self
end

function Combate._conectar(self: any, senal: any, f: (...any) -> ())
	table.insert(self.conexiones, senal:Connect(f))
end

function Combate.destruir(self: any)
	self.vivo = false
	for _, c in self.conexiones do
		c:Disconnect()
	end
	self.fx:destruir()
	self.tablero:destruir()
	self.mundo:Destroy()
	self.hud.soltar()
	self.hud.raiz:Destroy()
end

-- Cámara -----------------------------------------------------------------------------------------

function Combate._zoom(self: any, d: number)
	self.zoom = math.clamp(self.zoom + d, 28, 130)
end

--- Desplaza el centro de la cámara en la dirección de la pantalla (derecha, arriba), en studs.
function Combate._mover(self: any, x: number, y: number)
	local a = rad(self.giro)
	local der, adelante = V(math.cos(a), 0, -math.sin(a)), V(-math.sin(a), 0, -math.cos(a))
	self:_centrar(self.centro + der * x + adelante * y)
end

function Combate._centrar(self: any, p: Vector3)
	local w, h = self.tablero.w * Tablero.LADO / 2, self.tablero.h * Tablero.LADO / 2
	self.centro = V(math.clamp(p.X, -w, w), 0, math.clamp(p.Z, -h, h))
end

function Combate._fotograma(self: any, dt: number)
	-- cámara
	if self.viaje then
		self.centro = self.centro:Lerp(self.viaje, math.min(1, dt * 7))
		if (self.centro - self.viaje).Magnitude < 0.2 then
			self.viaje = nil
		end
	end
	for tecla, dir in PAN do
		if UserInputService:IsKeyDown(tecla) and UserInputService:GetFocusedTextBox() == nil then
			self.viaje = nil
			self:_mover(dir.X * dt * self.zoom * 0.9, dir.Y * dt * self.zoom * 0.9)
		end
	end
	self.giro += (self.giroMeta - self.giro) * math.min(1, dt * 9)
	self.temblor = math.max(0, self.temblor - dt * 2.2)
	local camara = workspace.CurrentCamera
	if camara then
		camara.CameraType = Enum.CameraType.Scriptable
		camara.FieldOfView = CAMPO
		local lejos = self.zoom / (2 * math.tan(rad(CAMPO / 2)))
		local t = self.temblor * self.temblor
		local tiembla = V((math.random() - 0.5) * t, (math.random() - 0.5) * t, 0)
		local a = rad(self.giro)
		-- el centro queda algo por encima de la mitad: abajo está la barra de habilidades
		local baja = self.zoom * (if self.hud.bajo then 0.16 else 0.08)
		local en = self.centro + V(math.sin(a) * baja, 2, math.cos(a) * baja)
		local hacia = V(math.sin(a) * math.cos(INCLINA), math.sin(INCLINA), math.cos(a) * math.cos(INCLINA))
		camara.CFrame = CFrame.lookAt(en + hacia * lejos, en) * CFrame.new(tiembla)
		self.desde = en + hacia * lejos
	end
	-- personajes
	for _, a in self.actores do
		a:paso(dt)
	end
	local act = self.actores[self.activo]
	if act and not act.muerto and not act.oculto then
		self.marca.CFrame = CFrame.new(act.pos + V(0, 9.4 + math.sin(os.clock() * 4) * 0.3, 0))
	else
		self.marca.CFrame = CFrame.new(0, -20, 0)
	end
	-- lo que tapa a alguien se vuelve transparente (basta con mirarlo unas veces por segundo)
	self.relojTapar = (self.relojTapar or 0) + dt
	if self.relojTapar > 0.2 and self.desde then
		self.relojTapar = 0
		local puntos = {}
		for _, a in self.actores do
			if not a.muerto and not a.oculto then
				table.insert(puntos, a.pos + V(0, 3, 0))
			end
		end
		self.tablero:destapar(puntos, self.desde)
	end
	if self.modo == "mover" or self.modo == "apuntar" then
		self.hud:ponerReloj(self.limite - workspace:GetServerTimeNow())
	end
end

-- Entrada ----------------------------------------------------------------------------------------

function Combate._casillaEn(self: any, p: Vector3 | Vector2): number?
	local camara = workspace.CurrentCamera
	if camara == nil then
		return nil
	end
	local rayo = camara:ScreenPointToRay(p.X, p.Y)
	if math.abs(rayo.Direction.Y) < 1e-4 then
		return nil
	end
	local c = self.tablero:aCasilla(rayo.Origin - rayo.Direction * (rayo.Origin.Y / rayo.Direction.Y))
	return if self.m:dentro(c) then c else nil
end

function Combate._entrada(self: any)
	local Tipo = Enum.UserInputType
	local arrastra = false
	local inicio: { [any]: { pos: Vector3, movido: boolean } } = {}
	self:_conectar(UserInputService.InputBegan, function(e, enInterfaz)
		if enInterfaz then
			return
		end
		if e.UserInputType == Tipo.Keyboard then
			local i = table.find(TECLAS, e.KeyCode)
			if i and self.m:idActual() >= 0 then
				self:elegirHabilidad(Datos.CLASES[self.m:unidad(self.m:idActual()).cls].abilities[i])
			elseif e.KeyCode == Tecla.Q then
				self.giroMeta += 90
			elseif e.KeyCode == Tecla.E then
				self.giroMeta -= 90
			elseif e.KeyCode == Tecla.Space then
				self:finTurno()
			elseif e.KeyCode == Tecla.Backspace then
				self:cancelar()
			end
		elseif e.UserInputType == Tipo.MouseButton1 then
			local c = self:_casillaEn(e.Position)
			if c then
				self:pulsar(c)
			end
		elseif e.UserInputType == Tipo.MouseButton2 then
			self:cancelar()
		elseif e.UserInputType == Tipo.MouseButton3 then
			arrastra = true
		elseif e.UserInputType == Tipo.Touch then
			inicio[e] = { pos = e.Position, movido = false }
			self.toques += 1
		end
	end)
	self:_conectar(UserInputService.InputChanged, function(e, enInterfaz)
		local alto = if workspace.CurrentCamera then workspace.CurrentCamera.ViewportSize.Y else 720
		local k = self.zoom / math.max(1, alto)
		if e.UserInputType == Tipo.MouseWheel then
			if not enInterfaz then
				self:_zoom(-6 * e.Position.Z)
			end
		elseif e.UserInputType == Tipo.MouseMovement then
			if arrastra then
				self.viaje = nil
				self:_mover(-e.Delta.X * k, e.Delta.Y * k)
			else
				self:_senalar(if enInterfaz then nil else self:_casillaEn(e.Position))
			end
		elseif e.UserInputType == Tipo.Touch and inicio[e] then
			local i = inicio[e]
			if (e.Position - i.pos).Magnitude > 14 then
				i.movido = true
			end
			if i.movido and self.toques == 1 then
				self.viaje = nil
				self:_mover(-e.Delta.X * k, e.Delta.Y * k)
			end
		end
	end)
	self:_conectar(UserInputService.InputEnded, function(e)
		if e.UserInputType == Tipo.MouseButton3 then
			arrastra = false
		elseif e.UserInputType == Tipo.Touch and inicio[e] then
			local i = inicio[e]
			inicio[e] = nil
			self.toques -= 1
			local c = self:_casillaEn(e.Position)
			if i.movido or c == nil then
				return
			end
			-- con el dedo no hay "pasar por encima": el primer toque enseña y el segundo confirma
			if self.modo == "colocar" or self.senalada == c then
				self:pulsar(c)
			else
				self:_senalar(c)
			end
		end
	end)
	local antes = 1
	self:_conectar(UserInputService.TouchPinch, function(_, escala, _, estado)
		if estado == Enum.UserInputState.Begin then
			antes = 1
		end
		if escala > 0 then
			self:_zoom(self.zoom * (antes / escala - 1))
			antes = escala
		end
	end)
end

function Combate._senalar(self: any, c: number?)
	if c == self.senalada then
		return
	end
	self.senalada = c
	local id = if c then self.m:unidadEn(c) else -1
	if id >= 0 and self.actores[id].oculto then
		id = -1
	end
	self.hud:ponerFicha(self.m, id)
	self:_pintar()
end

function Combate.cancelar(self: any)
	if self.modo == "apuntar" then
		self.modo = "mover"
		self.elegida = nil
		self:_barra()
	elseif self.modo == "colocar" then
		self.colocada = nil
	end
	self:_pintar()
end

function Combate._pedir(self: any, accion: any)
	if self.ocupado then
		return
	end
	self.ocupado = true
	self.pedir(accion)
	-- si el servidor no contestara, no se queda bloqueado
	local turno = {}
	self.peticion = turno
	task.delay(4, function()
		if self.peticion == turno then
			self.ocupado = false
		end
	end)
end

--- El servidor ha rechazado la última acción.
function Combate.rechazada(self: any, motivo: string)
	self.ocupado = false
	self.hud:avisar("No se puede: " .. motivo)
end

local function motivoLegible(e: string): string
	return if e == "objetivo invisible" then "no hay objetivo" else e
end

function Combate.pulsar(self: any, c: number)
	if self.ocupado then
		return
	end
	local m = self.m
	if self.modo == "colocar" then
		local id = m:unidadEn(c)
		if id >= 0 and m:unidad(id).team == self.colocando then
			self.colocada = id
		elseif self.colocada and table.find(m.state.starts[self.colocando + 1], c) then
			self:_pedir({ type = "place", unit = self.colocada, cell = c })
			self.colocada = nil
		end
		self:_pintar()
	elseif self.modo == "mover" then
		local id = m:idActual()
		if c ~= m:unidad(id).pos and m:alcanzables(id)[c] then
			self:_pedir({ type = "move", unit = id, cell = c })
		end
	elseif self.modo == "apuntar" then
		local id = m:idActual()
		local e = m:errorLanzar(id, self.elegida, c)
		if e == "" then
			self:_pedir({ type = "cast", unit = id, ability = self.elegida, cell = c })
			self.elegida = nil
			self.modo = "mover"
		else
			self.hud:avisar("No se puede: " .. motivoLegible(e))
		end
	end
end

function Combate.elegirHabilidad(self: any, abId: string)
	if self.ocupado or (self.modo ~= "mover" and self.modo ~= "apuntar") then
		return
	end
	if self.elegida == abId then
		self:cancelar()
		return
	end
	local id = self.m:idActual()
	local ab = Datos.HABILIDADES[abId]
	local motivo = self.hud.motivos[abId]
	if motivo and motivo ~= "" then
		self.hud:avisar(motivo)
		return
	end
	if ab.target == "self" then
		self:_pedir({ type = "cast", unit = id, ability = abId, cell = self.m:unidad(id).pos })
		return
	end
	self.elegida = abId
	self.modo = "apuntar"
	self.senalada = nil
	self:_barra()
	self:_pintar()
end

function Combate.finTurno(self: any)
	if self.modo == "mover" or self.modo == "apuntar" then
		self:_pedir({ type = "end_turn", unit = self.m:idActual() })
	end
end

-- Resaltados y previsión ------------------------------------------------------------------------------

local function colorArea(abId: string): Color3
	local ab = Datos.HABILIDADES[abId]
	return if ab.affects == "allies" or ab.target == "ally" then CURA else AREA
end

function Combate._quitarPrevision(self: any)
	for _, p in self.avisos do
		p:Destroy()
	end
	table.clear(self.avisos)
end

--- Etiquetas sobre los personajes con el daño o la curación esperados.
function Combate._prever(self: any, id: number, abId: string, c: number)
	for _, e in self.m:prever(id, abId, c) do
		local a = self.actores[e.unit]
		if a.oculto then
			continue
		end
		local cura = e.kind == "heal"
		local t = (if cura then "+" else "-") .. (if e.min == e.max then tostring(e.min) else `{e.min}~{e.max}`)
		local hp = self.m:unidad(e.unit).hp
		if not cura and e.min >= hp then
			t ..= " 💀"
		elseif not cura and e.max >= hp then
			t ..= " ?"
		end
		local cartel = UI.crear("BillboardGui", {
			Size = UDim2.fromOffset(160, 34), StudsOffsetWorldSpace = V(0, 2, 0), AlwaysOnTop = true, LightInfluence = 0, Adornee = a.ancla, Parent = a.ancla,
		})
		UI.texto({
			Size = UDim2.fromScale(1, 1), Text = t, Font = UI.TITULO, TextSize = 25, TextColor3 = if cura then UI.C.verde else hex("ffd04a"),
			TextStrokeTransparency = 0, TextStrokeColor3 = hex("2a1d16"), Parent = cartel,
		})
		table.insert(self.avisos, cartel)
	end
end

function Combate._pintar(self: any)
	local t, m = self.tablero, self.m
	t:limpiar()
	self:_quitarPrevision()
	if self.reproduciendo then
		return
	end
	local c = self.senalada
	if self.modo == "colocar" then
		for e = 1, 2 do
			t:resaltar(m.state.starts[e], UI.EQUIPO[e], if e - 1 == self.colocando then 0.3 else 0.65)
		end
		if self.colocada then
			t:resaltar({ m:unidad(self.colocada).pos }, BLANCO, 0.3, 1)
		end
	elseif self.modo == "mover" then
		local id = m:idActual()
		local alcance = m:alcanzables(id)
		local casillas = {}
		for p in alcance do
			table.insert(casillas, p)
		end
		t:resaltar(casillas, MOVER, 0.3)
		if c and alcance[c] and c ~= m:unidad(id).pos then
			t:resaltar(Motor.camino(alcance, c), CAMINO, 0.25, 1)
		end
	elseif self.modo == "apuntar" then
		local id = m:idActual()
		local abId = self.elegida
		local validas = m:objetivos(id, abId)
		local esValida = {}
		for _, p in validas do
			esValida[p] = true
		end
		if Datos.HABILIDADES[abId].los then
			-- a distancia correcta pero sin línea de visión: en oscuro, para que se entienda
			local tapadas = {}
			for _, p in m:objetivos(id, abId, nil, true) do
				if not esValida[p] and (m:pisable(p) or m:unidadEn(p) ~= -1) then
					table.insert(tapadas, p)
				end
			end
			t:resaltar(tapadas, SIN_VISION, 0.6)
		end
		t:resaltar(validas, ALCANCE, 0.35)
		if c and esValida[c] and m:errorLanzar(id, abId, c) == "" then
			t:resaltar(m:area(abId, c, m:unidad(id).pos), colorArea(abId), 0.2, 1)
			self:_prever(id, abId, c)
		end
	end
	if c and m:tipo(c) ~= "void" then
		t:resaltar({ c }, BLANCO, 0.65, 2)
	end
end

-- Turnos ---------------------------------------------------------------------------------------------

function Combate._mia(self: any, id: number): boolean
	return id >= 0 and self.datos.tuyos[self.m:unidad(id).team + 1] == true
end

function Combate._barra(self: any)
	local id = self.m:idActual()
	local quien = nil
	if id >= 0 then
		local equipo = self.m:unidad(id).team
		quien = "Turno de " .. self.datos.nombres[equipo + 1]
	end
	self.hud:ponerBarra(self.m, id, self:_mia(id) and self.modo ~= "espera", self.elegida, quien)
end

--- Decide qué puede hacer ahora el jugador, según el estado.
function Combate._decidir(self: any)
	local s = self.m.state
	self.modo = "espera"
	self.elegida = nil
	if s.phase == "placement" then
		self.colocando = nil
		for e = 0, 1 do
			if self.datos.tuyos[e + 1] and not s.ready[e + 1] then
				self.colocando = e
				break
			end
		end
		if self.colocando then
			self.modo = "colocar"
			local ambos = self.datos.tuyos[1] and self.datos.tuyos[2]
			self.hud:ponerColocacion(true, (if ambos then `Jugador {self.colocando + 1}: toca` else "Toca") .. " a un personaje y luego una casilla de inicio de tu color. Pulsa ¡Listo! al terminar.")
		else
			self.hud:ponerColocacion(true, "Esperando al rival…", false)
		end
	else
		self.hud:ponerColocacion(false)
		if s.phase == "battle" then
			if self:_mia(self.m:idActual()) then
				self.modo = "mover"
			end
			self:_barra()
		end
	end
	self:_pintar()
end

--- Llega un lote de eventos del servidor con el estado que queda después.
function Combate.recibir(self: any, eventos: { any }, estado: any, limite: number)
	table.insert(self.cola, { eventos = eventos, estado = Red.decodificar(estado), limite = limite })
	if self.reproduciendo then
		return
	end
	self.reproduciendo = true
	task.spawn(function()
		while self.vivo and #self.cola > 0 do
			local lote = table.remove(self.cola, 1)
			self.nuevo = Motor.deEstado(lote.estado)
			self.tablero:limpiar()
			self:_quitarPrevision()
			self:_avisarRival(lote.eventos[1])
			for _, ev in lote.eventos do
				if not self.vivo then
					return
				end
				local t0 = os.clock()
				local f = Combate["ev_" .. ev.t]
				if f then
					f(self, ev)
				end
				local falta = Tiempos.deEvento(ev) - (os.clock() - t0)
				if falta > 0.01 then
					task.wait(falta)
				end
			end
			if not self.vivo then
				return
			end
			self.m = self.nuevo
			self.limite = lote.limite
			self:_igualar()
		end
		if not self.vivo then
			return
		end
		self.reproduciendo = false
		self.ocupado = false
		self.peticion = nil
		self:_decidir()
	end)
end

--- Tras cada lote, la pantalla queda exactamente como dice el estado.
function Combate._igualar(self: any)
	local m = self.m
	for _, u in m.state.units do
		local a = self.actores[u.id]
		a.hp = u.hp
		if u.alive then
			a.pos = self.tablero:aMundo(u.pos)
			a:ponerEstados(u.statuses)
		end
	end
	self:_sigilo()
	self.tablero:igualar(m.state)
	self.hud:ponerOrden(m, m:idActual())
end

--- Quién mira la pantalla: su equipo, o -1 si no juega nadie en ella.
function Combate._mirando(self: any): number
	local t = self.datos.tuyos
	if t[1] and t[2] then
		local id = self.nuevo:idActual()
		return if id >= 0 then self.nuevo:unidad(id).team else 0
	end
	return if t[1] then 0 elseif t[2] then 1 else -1
end

function Combate._sigilo(self: any)
	local miro = self:_mirando()
	for _, u in self.nuevo.state.units do
		if u.alive then
			self.actores[u.id]:sigilo(Motor.invisible(u), miro >= 0 and miro ~= u.team)
		end
	end
end

--- Antes de que actúe la IA o un rival, se enseña lo que va a hacer.
function Combate._avisarRival(self: any, ev: any)
	if ev == nil or (ev.t ~= "cast" and ev.t ~= "move") or self:_mia(ev.unit) or self.actores[ev.unit].oculto then
		return
	end
	local t, m = self.tablero, self.m
	if ev.t == "cast" then
		t:resaltar(m:objetivos(ev.unit, ev.ability), ALCANCE, 0.45)
		t:resaltar(m:area(ev.ability, ev.cell, ev.from), colorArea(ev.ability), 0.2, 1)
		self:_prever(ev.unit, ev.ability, ev.cell)
		task.wait(Tiempos.AVISO_LANZAR)
	else
		t:resaltar(ev.path, CAMINO, 0.25, 1)
		task.wait(Tiempos.AVISO_MOVER)
	end
	t:limpiar()
	self:_quitarPrevision()
end

-- Reproducción de eventos: una función por tipo ("ev_" + tipo). -------------------------------------------

--- Lleva a un personaje de donde está a otro punto (espera a que llegue).
function Combate._llevar(self: any, a: any, destino: Vector3, dur: number)
	local de, t0 = a.pos, os.clock()
	while self.vivo do
		local f = math.min(1, (os.clock() - t0) / dur)
		a.pos = de:Lerp(destino, f)
		if f >= 1 then
			break
		end
		task.wait()
	end
end

function Combate._en(self: any, c: number): Vector3
	return self.tablero:aMundo(c)
end

function Combate._nombre(self: any, id: number): string
	local u = self.nuevo:unidad(id)
	return UI.color(u.name, UI.EQUIPO_CLARO[u.team + 1])
end

function Combate._sacudir(self: any, v: number)
	self.temblor = math.min(1.2, self.temblor + v)
end

function Combate._estados(self: any, id: number)
	self.actores[id]:ponerEstados(self.nuevo:unidad(id).statuses)
end

function Combate._flota(self: any, id: number, texto: string, color: Color3, tam: number?, sube: number?)
	local a = self.actores[id]
	if not a.oculto then
		self.fx:texto(a.pos + V(0, 6 + (sube or 0), 0), texto, color, tam)
	end
end

function Combate.ev_place(self: any, ev: any)
	task.spawn(self._llevar, self, self.actores[ev.unit], self:_en(ev.cell), 0.18)
end

function Combate.ev_battle_start(self: any, _: any)
	self.hud:ponerColocacion(false)
	self.hud:anunciar("¡A luchar!")
	self.hud:anotar("<b>Comienza el combate</b>")
	self:_sacudir(0.3)
end

function Combate.ev_turn_start(self: any, ev: any)
	self.activo = ev.unit
	self:_sigilo()
	for id, a in self.actores do
		a.activo = id == ev.unit
	end
	local u = self.nuevo:unidad(ev.unit)
	self.hud:ponerOrden(self.nuevo, ev.unit)
	self.hud:anunciar(`Turno de {u.name}`, UI.EQUIPO_CLARO[u.team + 1])
	self.hud:anotar(`— Ronda {ev.round}: turno de {self:_nombre(ev.unit)}`)
	-- la cámara va hacia la unidad activa (salvo si está oculta)
	if not self.actores[ev.unit].oculto then
		self.viaje = V(self.actores[ev.unit].pos.X, 0, self.actores[ev.unit].pos.Z)
	end
end

function Combate.ev_end_turn(self: any, ev: any)
	self.actores[ev.unit].activo = false
	self.activo = -1
end

function Combate.ev_move(self: any, ev: any)
	local a = self.actores[ev.unit]
	a:animar("andar")
	for i = 2, #ev.path do
		local a2 = self:_en(ev.path[i])
		a:mirar(a2 - a.pos)
		self:_llevar(a, a2, Tiempos.PASO)
	end
	a:animar("reposo")
end

function Combate.ev_cast(self: any, ev: any)
	local ab = Datos.HABILIDADES[ev.ability]
	local a = self.actores[ev.unit]
	local de, hasta = self:_en(ev.from), self:_en(ev.cell)
	self.brotoAnotado = false
	self.hud:anotar(`{self:_nombre(ev.unit)} usa <b>{ab.name}</b>`)
	if a.oculto and not Motor.haceDano(ab) then
		return -- nada que delate dónde está
	end
	a:mirar(hasta - de)
	a:animar(ab.anim or "cast")
	task.wait(Tiempos.PREPARA)
	if ab.fx then
		if ev.cell == ev.from then
			self.fx:impacto(hasta, ab.fx)
		else
			self.fx:proyectil(de + V(0, 3.6, 0), hasta + V(0, 3, 0), ab.fx)
			self.fx:impacto(hasta, ab.fx)
		end
		if ab.fx == "explosion" then
			self:_sacudir(0.9)
		end
	elseif ab.anim == "melee" then
		self.fx:impacto(hasta, "melee")
		self:_sacudir(0.35)
	elseif ab.anim == "buff" then
		self.fx:impacto(de, "buff")
	else
		task.spawn(self.fx.proyectil, self.fx, de + V(0, 3.6, 0), hasta + V(0, 3, 0), "arrow")
	end
	if ab.area and ab.area.shape ~= "single" then
		local color = Efectos.COLOR[ab.fx or "melee"]
		for _, c in self.m:area(ev.ability, ev.cell, ev.from) do
			if c ~= ev.from then
				self.fx:chispear(self:_en(c) + V(0, 0.6, 0), color, 3, 6, 0.4, 0)
			end
		end
	end
end

function Combate.ev_dash(self: any, ev: any)
	local a = self.actores[ev.unit]
	self:_llevar(a, self:_en(ev.to), 0.2)
	self.fx:chispear(a.pos, hex("d8c7a8"), 12, 7, 0.5, -20)
	self:_sacudir(0.4)
end

--- Desaparece en un sitio y aparece en otro.
function Combate._saltar(self: any, id: number, c: number, color: Color3)
	local a = self.actores[id]
	if not a.oculto then
		self.fx:chispear(a.pos + V(0, 2.5, 0), color, 14, 8, 0.5, 4)
		a.modelo:transparencia(1)
	end
	task.delay(0.16, function()
		a.pos = self:_en(c)
		a.modelo:transparencia(a.transp)
		if not a.oculto then
			self.fx:chispear(a.pos + V(0, 2.5, 0), color, 14, 8, 0.5, 4)
		end
	end)
end

function Combate.ev_teleport(self: any, ev: any)
	self:_saltar(ev.unit, ev.to, hex("ffb53b"))
end

function Combate.ev_swap(self: any, ev: any)
	self:_saltar(ev.unit, ev.a, hex("c99bff"))
	self:_saltar(ev.other, ev.b, hex("c99bff"))
	self.hud:anotar(`  {self:_nombre(ev.unit)} y {self:_nombre(ev.other)} intercambian posiciones`)
end

local POR_QUE = { burn = " (quemadura)", poison = " (veneno)", collision = " (choque)", blast = " (explosión)" }

function Combate.ev_damage(self: any, ev: any)
	local a = self.actores[ev.unit]
	a.hp = ev.hp
	a:animar("hit")
	local color = if ev.source == "burn" then hex("ff9a3a") elseif ev.source == "poison" then hex("a6e05a") else hex("ff5d4a")
	self:_flota(ev.unit, "-" .. ev.amount, color, if ev.amount < 15 then 32 else 42)
	self:_sacudir(0.15 + math.min(ev.amount, 25) * 0.012)
	self.hud:anotar(`  {self:_nombre(ev.unit)} pierde {UI.color(tostring(ev.amount), UI.C.rojo)} PV{POR_QUE[ev.source] or ""}`)
end

function Combate.ev_heal(self: any, ev: any)
	self.actores[ev.unit].hp = ev.hp
	self:_flota(ev.unit, "+" .. ev.amount, UI.C.verde)
	self.hud:anotar(`  {self:_nombre(ev.unit)} recupera {UI.color(tostring(ev.amount), UI.C.verde)} PV`)
end

function Combate.ev_absorb(self: any, ev: any)
	self:_estados(ev.unit)
	self:_flota(ev.unit, `({ev.amount})`, hex("9fd3ff"), 28)
	self.hud:anotar(`  El escudo de {self:_nombre(ev.unit)} absorbe {UI.color(tostring(ev.amount), "9fd3ff")}`)
end

function Combate.ev_status(self: any, ev: any)
	self:_estados(ev.unit)
	local nombre = Datos.ESTADOS[ev.status] or ev.status
	if ev.status == "stealth" then
		self.fx:chispear(self.actores[ev.unit].pos + V(0, 2.5, 0), hex("4a3a6a"), 24, 7, 0.8, 3)
		self:_sigilo()
	end
	self:_flota(ev.unit, nombre, hex("ffd04a"), 24, 1.6)
	self.hud:anotar(`  {self:_nombre(ev.unit)}: {UI.color(nombre, "ffd04a")} ({ev.turns} t)`)
end

function Combate.ev_status_end(self: any, ev: any)
	self:_estados(ev.unit)
	if ev.status == "stealth" and not self.actores[ev.unit].muerto then
		self.actores[ev.unit]:sigilo(false, false)
		self.hud:anotar(UI.color("  Sale de las sombras: ", "c9a8ff") .. self:_nombre(ev.unit))
	end
end

function Combate.ev_ambush(self: any, ev: any)
	self.actores[ev.unit]:sigilo(true, false)
	self:_flota(ev.unit, "¡Emboscada!", hex("c9a8ff"), 28, 1.6)
end

function Combate.ev_bump(self: any, ev: any)
	self:_flota(ev.other, "¡Descubierta!", hex("c9a8ff"), 28, 1.6)
	self.hud:anotar(`  {self:_nombre(ev.unit)} tropieza con {self:_nombre(ev.other)}, que estaba oculta`)
	self:_sacudir(0.3)
end

function Combate.ev_execute(self: any, ev: any)
	self:_flota(ev.unit, "¡Remate!", hex("ff6a6a"), 28, 1.6)
end

function Combate.ev_stat(self: any, ev: any)
	local d, que = ev.delta_mp, "PM"
	if ev.delta_ap then
		d, que = ev.delta_ap, "PA"
	end
	if d ~= 0 then
		self:_flota(ev.unit, `{if d > 0 then "+" else ""}{d} {que}`, if que == "PA" then hex("ffe27a") else hex("6fd3ff"), 26, 1.6)
	end
end

function Combate.ev_push(self: any, ev: any)
	local a = self.actores[ev.unit]
	for i = 2, #ev.path do
		self:_llevar(a, self:_en(ev.path[i]), Tiempos.EMPUJE)
	end
	if ev.collide then
		self:_sacudir(0.5)
		self.fx:impacto(a.pos, "melee")
	end
end

function Combate.ev_spawn(self: any, ev: any)
	self.tablero:crearObstaculo(ev.cell, ev.kind)
	if not self.brotoAnotado then
		self.brotoAnotado = true
		self.hud:anotar(if ev.kind == "stone" then "  Se alza un muro de piedra" elseif ev.kind == "ice" then "  Se alza hielo" else "  Brota un zarzal")
	end
end

function Combate.ev_despawn(self: any, ev: any)
	self.tablero:romper(ev.cell)
end

function Combate.ev_obstacle_spawn(self: any, ev: any)
	self.tablero:crearObstaculo(ev.cell, ev.kind)
	self.hud:anotar(if ev.kind == "barrel" then "  Aparece un barril explosivo" else "  Aparece una caja")
end

function Combate.ev_obstacle_damage(self: any, ev: any)
	self.tablero:sacudir(ev.cell)
	self.fx:texto(self:_en(ev.cell) + V(0, 3.5, 0), "-" .. ev.amount, hex("e8c29a"), 24)
end

function Combate.ev_obstacle_move(self: any, ev: any)
	self.tablero:empujarObstaculo(ev.path, ev.sink)
	if ev.sink then
		self.fx:chispear(self:_en(ev.to), hex("9fd8ff"), 18, 9, 0.5, -20)
		self.hud:anotar(if ev.kind == "barrel" then "  El barril cae al agua" else "  La caja cae al agua")
	end
end

local ROTO = {
	tree = "Un árbol cae", rock = "Una roca se hace añicos", crate = "Una caja se rompe", barrel = "Un barril revienta",
	bramble = "La zarza se deshace", stone = "El muro de piedra se derrumba", ice = "El hielo se hace añicos",
}
function Combate.ev_obstacle_break(self: any, ev: any)
	self.tablero:romper(ev.cell)
	self.fx:chispear(self:_en(ev.cell) + V(0, 1.5, 0), hex("c98a4b"), 12, 9, 0.6, -24)
	self:_sacudir(0.4)
	self.hud:anotar(UI.color(`  {ROTO[ev.kind] or "Un obstáculo se rompe"}`, "e8c29a"))
end

function Combate.ev_blast(self: any, ev: any)
	self.fx:impacto(self:_en(ev.cell), "explosion")
	self:_sacudir(1)
	self.hud:anotar(UI.color("  <b>¡El barril explota!</b>", "ff9a3a"))
end

function Combate.ev_death(self: any, ev: any)
	local a = self.actores[ev.unit]
	a:sigilo(false, false)
	a:morir()
	self.fx:chispear(a.pos + V(0, 2, 0), hex("e8e0ff"), 20, 7, 0.6, 3)
	self.hud:anotar(`  <b>{self:_nombre(ev.unit)} cae derrotado</b>`)
	self:_sacudir(0.6)
end

function Combate.ev_game_over(self: any, ev: any)
	self.modo = "espera"
	self.activo = -1
	local t = self.datos.tuyos
	local texto, color = `Gana el equipo {if ev.winner == 0 then "azul" else "rojo"}`, UI.EQUIPO_CLARO[ev.winner + 1]
	if t[1] ~= t[2] then
		local gano = t[ev.winner + 1]
		texto, color = if gano then "¡Victoria!" else "Derrota", if gano then UI.C.dorado else UI.C.rojo
	end
	if ev.reason == "surrender" then
		self.hud:anotar(`<b>El equipo {if ev.team == 0 then "azul" else "rojo"} se rinde</b>`)
	elseif ev.reason == "rounds" then
		self.hud:anotar("<b>Se acabaron las rondas: gana quien conserva más vida</b>")
	end
	self.hud:terminar(texto, color)
	-- los que quedan en pie lo celebran
	task.spawn(function()
		local confeti = { hex("ffd23f"), hex("ff7aa8"), hex("6fd3ff"), hex("7ccf4f") }
		for k = 1, 5 do
			for id, a in self.actores do
				if self.vivo and a.equipo == ev.winner and not a.muerto then
					a:animar("buff")
					self.fx:chispear(a.pos + V(0, 6, 0), confeti[(k + id) % #confeti + 1], 12, 9, 0.45, -14)
				end
			end
			task.wait(0.95)
			if not self.vivo then
				return
			end
		end
	end)
end

return Combate
