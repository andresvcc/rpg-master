--!strict
-- Pantalla de inicio: modo de juego, elección de 3 personajes, ficha de cada uno y vestuario.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Tactica = RS:WaitForChild("Tactica")
local Datos = require(Tactica:WaitForChild("Datos"))
local Iconos = require(Tactica:WaitForChild("Iconos"))
local Vestuario = require(Tactica:WaitForChild("Vestuario"))
local Modelo = require(script.Parent.Modelo)
local Retrato = require(script.Parent.Retrato)
local UI = require(script.Parent.UI)

local C, crear, texto, panel, boton = UI.C, UI.crear, UI.texto, UI.panel, UI.boton
local px = UDim2.fromOffset
local IZQ = Enum.TextXAlignment.Left
local POR_EQUIPO = 3
local MODOS = { { "ia", "Contra la IA" }, { "linea", "Rival en línea" }, { "local", "Dos en este dispositivo" }, { "demo", "IA contra IA" } }
local CIFRAS = { { "hp", "Vida", 140, "e8483f" }, { "ap", "PA", 11, "f2b23a" }, { "mp", "PM", 7, "3fb6d9" }, { "init", "Iniciativa", 18, "b48ae0" } }

local Seleccion = {}
Seleccion.__index = Seleccion

--- acciones: { jugar(modo, equipos), cancelar(), vestir(clase, aspecto) }.
--- aspectos: el vestuario guardado, por clase (se modifica aquí).
function Seleccion.nuevo(gui: any, acciones: any, aspectos: { [string]: any })
	local self: any = setmetatable({
		acciones = acciones, aspectos = aspectos, modo = "ia", turno = 1, equipos = { {}, {} }, tarjetas = {}, foco = "roca",
	}, Seleccion)
	self.fondo = crear("Frame", { Name = "Fondo", Size = UDim2.new(1, 0, 1, 80), Position = px(0, -80), -- también detrás de la barra de Roblox
		 BackgroundColor3 = Color3.new(1, 1, 1), Parent = gui }, {
		crear("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("f6c98b"), Color3.fromHex("7a4a6e")) }),
	})
	local raiz, soltar = UI.lienzo(gui, 1250, 670, 0.3)
	self.raiz, self.soltar = raiz, soltar
	local todo = crear("Frame", { Name = "Todo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = px(1230, 654), BackgroundTransparency = 1, Parent = raiz })
	self.todo = todo
	local titulo = texto({ Size = px(1230, 54), Text = "TÁCTICA", Font = UI.TITULO, TextSize = 50, TextColor3 = Color3.fromHex("fff1c9"), Parent = todo })
	crear("UIStroke", { Color = Color3.fromHex("6b3a22"), Thickness = 5, Parent = titulo })

	self.botonesModo = {}
	for i, m in MODOS do
		self.botonesModo[m[1]] = boton({ Name = m[1], Size = px(212, 38), Position = px(179 + (i - 1) * 220, 60), Text = m[2], TextSize = 15, Parent = todo }, function()
			self:ponerModo(m[1])
		end)
	end

	for i, clase in Datos.ORDEN do
		self:_tarjeta(clase, (i - 1) % 6, (i - 1) // 6)
	end
	self:_ficha()

	-- abajo: equipo elegido y botón
	local abajo = panel({ Name = "Abajo", Size = px(860, 76), Position = px(185, 572), BackgroundColor3 = C.panelOscuro, Parent = todo })
	self.huecos = {}
	for i = 1, POR_EQUIPO do
		local h = crear("Frame", { Size = px(56, 56), Position = px(14 + (i - 1) * 66, 10), BackgroundColor3 = C.fondo, Parent = abajo }, { UI.esquina(28) })
		local b = UI.borde(C.bordeSuave, 3)
		b.Parent = h
		self.huecos[i] = { marco = h, borde = b }
	end
	self.estado = texto({ Size = px(408, 60), Position = px(222, 8), TextWrapped = true, TextXAlignment = IZQ, TextSize = 16, Parent = abajo })
	self.ir = boton({ Name = "Combatir", Size = px(200, 54), Position = px(646, 11), Font = UI.TITULO, TextSize = 24, BackgroundColor3 = Color3.fromHex("4c8a3f"), Text = "¡Combatir!", Parent = abajo }, function()
		self:_ir()
	end)
	self:enfocar("roca")
	self:ponerModo("ia")
	return self
end

function Seleccion._tarjeta(self: any, clase: string, col: number, fila: number)
	local def = Datos.CLASES[clase]
	local b = crear("TextButton", {
		Name = clase, Text = "", AutoButtonColor = false, Size = px(122, 222), Position = px(4 + col * 131, 108 + fila * 231), BackgroundColor3 = C.panel, Parent = self.todo,
	}, { UI.esquina(14) })
	local borde = UI.borde(C.borde)
	borde.Parent = b
	texto({ Size = px(122, 24), Position = px(0, 172), Text = def.name, Font = UI.NEGRITA, TextSize = 18, Parent = b })
	texto({ Size = px(122, 18), Position = px(0, 195), Text = def.role, TextSize = 13, TextColor3 = C.suave, Parent = b })
	local numero = texto({ Size = px(30, 30), Position = px(88, 4), Text = "", Font = UI.TITULO, TextSize = 24, ZIndex = 3, TextStrokeTransparency = 0, Parent = b })
	self.tarjetas[clase] = { b = b, borde = borde, numero = numero }
	self:_figura(clase)
	b.MouseEnter:Connect(function()
		self:enfocar(clase)
	end)
	b.Activated:Connect(function()
		self:enfocar(clase)
		self:elegir(clase)
	end)
end

--- (Re)hace el muñeco de la tarjeta, por ejemplo al cambiarle la ropa.
function Seleccion._figura(self: any, clase: string)
	local t = self.tarjetas[clase]
	if t.figura then
		t.figura:Destroy()
	end
	t.figura = Retrato.nuevo(clase, self.aspectos[clase], "cuerpo", { Size = px(118, 172), Position = px(2, 2), Active = false, Parent = t.b })
end

function Seleccion._ficha(self: any)
	local p = panel({ Name = "Detalle", Size = px(428, 453), Position = px(798, 108), BackgroundColor3 = C.panelOscuro, Parent = self.todo })
	self.dNombre = texto({ Size = px(280, 34), Position = px(16, 10), RichText = true, TextXAlignment = IZQ, Font = UI.TITULO, TextSize = 28, Parent = p })
	boton({ Name = "Vestuario", Size = px(112, 34), Position = px(300, 12), Text = "Vestuario", TextSize = 15, Parent = p }, function()
		self:abrirVestuario(self.foco)
	end)
	self.dDesc = texto({ Size = px(396, 44), Position = px(16, 50), TextWrapped = true, TextXAlignment = IZQ, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 14, Parent = p })
	self.dBarras = {}
	for i, c in CIFRAS do
		local y = 96 + (i - 1) * 21
		texto({ Size = px(80, 18), Position = px(16, y), Text = c[2], TextXAlignment = IZQ, TextSize = 13, Parent = p })
		local hueco = crear("Frame", { Size = px(256, 10), Position = px(98, y + 4), BackgroundColor3 = C.fondo, Parent = p }, { UI.esquina(5) })
		local lleno = crear("Frame", { BackgroundColor3 = Color3.fromHex(c[4]), Parent = hueco }, { UI.esquina(5) })
		local n = texto({ Size = px(50, 18), Position = px(362, y), Font = UI.NEGRITA, TextSize = 14, TextColor3 = Color3.fromHex(c[4]):Lerp(Color3.new(1, 1, 1), 0.3), Parent = p })
		self.dBarras[c[1]] = { lleno = lleno, n = n, max = c[3] }
	end
	self.dIconos = {}
	for i = 1, 12 do
		local b = crear("TextButton", {
			Size = px(58, 58), Position = px(18 + ((i - 1) % 6) * 67, 192 + ((i - 1) // 6) * 67), Text = "", TextSize = 28, Font = UI.NORMAL, TextColor3 = C.texto, Parent = p,
		}, { UI.esquina(9), UI.borde(C.bordeSuave, 2) })
		local function explicar()
			local ab = Datos.HABILIDADES[Datos.CLASES[self.foco].abilities[i]]
			self.dInfo.Text = `<b>{UI.color(ab.name, C.dorado)}</b>  {UI.color(ab.ap .. " PA", C.activo)}\n{ab.desc}`
		end
		b.MouseEnter:Connect(explicar)
		b.Activated:Connect(explicar)
		self.dIconos[i] = b
	end
	self.dInfo = texto({ Size = px(396, 112), Position = px(16, 332), RichText = true, TextWrapped = true, TextXAlignment = IZQ, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 15, Parent = p })
end

function Seleccion.enfocar(self: any, clase: string)
	self.foco = clase
	local def = Datos.CLASES[clase]
	self.dNombre.Text = `{def.name}  <font size="16" color="#e8c29a">{def.role}</font>`
	self.dDesc.Text = def.desc
	for k, b in self.dBarras do
		b.lleno.Size = UDim2.fromScale(math.min(1, def[k] / b.max), 1)
		b.n.Text = tostring(def[k])
	end
	for i, abId in def.abilities do
		self.dIconos[i].Text = Iconos.HABILIDAD[abId]
		self.dIconos[i].BackgroundColor3 = Iconos.color(Datos.HABILIDADES[abId])
	end
	self.dInfo.Text = UI.color("Pasa por encima de una habilidad (o tócala) para ver qué hace.", C.tenue)
	self:_pintar()
end

function Seleccion.ponerModo(self: any, modo: string)
	if self.esperando then
		return
	end
	self.modo = modo
	self.turno = 1
	self.equipos = { {}, {} }
	for k, b in self.botonesModo do
		b.BackgroundColor3 = if k == modo then C.activo else C.boton
		b.TextColor3 = if k == modo then Color3.fromHex("3a1f10") else C.texto
	end
	self:_refrescar()
end

function Seleccion.elegir(self: any, clase: string)
	if self.esperando then
		return
	end
	local eq = self.equipos[self.turno]
	local i = table.find(eq, clase)
	if i then
		table.remove(eq, i)
	elseif #eq < POR_EQUIPO then
		table.insert(eq, clase)
	end
	self:_refrescar()
end

function Seleccion._pintar(self: any)
	local eq = self.equipos[self.turno]
	for clase, t in self.tarjetas do
		local i = table.find(eq, clase)
		t.numero.Text = if i then tostring(i) else ""
		t.numero.TextColor3 = UI.EQUIPO_CLARO[self.turno]
		t.borde.Color = if i then UI.EQUIPO[self.turno] elseif clase == self.foco then C.dorado else C.borde
		t.borde.Thickness = if i then 5 else 2.5
		t.b.BackgroundColor3 = if i or clase == self.foco then Color3.fromHex("4a3428") else C.panel
	end
end

function Seleccion._refrescar(self: any)
	self:_pintar()
	local eq = self.equipos[self.turno]
	for i, h in self.huecos do
		if h.clase ~= eq[i] or h.aspecto ~= self.aspectos[eq[i]] then
			if h.cara then
				h.cara:Destroy()
				h.cara = nil
			end
			h.clase, h.aspecto = eq[i], self.aspectos[eq[i]]
			if eq[i] then
				h.cara = Retrato.nuevo(eq[i], h.aspecto, "cara", { Size = UDim2.fromScale(1, 1), Parent = h.marco })
				UI.esquina(28).Parent = h.cara
			end
		end
		h.borde.Color = if eq[i] then UI.EQUIPO[self.turno] else C.bordeSuave
	end
	local nombres = {}
	for _, c in eq do
		table.insert(nombres, Datos.CLASES[c].name)
	end
	local quien = if self.modo == "local" then `Jugador {self.turno}: ` elseif self.modo == "demo" then "Equipo azul (IA): " else ""
	self.estado.Text = if self.esperando then "Buscando a otro jugador en este servidor…"
		else `{quien}{if quien == "" then "E" else "e"}legidos {#eq} de {POR_EQUIPO}{if #eq > 0 then ": " .. table.concat(nombres, ", ") else ". Toca a los personajes para elegirlos."}`
	self.ir.Text = if self.esperando then "Cancelar"
		elseif self.modo == "local" and self.turno == 1 then "Siguiente"
		elseif self.modo == "linea" then "Buscar rival"
		else "¡Combatir!"
	UI.activar(self.ir, self.esperando or #eq == POR_EQUIPO)
end

function Seleccion.esperar(self: any, si: boolean)
	self.esperando = si
	self:_refrescar()
end

function Seleccion._ir(self: any)
	if self.esperando then
		self.acciones.cancelar()
		self:esperar(false)
		return
	end
	if #self.equipos[self.turno] ~= POR_EQUIPO then
		return
	end
	if self.modo == "local" and self.turno == 1 then
		self.turno = 2
		self:_refrescar()
		return
	end
	self.acciones.jugar(self.modo, self.equipos)
end

-- Vestuario ----------------------------------------------------------------------------------

function Seleccion.abrirVestuario(self: any, clase: string)
	if self.ropero then
		return
	end
	local aspecto = Vestuario.valido(clase, self.aspectos[clase])
	local velo = crear("TextButton", { Name = "Vestidor", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("140a0d"), BackgroundTransparency = 0.25, ZIndex = 10, Parent = self.raiz })
	self.ropero = velo
	local p = panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = px(860, 560), BackgroundColor3 = C.panelOscuro, BackgroundTransparency = 0, ZIndex = 11, Parent = velo })
	texto({ Size = px(600, 36), Position = px(22, 12), Text = `Vestuario de {Datos.CLASES[clase].name}`, Font = UI.TITULO, TextSize = 28, TextXAlignment = IZQ, ZIndex = 12, Parent = p })
	local marco = crear("Frame", { Size = px(330, 420), Position = px(20, 58), BackgroundColor3 = C.fondo, ZIndex = 11, Parent = p }, { UI.esquina(14) })
	local valores = {}
	local vista, modelo
	local giro = 0.4
	local function vestir()
		if vista then
			vista:Destroy()
		end
		vista, modelo = Retrato.nuevo(clase, aspecto, "cuerpo", { Size = UDim2.fromScale(1, 1), ZIndex = 12, Parent = marco })
		for hueco, v in valores do
			v.Text = Vestuario.nombre(hueco, aspecto[hueco])
		end
	end
	for i, hueco in Vestuario.HUECOS do
		local x, y = 372 + ((i - 1) % 2) * 238, 58 + ((i - 1) // 2) * 71
		texto({ Size = px(220, 18), Position = px(x, y), Text = Vestuario.NOMBRES[hueco], TextSize = 13, TextColor3 = C.tenue, ZIndex = 12, Parent = p })
		valores[hueco] = texto({ Size = px(148, 40), Position = px(x + 40, y + 19), TextWrapped = true, TextSize = 15, ZIndex = 12, Parent = p })
		for _, s in { -1, 1 } do
			boton({ Name = hueco .. (if s < 0 then "Antes" else "Despues"), Size = px(36, 36), Position = px(if s < 0 then x else x + 192, y + 20), Text = if s < 0 then "<" else ">", TextSize = 20, ZIndex = 12, Parent = p }, function()
				aspecto = Vestuario.pasar(clase, aspecto, hueco, s)
				vestir()
			end)
		end
	end
	local conexion = RunService.RenderStepped:Connect(function(dt)
		giro += dt * 0.6
		modelo:poner(CFrame.Angles(0, giro, 0), Modelo.pose("reposo", giro * 1.6))
	end)
	for i, b in {
		{ "Al azar", function()
			aspecto = Vestuario.alAzar(clase)
			vestir()
		end },
		{ "Restablecer", function()
			aspecto = Vestuario.valido(clase, nil)
			vestir()
		end },
		{ "Listo", function()
			conexion:Disconnect()
			velo:Destroy()
			self.ropero = nil
			self.aspectos[clase] = aspecto
			self.acciones.vestir(clase, aspecto)
			self:_figura(clase)
			self:_refrescar()
		end },
	} do
		boton({ Name = b[1], Size = px(150, 46), Position = px(372 + (i - 1) * 158, 498), Text = b[1], ZIndex = 12, Parent = p }, b[2])
	end
	vestir()
	self.cerrarRopero = function()
		conexion:Disconnect()
	end
end

function Seleccion.destruir(self: any)
	if self.ropero then
		self.cerrarRopero()
	end
	self.soltar()
	self.fondo:Destroy()
	self.raiz:Destroy()
end

return Seleccion
