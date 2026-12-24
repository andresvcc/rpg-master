--!strict
-- Efectos del combate: chispas, proyectiles, ondas y números flotantes. Todo con piezas simples.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local Tiempos = require(RS:WaitForChild("Tactica"):WaitForChild("Tiempos"))
local Tablero = require(script.Parent.Tablero)
local UI = require(script.Parent.UI)

local V, hex = Vector3.new, Color3.fromHex

local Efectos = {}
Efectos.__index = Efectos

local COLOR: { [string]: Color3 } = {
	fire_bolt = hex("ff8a2a"), explosion = hex("ff6a1a"), arrow = hex("f0e2c0"), wind = hex("bff5e6"), thorn = hex("7ccf4f"),
	heal = hex("7dff8f"), ice = hex("bfeaff"), poison = hex("9ad84a"), melee = hex("fff0c0"), buff = hex("ffe08a"),
}
Efectos.COLOR = COLOR
local MAX_CHISPAS = 160

function Efectos.nuevo(padre: Instance)
	local self: any = setmetatable({ carpeta = Instance.new("Folder"), chispas = {} }, Efectos)
	self.carpeta.Name = "Efectos"
	self.carpeta.Parent = padre
	self.conexion = RunService.Heartbeat:Connect(function(dt)
		self:_paso(dt)
	end)
	return self
end

function Efectos._paso(self: any, dt: number)
	for i = #self.chispas, 1, -1 do
		local c = self.chispas[i]
		c.t += dt
		if c.t >= c.vida then
			c.p:Destroy()
			self.chispas[i] = self.chispas[#self.chispas]
			self.chispas[#self.chispas] = nil
		else
			c.v += V(0, c.g * dt, 0)
			c.p.CFrame += c.v * dt
			c.p.Size = V(1, 1, 1) * c.tam * (1 - c.t / c.vida)
		end
	end
end

--- Chispas que salen de un punto. g = gravedad (negativa cae, positiva sube).
function Efectos.chispear(self: any, en: Vector3, color: Color3, n: number, fuerza: number, tam: number, g: number)
	for _ = 1, math.min(n, MAX_CHISPAS - #self.chispas) do
		local a, s = math.random() * 6.283, 0.4 + math.random() * 0.6
		local p = Tablero.pieza(self.carpeta, "bola", V(tam, tam, tam), CFrame.new(en), color, Enum.Material.Neon)
		p.CastShadow = false
		table.insert(self.chispas, {
			p = p, t = 0, vida = 0.35 + math.random() * 0.4, tam = tam * (0.7 + math.random() * 0.6), g = g,
			v = V(math.cos(a) * fuerza * s, fuerza * (0.4 + math.random() * 0.8), math.sin(a) * fuerza * s),
		})
	end
end

--- Bola que se abre y se desvanece.
function Efectos.onda(self: any, en: Vector3, color: Color3, diametro: number)
	local p = Tablero.pieza(self.carpeta, "bola", V(1, 1, 1), CFrame.new(en), color, Enum.Material.Neon)
	p.CastShadow = false
	p.Transparency = 0.35
	local tw = TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = V(diametro, diametro * 0.7, diametro), Transparency = 1 })
	tw.Completed:Once(function()
		p:Destroy()
	end)
	tw:Play()
end

--- Golpe de un tipo (los de COLOR) en un punto del suelo.
function Efectos.impacto(self: any, suelo: Vector3, tipo: string)
	local color = COLOR[tipo] or COLOR.melee
	local en = suelo + V(0, 2.6, 0)
	if tipo == "explosion" then
		self:onda(en, color, 9)
		self:chispear(en, hex("ffd04a"), 24, 14, 0.7, -26)
	elseif tipo == "heal" or tipo == "buff" then
		self:chispear(suelo + V(0, 0.5, 0), color, 18, 5, 0.45, 8)
	else
		self:onda(en, color, 4)
		self:chispear(en, color, 14, 9, 0.45, -18)
	end
end

--- Lanza un proyectil y espera a que llegue.
function Efectos.proyectil(self: any, de: Vector3, a: Vector3, tipo: string)
	local color = COLOR[tipo] or COLOR.arrow
	local flecha = tipo == "arrow"
	local p = Tablero.pieza(self.carpeta, if flecha then "caja" else "bola", if flecha then V(0.2, 0.2, 2) else V(1, 1, 1), CFrame.new(de), color, Enum.Material.Neon)
	p.CastShadow = false
	local alto = if flecha or tipo == "wind" then 1.2 else 2.6
	local t0 = os.clock()
	local antes = de
	while true do
		local f = math.min(1, (os.clock() - t0) / Tiempos.PROYECTIL)
		local en = de:Lerp(a, f) + V(0, math.sin(f * math.pi) * alto, 0)
		if (en - antes).Magnitude > 0.01 then
			p.CFrame = CFrame.lookAt(en, en + (en - antes))
		end
		antes = en
		if not flecha and #self.chispas < MAX_CHISPAS then
			self:chispear(en, color, 1, 1.5, 0.5, 0)
		end
		if f >= 1 then
			break
		end
		task.wait()
	end
	p:Destroy()
end

--- Texto que sube y se desvanece sobre un punto.
function Efectos.texto(self: any, en: Vector3, texto: string, color: Color3, tam: number?)
	local ancla = Tablero.pieza(self.carpeta, "caja", V(0.1, 0.1, 0.1), CFrame.new(en), color)
	ancla.Transparency = 1
	local cartel = UI.crear("BillboardGui", {
		Size = UDim2.fromOffset(260, 60), AlwaysOnTop = true, LightInfluence = 0, Adornee = ancla, Parent = ancla,
	})
	local l = UI.texto({
		Size = UDim2.fromScale(1, 1), Text = texto, Font = UI.TITULO, TextSize = tam or 30, TextColor3 = color,
		TextStrokeTransparency = 0, TextStrokeColor3 = hex("2a1d16"), Parent = cartel,
	})
	local info = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(cartel, info, { StudsOffsetWorldSpace = V(0, 3.2, 0) }):Play()
	task.delay(0.7, function()
		TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	task.delay(1.15, function()
		ancla:Destroy()
	end)
end

function Efectos.destruir(self: any)
	self.conexion:Disconnect()
	self.carpeta:Destroy()
end

return Efectos
