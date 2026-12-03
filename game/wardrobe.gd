# Vestuario intercambiable: tocados, adornos, capas/mochilas, hombreras y colores.
# Las piezas nuevas están modeladas en Blender (assets/wardrobe/wardrobe.glb,
# script en tools/blender/build_wardrobe.py) sobre el mismo esqueleto de KayKit;
# las originales (yelmo, sombrero de mago, gorro de oso...) se toman de cada modelo.
# Todas van enganchadas a un hueso, así que sirven en cualquier personaje.
# Los colores recolorean la textura-paleta del cuerpo y de las piezas a la vez
# (texturas generadas por tools/make_palettes.py en assets/wardrobe/colors).
extends RefCounted

## Huecos del personaje, en el orden en que se muestran.
## Cuerpo (mallas pesadas al esqueleto): cara, pelo, torso, brazos, piernas.
## Piezas rígidas enganchadas a un hueso: tocado, adorno, espalda, hombros, armas.
const SLOTS := ["raza", "genero", "cara", "ojos", "pelo", "torso", "brazos", "piernas", "tocado", "adorno", "espalda", "hombros", "arma", "mano_izq", "colores"]
const SLOT_NAMES := {"raza": "Raza", "genero": "Género", "cara": "Cara", "pelo": "Pelo", "torso": "Torso", "brazos": "Brazos", "piernas": "Piernas",
	"tocado": "Tocado", "adorno": "Adorno", "espalda": "Espalda", "hombros": "Hombros",
	"arma": "Arma", "mano_izq": "Mano izq.", "colores": "Colores", "ojos": "Ojos"}

