--!strict
-- Personaje dentro de la interfaz (ViewportFrame): de cuerpo entero o solo la cara.
local UI = require(script.Parent.UI)
local Modelo = require(script.Parent.Modelo)

local Retrato = {}

--- modo: "cuerpo" o "cara". Devuelve el marco y el modelo (para girarlo).
function Retrato.nuevo(clase: string, aspecto: any, modo: string, props: { [string]: any }): (any, any)
	local p = table.clone(props)
	p.BackgroundTransparency = p.BackgroundTransparency or 1
	p.Ambient = Color3.fromRGB(190, 180, 186)
	p.LightColor = Color3.fromRGB(255, 244, 226)
	p.LightDirection = Vector3.new(0.5, -1, 1)
	local marco = UI.crear("ViewportFrame", p)
	local modelo = Modelo.nuevo(clase, aspecto, marco)
	modelo:poner(CFrame.Angles(0, math.rad(if modo == "cara" then 14 else 22), 0), Modelo.pose("reposo", 0))
	local camara = Instance.new("Camera")
	if modo == "cara" then
		camara.FieldOfView = 20
		camara.CFrame = CFrame.lookAt(Vector3.new(0, 5.1, -9.4), Vector3.new(0, 4.85, 0))
	else
		camara.FieldOfView = 24
		camara.CFrame = CFrame.lookAt(Vector3.new(0, 5.4, -18.5), Vector3.new(0, 3.75, 0))
	end
	camara.Parent = marco
	marco.CurrentCamera = camara
	return marco, modelo
end

return Retrato
