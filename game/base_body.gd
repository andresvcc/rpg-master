# Cuerpo base esculpido (assets/base/base_<g>.glb, tools/blender/build_base.py) montado
# sobre el esqueleto común de KayKit, con su ropa a medida (assets/base/ropa_<g>.glb,
# tools/blender/build_base_ropa.py) y armas/escudos de KayKit en las manos.
extends RefCounted

const RestFit := preload("res://game/rest_fit.gd")

static var _cache := {}
const WEAPON_SCALE := 0.72

static func _scene(path: String) -> Node:
	if not _cache.has(path):
		_cache[path] = (load(path) as PackedScene).instantiate()
	return _cache[path]

## Colores de cada "papel" de material de la ropa.
const ROLE_DEFAULT := {"tela": Color(0.62, 0.18, 0.2), "tela2": Color(0.25, 0.25, 0.35), "cuero": Color(0.42, 0.26, 0.16),
	"metal": Color(0.72, 0.74, 0.78), "pelo": Color(0.9, 0.7, 0.35), "adorno": Color(0.92, 0.75, 0.25), "piel": Color(0.96, 0.78, 0.65),
	"piel_animal": Color(0.5, 0.38, 0.25),
	"cristal": Color(0.7, 0.9, 1.0), "cuerno": Color(0.35, 0.12, 0.1), "hoja": Color(0.3, 0.6, 0.25), "paja": Color(0.9, 0.78, 0.45),
	"hueso": Color(0.93, 0.9, 0.8), "hueco": Color(0.08, 0.06, 0.08), "brillo": Color(1.0, 0.85, 0.2), "diente": Color(0.95, 0.93, 0.85),
	"sombra": Color(0.62, 0.57, 0.5)}

## Viste el esqueleto sk (de KayKit, sin mallas). g = "m" o "f".
## pieces: nombres de piezas de ropa_<g>.glb (sin sufijo). colors: papel -> Color.
## weapons: [[archivo KayKit, nodo]] que se enganchan donde los tenía KayKit.
static func dress(sk: Skeleton3D, g: String, pieces: Array, colors: Dictionary, weapons: Array, outline_fn: Callable = Callable(), iris: Array = [], face := true) -> Array:
	var made := []
	var base := _scene("res://assets/base/base_%s.glb" % g)
	var bsk: Skeleton3D = base.find_child("Skeleton3D", true, false)
	var srcs := [base.find_child("cuerpo_base_" + g, true, false), base.find_child("cara_anime_" + g, true, false) if face else null]
	var ropa := _scene("res://assets/base/ropa_%s.glb" % g)
	for p in pieces:
		var n: Node = ropa.find_child(String(p) + "_" + g, true, false)
		if n == null:
			push_warning("base: falta la pieza " + String(p))
			continue
		srcs.append(n)
	# la ropa se exportó desde otra importación del esqueleto: sus poses de enlace se
	# cambian por las del cuerpo (mismo hueso, mismo espacio de malla) para que encaje exacta
	var body_skin: Skin = srcs[0].skin
	var bind := {}
	for i in body_skin.get_bind_count():
		bind[body_skin.get_bind_name(i)] = body_skin.get_bind_pose(i)
	for src in srcs:
		if src == null:
			continue
		var m := MeshInstance3D.new()
		m.name = src.name
		m.mesh = src.mesh
		m.skin = _fixed_skin(src.skin, bind) if src != srcs[0] else src.skin
		sk.add_child(m)
		m.skeleton = NodePath("..")
		if src == srcs[0] and OS.get_environment("NOBODY") != "":
			m.visible = false
		var is_face: bool = String(src.name).begins_with("cara_anime")
		if is_face and not iris.is_empty():
			for si in m.mesh.get_surface_count():
				var sm := m.mesh.surface_get_material(si)
				var nm := String(sm.resource_name) if sm != null else ""
				if nm == "iris" or nm == "iris_d":
					var mm: StandardMaterial3D = (sm as StandardMaterial3D).duplicate() if sm is StandardMaterial3D else StandardMaterial3D.new()
					mm.albedo_color = iris[0] if nm == "iris" else iris[1]
					m.set_surface_override_material(si, mm)
		if not is_face:
			var role := _role(src.mesh)
			var col: Color = colors.get(role, ROLE_DEFAULT.get(role, Color.WHITE))
			m.material_override = _mat(col, role)
			if outline_fn.is_valid():
				outline_fn.call(m)
		made.append(m)
	# el cuerpo nuevo: cada hueso a la distancia de su padre que tiene en la base
	var rf = RestFit.new()
	rf.hand_twist = 0.0       # mano en bola: no hace falta girarla
	for i in bsk.get_bone_count():
		var bn := bsk.get_bone_name(i)
		var j := sk.find_bone(bn)
		if j >= 0:
			rf.rest_pos[bn] = bsk.get_bone_rest(i).origin
			rf.kk_rest[bn] = sk.get_bone_rest(j).origin
	rf.hip_ratio = rf.rest_pos["hips"].y / rf.kk_rest["hips"].y
	sk.add_child(rf)
	for w in weapons:
		var wm: Node3D
		if String(w[0]).begins_with("file:"):
			wm = _weapon_file(sk, String(w[0]).substr(5), String(w[1]), w[2], w[3])
		else:
			wm = _weapon(sk, String(w[0]), String(w[1]))
		if wm != null:
			made.append(wm)
	return made