## Catálogo. Para añadir una pieza basta con una línea:
##   src   = "wardrobe" (piezas de tools/blender/build_wardrobe.py) o un modelo KayKit
##           (cualquier .glb con el esqueleto estándar de KayKit en assets/characters).
##   nodes = mallas de ese archivo que forman la pieza (pesadas o enganchadas a un hueso).
##   base  = textura-paleta que usa (knight, mage, rogue, barbarian, skeleton); sin base,
##           la paleta del vestuario.
##   file/bone/rot/pos = escena suelta (.gltf) que se engancha a un hueso.
##   deco  = mallas extra del vestuario pintadas con su paleta (p. ej. el brillo de los ojos).
##   fit   = (solo caras) escala de tocados y adornos para esa cabeza.
##   raza / genero = solo se puede elegir con esa raza o ese género (sin campo: vale para todos).
##   La ropa, armaduras y armas no llevan raza: sirven a cualquiera (en un esqueleto,
##   la piel que asoma se pinta de color hueso).
const ITEMS := {
	"raza": [
		{"id": "humano", "name": "Humano"},
		{"id": "esqueleto", "name": "Esqueleto"},
	],
	"genero": [
		{"id": "masculino", "name": "Masculino"},
		{"id": "femenino", "name": "Femenino"},
	],
	"cara": [
		{"id": "caballero", "name": "Caballero", "src": "wardrobe", "nodes": ["cara_knight"], "tag": "knight", "base": "knight", "raza": "humano", "genero": "masculino"},
		{"id": "mago", "name": "Mago", "src": "wardrobe", "nodes": ["cara_mage"], "tag": "mage", "base": "mage", "raza": "humano", "genero": "masculino"},
		{"id": "barbaro", "name": "Bárbaro", "src": "wardrobe", "nodes": ["cara_barbarian"], "tag": "barbarian", "base": "barbarian", "raza": "humano", "genero": "masculino"},
		{"id": "dama", "name": "Dama", "src": "wardrobe", "nodes": ["cara_knight_f"], "tag": "knight", "base": "knight", "raza": "humano", "genero": "femenino"},
		{"id": "maga", "name": "Maga", "src": "wardrobe", "nodes": ["cara_mage_f"], "tag": "mage", "base": "mage", "raza": "humano", "genero": "femenino"},
		{"id": "picara", "name": "Pícara", "src": "wardrobe", "nodes": ["cara_rogue"], "tag": "rogue", "base": "rogue", "raza": "humano", "genero": "femenino"},
		{"id": "barbara", "name": "Bárbara", "src": "wardrobe", "nodes": ["cara_barbarian_f"], "tag": "barbarian", "base": "barbarian", "raza": "humano", "genero": "femenino"},
		{"id": "encapuchada", "name": "Encapuchada", "src": "wardrobe", "nodes": ["cara_hooded"], "tag": "hooded", "base": "rogue", "raza": "humano", "genero": "femenino"},
		{"id": "craneo_guerrero", "name": "Cráneo guerrero", "src": "skeletons/Skeleton_Warrior", "nodes": ["Skeleton_Warrior_Head", "Skeleton_Warrior_Jaw", "Skeleton_Warrior_Eyes"], "base": "skeleton", "fit": 0.86, "raza": "esqueleto"},
		{"id": "calavera_mago", "name": "Calavera de mago", "src": "skeletons/Skeleton_Mage", "nodes": ["Skeleton_Mage_Skull", "Skeleton_Mage_Jaw", "Skeleton_Mage_Eyes"], "base": "skeleton", "fit": 0.86, "raza": "esqueleto"},
		{"id": "craneo_picaro", "name": "Cráneo pícaro", "src": "skeletons/Skeleton_Rogue", "nodes": ["Skeleton_Rogue_Head", "Skeleton_Rogue_Jaw", "Skeleton_Rogue_Eyes"], "base": "skeleton", "fit": 0.86, "raza": "esqueleto"},
		{"id": "craneo_esbirro", "name": "Cráneo de esbirro", "src": "skeletons/Skeleton_Minion", "nodes": ["Skeleton_Minion_Head", "Skeleton_Minion_Jaw", "Skeleton_Minion_Eyes"], "base": "skeleton", "fit": 0.86, "raza": "esqueleto"},
	],
	"pelo": [
		{"id": "nada", "name": "Calvo"},
		{"id": "rubio", "name": "Corto rubio", "src": "wardrobe", "nodes": ["pelo_knight"], "base": "knight", "raza": "humano"},
		{"id": "negro", "name": "Corto negro", "src": "wardrobe", "nodes": ["pelo_mage"], "base": "mage", "raza": "humano"},
		{"id": "melena", "name": "Melena pelirroja", "src": "wardrobe", "nodes": ["pelo_rogue"], "base": "rogue", "raza": "humano"},
		{"id": "barba", "name": "Barba gris", "src": "wardrobe", "nodes": ["pelo_barbarian"], "base": "barbarian", "raza": "humano", "genero": "masculino"},
		{"id": "cresta", "name": "Cresta", "src": "wardrobe", "nodes": ["pelo_cresta"], "raza": "humano"},
		{"id": "coleta", "name": "Coleta", "src": "wardrobe", "nodes": ["pelo_coleta"], "raza": "humano"},
		{"id": "mono", "name": "Moño", "src": "wardrobe", "nodes": ["pelo_mono"], "raza": "humano"},
		{"id": "trenzas", "name": "Trenzas", "src": "wardrobe", "nodes": ["pelo_trenzas"], "raza": "humano"},
	],
	"torso": [
		{"id": "armadura", "name": "Armadura", "src": "slim", "nodes": ["Knight_Body"], "base": "knight"},
		{"id": "tunica", "name": "Túnica de mago", "src": "slim", "nodes": ["Mage_Body"], "base": "mage"},
		{"id": "jubon", "name": "Jubón", "src": "slim", "nodes": ["Rogue_Body"], "base": "rogue"},
		{"id": "pieles", "name": "Pieles", "src": "slim", "nodes": ["Barbarian_Body"], "base": "barbarian"},
		{"id": "huesos_guerrero", "name": "Huesos con coraza", "src": "skeletons/Skeleton_Warrior", "nodes": ["Skeleton_Warrior_Body", "Skeleton_Warrior_Cloak"], "base": "skeleton", "raza": "esqueleto"},
		{"id": "huesos_mago", "name": "Huesos con harapos", "src": "skeletons/Skeleton_Mage", "nodes": ["Skeleton_Mage_Body"], "base": "skeleton", "raza": "esqueleto"},
		{"id": "huesos_picaro", "name": "Huesos con chaleco", "src": "skeletons/Skeleton_Rogue", "nodes": ["Skeleton_Rogue_Body"], "base": "skeleton", "raza": "esqueleto"},
		{"id": "huesos_esbirro", "name": "Huesos con bufanda", "src": "skeletons/Skeleton_Minion", "nodes": ["Skeleton_Minion_Body", "Skeleton_Minion_Cloak"], "base": "skeleton", "raza": "esqueleto"},
	],
	"brazos": [
		{"id": "armadura", "name": "Guanteletes", "src": "slim", "nodes": ["Knight_ArmLeft", "Knight_ArmRight"], "base": "knight"},
		{"id": "tunica", "name": "Mangas de mago", "src": "slim", "nodes": ["Mage_ArmLeft", "Mage_ArmRight"], "base": "mage"},
		{"id": "jubon", "name": "Mangas de cuero", "src": "slim", "nodes": ["Rogue_ArmLeft", "Rogue_ArmRight"], "base": "rogue"},
		{"id": "pieles", "name": "Brazos desnudos", "src": "slim", "nodes": ["Barbarian_ArmLeft", "Barbarian_ArmRight"], "base": "barbarian"},
		{"id": "huesos_guerrero", "name": "Huesos con brazales", "src": "skeletons/Skeleton_Warrior", "nodes": ["Skeleton_Warrior_ArmLeft", "Skeleton_Warrior_ArmRight"], "base": "skeleton", "raza": "esqueleto"},
		{"id": "huesos_mago", "name": "Huesos de mago", "src": "skeletons/Skeleton_Mage", "nodes": ["Skeleton_Mage_ArmLeft", "Skeleton_Mage_ArmRight"], "base": "skeleton", "raza": "esqueleto"},
		{"id": "huesos_esbirro", "name": "Huesos", "src": "skeletons/Skeleton_Minion", "nodes": ["Skeleton_Minion_ArmLeft", "Skeleton_Minion_ArmRight"], "base": "skeleton", "raza": "esqueleto"},
	],
	"piernas": [
		{"id": "armadura", "name": "Grebas", "src": "slim", "nodes": ["Knight_LegLeft", "Knight_LegRight"], "base": "knight"},
		{"id": "tunica", "name": "Calzas de mago", "src": "slim", "nodes": ["Mage_LegLeft", "Mage_LegRight"], "base": "mage"},
		{"id": "jubon", "name": "Botas de cuero", "src": "slim", "nodes": ["Rogue_LegLeft", "Rogue_LegRight"], "base": "rogue"},
		{"id": "pieles", "name": "Botas de piel", "src": "slim", "nodes": ["Barbarian_LegLeft", "Barbarian_LegRight"], "base": "barbarian"},
		{"id": "huesos_guerrero", "name": "Huesos con grebas", "src": "skeletons/Skeleton_Warrior", "nodes": ["Skeleton_Warrior_LegLeft", "Skeleton_Warrior_LegRight"], "base": "skeleton", "raza": "esqueleto"},
		{"id": "huesos_mago", "name": "Huesos de mago", "src": "skeletons/Skeleton_Mage", "nodes": ["Skeleton_Mage_LegLeft", "Skeleton_Mage_LegRight"], "base": "skeleton", "raza": "esqueleto"},
		{"id": "huesos_esbirro", "name": "Huesos", "src": "skeletons/Skeleton_Minion", "nodes": ["Skeleton_Minion_LegLeft", "Skeleton_Minion_LegRight"], "base": "skeleton", "raza": "esqueleto"},
	],
	"tocado": [
		{"id": "nada", "name": "Sin tocado"},
		{"id": "yelmo", "name": "Yelmo de caballero", "src": "Knight", "nodes": ["Knight_Helmet"], "base": "knight", "cubre": true, "sin_pelo": true},
		{"id": "sombrero_mago", "name": "Sombrero de mago", "src": "Mage", "nodes": ["Mage_Hat"], "base": "mage"},
		{"id": "gorro_oso", "name": "Gorro de oso", "src": "Barbarian", "nodes": ["Barbarian_Hat"], "base": "barbarian", "cubre": true},
		{"id": "yelmo_cuernos", "name": "Yelmo vikingo", "src": "skeletons/Skeleton_Warrior", "nodes": ["Skeleton_Warrior_Helmet"], "base": "skeleton", "cubre": true},
		{"id": "capucha", "name": "Capucha", "src": "skeletons/Skeleton_Rogue", "nodes": ["Skeleton_Rogue_Hood"], "base": "skeleton", "cubre": true, "sin_pelo": true},
		{"id": "sombrero_brujo", "name": "Sombrero de brujo", "src": "skeletons/Skeleton_Mage", "nodes": ["Skeleton_Mage_Hat"], "base": "skeleton"},
		{"id": "corona", "name": "Corona", "src": "wardrobe", "nodes": ["cab_corona"]},
		{"id": "corona_hielo", "name": "Corona de hielo", "src": "wardrobe", "nodes": ["cab_corona_hielo"]},
		{"id": "astas", "name": "Astas y hojas", "src": "wardrobe", "nodes": ["cab_astas"]},
		{"id": "cuernos", "name": "Cuernos ígneos", "src": "wardrobe", "nodes": ["cab_cuernos"]},
		{"id": "paja", "name": "Sombrero de paja", "src": "wardrobe", "nodes": ["cab_paja"]},
		{"id": "tricornio", "name": "Tricornio", "src": "wardrobe", "nodes": ["cab_tricornio"]},
		{"id": "boina", "name": "Boina de juglar", "src": "wardrobe", "nodes": ["cab_boina"]},
		{"id": "gorro_arquero", "name": "Gorro de arquero", "src": "wardrobe", "nodes": ["cab_gorro_arquero"]},
		{"id": "gafas", "name": "Gafas y gorro", "src": "wardrobe", "nodes": ["cab_gafas"]},
		{"id": "cinta", "name": "Cinta", "src": "wardrobe", "nodes": ["cab_cinta"]},
	],
	"adorno": [
		{"id": "nada", "name": "Sin adorno"},
		{"id": "penacho", "name": "Penacho", "src": "wardrobe", "nodes": ["ado_penacho"]},
		{"id": "pluma", "name": "Pluma", "src": "wardrobe", "nodes": ["ado_pluma"]},
		{"id": "aureola", "name": "Aureola", "src": "wardrobe", "nodes": ["ado_aureola"]},
		{"id": "llama", "name": "Llama", "src": "wardrobe", "nodes": ["ado_llama"]},
		{"id": "copo", "name": "Copo de hielo", "src": "wardrobe", "nodes": ["ado_copo"]},
	],
	"espalda": [
		{"id": "nada", "name": "Nada"},
		{"id": "capa_corta", "name": "Capa corta", "src": "Knight", "nodes": ["Knight_Cape"], "base": "knight"},
		{"id": "capa_larga", "name": "Capa larga", "src": "wardrobe", "nodes": ["esp_capa_larga"]},
		{"id": "manto_piel", "name": "Manto de piel", "src": "wardrobe", "nodes": ["esp_manto_piel"]},
		{"id": "carcaj", "name": "Carcaj", "src": "wardrobe", "nodes": ["esp_carcaj"]},
		{"id": "mochila", "name": "Mochila de bombas", "src": "wardrobe", "nodes": ["esp_mochila"]},
		{"id": "laud", "name": "Laúd", "src": "wardrobe", "nodes": ["esp_laud"]},
		{"id": "alas", "name": "Alas", "src": "wardrobe", "nodes": ["esp_alas"]},
	],
	"hombros": [
		{"id": "nada", "name": "Sin hombreras"},
		{"id": "acero", "name": "Hombreras de acero", "src": "wardrobe", "nodes": ["hom_acero_l", "hom_acero_r"]},
		{"id": "oro", "name": "Hombreras doradas", "src": "wardrobe", "nodes": ["hom_oro_l", "hom_oro_r"]},
		{"id": "piel", "name": "Hombreras de piel", "src": "wardrobe", "nodes": ["hom_piel_l", "hom_piel_r"]},
		{"id": "pinchos", "name": "Hombreras con pinchos", "src": "wardrobe", "nodes": ["hom_pinchos_l", "hom_pinchos_r"]},
	],
	"arma": [
		{"id": "nada", "name": "Puños"},
		{"id": "espada", "name": "Espada", "src": "Knight", "nodes": ["1H_Sword"], "base": "knight"},
		{"id": "mandoble", "name": "Mandoble", "src": "Knight", "nodes": ["2H_Sword"], "base": "knight"},
		{"id": "hacha", "name": "Hacha", "src": "Barbarian", "nodes": ["1H_Axe"], "base": "barbarian"},
		{"id": "gran_hacha", "name": "Gran hacha", "src": "Barbarian", "nodes": ["2H_Axe"], "base": "barbarian"},
		{"id": "jarra", "name": "Jarra", "src": "Barbarian", "nodes": ["Mug"], "base": "barbarian"},
		{"id": "varita", "name": "Varita", "src": "Mage", "nodes": ["1H_Wand"], "base": "mage"},
		{"id": "baston", "name": "Bastón", "src": "Mage", "nodes": ["2H_Staff"], "base": "mage"},
		{"id": "ballesta", "name": "Ballesta", "src": "Rogue_KK", "nodes": ["2H_Crossbow"], "base": "rogue"},
		{"id": "ballesta_mano", "name": "Ballesta de mano", "src": "Rogue_KK", "nodes": ["1H_Crossbow"], "base": "rogue"},
		{"id": "cuchillo", "name": "Cuchillo", "src": "Rogue_KK", "nodes": ["Knife"], "base": "rogue"},
		{"id": "bomba", "name": "Bomba", "src": "Rogue_KK", "nodes": ["Throwable"], "base": "rogue"},
		{"id": "baston_hueso", "name": "Bastón de hueso", "file": "skeletons/Skeleton_Staff.gltf", "bone": "handslot.r", "base": "skeleton"},
		{"id": "hoja_hueso", "name": "Hoja oxidada", "file": "skeletons/Skeleton_Blade.gltf", "bone": "handslot.r", "base": "skeleton"},
		{"id": "hacha_hueso", "name": "Hacha oxidada", "file": "skeletons/Skeleton_Axe.gltf", "bone": "handslot.r", "base": "skeleton"},
		{"id": "ballesta_hueso", "name": "Ballesta oscura", "file": "skeletons/Skeleton_Crossbow.gltf", "bone": "handslot.r", "rot": Vector3(0, 90, 0), "pos": Vector3(-0.105, -0.01, 0), "base": "skeleton"},
	],
	"mano_izq": [
		{"id": "nada", "name": "Nada"},
		{"id": "escudo_insignia", "name": "Escudo de insignia", "src": "Knight", "nodes": ["Badge_Shield"], "base": "knight"},
		{"id": "escudo_torre", "name": "Escudo rectangular", "src": "Knight", "nodes": ["Rectangle_Shield"], "base": "knight"},
		{"id": "escudo_redondo", "name": "Escudo redondo", "src": "Knight", "nodes": ["Round_Shield"], "base": "knight"},
		{"id": "escudo_pinchos", "name": "Escudo con pinchos", "src": "Knight", "nodes": ["Spike_Shield"], "base": "knight"},
		{"id": "escudo_barbaro", "name": "Rodela de madera", "src": "Barbarian", "nodes": ["Barbarian_Round_Shield"], "base": "barbarian"},
		{"id": "espada_izq", "name": "Segunda espada", "src": "Knight", "nodes": ["1H_Sword_Offhand"], "base": "knight"},
		{"id": "hacha_izq", "name": "Segunda hacha", "src": "Barbarian", "nodes": ["1H_Axe_Offhand"], "base": "barbarian"},
		{"id": "cuchillo_izq", "name": "Segundo cuchillo", "src": "Rogue_KK", "nodes": ["Knife_Offhand"], "base": "rogue"},
		{"id": "libro", "name": "Libro", "src": "Mage", "nodes": ["Spellbook"], "base": "mage"},
		{"id": "libro_abierto", "name": "Libro abierto", "src": "Mage", "nodes": ["Spellbook_open"], "base": "mage"},
		{"id": "escudo_hueso", "name": "Escudo oxidado", "file": "skeletons/Skeleton_Shield_Small_A.gltf", "bone": "handslot.l", "base": "skeleton"},
		{"id": "escudo_hueso_grande", "name": "Escudo oxidado grande", "file": "skeletons/Skeleton_Shield_Large_A.gltf", "bone": "handslot.l", "base": "skeleton"},
	],
	"ojos": [
		{"id": "azul", "name": "Azul", "iris": "b"},
		{"id": "verde", "name": "Verde", "iris": "g"},
		{"id": "ambar", "name": "Ámbar", "iris": "a"},
		{"id": "violeta", "name": "Violeta", "iris": "v"},
		{"id": "rubi", "name": "Rubí", "iris": "r"},
	],
	"colores": [
		{"id": "original", "name": "Original"},
		{"id": "carmesi", "name": "Carmesí", "swatch": "#b3202a"},
		{"id": "azur", "name": "Azur", "swatch": "#2f62b8"},
		{"id": "bosque", "name": "Bosque", "swatch": "#2f8a3e"},
		{"id": "jade", "name": "Jade", "swatch": "#1f9a8a"},
		{"id": "noche", "name": "Noche", "swatch": "#2a2440"},
		{"id": "violeta", "name": "Violeta", "swatch": "#6a3ab0"},
		{"id": "nieve", "name": "Nieve", "swatch": "#e6eef7"},
		{"id": "oro", "name": "Oro", "swatch": "#e2b13c"},
		{"id": "ambar", "name": "Ámbar", "swatch": "#e07a1c"},
		{"id": "oliva", "name": "Oliva", "swatch": "#6b7a32"},
		{"id": "festivo", "name": "Festivo", "swatch": "#d02a86"},
		{"id": "ceniza", "name": "Ceniza", "swatch": "#3a3a3a"},
	],
}

