# Datos de juego puros: personajes, habilidades y mapa.
# Sin dependencias de nodos: se puede exportar a JSON tal cual para el servidor.
extends RefCounted

# --- Personajes ---------------------------------------------------------------
# init = iniciativa (orden de turnos), ap = puntos de acción, mp = puntos de movimiento
const CLASSES := {
	"roca": {
		"name": "Roca", "role": "Guardián",
		"desc": "Muralla con escudo. Aguanta, levanta muros, atrae y reposiciona.",
		"hp": 140, "ap": 10, "mp": 5, "init": 10,
		"abilities": ["golpe_escudo", "barrido", "sacudida", "rompemuros", "embestida", "salto_aplastante",
			"garfio", "desafio", "relevo", "muro_piedra", "egida", "bastion"],
	},
	"ascua": {
		"name": "Ascua", "role": "Piromante",
		"desc": "Mucho PA y daño en área. Frágil, pero se teletransporta e intercambia sitios.",
		"hp": 85, "ap": 11, "mp": 5, "init": 14,
		"abilities": ["chispa", "rayo_oblicuo", "quemadura", "lengua_fuego", "abanico", "estallido",
			"meteoro", "muro_llamas", "nova", "salto_igneo", "espejismo", "avivar"],
	},
	"brisa": {
		"name": "Brisa", "role": "Arquera",
		"desc": "Mucho movimiento y alcance. Dispara en diagonal, perfora y se retira.",
		"hp": 90, "ap": 9, "mp": 7, "init": 18,
		"abilities": ["flecha", "tiro_cruzado", "rafaga", "perforante", "explosiva", "lluvia",
			"cegadora", "marca", "retirada", "voltereta", "corriente", "viento"],
	},
	"savia": {
		"name": "Savia", "role": "Druida",
		"desc": "Cura y protege, controla el terreno con zarzas y mueve a todos.",
		"hp": 100, "ap": 10, "mp": 6, "init": 12,
		"abilities": ["espina", "pua_oblicua", "raices", "torbellino", "brote", "floracion",
			"savia_vital", "corteza", "liana", "bendicion", "zarzal", "muro_raices"],
	},
	"bruma": {
		"name": "Bruma", "role": "Asesina",
		"desc": "Se vuelve invisible, aparece a la espalda y remata. Desde la sombra golpea un 50% más fuerte.",
		"hp": 85, "ap": 10, "mp": 7, "init": 17,
		"abilities": ["punalada", "tajo_cruzado", "golpe_gracia", "daga_veneno", "golpe_bajo", "cuchillo",
			"desvanecerse", "paso_sombrio", "marca_presa", "acecho", "finta", "zancadilla"],
	},
	"trueno": {
		"name": "Trueno", "role": "Monje",
		"desc": "Artes marciales: combos cuerpo a cuerpo, empujones, saltos y algo de curación.",
		"hp": 110, "ap": 10, "mp": 6, "init": 15,
		"abilities": ["palma", "rafaga_punos", "patada_giratoria", "puno_viento", "golpe_sismico", "punto_presion",
			"carga_trueno", "mano_firme", "salto_grulla", "equilibrio", "mano_sanadora", "meditacion"],
	},
	"furia": {
		"name": "Furia", "role": "Berserker",
		"desc": "Mucha vida y golpes enormes. Se cura al herir y se vuelve más peligrosa (y frágil) con la rabia.",
		"hp": 135, "ap": 10, "mp": 5, "init": 9,
		"abilities": ["hachazo", "sed_sangre", "remolino", "partir", "hacha_arrojadiza", "cadena",
			"quebrar_guardia", "pisoton", "caida_brutal", "frenesi", "grito_guerra", "segundo_aliento"],
	},
	"escarcha": {
		"name": "Escarcha", "role": "Crióloga",
		"desc": "Control a distancia: congela PA y PM, levanta hielo y castiga en diagonal.",
		"hp": 90, "ap": 11, "mp": 5, "init": 13,
		"abilities": ["esquirla", "lanza_hielo", "congelar", "rayo_helado", "ventisca", "estallido_glacial",
			"anillo_gelido", "prision_hielo", "pared_hielo", "bloque_hielo", "armadura_hielo", "patinar"],
	},
	"espectro": {
		"name": "Espectro", "role": "Francotirador",
		"desc": "Ballesta de largo alcance: cuanto más lejos está el blanco, más duele. Frágil de cerca.",
		"hp": 80, "ap": 9, "mp": 5, "init": 16,
		"abilities": ["disparo_preciso", "tiro_rapido", "virote_perforante", "tiro_parabolico", "tiro_pierna", "disparo_aturdidor",
			"ojo_muerto", "apuntar", "retroceso", "lluvia_virotes", "tiro_gracia", "paso_atras"],
	},
	"hueso": {
		"name": "Hueso", "role": "Artificiero",
		"desc": "Siembra el campo de barriles y cajas, los patea contra el enemigo y los hace estallar.",
		"hp": 105, "ap": 10, "mp": 5, "init": 11,
		"abilities": ["tajo_oxidado", "colocar_barril", "chispazo", "patadon", "bomba", "metralla",
			"parapeto", "polvorin", "estallido_chatarra", "gancho", "coraza_chatarra", "salto_propulsado"],
	},
	"aurora": {
		"name": "Aurora", "role": "Paladina",
		"desc": "Tanque sagrado: cura de cerca, protege con escudos y quita estados malos a sus aliados.",
		"hp": 125, "ap": 10, "mp": 5, "init": 9,
		"abilities": ["golpe_sagrado", "martillo_luz", "juicio", "consagrar", "carga_sagrada", "imposicion_manos",
			"aura_curativa", "escudo_fe", "purificar", "bendicion_vigor", "intercepcion", "baluarte_luz"],
	},
	"jilguero": {
		"name": "Jilguero", "role": "Juglar",
		"desc": "Apoyo con canciones: da PA y PM a sus aliados, adormece y debilita al rival.",
		"hp": 90, "ap": 10, "mp": 6, "init": 15,
		"abilities": ["cuchillo_juglar", "punal", "disonancia", "gran_final", "nana", "burla",
			"cancion_brio", "himno_marcha", "balada_valor", "estribillo", "trueque", "juego_pies"],
	},
}

