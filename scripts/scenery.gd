extends RefCounted
## Ruinas, pueblos quemados y objetos que se rompen para todos los mapas, mas los dos mapas nuevos:
## Cumbres Heladas y Ciudadela Caida. w = world.gd (sus ayudantes de formas y choques).

const D := "dungeon/"
const SNOW_T := Color(0.72, 0.84, 1.0)
const WALLS := ["wall", "wall_cracked", "wall_arched", "wall_window_open", "wall_archedwindow_gated", "wall_gated"]
## Tono de la piedra por mapa
const STONE := {"pradera": Color(0.98, 0.96, 0.86), "cementerio": Color(0.6, 0.62, 0.8), "desierto": Color(1.0, 0.74, 0.46), "volcan": Color(0.46, 0.34, 0.38),
	"cumbres": Color(0.72, 0.84, 1.0), "ciudadela": Color(0.72, 0.66, 0.8)}
const WOOD := {"pradera": Color.WHITE, "cementerio": Color(0.72, 0.7, 0.86), "desierto": Color(1.0, 0.86, 0.66), "volcan": Color(0.6, 0.46, 0.44), "cumbres": Color(0.8, 0.88, 1.0), "ciudadela": Color(0.85, 0.78, 0.86)}
const BREAK := [["barrel_large", 1.15], ["barrel_small", 1.0], ["box_large", 1.1], ["box_small", 0.85], ["crates_stacked", 1.5], ["keg", 1.15]]

static var _snow: ShaderMaterial


## Nieve acumulada en lo que mira hacia arriba: una segunda capa encima del material.
static func snow_mat() -> ShaderMaterial:
	if _snow == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_back, specular_disabled;