## Aspecto de fábrica de cada personaje: silueta y colores propios.
## Lo que no se indica queda en la primera opción del hueco.
const DEFAULTS := {
	"roca": {"raza": "humano", "genero": "masculino", "cara": "caballero", "ojos": "azul", "pelo": "rubio", "torso": "armadura", "brazos": "armadura", "piernas": "armadura",
		"tocado": "yelmo", "arma": "espada", "mano_izq": "escudo_torre", "colores": "original"},
	"ascua": {"raza": "esqueleto", "genero": "masculino", "cara": "calavera_mago", "torso": "huesos_mago", "brazos": "huesos_mago", "piernas": "huesos_mago",
		"tocado": "sombrero_brujo", "arma": "baston_hueso", "colores": "original"},
	"brisa": {"raza": "humano", "genero": "femenino", "cara": "picara", "ojos": "verde", "pelo": "melena", "torso": "jubon", "brazos": "jubon", "piernas": "jubon",
		"arma": "ballesta", "colores": "original"},
	"savia": {"raza": "humano", "genero": "femenino", "cara": "maga", "ojos": "ambar", "pelo": "negro", "torso": "tunica", "brazos": "tunica", "piernas": "tunica",
		"tocado": "sombrero_mago", "arma": "varita", "mano_izq": "libro_abierto", "colores": "bosque"},
	"bruma": {"raza": "humano", "genero": "femenino", "cara": "encapuchada", "ojos": "violeta", "torso": "jubon", "brazos": "jubon", "piernas": "jubon",
		"arma": "cuchillo", "mano_izq": "cuchillo_izq", "colores": "violeta"},
	"trueno": {"raza": "esqueleto", "genero": "masculino", "cara": "craneo_guerrero", "torso": "huesos_guerrero", "brazos": "huesos_guerrero", "piernas": "huesos_guerrero",
		"tocado": "yelmo_cuernos", "colores": "original"},
	"furia": {"raza": "humano", "genero": "masculino", "cara": "barbaro", "ojos": "ambar", "pelo": "barba", "torso": "pieles", "brazos": "pieles", "piernas": "pieles",
		"tocado": "gorro_oso", "arma": "gran_hacha", "colores": "original"},
	"escarcha": {"raza": "humano", "genero": "femenino", "cara": "maga", "ojos": "violeta", "pelo": "negro", "torso": "tunica", "brazos": "tunica", "piernas": "tunica",
		"tocado": "sombrero_mago", "arma": "baston", "colores": "original"},
	"espectro": {"raza": "esqueleto", "genero": "femenino", "cara": "craneo_picaro", "torso": "huesos_picaro", "brazos": "huesos_guerrero", "piernas": "huesos_guerrero",
		"tocado": "capucha", "arma": "ballesta_hueso", "colores": "original"},
	"hueso": {"raza": "esqueleto", "genero": "masculino", "cara": "craneo_esbirro", "torso": "huesos_esbirro", "brazos": "huesos_esbirro", "piernas": "huesos_esbirro",
		"arma": "hoja_hueso", "mano_izq": "escudo_hueso", "colores": "original"},
	"aurora": {"raza": "humano", "genero": "femenino", "cara": "dama", "ojos": "ambar", "pelo": "rubio", "torso": "armadura", "brazos": "armadura", "piernas": "armadura",
		"tocado": "yelmo", "arma": "mandoble", "colores": "oro"},
	"jilguero": {"raza": "humano", "genero": "masculino", "cara": "mago", "ojos": "azul", "pelo": "melena", "torso": "jubon", "brazos": "jubon", "piernas": "jubon",
		"arma": "cuchillo", "colores": "azur"},
}

