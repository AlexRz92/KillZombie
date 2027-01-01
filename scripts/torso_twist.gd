extends SkeletonModifier3D
## Gira el torso hacia donde se ataca mientras las piernas siguen su camino, y echa el cuerpo hacia adelante.

var twist := 0.0
var bend := 0.0
var _b: PackedInt32Array = []


func _process_modification() -> void:
	var s := get_skeleton()
	if s == null:
		return
	if _b.is_empty():
		_b = [s.find_bone("spine"), s.find_bone("chest"), s.find_bone("head")]
	if absf(twist) + absf(bend) < 0.005:
		return
	# spine y chest se reparten el giro; la cabeza adelanta un poco la mirada
	for k in range(3):
		var i := _b[k]
		if i < 0:
			continue
		var g := s.get_bone_global_pose(s.get_bone_parent(i)).basis.orthonormalized()
		var q := Quaternion(g.inverse() * Basis(Vector3.UP, twist * [0.5, 0.42, 0.12][k]) * Basis(Vector3.RIGHT, bend * [0.6, 0.4, -0.7][k]) * g)
		s.set_bone_pose_rotation(i, (q * s.get_bone_pose_rotation(i)).normalized())
