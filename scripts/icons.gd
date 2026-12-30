extends Node
## Iconos 3D: cada icono es un modelo con luces y materiales reales renderizado una vez
## (y guardado en cache). Si el render no esta disponible se usan los dibujos 2D de respaldo.

const FxScript = preload("res://scripts/fx.gd")
const Data = preload("res://scripts/data.gd")
const SIZE := 160
const CACHE_VER := "v3"

signal finished

var tex := {}
var done := false
var progress := 0.0
var fx: FxScript
var _glow_tex: Texture2D


func get_icon(name: String) -> Texture2D:
	return tex.get(name)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


# ------------------------------------------------------------------ CONSTRUCCION DE MATERIALES Y FORMAS

func _mat(col: Color, metal := 0.0, rough := 0.5, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	m.metallic_specular = 0.7
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.5
	return m


func _flat_col(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	return m


func _mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	return mi


func _sphere(r: float, seg := 28, rings := 14) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func _cyl(rt: float, rb: float, h: float, seg := 28) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	return c


func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 36
	t.ring_segments = 18
	return t


func _prop(path: String, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := 1.0) -> Node3D:
	var n: Node3D = Models.prop(path, false)
	n.position = pos
	n.rotation_degrees = rot
	n.scale = Vector3.ONE * scl
	return n


func _glow(root: Node3D, col: Color, size: float, pos := Vector3.ZERO) -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _glow_tex
	m.albedo_color = col
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.position = pos
	mi.set_meta("nobounds", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Extrusion de un poligono 2D (plano XY) con un borde elevado simulado.
func _extrude(poly: PackedVector2Array, depth: float, mat: Material, bevel := 0.05) -> Node3D:
	var root := Node3D.new()
	root.add_child(_mi(_extrude_mesh(poly, depth), mat))
	if bevel > 0.0:
		var inner = Geometry2D.offset_polygon(poly, -bevel)
		if inner.size() > 0 and inner[0].size() >= 3:
			root.add_child(_mi(_extrude_mesh(inner[0], depth * 1.5), mat))
	return root


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var cr := (b - a).cross(c - a)
	st.set_normal(n)
	if cr.dot(n) > 0.0:
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)


func _extrude_mesh(poly: PackedVector2Array, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth * 0.5
	var idx := Geometry2D.triangulate_polygon(poly)
	for i in range(0, idx.size(), 3):
		var a := poly[idx[i]]
		var b := poly[idx[i + 1]]
		var c := poly[idx[i + 2]]
		_tri(st, Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3(c.x, c.y, hz), Vector3(0, 0, 1))
		_tri(st, Vector3(a.x, a.y, -hz), Vector3(b.x, b.y, -hz), Vector3(c.x, c.y, -hz), Vector3(0, 0, -1))
	var n := poly.size()
	for i in range(n):
		var p := poly[i]
		var q := poly[(i + 1) % n]
		var e := q - p
		var nrm := Vector3(e.y, -e.x, 0).normalized()
		if Geometry2D.is_polygon_clockwise(poly):
			nrm = -nrm
		var v0 := Vector3(p.x, p.y, hz)
		var v1 := Vector3(q.x, q.y, hz)
		var v2 := Vector3(q.x, q.y, -hz)
		var v3 := Vector3(p.x, p.y, -hz)
		_tri(st, v0, v1, v2, nrm)
		_tri(st, v0, v2, v3, nrm)
	return st.commit()


func _heart_poly(scale := 1.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(56):
		var t := TAU * i / 56.0
		var x := 16.0 * pow(sin(t), 3)
		var y := 13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t)
		pts.append(Vector2(x, y) / 16.0 * scale)
	return pts


func _arc_band(r_out: float, width: float, a0: float, a1: float, taper := true) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 24
	for i in range(n + 1):
		var a := lerpf(a0, a1, float(i) / n)
		pts.append(Vector2(cos(a), sin(a)) * r_out)
	for i in range(n, -1, -1):
		var a := lerpf(a0, a1, float(i) / n)
		var u := float(i) / n
		var w := width * (pow(sin(u * PI), 0.8) if taper else 1.0)
		pts.append(Vector2(cos(a), sin(a)) * (r_out - w))
	return pts


func _strip(n: Node) -> Node:
	for ch in n.get_children():
		n.remove_child(ch)
		ch.free()
	return n


func _flame(pos: Vector3, scl: Vector3, rot_z := 0.0, hot := Color(1.0, 0.72, 0.15), mid := Color(1.0, 0.26, 0.02), energy := 1.5) -> Node3D:
	var f: Node3D = fx.fireball(0.5, hot, mid, energy)
	_strip(f)
	f.position = pos
	f.scale = scl
	f.rotation_degrees = Vector3(0, 0, rot_z)
	return f


# ------------------------------------------------------------------ DEFINICIONES

func _defs() -> Dictionary:
	return {
		"s_slash": _ic_slash, "s_kunai": _ic_kunai, "s_fire": _ic_fire, "s_bolt": _ic_bolt, "s_frost": _ic_frost,
		"s_meteor": _ic_meteor, "s_boomerang": _ic_boomerang, "s_aura": _ic_aura, "s_tornado": _ic_tornado,
		"s_poison": _ic_poison, "s_quake": _ic_quake, "s_arrows": _ic_arrows, "s_dragon": _ic_dragon,
		"s_heart": _ic_heart, "s_boots": _ic_boots, "s_magnet": _ic_magnet, "s_fury": _ic_fury, "s_shield": _ic_shield,
		"s_clock": _ic_clock, "s_clover": _ic_clover, "s_regen": _ic_regen, "s_greed": _ic_greed,
		"i_sword": _ic_sword, "i_axe": _ic_axe, "i_daggers": _ic_daggers, "i_staff": _ic_staff, "i_bow": _ic_bow, "i_hammer": _ic_hammer, "i_spear": _ic_spear, "i_helmet": _ic_helmet, "i_armor": _ic_armor,
		"i_gloves": _ic_gloves, "i_boots": _ic_boots, "i_ring": _ic_ring,
		"chest_1": _ic_chest1, "chest_2": _ic_chest2, "chest_3": _ic_chest3,
		"coin": _ic_coin, "u_skull": _ic_skull, "meat": _ic_potion,
		"h_novato": func(): return _ic_hero("novato"), "h_knight": func(): return _ic_hero("knight"), "h_barbarian": func(): return _ic_hero("barbarian"),
		"h_rogue": func(): return _ic_hero("rogue"), "h_mage": func(): return _ic_hero("mage"),
		"h_ranger": func(): return _ic_hero("ranger"),
	}


func _ic_slash() -> Node3D:
	var r := Node3D.new()
	var cres := _extrude(_arc_band(1.3, 0.5, deg_to_rad(-80), deg_to_rad(85)), 0.1, _flat_col(Color(1, 1, 1)), 0.0)
	cres.position = Vector3(-0.2, 0.0, -0.3)
	r.add_child(cres)
	r.add_child(_prop("weapons/sword_B.gltf", Vector3(0.05, -0.05, 0.25), Vector3(0, 0, -40), 1.35))
	_glow(r, Color(1, 0.95, 0.7, 0.5), 2.8, Vector3(0, 0, -0.8))
	return r


func _ic_kunai() -> Node3D:
	var r := Node3D.new()
	for i in range(3):
		var a := -24.0 + 24.0 * i
		var d := _prop("weapons/dagger_A.gltf", Vector3(a * 0.034, -absf(a) * 0.004, 0.08 * (2 - absf(i - 1.0))), Vector3(0, 0, -a), 1.6)
		r.add_child(d)
	_glow(r, Color(0.5, 0.75, 1.0, 0.35), 2.4, Vector3(0, 0.2, -0.5))
	return r


func _ic_fire() -> Node3D:
	var r := Node3D.new()
	var s := _prop("weapons/sword_A.gltf", Vector3.ZERO, Vector3(0, 0, -18), 1.15)
	r.add_child(s)
	r.add_child(_flame(Vector3(-0.05, 0.3, 0.2), Vector3(0.95, 2.1, 0.8), -18.0))
	r.add_child(_flame(Vector3(0.28, 0.55, 0.25), Vector3(0.6, 1.5, 0.55), -8.0, Color(1.0, 0.85, 0.3)))
	r.add_child(_flame(Vector3(-0.42, 0.1, 0.2), Vector3(0.5, 1.15, 0.45), -26.0))
	_glow(r, Color(1.0, 0.45, 0.1, 0.5), 3.0, Vector3(0, 0.2, -0.6))
	return r


func _ic_bolt() -> Node3D:
	var r := Node3D.new()
	var poly := PackedVector2Array([Vector2(-0.15, 1.0), Vector2(0.5, 1.0), Vector2(0.12, 0.2), Vector2(0.58, 0.2),
		Vector2(-0.3, -1.0), Vector2(-0.12, -0.12), Vector2(-0.58, -0.12)])
	var b := _extrude(poly, 0.3, _mat(Color(1.0, 0.92, 0.35), 0.0, 0.3, 2.0), 0.07)
	b.rotation_degrees = Vector3(0, 0, -6)
	r.add_child(b)
	_glow(r, Color(0.4, 0.7, 1.0, 0.7), 3.4, Vector3(0, 0, -0.5))
	_glow(r, Color(1.0, 0.95, 0.5, 0.5), 2.2, Vector3(0, 0, -0.3))
	return r


func _ic_frost() -> Node3D:
	var r := Node3D.new()
	var ice := _mat(Color(0.7, 0.92, 1.0), 0.1, 0.12, 0.7)
	ice.emission = Color(0.3, 0.7, 1.0)
	for i in range(6):
		var a := TAU * i / 6.0
		var arm := Node3D.new()
		arm.rotation.z = a
		arm.add_child(_mi(_box(0.2, 1.0, 0.2), ice, Vector3(0, 0.62, 0)))
		for s in [-1.0, 1.0]:
			arm.add_child(_mi(_box(0.14, 0.5, 0.14), ice, Vector3(s * 0.2, 0.78, 0), Vector3(0, 0, -s * 42.0)))
			arm.add_child(_mi(_box(0.11, 0.3, 0.11), ice, Vector3(s * 0.13, 0.46, 0), Vector3(0, 0, -s * 42.0)))
		arm.add_child(_mi(_sphere(0.12, 12, 6), ice, Vector3(0, 1.18, 0)))
		r.add_child(arm)
	r.add_child(_mi(_sphere(0.28, 6, 3), _mat(Color(0.85, 0.97, 1.0), 0.0, 0.1, 1.2)))
	_glow(r, Color(0.4, 0.8, 1.0, 0.6), 3.4, Vector3(0, 0, -0.4))
	r.rotation_degrees = Vector3(0, 0, 10)
	return r


func _ic_meteor() -> Node3D:
	var r := Node3D.new()
	r.add_child(_mi(_sphere(0.62, 20, 10), _mat(Color(0.3, 0.17, 0.12), 0.0, 0.9, 0.0), Vector3(-0.4, -0.4, 0)))
	r.add_child(_flame(Vector3(-0.4, -0.4, 0.15), Vector3.ONE * 1.7, 0.0))
	for i in range(4):
		r.add_child(_flame(Vector3(0.1 + i * 0.45, 0.1 + i * 0.45, -0.02 * i), Vector3.ONE * (1.25 - i * 0.22), 0.0, Color(1.0, 0.8, 0.3), Color(1.0, 0.3, 0.03)))
	_glow(r, Color(1.0, 0.5, 0.1, 0.5), 3.4, Vector3(0, 0, -0.6))
	return r


func _ic_boomerang() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("weapons/axe_B.gltf", Vector3.ZERO, Vector3(0, 0, 35), 1.0))
	var tr := _extrude(_arc_band(1.2, 0.3, deg_to_rad(110), deg_to_rad(250)), 0.05, _flat_col(Color(1, 1, 1, 0.9)), 0.0)
	tr.position = Vector3(0.2, 0, -0.2)
	r.add_child(tr)
	_glow(r, Color(1.0, 0.8, 0.4, 0.4), 2.6, Vector3(0, 0, -0.5))
	return r


func _ic_aura() -> Node3D:
	var r := Node3D.new()
	var gold := _mat(Color(1.0, 0.85, 0.3), 0.6, 0.25, 1.1)
	for rr in [[0.95, 0.07], [0.68, 0.055], [0.42, 0.045]]:
		var t := _torus(rr[0] - rr[1], rr[0] + rr[1])
		r.add_child(_mi(t, gold, Vector3.ZERO, Vector3(90, 0, 0)))
	var star := PackedVector2Array()
	for i in range(8):
		var a := TAU * i / 8.0 - PI / 2.0
		var rad := 0.42 if i % 2 == 0 else 0.13
		star.append(Vector2(cos(a), sin(a)) * rad)
	var st := _extrude(star, 0.12, _mat(Color(1.0, 0.97, 0.7), 0.4, 0.2, 2.0), 0.02)
	st.rotation_degrees = Vector3(90, 0, 0)
	r.add_child(st)
	_glow(r, Color(1.0, 0.9, 0.4, 0.55), 3.0, Vector3(0, 0.1, 0))
	r.rotation_degrees = Vector3(-52, 0, 0)
	return r


func _ic_tornado() -> Node3D:
	var r := Node3D.new()
	var col := Color(0.72, 0.9, 1.0)
	for i in range(7):
		var u := float(i) / 6.0
		var rad := lerpf(0.22, 0.95, u)
		var m := _mat(col.lerp(Color.WHITE, u * 0.5), 0.0, 0.3, 0.55)
		var t := _torus(rad - 0.085, rad + 0.085)
		var mi := _mi(t, m, Vector3(sin(u * 4.0) * 0.07, -0.7 + u * 1.5, 0), Vector3(90 + sin(u * 5.0) * 8.0, 0, 0))
		r.add_child(mi)
	for i in range(5):
		var a := TAU * i / 5.0
		r.add_child(_mi(_box(0.12, 0.08, 0.12), _mat(Color(0.45, 0.35, 0.25), 0.0, 0.9), Vector3(cos(a) * 0.9, 0.5 + i * 0.1, sin(a) * 0.6), Vector3(a * 40, a * 30, 0)))
	_glow(r, Color(0.6, 0.85, 1.0, 0.4), 3.0, Vector3(0, 0, -0.6))
	r.rotation_degrees = Vector3(14, 0, 0)
	return r


func _ic_poison() -> Node3D:
	var r := Node3D.new()
	var sk := _prop("halloween/skull.gltf", Vector3(0, 0.15, 0), Vector3(-8, 0, 0), 1.0)
	Models.set_overlay(Models.meshes(sk), Models.poison_mat)
	r.add_child(sk)
	var goo := _mat(Color(0.4, 0.95, 0.15), 0.0, 0.15, 1.0)
	r.add_child(_mi(_cyl(1.1, 1.2, 0.12), goo, Vector3(0, -0.5, 0.1)))
	for b in [[Vector3(-0.8, 0.5, 0.3), 0.2], [Vector3(0.85, 0.8, 0.2), 0.16], [Vector3(0.6, -0.1, 0.8), 0.22], [Vector3(-0.5, -0.3, 0.8), 0.14]]:
		r.add_child(_mi(_sphere(b[1], 14, 7), _mat(Color(0.55, 1.0, 0.25), 0.0, 0.1, 1.3), b[0]))
	_glow(r, Color(0.4, 1.0, 0.15, 0.5), 3.2, Vector3(0, 0, -0.5))
	return r


func _ic_quake() -> Node3D:
	var r := Node3D.new()
	r.add_child(_mi(_cyl(1.25, 1.35, 0.3), _mat(Color(0.5, 0.36, 0.22), 0.0, 0.95), Vector3(0, -0.5, 0)))
	var crack := PackedVector2Array([Vector2(-1.1, 0.0), Vector2(-0.5, 0.18), Vector2(-0.1, -0.1), Vector2(0.45, 0.22), Vector2(1.1, 0.0),
		Vector2(0.45, 0.06), Vector2(-0.1, -0.22), Vector2(-0.5, 0.04)])
	var c := _extrude(crack, 0.05, _mat(Color(1.0, 0.5, 0.1), 0.0, 0.4, 2.4), 0.0)
	c.rotation_degrees = Vector3(-90, 0, 0)
	c.position = Vector3(0, -0.33, 0.1)
	r.add_child(c)
	for k in [[Vector3(-0.6, 0.4, 0.2), 0.55, 30.0], [Vector3(0.55, 0.65, 0.0), 0.45, -20.0], [Vector3(0.05, 0.1, 0.5), 0.6, 10.0], [Vector3(0.95, 0.15, 0.3), 0.3, 50.0]]:
		r.add_child(_prop("nature/Rock_3_A_Color1.gltf", k[0], Vector3(k[2], k[2] * 2.0, k[2]), k[1] * 1.4))
	_glow(r, Color(1.0, 0.55, 0.15, 0.45), 2.6, Vector3(0, -0.3, 0.3))
	r.rotation_degrees = Vector3(16, 0, 0)
	return r


func _ic_arrows() -> Node3D:
	var r := Node3D.new()
	for i in range(3):
		var x := -0.75 + 0.75 * i
		r.add_child(_prop("items/arrow_bow.gltf", Vector3(x, 0.1 - 0.12 * (i % 2), 0.1 * i), Vector3(90, 0, 14 - 14 * i), 2.3))
	r.add_child(_mi(_torus(0.9, 1.05), _mat(Color(1.0, 0.9, 0.4), 0.3, 0.3, 1.6), Vector3(0, -0.95, 0.2)))
	r.add_child(_mi(_torus(0.5, 0.58), _mat(Color(1.0, 0.9, 0.4), 0.3, 0.3, 1.6), Vector3(0, -0.95, 0.2)))
	_glow(r, Color(1.0, 0.9, 0.5, 0.35), 2.8, Vector3(0, 0, -0.5))
	return r


func _ic_dragon() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("halloween/skull.gltf", Vector3(-0.75, -0.1, 0.1), Vector3(0, 55, 0), 1.5))
	for s in [-1.0, 1.0]:
		r.add_child(_mi(_cyl(0.0, 0.12, 0.7, 8), _mat(Color(0.85, 0.8, 0.7), 0.0, 0.6), Vector3(-0.8 + s * 0.3, 0.6, 0.1), Vector3(0, 0, -s * 22.0)))
	for k in [[Vector3(0.45, -0.05, 0.1), Vector3(1.9, 1.0, 0.9), 0.0], [Vector3(0.9, 0.0, 0.1), Vector3(1.5, 1.5, 1.2), 0.0], [Vector3(1.3, 0.05, 0.1), Vector3(1.1, 1.9, 1.3), 0.0]]:
		r.add_child(_flame(k[0], k[1], 90.0 + k[2]))
	r.add_child(_flame(Vector3(0.55, -0.05, 0.25), Vector3(1.4, 0.55, 0.5), 90.0, Color(1.0, 0.9, 0.4), Color(1.0, 0.55, 0.1)))
	_glow(r, Color(1.0, 0.5, 0.1, 0.5), 3.4, Vector3(0.4, 0, -0.6))
	return r


func _ic_heart() -> Node3D:
	var r := Node3D.new()
	var h := _extrude(_heart_poly(1.0), 0.5, _mat(Color(0.95, 0.12, 0.2), 0.05, 0.22, 0.25), 0.07)
	h.rotation_degrees = Vector3(0, -14, 0)
	r.add_child(h)
	r.add_child(_mi(_sphere(0.17, 14, 7), _mat(Color(1, 1, 1), 0.0, 0.1, 1.5), Vector3(-0.4, 0.5, 0.55), Vector3.ZERO, Vector3(1, 0.7, 0.5)))
	_glow(r, Color(1.0, 0.2, 0.3, 0.5), 3.0, Vector3(0, 0, -0.5))
	return r


func _boot_body(col: Color) -> Node3D:
	var r := Node3D.new()
	var leather := _mat(col, 0.0, 0.55)
	var dark := _mat(col.darkened(0.55), 0.0, 0.6)
	var gold := _mat(Color(1.0, 0.8, 0.25), 0.7, 0.28, 0.2)
	r.add_child(_mi(_cyl(0.42, 0.46, 1.1), leather, Vector3(-0.1, 0.75, 0)))
	r.add_child(_mi(_box(0.78, 0.42, 1.25), leather, Vector3(0.0, 0.18, 0.35)))
	r.add_child(_mi(_sphere(0.4, 20, 10), leather, Vector3(0.0, 0.2, 0.95), Vector3.ZERO, Vector3(0.98, 0.95, 0.9)))
	r.add_child(_mi(_box(0.84, 0.12, 1.35), dark, Vector3(0.0, -0.06, 0.38)))
	r.add_child(_mi(_cyl(0.5, 0.5, 0.2), gold, Vector3(-0.1, 1.28, 0)))
	r.add_child(_mi(_cyl(0.48, 0.48, 0.1), gold, Vector3(-0.1, 0.62, 0)))
	r.add_child(_mi(_box(0.2, 0.2, 0.06), gold, Vector3(0.0, 0.62, 0.46)))
	return r


func _ic_boots() -> Node3D:
	var r := Node3D.new()
	var b := _boot_body(Color(0.62, 0.35, 0.16))
	b.rotation_degrees = Vector3(0, -38, 0)
	r.add_child(b)
	# alas
	var wing := PackedVector2Array([Vector2(0, 0), Vector2(0.5, 0.25), Vector2(1.0, 0.1), Vector2(0.8, 0.35), Vector2(1.15, 0.5), Vector2(0.7, 0.55),
		Vector2(0.95, 0.8), Vector2(0.4, 0.7), Vector2(0.15, 0.4)])
	for s in [-1.0, 1.0]:
		var w := _extrude(wing, 0.06, _mat(Color(1, 1, 1), 0.0, 0.4, 0.5), 0.0)
		w.position = Vector3(s * 0.45 - 0.1, 0.72, -0.1)
		w.scale = Vector3(s * 0.7, 0.7, 1.0)
		w.rotation_degrees = Vector3(0, 0, s * -10.0)
		r.add_child(w)
	_glow(r, Color(1.0, 0.85, 0.5, 0.3), 2.8, Vector3(0, 0.6, -0.6))
	return r


func _ic_magnet() -> Node3D:
	var r := Node3D.new()
	var poly := PackedVector2Array()
	poly.append(Vector2(-1.0, 0.8))
	poly.append(Vector2(-1.0, 0.0))
	for i in range(1, 24):
		var a := PI + PI * i / 24.0
		poly.append(Vector2(cos(a), sin(a)) * 1.0)
	poly.append(Vector2(1.0, 0.0))
	poly.append(Vector2(1.0, 0.8))
	poly.append(Vector2(0.55, 0.8))
	poly.append(Vector2(0.55, 0.0))
	for i in range(23, 0, -1):
		var a := PI + PI * i / 24.0
		poly.append(Vector2(cos(a), sin(a)) * 0.55)
	poly.append(Vector2(-0.55, 0.0))
	poly.append(Vector2(-0.55, 0.8))
	var body := _extrude(poly, 0.55, _mat(Color(0.92, 0.12, 0.14), 0.45, 0.25, 0.1), 0.05)
	r.add_child(body)
	for s in [-1.0, 1.0]:
		r.add_child(_mi(_box(0.46, 0.34, 0.6), _mat(Color(0.88, 0.92, 1.0), 0.9, 0.2), Vector3(s * 0.775, 0.86, 0)))
	for k in range(3):
		var bolt := _mi(_box(0.04, 0.22, 0.04), _mat(Color(0.5, 0.8, 1.0), 0.0, 0.2, 2.5), Vector3(-0.25 + 0.25 * k, 1.35 + 0.05 * (k % 2), 0.2))
		r.add_child(bolt)
	_glow(r, Color(0.4, 0.7, 1.0, 0.35), 2.8, Vector3(0, 0.3, -0.6))
	r.position.y = -0.2
	return r


func _ic_fury() -> Node3D:
	var r := Node3D.new()
	r.add_child(_flame(Vector3(0, 0.0, 0.0), Vector3(1.5, 2.3, 1.2), 0.0))
	r.add_child(_flame(Vector3(-0.45, -0.2, 0.1), Vector3(0.9, 1.5, 0.8), 14.0))
	r.add_child(_flame(Vector3(0.45, -0.25, 0.1), Vector3(0.85, 1.35, 0.8), -16.0))
	r.add_child(_flame(Vector3(0.0, -0.25, 0.3), Vector3(0.8, 1.3, 0.6), 0.0, Color(1.0, 0.95, 0.5), Color(1.0, 0.7, 0.15)))
	_glow(r, Color(1.0, 0.35, 0.1, 0.55), 3.2, Vector3(0, 0, -0.6))
	return r


func _ic_shield() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("items/shield_badge_color.gltf", Vector3.ZERO, Vector3(0, -12, 0), 1.7))
	_glow(r, Color(0.35, 0.65, 1.0, 0.4), 2.8, Vector3(0, 0, -0.6))
	return r