## Proporciones propias (escala total y de huesos) para que cada uno tenga otra silueta.
const BUILD := {
	"roca": {"scale": 1.05, "bones": {"chest": Vector3(1.12, 1.0, 1.08)}},
	"furia": {"scale": 1.08, "bones": {"chest": Vector3(1.16, 1.02, 1.1), "upperarm.l": Vector3(1.0, 1.12, 1.12), "upperarm.r": Vector3(1.0, 1.12, 1.12)}},
	"aurora": {"scale": 1.02, "bones": {}},
	"bruma": {"scale": 0.96, "bones": {}},
	"jilguero": {"scale": 0.96, "bones": {}},
	"brisa": {"scale": 0.98, "bones": {}},
	"trueno": {"scale": 1.0, "bones": {"upperarm.l": Vector3(1.0, 1.08, 1.08), "upperarm.r": Vector3(1.0, 1.08, 1.08)}},
	"hueso": {"scale": 0.94, "bones": {}},
}

## Proporciones según el género (se combinan con las de cada personaje).
const GENDER_BUILD := {
	"femenino": {"scale": 0.97, "bones": {}},
}

## Escala total y de huesos combinando personaje y género.
## Proporciones comunes a todos: cabeza algo menor y piernas más largas que el
## KayKit original (estilo intermedio, no chibi). Las piernas crecen escalando el
## muslo de forma uniforme (sin deformar al doblar la rodilla); el pie se compensa.
const LEG := 2.0
const SPINE := 1.1
const COMMON_BUILD := {"spine": Vector3.ONE * SPINE, "head": Vector3.ONE * 0.8 / SPINE,
	"upperarm.l": Vector3.ONE / SPINE, "upperarm.r": Vector3.ONE / SPINE}