# --- Habilidades --------------------------------------------------------------
# range: [min, max]. Distancia manhattan; en lanzamientos diagonales cuenta pasos en diagonal.
# cast: any | line (recta) | diag (diagonal) | star (recta o diagonal)
# los: requiere línea de visión
# target: enemy | ally | unit | cell | empty | self
#   (los ataques con daño a "enemy"/"cell" también pueden golpear obstáculos rompibles)
# area: {shape, r}; shape: single | circle | cross | xcross | square | ring | line | perp | cone
#   line/perp/cone se orientan con la dirección lanzador -> casilla
# affects: enemies | allies | all
# per_turn / per_target: usos por turno; cooldown: turnos de espera
# effects: damage{min,max,obstacle_mult} heal status{id,turns,value} push{dist,from} pull{dist,to}
#   dash teleport swap retreat{dist} approach mp{value} bramble{turns,kind}
const ABILITIES := {
	# ---------------------------------------------------------------- Roca
	"golpe_escudo": {
		"name": "Golpe de escudo", "ap": 3, "range": [1, 1], "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 13, "max": 17}, {"type": "push", "dist": 1}],
		"desc": "13-17 de daño y empuja 1 casilla.", "anim": "melee",
	},
	"barrido": {
		"name": "Barrido", "ap": 4, "range": [1, 1], "cast": "star", "los": true,
		"target": "cell", "per_turn": 1, "area": {"shape": "perp", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 10, "max": 13}],
		"desc": "Tajo amplio: 10-13 a las 3 casillas de delante (también en diagonal).", "anim": "melee",
	},
	"sacudida": {
		"name": "Sacudida", "ap": 4, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 2, "area": {"shape": "square", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 9, "max": 12}, {"type": "push", "dist": 1, "from": "center"}],
		"desc": "Golpea el suelo: 9-12 a todo lo que le rodea (8 casillas) y lo aparta 1.", "anim": "melee",
	},
	"rompemuros": {
		"name": "Rompemuros", "ap": 3, "range": [1, 1], "cast": "star", "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 10, "max": 12, "obstacle_mult": 3}],
		"desc": "10-12 de daño. Triple contra obstáculos: abre caminos.", "anim": "melee",
	},
	"embestida": {
		"name": "Embestida", "ap": 4, "range": [2, 4], "cast": "line", "los": true, "clear_path": true,
		"target": "empty", "cooldown": 2, "area": {"shape": "circle", "r": 1}, "affects": "enemies",
		"effects": [{"type": "dash"}, {"type": "damage", "min": 8, "max": 11}],
		"desc": "Carga en línea recta y golpea (8-11) a los enemigos adyacentes al llegar.", "anim": "melee",
	},
	"salto_aplastante": {
		"name": "Salto aplastante", "ap": 5, "range": [2, 3], "los": false,
		"target": "empty", "cooldown": 3, "area": {"shape": "circle", "r": 1}, "affects": "enemies",
		"effects": [{"type": "teleport"}, {"type": "damage", "min": 9, "max": 12}],
		"desc": "Salta por encima de lo que sea y aplasta (9-12) a los adyacentes.", "anim": "melee",
	},
	"garfio": {
		"name": "Garfio", "ap": 3, "range": [2, 5], "cast": "line", "los": true,
		"target": "unit", "per_turn": 1,
		"effects": [{"type": "pull", "dist": 3}],
		"desc": "Atrae al objetivo hasta 3 casillas en línea.", "anim": "cast",
	},
	"desafio": {
		"name": "Desafío", "ap": 2, "range": [1, 5], "cast": "line", "los": true,
		"target": "enemy", "cooldown": 3,
		"effects": [{"type": "pull", "dist": 1}, {"type": "status", "id": "weak", "turns": 2, "value": 25}],
		"desc": "Lo atrae 1 casilla y reduce su daño un 25% durante 2 turnos.", "anim": "cast",
	},
	"relevo": {
		"name": "Relevo", "ap": 2, "range": [1, 5], "los": true,
		"target": "ally", "cooldown": 2,
		"effects": [{"type": "swap"}],
		"desc": "Intercambia su posición con un aliado.", "anim": "buff",
	},
	"muro_piedra": {
		"name": "Muro de piedra", "ap": 3, "range": [1, 3], "cast": "line", "los": true,
		"target": "cell", "cooldown": 3, "area": {"shape": "perp", "r": 1},
		"effects": [{"type": "bramble", "turns": 2, "kind": "stone"}],
		"desc": "Levanta un muro de 3 piedras que bloquea paso y visión 2 turnos.", "anim": "buff",
	},
	"egida": {
		"name": "Égida", "ap": 3, "range": [0, 3], "los": true,
		"target": "ally", "cooldown": 3,
		"effects": [{"type": "status", "id": "shield", "turns": 2, "value": 25}],
		"desc": "Escudo que absorbe 25 de daño durante 2 turnos.", "anim": "buff",
	},
	"bastion": {
		"name": "Bastión", "ap": 2, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 4,
		"effects": [{"type": "status", "id": "guard", "turns": 2, "value": 40}],
		"desc": "Reduce el daño recibido un 40% durante 2 turnos.", "anim": "buff",
	},
	# ---------------------------------------------------------------- Ascua
	"chispa": {
		"name": "Chispa", "ap": 3, "range": [1, 7], "los": true,
		"target": "enemy", "per_target": 2,
		"effects": [{"type": "damage", "min": 9, "max": 13}],
		"desc": "9-13 de daño a distancia. Máx. 2 veces por objetivo.", "anim": "cast", "fx": "fire_bolt",
	},
	"rayo_oblicuo": {
		"name": "Rayo oblicuo", "ap": 4, "range": [1, 6], "cast": "diag", "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 14, "max": 18}],
		"desc": "Solo en diagonal: 14-18 de daño.", "anim": "cast", "fx": "fire_bolt",
	},
	"quemadura": {
		"name": "Quemadura", "ap": 3, "range": [1, 5], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "damage", "min": 4, "max": 6}, {"type": "status", "id": "burn", "turns": 3, "value": 5}],
		"desc": "4-6 de daño y quema 5 por turno durante 3 turnos.", "anim": "cast", "fx": "fire_bolt",
	},
	"lengua_fuego": {
		"name": "Lengua de fuego", "ap": 4, "range": [1, 1], "cast": "line", "los": true,
		"target": "cell", "per_turn": 1, "area": {"shape": "line", "r": 3}, "affects": "all",
		"effects": [{"type": "damage", "min": 10, "max": 13}],
		"desc": "Llamarada en línea de 4 casillas: 10-13 a todo lo que toque.", "anim": "cast", "fx": "explosion",
	},
	"abanico": {
		"name": "Abanico ígneo", "ap": 5, "range": [1, 1], "cast": "line", "los": true,
		"target": "cell", "cooldown": 2, "area": {"shape": "cone", "r": 2}, "affects": "all",
		"effects": [{"type": "damage", "min": 9, "max": 12}],
		"desc": "Cono de fuego de 9 casillas delante: 9-12.", "anim": "cast", "fx": "explosion",
	},
	"estallido": {
		"name": "Estallido", "ap": 5, "range": [3, 6], "los": true,
		"target": "cell", "per_turn": 1, "area": {"shape": "circle", "r": 1}, "affects": "all",
		"effects": [{"type": "damage", "min": 12, "max": 16}],
		"desc": "12-16 en cruz de radio 1. ¡También daña a aliados!", "anim": "cast", "fx": "explosion",
	},
	"meteoro": {
		"name": "Meteoro", "ap": 6, "range": [4, 8], "los": false,
		"target": "cell", "cooldown": 4, "area": {"shape": "circle", "r": 2}, "affects": "all",
		"effects": [{"type": "damage", "min": 13, "max": 18}],
		"desc": "Sin visión: 13-18 en un área de radio 2. Rompe obstáculos.", "anim": "cast", "fx": "explosion",
	},
	"muro_llamas": {
		"name": "Muro de llamas", "ap": 4, "range": [2, 5], "los": true,
		"target": "cell", "cooldown": 3, "area": {"shape": "perp", "r": 2}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 4, "max": 6}, {"type": "status", "id": "burn", "turns": 2, "value": 6}],
		"desc": "Línea de 5 casillas: 4-6 y quema 6 por turno (2 turnos).", "anim": "cast", "fx": "explosion",
	},
	"nova": {
		"name": "Nova", "ap": 4, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 2, "area": {"shape": "circle", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 8, "max": 11}, {"type": "push", "dist": 2, "from": "center"}],
		"desc": "Onda de calor: 8-11 a los adyacentes y los aleja 2 casillas.", "anim": "buff", "fx": "explosion",
	},
	"salto_igneo": {
		"name": "Salto ígneo", "ap": 2, "range": [1, 3], "los": false,
		"target": "empty", "cooldown": 3,
		"effects": [{"type": "teleport"}],
		"desc": "Se teletransporta a una casilla libre (sin visión).", "anim": "cast",
	},
	"espejismo": {
		"name": "Espejismo", "ap": 3, "range": [1, 6], "los": true,
		"target": "unit", "cooldown": 3,
		"effects": [{"type": "swap"}],
		"desc": "Intercambia su posición con cualquier unidad, aliada o enemiga.", "anim": "cast",
	},
	"avivar": {
		"name": "Avivar", "ap": 2, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 4,
		"effects": [{"type": "status", "id": "might", "turns": 2, "value": 30}],
		"desc": "+30% de daño infligido durante 2 turnos.", "anim": "buff",
	},
	# ---------------------------------------------------------------- Brisa
	"flecha": {
		"name": "Flecha certera", "ap": 4, "range": [3, 9], "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 14, "max": 18}],
		"desc": "14-18 de daño. Alcance mínimo 3.", "anim": "shoot", "fx": "arrow",
	},
	"tiro_cruzado": {
		"name": "Tiro cruzado", "ap": 3, "range": [1, 7], "cast": "diag", "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 11, "max": 14}],
		"desc": "Solo en diagonal: 11-14 de daño.", "anim": "shoot", "fx": "arrow",
	},
	"rafaga": {
		"name": "Disparo de ráfaga", "ap": 3, "range": [1, 6], "cast": "line", "los": true,
		"target": "enemy", "per_turn": 1,
		"effects": [{"type": "damage", "min": 7, "max": 10}, {"type": "push", "dist": 2}],
		"desc": "7-10 de daño y empuja 2 casillas. Choques hacen daño.", "anim": "shoot", "fx": "wind",
	},
	"perforante": {
		"name": "Flecha perforante", "ap": 4, "range": [1, 6], "cast": "line", "los": false,
		"target": "cell", "per_turn": 1, "area": {"shape": "line", "r": 2}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 10, "max": 13}],
		"desc": "En línea y sin visión: atraviesa 3 casillas (10-13).", "anim": "shoot", "fx": "arrow",
	},
	"explosiva": {
		"name": "Flecha explosiva", "ap": 4, "range": [3, 8], "los": true,
		"target": "cell", "cooldown": 2, "area": {"shape": "cross", "r": 1}, "affects": "all",
		"effects": [{"type": "damage", "min": 9, "max": 12, "obstacle_mult": 2}],
		"desc": "9-12 en cruz. Doble contra obstáculos.", "anim": "shoot", "fx": "explosion",
	},
	"lluvia": {
		"name": "Lluvia de flechas", "ap": 5, "range": [4, 9], "los": true,
		"target": "cell", "cooldown": 3, "area": {"shape": "square", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 8, "max": 11}],
		"desc": "Cubre un cuadrado de 3x3: 8-11 a cada enemigo.", "anim": "shoot", "fx": "arrow",
	},
	"cegadora": {
		"name": "Flecha cegadora", "ap": 3, "range": [2, 7], "los": true,
		"target": "enemy", "cooldown": 3,
		"effects": [{"type": "damage", "min": 5, "max": 7}, {"type": "status", "id": "weak", "turns": 2, "value": 30}],
		"desc": "5-7 de daño y reduce su daño un 30% durante 2 turnos.", "anim": "shoot", "fx": "arrow",
	},
	"marca": {
		"name": "Marca del halcón", "ap": 2, "range": [1, 8], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "status", "id": "marked", "turns": 2, "value": 25}],
		"desc": "El objetivo recibe +25% de daño durante 2 turnos.", "anim": "cast",
	},
	"retirada": {
		"name": "Tiro de retirada", "ap": 3, "range": [1, 5], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "damage", "min": 8, "max": 10}, {"type": "retreat", "dist": 2}],
		"desc": "8-10 de daño y retrocede 2 casillas de un salto.", "anim": "shoot", "fx": "arrow",
	},
	"voltereta": {
		"name": "Voltereta", "ap": 1, "range": [1, 2], "cast": "star", "los": false,
		"target": "empty", "per_turn": 1,
		"effects": [{"type": "teleport"}],
		"desc": "Rueda 1-2 casillas en cualquier dirección (también diagonal).", "anim": "buff",
	},
	"corriente": {
		"name": "Corriente", "ap": 2, "range": [1, 6], "los": true,
		"target": "unit", "cooldown": 2,
		"effects": [{"type": "push", "dist": 3}],
		"desc": "Empuja 3 casillas a un aliado o enemigo. Choques hacen daño.", "anim": "shoot", "fx": "wind",
	},
	"viento": {
		"name": "Viento a favor", "ap": 2, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 3,
		"effects": [{"type": "mp", "value": 2}],
		"desc": "+2 PM este turno.", "anim": "buff",
	},
	# ---------------------------------------------------------------- Savia
	"espina": {
		"name": "Espina", "ap": 3, "range": [1, 5], "los": true,
		"target": "enemy", "per_target": 2,
		"effects": [{"type": "damage", "min": 8, "max": 12}],
		"desc": "8-12 de daño.", "anim": "cast", "fx": "thorn",
	},
	"pua_oblicua": {
		"name": "Púa oblicua", "ap": 3, "range": [1, 6], "cast": "diag", "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 10, "max": 13}],
		"desc": "Solo en diagonal: 10-13 de daño.", "anim": "cast", "fx": "thorn",
	},
	"raices": {
		"name": "Raíces", "ap": 4, "range": [1, 6], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "damage", "min": 5, "max": 7}, {"type": "status", "id": "rooted", "turns": 1, "value": 3}],
		"desc": "5-7 de daño y quita 3 PM en su próximo turno.", "anim": "cast", "fx": "thorn",
	},
	"torbellino": {
		"name": "Torbellino de hojas", "ap": 5, "range": [2, 5], "los": true,
		"target": "cell", "cooldown": 2, "area": {"shape": "circle", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 8, "max": 11}, {"type": "pull", "dist": 1, "to": "center"}],
		"desc": "8-11 en cruz y atrae a los enemigos hacia el centro.", "anim": "cast", "fx": "thorn",
	},
	"brote": {
		"name": "Brote", "ap": 3, "range": [0, 5], "los": true,
		"target": "ally", "per_target": 1,
		"effects": [{"type": "heal", "min": 14, "max": 20}],
		"desc": "Cura 14-20 a un aliado o a sí misma.", "anim": "cast", "fx": "heal",
	},
	"floracion": {
		"name": "Floración", "ap": 5, "range": [0, 4], "los": true,
		"target": "cell", "cooldown": 3, "area": {"shape": "circle", "r": 1}, "affects": "allies",
		"effects": [{"type": "heal", "min": 9, "max": 12}],
		"desc": "Cura 9-12 a todos los aliados en cruz de radio 1.", "anim": "buff", "fx": "heal",
	},
	"savia_vital": {
		"name": "Savia vital", "ap": 3, "range": [0, 5], "los": true,
		"target": "ally", "cooldown": 3,
		"effects": [{"type": "status", "id": "regen", "turns": 3, "value": 7}],
		"desc": "Regenera 7 PV al inicio de sus 3 próximos turnos.", "anim": "cast", "fx": "heal",
	},
	"corteza": {
		"name": "Corteza", "ap": 3, "range": [0, 4], "los": true,
		"target": "ally", "cooldown": 3,
		"effects": [{"type": "status", "id": "shield", "turns": 2, "value": 20}],
		"desc": "Escudo de corteza que absorbe 20 de daño durante 2 turnos.", "anim": "buff",
	},
	"liana": {
		"name": "Liana", "ap": 3, "range": [2, 6], "cast": "line", "los": true,
		"target": "unit", "cooldown": 2,
		"effects": [{"type": "approach"}],
		"desc": "Se impulsa con una liana hasta quedar junto al objetivo.", "anim": "cast", "fx": "thorn",
	},
	"bendicion": {
		"name": "Bendición del bosque", "ap": 2, "range": [1, 5], "los": true,
		"target": "ally", "cooldown": 2,
		"effects": [{"type": "status", "id": "haste", "turns": 1, "value": 2}],
		"desc": "Un aliado gana +2 PM en su próximo turno.", "anim": "buff",
	},
	"zarzal": {
		"name": "Zarzal", "ap": 3, "range": [1, 4], "los": true,
		"target": "empty", "cooldown": 3,
		"effects": [{"type": "bramble", "turns": 2}],
		"desc": "Crea una zarza que bloquea paso y visión durante 2 turnos.", "anim": "cast",
	},
	"muro_raices": {
		"name": "Muro de raíces", "ap": 4, "range": [1, 4], "los": true,
		"target": "cell", "cooldown": 4, "area": {"shape": "perp", "r": 2},
		"effects": [{"type": "bramble", "turns": 2}],
		"desc": "Levanta 5 zarzas en línea que cortan el paso 2 turnos.", "anim": "cast",
	},
	# ---------------------------------------------------------------- Bruma
	"punalada": {
		"name": "Puñalada", "ap": 3, "range": [1, 1], "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 12, "max": 15}],
		"desc": "12-15 de daño cuerpo a cuerpo.", "anim": "melee",
	},
	"tajo_cruzado": {
		"name": "Tajo cruzado", "ap": 3, "range": [1, 2], "cast": "diag", "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 10, "max": 13}],
		"desc": "Solo en diagonal, hasta 2 casillas: 10-13.", "anim": "melee",
	},
	"daga_veneno": {
		"name": "Daga envenenada", "ap": 3, "range": [1, 1], "cast": "star", "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "damage", "min": 5, "max": 7}, {"type": "status", "id": "poison", "turns": 3, "value": 6}],
		"desc": "5-7 de daño y veneno: 6 por turno durante 3 turnos.", "anim": "melee", "fx": "poison",
	},
	"cuchillo": {
		"name": "Cuchillo arrojadizo", "ap": 3, "range": [2, 6], "los": true,
		"target": "enemy", "per_target": 2,
		"effects": [{"type": "damage", "min": 8, "max": 11}],
		"desc": "8-11 de daño a distancia. Máx. 2 veces por objetivo.", "anim": "shoot", "fx": "arrow",
	},
	"desvanecerse": {
		"name": "Desvanecerse", "ap": 2, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 4,
		"effects": [{"type": "status", "id": "stealth", "turns": 2, "value": 50}],
		"desc": "Se vuelve invisible hasta su próximo turno: no la pueden señalar. Su siguiente ataque hace +50% y la revela (también si recibe daño).", "anim": "buff",
	},
	"marca_presa": {
		"name": "Marca de la presa", "ap": 2, "range": [1, 6], "los": true,
		"target": "enemy", "cooldown": 3,
		"effects": [{"type": "status", "id": "marked", "turns": 2, "value": 25}],
		"desc": "Elige a su presa: recibe +25% de daño durante 2 turnos. No la revela.", "anim": "cast",
	},
	"golpe_bajo": {
		"name": "Golpe bajo", "ap": 3, "range": [1, 1], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "damage", "min": 7, "max": 9}, {"type": "status", "id": "weak", "turns": 2, "value": 30}],
		"desc": "7-9 de daño y reduce su daño un 30% durante 2 turnos.", "anim": "melee",
	},
	"paso_sombrio": {
		"name": "Paso sombrío", "ap": 2, "range": [2, 5], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "behind"}],
		"desc": "Aparece justo a la espalda del enemigo (si esa casilla está libre).", "anim": "buff",
	},
	"golpe_gracia": {
		"name": "Golpe de gracia", "ap": 4, "range": [1, 1], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "damage", "min": 13, "max": 16, "execute": 40}],
		"desc": "13-16 de daño. Doble si al objetivo le queda menos del 40% de vida.", "anim": "melee",
	},
	"finta": {
		"name": "Finta", "ap": 2, "range": [1, 1], "cast": "star", "los": true,
		"target": "enemy", "cooldown": 1,
		"effects": [{"type": "damage", "min": 6, "max": 8}, {"type": "retreat", "dist": 2}],
		"desc": "6-8 de daño y se aparta 2 casillas de un brinco.", "anim": "melee",
	},
	"zancadilla": {
		"name": "Zancadilla", "ap": 2, "range": [1, 1], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "damage", "min": 4, "max": 6}, {"type": "status", "id": "rooted", "turns": 1, "value": 2}],
		"desc": "4-6 de daño y le quita 2 PM en su próximo turno.", "anim": "melee",
	},
	"acecho": {
		"name": "Acecho", "ap": 2, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 4,
		"effects": [{"type": "status", "id": "might", "turns": 2, "value": 25}, {"type": "mp", "value": 1}],
		"desc": "+25% de daño durante 2 turnos y +1 PM ahora.", "anim": "buff",
	},
	# ---------------------------------------------------------------- Trueno
	"palma": {
		"name": "Palma", "ap": 3, "range": [1, 1], "cast": "star", "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 11, "max": 14}],
		"desc": "11-14 de daño, también en diagonal.", "anim": "melee",
	},
	"rafaga_punos": {
		"name": "Ráfaga de puños", "ap": 5, "range": [1, 1], "los": true,
		"target": "enemy", "per_turn": 1,
		"effects": [{"type": "damage", "min": 17, "max": 22}],
		"desc": "Combo de golpes: 17-22 de daño.", "anim": "cast",
	},
	"patada_giratoria": {
		"name": "Patada giratoria", "ap": 4, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 2, "area": {"shape": "square", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 8, "max": 11}],
		"desc": "8-11 a todos los enemigos de alrededor (8 casillas).", "anim": "cast",
	},
	"puno_viento": {
		"name": "Puño de viento", "ap": 4, "range": [1, 1], "cast": "line", "los": true,
		"target": "cell", "per_turn": 1, "area": {"shape": "line", "r": 3}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 7, "max": 9}, {"type": "push", "dist": 2}],
		"desc": "Onda en línea de 4 casillas: 7-9 y empuja 2.", "anim": "cast", "fx": "wind",
	},
	"golpe_sismico": {
		"name": "Golpe sísmico", "ap": 3, "range": [1, 1], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "damage", "min": 7, "max": 9}, {"type": "push", "dist": 3}],
		"desc": "7-9 y lo lanza 3 casillas. Si choca, más daño.", "anim": "melee",
	},
	"punto_presion": {
		"name": "Punto de presión", "ap": 3, "range": [1, 1], "cast": "star", "los": true,
		"target": "enemy", "cooldown": 3,
		"effects": [{"type": "damage", "min": 4, "max": 6}, {"type": "status", "id": "chill", "turns": 1, "value": 2}],
		"desc": "4-6 de daño y le quita 2 PA en su próximo turno.", "anim": "melee",
	},
	"carga_trueno": {
		"name": "Carga del trueno", "ap": 4, "range": [2, 5], "cast": "line", "los": true, "clear_path": true,
		"target": "empty", "cooldown": 2, "area": {"shape": "circle", "r": 1}, "affects": "enemies",
		"effects": [{"type": "dash"}, {"type": "damage", "min": 6, "max": 8}, {"type": "push", "dist": 1, "from": "center"}],
		"desc": "Carga en línea y al llegar golpea (6-8) y aparta 1 a los adyacentes.", "anim": "melee",
	},
	"mano_firme": {
		"name": "Mano firme", "ap": 2, "range": [2, 4], "cast": "line", "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "pull", "dist": 2}, {"type": "damage", "min": 4, "max": 6}],
		"desc": "Lo atrae 2 casillas y le golpea (4-6).", "anim": "cast", "fx": "wind",
	},
	"salto_grulla": {
		"name": "Salto de la grulla", "ap": 2, "range": [2, 3], "cast": "star", "los": false,
		"target": "empty", "cooldown": 2,
		"effects": [{"type": "teleport"}],
		"desc": "Salta 2-3 casillas en recta o diagonal, por encima de todo.", "anim": "buff",
	},
	"equilibrio": {
		"name": "Equilibrio", "ap": 2, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 3,
		"effects": [{"type": "status", "id": "guard", "turns": 2, "value": 25}],
		"desc": "Recibe un 25% menos de daño durante 2 turnos.", "anim": "buff",
	},
	"mano_sanadora": {
		"name": "Mano sanadora", "ap": 3, "range": [1, 1], "cast": "star", "los": true,
		"target": "ally", "cooldown": 2,
		"effects": [{"type": "heal", "min": 13, "max": 17}],
		"desc": "Cura 13-17 a un aliado adyacente.", "anim": "buff", "fx": "heal",
	},
	"meditacion": {
		"name": "Meditación", "ap": 3, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 4,
		"effects": [{"type": "heal", "min": 12, "max": 16}, {"type": "status", "id": "might", "turns": 1, "value": 20}],
		"desc": "Se cura 12-16 y gana +20% de daño hasta su próximo turno.", "anim": "buff", "fx": "heal",
	},
	# ---------------------------------------------------------------- Furia
	"hachazo": {
		"name": "Hachazo", "ap": 3, "range": [1, 1], "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 14, "max": 18}],
		"desc": "14-18 de daño cuerpo a cuerpo.", "anim": "melee",
	},
	"sed_sangre": {
		"name": "Sed de sangre", "ap": 4, "range": [1, 1], "cast": "star", "los": true,
		"target": "enemy", "per_turn": 1,
		"effects": [{"type": "drain", "min": 12, "max": 15, "pct": 60}],
		"desc": "12-15 de daño y se cura el 60% de lo que inflige.", "anim": "melee",
	},
	"remolino": {
		"name": "Remolino", "ap": 5, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 2, "area": {"shape": "square", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 11, "max": 14}],
		"desc": "Gira con el hacha: 11-14 a todos los enemigos de alrededor.", "anim": "cast",
	},
	"partir": {
		"name": "Partir en dos", "ap": 4, "range": [1, 1], "cast": "line", "los": true,
		"target": "cell", "per_turn": 1, "area": {"shape": "line", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 12, "max": 15, "obstacle_mult": 3}],
		"desc": "Tajo vertical de 2 casillas: 12-15. Triple contra obstáculos.", "anim": "melee",
	},
	"hacha_arrojadiza": {
		"name": "Hacha arrojadiza", "ap": 4, "range": [2, 5], "cast": "line", "los": true,
		"target": "enemy", "per_turn": 1,
		"effects": [{"type": "damage", "min": 12, "max": 15}],
		"desc": "En línea recta: 12-15 de daño a distancia.", "anim": "shoot", "fx": "arrow",
	},
	"cadena": {
		"name": "Cadena", "ap": 3, "range": [2, 5], "cast": "line", "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "pull", "dist": 3}, {"type": "damage", "min": 5, "max": 7}],
		"desc": "Lo arrastra 3 casillas hacia sí y le hace 5-7.", "anim": "shoot",
	},
	"quebrar_guardia": {
		"name": "Quebrar guardia", "ap": 3, "range": [1, 1], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "damage", "min": 8, "max": 10}, {"type": "status", "id": "marked", "turns": 2, "value": 20}],
		"desc": "8-10 y el objetivo recibe +20% de daño durante 2 turnos.", "anim": "melee",
	},
	"pisoton": {
		"name": "Pisotón", "ap": 3, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 3, "area": {"shape": "circle", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 6, "max": 8}, {"type": "status", "id": "rooted", "turns": 1, "value": 2}],
		"desc": "6-8 a los adyacentes en cruz y les quita 2 PM.", "anim": "melee",
	},
	"caida_brutal": {
		"name": "Caída brutal", "ap": 5, "range": [2, 4], "los": false,
		"target": "empty", "cooldown": 3, "area": {"shape": "square", "r": 1}, "affects": "enemies",
		"effects": [{"type": "teleport"}, {"type": "damage", "min": 8, "max": 11}],
		"desc": "Salta y cae aplastando (8-11) a las 8 casillas de alrededor.", "anim": "melee",
	},
	"frenesi": {
		"name": "Frenesí", "ap": 1, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 4,
		"effects": [{"type": "status", "id": "might", "turns": 2, "value": 40}, {"type": "status", "id": "marked", "turns": 2, "value": 15}],
		"desc": "+40% de daño, pero recibe +15% de daño durante 2 turnos.", "anim": "buff",
	},
	"grito_guerra": {
		"name": "Grito de guerra", "ap": 3, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 4, "area": {"shape": "circle", "r": 3}, "affects": "allies",
		"effects": [{"type": "status", "id": "might", "turns": 2, "value": 20}],
		"desc": "Furia y sus aliados en radio 3 ganan +20% de daño durante 2 turnos.", "anim": "buff",
	},
	"segundo_aliento": {
		"name": "Segundo aliento", "ap": 3, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 4,
		"effects": [{"type": "heal", "min": 16, "max": 22}],
		"desc": "Se cura 16-22 PV.", "anim": "buff", "fx": "heal",
	},
	# ---------------------------------------------------------------- Escarcha
	"esquirla": {
		"name": "Esquirla", "ap": 3, "range": [1, 7], "los": true,
		"target": "enemy", "per_target": 2,
		"effects": [{"type": "damage", "min": 8, "max": 11}],
		"desc": "8-11 de daño a distancia. Máx. 2 veces por objetivo.", "anim": "cast", "fx": "ice",
	},
	"lanza_hielo": {
		"name": "Lanza de hielo", "ap": 4, "range": [1, 7], "cast": "diag", "los": true,
		"target": "enemy", "per_turn": 2,
		"effects": [{"type": "damage", "min": 13, "max": 17}],
		"desc": "Solo en diagonal: 13-17 de daño.", "anim": "cast", "fx": "ice",
	},
	"congelar": {
		"name": "Congelar", "ap": 3, "range": [1, 5], "los": true,
		"target": "enemy", "cooldown": 2,
		"effects": [{"type": "damage", "min": 4, "max": 6}, {"type": "status", "id": "chill", "turns": 1, "value": 2}],
		"desc": "4-6 de daño y le quita 2 PA en su próximo turno.", "anim": "cast", "fx": "ice",
	},
	"rayo_helado": {
		"name": "Rayo helado", "ap": 5, "range": [1, 1], "cast": "line", "los": true,
		"target": "cell", "cooldown": 2, "area": {"shape": "line", "r": 4}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 8, "max": 11}, {"type": "status", "id": "rooted", "turns": 1, "value": 2}],
		"desc": "Rayo en línea de 5 casillas: 8-11 y quita 2 PM.", "anim": "cast", "fx": "ice",
	},
	"ventisca": {
		"name": "Ventisca", "ap": 5, "range": [3, 7], "los": true,
		"target": "cell", "cooldown": 3, "area": {"shape": "square", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 7, "max": 9}, {"type": "status", "id": "rooted", "turns": 1, "value": 1}],
		"desc": "Cuadrado de 3x3: 7-9 y quita 1 PM a cada enemigo.", "anim": "cast", "fx": "ice",
	},
	"estallido_glacial": {
		"name": "Estallido glacial", "ap": 4, "range": [2, 6], "los": true,
		"target": "cell", "per_turn": 1, "area": {"shape": "xcross", "r": 1}, "affects": "all",
		"effects": [{"type": "damage", "min": 11, "max": 14}],
		"desc": "Aspa de hielo (centro y 4 diagonales): 11-14. ¡Daña a aliados!", "anim": "cast", "fx": "ice",
	},
	"anillo_gelido": {
		"name": "Anillo gélido", "ap": 4, "range": [0, 0], "los": false,
		"target": "self", "cooldown": 3, "area": {"shape": "ring", "r": 2}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 7, "max": 10}, {"type": "status", "id": "chill", "turns": 1, "value": 1}],
		"desc": "Anillo a 2 casillas de ella: 7-10 y quita 1 PA.", "anim": "buff", "fx": "ice",
	},
	"prision_hielo": {
		"name": "Prisión de hielo", "ap": 4, "range": [1, 5], "los": true,
		"target": "enemy", "cooldown": 4,
		"effects": [{"type": "status", "id": "rooted", "turns": 1, "value": 5}, {"type": "status", "id": "chill", "turns": 1, "value": 1}],
		"desc": "Lo encierra en hielo: sin PM y -1 PA en su próximo turno.", "anim": "cast", "fx": "ice",
	},
	"pared_hielo": {
		"name": "Pared de hielo", "ap": 4, "range": [1, 4], "los": true,
		"target": "cell", "cooldown": 4, "area": {"shape": "perp", "r": 2},
		"effects": [{"type": "bramble", "turns": 2, "kind": "ice"}],
		"desc": "Levanta 5 bloques de hielo en línea que cortan paso y visión 2 turnos.", "anim": "cast",
	},
	"bloque_hielo": {
		"name": "Bloque de hielo", "ap": 2, "range": [1, 5], "los": true,
		"target": "empty", "cooldown": 2,
		"effects": [{"type": "bramble", "turns": 2, "kind": "ice"}],
		"desc": "Crea un bloque de hielo que bloquea paso y visión 2 turnos.", "anim": "cast",
	},
	"armadura_hielo": {
		"name": "Armadura de hielo", "ap": 3, "range": [0, 4], "los": true,
		"target": "ally", "cooldown": 3,
		"effects": [{"type": "status", "id": "shield", "turns": 2, "value": 22}],
		"desc": "Escudo que absorbe 22 de daño durante 2 turnos.", "anim": "buff",
	},
	"patinar": {
		"name": "Patinar", "ap": 2, "range": [2, 4], "cast": "line", "los": true, "clear_path": true,
		"target": "empty", "cooldown": 2,
		"effects": [{"type": "dash"}],
		"desc": "Se desliza 2-4 casillas en línea recta.", "anim": "buff",
	},
	# ---------------------------------------------------------------- Espectro
	"disparo_preciso": {
		"name": "Disparo preciso", "ap": 4, "range": [4, 11], "target": "enemy", "los": true, "per_turn": 2, "fx": "arrow",
		"effects": [{"type": "damage", "min": 11, "max": 14, "far_bonus": 6}],
		"desc": "11-14 de daño, +6% por cada casilla más allá de 4. Alcance mínimo 4.", "anim": "shoot",
	},
	"tiro_rapido": {
		"name": "Tiro rápido", "ap": 2, "range": [2, 7], "target": "enemy", "los": true, "per_target": 2, "fx": "arrow",
		"effects": [{"type": "damage", "min": 6, "max": 8}],
		"desc": "6-8 de daño. Máx. 2 veces por objetivo.", "anim": "shoot",
	},
	"virote_perforante": {
		"name": "Virote perforante", "ap": 4, "range": [1, 8], "target": "cell", "cast": "line", "los": false, "per_turn": 1, "area": {"shape": "line", "r": 3}, "affects": "enemies", "fx": "arrow",
		"effects": [{"type": "damage", "min": 9, "max": 12}],
		"desc": "En línea y sin visión: atraviesa 4 casillas (9-12).", "anim": "shoot",
	},
	"tiro_parabolico": {
		"name": "Tiro parabólico", "ap": 4, "range": [3, 9], "target": "enemy", "los": false, "cooldown": 2, "fx": "arrow",
		"effects": [{"type": "damage", "min": 9, "max": 12}],
		"desc": "Por encima de los obstáculos (sin visión): 9-12.", "anim": "shoot",
	},
	"tiro_pierna": {
		"name": "Tiro a la pierna", "ap": 3, "range": [2, 8], "target": "enemy", "los": true, "cooldown": 2, "fx": "arrow",
		"effects": [{"type": "damage", "min": 5, "max": 7}, {"type": "status", "id": "rooted", "turns": 1, "value": 2}],
		"desc": "5-7 de daño y le quita 2 PM en su próximo turno.", "anim": "shoot",
	},
	"disparo_aturdidor": {
		"name": "Disparo aturdidor", "ap": 3, "range": [2, 8], "target": "enemy", "los": true, "cooldown": 3, "fx": "arrow",
		"effects": [{"type": "damage", "min": 4, "max": 6}, {"type": "status", "id": "chill", "turns": 1, "value": 1}],
		"desc": "4-6 de daño y le quita 1 PA en su próximo turno.", "anim": "shoot",
	},
	"ojo_muerto": {
		"name": "Ojo del muerto", "ap": 2, "range": [1, 11], "target": "enemy", "los": true, "cooldown": 3,
		"effects": [{"type": "status", "id": "marked", "turns": 2, "value": 30}],
		"desc": "Marca al objetivo: recibe +30% de daño durante 2 turnos.", "anim": "cast",
	},
	"apuntar": {
		"name": "Apuntar", "ap": 2, "range": [0, 0], "target": "self", "los": false, "cooldown": 3,
		"effects": [{"type": "status", "id": "might", "turns": 1, "value": 35}],
		"desc": "+35% de daño hasta su próximo turno.", "anim": "buff",
	},
	"retroceso": {
		"name": "Disparo de retroceso", "ap": 3, "range": [1, 3], "target": "enemy", "cast": "line", "los": true, "cooldown": 2, "fx": "arrow",
		"effects": [{"type": "damage", "min": 6, "max": 8}, {"type": "push", "dist": 2}, {"type": "retreat", "dist": 1}],
		"desc": "6-8, lo empuja 2 casillas y ella retrocede 1.", "anim": "shoot",
	},
	"lluvia_virotes": {
		"name": "Lluvia de virotes", "ap": 5, "range": [4, 10], "target": "cell", "los": true, "cooldown": 3, "area": {"shape": "square", "r": 1}, "affects": "enemies", "fx": "arrow",
		"effects": [{"type": "damage", "min": 7, "max": 9}],
		"desc": "Cuadrado de 3x3: 7-9 a cada enemigo.", "anim": "shoot",
	},
	"tiro_gracia": {
		"name": "Tiro de gracia", "ap": 5, "range": [3, 10], "target": "enemy", "los": true, "cooldown": 3, "fx": "arrow",
		"effects": [{"type": "damage", "min": 12, "max": 15, "execute": 35}],
		"desc": "12-15 de daño. Doble si le queda menos del 35% de vida.", "anim": "shoot",
	},
	"paso_atras": {
		"name": "Paso atrás", "ap": 1, "range": [1, 2], "target": "empty", "cast": "star", "los": false, "per_turn": 1,
		"effects": [{"type": "teleport"}],
		"desc": "Se aparta 1-2 casillas en cualquier dirección.", "anim": "buff",
	},
	# ---------------------------------------------------------------- Hueso
	"tajo_oxidado": {
		"name": "Tajo oxidado", "ap": 3, "range": [1, 1], "target": "enemy", "los": true, "per_turn": 2,
		"effects": [{"type": "damage", "min": 11, "max": 14}],
		"desc": "11-14 de daño cuerpo a cuerpo.", "anim": "melee",
	},
	"colocar_barril": {
		"name": "Colocar barril", "ap": 2, "range": [1, 3], "target": "empty", "los": true, "cooldown": 1,
		"effects": [{"type": "spawn_obstacle", "kind": "barrel"}],
		"desc": "Deja un barril explosivo en una casilla libre.", "anim": "shoot",
	},
	"chispazo": {
		"name": "Chispazo", "ap": 2, "range": [1, 7], "target": "enemy", "los": true, "per_turn": 2, "fx": "fire_bolt",
		"effects": [{"type": "damage", "min": 4, "max": 5, "obstacle_mult": 4}],
		"desc": "4-5 de daño. Cuádruple contra obstáculos: revienta barriles a distancia.", "anim": "cast",
	},
	"patadon": {
		"name": "Patadón", "ap": 2, "range": [1, 1], "target": "unit", "cast": "star", "los": true, "per_turn": 2,
		"effects": [{"type": "damage", "min": 3, "max": 4}, {"type": "push", "dist": 4}],
		"desc": "Patea 4 casillas a una unidad, caja o barril. Si choca, hace daño.", "anim": "melee",
	},
	"bomba": {
		"name": "Bomba", "ap": 4, "range": [2, 6], "target": "cell", "los": true, "per_turn": 1, "area": {"shape": "circle", "r": 1}, "affects": "all", "fx": "explosion",
		"effects": [{"type": "damage", "min": 10, "max": 13, "obstacle_mult": 2}],
		"desc": "Explosión en cruz de radio 1: 10-13. ¡Daña a aliados!", "anim": "shoot",
	},
	"metralla": {
		"name": "Metralla", "ap": 4, "range": [1, 1], "target": "cell", "cast": "line", "los": true, "cooldown": 2, "area": {"shape": "cone", "r": 2}, "affects": "enemies", "fx": "explosion",
		"effects": [{"type": "damage", "min": 7, "max": 9}],
		"desc": "Cono de 9 casillas delante: 7-9 a cada enemigo.", "anim": "shoot",
	},
	"parapeto": {
		"name": "Parapeto", "ap": 2, "range": [1, 2], "target": "empty", "los": true, "cooldown": 2,
		"effects": [{"type": "spawn_obstacle", "kind": "crate"}],
		"desc": "Coloca una caja que bloquea el paso (y se puede patear).", "anim": "buff",
	},
	"polvorin": {
		"name": "Polvorín", "ap": 5, "range": [1, 3], "target": "cell", "los": true, "cooldown": 4, "area": {"shape": "cross", "r": 1},
		"effects": [{"type": "spawn_obstacle", "kind": "barrel"}],
		"desc": "Llena de barriles las casillas libres de una cruz.", "anim": "shoot",
	},
	"estallido_chatarra": {
		"name": "Estallido de chatarra", "ap": 4, "range": [0, 0], "target": "self", "los": false, "cooldown": 3, "area": {"shape": "circle", "r": 1}, "affects": "enemies", "fx": "explosion",
		"effects": [{"type": "damage", "min": 9, "max": 12}, {"type": "push", "dist": 1, "from": "center"}],
		"desc": "9-12 a los adyacentes y los aparta 1.", "anim": "cast",
	},
	"gancho": {
		"name": "Gancho", "ap": 3, "range": [2, 5], "target": "unit", "cast": "line", "los": true, "cooldown": 2,
		"effects": [{"type": "pull", "dist": 3}],
		"desc": "Atrae al objetivo hasta 3 casillas.", "anim": "shoot",
	},
	"coraza_chatarra": {
		"name": "Coraza de chatarra", "ap": 2, "range": [0, 0], "target": "self", "los": false, "cooldown": 3,
		"effects": [{"type": "status", "id": "shield", "turns": 2, "value": 22}],
		"desc": "Se cubre de chatarra: absorbe 22 de daño durante 2 turnos.", "anim": "buff",
	},
	"salto_propulsado": {
		"name": "Salto propulsado", "ap": 4, "range": [2, 4], "target": "empty", "los": false, "cooldown": 2, "area": {"shape": "circle", "r": 1}, "affects": "enemies", "fx": "explosion",
		"effects": [{"type": "teleport"}, {"type": "damage", "min": 5, "max": 7}],
		"desc": "Salta con pólvora y quema a los adyacentes al caer (5-7).", "anim": "buff",
	},
	# ---------------------------------------------------------------- Aurora
	"golpe_sagrado": {
		"name": "Golpe sagrado", "ap": 3, "range": [1, 1], "target": "enemy", "los": true, "per_turn": 2,
		"effects": [{"type": "damage", "min": 12, "max": 15}],
		"desc": "12-15 de daño cuerpo a cuerpo.", "anim": "melee",
	},
	"martillo_luz": {
		"name": "Martillo de luz", "ap": 4, "range": [1, 1], "target": "enemy", "los": true, "cooldown": 2,
		"effects": [{"type": "damage", "min": 9, "max": 11}, {"type": "status", "id": "weak", "turns": 2, "value": 25}],
		"desc": "9-11 y reduce su daño un 25% durante 2 turnos.", "anim": "melee",
	},
	"juicio": {
		"name": "Juicio", "ap": 5, "range": [2, 6], "target": "enemy", "los": true, "cooldown": 2, "fx": "heal",
		"effects": [{"type": "damage", "min": 13, "max": 17}],
		"desc": "Rayo de luz a distancia: 13-17.", "anim": "cast",
	},
	"consagrar": {
		"name": "Consagrar", "ap": 4, "range": [0, 0], "target": "self", "los": false, "cooldown": 3, "area": {"shape": "circle", "r": 1}, "affects": "enemies",
		"effects": [{"type": "damage", "min": 8, "max": 10}, {"type": "status", "id": "rooted", "turns": 1, "value": 1}],
		"desc": "Suelo sagrado: 8-10 a los adyacentes y les quita 1 PM.", "anim": "buff",
	},
	"carga_sagrada": {
		"name": "Carga sagrada", "ap": 4, "range": [2, 4], "target": "empty", "cast": "line", "los": true, "clear_path": true, "cooldown": 2, "area": {"shape": "circle", "r": 1}, "affects": "enemies",
		"effects": [{"type": "dash"}, {"type": "damage", "min": 7, "max": 9}],
		"desc": "Carga en línea y golpea (7-9) a los adyacentes al llegar.", "anim": "melee",
	},
	"imposicion_manos": {
		"name": "Imposición de manos", "ap": 3, "range": [0, 1], "target": "ally", "cast": "star", "los": true, "cooldown": 2, "fx": "heal",
		"effects": [{"type": "heal", "min": 18, "max": 24}],
		"desc": "Cura 18-24 a un aliado adyacente o a sí misma.", "anim": "buff",
	},
	"aura_curativa": {
		"name": "Aura curativa", "ap": 4, "range": [0, 0], "target": "self", "los": false, "cooldown": 3, "area": {"shape": "circle", "r": 2}, "affects": "allies", "fx": "heal",
		"effects": [{"type": "heal", "min": 8, "max": 11}],
		"desc": "Cura 8-11 a ella y a los aliados en radio 2.", "anim": "buff",
	},
	"escudo_fe": {
		"name": "Escudo de fe", "ap": 3, "range": [0, 5], "target": "ally", "los": true, "cooldown": 3,
		"effects": [{"type": "status", "id": "shield", "turns": 2, "value": 25}],
		"desc": "Escudo que absorbe 25 de daño durante 2 turnos.", "anim": "buff",
	},
	"purificar": {
		"name": "Purificar", "ap": 2, "range": [0, 5], "target": "ally", "los": true, "cooldown": 2, "fx": "heal",
		"effects": [{"type": "cleanse"}, {"type": "heal", "min": 5, "max": 7}],
		"desc": "Quita quemaduras, veneno, raíces, helado, debilidad y marcas, y cura 5-7.", "anim": "buff",
	},
	"bendicion_vigor": {
		"name": "Bendición de vigor", "ap": 3, "range": [0, 4], "target": "ally", "los": true, "cooldown": 3, "fx": "heal",
		"effects": [{"type": "status", "id": "regen", "turns": 3, "value": 6}],
		"desc": "Regenera 6 PV al inicio de sus 3 próximos turnos.", "anim": "buff",
	},
	"intercepcion": {
		"name": "Intercepción", "ap": 2, "range": [1, 5], "target": "ally", "los": true, "cooldown": 2,
		"effects": [{"type": "swap"}],
		"desc": "Se cambia de sitio con un aliado para ponerse en primera línea.", "anim": "buff",
	},
	"baluarte_luz": {
		"name": "Baluarte de luz", "ap": 2, "range": [0, 0], "target": "self", "los": false, "cooldown": 4,
		"effects": [{"type": "status", "id": "guard", "turns": 2, "value": 30}],
		"desc": "Recibe un 30% menos de daño durante 2 turnos.", "anim": "buff",
	},
	# ---------------------------------------------------------------- Jilguero
	"cuchillo_juglar": {
		"name": "Cuchillo volador", "ap": 3, "range": [2, 6], "target": "enemy", "los": true, "per_target": 2, "fx": "arrow",
		"effects": [{"type": "damage", "min": 8, "max": 10}],
		"desc": "8-10 de daño a distancia. Máx. 2 veces por objetivo.", "anim": "shoot",
	},
	"punal": {
		"name": "Puñal", "ap": 2, "range": [1, 1], "target": "enemy", "cast": "star", "los": true, "per_turn": 2,
		"effects": [{"type": "damage", "min": 7, "max": 9}],
		"desc": "7-9 de daño cuerpo a cuerpo.", "anim": "melee",
	},
	"disonancia": {
		"name": "Disonancia", "ap": 4, "range": [2, 6], "target": "cell", "los": true, "cooldown": 2, "area": {"shape": "circle", "r": 1}, "affects": "enemies", "fx": "wind",
		"effects": [{"type": "damage", "min": 6, "max": 8}, {"type": "status", "id": "weak", "turns": 1, "value": 15}],
		"desc": "Nota estridente en cruz: 6-8 y -15% de daño 1 turno.", "anim": "cast",
	},
	"gran_final": {
		"name": "Gran final", "ap": 5, "range": [2, 6], "target": "cell", "los": true, "cooldown": 4, "area": {"shape": "square", "r": 1}, "affects": "enemies", "fx": "wind",
		"effects": [{"type": "damage", "min": 9, "max": 12}],
		"desc": "Cuadrado de 3x3: 9-12 a cada enemigo.", "anim": "cast",
	},
	"nana": {
		"name": "Nana", "ap": 4, "range": [2, 6], "target": "enemy", "los": true, "cooldown": 3, "fx": "wind",
		"effects": [{"type": "status", "id": "chill", "turns": 1, "value": 2}, {"type": "status", "id": "rooted", "turns": 1, "value": 2}],
		"desc": "Lo adormece: -2 PA y -2 PM en su próximo turno.", "anim": "cast",
	},
	"burla": {
		"name": "Burla", "ap": 2, "range": [1, 6], "target": "enemy", "cast": "line", "los": true, "cooldown": 2,
		"effects": [{"type": "pull", "dist": 1}, {"type": "status", "id": "weak", "turns": 2, "value": 30}],
		"desc": "Lo provoca: lo atrae 1 casilla y -30% de daño durante 2 turnos.", "anim": "cast",
	},
	"cancion_brio": {
		"name": "Canción de brío", "ap": 3, "range": [1, 6], "target": "ally", "los": true, "cooldown": 2,
		"effects": [{"type": "status", "id": "inspired", "turns": 1, "value": 2}],
		"desc": "Un aliado gana +2 PA en su próximo turno.", "anim": "buff",
	},
	"himno_marcha": {
		"name": "Himno de marcha", "ap": 3, "range": [0, 0], "target": "self", "los": false, "cooldown": 3, "area": {"shape": "circle", "r": 2}, "affects": "allies",
		"effects": [{"type": "status", "id": "haste", "turns": 1, "value": 2}],
		"desc": "Él y los aliados en radio 2 ganan +2 PM en su próximo turno.", "anim": "buff",
	},
	"balada_valor": {
		"name": "Balada del valor", "ap": 3, "range": [0, 0], "target": "self", "los": false, "cooldown": 4, "area": {"shape": "circle", "r": 3}, "affects": "allies",
		"effects": [{"type": "status", "id": "might", "turns": 2, "value": 15}],
		"desc": "Él y los aliados en radio 3 ganan +15% de daño durante 2 turnos.", "anim": "buff",
	},
	"estribillo": {
		"name": "Estribillo", "ap": 3, "range": [0, 5], "target": "ally", "los": true, "cooldown": 2, "fx": "heal",
		"effects": [{"type": "heal", "min": 10, "max": 13}],
		"desc": "Cura 10-13 a un aliado o a sí mismo.", "anim": "buff",
	},
	"trueque": {
		"name": "Trueque", "ap": 3, "range": [1, 6], "target": "unit", "los": true, "cooldown": 3,
		"effects": [{"type": "swap"}],
		"desc": "Se cambia de sitio con cualquier unidad.", "anim": "cast",
	},
	"juego_pies": {
		"name": "Juego de pies", "ap": 1, "range": [1, 2], "target": "empty", "cast": "star", "los": false, "per_turn": 1,
		"effects": [{"type": "teleport"}],
		"desc": "Brinca 1-2 casillas en cualquier dirección.", "anim": "buff",
	},
}

