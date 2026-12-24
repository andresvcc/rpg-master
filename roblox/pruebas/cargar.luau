-- Carga los módulos de src/ fuera de Roblox (con Lune), imitando script.Parent y require.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local Cargar = {}

--- entorno: valores globales extra para los módulos (por ejemplo, un "game" de mentira).
function Cargar.nuevo(raiz: string, entorno: { [string]: any }?)
	local cache = {}
	local pedir
	local function nodo(ruta: string)
		return setmetatable({ __ruta = ruta }, {
			__index = function(_, k)
				if k == "Parent" then
					return nodo((string.gsub(ruta, "/[^/]+$", "")))
				elseif k == "Name" then
					return string.match(ruta, "[^/]+$")
				elseif k == "WaitForChild" or k == "FindFirstChild" then
					return function(_, hijo)
						return nodo(ruta .. "/" .. hijo)
					end
				end
				return nodo(ruta .. "/" .. k)
			end,
		})
	end
	function pedir(n)
		local ruta = n.__ruta
		if cache[ruta] == nil then
			local archivo = ruta .. ".luau"
			if not fs.isFile(archivo) then
				archivo = ruta .. ".client.luau"
			end
			if not fs.isFile(archivo) then
				archivo = ruta .. ".server.luau"
			end
			local env = { script = nodo(ruta), require = pedir }
			for k, v in entorno or {} do
				env[k] = v
			end
			local f = luau.load(fs.readFile(archivo), { debugName = archivo, environment = env })
			cache[ruta] = { f() }
		end
		return cache[ruta][1]
	end
	return function(ruta: string)
		return pedir(nodo(raiz .. "/" .. ruta))
	end, nodo
end

return Cargar
