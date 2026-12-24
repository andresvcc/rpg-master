--!strict
-- Un personaje en el tablero: modelo animado, aro del equipo, barra de vida y estados.
local RS = game:GetService("ReplicatedStorage")
local Iconos = require(RS:WaitForChild("Tactica"):WaitForChild("Iconos"))
local Modelo = require(script.Parent.Modelo)
local Tablero = require(script.Parent.Tablero)
local UI = require(script.Parent.UI)

local V = Vector3.new

local Actor = {}
Actor.__index = Actor

function Actor.nuevo(u: any, aspecto: any, en: Vector3, padre: Instance)
	local self: any = setmetatable({
		id = u.id, equipo = u.team, max = u.max_hp, hp = u.hp, hpVisto = u.hp,
		pos = en, giro = 0, giroMeta = 0, anim = "reposo", t = u.id * 0.7,
		muerto = false, oculto = false, activo = false, escala = 1, transp = 0,
	}, Actor)
	self.modelo = Modelo.nuevo(u.cls, aspecto, padre)
	-- contorno oscuro, como en el juego original
	self.contorno = UI.crear("Highlight", {
		FillTransparency = 1, OutlineColor = Color3.fromRGB(38, 24, 28), OutlineTransparency = 0.1,
		DepthMode = Enum.HighlightDepthMode.Occluded, Parent = self.modelo.modelo,
	})
	self.aro = Tablero.pieza(padre, "cilindro", V(3.1, 0.08, 3.1), CFrame.new(en), UI.EQUIPO[u.team + 1], Enum.Material.Neon)
	self.aro.CastShadow = false
	self.aro.Transparency = 0.35
	self.ancla = Tablero.pieza(padre, "caja", V(0.1, 0.1, 0.1), CFrame.new(en), Color3.new())
	self.ancla.Transparency = 1
	self.cartel = UI.crear("BillboardGui", {
		Size = UDim2.fromOffset(60, 32), AlwaysOnTop = true, LightInfluence = 0, Adornee = self.ancla, Parent = self.ancla,
	})
	self.estados = UI.texto({ Size = UDim2.new(1, 40, 0, 20), Position = UDim2.fromOffset(-20, 0), TextSize = 15, Text = "", Parent = self.cartel })
	local barra = UI.crear("Frame", {
		Size = UDim2.new(1, 0, 0, 9), Position = UDim2.fromOffset(0, 22), BackgroundColor3 = Color3.fromRGB(22, 18, 26), Parent = self.cartel,
	}, { UI.esquina(5) })
	self.relleno = UI.crear("Frame", {
		Size = UDim2.new(1, -4, 1, -4), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = UI.EQUIPO[u.team + 1], Parent = barra,
	}, { UI.esquina(4) })
	self:mirar(-en, true)
	return self
end

function Actor.mirar(self: any, dir: Vector3, yaMismo: boolean?)
	if math.abs(dir.X) + math.abs(dir.Z) < 0.05 then
		return
	end
	self.giroMeta = math.atan2(-dir.X, -dir.Z)
	if yaMismo then
		self.giro = self.giroMeta
	end
end

function Actor.animar(self: any, anim: string)
	if not self.muerto then
		self.anim = anim
		self.t = 0
	end
end

function Actor.ponerEstados(self: any, estados: { any })
	local r = {}
	for _, s in estados do
		table.insert(r, Iconos.ESTADO[s.id] or "•")
	end
	self.estados.Text = table.concat(r)
end

--- Invisible: 'oculto' del todo para el rival, o medio transparente para los suyos.
function Actor.sigilo(self: any, invisible: boolean, oculto: boolean)
	self.oculto = invisible and oculto
	local t = if self.oculto then 1 elseif invisible then 0.6 else 0
	if t ~= self.transp then
		self.transp = t
		self.modelo:transparencia(t)
		self.contorno.Enabled = t < 1
	end
end

function Actor.morir(self: any)
	self:animar("caer")
	self.muerto = true
	self.cartel.Enabled = false
	self.aro.Transparency = 1
	task.delay(1.6, function()
		self.modelo:transparencia(1)
		self.contorno.Enabled = false
		self.quieto = true
	end)
end

function Actor.paso(self: any, dt: number)
	if self.quieto then
		return
	end
	self.t += dt
	local dur = Modelo.DURACION[self.anim]
	if dur and self.t >= dur then
		self.anim = "reposo"
		self.t = 0
	end
	local d = (self.giroMeta - self.giro + math.pi) % (2 * math.pi) - math.pi
	self.giro += d * math.min(1, dt * 14)
	self.modelo:poner(CFrame.new(self.pos) * CFrame.Angles(0, self.giro, 0), Modelo.pose(self.anim, self.t))
	if self.muerto then
		return
	end
	local visible = not self.oculto
	self.cartel.Enabled = visible
	self.aro.Transparency = if visible then 0.35 else 1
	local late = if self.activo then 1 + math.sin(os.clock() * 6) * 0.08 else 1
	self.aro.Size = V(0.08, 3.1 * late, 3.1 * late)
	self.aro.CFrame = CFrame.new(self.pos + V(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	self.ancla.CFrame = CFrame.new(self.pos + V(0, 7.6, 0))
	local dif = self.hp - self.hpVisto
	self.hpVisto += math.sign(dif) * math.min(math.abs(dif), dt * math.max(20, math.abs(dif) * 4))
	self.relleno.Size = UDim2.new(math.clamp(self.hpVisto / self.max, 0, 1), -4, 1, -4)
end

return Actor