func _ic_clock() -> Node3D:
	var r := Node3D.new()
	var gold := _mat(Color(1.0, 0.8, 0.22), 0.8, 0.22, 0.15)
	var face := Node3D.new()
	face.add_child(_mi(_torus(0.82, 1.0), gold, Vector3.ZERO, Vector3(90, 0, 0)))
	face.add_child(_mi(_cyl(0.84, 0.84, 0.12), _mat(Color(0.97, 0.95, 0.9), 0.0, 0.4), Vector3(0, 0, -0.04), Vector3(90, 0, 0)))
	face.add_child(_mi(_box(0.1, 0.52, 0.06), _mat(Color(0.12, 0.08, 0.2), 0.0, 0.4), Vector3(0.0, 0.2, 0.08)))
	face.add_child(_mi(_box(0.36, 0.1, 0.06), _mat(Color(0.12, 0.08, 0.2), 0.0, 0.4), Vector3(0.14, -0.02, 0.1)))
	face.add_child(_mi(_sphere(0.09, 12, 6), _mat(Color(0.8, 0.2, 0.2), 0.3, 0.3), Vector3(0, 0, 0.14)))
	for i in range(12):
		var a := TAU * i / 12.0
		face.add_child(_mi(_box(0.06, 0.14 if i % 3 == 0 else 0.08, 0.04), _mat(Color(0.2, 0.15, 0.3)), Vector3(sin(a) * 0.68, cos(a) * 0.68, 0.07), Vector3(0, 0, -rad_to_deg(a))))
	r.add_child(face)
	r.add_child(_mi(_cyl(0.16, 0.16, 0.3), gold, Vector3(0, 1.12, 0)))
	r.add_child(_mi(_cyl(0.1, 0.1, 0.16), gold, Vector3(0.78, 0.78, 0), Vector3(0, 0, -45)))
	_glow(r, Color(1.0, 0.85, 0.4, 0.35), 3.0, Vector3(0, 0, -0.6))
	r.rotation_degrees = Vector3(0, -18, 0)
	return r


