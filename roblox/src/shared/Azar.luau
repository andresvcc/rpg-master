--!strict
-- Azar determinista (xorshift32): la misma secuencia que el juego de Godot.
local Azar = {}

function Azar.siguiente(x: number): number
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	return x
end

--- a * b mod 2^32 sin pasar de los 53 bits exactos de un número.
function Azar.mul32(a: number, b: number): number
	local alto = (a // 65536) % 65536
	local bajo = a % 65536
	return ((alto * b) % 65536 * 65536 + bajo * b) % 4294967296
end

return Azar