## Huesos que se separan de su padre para alargar el muslo.
const COMMON_STRETCH := {"lowerleg.l": LEG, "lowerleg.r": LEG}
## Altura de la cadera en el esqueleto común (para subirla al alargar las piernas).
const THIGH := 0.227

static func build_for(cls: String, look: Dictionary) -> Dictionary:
	var a: Dictionary = BUILD.get(cls, {})
	var g: Dictionary = GENDER_BUILD.get(look.get("genero", ""), {})
	var bones := {}
	for src in [COMMON_BUILD, a.get("bones", {}), g.get("bones", {})]:
		for b in src:
			bones[b] = bones.get(b, Vector3.ONE) * src[b]
	return {"scale": float(a.get("scale", 1.0)) * float(g.get("scale", 1.0)), "bones": bones, "lift": THIGH * (LEG - 1.0), "stretch": COMMON_STRETCH}

## Altura de la coronilla sobre el hueso de la cabeza (sin tocado), para los adornos.
const HEAD_TOP := 1.04
## Tamaño de los cráneos respecto a una cabeza humana.
const SKULL_FIT := 0.86
## Textura original de cada paleta base.
const BASE_TEX := {"knight": "knight_texture.png", "mage": "mage_texture.png", "rogue": "rogue_texture.png",
	"barbarian": "barbarian_texture.png", "skeleton": "skeletons/skeleton_texture.png"}