func _ic_clover() -> Node3D:
	var r := Node3D.new()
	var shades := [_mat(Color(0.16, 0.78, 0.3), 0.05, 0.28, 0.2), _mat(Color(0.3, 0.92, 0.4), 0.05, 0.28, 0.3)]
	for i in range(4):
		var a := TAU * i / 4.0 + PI / 4.0
		var h := _extrude(_heart_poly(0.7), 0.3, shades[i % 2], 0.06)
		h.rotation = Vector3(0, 0, a + PI)
		h.position = Vector3(cos(a) * 0.68, sin(a) * 0.68, 0.0)
		r.add_child(h)
	r.add_child(_mi(_cyl(0.06, 0.08, 1.0), _mat(Color(0.15, 0.55, 0.2)), Vector3(0.25, -1.0, -0.05), Vector3(0, 0, 18)))
	_glow(r, Color(0.3, 1.0, 0.45, 0.4), 2.8, Vector3(0, 0, -0.5))
	return r


func _ic_regen() -> Node3D:
	var r := Node3D.new()
	var t := 0.34
	var L := 0.95
	var cross := PackedVector2Array([Vector2(-t, L), Vector2(t, L), Vector2(t, t), Vector2(L, t), Vector2(L, -t), Vector2(t, -t),
		Vector2(t, -L), Vector2(-t, -L), Vector2(-t, -t), Vector2(-L, -t), Vector2(-L, t), Vector2(-t, t)])
	r.add_child(_extrude(cross, 0.4, _mat(Color(0.25, 0.9, 0.45), 0.05, 0.25, 0.7), 0.07))
	for p in [Vector3(-0.9, 0.9, 0.2), Vector3(0.95, 0.7, 0.2), Vector3(0.7, -0.95, 0.2), Vector3(-1.0, -0.5, 0.2)]:
		r.add_child(_mi(_sphere(0.09, 10, 5), _mat(Color(0.7, 1.0, 0.8), 0.0, 0.2, 2.0), p))
	_glow(r, Color(0.3, 1.0, 0.5, 0.55), 3.2, Vector3(0, 0, -0.5))
	return r


