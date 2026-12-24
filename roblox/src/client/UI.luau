--!strict
-- Ayudas para construir la interfaz por código, con el mismo estilo cálido del juego original.
local UI = {}

local hex = Color3.fromHex
UI.C = {
	panel = hex("3a2a22"), panelOscuro = hex("2e2019"), fondo = hex("1e1410"), borde = hex("c9965a"), bordeSuave = hex("6b4a32"),
	boton = hex("6b4a33"), botonBorde = hex("e0b373"), activo = hex("f2b84b"), texto = hex("fff3dc"), suave = hex("e8c29a"),
	tenue = hex("bfa58a"), dorado = hex("ffe08a"), rojo = hex("ff7b6b"), verde = hex("7dff8f"),
}
UI.EQUIPO = { hex("3d8bff"), hex("ff5a4a") }
UI.EQUIPO_CLARO = { hex("8bb9ff"), hex("ff9c92") }
UI.TITULO = Enum.Font.FredokaOne
UI.NORMAL = Enum.Font.GothamMedium
UI.NEGRITA = Enum.Font.GothamBold

--- Crea un objeto con sus propiedades. 'Hijos' es una lista; las esquinas y el borde van aparte.
function UI.crear(clase: string, props: { [string]: any }, hijos: { Instance }?): any
	local o: any = Instance.new(clase)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	for k, v in props do
		if k ~= "Parent" then
			o[k] = v
		end
	end
	for _, h in hijos or {} do
		h.Parent = o
	end
	if props.Parent then
		o.Parent = props.Parent
	end
	return o
end

function UI.esquina(r: number): Instance
	return UI.crear("UICorner", { CornerRadius = UDim.new(0, r) })
end

function UI.borde(color: Color3, grosor: number?): Instance
	return UI.crear("UIStroke", { Color = color, Thickness = grosor or 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function UI.margen(x: number, y: number): Instance
	return UI.crear("UIPadding", {
		PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x), PaddingTop = UDim.new(0, y), PaddingBottom = UDim.new(0, y),
	})
end

function UI.lista(horizontal: boolean, separa: number, centro: boolean?): Instance
	return UI.crear("UIListLayout", {
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, separa),
		HorizontalAlignment = if centro or not horizontal then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left,
		VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
	})
end

function UI.panel(props: { [string]: any }, hijos: { Instance }?): any
	local p = table.clone(props)
	local radio, borde, grosor = p.radio or 14, p.borde or UI.C.borde, p.grosor
	p.radio, p.borde, p.grosor = nil, nil, nil
	p.BackgroundColor3 = p.BackgroundColor3 or UI.C.panel
	p.Active = true -- los clics sobre un panel no llegan al tablero
	p.BackgroundTransparency = p.BackgroundTransparency or 0.05
	local o = UI.crear("Frame", p, hijos)
	UI.esquina(radio).Parent = o
	UI.borde(borde, grosor).Parent = o
	return o
end

function UI.texto(props: { [string]: any }): any
	local p = table.clone(props)
	p.BackgroundTransparency = p.BackgroundTransparency or 1
	p.Font = p.Font or UI.NORMAL
	p.TextColor3 = p.TextColor3 or UI.C.texto
	p.TextSize = p.TextSize or 15
	return UI.crear("TextLabel", p)
end

function UI.boton(props: { [string]: any }, alPulsar: () -> ()): any
	local p = table.clone(props)
	local radio = p.radio or 12
	p.radio = nil
	p.Font = p.Font or UI.NEGRITA
	p.TextColor3 = p.TextColor3 or UI.C.texto
	p.TextSize = p.TextSize or 16
	p.BackgroundColor3 = p.BackgroundColor3 or UI.C.boton
	p.AutoButtonColor = true
	local o = UI.crear("TextButton", p, { UI.esquina(radio), UI.borde(UI.C.botonBorde, 2) })
	o.Activated:Connect(alPulsar)
	return o
end

--- Enciende o apaga un botón.
function UI.activar(boton: any, si: boolean)
	boton.Active = si
	boton.AutoButtonColor = si
	boton.TextTransparency = if si then 0 else 0.6
	boton.BackgroundTransparency = if si then 0 else 0.45
end

function UI.color(texto: string, c: Color3 | string): string
	return `<font color="#{if type(c) == "string" then c else c:ToHex()}">{texto}</font>`
end

--- Lienzo que ocupa la pantalla y se agranda o encoge para que la interfaz (pensada para
--- ancho x alto) quepa siempre, también en el móvil. Devuelve el marco donde construir.
function UI.lienzo(gui: any, ancho: number, alto: number, minimo: number): (any, () -> ())
	local escala = UI.crear("UIScale", {})
	local marco = UI.crear("Frame", { Name = "Lienzo", BackgroundTransparency = 1, Parent = gui }, { escala })
	local function ajustar()
		local t = gui.AbsoluteSize
		if t.X < 1 or t.Y < 1 then
			return
		end
		local k = math.clamp(math.min(t.X / ancho, t.Y / alto), minimo, 1.8)
		escala.Scale = k
		marco.Size = UDim2.fromOffset(t.X / k, t.Y / k)
	end
	ajustar()
	local conexion = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustar)
	return marco, function()
		conexion:Disconnect()
	end
end

return UI