const SAVE_PATH := "user://vestuario.json"

static var _loadouts := {}
static var _loaded := false

static func item(slot: String, id: String) -> Dictionary:
	for it in ITEMS[slot]:
		if it.id == id:
			return it
	return ITEMS[slot][0]

static func get_loadout(cls: String) -> Dictionary:
	_load()
	return merged(DEFAULTS.get(cls, {}), _loadouts.get(cls, {}))

## Completa un vestuario parcial: huecos que falten = primera opción; ids desconocidos se ignoran.
static func merged(base_look: Dictionary, over: Dictionary = {}) -> Dictionary:
	var d := {}
	for s in SLOTS:
		d[s] = ITEMS[s][0].id
		for src in [base_look, over]:
			if src.has(s) and _exists(s, String(src[s])):
				d[s] = String(src[s])

	# piezas que no casan con la raza o el género elegidos -> primera que sí case
	for s in SLOTS:
		if not compatible(s, item(s, d[s]), d):
			for it in ITEMS[s]:
				if compatible(s, it, d):
					d[s] = it.id
					break
	return d

static func compatible(_slot: String, it: Dictionary, look: Dictionary) -> bool:
	for tag in ["raza", "genero"]:
		if it.has(tag) and look.has(tag) and it[tag] != look[tag]:
			return false
	return true

