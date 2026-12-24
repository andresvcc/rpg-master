--!strict
-- Interfaz del combate: orden de turnos, barra de habilidades, fichas, registro y carteles.
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Tactica = RS:WaitForChild("Tactica")
local Datos = require(Tactica:WaitForChild("Datos"))
local Iconos = require(Tactica:WaitForChild("Iconos"))
local Motor = require(Tactica:WaitForChild("Motor"))
local Tiempos = require(Tactica:WaitForChild("Tiempos"))
local Retrato = require(script.Parent.Retrato)
local UI = require(script.Parent.UI)

local C, crear, texto, panel, boton = UI.C, UI.crear, UI.texto, UI.panel, UI.boton
local px, AUTO = UDim2.fromOffset, Enum.AutomaticSize.Y
local TECLAS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
local LANZA = { line = " recta", diag = " diagonal", star = " recta/diag." }
local FORMA = {
	circle = "círculo %d", cross = "cruz %d", xcross = "aspa %d", square = "cuadrado %d", ring = "anillo %d",
	line = "línea +%d", perp = "fila ±%d", cone = "cono %d",
}

local HUD = {}
HUD.__index = HUD

--- acciones: { habilidad(id), finTurno(), listo(), rendirse(), salir(), girar(±1), zoom(±1) }
function HUD.nuevo(gui: any, acciones: any, aspectos: { any })
	local self: any = setmetatable({ acciones = acciones, aspectos = aspectos, lineas = {}, ranuras = {}, motivos = {} }, HUD)
	local raiz, soltar = UI.lienzo(gui, 1240, 690, 0.72)
	self.raiz, self.soltar = raiz, soltar
	self.bajo = gui.AbsoluteSize.Y < 500 -- móvil en horizontal: casi no hay alto
	local tactil = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	-- orden de turnos (arriba)
	self.orden = panel({
		Name = "Orden", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = px(0, 74),
		AutomaticSize = Enum.AutomaticSize.X, Parent = raiz,
	}, { UI.lista(true, 7), UI.margen(12, 4) })
	self.ronda = texto({ Name = "Ronda", Size = px(72, 40), Text = "Ronda 1", LayoutOrder = -1, Parent = self.orden })
	self.fichas = {}

	-- barra de acciones (abajo)
	self.barra = panel({
		Name = "Barra", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = px(772, 134), Visible = false, Parent = raiz,
	})
	self.cara = crear("Frame", { Size = px(66, 66), Position = px(14, 12), BackgroundColor3 = C.fondo, Parent = self.barra }, { UI.esquina(33) })
	self.caraBorde = UI.borde(UI.EQUIPO[1], 3)
	self.caraBorde.Parent = self.cara
	self.nombre = texto({ Size = px(108, 24), Position = px(88, 10), TextXAlignment = Enum.TextXAlignment.Left, Font = UI.NEGRITA, TextSize = 17, Parent = self.barra })
	self.datos = texto({
		Size = px(112, 58), Position = px(88, 34), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		RichText = true, TextSize = 15, Font = UI.NEGRITA, LineHeight = 1.15, Parent = self.barra,
	})
	self.reloj = texto({ Size = px(190, 24), Position = px(14, 100), TextSize = 15, Font = UI.NEGRITA, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = self.barra })
	self.bandeja = crear("Frame", { Name = "Bandeja", Size = px(408, 122), Position = px(204, 6), BackgroundColor3 = C.fondo, Parent = self.barra }, {
		UI.esquina(12), UI.margen(6, 5),
		crear("UIGridLayout", { CellSize = px(61, 53), CellPadding = px(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	self.fin = boton({ Name = "FinTurno", Size = px(134, 56), Position = px(624, 39), Text = "FIN DE\nTURNO", TextSize = 17, Parent = self.barra }, acciones.finTurno)

	-- rendirse: pide confirmación con un segundo toque
	local seguro = false
	self.rendirse = boton({ Name = "Rendirse", Size = px(120, 36), Position = px(12, 10), Text = "Rendirse", TextSize = 15, BackgroundColor3 = Color3.fromHex("4a2a24"), Parent = raiz }, function()
		if seguro then
			self.rendirse.Visible = false
			acciones.rendirse()
			return
		end
		seguro = true
		self.rendirse.Text = "¿Seguro?"
		self.rendirse.BackgroundColor3 = Color3.fromHex("b0382c")
		task.delay(3, function()
			seguro = false
			self.rendirse.Text = "Rendirse"
			self.rendirse.BackgroundColor3 = Color3.fromHex("4a2a24")
		end)
	end)

	-- cámara (para pantallas táctiles, y cómodo también con ratón)
	local cam = crear("Frame", { Name = "Camara", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -14), Size = px(44, 190), Parent = raiz }, { UI.lista(false, 5) })
	for _, b in { { "↩️", "girar", 1 }, { "↪️", "girar", -1 }, { "+", "zoom", 1 }, { "-", "zoom", -1 } } do
		boton({ Size = px(42, 42), Text = b[1], TextSize = 24, Parent = cam }, function()
			acciones[b[2]](b[3])
		end)
	end

	-- registro (derecha) y ayuda (abajo a la izquierda)
	self.registro = texto({
		Name = "Registro", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 92), Size = px(270, 0), AutomaticSize = AUTO,
		BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, RichText = true, TextWrapped = true, TextSize = 13, Text = "",
		TextXAlignment = Enum.TextXAlignment.Left, Visible = false, Parent = raiz,
	})
	UI.esquina(12).Parent = self.registro
	UI.margen(10, 7).Parent = self.registro
	texto({
		Name = "Ayuda", AnchorPoint = Vector2.new(0, if self.bajo then 0 else 1), Position = if self.bajo then px(12, 50) else UDim2.new(0, 12, 1, -10), Size = px(220, 74), TextSize = 12, TextTransparency = 0.15,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = if self.bajo then Enum.TextYAlignment.Top else Enum.TextYAlignment.Bottom, TextWrapped = true, TextStrokeTransparency = 0.6,
		Text = if tactil
			then "Toca una casilla para ver el efecto y otra vez para confirmar. Arrastra para mover la cámara."
			else "Clic: mover / lanzar · 1-0, -, =: habilidades\nClic derecho: cancelar · Espacio: fin de turno\nQ/E: girar · Rueda: zoom · WASD: mover cámara",
		Parent = raiz,
	})

	-- ficha de la unidad bajo el cursor (izquierda)
	self.ficha = texto({
		Name = "Ficha", Position = px(12, 92), Size = px(236, 0), AutomaticSize = AUTO, BackgroundColor3 = C.panel, BackgroundTransparency = 0.08,
		RichText = true, TextWrapped = true, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Visible = false, Text = "", Parent = raiz,
	})
	UI.esquina(12).Parent = self.ficha
	UI.borde(C.borde).Parent = self.ficha
	UI.margen(12, 8).Parent = self.ficha

	-- explicación de una habilidad (encima de la barra)
	self.info = texto({
		Name = "Info", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 22, 1, -154), Size = px(420, 0), AutomaticSize = AUTO,
		BackgroundColor3 = C.panelOscuro, BackgroundTransparency = 0.03, RichText = true, TextWrapped = true, TextSize = 14, Visible = false, Text = "",
		TextXAlignment = Enum.TextXAlignment.Left, Parent = raiz,
	})
	UI.esquina(12).Parent = self.info
	UI.borde(C.borde).Parent = self.info
	UI.margen(14, 9).Parent = self.info
	if self.bajo then -- a la derecha, donde en pantallas grandes va el registro
		self.info.AnchorPoint = Vector2.new(1, 0)
		self.info.Position = UDim2.new(1, -12, 0, 92)
		self.info.Size = px(280, 0)
	end

	-- cartel central
	self.cartel = texto({
		Name = "Cartel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 122), Size = px(0, 50), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.fromHex("f2c27a"), Font = UI.TITULO, TextSize = 28, TextColor3 = Color3.fromHex("4a2412"), Visible = false, Parent = raiz,
	})
	UI.esquina(25).Parent = self.cartel
	UI.margen(30, 0).Parent = self.cartel
	UI.borde(Color3.fromHex("6b3a22"), 4).Parent = self.cartel

	-- aviso corto (por qué no se puede hacer algo)
	self.aviso = texto({
		Name = "Aviso", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -156), Size = px(0, 34), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.fondo, BackgroundTransparency = 0.1, TextColor3 = C.rojo, Font = UI.NEGRITA, Visible = false, Parent = raiz, ZIndex = 5,
	})
	UI.esquina(12).Parent = self.aviso
	UI.margen(16, 0).Parent = self.aviso

	-- colocación
	self.colocacion = panel({
		Name = "Colocacion", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = px(700, 76), Visible = false, Parent = raiz,
	})
	self.colocacionTexto = texto({ Size = px(510, 60), Position = px(16, 8), TextWrapped = true, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = self.colocacion })
	self.listo = boton({ Name = "Listo", Size = px(146, 52), Position = px(540, 12), Text = "¡Listo!", Font = UI.TITULO, TextSize = 24, BackgroundColor3 = Color3.fromHex("4c8a3f"), Parent = self.colocacion }, acciones.listo)
	return self
end

--- Fichas de los turnos: se crean una vez y luego solo se actualizan.
function HUD.ponerOrden(self: any, m: any, actual: number)
	local s = m.state
	self.ronda.Text = `Ronda {math.max(1, s.round)}`
	local ids = s.order
	if #ids == 0 then
		ids = {}
		for _, u in s.units do
			table.insert(ids, u.id)
		end
	end
	for i, id in ids do
		local u = m:unidad(id)
		local f = self.fichas[id]
		if f == nil then
			local marco = crear("Frame", { Name = u.name, Size = px(56, 64), BackgroundTransparency = 1, Parent = self.orden })
			local fondo = crear("Frame", { Size = px(52, 52), Position = px(2, 2), BackgroundColor3 = if u.team == 0 then Color3.fromHex("1d3a6e") else Color3.fromHex("6e2620"), Parent = marco }, { UI.esquina(26) })
			local borde = UI.borde(UI.EQUIPO[u.team + 1], 3)
			borde.Parent = fondo
			local cara = Retrato.nuevo(u.cls, self.aspectos[id + 1], "cara", { Size = UDim2.fromScale(1, 1), Parent = fondo })
			UI.esquina(26).Parent = cara
			local hueco = crear("Frame", { Size = px(48, 5), Position = px(4, 58), BackgroundColor3 = C.fondo, Parent = marco })
			local vida = crear("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.EQUIPO_CLARO[u.team + 1], Parent = hueco })
			f = { marco = marco, borde = borde, vida = vida, cara = cara }
			self.fichas[id] = f
		end
		f.marco.LayoutOrder = i
		f.vida.Size = UDim2.fromScale(u.hp / u.max_hp, 1)
		f.cara.ImageTransparency = if u.alive then 0 else 0.75
		f.borde.Color = if id == actual then C.dorado else UI.EQUIPO[u.team + 1]
		f.borde.Thickness = if id == actual then 5 else 3
	end
end

function HUD.explicar(self: any, abId: string?)
	self.info.Visible = abId ~= nil
	if abId == nil then
		return
	end
	local ab = Datos.HABILIDADES[abId]
	local t = { `<b>{UI.color(ab.name, C.dorado)}</b>   {UI.color(ab.ap .. " PA", C.activo)}`, ab.desc }
	local datos = {}
	if ab.target == "self" then
		table.insert(datos, "Propio")
	else
		local r = if ab.range[1] ~= ab.range[2] then `{ab.range[1]}–{ab.range[2]}` else tostring(ab.range[2])
		table.insert(datos, `Alcance {r}{LANZA[ab.cast or "any"] or ""}`)
		if not ab.los then
			table.insert(datos, "sin visión")
		end
	end
	if ab.area and ab.area.shape ~= "single" then
		local f = string.format(FORMA[ab.area.shape], ab.area.r)
		if (ab.affects or "all") == "all" and Motor.haceDano(ab) then
			f = UI.color(f .. ", también aliados", C.rojo)
		end
		table.insert(datos, f)
	end
	for _, d in { { "cooldown", "recarga %d" }, { "per_turn", "%d/turno" }, { "per_target", "%d/objetivo" } } do
		if ab[d[1]] then
			table.insert(datos, string.format(d[2], ab[d[1]]))
		end
	end
	table.insert(t, UI.color(table.concat(datos, " · "), "c9b49a"))
	local por = self.motivos[abId]
	if por and por ~= "" then
		table.insert(t, `<b>{UI.color(por, C.rojo)}</b>`)
	end
	self.info.Text = table.concat(t, "\n")
end

function HUD._ranuras(self: any, u: any)
	for _, r in self.ranuras do
		r.b:Destroy()
	end
	self.ranuras = {}
	for i, abId in Datos.CLASES[u.cls].abilities do
		local ab = Datos.HABILIDADES[abId]
		local b = crear("TextButton", {
			Name = abId, LayoutOrder = i, Text = Iconos.HABILIDAD[abId], TextSize = 27, BackgroundColor3 = Iconos.color(ab), Font = UI.NORMAL,
			TextColor3 = C.texto, Parent = self.bandeja,
		}, { UI.esquina(9) })
		local borde = UI.borde(C.bordeSuave, 2)
		borde.Parent = b
		texto({ Size = px(14, 14), Position = px(3, 1), Text = TECLAS[i], TextSize = 11, TextTransparency = 0.25, Parent = b })
		texto({
			Size = px(19, 17), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -2), Text = tostring(ab.ap), TextSize = 13, Font = UI.NEGRITA,
			TextColor3 = Color3.fromHex("3a1f10"), BackgroundColor3 = C.activo, BackgroundTransparency = 0, Parent = b,
		})
		local espera = texto({ Size = UDim2.fromScale(1, 1), Text = "", TextSize = 26, Font = UI.TITULO, BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 3, Parent = b })
		UI.esquina(9).Parent = espera
		b.Activated:Connect(function()
			self.acciones.habilidad(abId)
		end)
		b.MouseEnter:Connect(function()
			self:explicar(abId)
		end)
		b.MouseLeave:Connect(function()
			self:explicar(self.elegida)
		end)
		self.ranuras[abId] = { b = b, borde = borde, espera = espera }
	end
end

--- mio: si el jugador de esta pantalla controla a esa unidad ahora mismo.
function HUD.ponerBarra(self: any, m: any, id: number, mio: boolean, elegida: string?, quien: string?)
	self.barra.Visible = id >= 0
	if id < 0 then
		return
	end
	self.elegida = elegida
	local u = m:unidad(id)
	if self.deQuien ~= id then
		self.deQuien = id
		if self.retrato then
			self.retrato:Destroy()
		end
		self.retrato = Retrato.nuevo(u.cls, self.aspectos[id + 1], "cara", { Size = UDim2.fromScale(1, 1), Parent = self.cara })
		UI.esquina(33).Parent = self.retrato
		self.caraBorde.Color = UI.EQUIPO[u.team + 1]
		self:_ranuras(u)
	end
	self.nombre.Text = u.name
	self.datos.Text = `{UI.color("♥ " .. u.hp, C.rojo)}<font color="#bfa58a">/{u.max_hp}</font>\n{UI.color(u.ap .. " PA", C.activo)}  {UI.color(u.mp .. " PM", "6fd3ff")}`
	for abId, r in self.ranuras do
		local ab = Datos.HABILIDADES[abId]
		local cd = u.cooldowns[abId] or 0
		local por = ""
		if not mio then
			por = "Turno de otro personaje"
		elseif cd > 0 then
			por = `En recarga: {cd} turno{if cd == 1 then "" else "s"} más`
		elseif ab.per_turn and (u.casts_turn[abId] or 0) >= ab.per_turn then
			por = `Ya usada {ab.per_turn} {if ab.per_turn == 1 then "vez" else "veces"} este turno`
		elseif u.ap < ab.ap then
			por = `Faltan {ab.ap - u.ap} PA`
		end
		self.motivos[abId] = por
		r.espera.Text = if cd > 0 then tostring(cd) else ""
		r.espera.BackgroundTransparency = if por == "" then 1 else 0.45
		r.borde.Color = if abId == elegida then C.dorado else C.bordeSuave
		r.borde.Thickness = if abId == elegida then 4 else 2
	end
	UI.activar(self.fin, mio)
	if not mio then
		self.reloj.Text = quien or ""
		self.reloj.TextColor3 = C.tenue
	end
	self:explicar(elegida)
end

function HUD.ponerReloj(self: any, segundos: number)
	local s = math.clamp(math.ceil(segundos), 0, Tiempos.TURNO)
	self.reloj.Text = `⏱ {s} s`
	self.reloj.TextColor3 = if s <= 10 then C.rojo else C.verde
end

function HUD.ponerFicha(self: any, m: any, id: number)
	self.ficha.Visible = id >= 0
	if id < 0 then
		return
	end
	local u = m:unidad(id)
	local t = {
		`<b>{UI.color(u.name, UI.EQUIPO_CLARO[u.team + 1])}</b> · {Datos.CLASES[u.cls].role}`,
		`♥ {u.hp}/{u.max_hp}   PA {u.ap}   PM {u.mp}`,
	}
	for _, s in u.statuses do
		table.insert(t, `{Iconos.ESTADO[s.id] or "•"} {UI.color(Datos.ESTADOS[s.id] or s.id, "ffd04a")} ({s.turns} t)`)
	end
	self.ficha.Text = table.concat(t, "\n")
end

function HUD.anotar(self: any, linea: string)
	table.insert(self.lineas, linea)
	while #self.lineas > 9 do
		table.remove(self.lineas, 1)
	end
	self.registro.Text = table.concat(self.lineas, "\n")
	-- en pantallas bajas (móvil) taparía el tablero
	self.registro.Visible = not self.bajo
end

function HUD.anunciar(self: any, t: string, color: Color3?)
	self.cartel.Text = t
	self.cartel.BackgroundColor3 = color or Color3.fromHex("f2c27a")
	self.cartel.Visible = true
	self.cartel.Position = UDim2.new(0.5, 0, 0, 96)
	TweenService:Create(self.cartel, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 122) }):Play()
	local turno = {}
	self.turnoCartel = turno
	task.delay(1.2, function()
		if self.turnoCartel == turno then
			self.cartel.Visible = false
		end
	end)
