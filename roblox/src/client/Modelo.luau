--!strict
-- Personajes hechos solo con piezas de Roblox (bolas, cilindros y bloques): no hay que subir
-- ninguna malla. Todos comparten el mismo cuerpo base y las mismas articulaciones; el
-- vestuario (Vestuario.luau) decide qué se le pone encima. Miran hacia -Z y miden unos 6 studs.
local RS = game:GetService("ReplicatedStorage")
local Vestuario = require(RS:WaitForChild("Tactica"):WaitForChild("Vestuario"))

local rgb = Color3.fromRGB
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

export type Pieza = { hueso: string, forma: string, tam: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, brillo: boolean? }
export type Modelo = {
	modelo: Model, partes: { BasePart }, piezas: { Pieza },
	poner: (self: Modelo, raiz: CFrame, pose: { [string]: CFrame }?) -> (),
	transparencia: (self: Modelo, t: number) -> (),
}

-- Articulaciones: padre y posición respecto a él (en studs).
local HUESOS: { { any } } = {
	{ "cadera", nil, V(0, 2.3, 0) },
	{ "torso", "cadera", V(0, 0.1, 0) },
	{ "cabeza", "torso", V(0, 1.5, 0) },
	{ "brazoD", "torso", V(0.62, 1.22, 0) },
	{ "manoD", "brazoD", V(0, -0.68, 0) },
	{ "brazoI", "torso", V(-0.62, 1.22, 0) },
	{ "manoI", "brazoI", V(0, -0.68, 0) },
	{ "piernaD", "cadera", V(0.3, 0, 0) },
	{ "pieD", "piernaD", V(0, -1.05, 0) },
	{ "piernaI", "cadera", V(-0.3, 0, 0) },
	{ "pieI", "piernaI", V(0, -1.05, 0) },
}

-- Colores -------------------------------------------------------------------------
local PIEL, HUESO = rgb(250, 212, 184), rgb(238, 230, 205)
local CUERO, METAL, ORO, TINTA = rgb(112, 70, 44), rgb(186, 192, 204), rgb(240, 194, 70), rgb(42, 28, 32)
local ROPA: { [string]: { Color3 } } = { -- colores de fábrica de cada traje: tela y tela secundaria
	armadura = { rgb(60, 84, 160), rgb(80, 80, 100) }, tunica = { rgb(106, 74, 172), rgb(66, 52, 92) },
	jubon = { rgb(58, 126, 74), rgb(80, 60, 42) }, pieles = { rgb(130, 90, 58), rgb(112, 78, 50) },
	huesos_guerrero = { rgb(146, 42, 48), rgb(110, 114, 124) }, huesos_mago = { rgb(140, 36, 66), rgb(88, 34, 52) },
	huesos_picaro = { rgb(112, 92, 74), rgb(84, 60, 44) }, huesos_esbirro = { rgb(196, 110, 52), rgb(112, 70, 44) },
}
local PALETA: { [string]: { Color3 } } = {
	carmesi = { rgb(180, 34, 44), rgb(78, 32, 36) }, azur = { rgb(52, 104, 196), rgb(46, 58, 104) },
	bosque = { rgb(50, 130, 64), rgb(64, 52, 36) }, jade = { rgb(32, 154, 138), rgb(36, 72, 78) },
	noche = { rgb(54, 46, 84), rgb(32, 30, 48) }, violeta = { rgb(116, 64, 180), rgb(58, 42, 78) },
	nieve = { rgb(230, 238, 248), rgb(140, 158, 184) }, oro = { rgb(230, 178, 64), rgb(116, 82, 40) },
	ambar = { rgb(224, 128, 32), rgb(90, 56, 32) }, oliva = { rgb(116, 128, 56), rgb(72, 66, 42) },
	festivo = { rgb(210, 46, 136), rgb(242, 204, 64) }, ceniza = { rgb(66, 66, 70), rgb(40, 40, 44) },
}
local PELO: { [string]: Color3 } = {
	rubio = rgb(250, 206, 108), negro = rgb(46, 40, 60), melena = rgb(232, 92, 40), barba = rgb(158, 152, 148),
	cresta = rgb(216, 64, 52), coleta = rgb(116, 68, 38), mono = rgb(56, 44, 62), trenzas = rgb(244, 218, 154),
}
local IRIS: { [string]: { Color3 } } = {
	azul = { rgb(84, 178, 240), rgb(28, 76, 152) }, verde = { rgb(102, 204, 102), rgb(30, 102, 40) },
	ambar = { rgb(242, 174, 64), rgb(140, 76, 20) }, violeta = { rgb(178, 116, 242), rgb(90, 38, 152) },
	rubi = { rgb(242, 78, 90), rgb(128, 20, 30) },
}

-- Constructor de la lista de piezas ---------------------------------------------------
local RADIO = 0.92 -- radio de la cabeza
local CENTRO = V(0, 0.88, 0) -- su centro, respecto al cuello

