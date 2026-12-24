--!strict
-- Tablero 3D: casillas, agua, obstáculos, bosque de alrededor y resaltados.
-- Se construye solo en la pantalla de cada jugador, así que caben muchas partidas en un servidor.
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Tactica = RS:WaitForChild("Tactica")
local Casilla = require(Tactica:WaitForChild("Casilla"))
local Tiempos = require(Tactica:WaitForChild("Tiempos"))

local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rgb, rad = Color3.fromRGB, math.rad

local Tablero = {}
Tablero.__index = Tablero

local LADO = 4 -- studs por casilla
local BORDE = 5 -- casillas de bosque alrededor
Tablero.LADO = LADO

local VERDES = { rgb(94, 190, 92), rgb(84, 176, 84) }

local function pieza(padre: Instance, forma: string, tam: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = tam
	if forma == "cilindro" then -- vertical
		p.Shape = Enum.PartType.Cylinder
		p.Size = V(tam.Y, tam.X, tam.Z)
		cf = cf * ANG(0, 0, rad(90))
	elseif forma == "bola" then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.CFrame = cf
	p.Parent = padre
	return p
end
Tablero.pieza = pieza

-- Obstáculos y decoración (cada función monta el modelo alrededor del origen) ----------------
local HACER: { [string]: (m: Model, azar: Random) -> () } = {}

function HACER.tree(m, azar)
	local tronco = rgb(150, 92, 60)
	local claro = rgb(120, 200, 80):Lerp(rgb(70, 160, 80), azar:NextNumber())
	local alto = azar:NextNumber(2, 2.8)
	pieza(m, "cilindro", V(0.7, alto, 0.7), CF(0, alto / 2, 0), tronco)
	local tipo = azar:NextInteger(1, 3)
	if tipo == 1 then -- redondo
		pieza(m, "bola", V(3.6, 3.4, 3.6), CF(0, alto + 1.2, 0), claro)
		pieza(m, "bola", V(2.2, 1.9, 2.2), CF(0.9, alto + 0.2, 0.7), claro:Lerp(rgb(40, 110, 60), 0.2))
	elseif tipo == 2 then -- abeto
		for i = 0, 7 do
			local f = i / 7
			pieza(m, "cilindro", V(3.4 - 3 * f, 0.62, 3.4 - 3 * f), CF(0, alto - 0.5 + i * 0.56, 0), claro:Lerp(rgb(30, 100, 60), 0.45 - 0.3 * f))
		end
	else -- copas cuadradas, como las del bosque original
		pieza(m, "caja", V(2.6, 2.3, 2.6), CF(0, alto + 0.9, 0) * ANG(0.08, 0.4, 0.06), claro)
		pieza(m, "caja", V(1.6, 1.5, 1.6), CF(0.9, alto - 0.2, -0.6) * ANG(0, 0.9, 0.1), claro:Lerp(rgb(40, 110, 60), 0.2))
	end
end

function HACER.rock(m, azar)
	local gris = rgb(150, 152, 164)
	pieza(m, "caja", V(2.5, 2.1, 2.2), CF(0, 0.9, 0) * ANG(0.12, azar:NextNumber(0, 3), 0.1), gris)
	pieza(m, "caja", V(1.6, 1.5, 1.6), CF(0.5, 1.9, 0.2) * ANG(0.3, azar:NextNumber(0, 3), 0.25), gris:Lerp(rgb(255, 255, 255), 0.12))
	pieza(m, "caja", V(1.1, 0.9, 1), CF(-1.1, 0.4, 0.9) * ANG(0.2, 1, 0.1), gris:Lerp(rgb(0, 0, 0), 0.1))
end

function HACER.crate(m)
	local madera, borde = rgb(206, 134, 78), rgb(236, 220, 196)
	pieza(m, "caja", V(2.3, 2.3, 2.3), CF(0, 1.2, 0), madera, Enum.Material.WoodPlanks)
	for _, y in { 0.2, 2.2 } do
		for _, s in { -1, 1 } do
			pieza(m, "caja", V(2.6, 0.34, 0.34), CF(0, y, s * 1.13), borde)
			pieza(m, "caja", V(0.34, 0.34, 2.6), CF(s * 1.13, y, 0), borde)
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			pieza(m, "caja", V(0.34, 2.3, 0.34), CF(sx * 1.13, 1.2, sz * 1.13), borde)
		end
	end
end

function HACER.barrel(m)
	local rojo, aro = rgb(214, 84, 58), rgb(238, 232, 224)
	pieza(m, "cilindro", V(2, 2.5, 2), CF(0, 1.25, 0), rojo)
	pieza(m, "bola", V(2.35, 2.4, 2.35), CF(0, 1.25, 0), rojo)
	pieza(m, "cilindro", V(2.3, 0.26, 2.3), CF(0, 0.55, 0), aro)
	pieza(m, "cilindro", V(2.3, 0.26, 2.3), CF(0, 1.95, 0), aro)
	pieza(m, "cilindro", V(1.7, 0.08, 1.7), CF(0, 2.52, 0), rgb(120, 48, 36))
	pieza(m, "cilindro", V(0.16, 0.6, 0.16), CF(0, 2.75, 0) * ANG(0, 0, 0.3), rgb(250, 200, 90), Enum.Material.Neon)
end

function HACER.bramble(m, azar)
	for i = 1, 5 do
		local a = i * 1.26
		pieza(m, "bola", V(1.7, 1.5, 1.7), CF(math.cos(a) * 0.8, 0.8 + (i % 2) * 0.5, math.sin(a) * 0.8), rgb(76, 132, 60):Lerp(rgb(110, 170, 70), azar:NextNumber()))
		pieza(m, "caja", V(0.16, 1.5, 0.16), CF(math.cos(a), 1.6, math.sin(a)) * ANG(math.sin(a) * 0.7, 0, -math.cos(a) * 0.7), rgb(120, 84, 60))
	end
end

function HACER.stone(m)
	pieza(m, "caja", V(3.5, 2.4, 3), CF(0, 1.2, 0), rgb(140, 144, 156), Enum.Material.Slate)
	pieza(m, "caja", V(2.7, 1.3, 2.5), CF(0.2, 3, 0) * ANG(0, 0.12, 0), rgb(164, 168, 180), Enum.Material.Slate)
end

function HACER.ice(m)
	local p = pieza(m, "caja", V(2.9, 3.2, 2.9), CF(0, 1.6, 0), rgb(170, 226, 255), Enum.Material.Glass)
	p.Transparency = 0.15
	pieza(m, "caja", V(1.3, 1.7, 1.3), CF(0.8, 3.1, 0.4) * ANG(0.2, 0.6, 0.25), rgb(214, 242, 255))
	pieza(m, "caja", V(1, 1.2, 1), CF(-0.9, 3.1, -0.6) * ANG(-0.2, 0.3, -0.2), rgb(200, 236, 255))
end

function HACER.arbusto(m, azar)
	pieza(m, "bola", V(1.1, 0.8, 1.1), CF(0, 0.25, 0), rgb(120, 200, 80):Lerp(rgb(80, 170, 80), azar:NextNumber()))
end
function HACER.hierba(m)
	for i = -1, 1 do
		pieza(m, "caja", V(0.12, 0.8, 0.2), CF(i * 0.2, 0.35, 0) * ANG(0, i, -i * 0.35), rgb(150, 214, 90))
	end
end
function HACER.piedrecita(m)
	pieza(m, "caja", V(0.6, 0.4, 0.5), CF(0, 0.15, 0) * ANG(0.2, 0.6, 0.1), rgb(170, 172, 182))
end

-- ------------------------------------------------------------------------------------------

function Tablero.nuevo(estado: any, padre: Instance)
	local self: any = setmetatable({
		w = estado.w, h = estado.h, raiz = Instance.new("Folder"), obstaculos = {}, libres = {}, usados = {},
	}, Tablero)
	self.raiz.Name = "Tablero"
	self.capa = Instance.new("Folder")
	self.capa.Name = "Resaltados"
	self.capa.Parent = self.raiz
	self:_terreno(estado)
	for y = 0, self.h - 1 do
		for x = 0, self.w - 1 do
			local tipo = estado.cells[y * self.w + x + 1]
			if tipo ~= "floor" and tipo ~= "void" then
				self:crearObstaculo(Casilla.de(x, y), tipo, true)
			end
		end
	end
	for _, b in estado.brambles do
		self:crearObstaculo(b.pos, b.kind or "bramble", true)
	end
	self.raiz.Parent = padre
	return self
end

function Tablero.aMundo(self: any, c: number): Vector3
	local x, y = Casilla.xy(c)
	return V((x - (self.w - 1) / 2) * LADO, 0, (y - (self.h - 1) / 2) * LADO)
end

function Tablero.aCasilla(self: any, p: Vector3): number
	return Casilla.de(math.floor(p.X / LADO + self.w / 2), math.floor(p.Z / LADO + self.h / 2))
end

function Tablero._terreno(self: any, estado: any)
	local suelo = Instance.new("Folder")
	suelo.Name = "Terreno"
	suelo.Parent = self.raiz
	local azar = Random.new(7)
	local function losa(tam: Vector3, en: Vector3, color: Color3, material: Enum.Material?)
		local p = pieza(suelo, "caja", tam, CF(en), color, material)
		p.CastShadow = false
		return p
	end
	for y = 0, self.h - 1 do
		for x = 0, self.w - 1 do
			local en = self:aMundo(Casilla.de(x, y))
			local tipo = estado.cells[y * self.w + x + 1]
			if tipo == "void" then
				losa(V(LADO, 1, LADO), en - V(0, 2.4, 0), rgb(120, 96, 72))
				losa(V(LADO, 1.4, LADO), en - V(0, 1.2, 0), rgb(70, 160, 236)).Transparency = 0.15
			else
				losa(V(LADO, 3, LADO), en - V(0, 1.5, 0), VERDES[(x + y) % 2 + 1]:Lerp(rgb(130, 206, 96), azar:NextNumber() * 0.18))
				local k = azar:NextNumber()
				if tipo == "floor" and k < 0.2 then
					local m = self:_montar(if k < 0.09 then "hierba" elseif k < 0.15 then "arbusto" else "piedrecita", azar)
					m:PivotTo(CF(en + V(azar:NextNumber(-1.3, 1.3), 0, azar:NextNumber(-1.3, 1.3))) * ANG(0, azar:NextNumber(0, 6), 0))
					m.Parent = suelo
				end
			end
		end
	end
	-- marco de bosque alrededor y suelo lejano
	local W, H = self.w * LADO, self.h * LADO
	local function marco(grueso: number, dentroX: number, dentroZ: number, y: number, color: Color3)
		for _, s in { -1, 1 } do
			losa(V(dentroX + grueso * 2, 3, grueso), V(0, y - 1.5, s * (dentroZ + grueso) / 2), color)
			losa(V(grueso, 3, dentroZ), V(s * (dentroX + grueso) / 2, y - 1.5, 0), color)
		end
	end
	local g = BORDE * LADO
	marco(g, W, H, -0.02, rgb(62, 142, 74))
	marco(500, W + g * 2, H + g * 2, -0.04, rgb(52, 122, 64))
	local puestos = 0
	while puestos < 150 do
		local ex, ez = W / 2 + g * 1.9, H / 2 + g * 1.9
		local x, z = azar:NextNumber(-ex, ex), azar:NextNumber(-ez, ez)
		if math.abs(x) < W / 2 + 2.5 and math.abs(z) < H / 2 + 2.5 then
			continue
		end
		puestos += 1
		local k = azar:NextNumber()
		local m = self:_montar(if k < 0.75 then "tree" elseif k < 0.85 then "rock" else "arbusto", azar, azar:NextNumber(1, 1.7))
		m:PivotTo(CF(x, 0, z) * ANG(0, azar:NextNumber(0, 6), 0))
		m.Parent = suelo
	end
end

function Tablero._montar(_self: any, tipo: string, azar: Random, escala: number?): Model
	local m = Instance.new("Model")
	m.Name = tipo
	HACER[tipo](m, azar)
	if escala then
		for _, p in m:GetChildren() :: { any } do
			p.Size *= escala
			p.CFrame = CF(p.CFrame.Position * escala) * p.CFrame.Rotation
		end
	end
	m.WorldPivot = CFrame.identity
	return m
end

function Tablero.crearObstaculo(self: any, c: number, tipo: string, yaEstaba: boolean?)
	self:quitarObstaculo(c)
	local azar = Random.new(c)
	local m = self:_montar(tipo, azar)
	local cf = CF(self:aMundo(c)) * ANG(0, if tipo == "tree" or tipo == "rock" then azar:NextNumber(0, 6) else 0, 0)
	m:PivotTo(cf)
	m.Parent = self.raiz
	self.obstaculos[c] = { modelo = m, tipo = tipo, cf = cf, tapa = false }
	if not yaEstaba then
		self:_mover(m, cf * CF(0, 5, 0), cf, 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
end

--- Mueve un modelo de un sitio a otro sin esperar.
function Tablero._mover(_self: any, m: Model, de: CFrame, a: CFrame, dur: number, estilo: Enum.EasingStyle?, sentido: Enum.EasingDirection?)
	task.spawn(function()
		local t0 = os.clock()
		while m.Parent do
			local f = math.min(1, (os.clock() - t0) / dur)
			m:PivotTo(de:Lerp(a, TweenService:GetValue(f, estilo or Enum.EasingStyle.Quad, sentido or Enum.EasingDirection.Out)))
			if f >= 1 then
				break
			end
			task.wait()
		end
	end)
end

function Tablero.quitarObstaculo(self: any, c: number)
	local o = self.obstaculos[c]
	if o then
		self.obstaculos[c] = nil
		o.modelo:Destroy()
	end
end

--- Temblor al recibir un golpe.
function Tablero.sacudir(self: any, c: number)
	local o = self.obstaculos[c]
	if o then
		self:_mover(o.modelo, o.cf * ANG(0.16, 0, 0.12), o.cf, 0.3, Enum.EasingStyle.Elastic)
	end
end

--- Rompe el obstáculo: los árboles caen y lo demás se hunde.
function Tablero.romper(self: any, c: number)
	local o = self.obstaculos[c]
	if o == nil then
		return
	end
	self.obstaculos[c] = nil
	local fin = if o.tipo == "tree" then o.cf * ANG(rad(88), 0, 0) else o.cf * CF(0, -3.5, 0)
	self:_mover(o.modelo, o.cf, fin, 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.5, function()
		o.modelo:Destroy()
	end)
end

--- Desliza una caja o un barril por el camino (espera a que llegue). Si cae al agua, se hunde.
function Tablero.empujarObstaculo(self: any, camino: { number }, hunde: boolean)
	local o = self.obstaculos[camino[1]]
	if o == nil then
		return
	end
	self.obstaculos[camino[1]] = nil
	for i = 2, #camino do
		local a = CF(self:aMundo(camino[i]))
		self:_mover(o.modelo, o.cf, a, Tiempos.EMPUJE)
		o.cf = a
		task.wait(Tiempos.EMPUJE)
	end
	if hunde then
		self:_mover(o.modelo, o.cf, o.cf * CF(0, -5, 0), 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.45, function()
			o.modelo:Destroy()
		end)
	else
		self.obstaculos[camino[#camino]] = o
	end
end

--- Deja los obstáculos exactamente como dice el estado (por si se perdió algún evento).
function Tablero.igualar(self: any, estado: any)
	local debe: { [number]: string } = {}
	for c in estado.obstacles do
		local x, y = Casilla.xy(c)
		debe[c] = estado.cells[y * self.w + x + 1]
	end
	for _, b in estado.brambles do
		debe[b.pos] = b.kind or "bramble"
	end
	for c, o in table.clone(self.obstaculos) do
		if debe[c] ~= o.tipo then
			self:quitarObstaculo(c)
		end
	end
	for c, tipo in debe do
		if self.obstaculos[c] == nil then
			self:crearObstaculo(c, tipo, true)
		end
	end
end

-- Resaltados ----------------------------------------------------------------------------------

function Tablero.limpiar(self: any)
	for _, p in self.usados do
		p.Transparency = 1
		table.insert(self.libres, p)
	end
	table.clear(self.usados)
end

--- Pinta casillas. 'capa' (0, 1, 2...) las separa en altura para que no parpadeen.
function Tablero.resaltar(self: any, casillas: { number }, color: Color3, transparencia: number, capa: number?)
	for _, c in casillas do
		local p = table.remove(self.libres)
		if p == nil then
			p = pieza(self.capa, "caja", V(LADO - 0.3, 0.06, LADO - 0.3), CFrame.identity, color)
			p.CastShadow = false
		end
		p.Color = color
		p.Transparency = transparencia
		p.CFrame = CF(self:aMundo(c) + V(0, 0.05 + (capa or 0) * 0.05, 0))
		table.insert(self.usados, p)
	end
end

--- Hace semitransparentes los obstáculos que tapan a alguien desde la cámara.
function Tablero.destapar(self: any, puntos: { Vector3 }, camara: Vector3)
	for _, o in self.obstaculos do
		local tapa = false
		local centro = o.cf.Position + V(0, 2.5, 0)
		for _, p in puntos do
			local haciaCam = camara - p
			local d = (centro - p):Dot(haciaCam.Unit)
			if d > 1.5 and (centro - p - haciaCam.Unit * d).Magnitude < 2.7 then
				tapa = true
				break
			end
		end
		if tapa ~= o.tapa then
			o.tapa = tapa
			for _, parte in o.modelo:GetDescendants() do
				if parte:IsA("BasePart") then
					parte.LocalTransparencyModifier = if tapa then 0.65 else 0
				end
			end
		end
	end
end

function Tablero.destruir(self: any)
	self.raiz:Destroy()
end

return Tablero
