extends Node
## Iconos 3D: cada icono es un modelo con luces y materiales reales renderizado una vez
## (y guardado en cache). Los de los poderes (s_*, e_*) son dibujos de tools/skill_icons.py. Si el render no esta disponible se usan los dibujos 2D de respaldo.

const FxScript = preload("res://scripts/fx.gd")
const Data = preload("res://scripts/data.gd")
const SIZE := 160
const CACHE_VER := "v7"
const BAKED := "res://assets/icons3d/%s.png"   # si cambia un icono hay que volver a hacerlos (borrar y copiar user://icons_*)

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


# ------------------------------------------------------------------ DEFINICIONES

func _defs() -> Dictionary:
	return {
		"i_sword": _ic_sword, "i_axe": _ic_axe, "i_daggers": _ic_daggers, "i_staff": _ic_staff, "i_bow": _ic_bow, "i_hammer": _ic_hammer, "i_spear": _ic_spear, "i_helmet": _ic_helmet, "i_armor": _ic_armor,
		"i_gloves": _ic_gloves, "i_boots": _ic_boots, "i_ring": _ic_ring,
		"meat": _ic_potion, "i_turret": _ic_turret, "i_grenade": _ic_grenade,
		"h_novato": func(): return _ic_hero("novato"), "h_knight": func(): return _ic_hero("knight"), "h_barbarian": func(): return _ic_hero("barbarian"),
		"h_rogue": func(): return _ic_hero("rogue"), "h_mage": func(): return _ic_hero("mage"),
		"h_necro": func(): return _ic_hero("necro"),
		"h_ranger": func(): return _ic_hero("ranger"),
	}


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
	var gun := _prop("guns/Gun_Pistol.gltf", Vector3.ZERO, Vector3(0, 90, 0), 1.0)
	var tilt := Node3D.new()
	tilt.rotation_degrees = Vector3(0, -18, 24)
	tilt.add_child(gun)
	r.add_child(tilt)
	return r


func _ic_turret() -> Node3D:
	var r := Node3D.new()
	var t := Node3D.new()
	t.rotation_degrees = Vector3(0, -32, 0)
	t.add_child(_prop("items/turret_base.gltf"))
	for s in [-1.0, 1.0]:
		t.add_child(_prop("guns/Gun_Pistol.gltf", Vector3(0.34 * s, 0.8, 0.12), Vector3.ZERO, 1.2))
	r.add_child(t)
	_glow(r, Color(1.0, 0.7, 0.3, 0.35), 3.0, Vector3(0, 0.6, -0.8))
	return r


func _ic_grenade() -> Node3D:
	var r := Node3D.new()
	var b := _prop("items/smokebomb.gltf", Vector3.ZERO, Vector3(0, 0, -16), 1.0)
	r.add_child(b)
	_glow(r, Color(1.0, 0.45, 0.1, 0.5), 2.2, Vector3(0, 0.3, -0.5))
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
	var def := {"model": h.model, "hide": h.get("hide", [])}
	if id in ["ranger", "necro"]:
		# el modelo trae capucha de arquero: se retrata con su sombrero
		def["outfit"] = {"cls": id, "gear": {"casco": 1, "armadura": 1, "guantes": 1, "botas": 1}}
	var c := Models.character(def, false)
	var r: Node3D = c.root
	c.anim.autoplay = "Idle_A"
	r.rotation_degrees = Vector3(0, 16, 0)
	r.set_meta("cam", [Vector3(0, 1.85, 0), 0.95, Vector3(0.12, 0.1, 1.0)])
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
	var defs := _defs()
	var missing: Array = []
	for n in defs.keys():
		# los retratos vienen ya hechos: dibujarlos en el telefono tardaba y con algunos graficos cerraba el juego
		if ResourceLoader.exists(BAKED % n):
			tex[n] = load(BAKED % n)
			continue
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
	DirAccess.make_dir_recursive_absolute(dir)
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
