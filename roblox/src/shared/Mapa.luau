--!strict
-- Mapa del combate: se genera la mitad superior a partir de la semilla y se completa
-- con simetría central, igual para los dos bandos. Mismo resultado que en Godot.
local Azar = require(script.Parent.Azar)
local Casilla = require(script.Parent.Casilla)
local Datos = require(script.Parent.Datos)

local Mapa = {}

local ANCHO = 31
local ALTO_MITAD = 12
local INICIO = { { 4, 6 }, { 3, 7 }, { 5, 8 }, { 2, 9 }, { 4, 9 }, { 6, 10 } }
local LIBRE = { ["."] = true, A = true, B = true }

local function espejo(mitad: { string }): { string }
	local filas = table.clone(mitad)
	for i = #mitad - 1, 1, -1 do
		local girada = string.reverse(mitad[i])
		table.insert(filas, (string.gsub(girada, "[AB]", { A = "B", B = "A" })))
	end
	return filas
end

--- Todas las casillas libres deben estar conectadas (nadie queda encerrado).
local function conectado(filas: { string }): boolean
	local libres = {}
	local total = 0
	local primera = nil
	for y, fila in filas do
		for x = 1, #fila do
			if LIBRE[string.sub(fila, x, x)] then
				local c = Casilla.de(x - 1, y - 1)
				libres[c] = true
				total += 1
				primera = primera or c
			end
		end
	end
	if primera == nil then
		return false
	end
	local vistas = { [primera] = true }
	local pila = { primera }
	local n = 1
	while #pila > 0 do
		local p = table.remove(pila) :: number
		for _, d in { 256, -256, 1, -1 } do
			local q = p + d
			if libres[q] and not vistas[q] then
				vistas[q] = true
				n += 1
				table.insert(pila, q)
			end
		end
	end
	return n == total
end

local function generarMitad(semilla: number): { string }
	-- (semilla * 2654435761 + 12345) mod 2^32, sin perder precisión
	local st = { Azar.mul32(semilla, 2654435761) }
	st[1] = (st[1] + 12345) % 4294967296
	if st[1] == 0 then
		st[1] = 0x2545F491
	end
	local function siguiente(): number
		st[1] = Azar.siguiente(st[1])
		return st[1]
	end
	local function entre(lo: number, hi: number): number
		return lo + siguiente() % (hi - lo + 1)
	end
	for _ = 1, 20 do
		local g: { { string } } = {}
		for y = 1, ALTO_MITAD do
			g[y] = table.create(ANCHO, ".")
		end
		local reservada = {}
		for _, c in INICIO do
			g[c[2] + 1][c[1] + 1] = "A"
			for dy = -1, 1 do
				for dx = -1, 1 do
					reservada[Casilla.de(c[1] + dx, c[2] + dy)] = true
				end
			end
		end
		local function poner(x: number, y: number, ch: string)
			if x < 0 or y < 0 or x >= ANCHO or y >= ALTO_MITAD or reservada[Casilla.de(x, y)] then
				return
			end
			if g[y + 1][x + 1] == "." then
				g[y + 1][x + 1] = ch
			end
		end
		-- estanques (paseo aleatorio)
		for _ = 1, entre(1, 2) do
			local x = entre(8, ANCHO - 4)
			local y = entre(1, ALTO_MITAD - 2)
			for _ = 1, entre(3, 6) do
				poner(x, y, "w")
				if siguiente() % 2 == 0 then
					x += entre(-1, 1)
				else
					y += entre(-1, 1)
				end
			end
		end
		-- bosquecillos
		for _ = 1, entre(3, 5) do
			local x = entre(1, ANCHO - 2)
			local y = entre(0, ALTO_MITAD - 1)
			for _ = 1, entre(2, 4) do
				poner(x, y, "T")
				x += entre(-1, 1)
				y += entre(-1, 1)
			end
		end
		-- rocas sueltas o en pareja
		for _ = 1, entre(3, 5) do
			local x = entre(2, ANCHO - 3)
			local y = entre(0, ALTO_MITAD - 1)
			poner(x, y, "#")
			if siguiente() % 3 == 0 then
				poner(x + 1, y, "#")
			end
		end
		-- cajas (a veces en grupo) y barriles
		for _ = 1, entre(4, 6) do
			local x = entre(1, ANCHO - 2)
			local y = entre(0, ALTO_MITAD - 1)
			poner(x, y, "c")
			if siguiente() % 3 == 0 then
				poner(x + entre(-1, 1), y + 1, "c")
			end
		end
		for _ = 1, entre(2, 4) do
			local x = entre(1, ANCHO - 2)
			poner(x, entre(0, ALTO_MITAD - 1), "b")
		end
		local filas = {}
		for y = 1, ALTO_MITAD do
			filas[y] = table.concat(g[y])
		end
		if conectado(espejo(filas)) then
			return filas
		end
	end
	return table.clone(Datos.MAPA_FIJO)
end

--- Sin semilla (o negativa): el mapa fijo de siempre.
function Mapa.filas(semilla: number?): { string }
	if semilla and semilla >= 0 then
		return espejo(generarMitad(semilla))
	end
	return espejo(Datos.MAPA_FIJO)
end

return Mapa