func _ic_greed() -> Node3D:
	var r := Node3D.new()
	var g := _mat(Color(1.0, 0.8, 0.2), 0.9, 0.25, 0.25)
	for i in range(6):
		var c := _mi(_cyl(0.6, 0.6, 0.15), g, Vector3(sin(i * 2.1) * 0.05, -0.8 + i * 0.19, cos(i * 1.7) * 0.05), Vector3(0, i * 17.0, 0))
		r.add_child(c)
		r.add_child(_mi(_torus(0.5, 0.6), _mat(Color(0.85, 0.6, 0.12), 0.9, 0.3), c.position + Vector3(0, 0.0, 0), Vector3(0, 0, 0), Vector3(1, 0.5, 1)))
	r.add_child(_coin_face(Vector3(0.0, 0.45, 0.55), Vector3(-70, 12, 0), 1.0))
	_glow(r, Color(1.0, 0.85, 0.3, 0.55), 3.0, Vector3(0, 0.2, -0.5))
	return r


func _ic_sword() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("weapons/sword_B.gltf", Vector3.ZERO, Vector3(0, 0, -40), 1.0))
	return r


func _ic_axe() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("items/axe_2handed.gltf", Vector3.ZERO, Vector3(0, 0, -35), 1.0))
	return r


func _ic_daggers() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("weapons/dagger_A.gltf", Vector3(-0.15, 0, 0), Vector3(0, 0, 35), 1.0))
	r.add_child(_prop("weapons/dagger_A.gltf", Vector3(0.15, 0, 0.1), Vector3(0, 0, -35), 1.0))
	return r


