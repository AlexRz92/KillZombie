extends Node
## Hornea las islas del mapa de aventura (assets/ui/isle_*.png). Son dioramas 3D con los modelos del juego;
## se guardan como imagen para que el mapa no pese en el telefono.
## godot --path . --rendering-method gl_compatibility res://test/bake_islands.tscn   (BAKE_DIR = carpeta de salida)

const Data = preload("res://scripts/data.gd")
const World = preload("res://scripts/world.gd")
const SIZE := Vector2i(1280, 1240)
var w: Node3D       # solo por sus ayudantes de formas
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	w = World.new()
	w.glow_tex = load("res://assets/sprites/fx_glow.png")
	var only := OS.get_environment("BAKE_ONLY")
	for d in [["pradera", _meadow], ["cementerio", _graves], ["desierto", _desert], ["volcan", _volcano], ["cumbres", _peaks], ["ciudadela", _citadel]]:
		if only != "" and only != d[0]:
			continue
		rng.seed = 7
		await _bake(d[0], d[1])
	get_tree().quit()


func _bake(id: String, build: Callable) -> void:
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a9b4ff")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 38, 0)
	sun.light_color = Color("#ffeccb")
	sun.light_energy = 0.92
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 60.0
	vp.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-12, -140, 0)
	rim.light_color = Color("#8fa8ff")
	rim.light_energy = 0.45
	vp.add_child(rim)
	var root := Node3D.new()
	vp.add_child(root)
	build.call(root)
	var cam := Camera3D.new()
	cam.fov = 22.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 18.5, 41.0), Vector3(0, -1.1, 0))
	for i in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.fix_alpha_edges()
	img.resize(SIZE.x / 2, SIZE.y / 2, Image.INTERPOLATE_LANCZOS)
	img.save_png(OS.get_environment("BAKE_DIR") + "/isle_%s.png" % id)
	vp.queue_free()