local function construir(clase: string, a: { [string]: string }): { Pieza }
	local piezas: { Pieza } = {}
	local function pon(hueso: string, forma: string, tam: Vector3, cf: CFrame | Vector3, color: Color3, material: Enum.Material?, brillo: boolean?)
		local c = if typeof(cf) == "Vector3" then CF(cf) else cf :: CFrame
		table.insert(piezas, { hueso = hueso, forma = forma, tam = tam, cf = c, color = color, material = material, brillo = brillo })
	end
	--- Disco o tubo vertical (los cilindros de Roblox van tumbados en X).
	local function disco(hueso: string, diam: number, alto: number, cf: CFrame | Vector3, color: Color3, material: Enum.Material?)
		local c = if typeof(cf) == "Vector3" then CF(cf) else cf :: CFrame
		pon(hueso, "cilindro", V(alto, diam, diam), c * ANG(0, 0, rad(90)), color, material)
	end
	--- Cono o campana: discos apilados de un diámetro a otro.
	local function campana(hueso: string, abajo: number, arriba: number, y0: number, y1: number, n: number, color: Color3, inclina: number?)
		local paso = (y1 - y0) / n
		for i = 0, n - 1 do
			local f = (i + 0.5) / n
			local d = abajo + (arriba - abajo) * f
			local z = (inclina or 0) * f * f
			disco(hueso, d, paso * 1.12, V(0, y0 + paso * (i + 0.5), z), color)
		end
	end
	--- Punto de la superficie de la cabeza: guiñada y cabeceo en grados, y cuánto sobresale.
	local function cara(guinada: number, cabeceo: number, fuera: number): CFrame
		return CF(CENTRO) * ANG(0, rad(-guinada), 0) * ANG(rad(cabeceo), 0, 0) * CF(0, 0, -(RADIO + fuera))
	end
	local function lados(f: (s: number, l: string) -> ())
		f(1, "D")
		f(-1, "I")
	end

	local calavera = a.raza == "esqueleto"
	local mujer = a.genero == "femenino"
	local piel = if calavera then HUESO else PIEL
	local ropa = PALETA[a.colores] or ROPA[a.torso]
	local tela, tela2 = ropa[1], ropa[2]
	local metal = if a.colores == "oro" then ORO else METAL
	local LISO, MET = Enum.Material.SmoothPlastic, Enum.Material.Metal
	local ancho = if mujer then 0.92 else 1

	-- cuerpo base
	pon("cadera", "bola", V(0.98, 0.72, 0.74), V(0, 0.02, 0), piel)
	pon("torso", "bola", V(1.12 * ancho, 1.1, 0.78), V(0, 0.86, 0), piel)
	pon("torso", "bola", V(0.92 * ancho, 1, 0.68), V(0, 0.42, 0), piel)
	disco("torso", 0.36, 0.4, V(0, 1.45, 0), piel)
	pon("cabeza", "bola", V(RADIO * 2, RADIO * 1.96, RADIO * 1.94), CENTRO, piel)
	lados(function(s, l)
		pon("brazo" .. l, "bola", V(0.4, 0.86, 0.4), V(s * 0.04, -0.34, 0), piel)
		pon("mano" .. l, "bola", V(0.34, 0.72, 0.34), V(s * 0.04, -0.26, 0), piel)
		pon("mano" .. l, "bola", V(0.44, 0.44, 0.44), V(s * 0.04, -0.62, 0), piel)
		pon("pierna" .. l, "bola", V(0.5, 1.26, 0.52), V(0, -0.5, 0), piel)
		pon("pie" .. l, "bola", V(0.42, 1.16, 0.44), V(0, -0.52, 0), piel)
		pon("pie" .. l, "bola", V(0.44, 0.34, 0.72), V(0, -1.08, -0.12), piel)
		if not calavera then
			pon("cabeza", "bola", V(0.2, 0.36, 0.28), CENTRO + V(s * 0.92, -0.12, 0.06), piel)
		end
	end)

	-- cara
	if calavera then
		lados(function(s)
			pon("cabeza", "bola", V(0.56, 0.66, 0.16), cara(s * 25, -4, -0.05), TINTA)
			pon("cabeza", "bola", V(0.2, 0.22, 0.12), cara(s * 24, -4, 0.02), IRIS[a.ojos][1]:Lerp(rgb(255, 230, 90), 0.5), Enum.Material.Neon, true)
		end)
		pon("cabeza", "bola", V(0.14, 0.2, 0.1), cara(0, -20, -0.01), TINTA)
		pon("cabeza", "bola", V(0.78, 0.26, 0.14), cara(0, -39, -0.05), TINTA)
		for i = -2, 2 do
			pon("cabeza", "caja", V(0.1, 0.16, 0.08), cara(i * 8.5, -39, 0.01), rgb(250, 246, 232))
		end
	else
		local iris = IRIS[a.ojos]
		lados(function(s)
			pon("cabeza", "bola", V(0.44, 0.56, 0.12), cara(s * 25, -7, -0.03), rgb(255, 255, 255))
			pon("cabeza", "bola", V(0.34, 0.48, 0.1), cara(s * 24, -8, 0), iris[2])
			pon("cabeza", "bola", V(0.28, 0.28, 0.08), cara(s * 24, -13, 0.025), iris[1])
			pon("cabeza", "bola", V(0.15, 0.24, 0.08), cara(s * 24, -7, 0.032), TINTA)
			pon("cabeza", "bola", V(0.12, 0.13, 0.06), cara(s * 24 + 4, -1, 0.055), rgb(255, 255, 255))
			pon("cabeza", "bola", V(0.5, 0.11, 0.12), cara(s * 26, 10.5, 0.01) * ANG(0, 0, rad(-s * 3)), TINTA)
			if mujer then
				pon("cabeza", "bola", V(0.2, 0.08, 0.1), cara(s * 41, 6, 0.02) * ANG(0, 0, rad(-s * 24)), TINTA)
			end
			pon("cabeza", "bola", V(0.32, 0.055, 0.08), cara(s * 25, 24, -0.01) * ANG(0, 0, rad(-s * 3)), if PELO[a.pelo] then PELO[a.pelo]:Lerp(TINTA, 0.3) else TINTA)
			pon("cabeza", "bola", V(0.26, 0.12, 0.06), cara(s * 37, -29, -0.012), rgb(248, 166, 158))
		end)
		pon("cabeza", "bola", V(0.2, 0.06, 0.06), cara(0, -33, -0.01), rgb(168, 76, 74))
	end

	-- casquete alrededor de la cabeza que deja la cara libre (pelo, yelmo, capucha...)
	local function casquete(color: Color3, extra: number, material: Enum.Material?)
		local d = (RADIO + extra) * 2
		pon("cabeza", "bola", V(d * 1.02, d * 0.98, d * 0.92), CENTRO + V(0, 0.14, 0.24), color, material)
		pon("cabeza", "bola", V(d * 0.98, d * 0.66, d * 0.94), CENTRO + V(0, 0.5, 0.02), color, material)
	end

	-- pelo
	local tapaPelo = a.tocado == "yelmo" or a.tocado == "yelmo_cuernos" or a.tocado == "capucha" or a.tocado == "gorro_oso"
	local pelo = PELO[a.pelo]
	if pelo and not calavera then
		if a.pelo == "barba" then
			pon("cabeza", "bola", V(1.2, 0.66, 0.5), CENTRO + V(0, -0.72, -0.5), pelo)
		end
		if not tapaPelo then
			casquete(pelo, 0.1)
			for i = -2, 2 do -- flequillo en mechones
				pon("cabeza", "bola", V(0.46, 0.66, 0.2), cara(i * 21, 34 - math.abs(i) * 4, 0.03) * ANG(0, 0, rad(i * 9 + 8)), pelo)
			end
			lados(function(s)
				local largo = if a.pelo == "melena" or a.pelo == "trenzas" then 1.35 else 0.85
				pon("cabeza", "bola", V(0.26, largo, 0.44), CENTRO + V(s * 0.93, -0.12 - (largo - 0.85) * 0.4, -0.18), pelo)
			end)
			if a.pelo == "melena" then
				pon("cabeza", "bola", V(1.7, 1.9, 0.8), CENTRO + V(0, -0.5, 0.62), pelo)
			elseif a.pelo == "trenzas" then
				lados(function(s)
					for i = 0, 3 do
						pon("cabeza", "bola", V(0.36, 0.42, 0.36), CENTRO + V(s * 0.95, -0.7 - i * 0.32, 0.1), pelo)
					end
					pon("cabeza", "bola", V(0.24, 0.16, 0.24), CENTRO + V(s * 0.95, -1.84, 0.1), rgb(210, 70, 80))
				end)
			elseif a.pelo == "coleta" then
				pon("cabeza", "bola", V(0.3, 0.3, 0.3), CENTRO + V(0, 0.42, 1.12), CUERO)
				pon("cabeza", "bola", V(0.56, 1.7, 0.5), CF(CENTRO + V(0, -0.3, 1.34)) * ANG(rad(-12), 0, 0), pelo)
			elseif a.pelo == "mono" then
				pon("cabeza", "bola", V(0.86, 0.8, 0.8), CENTRO + V(0, 1.02, 0.5), pelo)
			end
		end
		if (a.pelo == "cresta" or a.pelo == "barba") and not tapaPelo then
			for i = 0, 4 do
				pon("cabeza", "bola", V(0.26, 0.8, 0.44), CF(CENTRO) * ANG(rad(-48 + i * 32), 0, 0) * CF(0, 1.12, 0), pelo)
			end
		end
	end

	-- torso
	local function hombreras(color: Color3)
		lados(function(s, l)
			pon("brazo" .. l, "bola", V(0.66, 0.52, 0.66), V(s * 0.06, -0.02, 0), color, MET)
		end)
	end
	local function cinturon(color: Color3)
		disco("torso", 1.0 * ancho, 0.17, V(0, 0.2, 0), color)
		pon("torso", "caja", V(0.24, 0.24, 0.1), V(0, 0.2, -0.5 * ancho), ORO, MET)
	end
	local function camisa(color: Color3)
		pon("torso", "bola", V(1.22 * ancho, 1.2, 0.88), V(0, 0.86, 0), color)
		pon("torso", "bola", V(1.02 * ancho, 1.12, 0.8), V(0, 0.42, 0), color)
		disco("torso", 0.52, 0.16, V(0, 1.42, 0), color:Lerp(TINTA, 0.2))
	end
	local function faldaCorta(color: Color3)
		campana("cadera", 1.52 * ancho, 0.98 * ancho, -0.62, 0.3, 8, color)
	end
	local function costillas()
		for i = 0, 2 do
			pon("torso", "bola", V(0.72 - i * 0.08, 0.09, 0.1), V(0, 1.06 - i * 0.24, -0.38 + i * 0.015), TINTA)
		end
		pon("torso", "bola", V(0.12, 0.66, 0.1), V(0, 0.84, -0.385), HUESO)
	end
	local torso = a.torso
	if torso == "armadura" then
		camisa(tela)
		pon("torso", "bola", V(1.3 * ancho, 1.12, 0.98), V(0, 0.92, 0), metal, MET)
		pon("torso", "bola", V(0.26, 0.34, 0.1), V(0, 1, -0.47), tela)
		faldaCorta(tela)
		cinturon(CUERO)
		hombreras(metal)
	elseif torso == "tunica" then
		camisa(tela)
		campana("cadera", 2.0 * ancho, 0.98 * ancho, -1.92, 0.3, 15, tela)
		disco("cadera", 2.04 * ancho, 0.14, V(0, -1.86, 0), tela2)
		cinturon(tela2)
	elseif torso == "jubon" then
		camisa(tela)
		faldaCorta(tela)
		cinturon(CUERO)
	elseif torso == "pieles" then
		lados(function(s)
			pon("torso", "bola", V(0.52, 1.24, 0.9), V(s * 0.36, 0.8, 0), tela)
		end)
		pon("torso", "bola", V(1.1, 1.2, 0.5), V(0, 0.8, 0.22), tela)
		pon("torso", "bola", V(1.24, 0.42, 0.9), V(0, 1.32, 0.12), tela2:Lerp(rgb(230, 210, 180), 0.35))
		faldaCorta(tela2)
		cinturon(CUERO)
	elseif torso == "huesos_guerrero" then
		camisa(tela)
		pon("torso", "bola", V(1.3, 1.12, 0.98), V(0, 0.92, 0), tela2, MET)
		faldaCorta(tela)
		cinturon(CUERO)
		hombreras(tela2)
	elseif torso == "huesos_mago" then
		costillas()
		campana("cadera", 1.94, 0.98, -1.86, 0.3, 15, tela)
		pon("torso", "bola", V(1.2, 0.4, 0.92), V(0, 1.36, 0), tela)
		cinturon(tela2)
	elseif torso == "huesos_picaro" then
		costillas()
		lados(function(s)
			pon("torso", "bola", V(0.5, 1.2, 0.88), V(s * 0.38, 0.82, 0), tela)
		end)
		pon("torso", "bola", V(1.06, 1.16, 0.5), V(0, 0.82, 0.2), tela)
		faldaCorta(tela2)
		cinturon(CUERO)
	else -- huesos_esbirro
		costillas()
		faldaCorta(tela)
		cinturon(CUERO)
	end

	-- brazos y piernas
	lados(function(s, l)
		local b, m = "brazo" .. l, "mano" .. l
		local x = s * 0.04
		if a.brazos == "armadura" or a.brazos == "huesos_guerrero" then
			if a.brazos == "armadura" then
				pon(b, "bola", V(0.48, 0.9, 0.48), V(x, -0.34, 0), tela)
			end
			pon(m, "bola", V(0.48, 0.58, 0.48), V(x, -0.2, 0), if a.brazos == "armadura" then metal else tela2, MET)
			if a.brazos == "armadura" then
				pon(m, "bola", V(0.5, 0.5, 0.5), V(x, -0.62, 0), metal, MET)
			end
		elseif a.brazos == "tunica" then
			pon(b, "bola", V(0.52, 0.94, 0.52), V(x, -0.34, 0), tela)
			campana(m, 0.66, 0.46, -0.46, 0.08, 3, tela)
		elseif a.brazos == "jubon" then
			pon(b, "bola", V(0.48, 0.9, 0.48), V(x, -0.34, 0), tela)
			pon(m, "bola", V(0.42, 0.66, 0.42), V(x, -0.22, 0), CUERO)
		elseif a.brazos == "pieles" then
			pon(m, "bola", V(0.44, 0.46, 0.44), V(x, -0.26, 0), CUERO)
		end
		local p, q = "pierna" .. l, "pie" .. l
		if a.piernas == "armadura" or a.piernas == "huesos_guerrero" then
			local c = if a.piernas == "armadura" then metal else tela2
			if a.piernas == "armadura" then
				pon(p, "bola", V(0.56, 1.3, 0.58), V(0, -0.5, 0), ROPA.armadura[2])
			end
			pon(q, "bola", V(0.54, 1.16, 0.56), V(0, -0.46, 0), c, MET)
			pon(q, "bola", V(0.54, 0.4, 0.84), V(0, -1.04, -0.13), c, MET)
			pon(q, "bola", V(0.46, 0.4, 0.3), V(0, 0.04, -0.2), c, MET)
		elseif a.piernas ~= "huesos_mago" then
			local bota = if a.piernas == "pieles" then CUERO:Lerp(rgb(190, 150, 110), 0.3) else CUERO
			pon(p, "bola", V(0.57, 1.5, 0.59), V(0, -0.6, 0), if a.piernas == "pieles" then CUERO else tela2)
			disco(q, 0.54, 0.76, V(0, -0.58, 0), bota)
			disco(q, 0.6, 0.14, V(0, -0.2, 0), bota:Lerp(rgb(255, 255, 255), 0.18))
			pon(q, "bola", V(0.52, 0.4, 0.84), V(0, -1.04, -0.13), bota)
		end
	end)

	-- tocados
	local toc = a.tocado
	local function sombrero(color: Color3, cinta: Color3)
		local cf = CF(CENTRO + V(0, 0.52, 0.06)) * ANG(rad(6), 0, 0)
		disco("cabeza", 3.1, 0.1, cf, color)
		disco("cabeza", 1.86, 0.24, cf * CF(0, 0.16, 0), cinta)
		local n = 15
		for i = 0, n - 1 do
			local f = i / (n - 1)
			disco("cabeza", 1.8 - 1.66 * f, 0.16, cf * CF(0.32 * f * f, 0.34 + i * 0.12, 0.5 * f * f) * ANG(rad(10 * f), 0, rad(-12 * f)), color)
		end
	end
	local function punta(cf: CFrame, largo: number, grueso: number, color: Color3)
		pon("cabeza", "bola", V(grueso, largo, grueso), cf * CF(0, largo * 0.4, 0), color)
	end
	local function banda(diam: number, alto: number, y: number, color: Color3, material: Enum.Material?)
		disco("cabeza", diam, alto, CENTRO + V(0, y, 0), color, material)
	end
	if toc == "yelmo" or toc == "yelmo_cuernos" then
		local c = if toc == "yelmo" then metal else tela2
		casquete(c, 0.14, MET)
		lados(function(s)
			pon("cabeza", "bola", V(0.26, 1.24, 0.8), CENTRO + V(s * 0.95, -0.2, -0.12), c, MET)
		end)
		if toc == "yelmo" then
			for i = 0, 4 do
				pon("cabeza", "bola", V(0.24, 0.42, 0.5), CF(CENTRO + V(0, 0.16, 0.12)) * ANG(rad(-20 + i * 26), 0, 0) * CF(0, 1.12, 0), ORO)
			end
		else
			lados(function(s)
				local cf = CF(CENTRO + V(s * 0.82, 0.74, 0)) * ANG(0, 0, rad(-s * 58))
				punta(cf, 0.62, 0.4, HUESO)
				punta(cf * CF(0, 0.42, 0) * ANG(0, 0, rad(s * 42)), 0.7, 0.28, HUESO)
			end)
		end
	elseif toc == "capucha" then
		local c = if torso == "jubon" or torso == "tunica" then tela else tela2
		c = c:Lerp(TINTA, 0.25)
		casquete(c, 0.16)
		lados(function(s)
			pon("cabeza", "bola", V(0.34, 1.6, 0.9), CENTRO + V(s * 0.9, -0.28, -0.08), c)
		end)
		pon("cabeza", "bola", V(0.5, 0.6, 0.7), CF(CENTRO + V(0, 0.9, 0.86)) * ANG(rad(50), 0, 0), c)
		pon("torso", "bola", V(1.34, 0.5, 1.04), V(0, 1.36, 0), c)
	elseif toc == "gorro_oso" then
		local c = rgb(116, 82, 56)
		casquete(c, 0.18)
		lados(function(s)
			pon("cabeza", "bola", V(0.56, 0.56, 0.3), CENTRO + V(s * 0.66, 1.06, 0.02), c)
			pon("cabeza", "bola", V(0.34, 0.34, 0.14), CENTRO + V(s * 0.66, 1.06, -0.13), rgb(196, 150, 116))
			pon("cabeza", "bola", V(0.13, 0.13, 0.1), CENTRO + V(s * 0.32, 0.98, -0.66), TINTA)
			pon("cabeza", "bola", V(0.34, 1.3, 0.72), CENTRO + V(s * 0.93, -0.18, -0.02), c)
		end)
		pon("cabeza", "bola", V(0.56, 0.36, 0.4), CENTRO + V(0, 0.8, -0.82), rgb(176, 132, 98))
		pon("cabeza", "bola", V(0.2, 0.14, 0.14), CENTRO + V(0, 0.9, -1), TINTA)
	elseif toc == "sombrero_mago" then
		sombrero(tela, ORO)
	elseif toc == "sombrero_brujo" then
		sombrero(tela:Lerp(TINTA, 0.15), rgb(222, 128, 60))
	elseif toc == "corona" or toc == "corona_hielo" then
		local c = if toc == "corona" then ORO else rgb(176, 230, 255)
		local mat = if toc == "corona" then MET else Enum.Material.Glass
		for i = 0, 9 do
			local cf = CF(CENTRO + V(0, 0.72, 0)) * ANG(0, rad(36 * i), 0) * CF(0, 0, -0.74) * ANG(rad(-6), 0, 0)
			pon("cabeza", "caja", V(0.5, 0.26, 0.1), cf, c, mat)
			if i % 2 == 0 then
				pon("cabeza", "bola", V(0.2, if toc == "corona" then 0.5 else 0.9, 0.14), cf * CF(0, 0.26, 0), c, mat)
			end
		end
	elseif toc == "astas" then
		lados(function(s)
			local cf = CF(CENTRO + V(s * 0.5, 0.72, 0)) * ANG(0, 0, rad(-s * 28))
			punta(cf, 1.1, 0.18, CUERO)
			punta(cf * CF(0, 0.4, 0) * ANG(0, 0, rad(-s * 50)), 0.6, 0.14, CUERO)
			punta(cf * CF(0, 0.66, 0) * ANG(0, 0, rad(s * 40)), 0.55, 0.13, CUERO)
			for i = 0, 2 do
				pon("cabeza", "bola", V(0.34, 0.14, 0.24), CF(CENTRO + V(s * (0.35 + i * 0.22), 0.82 - i * 0.14, -0.3)) * ANG(0, 0, rad(-s * 30)), rgb(86, 160, 72))
			end
		end)
	elseif toc == "cuernos" then
		lados(function(s)
			local cf = CF(CENTRO + V(s * 0.52, 0.74, -0.2)) * ANG(rad(-12), 0, rad(-s * 26))
			punta(cf, 0.7, 0.36, rgb(96, 34, 30))
			punta(cf * CF(0, 0.46, 0) * ANG(0, 0, rad(s * 34)), 0.7, 0.22, rgb(232, 96, 40))
		end)
	elseif toc == "paja" or toc == "tricornio" then
		local c = if toc == "paja" then rgb(232, 200, 116) else tela2
		local cf = CF(CENTRO + V(0, 0.5, 0.04))
		disco("cabeza", if toc == "paja" then 3.1 else 2.5, 0.1, cf, c)
		pon("cabeza", "bola", V(1.9, 1.5, 1.86), cf * CF(0, 0.1, 0), c)
		disco("cabeza", 1.92, 0.2, cf * CF(0, 0.14, 0), if toc == "paja" then rgb(200, 60, 56) else ORO)
		if toc == "tricornio" then
			for i = 0, 2 do
				pon("cabeza", "caja", V(2.05, 0.56, 0.1), cf * ANG(0, rad(60 + 120 * i), 0) * CF(0, 0.26, -0.74) * ANG(rad(-16), 0, 0), c)
			end
		end
	elseif toc == "boina" then
		pon("cabeza", "bola", V(2.2, 0.72, 2.1), CF(CENTRO + V(0.16, 0.76, 0.1)) * ANG(0, 0, rad(-12)), tela)
		pon("cabeza", "bola", V(0.18, 0.3, 0.18), CENTRO + V(0.24, 1.18, 0.1), tela)
	elseif toc == "gorro_arquero" then
		pon("cabeza", "bola", V(1.86, 0.9, 2.3), CF(CENTRO + V(0, 0.74, 0)) * ANG(rad(-8), 0, 0), tela)
		disco("cabeza", 1.96, 0.16, CENTRO + V(0, 0.6, 0), tela:Lerp(TINTA, 0.25))
		pon("cabeza", "bola", V(0.1, 1.2, 0.34), CF(CENTRO + V(0.8, 1.05, 0.4)) * ANG(rad(38), 0, rad(-14)), rgb(224, 66, 60))
	elseif toc == "gafas" then
		banda(1.94, 0.2, 0.42, CUERO)
		lados(function(s)
			pon("cabeza", "bola", V(0.56, 0.5, 0.24), cara(s * 22, 27, 0.05), ORO, MET)
			pon("cabeza", "bola", V(0.42, 0.36, 0.24), cara(s * 22, 27, 0.08), rgb(150, 220, 250))
		end)
	elseif toc == "cinta" then
		banda(1.92, 0.24, 0.4, rgb(204, 54, 54))
		pon("cabeza", "bola", V(0.16, 0.9, 0.3), CF(CENTRO + V(0.12, 0.05, 1.06)) * ANG(rad(-18), 0, rad(14)), rgb(204, 54, 54))
	end

	-- armas: se agarran por el centro de la mano, con la punta hacia delante y arriba
	local function agarre(l: string): (string, CFrame)
		local s = if l == "D" then 1 else -1
		return "mano" .. l, CF(s * 0.04, -0.62, 0) * ANG(rad(-62), 0, 0)
	end
	local madera, acero, oxido = rgb(120, 78, 48), rgb(206, 212, 222), rgb(150, 138, 126)
	local function filo(l: string, largo: number, grosor: number, color: Color3, guarda: Color3)
		local h, g = agarre(l)
		disco(h, 0.14, 0.6, g, madera)
		pon(h, "caja", V(0.16, 0.12, 0.62 * grosor + 0.2), g * CF(0, 0.32, 0), guarda, MET)
		pon(h, "caja", V(0.09, largo, 0.3 * grosor), g * CF(0, 0.36 + largo / 2, 0), color, MET)
		pon(h, "bola", V(0.09, 0.5 * grosor + 0.2, 0.3 * grosor), g * CF(0, 0.36 + largo, 0), color, MET)
	end
	local function vara(largo: number, color: Color3): (string, CFrame)
		local h, g = agarre("D")
		disco(h, 0.15, largo, g * CF(0, largo * 0.12, 0), color)
		return h, g * CF(0, largo * 0.62, 0)
	end
	local function hojaHacha(h: string, g: CFrame, tam: number, color: Color3, doble: boolean)
		for _, s in if doble then { -1, 1 } else { -1 } do
			pon(h, "caja", V(0.12, 0.42 * tam, 0.5 * tam), g * CF(0, 0, s * 0.3 * tam), color, MET)
			pon(h, "bola", V(0.12, 1.1 * tam, 0.5 * tam), g * CF(0, 0, s * 0.56 * tam), color, MET)
		end
	end
	local function ballesta(cuerpo: Color3, arco: Color3)
		local g = CF(0.04, -0.62, 0) * ANG(rad(-90), 0, 0)
		pon("manoD", "caja", V(0.2, 1.5, 0.24), g * CF(0, 0.42, 0), cuerpo)
		for _, s in { -1, 1 } do
			pon("manoD", "bola", V(0.95, 0.16, 0.16), g * CF(s * 0.42, 0.98, 0) * ANG(0, 0, rad(-s * 24)), arco, MET)
		end
		pon("manoD", "bola", V(0.08, 1, 0.08), g * CF(0, 0.8, 0.16), acero, MET)
	end
	local arma = a.arma
	if arma == "espada" then
		filo("D", 1.5, 1, acero, ORO)
	elseif arma == "mandoble" then
		filo("D", 2.3, 1.45, acero, ORO)
	elseif arma == "cuchillo" then
		filo("D", 0.7, 0.8, acero, CUERO)
	elseif arma == "hoja_hueso" then
		filo("D", 1.3, 1.2, oxido, CUERO)
	elseif arma == "hacha" or arma == "gran_hacha" then
		local grande = arma == "gran_hacha"
		local h, g = vara(if grande then 2.4 else 1.5, madera)
		hojaHacha(h, g * CF(0, -0.24, 0), if grande then 1.15 else 0.8, acero, grande)
	elseif arma == "varita" then
		local h, g = vara(1.1, madera)
		pon(h, "bola", V(0.32, 0.32, 0.32), g, rgb(140, 240, 130), Enum.Material.Neon, true)
	elseif arma == "baston" then
		local h, g = vara(2.6, madera)
		pon(h, "bola", V(0.56, 0.72, 0.56), g, rgb(140, 214, 255), Enum.Material.Neon, true)
		disco(h, 0.5, 0.12, g * CF(0, -0.36, 0), ORO, MET)
	elseif arma == "baston_hueso" then
		local h, g = vara(2.5, HUESO)
		pon(h, "bola", V(0.62, 0.62, 0.66), g, HUESO)
		pon(h, "bola", V(0.4, 0.4, 0.4), g * CF(0, 0.42, 0), rgb(255, 120, 40), Enum.Material.Neon, true)
	elseif arma == "ballesta" then
		ballesta(madera, acero)
	elseif arma == "ballesta_hueso" then
		ballesta(rgb(74, 58, 54), oxido)
	elseif arma == "bomba" then
		pon("manoD", "bola", V(0.72, 0.72, 0.72), V(0.04, -0.72, -0.3), rgb(48, 46, 56))
		pon("manoD", "bola", V(0.18, 0.18, 0.18), V(0.04, -0.34, -0.46), rgb(255, 170, 60), Enum.Material.Neon, true)
	end
	local mano = a.mano_izq
	local escudo = CF(-0.32, -0.42, 0) * ANG(0, rad(90), 0) -- por fuera del antebrazo
	if mano == "escudo_torre" then
		pon("manoI", "caja", V(1.24, 1.7, 0.14), escudo, METAL, MET)
		pon("manoI", "caja", V(0.96, 1.42, 0.18), escudo, tela)
		pon("manoI", "bola", V(0.36, 0.36, 0.3), escudo, ORO, MET)
	elseif mano == "escudo_redondo" or mano == "escudo_hueso" then
		local viejo = mano == "escudo_hueso"
		local cf = CF(-0.34, -0.42, 0)
		pon("manoI", "cilindro", V(0.14, 1.5, 1.5), cf, if viejo then oxido else METAL, MET)
		pon("manoI", "cilindro", V(0.2, 1.2, 1.2), cf, if viejo then rgb(170, 84, 58) else tela)
		pon("manoI", "bola", V(0.34, 0.42, 0.42), cf, if viejo then oxido else ORO, MET)
	elseif mano == "espada_izq" then
		filo("I", 1.5, 1, acero, ORO)
	elseif mano == "cuchillo_izq" then
		filo("I", 0.7, 0.8, acero, CUERO)
	elseif mano == "libro" then
		pon("manoI", "caja", V(0.24, 0.86, 0.66), V(-0.12, -0.72, -0.2), rgb(132, 58, 60))
		pon("manoI", "caja", V(0.16, 0.8, 0.7), V(-0.12, -0.72, -0.22), rgb(246, 238, 214))
	elseif mano == "libro_abierto" then
		for _, s in { -1, 1 } do
			local cf = CF(-0.04 + s * 0.27, -0.72, -0.42) * ANG(rad(-60), 0, rad(-s * 14))
			pon("manoI", "caja", V(0.56, 0.78, 0.08), cf, rgb(132, 80, 48))
			pon("manoI", "caja", V(0.5, 0.7, 0.1), cf * CF(0, 0, 0.03), rgb(250, 244, 226))
		end
	end
	for _, p in piezas do
		p.material = p.material or LISO
	end
	return piezas