func _ic_staff() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("items/staff.gltf", Vector3.ZERO, Vector3(0, 0, -38), 1.0))
	return r


func _ic_bow() -> Node3D:
	var r := Node3D.new()
	# el modelo del arco esta tumbado: se pone de frente y algo inclinado
	var bow := _prop("items/bow_withString.gltf", Vector3.ZERO, Vector3(90, 0, 0), 1.0)
	var tilt := Node3D.new()
	tilt.rotation_degrees = Vector3(0, 0, -30)
	tilt.add_child(bow)
	r.add_child(tilt)
	return r


func _ic_hammer() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("weapons/hammer_A.gltf", Vector3.ZERO, Vector3(0, 0, -35), 1.0))
	return r


func _ic_spear() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("weapons/spear_A.gltf", Vector3.ZERO, Vector3(0, 0, -40), 1.0))
	return r


func _char_parts(path: String, keep: Array, rot := Vector3.ZERO) -> Node3D:
	var n: Node3D = Models.scene(path).instantiate()
	for mi in Models.meshes(n):
		var ok := false
		for k in keep:
			if String(mi.name).ends_with(k):
				ok = true
		mi.visible = ok
		if ok:
			for i in range(mi.mesh.get_surface_count()):
				mi.set_surface_override_material(i, Models.toon(mi.mesh.surface_get_material(i)))
	var holder := Node3D.new()
	holder.add_child(n)
	holder.rotation_degrees = rot
	return holder