## Roca flotante: cesped irregular arriba, franja de tierra y piedra que se afila hacia abajo.
func _land(root: Node3D, top: Color, edge: Color, soil: Color, stone: Color, radius := 6.6) -> void:
	var n := 40
	var ph := rng.randf() * TAU
	var base: Array = []
	for i in range(n):
		var a := TAU * i / n
		base.append(radius * (1.0 + 0.05 * sin(a * 3.0 + ph) + 0.035 * sin(a * 5.0 + ph * 2.0) + rng.randf_range(-0.012, 0.012)))
	# [altura, escala, desorden, color de la franja que empieza aqui]
	var rings := [[0.0, 0.965, 0.0, edge], [-0.12, 1.0, 0.0, edge], [-0.55, 0.985, 0.05, soil], [-1.1, 0.95, 0.08, soil.darkened(0.2)], [-1.9, 0.9, 0.16, stone],
		[-3.0, 0.74, 0.22, stone.darkened(0.12)], [-4.2, 0.5, 0.22, stone.darkened(0.25)], [-5.4, 0.25, 0.2, stone.darkened(0.35)], [-6.5, 0.04, 0.0, stone]]
	var pts: Array = []
	for k in range(rings.size()):
		var row: Array = []
		for i in range(n):
			var a := TAU * i / n
			var j: float = rings[k][2]
			var chunk := sin(floor(i / 3.0) * 12.9898 + k * 4.1) * j
			var r: float = base[i] * (rings[k][1] + chunk * 0.45)
			row.append(Vector3(cos(a) * r, rings[k][0] + chunk * 1.1 * float(k > 2), sin(a) * r))
		pts.append(row)
	var tri := func(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
		var nr := (c - a).cross(b - a).normalized()
		for p in [a, b, c]:
			st.set_normal(nr)
			st.add_vertex(p)
	for k in range(rings.size() - 1):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(n):
			var i2 := (i + 1) % n
			tri.call(st, pts[k][i], pts[k][i2], pts[k + 1][i])
			tri.call(st, pts[k][i2], pts[k + 1][i2], pts[k + 1][i])
		_mesh(root, st.commit(), rings[k][3])
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		tri.call(st2, Vector3.ZERO, pts[0][(i + 1) % n], pts[0][i])
	_mesh(root, st2.commit(), top)
	# manchas mas claras para que el suelo no sea plano
	for i in range(9):
		var p := _on(radius * 0.72)
		var c := CylinderMesh.new()
		c.top_radius = rng.randf_range(0.5, 1.3)
		c.bottom_radius = c.top_radius
		c.height = 0.02
		c.radial_segments = 9
		var mi := _mesh(root, c, top.lightened(0.09) if i % 2 == 0 else top.darkened(0.1))
		mi.position = Vector3(p.x, 0.012 + i * 0.002, p.y)


func _mesh(root: Node3D, m: Mesh, col: Color, emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var mt := StandardMaterial3D.new()
	mt.albedo_color = col
	mt.roughness = 0.95
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emit > 0.0:
		mt.emission_enabled = true
		mt.emission = col
		mt.emission_energy_multiplier = emit
	mi.material_override = mt
	root.add_child(mi)
	return mi


func _on(r: float) -> Vector2:
	return Vector2.RIGHT.rotated(rng.randf() * TAU) * sqrt(rng.randf()) * r


func _put(root: Node3D, path: String, x: float, z: float, sc: float, rot := 0.0, fit := false, tint := Color.WHITE) -> Node3D:
	return w._place(root, path, Vector2(x, z), rot, sc, true, fit, tint)


func _who(root: Node3D, model: String, x: float, z: float, sc: float, rot: float, anim := "Idle_A") -> void:
	var def: Dictionary = Data.MODELS[model].duplicate()
	def["scale"] = sc
	var c: Dictionary
	if def.has("beast"):
		c = preload("res://scripts/beasts.gd").build(def.beast, sc)
	else:
		c = preload("res://scripts/creatures.gd").build(def) if def.has("file") else Models.character(def)
	if def.has("file") or def.has("beast"):
		anim = "walk"
	c.root.position = Vector3(x, 0, z)
	c.root.rotation.y = rot
	root.add_child(c.root)
	if c.anim.has_animation(anim):
		c.anim.play(anim)
	c.anim.seek(0.7, true)


## Camino de losas que cruza la isla.
func _path(root: Node3D, col: Color, from: Vector2, to: Vector2, bend: float) -> void:
	for i in range(13):
		var u := i / 12.0
		var p := from.lerp(to, u) + (to - from).orthogonal().normalized() * sin(u * PI) * bend
		var c := CylinderMesh.new()
		c.top_radius = rng.randf_range(0.34, 0.48)
		c.bottom_radius = c.top_radius + 0.05
		c.height = 0.1
		c.radial_segments = 7
		var mi := _mesh(root, c, col.lightened(rng.randf_range(0.0, 0.14)))
		mi.position = Vector3(p.x, 0.05, p.y)
		mi.rotation.y = rng.randf() * TAU


func _meadow(root: Node3D) -> void:
	_land(root, Color(0.36, 0.62, 0.2), Color(0.28, 0.5, 0.15), Color(0.5, 0.32, 0.19), Color(0.42, 0.38, 0.42))
	_path(root, Color(0.72, 0.6, 0.42), Vector2(-0.6, 6.0), Vector2(1.2, -1.0), 1.0)
	for t in [[-4.4, -2.4, 0, 1.0], [-3.0, -4.2, 2, 1.1], [-5.2, 0.3, 4, 0.85], [3.4, -4.0, 1, 1.05], [5.0, -1.9, 3, 0.9], [0.0, -5.4, 5, 1.0], [5.3, 1.0, 2, 0.75]]:
		_put(root, World.TREES[t[2]], t[0], t[1], t[3], rng.randf() * TAU)
	for i in range(8):
		var p := Vector2.RIGHT.rotated(TAU * i / 8.0 + 0.3) * 5.3
		_put(root, World.BUSHES[i % 5], p.x, p.y, 1.1, rng.randf() * TAU, true)
	for q in [[-4.3, 3.2, 1.3], [4.4, 3.2, 1.0], [2.5, 4.9, 0.7]]:
		_put(root, World.ROCKS[int(q[2] * 10) % 6], q[0], q[1], q[2], 0.0, true)
	for q in [[-2.8, 1.0], [-3.5, 2.0]]:
		_put(root, World.GRAVES[0], q[0], q[1], 0.7, 0.3)
	_who(root, "king", 1.0, -0.6, 1.12, -0.12)
	_who(root, "zA", -1.9, 2.9, 1.05, -0.3)
	_who(root, "zC", 3.3, 1.9, 1.05, 0.3)


func _graves(root: Node3D) -> void:
	_land(root, Color(0.24, 0.34, 0.33), Color(0.17, 0.25, 0.27), Color(0.27, 0.21, 0.25), Color(0.28, 0.27, 0.38))
	_path(root, Color(0.45, 0.46, 0.58), Vector2(0.5, 6.0), Vector2(-1.2, -1.6), -0.9)
	_put(root, "halloween/crypt.gltf", -1.6, -3.0, 5.2, 0.12, true)
	for q in [[2.2, -3.2], [3.7, -2.7], [5.0, -1.2], [2.9, -1.2], [4.4, 0.6], [-4.9, 1.0], [-4.2, 2.8]]:
		_put(root, World.GRAVES[rng.randi() % 5], q[0], q[1], 0.75, rng.randf_range(-0.25, 0.25))
	for q in [[-5.3, -1.6, 0, 1.0], [4.4, -4.0, 1, 1.0], [5.1, 2.6, 2, 0.8]]:
		_put(root, World.DEAD_TREES[q[2]], q[0], q[1], q[3], rng.randf() * TAU, false, Color(0.62, 0.6, 0.8))
	for i in range(3):
		_put(root, World.FENCES[i], -3.4 + i * 2.6, 5.0 - absf(i - 1.0) * 0.5, 2.4, [0.25, 0.0, -0.25][i], true) if i != 1 else null
	for q in [[-3.9, -0.6], [1.0, -1.2]]:
		_put(root, "halloween/post_lantern.gltf", q[0], q[1], 0.75)
		var li := OmniLight3D.new()
		li.light_color = Color(0.4, 1.0, 0.75)
		li.light_energy = 1.6
		li.omni_range = 3.5
		li.position = Vector3(q[0], 1.9, q[1] + 0.6)
		root.add_child(li)
	_put(root, "halloween/pumpkin_orange_jackolantern.gltf", -2.6, 3.6, 1.0, 0.3, true)
	_put(root, "halloween/pumpkin_orange_jackolantern.gltf", 3.0, 3.8, 0.8, -0.3, true)
	_put(root, "halloween/skull.gltf", 0.2, 4.4, 0.6, 0.2, true, World.BONE_TINT)
	_who(root, "lich", 1.7, 1.2, 2.1, -0.1)
	for i in range(3):
		var sk := ["skel", "gA"][i % 2] as String
		if Data.MODELS.has(sk) and i < 2:
			_who(root, sk, [-2.4, 4.6][i], [1.8, 2.4][i], 1.05, [0.2, -0.3][i])


func _desert(root: Node3D) -> void:
	_land(root, Color(0.86, 0.66, 0.38), Color(0.76, 0.55, 0.3), Color(0.68, 0.43, 0.24), Color(0.56, 0.36, 0.26))
	# piramide escalonada con punta de oro
	for i in range(8):
		var s := 5.4 - i * 0.62
		var b := BoxMesh.new()
		b.size = Vector3(s, 0.56, s)
		var mi := _mesh(root, b, Color(0.88, 0.68, 0.42).lightened(0.05 * (i % 2)))
		mi.position = Vector3(-2.0, 0.28 + i * 0.56, -2.3)
		mi.rotation.y = 0.55
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.75
	tip.height = 0.9
	tip.radial_segments = 4
	var tm := _mesh(root, tip, Color(1.0, 0.76, 0.2), 0.35)
	tm.position = Vector3(-2.0, 4.9, -2.3)
	tm.rotation.y = 0.55 + PI / 4.0
	var door := BoxMesh.new()
	door.size = Vector3(1.0, 1.35, 0.5)
	var dm := _mesh(root, door, Color(0.24, 0.13, 0.12))
	dm.position = Vector3(-0.62, 0.66, -0.2)
	dm.rotation.y = 0.55
	var cells := {}
	w._obelisk(root, Vector2(3.9, -3.3), cells)
	for q in [[5.2, -0.4, 0.8], [-5.5, 0.9, 0.95], [-4.0, 3.6, 0.7], [2.0, -5.2, 0.8], [4.6, 3.0, 0.6]]:
		w._cactus(root, Vector2(q[0], q[1]), q[2], rng, cells)
	for q in [[-2.6, 4.6, 1.2], [5.4, 1.4, 1.0], [0.8, 5.3, 0.6]]:
		_put(root, World.ROCKS[int(q[2] * 10) % 6], q[0], q[1], q[2], 0.0, true, World.SAND_ROCK)
	_put(root, "halloween/ribcage.gltf", -3.4, 1.9, 1.5, 0.6, true, World.BONE_TINT)
	_path(root, Color(0.75, 0.57, 0.36), Vector2(0.6, 6.1), Vector2(0.0, 0.8), -0.5)
	_who(root, "pharaoh", 2.4, 0.9, 2.0, -0.1)
	_who(root, "mA", -1.4, 3.0, 1.05, 0.2)
	_who(root, "mB", 3.6, 4.0, 1.05, -0.3)


func _peaks(root: Node3D) -> void:
	w.theme = "cumbres"
	_land(root, Color(0.66, 0.78, 0.93), Color(0.56, 0.68, 0.86), Color(0.42, 0.5, 0.66), Color(0.34, 0.4, 0.56))
	var S = World.Scenery
	# montaña de tres picos nevados
	for q in [[-2.0, -3.0, 3.0, 5.0], [1.4, -3.6, 2.5, 4.0], [-4.4, -2.0, 1.9, 3.1]]:
		for part in [[q[2], 0.0, q[3], Color(0.44, 0.52, 0.68), 0.0], [q[2] * 0.52, 0.0, q[3] * 0.53, Color(0.95, 0.98, 1.0), q[3] * 0.49]]:
			var c := CylinderMesh.new()
			c.bottom_radius = part[0]
			c.top_radius = part[1]
			c.height = part[2]
			c.radial_segments = 7
			var mi := _mesh(root, c, part[3])
			mi.position = Vector3(q[0], part[4] + part[2] / 2.0, q[1])
			mi.rotation.y = q[0]
	S.pond(w, root, Vector2(2.9, 2.0), 1.7, rng)
	var cells := {}
	for q in [[-4.9, 1.2, 0.75], [4.9, -0.8, 0.85], [0.3, 4.9, 0.55]]:
		S.crystals(w, root, Vector2(q[0], q[1]), rng, cells, q[2])
	for q in [[3.6, -3.8, 0], [5.1, -2.5, 2], [-3.6, 3.7, 1], [-5.2, 2.9, 4]]:
		S.snow(_put(root, World.TREES[q[2]], q[0], q[1], 0.95, rng.randf() * TAU, false, Color(0.55, 0.74, 0.82)))
	for q in [[2.2, 5.0, 1.0], [-2.0, 4.9, 0.8], [5.5, 1.4, 1.0]]:
		S.snow(_put(root, World.ROCKS[int(q[2] * 10) % 6], q[0], q[1], q[2], 0.0, true, Color(0.5, 0.58, 0.74)))
	_who(root, "hielo", -0.6, 1.3, 1.25, 0.05)
	_who(root, "wolf", 3.2, 3.9, 1.05, -0.4)
	_who(root, "hA", -2.9, 2.0, 1.0, 0.3)


func _citadel(root: Node3D) -> void:
	w.theme = "ciudadela"
	_land(root, Color(0.36, 0.31, 0.43), Color(0.28, 0.23, 0.36), Color(0.3, 0.22, 0.34), Color(0.24, 0.19, 0.32))
	var S = World.Scenery
	var cells := {}
	var st: Color = S.STONE.ciudadela
	_path(root, Color(0.5, 0.45, 0.58), Vector2(0.4, 6.0), Vector2(0.0, -1.2), 0.4)
	# muralla con puerta entre dos torres
	for q in [["wall_archedwindow_gated", -3.25, 0.0], ["wall_doorway", 0.0, 0.0], ["wall_archedwindow_gated", 3.25, 0.0]]:
		S.put(w, root, q[0], Vector2(q[1], -2.4), q[2], 0.82, st)
	for s in [-1.0, 1.0]:
		for i in range(3):
			var c := CylinderMesh.new()
			c.bottom_radius = 1.25 - 0.06 * i
			c.top_radius = 1.2 - 0.06 * i
			c.height = 1.4
			c.radial_segments = 8
			var mi := _mesh(root, c, Color(0.42, 0.37, 0.5).lightened(0.05 * (i % 2)))
			mi.position = Vector3(5.0 * s * 0.93, 0.7 + 1.4 * i, -2.5)
		var roof := CylinderMesh.new()
		roof.bottom_radius = 1.5
		roof.top_radius = 0.0
		roof.height = 1.7
		roof.radial_segments = 8
		_mesh(root, roof, Color(0.42, 0.14, 0.4)).position = Vector3(4.65 * s, 5.05, -2.5)
		S.torch(w, root, Vector3(1.64 * s, 1.9, -1.95), 0.0)
		var b: Node3D = S.put(w, root, "banner_patternA_red", Vector2(3.25 * s, -1.9), 0.0, 0.62, Color.WHITE)
		b.position.y = 0.7
		S.put(w, root, "pillar", Vector2(3.9 * s, 2.0), 0.0, 0.5, st)
		w._glow_at(root, Vector3(3.9 * s, 2.4, 2.0), Color(0.75, 0.35, 1.0, 0.8), 2.2)
	S.put(w, root, "barrel_large", Vector2(-4.7, 3.4), 0.3, 0.55)
	S.put(w, root, "crates_stacked", Vector2(4.7, 3.7), -0.4, 0.5)
	S.put(w, root, "rocks", Vector2(-2.4, 4.9), 0.6, 0.28, st.darkened(0.2))
	_who(root, "vampiro", 0.4, 0.9, 1.9, 0.0)
	_who(root, "cA", -2.4, 2.6, 1.0, 0.3)
	_who(root, "cB", 2.7, 3.2, 1.0, -0.3)


func _volcano(root: Node3D) -> void:
	_land(root, Color(0.23, 0.17, 0.2), Color(0.17, 0.12, 0.16), Color(0.3, 0.12, 0.1), Color(0.2, 0.15, 0.2))
	for i in range(7):
		var c := CylinderMesh.new()
		c.bottom_radius = 4.4 - i * 0.5
		c.top_radius = 3.95 - i * 0.5
		c.height = 0.85
		c.radial_segments = 9
		var mi := _mesh(root, c, Color(0.28, 0.19, 0.22).lightened(0.03 * (i % 2)))
		mi.position = Vector3(0, 0.42 + i * 0.85, -1.2)
		mi.rotation.y = i * 0.3
	var lava := CylinderMesh.new()
	lava.top_radius = 0.85
	lava.bottom_radius = 0.85
	lava.height = 0.12
	_mesh(root, lava, Color(1.0, 0.5, 0.08), 0.8).position = Vector3(0, 6.02, -1.2)
	# rios de lava que bajan serpenteando y se juntan en un charco
	for i in range(3):
		for k in range(60):
			var u := k / 59.0
			var a := 0.95 + i * 0.62 + sin(u * 7.0 + i * 2.0) * 0.1
			var rr := 0.75 + u * 3.75
			var s := SphereMesh.new()
			s.radius = 0.2 + 0.2 * u + 0.05 * sin(k * 0.7)
			s.height = s.radius * 1.1
			_mesh(root, s, Color(0.95, 0.26, 0.03).lerp(Color(1.0, 0.55, 0.08), 0.5 + 0.5 * sin(k * 0.45)), 0.55).position = Vector3(cos(a) * rr, 5.95 - u * 5.95, -1.2 + sin(a) * rr)
	for q in [[-4.6, 2.2, 1.6], [4.4, 2.6, 1.9], [1.8, 4.9, 1.1], [-2.2, 4.7, 1.2]]:
		_put(root, World.ROCKS[int(q[2] * 10) % 6], q[0], q[1], q[2], 0.0, true, Color(0.4, 0.3, 0.36))
	var cells := {}
	for q in [[-5.2, -1.0], [5.3, -0.6], [-3.9, 4.2]]:
		w._spikes(root, Vector2(q[0], q[1]), rng, cells)
	_put(root, World.DEAD_TREES[1], -5.0, 1.8, 0.8, 0.4, false, Color(0.3, 0.24, 0.26))
	_who(root, "caballero", 1.3, 2.6, 1.2, -0.1)
	_who(root, "imp", -1.9, 4.0, 0.62, 0.2)
	_who(root, "vA", 4.0, 3.6, 1.05, -0.3)
