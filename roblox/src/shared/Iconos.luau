--!strict
-- Icono (emoji) de cada habilidad: así no hay que subir imágenes. El color de fondo sale de la
-- familia del emoji; mira COLOR al final.
local Iconos = {}

Iconos.HABILIDAD = {
	-- Roca
	golpe_escudo = "🛡️", barrido = "🌙", sacudida = "💥", rompemuros = "🔨", embestida = "🐂", salto_aplastante = "🦶",
	garfio = "⚓", desafio = "😤", relevo = "🔄", muro_piedra = "🧱", egida = "🔰", bastion = "🏰",
	-- Ascua
	chispa = "✨", rayo_oblicuo = "⚡", quemadura = "🔥", lengua_fuego = "🐉", abanico = "🌋", estallido = "💥",
	meteoro = "☄️", muro_llamas = "🧨", nova = "☀️", salto_igneo = "🌠", espejismo = "🔄", avivar = "🌶️",
	-- Brisa
	flecha = "🏹", tiro_cruzado = "↗️", rafaga = "💨", perforante = "📌", explosiva = "🧨", lluvia = "🌧️",
	cegadora = "😵", marca = "🦅", retirada = "↩️", voltereta = "🤸", corriente = "🌊", viento = "🍃",
	-- Savia
	espina = "🌵", pua_oblicua = "🌿", raices = "🌱", torbellino = "🌀", brote = "💚", floracion = "🌸",
	savia_vital = "🍯", corteza = "🌰", liana = "🐍", bendicion = "🍀", zarzal = "🌹", muro_raices = "🌳",
	-- Bruma
	punalada = "🗡️", tajo_cruzado = "❌", golpe_gracia = "💀", daga_veneno = "☠️", golpe_bajo = "👇", cuchillo = "🔪",
	desvanecerse = "👻", paso_sombrio = "👣", marca_presa = "🎯", acecho = "🐈", finta = "🎭", zancadilla = "🦵",
	-- Trueno
	palma = "✋", rafaga_punos = "👊", patada_giratoria = "🌪️", puno_viento = "💨", golpe_sismico = "🌋", punto_presion = "👆",
	carga_trueno = "⚡", mano_firme = "🤝", salto_grulla = "🕊️", equilibrio = "☯️", mano_sanadora = "💚", meditacion = "🧘",
	-- Furia
	hachazo = "⛏️", sed_sangre = "🩸", remolino = "🌪️", partir = "🔨", hacha_arrojadiza = "🌀", cadena = "⛓️",
	quebrar_guardia = "💔", pisoton = "🐾", caida_brutal = "💥", frenesi = "😡", grito_guerra = "📣", segundo_aliento = "❤️",
	-- Escarcha
	esquirla = "🔹", lanza_hielo = "🔱", congelar = "🥶", rayo_helado = "❄️", ventisca = "🌨️", estallido_glacial = "💠",
	anillo_gelido = "⭕", prision_hielo = "🔒", pared_hielo = "🧊", bloque_hielo = "🧊", armadura_hielo = "🛡️", patinar = "⛸️",
	-- Espectro
	disparo_preciso = "🎯", tiro_rapido = "🏹", virote_perforante = "📌", tiro_parabolico = "🌈", tiro_pierna = "🦵", disparo_aturdidor = "💫",
	ojo_muerto = "👁️", apuntar = "🔭", retroceso = "↩️", lluvia_virotes = "🌧️", tiro_gracia = "💀", paso_atras = "👣",
	-- Hueso
	tajo_oxidado = "🗡️", colocar_barril = "🛢️", chispazo = "✨", patadon = "🦵", bomba = "💣", metralla = "🔩",
	parapeto = "📦", polvorin = "🧨", estallido_chatarra = "⚙️", gancho = "⚓", coraza_chatarra = "🔧", salto_propulsado = "🚀",
	-- Aurora
	golpe_sagrado = "⚔️", martillo_luz = "🔨", juicio = "⚖️", consagrar = "🌟", carga_sagrada = "🐎", imposicion_manos = "🙌",
	aura_curativa = "💛", escudo_fe = "🛡️", purificar = "💧", bendicion_vigor = "🌻", intercepcion = "🔄", baluarte_luz = "🏰",
	-- Jilguero
	cuchillo_juglar = "🔪", punal = "🗡️", disonancia = "🎸", gran_final = "🎆", nana = "💤", burla = "😜",
	cancion_brio = "🎵", himno_marcha = "🥁", balada_valor = "🎺", estribillo = "🎶", trueque = "🔄", juego_pies = "💃",
} :: { [string]: string }

Iconos.ESTADO = {
	guard = "🏰", burn = "🔥", marked = "🎯", rooted = "🌱", shield = "🛡️", regen = "💚", might = "💪", weak = "👎",
	haste = "👟", poison = "☠️", chill = "❄️", stealth = "👻", inspired = "🎵",
} :: { [string]: string }

--- Fondo del botón según lo que hace la habilidad: rojo ataca, verde ayuda, azul mueve o protege.
function Iconos.color(ab: any): Color3
	local dana, cura, mueve = false, false, false
	for _, ef in ab.effects do
		if ef.type == "damage" or ef.type == "drain" then
			dana = true
		elseif ef.type == "heal" or ef.type == "cleanse" or ef.id == "regen" then
			cura = true
		elseif ef.type == "teleport" or ef.type == "dash" or ef.type == "swap" or ef.type == "mp" or ef.type == "approach" then
			mueve = true
		end
	end
	if cura then
		return Color3.fromRGB(70, 140, 88)
	elseif dana then
		return if ab.area then Color3.fromRGB(176, 92, 44) else Color3.fromRGB(150, 62, 56)
	elseif mueve then
		return Color3.fromRGB(66, 124, 150)
	elseif ab.target == "enemy" then
		return Color3.fromRGB(126, 78, 142)
	end
	return Color3.fromRGB(78, 98, 148)
end

return Iconos