end

-- Montaje --------------------------------------------------------------------------
local Modelo = {}
Modelo.__index = Modelo

--- Escala propia de cada personaje para que tenga otra silueta.
local ESCALA = { roca = 1.05, furia = 1.08, aurora = 1.02, bruma = 0.96, jilguero = 0.96, brisa = 0.98, hueso = 0.94 }

local PIERNAS = { piernaD = true, piernaI = true, pieD = true, pieI = true }

function Modelo.nuevo(clase: string, aspecto: any, padre: Instance?): Modelo
	local a = Vestuario.valido(clase, aspecto)
	local k = (ESCALA[clase] or 1) * (if a.genero == "femenino" then 0.97 else 1)
	local piezas = construir(clase, a)
	local modelo = Instance.new("Model")
	modelo.Name = clase
	local partes = {}
	for i, p in piezas do
		local parte = Instance.new("Part")
		parte.Name = p.hueso
		parte.Anchored = true
		parte.CanCollide = false
		parte.CanQuery = false
		parte.CanTouch = false
		parte.TopSurface = Enum.SurfaceType.Smooth
		parte.BottomSurface = Enum.SurfaceType.Smooth
		parte.Material = p.material :: Enum.Material
		parte.Color = p.color
		parte.Size = p.tam * k
		if p.forma == "cilindro" then
			parte.Shape = Enum.PartType.Cylinder
		elseif p.forma == "bola" then
			-- elipsoide: una malla de esfera se estira con el tamaño de la pieza
			local malla = Instance.new("SpecialMesh")
			malla.MeshType = Enum.MeshType.Sphere
			malla.Parent = parte
		end
		p.cf = CF(p.cf.Position * k) * p.cf.Rotation
		parte.Parent = modelo
		partes[i] = parte
	end
	local self: any = setmetatable({
		modelo = modelo, partes = partes, piezas = piezas, k = k, cfs = table.create(#partes, CFrame.identity),
		falda = a.torso == "tunica" or a.torso == "huesos_mago",
	}, Modelo)
	self:poner(CFrame.identity, nil)
	modelo.Parent = padre
	return self
end

--- Coloca todo el cuerpo: 'raiz' es el punto del suelo y 'pose' gira cada articulación.
function Modelo.poner(self: any, raiz: CFrame, pose: { [string]: CFrame }?)
	local mundo: { [string]: CFrame } = {}
	local p: { [string]: CFrame } = pose or {}
	for _, h in HUESOS do
		local base = if h[2] then mundo[h[2]] else raiz
		local cf = base * CF(h[3] * self.k)
		local giro = p[h[1]]
		if giro and self.falda and PIERNAS[h[1]] then
			giro = CFrame.identity:Lerp(giro, 0.3) -- con falda larga, pasos cortos: que no asome la pierna
		end
		mundo[h[1]] = if giro then cf * giro else cf
	end
	for i, pieza in self.piezas do
		self.cfs[i] = mundo[pieza.hueso] * pieza.cf
	end
	if self.modelo:IsDescendantOf(workspace) then
		workspace:BulkMoveTo(self.partes, self.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	else
		for i, parte in self.partes do
			parte.CFrame = self.cfs[i]
		end
	end
end

function Modelo.transparencia(self: any, t: number)
	for _, parte in self.partes do
		parte.Transparency = t
	end
end

-- Poses --------------------------------------------------------------------------------
-- Cada animación devuelve los giros de las articulaciones en el instante t (segundos).
export type Pose = { [string]: CFrame }

local function brazos(d: number, i: number, abre: number?): Pose
	local o = rad(abre or 9)
	return {
		brazoD = ANG(d, 0, o), brazoI = ANG(i, 0, -o),
		manoD = ANG(rad(24), 0, 0), manoI = ANG(rad(24), 0, 0),
	}
end

--- 0 → 1 → 0 entre 0 y dur, con subida rápida en 'pico'.
local function golpe(t: number, dur: number, pico: number): number
	local x = math.clamp(t / dur, 0, 1)
	if x < pico then
		return math.sin(x / pico * math.pi / 2)
	end
	return math.cos((x - pico) / (1 - pico) * math.pi / 2)
end

Modelo.DURACION = { melee = 0.55, cast = 0.7, shoot = 0.6, buff = 0.8, hit = 0.35 } :: { [string]: number }

function Modelo.pose(anim: string, t: number): Pose
	if anim == "andar" then
		local s = math.sin(t * 13)
		local p = brazos(-s * 0.6, s * 0.6)
		p.cadera = CF(0, math.abs(math.cos(t * 13)) * 0.14, 0)
		p.torso = ANG(rad(-7), 0, 0)
		p.piernaD, p.piernaI = ANG(s * 0.72, 0, 0), ANG(-s * 0.72, 0, 0)
		p.pieD, p.pieI = ANG(-math.max(0, -s) * 0.8, 0, 0), ANG(-math.max(0, s) * 0.8, 0, 0)
		return p
	elseif anim == "melee" then
		local x = t / Modelo.DURACION.melee
		local g = if x < 0.3 then x / 0.3 * 2.5 else 2.5 - math.min(1, (x - 0.3) / 0.2) * 2.4
		local p = brazos(g, -0.3)
		p.torso = ANG(rad(if x < 0.3 then 6 else -12 * golpe(t - 0.16, 0.39, 0.3)), rad(if x < 0.3 then -22 else 18), 0)
		p.piernaD, p.piernaI = ANG(-0.2, 0, 0), ANG(0.35, 0, 0)
		return p
	elseif anim == "cast" or anim == "shoot" then
		local g = golpe(t, Modelo.DURACION[anim], 0.35)
		local p = brazos(1.35 * g, 1.15 * g, 9 - 7 * g)
		p.manoD, p.manoI = ANG(rad(24 - 14 * g), 0, 0), ANG(rad(24 - 8 * g), 0, 0)
		p.torso = ANG(rad(if anim == "shoot" then 6 * g else -8 * g), 0, 0)
		return p
	elseif anim == "buff" then
		local g = golpe(t, Modelo.DURACION.buff, 0.35)
		local p = brazos(2.7 * g, 2.7 * g, 9 + 14 * g)
		p.cadera = CF(0, 0.3 * g, 0)
		p.cabeza = ANG(rad(10 * g), 0, 0)
		return p
	elseif anim == "hit" then
		local g = golpe(t, Modelo.DURACION.hit, 0.25)
		local p = brazos(-0.5 * g, -0.5 * g, 9 + 20 * g)
		p.torso = ANG(rad(16 * g), 0, 0)
		p.cabeza = ANG(rad(14 * g), 0, 0)
		return p
	elseif anim == "caer" then
		local g = math.min(1, t / 0.5) ^ 2
		local p = brazos(0.4, 0.4, 9 + 50 * g)
		p.cadera = CF(0, -1.9 * g, 0.6 * g) * ANG(rad(88 * g), 0, 0)
		return p
	end
	-- en reposo: respira
	local s = math.sin(t * 2.4)
	local p = brazos(0.1 + s * 0.03, 0.14 - s * 0.03)
	p.torso = CF(0, s * 0.03, 0)
	p.cabeza = ANG(rad(s * 1.2), 0, 0)
	return p
end

return Modelo
