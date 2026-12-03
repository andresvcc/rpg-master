# Adapta las animaciones de KayKit a un cuerpo con otras proporciones: cada hueso
# conserva el giro de la animación pero se coloca a la distancia de su padre que
# tiene en el cuerpo nuevo; la cadera sube y baja en proporción a la altura de las piernas.
extends SkeletonModifier3D

var rest_pos := {}      # nombre de hueso -> posición local de reposo del cuerpo nuevo
var kk_rest := {}       # nombre de hueso -> posición local de reposo de KayKit
var hip_ratio := 1.0
var arm_down := 30.0     # grados: acerca los brazos al cuerpo (las animaciones de KayKit los abren)
var hand_twist := 90.0   # grados: giro de la mano sobre el antebrazo

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for bname in rest_pos:
		var i := sk.find_bone(bname)
		if i < 0:
			continue
		if bname == "hips":
			var anim: Vector3 = sk.get_bone_pose_position(i)
			sk.set_bone_pose_position(i, rest_pos[bname] + (anim - kk_rest[bname]) * hip_ratio)
		else:
			sk.set_bone_pose_position(i, rest_pos[bname])
	if arm_down != 0.0 or hand_twist != 0.0:
		for sd in [["l", 1.0], ["r", -1.0]]:
			var ua := sk.find_bone("upperarm." + sd[0])
			if ua >= 0 and arm_down != 0.0:
				var g := sk.get_bone_global_pose(ua)
				g.basis = Basis(Vector3(0, 0, 1), -deg_to_rad(arm_down) * sd[1]) * g.basis
				sk.set_bone_global_pose(ua, g)
			var hb := sk.find_bone("wrist." + sd[0])
			if hb >= 0 and hand_twist != 0.0:
				sk.set_bone_pose_rotation(hb, sk.get_bone_pose_rotation(hb) * Quaternion(Vector3(0, 1, 0), deg_to_rad(hand_twist) * sd[1]))
