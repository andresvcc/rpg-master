-- Vuelca las piezas de los 12 personajes a JSON para dibujarlas fuera de Roblox (tools/ver.js).
--   lune run pruebas/ver_modelos salida.json [animacion@segundos]
local fs, process, serde = require("@lune/fs"), require("@lune/process"), require("@lune/serde")
local Falso = require("./roblox_falso")
local mundo = Falso.nuevo()
local Modelo = mundo.cargar("client/Modelo")
local Datos = mundo.cargar("shared/Datos")
local anim, t = string.match(process.args[2] or "reposo@0", "(.+)@(.+)")
local salida = {}
for i, clase in Datos.ORDEN do
	local m = Modelo.nuevo(clase, nil, nil)
	m:poner(mundo.entorno.CFrame.new(((i - 1) % 6) * 5, 0, 0), Modelo.pose(anim, tonumber(t)))
	table.insert(salida, { nombre = Datos.CLASES[clase].name, piezas = Falso.volcar(m.modelo) })
end
fs.writeFile(process.args[1], serde.encode("json", salida))
print(#salida, "personajes,", #salida[1].piezas, "piezas el primero")
