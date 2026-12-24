-- Repite en Luau las partidas jugadas con el motor original de Godot (referencia.json) y
-- comprueba que cada paso da los mismos eventos y el mismo estado, y que la IA elige lo mismo.
--   cd roblox && lune run pruebas/comparar [parte] [partes]
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local cargar = require("./cargar").nuevo("src/shared")
local Motor = cargar("Motor")
local IA = cargar("IA")

--- Texto canónico: mismo resultado que _canon() en tools/exportar_desde_godot.gd
local function canon(v: any): string
	if type(v) == "table" then
		if next(v) == nil then
			return "[]"
		end
		local r = {}
		if v[1] ~= nil then
			for i, x in v do
				r[i] = canon(x)
			end
			return "[" .. table.concat(r, ",") .. "]"
		end
		local t = {}
		for k, x in v do
			t[tostring(k)] = x
			table.insert(r, tostring(k))
		end
		table.sort(r)
		for i, k in r do
			r[i] = k .. ":" .. canon(t[k])
		end
		return "{" .. table.concat(r, ",") .. "}"
	elseif type(v) == "boolean" then
		return if v then "t" else "f"
	end
	return tostring(v)
end

local function hash(s: string): number
	local h = 5381
	for i = 1, #s do
		h = (h * 33 + string.byte(s, i)) % 4294967296
	end
	return h
end

local parte = tonumber(process.args[1]) or 1
local partes = tonumber(process.args[2]) or 1
local ref = serde.decode("json", fs.readFile("pruebas/referencia.json"))
local pasos, fallos = 0, 0
local peor, total, nIA = 0, 0, 0
for g, p in ref.partidas do
	if (g - 1) % partes ~= parte - 1 then
		continue
	end
	local m = Motor.nuevo(p.equipos, p.semilla)
	m:aplicar({ type = "ready", team = 0 })
	m:aplicar({ type = "ready", team = 1 })
	if not p.ia then
		local i = 0
		for y = 9, 13 do
			for x = 13, 17 do
				local c = (x + 64) * 256 + y + 64
				if i < #m.state.units and m:libre(c) and (x + y) % 2 == 0 then
					m:unidad(i).pos = c
					i += 1
				end
			end
		end
	end
	if hash(canon(m.state)) ~= p.inicio then
		print(`FALLO partida {g}: el mapa o el estado inicial no coincide`)
		fallos += 1
		continue
	end
	for n, q in p.pasos do
		local id = m:idActual()
		local a = { type = q[1], unit = id, ability = if q[2] ~= "" then q[2] else nil, cell = q[3] }
		if p.ia then
			local t0 = os.clock()
			local b = IA.siguiente(m, id)
			local dt = os.clock() - t0
			total += dt
			nIA += 1
			peor = math.max(peor, dt)
			if b.type ~= a.type or b.ability ~= a.ability or (b.cell and b.cell ~= a.cell) then
				print(`FALLO partida {g} paso {n}: la IA elige {b.type} {b.ability} {b.cell}, el original {q[1]} {q[2]} {q[3]}`)
				fallos += 1
				break
			end
		end
		local ok, err, ev = m:aplicar(a)
		pasos += 1
		if not ok or hash(canon(ev) .. canon(m.state)) ~= q[4] then
			print(`FALLO partida {g} paso {n}: {q[1]} {q[2]} da un resultado distinto {err}`)
			print(canon(ev))
			fallos += 1
			break
		end
	end
	if m.state.winner ~= p.ganador or m.state.round ~= p.ronda then
		print(`FALLO partida {g}: ganador o ronda distintos`)
		fallos += 1
	end
end
print(string.format("Parte %d/%d: %d pasos comparados, %d fallos. IA: %.1f ms de media, %.0f ms el peor caso",
	parte, partes, pasos, fallos, total / math.max(1, nIA) * 1000, peor * 1000))
process.exit(if fallos == 0 then 0 else 1)
