# Personaje 3D animado (modelos CC0 de KayKit: "Character Pack: Adventurers"
# y "Character Pack: Skeletons", que comparten esqueleto y animaciones).
# Expone la misma interfaz que usaba el paper-doll (play, walking, die,
# impulse_squash...) para que la batalla no tenga que cambiar.
extends Node3D

const Props := preload("res://game/props.gd")
const Wardrobe := preload("res://game/wardrobe.gd")
const BoneScaler := preload("res://game/bone_scaler.gd")
const BaseBody := preload("res://game/base_body.gd")

## Animaciones de cada clase. El aspecto (cuerpo, pelo, ropa, armas, colores) lo
## decide el vestuario (game/wardrobe.gd): todos los personajes se montan sobre un
## esqueleto común de KayKit y se visten con piezas intercambiables.
const MODELS := {
	"roca": {"idle": "Idle", "melee": "1H_Melee_Attack_Chop", "cast": "Block_Attack", "shoot": "1H_Melee_Attack_Slice_Horizontal", "buff": "Block"},
	"ascua": {
		"idle": "Idle", "melee": "2H_Melee_Attack_Stab", "cast": "Spellcast_Shoot", "shoot": "Spellcast_Shoot", "buff": "Spellcast_Raise"},
	"brisa": {"idle": "Idle", "melee": "Unarmed_Melee_Attack_Kick", "cast": "2H_Ranged_Shoot", "shoot": "2H_Ranged_Shoot", "buff": "Dodge_Backward"},
	"savia": {"idle": "Idle", "melee": "1H_Melee_Attack_Stab", "cast": "Spellcast_Shoot", "shoot": "Spellcast_Shoot", "buff": "Spellcast_Raise"},
	"bruma": {"idle": "Idle", "melee": "Dualwield_Melee_Attack_Stab", "cast": "Dualwield_Melee_Attack_Slice", "shoot": "Throw", "buff": "Dodge_Forward"},
	"trueno": {"idle": "Unarmed_Idle", "melee": "Unarmed_Melee_Attack_Punch_A", "cast": "Unarmed_Melee_Attack_Kick", "shoot": "Unarmed_Melee_Attack_Punch_B", "buff": "Cheer"},
	"furia": {"idle": "2H_Melee_Idle", "melee": "2H_Melee_Attack_Chop", "cast": "2H_Melee_Attack_Spin", "shoot": "Throw", "buff": "Cheer"},
	"escarcha": {"idle": "Idle", "melee": "2H_Melee_Attack_Stab", "cast": "Spellcast_Shoot", "shoot": "Spellcast_Shoot", "buff": "Spellcast_Raise"},
	"espectro": {
		"idle": "Idle", "melee": "Unarmed_Melee_Attack_Kick", "cast": "1H_Ranged_Shoot", "shoot": "1H_Ranged_Shoot", "buff": "1H_Ranged_Aiming"},
	"hueso": {
		"idle": "Idle", "melee": "1H_Melee_Attack_Chop", "cast": "Spellcast_Raise", "shoot": "Throw", "buff": "Block"},
	"aurora": {"idle": "2H_Melee_Idle", "melee": "2H_Melee_Attack_Chop", "cast": "2H_Melee_Attack_Slice", "shoot": "Spellcast_Shoot", "buff": "Spellcast_Raise"},
	"jilguero": {"idle": "Idle", "melee": "1H_Melee_Attack_Stab", "cast": "Cheer", "shoot": "Throw", "buff": "Cheer"},
}
const KK_SCALE := 0.72
const KK_BUST_Y := 1.29
## Altura del centro de la cabeza de la base esculpida (unidades del esqueleto).
const BASE_BUST_Y := 1.55
## La base esculpida es algo más baja que los esqueletos de KayKit alargados.
const BASE_SCALE := 1.2
## Nombres de las animaciones comunes según el formato del modelo.
const COMMON := {
	"fbx": {"run": "Run", "run_weapon": "Run_Weapon", "idle": "Idle", "hit": "RecieveHit", "death": "Death"},
	"glb": {"run": "Running_A", "run_weapon": "Running_A", "idle": "Idle", "hit": "Hit_A", "death": "Death_A"},
}
const LOOPING := ["Idle", "Idle_Weapon", "Idle_Attacking", "Attacking_Idle", "Walk", "Run", "Run_Weapon", "Run_Holding",
	"2H_Melee_Idle", "Unarmed_Idle", "Running_A", "Running_B", "Walking_A"]