const STATUS_NAMES := {
	"guard": "Bastión", "burn": "Quemado", "marked": "Marcado", "rooted": "Enraizado",
	"shield": "Escudo", "regen": "Regeneración", "might": "Furia", "weak": "Debilitado", "haste": "Prisa",
	"poison": "Envenenado", "chill": "Helado", "stealth": "Invisible", "inspired": "Inspirado",
}

# Obstáculos rompibles: vida inicial por tipo
const OBSTACLE_HP := {"crate": 6, "barrel": 4, "tree": 20, "rock": 15, "bramble": 6, "stone": 9, "ice": 7}
# Obstáculos que se pueden empujar (con cualquier habilidad que empuje)
const PUSHABLE := ["crate", "barrel"]
# Al romperse, el barril explota: daño a las casillas de alrededor
const BARREL_BLAST := {"min": 8, "max": 11}

# --- Mapa ---------------------------------------------------------------------
# Se define la mitad superior y se completa con simetría central (justo para ambos bandos).
# . suelo  # roca  T árbol  c caja  b barril (explota)  w agua  A/B casillas de inicio
# Todos los obstáculos se pueden destruir (vida en OBSTACLE_HP).
const MAP_TOP := [
	"..c.c.........#................",
	".......b..w##.#.....T..#.###...",
	".TTT..wbw......T..T.TTTT.......",
	"T..TT.w..bb...ww.w.............",
	"..T..........w..ww.....ccc..TTT",
	"...........T.w..ww..c.b....T...",
	"....A.#....T......c...wb.......",
	"...A....cTT.........c....w.....",
	".....A....#.T.......c.ww..w....",
	"..A.A......#..cb..T.c......b...",
	"......A..#.......TTT.##....b...",
	".............ccT..T............",
]