static var _skins := {}
static func _fixed_skin(sk: Skin, bind: Dictionary) -> Skin:
	if _skins.has(sk):
		return _skins[sk]
	var n: Skin = sk.duplicate()
	for i in n.get_bind_count():
		var bn := n.get_bind_name(i)
		if bind.has(bn):
			n.set_bind_pose(i, bind[bn])
	_skins[sk] = n
	return n

static func _role(mesh: Mesh) -> String:
	var m := mesh.surface_get_material(0)
	if m == null:
		return "piel"
	var nm := String(m.resource_name)
	return nm if ROLE_DEFAULT.has(nm) else "piel"

static var _mats := {}
static func _mat(c: Color, role: String) -> StandardMaterial3D:
	var key := "%s%s" % [role, c.to_html()]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED if role != "metal" else BaseMaterial3D.SPECULAR_TOON
		m.roughness = 1.0 if role != "metal" else 0.4
		m.metallic = 0.0 if role != "metal" else 0.35
		if role == "brillo":
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = 1.5
		if role == "cristal":
			m.emission_enabled = true
			m.emission = c * 0.4
		_mats[key] = m
	return _mats[key]

## Arma suelta (.gltf de los esqueletos) enganchada a un hueso.
static func _weapon_file(sk: Skeleton3D, file: String, bone: String, rot: Vector3, pos: Vector3) -> Node3D:
	var wn: Node3D = (load("res://assets/characters/" + file) as PackedScene).instantiate()
	wn.rotation_degrees = rot
	wn.position = pos
	var holder := Node3D.new()
	holder.scale = Vector3.ONE * WEAPON_SCALE
	holder.add_child(wn)
	_attach(sk, bone).add_child(holder)
	return holder

static func _attach(sk: Skeleton3D, bone: String) -> BoneAttachment3D:
	for c in sk.get_children():
		if c is BoneAttachment3D and String(c.bone_name) == bone:
			return c
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	sk.add_child(att)
	return att

## Arma o escudo de un modelo KayKit, en la misma posición respecto a su hueso.
static func _weapon(sk: Skeleton3D, file: String, node: String) -> MeshInstance3D:
	var tpl := _scene("res://assets/characters/%s.glb" % file)
	var src: MeshInstance3D = tpl.find_child(node, true, false)
	if src == null:
		push_warning("base: falta el arma " + node)
		return null
	var xf := Transform3D()
	var p: Node = src
	var bone := ""
	while p != null:
		if p is BoneAttachment3D:
			bone = String((p as BoneAttachment3D).bone_name)
			break
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	# las armas de KayKit son para cuerpos más anchos: algo más pequeñas
	mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * WEAPON_SCALE), Vector3.ZERO) * xf
	var att: BoneAttachment3D = null
	for c in sk.get_children():
		if c is BoneAttachment3D and String(c.bone_name) == bone:
			att = c
	if att == null:
		att = BoneAttachment3D.new()
		att.bone_name = bone
		sk.add_child(att)
	att.add_child(mi)
	return mi

