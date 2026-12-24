-- Un Roblox de mentira para Lune: objetos de verdad (la librería @lune/roblox conoce las
-- clases y propiedades reales, así que una propiedad mal escrita da error) y servicios imitados.
local roblox = require("@lune/roblox")
local Cargar = require("./cargar")

local Falso = {}

function Falso.volcar(raiz: any): { any }
	local r = {}
	for _, p in raiz:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local malla = p:FindFirstChildOfClass("SpecialMesh")
			local forma = "caja"
			if malla and malla.MeshType == roblox.Enum.MeshType.Sphere then
				forma = "bola"
			elseif p.ClassName == "Part" and p.Shape == roblox.Enum.PartType.Cylinder then
				forma = "cilindro"
			elseif p.ClassName == "Part" and p.Shape == roblox.Enum.PartType.Ball then
				forma = "bola"
			elseif p.ClassName == "WedgePart" then
				forma = "cuna"
			end
			table.insert(r, {
				f = forma, t = { p.Size.X, p.Size.Y, p.Size.Z }, c = { p.CFrame:GetComponents() },
				k = { p.Color.R, p.Color.G, p.Color.B }, a = 1 - p.Transparency, m = p.Material.Name, s = p.CastShadow,
			})
		end
	end
	return r
end

--- Opciones: extra = globales para los módulos; servicios = servicios imitados.
function Falso.nuevo(opciones: any?)
	local op = opciones or {}
	local cargar, nodo
	local ws = op.workspace or roblox.Instance.new("Folder")
	local servicios = op.servicios or {}
	local entorno: { [string]: any } = {
		Instance = roblox.Instance, Enum = roblox.Enum, workspace = ws,
	}
	for _, k in { "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "Rect", "NumberRange", "NumberSequence",
		"NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint", "Font", "Ray", "BrickColor" } do
		entorno[k] = (roblox :: any)[k]
	end
	entorno.typeof = function(v)
		return typeof(v)
	end
	entorno.game = {
		GetService = function(_, n)
			if n == "ReplicatedStorage" and servicios[n] == nil then
				return { WaitForChild = function(_, _)
					return nodo("src/shared")
				end }
			end
			return servicios[n] or error("servicio sin imitar: " .. n)
		end,
	}
	for k, v in op.extra or {} do
		entorno[k] = v
	end
	cargar, nodo = Cargar.nuevo("src", entorno)
	return { cargar = cargar, nodo = nodo, entorno = entorno, roblox = roblox }
end

return Falso
