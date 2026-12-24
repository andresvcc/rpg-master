--!strict
-- Prepara el estado del combate para viajar por un RemoteEvent. Roblox estropea las tablas con
-- claves numéricas salteadas, así que los obstáculos van como lista y el terreno como texto.
-- La semilla del azar no se envía: así nadie puede adivinar las próximas tiradas.
local Red = {}

local LETRA = { floor = ".", void = "w", rock = "#", tree = "T", crate = "c", barrel = "b" }
local TIPO = { ["."] = "floor", w = "void", ["#"] = "rock", T = "tree", c = "crate", b = "barrel" }

function Red.codificar(s: any): any
	local r = table.clone(s)
	r.rng = nil
	local letras = table.create(#s.cells)
	for i, t in s.cells do
		letras[i] = LETRA[t]
	end
	r.cells = table.concat(letras)
	r.obstacles = {}
	for c, hp in s.obstacles do
		table.insert(r.obstacles, { c, hp })
	end
	return r
end

function Red.decodificar(r: any): any
	local s = table.clone(r)
	s.rng = 1
	s.cells = table.create(#r.cells)
	for i = 1, #r.cells do
		s.cells[i] = TIPO[string.sub(r.cells, i, i)]
	end
	s.obstacles = {}
	for _, o in r.obstacles do
		s.obstacles[o[1]] = o[2]
	end
	return s
end

return Red