static var _scene_cache := {}
static var _mat_cache := {}
static var _lib_cache := {}
static var _tpl_cache := {}

var cls := "roca"
var dead := false
var walking := false:
	set(v):
		if v == walking:
			return
		walking = v
		if not dead and _oneshot == "":
			_loop_anim()

var model: Node3D
var ap: AnimationPlayer
var info: Dictionary
var fmt := "fbx"
var yaw_target := 0.0
var _oneshot := ""
var _squash := 0.0
var _squash_v := 0.0
var loadout := {}
var base := "knight"
var body_scale := 1.0
## Humanos: cuerpo base esculpido con ropa a medida (game/base_body.gd).
var on_base := false

## Esqueleto común (con todas las animaciones de KayKit); sus mallas se quitan.
const RIG_FILE := "res://assets/characters/Barbarian.glb"

func setup(class_id: String, outline := true, look := {}) -> void:
	cls = class_id
	info = MODELS[cls]
	fmt = "glb"
	loadout = Wardrobe.merged(look) if not look.is_empty() else Wardrobe.get_loadout(cls)
	base = String(Wardrobe.item("torso", loadout.torso).get("base", "knight"))
	var build := Wardrobe.build_for(cls, loadout)
	body_scale = float(build.scale)
	on_base = BaseBody.uses_base(loadout)
	if on_base:
		body_scale *= BASE_SCALE
	if not _scene_cache.has(RIG_FILE):
		_scene_cache[RIG_FILE] = load(RIG_FILE)
	model = _scene_cache[RIG_FILE].instantiate()
	model.scale = Vector3.ONE * KK_SCALE * body_scale
	add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		mi.get_parent().remove_child(mi)
		mi.free()
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if on_base:
		_dress_base(sk, outline)
	else:
		_dress(sk, outline)
	var bones: Dictionary = build.bones
	if not bones.is_empty() and not on_base:
		var bs = BoneScaler.new()
		bs.scales = bones
		bs.lift = float(build.get("lift", 0.0))
		bs.stretch = build.get("stretch", {})
		sk.add_child(bs)
	ap = model.find_child("AnimationPlayer", true, false)
	for a in ap.get_animation_list():
		var anim := ap.get_animation(a)
		var short := _short(String(a))
		anim.loop_mode = Animation.LOOP_LINEAR if short in LOOPING else Animation.LOOP_NONE
	ap.animation_finished.connect(_on_anim_finished)
	_loop_anim()
	# desfase para que no respiren todos a la vez
	ap.seek(randf() * 1.5, true)

func _anim_name(short: String) -> String:
	return "CharacterArmature|" + short if fmt == "fbx" else short

func _short(full: String) -> String:
	return full.get_slice("|", 1) if "|" in full else full

func _common(k: String) -> String:
	return String(COMMON[fmt][k])

func _has(short: String) -> bool:
	return ap.has_animation(_anim_name(short))

func _loop_anim() -> void:
	var short: String = _common("run_weapon") if walking else String(info.idle)
	if not _has(short):
		short = _common("run") if walking else _common("idle")
	ap.play(_anim_name(short), 0.15)

## Animaciones de la batalla: cast, melee, shoot, buff, hit.
func play(name: String) -> void:
	if dead:
		return
	var short := ""
	match name:
		"hit":
			short = _common("hit")
		_:
			short = String(info.get(name, info.cast))
	if not _has(short):
		return
	_oneshot = short
	ap.play(_anim_name(short), 0.08, 1.25 if name != "hit" else 1.4)
	if name == "hit":
		impulse_squash(5.0)

func _on_anim_finished(anim_name: StringName) -> void:
	if dead:
		return
	if _short(String(anim_name)) == _oneshot:
		_oneshot = ""
		_loop_anim()

func die() -> void:
	dead = true
	_oneshot = _common("death")
	ap.play(_anim_name(_oneshot), 0.1)