# --- Mapa aleatorio -------------------------------------------------------------
# Se genera a partir de la semilla del combate (mismo resultado en cliente y servidor).
# Solo se genera la mitad superior y se completa con simetría central, como el fijo.
const MAP_W := 31
const MAP_TOP_H := 12
const START_CELLS := [Vector2i(4, 6), Vector2i(3, 7), Vector2i(5, 8), Vector2i(2, 9), Vector2i(4, 9), Vector2i(6, 10)]

static func _xs(st: Array) -> int:
	var x: int = st[0]
	x ^= (x << 13) & 0xFFFFFFFF
	x ^= x >> 17
	x ^= (x << 5) & 0xFFFFFFFF
	st[0] = x & 0xFFFFFFFF
	return st[0]

static func _ri(st: Array, lo: int, hi: int) -> int:
	return lo + _xs(st) % (hi - lo + 1)

static func generate_map_top(seed_value: int) -> Array:
	var st := [(seed_value * 2654435761 + 12345) & 0xFFFFFFFF]
	if st[0] == 0:
		st[0] = 0x2545F491
	for attempt in 20:
		var g := []
		for y in MAP_TOP_H:
			var row := []
			row.resize(MAP_W)
			row.fill(".")
			g.append(row)
		for c in START_CELLS:
			g[c.y][c.x] = "A"
		# zona libre alrededor de las casillas de inicio
		var reserved := {}
		for c in START_CELLS:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					reserved[Vector2i(c.x + dx, c.y + dy)] = true
		var put := func(x: int, y: int, ch: String) -> bool:
			if x < 0 or y < 0 or x >= MAP_W or y >= MAP_TOP_H or reserved.has(Vector2i(x, y)) or g[y][x] != ".":
				return false
			g[y][x] = ch
			return true
		# estanques (paseo aleatorio)
		for i in _ri(st, 1, 2):
			var x := _ri(st, 8, MAP_W - 4)
			var y := _ri(st, 1, MAP_TOP_H - 2)
			for k in _ri(st, 3, 6):
				put.call(x, y, "w")
				if _xs(st) % 2 == 0:
					x += _ri(st, -1, 1)
				else:
					y += _ri(st, -1, 1)
		# bosquecillos
		for i in _ri(st, 3, 5):
			var x := _ri(st, 1, MAP_W - 2)
			var y := _ri(st, 0, MAP_TOP_H - 1)
			for k in _ri(st, 2, 4):
				put.call(x, y, "T")
				x += _ri(st, -1, 1)
				y += _ri(st, -1, 1)
		# rocas sueltas o en pareja
		for i in _ri(st, 3, 5):
			var x := _ri(st, 2, MAP_W - 3)
			var y := _ri(st, 0, MAP_TOP_H - 1)
			put.call(x, y, "#")
			if _xs(st) % 3 == 0:
				put.call(x + 1, y, "#")
		# cajas (a veces en grupo) y barriles
		for i in _ri(st, 4, 6):
			var x := _ri(st, 1, MAP_W - 2)
			var y := _ri(st, 0, MAP_TOP_H - 1)
			put.call(x, y, "c")
			if _xs(st) % 3 == 0:
				put.call(x + _ri(st, -1, 1), y + 1, "c")
		for i in _ri(st, 2, 4):
			put.call(_ri(st, 1, MAP_W - 2), _ri(st, 0, MAP_TOP_H - 1), "b")
		var rows := []
		for row in g:
			rows.append("".join(row))
		var full := _mirror(rows)
		if _connected(full):
			return rows
	return MAP_TOP.duplicate()

