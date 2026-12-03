# Cambia las proporciones de un personaje escalando huesos después de la animación
# (pecho más ancho, brazos más gruesos...). La cabeza compensa la escala del pecho
# para no deformarse.
extends SkeletonModifier3D

var scales := {}   # nombre de hueso -> Vector3
var lift := 0.0    # subida de la cadera cuando las piernas se alargan
var stretch := {}  # nombre de hueso -> factor sobre la posición (alarga el hueso padre)

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if lift != 0.0:
		var hp := sk.find_bone("hips")
		if hp >= 0:
			sk.set_bone_pose_position(hp, sk.get_bone_pose_position(hp) + Vector3(0, lift, 0))
	for bname in stretch:
		var j := sk.find_bone(bname)
		if j >= 0:
			sk.set_bone_pose_position(j, sk.get_bone_pose_position(j) * float(stretch[bname]))
	for bname in scales:
		var i := sk.find_bone(bname)
		if i < 0:
			continue
		var s: Vector3 = scales[bname]
		sk.set_bone_pose_scale(i, sk.get_bone_pose_scale(i) * s)
		if bname == "chest":
			var h := sk.find_bone("head")
			if h >= 0:
				sk.set_bone_pose_scale(h, sk.get_bone_pose_scale(h) / s)
			for arm in ["upperarm.l", "upperarm.r"]:
				var a := sk.find_bone(arm)
				if a >= 0 and not scales.has(arm):
					sk.set_bone_pose_scale(a, sk.get_bone_pose_scale(a) / s)