func _ic_helmet() -> Node3D:
	var r := Node3D.new()
	r.add_child(_char_parts("chars/Knight.glb", ["Helmet", "HelmetVisor", "Head"], Vector3(0, -25, 0)))
	return r


func _ic_armor() -> Node3D:
	var r := Node3D.new()
	r.add_child(_char_parts("chars/Knight.glb", ["Body"], Vector3(0, -20, 0)))
	return r


func _ic_gloves() -> Node3D:
	var r := Node3D.new()
	var leather := _mat(Color(0.66, 0.38, 0.17), 0.0, 0.55)
	var gold := _mat(Color(1.0, 0.8, 0.25), 0.8, 0.25, 0.2)
	r.add_child(_mi(_sphere(0.55, 24, 12), leather, Vector3(0, 0, 0), Vector3.ZERO, Vector3(1.0, 0.85, 0.75)))
	for i in range(4):
		var x := -0.4 + 0.265 * i
		var h := 0.62 - 0.06 * absf(i - 1.5)
		var f := CapsuleMesh.new()
		f.radius = 0.13
		f.height = h * 1.1
		r.add_child(_mi(f, leather, Vector3(x, 0.52 + h * 0.2, 0.02), Vector3(0, 0, 0)))
	var th := CapsuleMesh.new()
	th.radius = 0.14
	th.height = 0.6
	r.add_child(_mi(th, leather, Vector3(0.62, 0.0, 0.1), Vector3(0, 0, -62)))
	r.add_child(_mi(_cyl(0.52, 0.56, 0.5), _mat(Color(0.4, 0.22, 0.1), 0.0, 0.6), Vector3(0, -0.62, 0)))
	r.add_child(_mi(_cyl(0.58, 0.58, 0.16), gold, Vector3(0, -0.4, 0)))
	r.add_child(_mi(_box(0.6, 0.12, 0.1), gold, Vector3(0, 0.1, 0.5)))
	r.rotation_degrees = Vector3(0, -20, 8)
	return r