## Invisibilidad: 0 = normal, 1 = oculto del todo.
## Los materiales se comparten entre unidades, así que se duplican la primera vez.
var _ghost_mats := []
var _ghost := 0.0
func set_ghost(amount: float) -> void:
	if _ghost_mats.is_empty():
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var m: StandardMaterial3D = (mi as MeshInstance3D).material_override
			if m == null:
				# malla con un material por superficie (la cara anime, armas sin paleta)
				for si in (mi as MeshInstance3D).mesh.get_surface_count():
					var sm = (mi as MeshInstance3D).get_active_material(si)
					if sm is StandardMaterial3D:
						var sd: StandardMaterial3D = sm.duplicate()
						sd.set_meta("outline", sd.next_pass)
						(mi as MeshInstance3D).set_surface_override_material(si, sd)
						_ghost_mats.append(sd)
				continue
			var d: StandardMaterial3D = m.duplicate()
			d.set_meta("outline", d.next_pass)
			(mi as MeshInstance3D).material_override = d
			_ghost_mats.append(d)
	var tw := create_tween()
	tw.tween_method(_apply_ghost, _ghost, amount, 0.35)

func _apply_ghost(a: float) -> void:
	_ghost = a
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if a > 0.01 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for d in _ghost_mats:
		d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if a > 0.01 else BaseMaterial3D.TRANSPARENCY_DISABLED
		d.albedo_color.a = 1.0 - a
		d.next_pass = null if a > 0.01 else d.get_meta("outline")

func impulse_squash(v: float) -> void:
	_squash_v += v

## Compatibilidad con el paper-doll: el giro real lo hace face_dir.
func set_facing(_f: float) -> void:
	pass

func face_dir(dir: Vector3, instant := false) -> void:
	if Vector2(dir.x, dir.z).length() < 0.01:
		return
	yaw_target = atan2(dir.x, dir.z)
	if instant:
		model.rotation.y = yaw_target

func _process(dt: float) -> void:
	if model == null:
		return
	# giro suave por el camino más corto
	var d := wrapf(yaw_target - model.rotation.y, -PI, PI)
	model.rotation.y += d * minf(1.0, dt * 12.0)
	# muelle de squash & stretch para dar peso a los impactos
	_squash_v += (0.0 - _squash) * 220.0 * dt
	_squash_v *= exp(-9.0 * dt)
	_squash += _squash_v * dt
	var s := clampf(_squash, -0.3, 0.3) * 0.5
	var k := KK_SCALE * body_scale
	model.scale = Vector3(k * (1.0 + s * 0.6), k * (1.0 - s), k * (1.0 + s * 0.6))

func _apply_materials(n: Node, outline: bool, file: String) -> void:
	if n is MeshInstance3D:
		# el grosor del contorno va en unidades de la malla: se compensa la escala del FBX
		var xf := Transform3D()
		var p: Node = n
		while p != null and p != self:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var gs: float = xf.basis.get_scale().x
		var grow := 0.021 / maxf(gs, 0.0001)
		var key := file + ("o%.4f" % grow if outline else "")
		if not _mat_cache.has(key):
			var m := StandardMaterial3D.new()
			m.albedo_texture = load(file)
			# texturas de paleta: sin filtrado, cada zona de color queda nítida
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			# luz de borde: separa la silueta del suelo
			m.rim_enabled = false
			m.rim = 0.12
			m.rim_tint = 0.3
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			m.roughness = 1.0
			if outline:
				m.next_pass = Props.outline_mat(grow)
			_mat_cache[key] = m
		n.material_override = _mat_cache[key]
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in n.get_children():
		_apply_materials(c, outline, file)