# --- vestuario: cada pieza del catálogo (game/wardrobe.gd) en su versión a medida ---------
## Pelo: piezas y color.
const HAIR := {
	"rubio": [["pelo_corto"], Color(0.98, 0.8, 0.42)],
	"negro": [["pelo_corto"], Color(0.16, 0.14, 0.2)],
	"melena": [["pelo_melena"], Color(0.78, 0.3, 0.14)],
	"barba": [["pelo_puntas"], Color(0.62, 0.6, 0.58)],
	"cresta": [["pelo_puntas"], Color(0.85, 0.25, 0.2)],
	"coleta": [["pelo_corto", "pelo_coleta_cola"], Color(0.45, 0.26, 0.14)],
	"mono": [["pelo_corto", "pelo_coleta_cola"], Color(0.2, 0.16, 0.22)],
	"trenzas": [["pelo_melena"], Color(0.95, 0.85, 0.6)],
}
const TORSO := {
	"huesos_guerrero": ["costillas", "peto", "faldar", "hombrera_l", "hombrera_r"],
	"huesos_mago": ["costillas", "falda_larga", "cinturon"],
	"huesos_picaro": ["costillas", "chaleco", "cinturon", "falda_corta"],
	"huesos_esbirro": ["costillas", "cinturon", "falda_corta"],
	"armadura": ["camisa_larga", "peto", "hombrera_l", "hombrera_r", "faldar"],
	"tunica": ["camisa_larga", "falda_larga", "cinturon"],
	"jubon": ["camisa_larga", "falda_corta", "cinturon"],
	"pieles": ["chaleco", "cinturon"],
}
const ARMS := {"huesos_guerrero": ["brazales"], "armadura": ["brazales", "guantes"], "tunica": [], "jubon": ["guantes"], "pieles": ["brazales"]}
const LEGS := {"huesos_guerrero": ["grebas"], "huesos_mago": [], "huesos_esbirro": [], "armadura": ["pantalon", "grebas"], "tunica": ["botas"], "jubon": ["pantalon", "botas"], "pieles": ["pantalon", "botas"]}
## Tocados: piezas y si tapan el pelo. Todos están hechos a medida de la cabeza base.
const MAGO := ["sombrero_mago_ala", "sombrero_mago_copa", "sombrero_mago_cinta"]
const HATS := {
	"yelmo": [["yelmo", "yelmo_cresta"], true],
	"yelmo_cuernos": [["yelmo", "yelmo_vikingo"], true],
	"capucha": [["capucha"], true],
	"gorro_oso": [["gorro_oso"], true],
	"sombrero_mago": [MAGO, false],
	"sombrero_brujo": [["sombrero_brujo_ala", "sombrero_brujo_copa", "sombrero_brujo_cinta"], false],
	"corona": [["toc_corona"], false],
	"corona_hielo": [["toc_corona_hielo"], false],
	"astas": [["toc_astas", "toc_astas_hojas"], false],
	"cuernos": [["toc_cuernos"], false],
	"paja": [["toc_paja", "toc_paja_cinta"], false],
	"tricornio": [["toc_tricornio"], false],
	"boina": [["toc_boina"], false],
	"gorro_arquero": [["toc_arquero_gorro", "toc_arquero_ala", "toc_arquero_pluma"], false],
	"gafas": [["toc_gafas"], false],
	"cinta": [["toc_cinta"], false],
}
## Esqueletos: la misma base con piel de hueso y cara de calavera.
const SKULL := ["calavera_hueco", "calavera_brillo", "calavera_sombra", "calavera_diente"]
const BONE := Color(0.93, 0.9, 0.8)
## Colores de la ropa según la paleta elegida (tela, tela2, cuero, metal, adorno).
const PRESETS := {
	"original": {},
	"carmesi": {"tela": Color(0.7, 0.13, 0.17), "tela2": Color(0.3, 0.12, 0.14)},
	"azur": {"tela": Color(0.2, 0.4, 0.75), "tela2": Color(0.18, 0.22, 0.4)},
	"bosque": {"tela": Color(0.2, 0.5, 0.25), "tela2": Color(0.25, 0.2, 0.14)},
	"jade": {"tela": Color(0.12, 0.6, 0.54), "tela2": Color(0.14, 0.28, 0.3)},
	"noche": {"tela": Color(0.2, 0.17, 0.32), "tela2": Color(0.12, 0.11, 0.18)},
	"violeta": {"tela": Color(0.45, 0.25, 0.7), "tela2": Color(0.22, 0.16, 0.3)},
	"nieve": {"tela": Color(0.9, 0.93, 0.97), "tela2": Color(0.55, 0.62, 0.72)},
	"oro": {"tela": Color(0.9, 0.7, 0.25), "tela2": Color(0.45, 0.32, 0.15), "metal": Color(0.95, 0.78, 0.35)},
	"ambar": {"tela": Color(0.88, 0.5, 0.12), "tela2": Color(0.35, 0.22, 0.12)},
	"oliva": {"tela": Color(0.45, 0.5, 0.22), "tela2": Color(0.28, 0.26, 0.16)},
	"festivo": {"tela": Color(0.82, 0.18, 0.53), "tela2": Color(0.95, 0.8, 0.25)},
	"ceniza": {"tela": Color(0.25, 0.25, 0.25), "tela2": Color(0.15, 0.15, 0.15)},
}
## Colores "original" de cada traje (lo que llevaban en KayKit).
const ORIGINAL := {
	"huesos_guerrero": {"tela": Color(0.55, 0.15, 0.18), "metal": Color(0.55, 0.56, 0.6)},
	"huesos_mago": {"tela": Color(0.5, 0.14, 0.26), "tela2": Color(0.3, 0.12, 0.18)},
	"huesos_picaro": {"tela": Color(0.42, 0.36, 0.3), "tela2": Color(0.3, 0.22, 0.16)},
	"huesos_esbirro": {"tela": Color(0.72, 0.42, 0.2)},
	"armadura": {"tela": Color(0.2, 0.3, 0.6), "tela2": Color(0.3, 0.3, 0.38)},
	"tunica": {"tela": Color(0.38, 0.27, 0.62), "tela2": Color(0.25, 0.2, 0.35)},
	"jubon": {"tela": Color(0.22, 0.48, 0.28), "tela2": Color(0.3, 0.23, 0.16)},
	"pieles": {"tela": Color(0.3, 0.42, 0.6), "tela2": Color(0.42, 0.3, 0.2)},
}
const IRIS := {"b": [Color(0.33, 0.7, 0.94), Color(0.11, 0.3, 0.6)], "g": [Color(0.4, 0.8, 0.4), Color(0.12, 0.4, 0.15)],
	"a": [Color(0.95, 0.68, 0.25), Color(0.55, 0.3, 0.08)], "v": [Color(0.7, 0.45, 0.95), Color(0.35, 0.15, 0.6)],
	"r": [Color(0.95, 0.3, 0.35), Color(0.5, 0.08, 0.12)]}

