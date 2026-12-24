--!strict
--!optimize 2
--!native
-- Una casilla se guarda como un solo número: se compara con ==, sirve de clave de tabla,
-- viaja barata por la red y se suma con una dirección (casilla + Casilla.dir(1, 0)).
-- El orden numérico es "primero x, luego y", el mismo que usa la IA para desempatar.
local Casilla = {}

local MARGEN = 64

function Casilla.de(x: number, y: number): number
	return (x + MARGEN) * 256 + y + MARGEN
end

function Casilla.dir(dx: number, dy: number): number
	return dx * 256 + dy
end

function Casilla.xy(c: number): (number, number)
	return c // 256 - MARGEN, c % 256 - MARGEN
end

function Casilla.dist(a: number, b: number): number
	return math.abs(a // 256 - b // 256) + math.abs(a % 256 - b % 256)
end

--- Distancia contando las diagonales como un paso.
function Casilla.distDiagonal(a: number, b: number): number
	return math.max(math.abs(a // 256 - b // 256), math.abs(a % 256 - b % 256))
end

return Casilla
