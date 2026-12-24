-- Vuelca pantallas del juego (interfaz y escena 3D) a JSON para dibujarlas con tools/ver_pantalla.js.
--   lune run pruebas/ver_pantallas carpeta
local fs, process, serde = require("@lune/fs"), require("@lune/process"), require("@lune/serde")
local roblox = require("@lune/roblox")
local S = require("./simulador")
local Falso = require("./roblox_falso")
local aux = Falso.nuevo()
local Datos, Motor, Red, IA, Casilla =
	aux.cargar("shared/Datos"), aux.cargar("shared/Motor"), aux.cargar("shared/Red"), aux.cargar("shared/IA"), aux.cargar("shared/Casilla")
local V2, V3, Enum = roblox.Vector2, roblox.Vector3, roblox.Enum
local carpeta = process.args[1]
math.randomseed(4)

local function de(o: any, k: string, si: any): any
	local ok, v = pcall(function()
		return o[k]
	end)
	return if ok and v ~= nil then v else si
end
local function color(c: any): { number }
	return { c.R, c.G, c.B }
end
local function u2(u: any): { number }
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
local function camaraDe(c: any): any
	return { fov = c.FieldOfView, c = { c.CFrame:GetComponents() } }
end

local CERO = roblox.UDim2.new()
local function nodo(o: any): any
	local n: any = { clase = o.ClassName, nombre = o.Name, hijos = {}, orden = de(o, "LayoutOrder", 0), z = de(o, "ZIndex", 1) }
	if o:IsA("GuiObject") then
		if not o.Visible then
			return nil
		end
		local ap = de(o, "AnchorPoint", V2.new())
		n.pos, n.tam, n.ancla = u2(de(o, "Position", CERO)), u2(de(o, "Size", CERO)), { ap.X, ap.Y }
		n.auto = de(o, "AutomaticSize", Enum.AutomaticSize.None).Name
		n.fondo, n.alfa = color(de(o, "BackgroundColor3", roblox.Color3.new(1, 1, 1))), 1 - de(o, "BackgroundTransparency", 0)
		if o:IsA("TextLabel") or o:IsA("TextButton") then
			n.texto = {
				t = o.Text, tam = o.TextSize, fuente = if o.TextSize >= 24 then "One" else "Bold", color = color(o.TextColor3), alfa = 1 - de(o, "TextTransparency", 0), rico = de(o, "RichText", false),
				x = de(o, "TextXAlignment", Enum.TextXAlignment.Center).Name, y = de(o, "TextYAlignment", Enum.TextYAlignment.Center).Name,
				parte = de(o, "TextWrapped", false), trazo = 1 - de(o, "TextStrokeTransparency", 1),
			}
		elseif o.ClassName == "ViewportFrame" then
			n.piezas, n.camara, n.alfaImagen = Falso.volcar(o), camaraDe(o:FindFirstChildOfClass("Camera")), 1 - de(o, "ImageTransparency", 0)
		end
	end
	for _, h in o:GetChildren() do
		if h.ClassName == "UICorner" then
			n.radio = h.CornerRadius.Offset
		elseif h.ClassName == "UIStroke" then
			n.trazo = { color = color(h.Color), g = h.Thickness, borde = h.ApplyStrokeMode == Enum.ApplyStrokeMode.Border }
		elseif h.ClassName == "UIPadding" then
			n.margen = { h.PaddingLeft.Offset, h.PaddingTop.Offset }
		elseif h.ClassName == "UIListLayout" then
			n.lista = { horizontal = h.FillDirection == Enum.FillDirection.Horizontal, separa = h.Padding.Offset }
		elseif h.ClassName == "UIGridLayout" then
			n.rejilla = { u2(h.CellSize), u2(h.CellPadding) }
		elseif h.ClassName == "UIScale" then
			n.escala = h.Scale
		elseif h.ClassName == "UIGradient" then
			local k = h.Color.Keypoints
			n.degradado = { color(k[1].Value), color(k[#k].Value) }
		elseif h:IsA("GuiObject") then
			table.insert(n.hijos, nodo(h))
		end
	end
	return n
end

local function foto(c: any, nombre: string)
	local d: any = { w = c.camara.ViewportSize.X, h = c.camara.ViewportSize.Y, gui = nodo(c.buscar("Tactica")), carteles = {} }
	if c.ws:FindFirstChild("Combate") then
		d.escena, d.camara = Falso.volcar(c.ws), camaraDe(c.camara)
		for _, b in c.ws:GetDescendants() do
			if b.ClassName == "BillboardGui" and b.Enabled then
				local n = nodo(b)
				n.tam = u2(b.Size)
				local s = de(b, "StudsOffsetWorldSpace", V3.new())
				local p = b.Adornee.CFrame.Position + s
				n.en = { p.X, p.Y, p.Z }
				table.insert(d.carteles, n)
			end
		end
	end
	fs.writeFile(`{carpeta}/{nombre}.json`, serde.encode("json", d))
	print(nombre)
end

local function pasar(c: any, s: number, hasta: (() -> any)?)
	local fin = S.ahora() + s
	while S.ahora() < fin do
		S.paso(1 / 30, { c })
		if hasta and hasta() then
			return
		end
	end
end
local function modelo(c: any): any
	for i = #c.recibidos, 1, -1 do
		local r = c.recibidos[i]
		if r.que == "eventos" or r.que == "partida" then
			return Motor.deEstado(Red.decodificar(r.d.estado))
		end
	end
	return nil
end
local function senalar(c: any, m: any, casilla: number)
	local x, y = Casilla.xy(casilla)
	c.entrada.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = V3.new((x - (m.state.w - 1) / 2) * 4, (y - (m.state.h - 1) / 2) * 4, 0), Delta = V3.new() }, false)
end

S.servidor()
for _, caso in { { "pc", V2.new(1280, 720), false }, { "movil", V2.new(812, 375), true } } do
	local n: string = caso[1] :: any
	local c = S.entrar(n, caso[2], caso[3] :: any)
	pasar(c, 1)
	local claves = Datos.ORDEN
	for _, i in { 1, 4, 6 } do
		c.pulsar(claves[i])
	end
	foto(c, n .. "_1_seleccion")
	c.pulsar("Vestuario")
	pasar(c, 0.2)
	foto(c, n .. "_2_vestuario")
	c.buscar("Vestidor"):FindFirstChild("Listo", true).Activated:Fire()
	c.pulsar("Combatir")
	pasar(c, 1)
	foto(c, n .. "_3_colocar")
	c.pulsar("Listo")
	-- juega hasta tener a tiro a alguien y fotografía la puntería
	local hechas = {}
	local t0 = S.ahora()
	while S.ahora() - t0 < 260 do
		pasar(c, 5)
		local m = modelo(c)
		local id = m:idActual()
		if m.state.phase ~= "battle" then
			break
		elseif m:unidad(id).team == 0 then
			if not hechas.mover then
				hechas.mover = true
				local lejos, d = nil, -1
				for p, info in m:alcanzables(id) do
					local q = Casilla.dist(p, m:unidad(id).pos)
					if q > d then
						lejos, d = p, q
					end
				end
				senalar(c, m, lejos)
				pasar(c, 0.3)
				foto(c, n .. "_4_mover")
			end
			local a = IA.siguiente(m, id)
			if a.type == "cast" and not c.buscar(a.ability) then
				continue -- aún se está viendo lo anterior
			elseif a.type == "end_turn" then
				c.pulsar("FinTurno")
			elseif a.type == "move" then
				c.enviar("accion", a)
			else
				c.pulsar(a.ability)
				if Datos.HABILIDADES[a.ability].target ~= "self" then
					senalar(c, m, a.cell)
					local danos = m:prever(id, a.ability, a.cell)
					if #danos > 0 and not hechas.apuntar then
						hechas.apuntar = true
						pasar(c, 0.2)
						foto(c, n .. "_5_apuntar")
						c.enviar("accion", a)
						pasar(c, 0.75)
						foto(c, n .. "_6_golpe")
					elseif hechas.apuntar and #danos > 0 then
						pasar(c, 0.1)
						c.enviar("accion", a)
					else
						c.enviar("accion", a)
					end
				end
			end
		end
	end
	if modelo(c).state.phase ~= "ended" then
		c.pulsar("Rendirse")
		c.pulsar("Rendirse")
	end
	pasar(c, 25)
	foto(c, n .. "_7_final")
	S.irse(c)
end