func _ic_ring() -> Node3D:
	var r := Node3D.new()
	var gold := _mat(Color(1.0, 0.8, 0.22), 0.9, 0.2, 0.15)
	r.add_child(_mi(_torus(0.55, 0.85), gold, Vector3(0, -0.15, 0), Vector3(90, 0, 0)))
	var gem := _mi(_sphere(0.38, 6, 3), _mat(Color(0.85, 0.3, 1.0), 0.1, 0.1, 1.6), Vector3(0, 0.78, 0), Vector3(0, 30, 0), Vector3(1.0, 1.25, 1.0))
	r.add_child(gem)
	for s in [-1.0, 1.0]:
		r.add_child(_mi(_sphere(0.14, 8, 4), _mat(Color(0.35, 0.8, 1.0), 0.1, 0.1, 1.4), Vector3(s * 0.42, 0.6, 0)))
	_glow(r, Color(0.8, 0.4, 1.0, 0.5), 2.4, Vector3(0, 0.7, -0.4))
	r.rotation_degrees = Vector3(-20, 0, 0)
	return r


func _ic_hero(id: String) -> Node3D:
	var h: Dictionary = Data.HEROES[id]
	var c := Models.character({"model": h.model, "hide": h.get("hide", [])}, false)
	var r: Node3D = c.root
	c.anim.autoplay = "Idle_A"
	r.rotation_degrees = Vector3(0, 16, 0)
	r.set_meta("cam", [Vector3(0, 1.85, 0), 0.95, Vector3(0.12, 0.1, 1.0)])
	return r


func _chest(path: String, glow_col: Color) -> Node3D:
	var r := Node3D.new()
	var c := _prop(path, Vector3.ZERO, Vector3(0, -28, 0), 1.0)
	r.add_child(c)
	_glow(r, glow_col, 4.0, Vector3(0, 0.3, -0.6))
	return r


func _ic_chest1() -> Node3D:
	return _chest("dungeon/chest.gltf", Color(1.0, 0.7, 0.3, 0.25))


func _ic_chest2() -> Node3D:
	return _chest("dungeon/chest_large.gltf", Color(0.7, 0.85, 1.0, 0.35))


func _ic_chest3() -> Node3D:
	return _chest("dungeon/chest_large_gold.gltf", Color(1.0, 0.8, 0.3, 0.6))


