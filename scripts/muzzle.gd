extends RefCounted
## De donde sale un poder: la boca de las bestias, la punta del baston o del arma, la mano o la cara.
## Siempre se lee del esqueleto en ese instante, asi que sigue a la animacion.

## c = diccionario de un personaje. i = que cabeza, si tiene varias.
static func point(c: Dictionary, i := 0) -> Vector3:
	if c.has("beast"):
		return c.anim.mouth(i)
	if c.get("face", false):
		return face(c, 0.05, 0.62)
	if not c.has("mz"):
		c["mz"] = _find(c)
	var m: Dictionary = c.mz
	var root: Node3D = c.root
	if not root.is_inside_tree():
		return root.position + Vector3(0, 1.2, 0)
	var f := root.global_transform.basis.z.normalized()
	if m.sk == null or m.b < 0:
		return root.global_position + f * m.fwd + Vector3(0, m.h, 0)
	var p: Vector3 = m.sk.global_transform * (m.sk.get_bone_global_pose(m.b) * (m.off as Vector3))
	return p + f * m.fwd


## Boca de un personaje con cabeza (el heroe cuando escupe fuego).
static func face(c: Dictionary, up := 0.2, out := 0.52) -> Vector3:
	if not c.has("fz"):
		var sk: Skeleton3D = c.root.find_child("Skeleton3D", true, false)
		c["fz"] = [sk, sk.find_bone("head") if sk != null else -1]
	var sk: Skeleton3D = c.fz[0]
	if sk == null or c.fz[1] < 0:
		return c.root.global_position + Vector3(0, 1.5, 0)
	return sk.global_transform * (sk.get_bone_global_pose(c.fz[1]) * Vector3(0, up, out))


static func bone(c: Dictionary, n: String, off := Vector3.ZERO) -> Vector3:
	var sk: Skeleton3D = c.root.find_child("Skeleton3D", true, false)
	var b := sk.find_bone(n) if sk != null else -1
	if b < 0:
		return c.root.global_position + Vector3(0, 1.3, 0)
	return sk.global_transform * (sk.get_bone_global_pose(b) * off)


static func _find(c: Dictionary) -> Dictionary:
	var sk: Skeleton3D = c.root.find_child("Skeleton3D", true, false)
	var out := {"sk": sk, "b": -1, "off": Vector3.ZERO, "fwd": 0.6, "h": 1.2}
	if sk == null:
		return out
	var hand := sk.find_bone("handslot.r")
	if hand >= 0:
		# punta del arma que lleva en la mano
		out.b = hand
		out.fwd = 0.15
		var top := 0.0
		for w in sk.find_children("*", "MeshInstance3D", true, false):
			var at := w.get_parent()
			while at != null and not (at is BoneAttachment3D) and at != sk:
				at = at.get_parent()
			if at is BoneAttachment3D and at.bone_name == "handslot.r" and w.mesh != null:
				var rel: Transform3D = at.global_transform.affine_inverse() * w.global_transform if at.is_inside_tree() else w.transform
				top = maxf(top, (rel * w.get_aabb()).end.y)
		out.off = Vector3(0, top * 0.94, 0)
		return out
	for n in ["Mouth", "Head_end"]:
		if sk.find_bone(n) >= 0:
			out.b = sk.find_bone(n)
			out.fwd = 0.1
			return out
	# bichos de cuerpo redondo: la cara esta en el frente de la malla, a la altura de la cabeza
	var box := AABB()
	for i in range(c.meshes.size()):
		var w: MeshInstance3D = c.meshes[i]
		var b: AABB = (c.root.global_transform.affine_inverse() * w.global_transform if w.is_inside_tree() else w.transform) * w.get_aabb()
		box = b if i == 0 else box.merge(b)
	for n in ["Head", "Body"]:
		if sk.find_bone(n) >= 0:
			out.b = sk.find_bone(n)
			break
	out.fwd = clampf(box.end.z * 0.8, 0.3, 2.2)
	return out