# --- vestuario -----------------------------------------------------------------
## Cuerpo base esculpido: piezas a medida, colores de la paleta y armas de KayKit.
func _dress_base(sk: Skeleton3D, outline: bool) -> void:
	var bb := BaseBody.from_loadout(loadout, Wardrobe.item)
	var made: Array = BaseBody.dress(sk, bb.g, bb.pieces, bb.colors, bb.weapons, Callable(), bb.iris, bb.face)
	var k := KK_SCALE * body_scale
	for n in made:
		if n is MeshInstance3D and (n as MeshInstance3D).skin != null:
			var mi := n as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if outline and mi.material_override is StandardMaterial3D and not String(mi.name).begins_with("cara_anime"):
				var key := "base%s%.3f" % [mi.material_override.get_instance_id(), k]
				if not _mat_cache.has(key):
					var m: StandardMaterial3D = mi.material_override.duplicate()
					m.next_pass = Props.outline_mat(0.021 / k)
					_mat_cache[key] = m
				mi.material_override = _mat_cache[key]
	# armas: con la textura de su paleta, como en el vestuario de KayKit
	for slot in ["arma", "mano_izq"]:
		var it: Dictionary = Wardrobe.item(slot, loadout[slot])
		if not (it.has("src") or it.has("file")):
			continue
		var tex := _item_tex(it)
		for n in made:
			if n is Node3D and not (n is MeshInstance3D and (n as MeshInstance3D).skin != null) and not n.has_meta("dressed"):
				n.set_meta("dressed", true)
				_apply_materials(n, outline, tex)
				if it.has("src"):
					break

## Textura de una pieza según su paleta base y los colores elegidos.
func _item_tex(it: Dictionary) -> String:
	var preset: String = loadout.colores
	if not it.has("base"):
		if preset == "original":
			return "res://assets/wardrobe/colors/wardrobe_%s_original.png" % base
		return "res://assets/wardrobe/colors/wardrobe_%s.png" % preset
	# ropa humana en un esqueleto: la piel se vuelve hueso
	var bone_skin: bool = loadout.get("raza", "") == "esqueleto" and it.base != "skeleton"
	if preset == "original" and not bone_skin:
		return "res://assets/characters/" + String(Wardrobe.BASE_TEX[it.base])
	return "res://assets/wardrobe/colors/%s_%s%s.png" % [it.base, preset, "_esq" if bone_skin else ""]

static func _template(path: String) -> Node:
	if not _tpl_cache.has(path):
		_tpl_cache[path] = (load(path) as PackedScene).instantiate()
	return _tpl_cache[path]

## Monta el cuerpo y engancha al esqueleto las piezas del vestuario elegido.
func _dress(sk: Skeleton3D, outline: bool) -> void:
	var fit: float = float(Wardrobe.item("cara", loadout.cara).get("fit", 1.0))
	var head_top: float = Wardrobe.HEAD_TOP * fit
	for slot in Wardrobe.SLOTS:
		if slot == "colores":
			continue
		var it: Dictionary = Wardrobe.item(slot, loadout[slot])
		var tex := _item_tex(it)
		if it.has("file"):
			# escena suelta (armas de los esqueletos): se engancha entera a un hueso
			var att := _attachment(sk, it.bone)
			var wn: Node3D = (load("res://assets/characters/" + String(it.file)) as PackedScene).instantiate()
			wn.rotation_degrees = it.get("rot", Vector3.ZERO)
			wn.position = it.get("pos", Vector3.ZERO)
			att.add_child(wn)
			_apply_materials(wn, outline, tex)
			continue
		var toc: Dictionary = Wardrobe.item("tocado", loadout.tocado)
		if slot == "pelo" and toc.get("sin_pelo", false):
			continue
		if slot == "ojos":
			var fc: Dictionary = Wardrobe.item("cara", loadout.cara)
			if fc.has("tag") and fc.tag != "hooded" and not toc.get("cubre", false):
				_dress_item(sk, outline, "cara", {"src": "wardrobe", "nodes": ["craneo_" + String(fc.tag)]}, _item_tex(fc), fit, head_top)
			var face: Dictionary = Wardrobe.item("cara", loadout.cara)
			if face.has("tag"):
				var node := "ojos_%s_%s_%s" % [face.tag, "f" if loadout.get("genero", "") == "femenino" else "m", it.iris]
				_dress_item(sk, outline, "cara", {"src": "wardrobe", "nodes": [node]}, _item_tex({}), fit, head_top)
			continue
		if it.has("deco"):
			_dress_item(sk, outline, slot, {"src": "wardrobe", "nodes": it.deco}, _item_tex({}), fit, head_top)
		if not it.has("src"):
			continue
		head_top = _dress_item(sk, outline, slot, it, tex, fit, head_top)