func _coin_face(pos: Vector3, rot: Vector3, scl: float) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot
	n.scale = Vector3.ONE * scl
	var gold := _mat(Color(1.0, 0.78, 0.16), 0.25, 0.3, 0.45)
	n.add_child(_mi(_cyl(0.8, 0.8, 0.16, 36), gold))
	n.add_child(_mi(_torus(0.62, 0.8), _mat(Color(1.0, 0.86, 0.35), 0.25, 0.25, 0.6), Vector3(0, 0.0, 0), Vector3(0, 0, 0), Vector3(1, 0.7, 1)))
	n.add_child(_mi(_cyl(0.58, 0.58, 0.19, 36), _mat(Color(0.95, 0.62, 0.08), 0.2, 0.35, 0.3)))
	var star := PackedVector2Array()
	for i in range(10):
		var a := TAU * i / 10.0 - PI / 2.0
		var rad := 0.4 if i % 2 == 0 else 0.17
		star.append(Vector2(cos(a), sin(a)) * rad)
	var st := _extrude(star, 0.07, _mat(Color(1.0, 0.92, 0.5), 0.2, 0.25, 0.8), 0.0)
	st.rotation_degrees = Vector3(90, 0, 0)
	st.position = Vector3(0, 0.11, 0)
	n.add_child(st)
	return n


func _ic_coin() -> Node3D:
	var r := Node3D.new()
	r.add_child(_coin_face(Vector3.ZERO, Vector3(-80, 22, 0), 1.0))
	_glow(r, Color(1.0, 0.85, 0.3, 0.45), 2.6, Vector3(0, 0, -0.5))
	return r


func _ic_skull() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("halloween/skull.gltf", Vector3.ZERO, Vector3(-10, -25, 0), 1.0))
	return r


func _ic_potion() -> Node3D:
	var r := Node3D.new()
	r.add_child(_prop("items/potion_large_red.gltf", Vector3.ZERO, Vector3(0, -20, 6), 1.0))
	_glow(r, Color(1.0, 0.2, 0.2, 0.4), 2.6, Vector3(0, 0.3, -0.5))
	return r


# ------------------------------------------------------------------ RENDER

func _bounds(n: Node, tr: Transform3D, acc: Array) -> void:
	if n is Node3D:
		tr = tr * (n as Node3D).transform
	if n is MeshInstance3D and n.visible and not n.has_meta("nobounds") and n.mesh != null:
		var a: AABB = tr * (n as MeshInstance3D).get_aabb()
		acc.append(a)
	for c in n.get_children():
		if c is Node3D and not c.visible:
			continue
		_bounds(c, tr, acc)


func _render(name: String, builder: Callable) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.86, 1.0)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -32, 0)
	key.light_energy = 1.7
	key.light_color = Color(1.0, 0.96, 0.88)
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, 145, 0)
	fill.light_energy = 0.7
	fill.light_color = Color(0.65, 0.78, 1.0)
	vp.add_child(fill)
	var content: Node3D = builder.call()
	vp.add_child(content)
	var acc: Array = []
	_bounds(content, Transform3D.IDENTITY, acc)
	var ab := AABB()
	for i in range(acc.size()):
		ab = acc[i] if i == 0 else ab.merge(acc[i])
	if acc.is_empty():
		ab = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	var center := ab.get_center()
	var rad := maxf(ab.size.length() * 0.5, 0.2)
	var dir := Vector3(0.0, 0.22, 1.0).normalized()
	if content.has_meta("cam"):
		var co: Array = content.get_meta("cam")
		center = co[0]
		rad = co[1]
		dir = (co[2] as Vector3).normalized()
	var cam := Camera3D.new()
	cam.fov = 28.0
	var dist := rad / sin(deg_to_rad(cam.fov * 0.5)) * 0.97
	vp.add_child(cam)
	cam.transform = Transform3D(Basis(), center + dir * dist).looking_at(center)
	return vp


## Genera todos los iconos. Se espera con await.
func build_all() -> void:
	if done:
		return
	_glow_tex = load("res://assets/sprites/fx_glow.png")
	var dir := "user://icons_%s" % CACHE_VER
	DirAccess.make_dir_recursive_absolute(dir)
	var defs := _defs()
	var missing: Array = []
	for n in defs.keys():
		var path := "%s/%s.png" % [dir, n]
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img != null and not img.is_empty():
				tex[n] = ImageTexture.create_from_image(img)
				continue
		missing.append(n)
	if missing.is_empty() or DisplayServer.get_name() == "headless":
		progress = 1.0
		done = true
		finished.emit()
		return
	fx = FxScript.new()
	add_child(fx)
	await get_tree().process_frame
	if fx.noise_tex != null and fx.noise_tex.get_image() == null:
		await fx.noise_tex.changed
	var total := missing.size()
	var i := 0
	while i < total:
		var batch: Array = missing.slice(i, i + 6)
		var vps: Array = []
		for n in batch:
			vps.append(_render(n, defs[n]))
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for k in range(batch.size()):
			var vp: SubViewport = vps[k]
			var img := vp.get_texture().get_image()
			if img != null and not img.is_empty():
				img.save_png("%s/%s.png" % [dir, batch[k]])
				tex[batch[k]] = ImageTexture.create_from_image(img)
			vp.queue_free()
		i += 6
		progress = float(mini(i, total)) / float(total)
	fx.queue_free()
	fx = null
	progress = 1.0
	done = true
	finished.emit()