end

function HUD.avisar(self: any, t: string)
	self.aviso.Text = t
	self.aviso.Visible = true
	self.info.Visible = false
	local turno = {}
	self.turnoAviso = turno
	task.delay(1.8, function()
		if self.turnoAviso == turno then
			self.aviso.Visible = false
		end
	end)
end

function HUD.ponerColocacion(self: any, si: boolean, t: string?, puede: boolean?)
	self.colocacion.Visible = si
	self.colocacionTexto.Text = t or ""
	UI.activar(self.listo, puede ~= false)
end

function HUD.terminar(self: any, t: string, color: Color3)
	self.barra.Visible = false
	self.colocacion.Visible = false
	self.info.Visible = false
	self.rendirse.Visible = false
	local p = panel({
		Name = "Final", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = px(440, 190), radio = 22, borde = Color3.fromHex("f2c27a"), grosor = 5, ZIndex = 8, Parent = self.raiz,
	})
	texto({ Size = UDim2.new(1, 0, 0, 80), Position = px(0, 14), Text = t, Font = UI.TITULO, TextSize = 42, TextColor3 = color, ZIndex = 9, Parent = p })
	boton({ Name = "Volver", Size = px(330, 58), Position = px(55, 108), Text = "Volver a elegir personajes", TextSize = 19, ZIndex = 9, Parent = p }, self.acciones.salir)
end

return HUD
