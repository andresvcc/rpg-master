--!strict
-- Vestuario intercambiable (mismos nombres que game/wardrobe.gd). Todos los personajes
-- usan un único cuerpo base; encima se cambian pelo, ropa, tocados y armas.
-- Cada opción es { id, nombre, raza?, genero? }: con raza o género solo la puede llevar quien coincida.
local Vestuario = {}

export type Aspecto = { [string]: string }

Vestuario.HUECOS = { "raza", "genero", "ojos", "pelo", "torso", "brazos", "piernas", "tocado", "arma", "mano_izq", "colores" }
Vestuario.NOMBRES = {
	raza = "Raza", genero = "Género", ojos = "Ojos", pelo = "Pelo", torso = "Torso", brazos = "Brazos",
	piernas = "Piernas", tocado = "Tocado", arma = "Arma", mano_izq = "Mano izq.", colores = "Colores",
} :: { [string]: string }

local E = "esqueleto"
Vestuario.OPCIONES = {
	raza = { { "humano", "Humano" }, { E, "Esqueleto" } },
	genero = { { "masculino", "Masculino" }, { "femenino", "Femenino" } },
	ojos = { { "azul", "Azul" }, { "verde", "Verde" }, { "ambar", "Ámbar" }, { "violeta", "Violeta" }, { "rubi", "Rubí" } },
	pelo = {
		{ "nada", "Calvo" }, { "rubio", "Corto rubio", "humano" }, { "negro", "Corto negro", "humano" },
		{ "melena", "Melena pelirroja", "humano" }, { "barba", "Barba gris", "humano", "masculino" },
		{ "cresta", "Cresta", "humano" }, { "coleta", "Coleta", "humano" }, { "mono", "Moño", "humano" },
		{ "trenzas", "Trenzas", "humano" },
	},
	torso = {
		{ "armadura", "Armadura" }, { "tunica", "Túnica de mago" }, { "jubon", "Jubón" }, { "pieles", "Pieles" },
		{ "huesos_guerrero", "Huesos con coraza", E }, { "huesos_mago", "Huesos con harapos", E },
		{ "huesos_picaro", "Huesos con chaleco", E }, { "huesos_esbirro", "Huesos con faldón", E },
	},
	brazos = {
		{ "armadura", "Guanteletes" }, { "tunica", "Mangas de mago" }, { "jubon", "Mangas de cuero" }, { "pieles", "Brazos desnudos" },
		{ "huesos_guerrero", "Huesos con brazales", E }, { "huesos_mago", "Huesos", E },
	},
	piernas = {
		{ "armadura", "Grebas" }, { "tunica", "Calzas de mago" }, { "jubon", "Botas de cuero" }, { "pieles", "Botas de piel" },
		{ "huesos_guerrero", "Huesos con grebas", E }, { "huesos_mago", "Huesos", E },
	},
	tocado = {
		{ "nada", "Sin tocado" }, { "yelmo", "Yelmo de caballero" }, { "sombrero_mago", "Sombrero de mago" },
		{ "gorro_oso", "Gorro de oso" }, { "yelmo_cuernos", "Yelmo vikingo" }, { "capucha", "Capucha" },
		{ "sombrero_brujo", "Sombrero de brujo" }, { "corona", "Corona" }, { "corona_hielo", "Corona de hielo" },
		{ "astas", "Astas y hojas" }, { "cuernos", "Cuernos ígneos" }, { "paja", "Sombrero de paja" },
		{ "tricornio", "Tricornio" }, { "boina", "Boina de juglar" }, { "gorro_arquero", "Gorro de arquero" },
		{ "gafas", "Gafas" }, { "cinta", "Cinta" },
	},
	arma = {
		{ "nada", "Puños" }, { "espada", "Espada" }, { "mandoble", "Mandoble" }, { "hacha", "Hacha" },
		{ "gran_hacha", "Gran hacha" }, { "varita", "Varita" }, { "baston", "Bastón" }, { "ballesta", "Ballesta" },
		{ "cuchillo", "Cuchillo" }, { "bomba", "Bomba" }, { "baston_hueso", "Bastón de hueso" },
		{ "hoja_hueso", "Hoja oxidada" }, { "ballesta_hueso", "Ballesta oscura" },
	},
	mano_izq = {
		{ "nada", "Nada" }, { "escudo_torre", "Escudo rectangular" }, { "escudo_redondo", "Escudo redondo" },
		{ "espada_izq", "Segunda espada" }, { "cuchillo_izq", "Segundo cuchillo" }, { "libro", "Libro" },
		{ "libro_abierto", "Libro abierto" }, { "escudo_hueso", "Escudo oxidado" },
	},
	colores = {
		{ "original", "Original" }, { "carmesi", "Carmesí" }, { "azur", "Azur" }, { "bosque", "Bosque" }, { "jade", "Jade" },
		{ "noche", "Noche" }, { "violeta", "Violeta" }, { "nieve", "Nieve" }, { "oro", "Oro" }, { "ambar", "Ámbar" },
		{ "oliva", "Oliva" }, { "festivo", "Festivo" }, { "ceniza", "Ceniza" },
	},
} :: { [string]: { { string } } }