## Todas las casillas libres deben estar conectadas (nadie queda encerrado).
static func _connected(rows: Array) -> bool:
	var h := rows.size()
	var w: int = rows[0].length()
	var free := 0
	var first := Vector2i(-1, -1)
	for y in h:
		for x in w:
			if rows[y][x] in [".", "A", "B"]:
				free += 1
				if first.x < 0:
					first = Vector2i(x, y)
	var seen := {first: true}
	var stack := [first]
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or seen.has(q):
				continue
			if rows[q.y][q.x] in [".", "A", "B"]:
				seen[q] = true
				stack.append(q)
	return seen.size() == free

static func _mirror(top: Array) -> Array:
	var rows: Array = top.duplicate()
	var h := top.size() * 2 - 1
	for y in range(top.size(), h):
		var src: String = top[h - 1 - y]
		var out := ""
		for i in range(src.length() - 1, -1, -1):
			var c := src[i]
			if c == "A":
				c = "B"
			elif c == "B":
				c = "A"
			out += c
		rows.append(out)
	return rows

## seed_value < 0: el mapa fijo de siempre (MAP_TOP); si no, uno aleatorio.
static func build_map_rows(seed_value := -1) -> Array:
	if seed_value >= 0:
		return _mirror(generate_map_top(seed_value))
	var rows: Array = MAP_TOP.duplicate()
	var h := MAP_TOP.size() * 2 - 1
	for y in range(MAP_TOP.size(), h):
		var src: String = MAP_TOP[h - 1 - y]
		var out := ""
		for i in range(src.length() - 1, -1, -1):
			var c := src[i]
			if c == "A":
				c = "B"
			elif c == "B":
				c = "A"
			out += c
		rows.append(out)
	return rows