## ¿Este vestuario se monta sobre la base esculpida? (humanos y esqueletos)
static func uses_base(_look: Dictionary) -> bool:
	return true

## Traduce un vestuario del catálogo a piezas de la base.
static func from_loadout(look: Dictionary, items: Callable) -> Dictionary:
	var g := "f" if String(look.get("genero", "")) == "femenino" else "m"
	var pieces: Array = []
	var colors: Dictionary = {}
	var toc := String(look.get("tocado", ""))
	if String(look.get("cara", "")) == "encapuchada" and not HATS.has(toc):
		toc = "capucha"      # esa cara llevaba la capucha puesta
	var hat: Array = HATS.get(toc, [[], false])
	var torso := String(look.get("torso", "jubon"))
	pieces.append_array(TORSO.get(torso, TORSO.jubon))
	pieces.append_array(ARMS.get(String(look.get("brazos", "")), []))
	pieces.append_array(LEGS.get(String(look.get("piernas", "")), ["pantalon", "botas"]))
	pieces.append_array(hat[0])
	var skull := String(look.get("raza", "")) == "esqueleto"
	var hair: Array = HAIR.get(String(look.get("pelo", "")), [[], Color.WHITE])
	if not hat[1] and not skull:
		pieces.append_array(hair[0])
	if skull:
		pieces.append_array(SKULL)
		colors["piel"] = BONE
		if "costillas" not in pieces:
			pieces.append("costillas")
	colors["pelo"] = hair[1]
	colors.merge(ORIGINAL.get(torso, {}), true)
	colors.merge(PRESETS.get(String(look.get("colores", "original")), {}), true)
	if toc == "gorro_oso":
		colors["tela2"] = Color(0.42, 0.3, 0.2)
	var weapons := []
	for slot in ["arma", "mano_izq"]:
		var it: Dictionary = items.call(slot, String(look.get(slot, "nada")))
		if it.has("src") and it.has("nodes"):
			for n in it.nodes:
				weapons.append([String(it.src), String(n)])
		elif it.has("file"):
			weapons.append(["file:" + String(it.file), String(it.bone), it.get("rot", Vector3.ZERO), it.get("pos", Vector3.ZERO)])
	var iris: Array = IRIS.get(String(items.call("ojos", String(look.get("ojos", "azul"))).get("iris", "b")), IRIS.b)
	if skull:
		colors["brillo"] = iris[0].lerp(Color(1, 0.9, 0.3), 0.5)
	return {"g": g, "pieces": pieces, "colors": colors, "weapons": weapons, "iris": iris, "face": not skull}