--- Aspecto de fábrica: raza, género, ojos, pelo, traje, tocado, arma, mano izquierda, colores.
local function fabrica(raza, genero, ojos, pelo, torso, brazos, piernas, tocado, arma, mano, colores): Aspecto
	return {
		raza = raza, genero = genero, ojos = ojos, pelo = pelo, torso = torso, brazos = brazos, piernas = piernas,
		tocado = tocado, arma = arma, mano_izq = mano, colores = colores,
	}
end
local H, M, F = "humano", "masculino", "femenino"
Vestuario.FABRICA = {
	roca = fabrica(H, M, "azul", "rubio", "armadura", "armadura", "armadura", "yelmo", "espada", "escudo_torre", "original"),
	ascua = fabrica(E, M, "ambar", "nada", "huesos_mago", "huesos_mago", "huesos_mago", "sombrero_brujo", "baston_hueso", "nada", "original"),
	brisa = fabrica(H, F, "verde", "melena", "jubon", "jubon", "jubon", "nada", "ballesta", "nada", "original"),
	savia = fabrica(H, F, "ambar", "negro", "tunica", "tunica", "tunica", "sombrero_mago", "varita", "libro_abierto", "bosque"),
	bruma = fabrica(H, F, "violeta", "nada", "jubon", "jubon", "jubon", "capucha", "cuchillo", "cuchillo_izq", "violeta"),
	trueno = fabrica(E, M, "ambar", "nada", "huesos_guerrero", "huesos_guerrero", "huesos_guerrero", "yelmo_cuernos", "nada", "nada", "original"),
	furia = fabrica(H, M, "ambar", "barba", "pieles", "pieles", "pieles", "gorro_oso", "gran_hacha", "nada", "original"),
	escarcha = fabrica(H, F, "violeta", "negro", "tunica", "tunica", "tunica", "sombrero_mago", "baston", "nada", "original"),
	espectro = fabrica(E, F, "ambar", "nada", "huesos_picaro", "huesos_guerrero", "huesos_guerrero", "capucha", "ballesta_hueso", "nada", "original"),
	hueso = fabrica(E, M, "ambar", "nada", "huesos_esbirro", "huesos_mago", "huesos_mago", "nada", "hoja_hueso", "escudo_hueso", "original"),
	aurora = fabrica(H, F, "ambar", "rubio", "armadura", "armadura", "armadura", "yelmo", "mandoble", "nada", "oro"),
	jilguero = fabrica(H, M, "azul", "melena", "jubon", "jubon", "jubon", "nada", "cuchillo", "nada", "azur"),
} :: { [string]: Aspecto }

local function buscar(hueco: string, id: any): { string }?
	for _, op in Vestuario.OPCIONES[hueco] do
		if op[1] == id then
			return op
		end
	end
	return nil
end

local function casa(op: { string }, aspecto: Aspecto): boolean
	return (op[3] == nil or op[3] == aspecto.raza) and (op[4] == nil or op[4] == aspecto.genero)
end

function Vestuario.nombre(hueco: string, id: string): string
	local op = buscar(hueco, id)
	return if op then op[2] else id
end

--- Aspecto completo y válido a partir de uno cualquiera (también si llega mal de la red):
--- lo desconocido se cambia por lo de fábrica, y lo que no casa con la raza o el género, por lo primero que case.
function Vestuario.valido(clase: string, aspecto: any): Aspecto
	local r: Aspecto = {}
	local dado = if type(aspecto) == "table" then aspecto else {}
	for _, hueco in Vestuario.HUECOS do
		local op = buscar(hueco, dado[hueco])
		r[hueco] = if op then op[1] else Vestuario.FABRICA[clase][hueco]
	end
	for _, hueco in Vestuario.HUECOS do
		local op = buscar(hueco, r[hueco]) :: { string }
		if not casa(op, r) then
			for _, otra in Vestuario.OPCIONES[hueco] do
				if casa(otra, r) then
					r[hueco] = otra[1]
					break
				end
			end
		end
	end
	return r
end

--- Cambia un hueco a la opción anterior o siguiente que se pueda llevar.
function Vestuario.pasar(clase: string, aspecto: Aspecto, hueco: string, paso: number): Aspecto
	local lista = Vestuario.OPCIONES[hueco]
	local i = 1
	for k, op in lista do
		if op[1] == aspecto[hueco] then
			i = k
		end
	end
	local nuevo = table.clone(aspecto)
	for k = 1, #lista do
		local op = lista[(i - 1 + paso * k) % #lista + 1]
		if casa(op, aspecto) then
			nuevo[hueco] = op[1]
			break
		end
	end
	return Vestuario.valido(clase, nuevo)
end

function Vestuario.alAzar(clase: string): Aspecto
	local r: Aspecto = {}
	for _, hueco in Vestuario.HUECOS do
		local pueden = {}
		for _, op in Vestuario.OPCIONES[hueco] do
			if casa(op, r) then
				table.insert(pueden, op[1])
			end
		end
		r[hueco] = pueden[math.random(#pueden)]
	end
	return Vestuario.valido(clase, r)
end

return Vestuario