varying float up;
void vertex() {
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = n.y;
	VERTEX += NORMAL * 0.02;
}
void fragment() {
	if (up < 0.42) discard;
	ALBEDO = mix(vec3(0.62, 0.74, 0.92), vec3(0.93, 0.96, 1.0), smoothstep(0.42, 0.8, up));
	ROUGHNESS = 0.9;
}
"""
		_snow = ShaderMaterial.new()
		_snow.shader = sh
	return _snow


static func snow(n: Node3D) -> Node3D:
	for mi in Models.meshes(n):
		for i in range(mi.mesh.get_surface_count()):
			var b: Material = mi.get_surface_override_material(i)
			if b == null or b.next_pass != null:
				continue
			var key := "snow%d" % b.get_instance_id()
			if not mi.has_meta("snowed"):
				mi.set_surface_override_material(i, _coat(b, key))
	return n


static var _coats := {}

static func _coat(b: Material, key: String) -> Material:
	if not _coats.has(key):
		var m: Material = b.duplicate()
		m.next_pass = snow_mat()
		_coats[key] = m
	return _coats[key]


static func put(w, root: Node3D, name: String, p: Vector2, rot: float, sc := 1.0, tint := Color.WHITE, shadow := true) -> Node3D:
	var n: Node3D = w._place(root, D + name + ".gltf", p, rot, sc, shadow, false, tint)
	if w.theme == "cumbres":
		snow(n)
	return n


## Muro recto de un tramo (4 x 4 a escala 1) con su hilera de choques.
static func wall(w, root: Node3D, name: String, p: Vector2, rot: float, sc: float, cells: Dictionary) -> Node3D:
	var n := put(w, root, name, p, rot, sc, STONE[w.theme])
	var d := Vector2(cos(rot), -sin(rot))
	for k in [-1.5, -0.5, 0.5, 1.5]:
		w._add_col(p + d * k * sc, 0.55 * sc, cells)
	w.tall.append([p, Models.meshes(n), 0.0, n])
	return n


static func breakable(w, root: Node3D, k: Vector2i, p: Vector2, rng: RandomNumberGenerator, idx: int) -> void:
	var key := "%d:%d:%d" % [k.x, k.y, idx]
	var b: Array = BREAK[rng.randi() % BREAK.size()]
	var rot := rng.randf() * TAU
	if w.smashed.has(key) or p.length() < 4.0:
		return
	var n := put(w, root, b[0], p, rot, float(b[1]) * 0.62, WOOD[w.theme])
	w.props.append({"pos": p, "node": n, "key": key, "gone": false, "col": Color(0.55, 0.36, 0.22) * WOOD[w.theme]})


## Objetos sueltos en cualquier trozo de cualquier mapa.
static func litter(w, k: Vector2i, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = w._hash(k.x, k.y, 41)
	if rng.randf() > 0.55:
		return
	var o := Vector2(k.x, k.y) * 16.0
	var c := o + Vector2(rng.randf_range(3, 13), rng.randf_range(3, 13))
	for i in range(rng.randi_range(1, 3)):
		breakable(w, root, k, w.push_out(c + Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.2, 1.2)), 0.9), rng, i)


## Ruina en L, abierta hacia la camara para que nunca tape al heroe.
static func ruin(w, k: Vector2i, root: Node3D, cells: Dictionary, rng: RandomNumberGenerator) -> void:
	var c := Vector2(k.x, k.y) * 16.0 + Vector2(8, 7)
	var s := 0.82
	var st: Color = STONE[w.theme]
	var mirror := 1.0 if rng.randf() < 0.5 else -1.0
	# suelo de losas, con huecos
	for i in range(3):
		for j in range(2):
			if rng.randf() < 0.22:
				continue
			var tile: String = ["floor_tile_large", "floor_tile_large", "floor_tile_large_rocks"][rng.randi() % 3]
			var t := put(w, root, tile, c + Vector2((i - 1) * 3.28, (j - 0.5) * 3.28 + 0.6), (rng.randi() % 4) * PI / 2.0, s, st.darkened(0.12), false)
			t.position.y = -0.04
	# pared del fondo
	for i in range(3):
		var n: String = WALLS[rng.randi() % WALLS.size()] if rng.randf() < 0.62 else "wall_broken"
		if i == 2 and rng.randf() < 0.5:
			n = "wall_half_endcap_sloped"
		wall(w, root, n, c + Vector2((i - 1) * 3.28 * mirror, -2.9), 0.0 if mirror > 0.0 else PI, s, cells)
	# un costado
	wall(w, root, "wall_broken" if rng.randf() < 0.5 else "wall_cracked", c + Vector2(-4.9 * mirror, -1.2), PI / 2.0, s, cells)
	# pilares delante, rotos o enteros
	for q in [Vector2(4.6 * mirror, 1.6), Vector2(1.4 * mirror, 3.0)]:
		if rng.randf() < 0.75:
			var h := rng.randf() < 0.5
			var p := put(w, root, "pillar_decorated" if h and rng.randf() < 0.5 else ("pillar" if h else "column"), c + q, rng.randf() * TAU if not h else 0.0, s * (0.9 if h else 1.3), st)
			w._add_col(c + q, 0.75, cells)
			if h:
				w.tall.append([c + q, Models.meshes(p), 0.0, p])
	if rng.randf() < 0.7:
		put(w, root, "rubble_half", c + Vector2(3.9 * mirror, -1.9), rng.randf() * TAU, 0.42, st.darkened(0.1))
		w._add_col(c + Vector2(3.9 * mirror, -1.9), 0.9, cells)
	# antorcha en la pared y estandarte
	torch(w, root, Vector3(c.x - 1.64, 2.0, c.y - 2.45), 0.0)
	if rng.randf() < 0.6:
		var bn := put(w, root, "banner_patternA_red" if w.theme != "cumbres" else "banner_patternB_blue", c + Vector2(1.64, -2.4), 0.0, 0.7, Color(0.85, 0.8, 0.85), false)
		bn.position.y = 0.55
	for i in range(rng.randi_range(2, 4)):
		breakable(w, root, k, c + Vector2(rng.randf_range(-3.4, 3.4), rng.randf_range(-1.4, 2.0)), rng, 10 + i)
	if w.theme in ["cementerio", "ciudadela"] and rng.randf() < 0.5:
		put(w, root, "bookcase_single_decoratedA", c + Vector2(-3.9 * mirror, -1.9), PI / 2.0 * mirror, 0.8, WOOD[w.theme])


static func torch(w, root: Node3D, p: Vector3, rot: float) -> void:
	var t := put(w, root, "torch_mounted", Vector2(p.x, p.z), rot, 1.15, Color.WHITE, false)
	t.position.y = p.y
	var col := Color(1.0, 0.62, 0.22)
	if w.theme == "cementerio":
		col = Color(0.4, 1.0, 0.75)
	elif w.theme == "cumbres":
		col = Color(0.45, 0.8, 1.0)
	elif w.theme == "ciudadela":
		col = Color(0.85, 0.4, 1.0)
	w._glow_at(root, p + Vector3(0, 0.75, 0.35), Color(col, 0.85), 3.6)
	w._glow_at(root, p + Vector3(0, 0.75, 0.3), Color(col.lightened(0.6), 0.95), 1.0)


# ------------------------------------------------------------------ CUMBRES HELADAS

static func _ice_mat(w) -> StandardMaterial3D:
	var m: StandardMaterial3D = w._solid(Color(0.45, 0.78, 1.0))
	m.roughness = 0.15
	m.rim = 0.9
	m.emission_enabled = true
	m.emission = Color(0.12, 0.34, 0.6)
	return m


static func crystals(w, root: Node3D, p: Vector2, rng: RandomNumberGenerator, cells: Dictionary, s := 1.0) -> void:
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	root.add_child(n)
	_ice_mat(w)
	for i in range(rng.randi_range(4, 6)):
		var a := rng.randf() * TAU
		var d := 0.0 if i == 0 else rng.randf_range(0.5, 1.0) * s
		var h := (rng.randf_range(2.2, 3.2) if i == 0 else rng.randf_range(0.9, 1.8)) * s
		var lean := Vector3(sin(a) * d * 0.45, rng.randf() * TAU, -cos(a) * d * 0.45)
		w._shape(n, w._drum(0.16 * s + h * 0.08, 0.2 * s + h * 0.09, h * 0.7, 6), Color(0.45, 0.78, 1.0), Vector3(cos(a) * d, h * 0.34, sin(a) * d), lean)
		var tip: MeshInstance3D = w._shape(n, w._drum(0.2 * s + h * 0.09, 0.0, h * 0.35, 6), Color(0.45, 0.78, 1.0), Vector3.ZERO, lean)
		tip.position = Vector3(cos(a) * d, h * 0.34, sin(a) * d) + Basis.from_euler(lean) * Vector3(0, h * 0.52, 0)
	w._glow_at(root, Vector3(p.x, 0.9, p.y), Color(0.4, 0.75, 1.0, 0.4), 4.0 * s)
	w._add_col(p, 0.95 * s, cells)


## Lago helado: hielo azul con grietas; no frena, solo decora.
static func pond(w, root: Node3D, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	for i in range(3):
		var q := c + (Vector2.ZERO if i == 0 else Vector2.RIGHT.rotated(rng.randf() * TAU) * r * 0.55)
		var mi: MeshInstance3D = w._shape(root, w._drum(r * (1.0 if i == 0 else 0.7), r * (1.0 if i == 0 else 0.7), 0.03, 18), Color(0.36, 0.62, 0.84), Vector3(q.x, 0.02 + 0.004 * i, q.y))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(7):
		var a := rng.randf() * TAU
		var ln: MeshInstance3D = w._shape(root, w._box(Vector3(rng.randf_range(0.8, 2.0), 0.02, 0.05)), Color(0.8, 0.93, 1.0), Vector3(c.x + cos(a) * r * rng.randf() * 0.7, 0.05, c.y + sin(a) * r * rng.randf() * 0.7), Vector3(0, rng.randf() * TAU, 0))
		ln.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func peaks(w, k: Vector2i, root: Node3D, cells: Dictionary, rng: RandomNumberGenerator) -> void:
	var o := Vector2(k.x, k.y) * 16.0
	var near := absi(k.x) <= 1 and absi(k.y) <= 1
	var zone := rng.randi() % 10
	if near and zone <= 2:
		zone = 6
	if zone <= 1:
		pond(w, root, o + Vector2(8, 8), rng.randf_range(2.6, 3.8), rng)
	elif zone <= 4:
		var p: Vector2 = w._spot(o, rng, 4.0)
		if p.length() > 5.0:
			crystals(w, root, p, rng, cells, rng.randf_range(0.8, 1.15))
	elif zone <= 8:
		for i in range(rng.randi_range(1, 3)):
			var p: Vector2 = w._spot(o, rng, 2.5)
			if p.length() < 5.0:
				continue
			var sc := rng.randf_range(0.9, 1.3)
			var t: Node3D = w._place(root, w.TREES[rng.randi() % w.TREES.size()] if rng.randf() < 0.65 else w.DEAD_TREES[rng.randi() % 4], p, rng.randf() * TAU, sc, true, false, Color(0.55, 0.74, 0.82))
			snow(t)
			w._add_col(p, 0.5 * sc, cells)
			w.tall.append([p, Models.meshes(t), 0.0, t])
	else:
		var p: Vector2 = w._spot(o, rng, 3.0)
		if p.length() > 5.0:
			snow(w._place(root, "halloween/ribcage.gltf", p, rng.randf() * TAU, 2.6, true, true, Color(0.8, 0.84, 0.9)))
			w._add_col(p, 0.8, cells)
	for i in range(rng.randi_range(2, 4)):
		var p: Vector2 = w._spot(o, rng, 0.5)
		if p.length() > 4.0:
			snow(w._place(root, w.ROCKS[rng.randi() % w.ROCKS.size()], p, rng.randf() * TAU, rng.randf_range(0.5, 1.3), true, true, Color(0.5, 0.58, 0.74)))


# ------------------------------------------------------------------ CIUDADELA CAIDA

static func citadel(w, k: Vector2i, root: Node3D, cells: Dictionary, rng: RandomNumberGenerator) -> void:
	var o := Vector2(k.x, k.y) * 16.0
	var near := absi(k.x) <= 1 and absi(k.y) <= 1
	var zone := rng.randi() % 10
	if near and zone <= 2:
		zone = 7
	var st: Color = STONE.ciudadela
	if zone <= 2:
		ruin(w, k, root, cells, rng)
		return
	elif zone <= 4:
		# avenida de pilares con fuego violeta
		for i in range(2):
			for s in [-1.0, 1.0]:
				var p := o + Vector2(8 + 4.4 * s, 4 + 7 * i)
				if p.length() < 5.0:
					continue
				var pl := put(w, root, "pillar_decorated" if (i + int(s)) % 2 == 0 else "pillar", p, 0.0, 0.85, st)
				w._add_col(p, 0.75, cells)
				w.tall.append([p, Models.meshes(pl), 0.0, pl])
				w._glow_at(root, Vector3(p.x, 3.7, p.y), Color(0.75, 0.35, 1.0, 0.7), 2.8)
	elif zone == 5:
		var p: Vector2 = w._spot(o, rng, 5.0)
		put(w, root, "rubble_large", p, rng.randf() * TAU, 0.55, st.darkened(0.15))
		for q in [-1.4, 0.0, 1.4]:
			w._add_col(p + Vector2(q, 0), 1.0, cells)
	elif zone == 6:
		var p: Vector2 = w._spot(o, rng, 4.0)
		if p.length() > 5.0:
			put(w, root, "table_long_broken", p, rng.randf() * TAU, 0.8, WOOD.ciudadela)
			put(w, root, "sword_shield_broken", p + Vector2(1.9, 0.6), rng.randf() * TAU, 0.9)
			w._add_col(p, 0.9, cells)
	elif zone == 7:
		var p: Vector2 = w._spot(o, rng, 3.0)
		if p.length() > 5.0:
			w._place(root, "halloween/post_skull.gltf", p, rng.randf_range(-0.4, 0.4), 0.9)
			w._add_col(p, 0.25, cells)
			w._glow_at(root, Vector3(p.x, 1.9, p.y), Color(0.8, 0.35, 1.0, 0.55), 3.0)
	for i in range(rng.randi_range(1, 3)):
		var p: Vector2 = w._spot(o, rng, 0.5)
		if p.length() < 4.0:
			continue
		if rng.randf() < 0.5:
			put(w, root, "rocks", p, rng.randf() * TAU, rng.randf_range(0.2, 0.42), st.darkened(0.2))
		else:
			w._place(root, w.BONES[rng.randi() % 3], p, rng.randf() * TAU, rng.randf_range(0.6, 0.95), false, true, w.BONE_TINT)