static func _exists(slot: String, id: String) -> bool:
	for it in ITEMS[slot]:
		if it.id == id:
			return true
	return false

static func set_piece(cls: String, slot: String, id: String) -> void:
	_load()
	if not _loadouts.has(cls):
		_loadouts[cls] = {}
	_loadouts[cls][slot] = id
	_save()

static func reset(cls: String) -> void:
	_load()
	_loadouts.erase(cls)
	_save()

## Pasa a la pieza anterior/siguiente de un hueco.
static func cycle(cls: String, slot: String, step: int) -> String:
	var cur: String = get_loadout(cls)[slot]
	var list: Array = ITEMS[slot]
	var idx := 0
	for i in list.size():
		if list[i].id == cur:
			idx = i
	var look := get_loadout(cls)
	var nid := cur
	for k in range(1, list.size() + 1):
		var cand: Dictionary = list[posmod(idx + step * k, list.size())]
		if compatible(slot, cand, look):
			nid = cand.id
			break
	look[slot] = nid
	_store(cls, merged(look))
	return nid

static func _store(cls: String, look: Dictionary) -> void:
	_load()
	_loadouts[cls] = look
	_save()

static func randomize_look(cls: String) -> void:
	var look := {}
	for s in SLOTS:
		var options: Array = ITEMS[s].filter(func(it): return compatible(s, it, look))
		look[s] = options[randi() % options.size()].id
	_store(cls, merged(look))

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_loadouts = parsed

static func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_loadouts))