## Engancha las mallas de una pieza; devuelve la altura del tocado (para los adornos).
func _dress_item(sk: Skeleton3D, outline: bool, slot: String, it: Dictionary, tex: String, fit: float, head_top: float) -> float:
	var path := "res://assets/characters/%s.glb" % it.src
	if it.src == "wardrobe":
		path = "res://assets/wardrobe/wardrobe.glb"
	elif it.src == "slim":
		path = "res://assets/wardrobe/bodies.glb"   # cuerpos esbeltos (tools/blender/slim_bodies.py)
	var tpl := _template(path)
	var fem: bool = it.src == "slim" and loadout.get("genero", "") == "femenino"
	for nn in it.nodes:
		var node_name: String = String(nn) + ("_f" if fem else "")
		var src_mi: MeshInstance3D = tpl.find_child(node_name, true, false)
		if src_mi == null:
			push_warning("vestuario: falta %s en %s" % [node_name, it.src])
			continue
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = src_mi.mesh
		if src_mi.skin != null:
			# malla pesada: va directa al esqueleto común (los huesos se enlazan por nombre)
			mi.skin = src_mi.skin
			sk.add_child(mi)
			mi.skeleton = NodePath("..")
		else:
			# pieza rígida: misma posición respecto a su hueso que en el modelo de origen
			var xf := Transform3D()
			var p: Node = src_mi
			var bone := ""
			while p != null:
				if p is BoneAttachment3D:
					bone = String((p as BoneAttachment3D).bone_name)
					break
				xf = (p as Node3D).transform * xf
				p = p.get_parent()
			if bone == "":
				mi.free()
				continue
			if bone == "head" and slot != "cara":
				# los tocados se ajustan al tamaño de la cabeza elegida
				# (los de esqueleto ya están hechos para el cráneo, que es más pequeño)
				var own: float = Wardrobe.SKULL_FIT if it.get("base", "") == "skeleton" else 1.0
				xf = Transform3D(Basis.from_scale(Vector3.ONE * fit / own), Vector3.ZERO) * xf
				if slot == "adorno":
					xf.origin.y = head_top - 0.03
			mi.transform = xf
			_attachment(sk, bone).add_child(mi)
			if slot == "tocado":
				head_top = maxf(head_top, (xf * src_mi.mesh.get_aabb()).end.y)
		_apply_materials(mi, outline, tex)
	return head_top

func _attachment(sk: Skeleton3D, bone: String) -> BoneAttachment3D:
	for c in sk.get_children():
		if c is BoneAttachment3D and String(c.bone_name) == bone:
			return c
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	sk.add_child(att)
	return att


## Monta el personaje en un SubViewport con su propia luz y cámara.
## mode "bust": retrato de la cabeza; "full": cuerpo entero (tarjetas de selección).
static func make_stage(vp: SubViewport, class_id: String, mode: String, facing := 1.0, look := {}) -> Node3D:
	vp.own_world_3d = true
	vp.transparent_bg = true
	var root := Node3D.new()
	vp.add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1.0, 0.93, 0.85)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.0
	root.add_child(sun)
	var actor = load("res://game/model_actor.gd").new()
	root.add_child(actor)
	actor.setup(class_id, mode != "bust", look)
	actor.face_dir(Vector3(0.55 * facing, 0, 1), true)
	var cam := Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	if mode == "bust":
		# la cabeza sube con las piernas y el torso alargados y es algo más pequeña
		var build := Wardrobe.build_for(class_id, actor.loadout)
		var by: float = KK_BUST_Y + (float(build.get("lift", 0.0)) - 0.04) * KK_SCALE * actor.body_scale
		if actor.on_base:
			by = BASE_BUST_Y * KK_SCALE * actor.body_scale
		_aim(cam, Vector3(0, by + 0.1, 1.9), Vector3(0, by, 0))
	else:
		_aim(cam, Vector3(0, 1.42, 5.3), Vector3(0, 1.02, 0))
	return actor

## Orienta la cámara sin necesitar que esté ya en el árbol de escena.
static func _aim(cam: Camera3D, pos: Vector3, target: Vector3) -> void:
	cam.transform = Transform3D(Basis.looking_at(target - pos, Vector3.UP), pos)
