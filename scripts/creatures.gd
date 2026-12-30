extends RefCounted
## Criaturas propias hechas por codigo (murcielago, arana, fantasma, limo).
## Devuelven el mismo diccionario que Models.character(), con animaciones
## "walk", "attack" y "Death_A", para que el juego las trate como a cualquier enemigo.

static var _cache := {}


static func _mat(col: Color, glow := 0.0) -> StandardMaterial3D:
	var key := [col, glow]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.8
	m.metallic_specular = 0.3
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(col, 1.0)
		m.emission_energy_multiplier = glow
	_cache[key] = m
	return m


static func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scale := Vector3.ONE, rot := Vector3.ZERO, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if name != "":
		mi.name = name
	parent.add_child(mi)
	return mi


static func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 14
	s.rings = 8
	return s


static func _cone(bottom: float, top: float, h: float, seg := 8) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = bottom
	c.top_radius = top
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _pivot(parent: Node3D, name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	return n


static func _eyes(body: Node3D, col: Color, y: float, z: float, dx: float, r: float) -> void:
	for s in [-1.0, 1.0]:
		_part(body, _ball(r), _mat(col, 3.0), Vector3(dx * s, y, z))


static func _crown(body: Node3D, y: float, r: float) -> void:
	var gold := _mat(Color(1.0, 0.78, 0.2), 0.6)
	for i in range(6):
		var a := TAU * i / 6.0
		_part(body, _cone(r * 0.28, 0.0, r * 0.9, 5), gold, Vector3(cos(a) * r, y, sin(a) * r))


static func _anim(tracks: Array, length: float, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for t in tracks:
		var i := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(i, NodePath(t[0]))
		var keys: Array = t[1]
		for k in range(keys.size()):
			a.track_insert_key(i, length * k / (keys.size() - 1), keys[k])
	return a


static func build(def: Dictionary) -> Dictionary:
	var root := Node3D.new()
	var model := Node3D.new()
	root.add_child(model)
	var s: float = def.get("scale", 1.0)
	model.scale = Vector3.ONE * s
	var body := _pivot(model, "body", Vector3.ZERO)
	var col: Color = def.get("color", Color.WHITE)
	var walk: Array = []
	var attack: Array = []
	var wlen := 0.5
	match def.creature:
		"bat":
			body.position.y = 1.5
			_part(body, _ball(0.34), _mat(col), Vector3.ZERO, Vector3(1, 0.95, 1.05))
			_eyes(body, Color(1.0, 0.25, 0.2), 0.06, 0.3, 0.12, 0.06)
			for side in [-1.0, 1.0]:
				_part(body, _cone(0.11, 0.0, 0.3, 4), _mat(col), Vector3(0.17 * side, 0.36, 0.02))
				var w := _pivot(body, "wl" if side < 0 else "wr", Vector3(0.24 * side, 0.05, 0))
				for k in range(3):
					var tri := PrismMesh.new()
					tri.size = Vector3(0.34, 0.5 - k * 0.1, 0.03)
					_part(w, tri, _mat(col.darkened(0.25)), Vector3((0.18 + 0.28 * k) * side, -0.04 * k, 0), Vector3.ONE, Vector3(PI, 0, 0))
			wlen = 0.24
			walk = [["body/wl:rotation", [Vector3(0, 0, 0.7), Vector3(0, 0, -0.6), Vector3(0, 0, 0.7)]],
				["body/wr:rotation", [Vector3(0, 0, -0.7), Vector3(0, 0, 0.6), Vector3(0, 0, -0.7)]],
				["body:position", [Vector3(0, 1.5, 0), Vector3(0, 1.72, 0), Vector3(0, 1.5, 0)]]]
			attack = [["body:rotation", [Vector3.ZERO, Vector3(0.8, 0, 0), Vector3.ZERO]]]
		"spider":
			body.position.y = 0.5
			_part(body, _ball(0.42), _mat(col), Vector3(0, 0.12, -0.34), Vector3(1.05, 0.9, 1.2))
			_part(body, _ball(0.28), _mat(col.lightened(0.08)), Vector3(0, 0.02, 0.26))
			_part(body, _ball(0.14), _mat(Color(0.85, 0.1, 0.15), 1.2), Vector3(0, 0.46, -0.4), Vector3(1, 0.5, 1.4))
			_eyes(body, Color(1.0, 0.2, 0.15), 0.1, 0.5, 0.09, 0.055)
			_eyes(body, Color(1.0, 0.2, 0.15), 0.19, 0.46, 0.15, 0.035)
			for side in [-1.0, 1.0]:
				_part(body, _cone(0.06, 0.0, 0.24, 5), _mat(Color(0.9, 0.85, 0.75)), Vector3(0.1 * side, -0.1, 0.5), Vector3.ONE, Vector3(PI, 0, 0))
				for k in range(4):
					var yaw: float = (0.75 - k * 0.5) * -side
					var leg := _pivot(body, "l%d%d" % [int(side > 0), k], Vector3(0.18 * side, 0.02, 0.2 - 0.14 * k))
					leg.rotation = Vector3(0, yaw, 0)
					_part(leg, _cone(0.055, 0.045, 0.56, 6), _mat(col.darkened(0.2)), Vector3(0.24 * side, 0.14, 0), Vector3.ONE, Vector3(0, 0, -1.0 * side))
					_part(leg, _cone(0.015, 0.045, 0.7, 6), _mat(col.darkened(0.3)), Vector3(0.6 * side, -0.06, 0), Vector3.ONE, Vector3(0, 0, 0.55 * side))
					var sw: float = 0.28 if (k + int(side > 0)) % 2 == 0 else -0.28
					walk.append(["body/l%d%d:rotation" % [int(side > 0), k], [Vector3(0, yaw - sw, 0), Vector3(0, yaw + sw, 0.14 * side), Vector3(0, yaw - sw, 0)]])
			wlen = 0.34
			attack = [["body:rotation", [Vector3.ZERO, Vector3(-0.55, 0, 0), Vector3(0.25, 0, 0), Vector3.ZERO]]]
		"ghost":
			body.position.y = 1.1
			var cloth := _mat(Color(col, 0.78), 0.15)
			_part(body, _ball(0.44), cloth, Vector3(0, 0.3, 0))
			_part(body, _cone(0.58, 0.42, 0.75, 12), cloth, Vector3(0, -0.08, 0))
			for i in range(6):
				var a := TAU * i / 6.0
				_part(body, _cone(0.0, 0.17, 0.42, 6), cloth, Vector3(cos(a) * 0.4, -0.64, sin(a) * 0.4))
			_eyes(body, Color(0.05, 0.02, 0.1), 0.38, 0.39, 0.15, 0.09)
			_part(body, _ball(0.09), _mat(Color(0.05, 0.02, 0.1)), Vector3(0, 0.14, 0.42), Vector3(1, 1.5, 0.6))
			for side in [-1.0, 1.0]:
				var arm := _pivot(body, "al" if side < 0 else "ar", Vector3(0.4 * side, 0.05, 0.1))
				_part(arm, _cone(0.14, 0.05, 0.55, 7), cloth, Vector3(0.12 * side, 0, 0.22), Vector3.ONE, Vector3(PI / 2.0, 0.4 * side, 0))
			wlen = 1.4
			walk = [["body:position", [Vector3(0, 1.1, 0), Vector3(0, 1.36, 0), Vector3(0, 1.1, 0)]],
				["body:rotation", [Vector3(0.12, 0, -0.08), Vector3(0.12, 0, 0.08), Vector3(0.12, 0, -0.08)]],
				["body/al:rotation", [Vector3(-0.3, 0, 0), Vector3(0.2, 0, 0), Vector3(-0.3, 0, 0)]],
				["body/ar:rotation", [Vector3(0.2, 0, 0), Vector3(-0.3, 0, 0), Vector3(0.2, 0, 0)]]]
			attack = [["body/al:rotation", [Vector3.ZERO, Vector3(-1.4, 0, 0), Vector3(0.3, 0, 0), Vector3.ZERO]],
				["body/ar:rotation", [Vector3.ZERO, Vector3(-1.4, 0, 0), Vector3(0.3, 0, 0), Vector3.ZERO]]]
		"slime":
			var goo := _mat(Color(col, 0.82), 0.25)
			_part(body, _ball(0.62), goo, Vector3(0, 0.46, 0), Vector3(1, 0.78, 1))
			_part(body, _ball(0.2), _mat(col.darkened(0.45)), Vector3(0, 0.38, -0.08))
			_part(body, _ball(0.11), _mat(Color(1, 1, 1, 0.75), 0.4), Vector3(-0.22, 0.74, 0.22))
			_eyes(body, Color(0.04, 0.06, 0.04), 0.58, 0.55, 0.18, 0.09)
			wlen = 0.62
			walk = [["body:scale", [Vector3(1.18, 0.78, 1.18), Vector3(0.86, 1.22, 0.86), Vector3(1.18, 0.78, 1.18)]],
				["body:position", [Vector3.ZERO, Vector3(0, 0.32, 0), Vector3.ZERO]]]
			attack = [["body:scale", [Vector3.ONE, Vector3(1.4, 0.6, 1.4), Vector3(0.8, 1.35, 0.8), Vector3.ONE]]]
	if def.get("crown", false):
		_crown(body, 0.78 if def.creature == "ghost" else 0.55, 0.26)
	var lib := AnimationLibrary.new()
	lib.add_animation("walk", _anim(walk, wlen, true))
	lib.add_animation("attack", _anim(attack, 0.55, false))
	var base_y := body.position
	lib.add_animation("Death_A", _anim([["body:scale", [Vector3.ONE, Vector3(1.3, 0.5, 1.3), Vector3(1.5, 0.08, 1.5)]],
		["body:position", [base_y, base_y * 0.4, Vector3.ZERO]]], 0.7, false))
	var ap := AnimationPlayer.new()
	model.add_child(ap)
	ap.add_animation_library("", lib)
	var ms: Array = []
	_collect(model, ms)
	return {"root": root, "model": model, "anim": ap, "meshes": ms, "skel": null, "weapons": [], "body": ms, "gear": [], "rest": base_y}


static func _collect(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)
