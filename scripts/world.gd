extends Node3D
## Escenario 3D infinito: suelo sin costuras, luz y decoracion por zonas. theme elige el mapa.

const Gfx = preload("res://scripts/gfx.gd")
const Scenery = preload("res://scripts/scenery.gd")
var theme := "pradera"
var props: Array = []          # objetos que se rompen: {pos, node, key, gone, col}
var secret := Vector2i(9999, 9999)   # trozo donde esta la camara secreta de esta partida
var chest := {}                # su cofre: {pos, node}
var smashed := {}              # los ya rotos, para que no vuelvan al pasar otra vez

## Luz y colores del suelo de cada mapa.
const LOOK := {
	"pradera": {"a": Color(0.21, 0.42, 0.16), "b": Color(0.15, 0.32, 0.13), "c": Color(0.28, 0.48, 0.18), "dirt": Color(0.55, 0.43, 0.29), "ripple": 0.0,
		"amb": Color("#9fb4ff"), "amb_e": 0.4, "sun": Color("#ffe6bc"), "sun_e": 1.3, "rot": Vector3(-48, 42, 0), "sat": 1.15, "sky": Color("#9fc6e8"),
		"grass": Color.WHITE, "blades": 14, "mote": Color(1.0, 0.85, 0.45)},
	"cementerio": {"a": Color(0.2, 0.27, 0.22), "b": Color(0.14, 0.2, 0.18), "c": Color(0.26, 0.34, 0.25), "dirt": Color(0.27, 0.23, 0.17), "ripple": 0.0,
		"amb": Color("#a3a8e8"), "amb_e": 0.62, "sun": Color("#cfdcff"), "sun_e": 1.15, "rot": Vector3(-52, -38, 0), "sat": 1.0, "sky": Color("#141a30"),
		"grass": Color(0.95, 0.5, 0.95), "blades": 8, "mote": Color(0.45, 1.0, 0.8)},
	"desierto": {"a": Color(0.6, 0.45, 0.26), "b": Color(0.51, 0.37, 0.21), "c": Color(0.68, 0.53, 0.33), "dirt": Color(0.36, 0.24, 0.15), "ripple": 1.0,
		"amb": Color("#cfc8ff"), "amb_e": 0.36, "sun": Color("#ffeed2"), "sun_e": 1.2, "rot": Vector3(-58, 30, 0), "sat": 0.98, "sky": Color("#ffd9a0"),
		"grass": Color(1.0, 0.78, 0.38), "blades": 3, "mote": Color(1.0, 0.86, 0.6)},
	"volcan": {"a": Color(0.2, 0.15, 0.17), "b": Color(0.14, 0.1, 0.13), "c": Color(0.28, 0.2, 0.2), "dirt": Color(0.23, 0.16, 0.16), "ripple": 0.0, "lava": 1.0,
		"amb": Color("#c89ab8"), "amb_e": 0.6, "sun": Color("#ffc9a0"), "sun_e": 1.2, "rot": Vector3(-50, 36, 0), "sat": 1.05, "sky": Color("#2a0f14"),
		"grass": Color(1.0, 0.35, 0.2), "blades": 1, "mote": Color(1.0, 0.5, 0.12)},
	"cumbres": {"a": Color(0.6, 0.69, 0.82), "b": Color(0.5, 0.6, 0.77), "c": Color(0.72, 0.79, 0.88), "dirt": Color(0.4, 0.5, 0.64), "ripple": 0.55,
		"amb": Color("#9ab8ff"), "amb_e": 0.5, "sun": Color("#ffeeda"), "sun_e": 0.84, "rot": Vector3(-44, 40, 0), "sat": 1.08, "sky": Color("#a8c8ec"),
		"grass": Color(0.62, 0.86, 1.0), "blades": 0, "mote": Color(0.75, 0.9, 1.0)},
	"ciudadela": {"a": Color(0.31, 0.3, 0.33), "b": Color(0.25, 0.24, 0.28), "c": Color(0.37, 0.35, 0.38), "dirt": Color(0.2, 0.25, 0.2), "ripple": 0.0, "tiles": 1.0,
		"amb": Color("#aaa2dc"), "amb_e": 0.6, "sun": Color("#d8c8ff"), "sun_e": 1.1, "rot": Vector3(-50, -34, 0), "sat": 1.08, "sky": Color("#150c26"),
		"grass": Color(0.5, 0.58, 0.55), "blades": 2, "mote": Color(0.8, 0.45, 1.0)},
}
const FENCES := ["halloween/fence.gltf", "halloween/fence.gltf", "halloween/fence_broken.gltf"]
const BONES := ["halloween/skull.gltf", "halloween/bone_A.gltf", "halloween/ribcage.gltf"]
const BONE_TINT := Color(0.72, 0.68, 0.58)
const SAND_ROCK := Color(1.0, 0.72, 0.45)

static var _ground_shader: Shader
static var _noises := {}
static var _cactus_mats := {}
static var _mist_mat: StandardMaterial3D
var _todo: Array = []          # trozos por construir: uno por cuadro, para no tironear al caminar

const CHUNK := 16.0
const RANGE := 2   # zonas alrededor del heroe (5x5)

const TREES := ["nature/Tree_1_A_Color1.gltf", "nature/Tree_2_A_Color1.gltf", "nature/Tree_3_A_Color1.gltf",
	"nature/Tree_4_A_Color1.gltf", "nature/Tree_5_A_Color1.gltf", "nature/Tree_6_A_Color1.gltf", "nature/Tree_7_B_Color1.gltf"]
const DEAD_TREES := ["halloween/tree_dead_large.gltf", "halloween/tree_dead_medium.gltf", "nature/Tree_Bare_1_A_Color1.gltf",
	"nature/Tree_Bare_2_A_Color1.gltf", "halloween/tree_pine_orange_large.gltf"]
const BUSHES := ["nature/Bush_1_A_Color1.gltf", "nature/Bush_2_A_Color1.gltf", "nature/Bush_3_A_Color1.gltf", "nature/Bush_4_A_Color1.gltf", "nature/Bush_1_C_Color1.gltf"]
const ROCKS := ["nature/Rock_1_A_Color1.gltf", "nature/Rock_2_A_Color1.gltf", "nature/Rock_3_A_Color1.gltf", "nature/Rock_4_A_Color1.gltf", "nature/Rock_5_A_Color1.gltf", "nature/Rock_6_A_Color1.gltf"]
const GRAVES := ["halloween/grave_A.gltf", "halloween/grave_B.gltf", "halloween/gravestone.gltf", "halloween/gravemarker_A.gltf", "halloween/gravemarker_B.gltf"]
const SMALL := ["halloween/pumpkin_orange.gltf", "halloween/pumpkin_yellow_small.gltf", "halloween/skull.gltf", "halloween/bone_A.gltf",
	"halloween/ribcage.gltf", "halloween/candle_triple.gltf"]
const GRASS := ["nature/Grass_1_A_Color1.gltf", "nature/Grass_1_C_Color1.gltf", "nature/Grass_2_A_Color1.gltf", "nature/Grass_2_C_Color1.gltf"]

var chunks := {}
var colliders := {}     # Vector2i(celda de 4) -> [[Vector2, radio]]
var ground: MeshInstance3D
var sun: DirectionalLight3D
var env: Environment
var grass_meshes: Array = []
var glow_tex: Texture2D
var center := Vector2i(99999, 99999)
var tall: Array = []     # [Vector2, [GeometryInstance3D], transparencia actual]


func _ready() -> void:
	glow_tex = load("res://assets/sprites/fx_glow.png")
	_setup_env()
	_setup_ground()
	for g in GRASS:
		var n: Node3D = Models.scene(g).instantiate()
		var mi: MeshInstance3D = Models.meshes(n)[0]
		grass_meshes.append([mi.mesh, Models.toon(mi.mesh.surface_get_material(0), null, LOOK[theme].grass), maxf(0.1, mi.mesh.get_aabb().size.y)])
		n.free()


func _setup_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	var k: Dictionary = LOOK[theme]
	env.background_color = k.sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = k.amb
	env.ambient_light_energy = k.amb_e
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.glow_enabled = Gfx.level() >= 2
	env.glow_intensity = 0.35
	env.glow_strength = 0.9
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = false
	env.adjustment_enabled = true
	env.adjustment_saturation = k.sat
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = k.rot
	sun.light_color = k.sun
	sun.light_energy = k.sun_e
	sun.shadow_enabled = Gfx.level() >= 2
	sun.shadow_bias = 0.04
	sun.shadow_blur = 1.4
	sun.shadow_opacity = 0.85
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if Gfx.level() >= 3 else DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)


func _setup_ground() -> void:
	if _ground_shader == null:
		_ground_shader = Shader.new()
		_ground_shader.code = """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D noise_big : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_small : repeat_enable, filter_linear_mipmap;
uniform vec3 grass_a : source_color = vec3(0.21, 0.42, 0.16);
uniform vec3 grass_b : source_color = vec3(0.15, 0.32, 0.13);
uniform vec3 grass_c : source_color = vec3(0.28, 0.48, 0.18);
uniform vec3 dirt : source_color = vec3(0.55, 0.43, 0.29);
uniform float ripple = 0.0;
uniform float lava = 0.0;
uniform float tiles = 0.0;
uniform sampler2D cracks : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float n1 = texture(noise_big, wpos.xz * 0.015).r;
	float n2 = texture(noise_small, wpos.xz * 0.11).r;
	float n3 = texture(noise_big, wpos.xz * 0.006 + vec2(0.31, 0.77)).r;
	vec3 g = mix(grass_b, grass_a, smoothstep(0.3, 0.7, n1));
	g = mix(g, grass_c, smoothstep(0.62, 0.8, n2) * 0.5);
	g *= 0.93 + 0.12 * n2;
	// dunas: ondas finas que siguen el relieve
	float wave = sin((wpos.x * 0.9 + wpos.z * 2.6 + n1 * 9.0) * 1.7);
	g *= 1.0 + ripple * (0.075 * smoothstep(-0.2, 1.0, wave) - 0.05 * smoothstep(0.3, 1.0, -wave));
	float d = smoothstep(0.66, 0.70 + 0.12 * ripple, n3);
	vec3 dd = dirt * (0.9 + 0.15 * n2);
	ALBEDO = mix(g, dd, d);
	if (tiles > 0.0) {
		// losas trabadas: junta oscura, canto claro y cada piedra con su tono
		vec2 tp = wpos.xz / vec2(2.3, 1.55);
		tp.x += 0.5 * mod(floor(tp.y), 2.0) + 0.06 * (n2 - 0.5);
		vec2 id = floor(tp);
		vec2 f = fract(tp);
		vec2 e = min(f, 1.0 - f) * vec2(2.3, 1.55);
		float edge = min(e.x, e.y);
		float h = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
		float keep = 1.0 - d;
		ALBEDO *= mix(1.0, 0.84 + 0.3 * h, keep);
		ALBEDO *= mix(1.0, mix(0.45, 1.0, smoothstep(0.03, 0.08, edge + 0.05 * (n2 - 0.5))), keep);
		ALBEDO += 0.035 * keep * smoothstep(0.08, 0.1, edge) * (1.0 - smoothstep(0.1, 0.17, edge));
	}
	if (lava > 0.0) {
		// grietas: solo en algunas zonas, con un latido lento
		vec2 cu = wpos.xz * 0.075 + vec2(n1, n2) * 0.1;
		vec3 cr = texture(cracks, cu).rgb;
		float zone = smoothstep(0.5, 0.72, n1);
		float pulse = 0.8 + 0.2 * sin(TIME * 1.3 + wpos.x * 0.3 + wpos.z * 0.2);
		ALBEDO *= 1.0 - 0.6 * cr.r * zone;
		EMISSION = cr * vec3(0.72, 0.5, 0.4) * zone * pulse * lava;
	}
	ROUGHNESS = 1.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _ground_shader
	var lk: Dictionary = LOOK[theme]
	for q in [["grass_a", lk.a], ["grass_b", lk.b], ["grass_c", lk.c], ["dirt", lk.dirt], ["ripple", lk.ripple], ["lava", lk.get("lava", 0.0)], ["tiles", lk.get("tiles", 0.0)], ["cracks", load("res://assets/sprites/fx_lava.png")]]:
		mat.set_shader_parameter(q[0], q[1])
	for p in [["noise_big", 0.9, 256], ["noise_small", 3.0, 256]]:
		if _noises.has(p[0]):
			mat.set_shader_parameter(p[0], _noises[p[0]])
			continue
		var nt := NoiseTexture2D.new()
		nt.width = p[2]
		nt.height = p[2]
		nt.seamless = true
		nt.generate_mipmaps = true
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.01 * p[1]
		fn.fractal_octaves = 3
		nt.noise = fn
		_noises[p[0]] = nt
		mat.set_shader_parameter(p[0], nt)
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	ground = MeshInstance3D.new()
	ground.mesh = pm
	ground.material_override = mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)


func _hash(x: int, y: int, s: int = 0) -> int:
	var h := (x * 374761393 + y * 668265263 + s * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h ^ (h >> 16)) & 0x7fffffff


func update(player: Vector2, delta := 0.016) -> void:
	ground.position = Vector3(round(player.x), 0, round(player.y))
	# arboles entre la camara y el heroe se vuelven transparentes
	for t in tall:
		if not is_instance_valid(t[3]) or not t[3].is_inside_tree():
			continue
		var d: Vector2 = t[0] - player
		var target := 0.0
		if absf(d.x) < 4.0 and d.y > -1.5 and d.y < 8.0:
			target = 0.7
		elif absf(d.x) < 7.0 and d.y >= 8.0 and d.y < 16.0:
			target = 0.45
		if absf(t[2] - target) > 0.01:
			t[2] = move_toward(t[2], target, delta * 3.0)
			for mi in t[1]:
				mi.transparency = t[2]
	var c := Vector2i(int(floor(player.x / CHUNK)), int(floor(player.y / CHUNK)))
	if not _todo.is_empty():
		var k: Vector2i = _todo.pop_front()
		if not chunks.has(k):
			chunks[k] = _build_chunk(k)
	if c == center:
		return
	var first := chunks.is_empty()
	_todo = []
	center = c
	var keep := {}
	for dz in range(-RANGE - 1, RANGE + 1):
		for dx in range(-RANGE, RANGE + 1):
			var k := c + Vector2i(dx, dz)
			keep[k] = true
			if not chunks.has(k):
				if first or k == c:
					chunks[k] = _build_chunk(k)
				else:
					_todo.append(k)
	_todo.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())
	tall = tall.filter(func(t): return is_instance_valid(t[3]))
	for k in chunks.keys():
		if not keep.has(k):
			chunks[k].node.queue_free()
			for ck in chunks[k].cells:
				colliders.erase(ck)
			chunks.erase(k)
	props = props.filter(func(q): return not q.gone and is_instance_valid(q.node) and not q.node.is_queued_for_deletion() and q.node.is_inside_tree() and not q.node.get_parent().is_queued_for_deletion())


func _add_col(p: Vector2, r: float, cells: Dictionary) -> void:
	var ck := Vector2i(int(floor(p.x / 4.0)), int(floor(p.y / 4.0)))
	if not colliders.has(ck):
		colliders[ck] = []
	colliders[ck].append([p, r])
	cells[ck] = true


## Coloca un modelo; si fit > 0, sc es el ancho deseado en unidades.
func _place(root: Node3D, path: String, p: Vector2, rot: float, sc: float, shadow := true, fit := false, tint := Color.WHITE) -> Node3D:
	if fit:
		var sz := Models.size_of(path)
		sc = sc / maxf(0.05, maxf(sz.x, sz.z))
	var n := Models.prop(path, shadow, tint)
	n.position = Vector3(p.x, 0, p.y)
	n.rotation.y = rot
	n.scale = Vector3(sc, sc, sc)
	root.add_child(n)
	return n


func _build_chunk(k: Vector2i) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var cells := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash(k.x, k.y, 1)
	var o := Vector2(k.x * CHUNK, k.y * CHUNK)
	# uno de cada tantos trozos es una ruina; nunca al lado del punto de salida
	var ruined := theme != "ciudadela" and maxi(absi(k.x), absi(k.y)) >= 1 and k != Vector2i(-1, -1) and k != Vector2i(0, -1) and k != Vector2i(-1, 0) and _hash(k.x, k.y, 77) % 7 == 0
	var stream := Scenery.is_river(self, k.y)
	if k == secret:
		ruined = true
		Scenery.vault(self, k, root, cells, rng)
	elif stream:
		ruined = true
		Scenery.river(self, k, root, cells, rng)
	elif ruined:
		Scenery.ruin(self, k, root, cells, rng)
	match theme if not ruined else "ruina":
		"ruina": pass
		"cumbres": Scenery.peaks(self, k, root, cells, rng)
		"ciudadela": Scenery.citadel(self, k, root, cells, rng)
		"cementerio": _build_graves(k, root, cells, rng)
		"desierto": _build_desert(k, root, cells, rng)
		"volcan": _build_volcano(k, root, cells, rng)
		_: _build_meadow(k, root, cells, rng)
	if not ruined:
		Scenery.litter(self, k, root)
	# pasto (multimesh: muy barato)
	for gi in range(grass_meshes.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = grass_meshes[gi][0]
		var n: int = int(LOOK[theme].blades * (1.0 if Gfx.level() >= 3 else (0.7 if Gfx.level() == 2 else 0.35)))
		mm.instance_count = n
		var gsz: float = grass_meshes[gi][2]
		for i in range(n):
			var p := o + Vector2(rng.randf() * CHUNK, rng.randf() * CHUNK)
			var s := rng.randf_range(0.45, 0.75) / gsz
			# ni en el agua, ni en los puentes, ni entre las losas de la camara
			if (stream and absf(p.y - Scenery.river_z(k.y, p.x)) < Scenery.HALF + 1.2) or (k == secret and absf(p.x - o.x - 8.0) < 5.2 and absf(p.y - o.y - 8.0) < 3.6):
				s = 0.0001
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(p.x, 0, p.y)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = grass_meshes[gi][1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	return {"node": root, "cells": cells}


func _glow_at(parent: Node3D, p: Vector3, col: Color, size: float) -> void:
	var gl := Sprite3D.new()
	gl.texture = glow_tex
	gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	gl.modulate = col
	gl.pixel_size = size / 128.0
	gl.position = p
	gl.shaded = false
	parent.add_child(gl)


func _spot(o: Vector2, rng: RandomNumberGenerator, margin := 2.0) -> Vector2:
	return o + Vector2(rng.randf_range(margin, CHUNK - margin), rng.randf_range(margin, CHUNK - margin))


## Banco de niebla pegado al suelo.
func _mist(root: Node3D, p: Vector2, rng: RandomNumberGenerator) -> void:
	if _mist_mat == null:
		_mist_mat = StandardMaterial3D.new()
		_mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mist_mat.albedo_texture = glow_tex
		_mist_mat.albedo_color = Color(0.62, 0.78, 0.86, 0.17)
	var q := QuadMesh.new()
	q.size = Vector2(rng.randf_range(9.0, 14.0), rng.randf_range(5.0, 8.0))
	q.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _mist_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(p.x, rng.randf_range(0.35, 0.7), p.y)
	mi.rotation.y = rng.randf_range(-0.5, 0.5)
	root.add_child(mi)


## Cementerio: hileras de tumbas cercadas, criptas, arboles secos, faroles y velas.
func _build_graves(k: Vector2i, root: Node3D, cells: Dictionary, rng: RandomNumberGenerator) -> void:
	var o := Vector2(k.x * CHUNK, k.y * CHUNK)
	var near := absi(k.x) <= 1 and absi(k.y) <= 1
	var home := k == Vector2i.ZERO or k == Vector2i(-1, -1) or k == Vector2i(0, -1) or k == Vector2i(-1, 0)
	var zone := rng.randi() % 10
	if home:
		zone = 9
	elif near and zone == 0:
		zone = 1
	if zone == 0:
		# cripta con camino de velas
		var c := o + Vector2(8, 6)
		var cr := _place(root, "halloween/crypt.gltf", c, 0.0, 6.0, true, true)
		_add_col(c, 2.6, cells)
		tall.append([c, Models.meshes(cr), 0.0, cr])
		for s in [-1.0, 1.0]:
			var lp := c + Vector2(3.4 * s, 3.2)
			var l := _place(root, "halloween/post_lantern.gltf", lp, 0.0, 0.8)
			_add_col(lp, 0.25, cells)
			_glow_at(l, Vector3(0, 2.6, 0), Color(0.4, 1.0, 0.75, 0.75), 5.0)
			_place(root, "halloween/candle_triple.gltf", c + Vector2(1.7 * s, 4.0), rng.randf() * TAU, 0.9, false, true)
	elif zone <= 4:
		# dos hileras de tumbas con cerca detras
		var base := o + Vector2(rng.randf_range(2.5, 5.0), rng.randf_range(4.0, 7.0))
		var cols := 4
		for row in range(2):
			for i in range(cols):
				if rng.randf() < 0.2:
					continue
				var p := base + Vector2(i * 2.6 + rng.randf_range(-0.2, 0.2), row * 3.4)
				_place(root, GRAVES[rng.randi() % GRAVES.size()], p, rng.randf_range(-0.15, 0.15), 0.62)
				_add_col(p, 0.42, cells)
				if rng.randf() < 0.45:
					_place(root, "halloween/floor_dirt_grave.gltf", p + Vector2(0, 1.2), 0.0, 1.5, false, true)
		for i in range(3):
			var fp := base + Vector2(1.2 + i * 3.0, -2.2)
			_place(root, FENCES[rng.randi() % FENCES.size()], fp, 0.0, 3.0, true, true)
			for q in [-1.0, 0.0, 1.0]:
				_add_col(fp + Vector2(q, 0), 0.4, cells)
	elif zone <= 6:
		for i in range(rng.randi_range(1, 2)):
			var p := _spot(o, rng, 3.0)
			var t := _place(root, DEAD_TREES[rng.randi() % 4], p, rng.randf() * TAU, rng.randf_range(0.95, 1.25), true, false, Color(0.62, 0.62, 0.78))
			_add_col(p, 0.45, cells)
			tall.append([p, Models.meshes(t), 0.0, t])
	elif zone == 7:
		var p := _spot(o, rng, 4.0)
		_place(root, "halloween/shrine_candles.gltf", p, rng.randf_range(-0.5, 0.5), 2.2, true, true)
		_add_col(p, 0.9, cells)
		_glow_at(root, Vector3(p.x, 1.2, p.y), Color(1.0, 0.65, 0.25, 0.7), 4.5)
		_place(root, "halloween/coffin.gltf", p + Vector2(3.2, 1.0), rng.randf() * TAU, 2.0, true, true)
		_add_col(p + Vector2(3.2, 1.0), 0.8, cells)
	elif zone == 8:
		var p := _spot(o, rng, 3.0)
		_place(root, "halloween/post_skull.gltf", p, rng.randf_range(-0.4, 0.4), 0.85)
		_add_col(p, 0.25, cells)
		_glow_at(root, Vector3(p.x, 1.9, p.y), Color(0.45, 1.0, 0.6, 0.5), 3.0)
	for i in range(2):
		_mist(root, _spot(o, rng, 0.0), rng)
	for i in range(rng.randi_range(2, 4)):
		var p := _spot(o, rng, 0.5)
		if p.length() < 4.0:
			continue
		match rng.randi() % 4:
			0: _place(root, BONES[rng.randi() % 3], p, rng.randf() * TAU, rng.randf_range(0.6, 0.95), false, true, BONE_TINT)
			1: _place(root, ROCKS[rng.randi() % ROCKS.size()], p, rng.randf() * TAU, rng.randf_range(0.5, 0.9), true, true, Color(0.6, 0.64, 0.8))
			2:
				_place(root, "halloween/pumpkin_orange_jackolantern.gltf", p, rng.randf_range(-0.6, 0.6), 0.9, true, true)
				_glow_at(root, Vector3(p.x, 0.5, p.y), Color(1.0, 0.55, 0.15, 0.6), 2.4)
			3: _place(root, BUSHES[rng.randi() % BUSHES.size()], p, rng.randf() * TAU, rng.randf_range(0.8, 1.2), true, true, Color(0.85, 0.42, 0.8))


## Volcan: charcos de lava, agujas de obsidiana, respiraderos y arboles quemados.
func _build_volcano(k: Vector2i, root: Node3D, cells: Dictionary, rng: RandomNumberGenerator) -> void:
	var o := Vector2(k.x * CHUNK, k.y * CHUNK)
	var near := absi(k.x) <= 1 and absi(k.y) <= 1
	var zone := rng.randi() % 10
	if near and zone <= 3:
		zone = 5
	if zone <= 1:
		_lava_pool(root, o + Vector2(8, 8), rng.randf_range(2.2, 3.4), rng, cells)
	elif zone <= 3:
		_vent(root, _spot(o, rng, 5.0), cells)
	elif zone <= 6:
		for j in range(rng.randi_range(1, 2)):
			var p := _spot(o, rng, 3.0)
			if p.length() > 5.0:
				_spikes(root, p, rng, cells)
	elif zone <= 8:
		for j in range(rng.randi_range(1, 2)):
			var p := _spot(o, rng, 3.0)
			if p.length() < 4.5:
				continue
			var tr := _place(root, DEAD_TREES[rng.randi() % 4], p, rng.randf() * TAU, rng.randf_range(0.85, 1.15), true, false, Color(0.3, 0.24, 0.26))
			_add_col(p, 0.45, cells)
			tall.append([p, Models.meshes(tr), 0.0, tr])
			_glow_at(root, Vector3(p.x, 0.3, p.y), Color(1.0, 0.4, 0.1, 0.45), 3.4)
	else:
		var p := _spot(o, rng, 3.0)
		if p.length() > 5.0:
			_place(root, "halloween/ribcage.gltf", p, rng.randf() * TAU, 2.4, true, true, Color(0.4, 0.34, 0.33))
			_add_col(p, 0.8, cells)
	for i in range(rng.randi_range(2, 4)):
		var p := _spot(o, rng, 0.5)
		if p.length() < 4.0:
			continue
		if rng.randf() < 0.75:
			_place(root, ROCKS[rng.randi() % ROCKS.size()], p, rng.randf() * TAU, rng.randf_range(0.4, 1.0), true, true, Color(0.42, 0.32, 0.36))
		else:
			_place(root, BONES[rng.randi() % 3], p, rng.randf() * TAU, rng.randf_range(0.6, 0.9), false, true, Color(0.55, 0.46, 0.42))


static var _lava_top: ShaderMaterial

## Lava que fluye: dos capas de ruido que se mueven y una costra oscura en el borde.
func _lava_surface() -> ShaderMaterial:
	if _lava_top == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(noise, wp.xz * 0.10 + vec2(TIME * 0.012, TIME * 0.02)).r;
	float b = texture(noise, wp.xz * 0.17 - vec2(TIME * 0.02, TIME * 0.008)).r;
	float n = a * 0.6 + b * 0.4;
	vec3 c = mix(vec3(0.42, 0.03, 0.0), vec3(0.95, 0.24, 0.02), smoothstep(0.34, 0.5, n));
	c = mix(c, vec3(1.0, 0.72, 0.2), smoothstep(0.54, 0.68, n));
	ALBEDO = c;
}
"""
		_lava_top = ShaderMaterial.new()
		_lava_top.shader = sh
		_lava_top.set_shader_parameter("noise", _noises["noise_big"])
	return _lava_top


func _lava_pool(root: Node3D, c: Vector2, r: float, rng: RandomNumberGenerator, cells: Dictionary) -> void:
	# tres discos solapados dan una orilla irregular
	for i in range(3):
		var q := c + (Vector2.ZERO if i == 0 else Vector2.RIGHT.rotated(rng.randf() * TAU) * r * 0.6)
		var rr := r * (1.0 if i == 0 else rng.randf_range(0.55, 0.75))
		var mi := MeshInstance3D.new()
		mi.mesh = _drum(rr, rr, 0.04, 18)
		mi.material_override = _lava_surface()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(q.x, 0.03 + 0.005 * i, q.y)
		root.add_child(mi)
		_add_col(q, rr * 0.9, cells)
		for j in range(9 if i == 0 else 6):
			var e := q + Vector2.RIGHT.rotated(TAU * j / (9.0 if i == 0 else 6.0) + rng.randf_range(-0.2, 0.2)) * rr
			# no poner piedras dentro de otro disco
			if e.distance_to(c) < r * 0.92:
				continue
			_place(root, ROCKS[rng.randi() % ROCKS.size()], e, rng.randf() * TAU, rng.randf_range(0.7, 1.3), true, true, Color(0.3, 0.22, 0.25))
	_glow_at(root, Vector3(c.x, 0.7, c.y), Color(1.0, 0.36, 0.06, 0.55), r * 4.2)


func _vent(root: Node3D, p: Vector2, cells: Dictionary) -> void:
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	root.add_child(n)
	var dark := Color(0.24, 0.17, 0.2)
	for i in range(4):
		_shape(n, _drum(1.7 - i * 0.32, 1.42 - i * 0.32, 0.5, 9), dark.lightened(0.035 * (i % 2)), Vector3(0, 0.22 + i * 0.47, 0), Vector3(0, i * 0.4, 0))
	var top := MeshInstance3D.new()
	top.mesh = _drum(0.42, 0.42, 0.06, 10)
	top.material_override = _lava_surface()
	top.position = Vector3(0, 1.9, 0)
	n.add_child(top)
	_glow_at(n, Vector3(0, 2.2, 0), Color(1.0, 0.42, 0.1, 0.75), 4.6)
	_add_col(p, 1.6, cells)


func _spikes(root: Node3D, p: Vector2, rng: RandomNumberGenerator, cells: Dictionary) -> void:
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	root.add_child(n)
	for i in range(rng.randi_range(4, 6)):
		var a := rng.randf() * TAU
		var d := 0.0 if i == 0 else rng.randf_range(0.5, 1.0)
		var h := rng.randf_range(1.9, 2.9) if i == 0 else rng.randf_range(0.8, 1.7)
		var lean := Vector3(sin(a) * d * 0.4, rng.randf() * TAU, -cos(a) * d * 0.4)
		_shape(n, _drum(0.2 + h * 0.13, 0.0, h, 5), Color(0.2, 0.13, 0.24) if i % 2 == 0 else Color(0.29, 0.18, 0.3), Vector3(cos(a) * d, h * 0.46, sin(a) * d), lean)
	_glow_at(root, Vector3(p.x, 0.25, p.y), Color(1.0, 0.35, 0.1, 0.4), 3.6)
	_add_col(p, 0.95, cells)


## Desierto: cactus, rocas de arenisca, huesos y ruinas medio enterradas.
func _build_desert(k: Vector2i, root: Node3D, cells: Dictionary, rng: RandomNumberGenerator) -> void:
	var o := Vector2(k.x * CHUNK, k.y * CHUNK)
	var near := absi(k.x) <= 1 and absi(k.y) <= 1
	var zone := rng.randi() % 10
	if near and zone <= 2:
		zone = 6
	if zone == 0:
		_ruins(root, o + Vector2(8, 8), cells, rng)
	elif zone == 1:
		var p := _spot(o, rng, 4.0)
		_obelisk(root, p, cells)
	elif zone == 2:
		var p := _spot(o, rng, 4.0)
		for i in range(3):
			var q := p + Vector2(rng.randf_range(-2.4, 2.4), rng.randf_range(-2.0, 2.0))
			var w := rng.randf_range(1.6, 3.0)
			_place(root, ROCKS[rng.randi() % ROCKS.size()], q, rng.randf() * TAU, w, true, true, SAND_ROCK)
			_add_col(q, 0.42 * w, cells)
	elif zone <= 7:
		for i in range(rng.randi_range(1, 2)):
			var p := _spot(o, rng, 2.0)
			if p.length() < 5.0:
				continue
			_cactus(root, p, rng.randf_range(0.8, 1.25), rng, cells)
	else:
		var p := _spot(o, rng, 3.0)
		if p.length() > 5.0:
			_place(root, "halloween/ribcage.gltf", p, rng.randf() * TAU, 2.4, true, true, BONE_TINT)
			_place(root, "halloween/skull.gltf", p + Vector2(1.9, 0.5), rng.randf() * TAU, 1.1, true, true, BONE_TINT)
			_add_col(p, 0.8, cells)
	for i in range(rng.randi_range(1, 3)):
		var p := _spot(o, rng, 0.5)
		if p.length() < 4.0:
			continue
		if rng.randf() < 0.7:
			_place(root, ROCKS[rng.randi() % ROCKS.size()], p, rng.randf() * TAU, rng.randf_range(0.35, 0.8), true, true, SAND_ROCK)
		else:
			_place(root, BONES[rng.randi() % 3], p, rng.randf() * TAU, rng.randf_range(0.6, 0.9), false, true, BONE_TINT)


func _solid(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _cactus_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.9
		m.rim_enabled = true
		m.rim = 0.15
		m.rim_tint = 0.5
		_cactus_mats[key] = m
	return _cactus_mats[key]


func _shape(parent: Node3D, mesh: Mesh, col: Color, p: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _solid(col)
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 9
	c.rings = 3
	return c


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func _drum(r0: float, r1: float, h: float, n := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = n
	c.rings = 1
	return c


func _cactus(root: Node3D, p: Vector2, s: float, rng: RandomNumberGenerator, cells: Dictionary) -> void:
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	n.rotation.y = rng.randf() * TAU
	n.scale = Vector3.ONE * s
	root.add_child(n)
	var green: Color = [Color(0.25, 0.5, 0.24), Color(0.33, 0.55, 0.22), Color(0.2, 0.46, 0.3)][rng.randi() % 3]
	var pale := green.lightened(0.25)
	if rng.randf() < 0.3:
		# cactus bola con flor
		var ball := SphereMesh.new()
		ball.radius = 0.62
		ball.height = 1.1
		ball.radial_segments = 10
		ball.rings = 5
		_shape(n, ball, green, Vector3(0, 0.45, 0))
		for i in range(8):
			var a := TAU * i / 8.0
			_shape(n, _capsule(0.05, 0.95), pale, Vector3(cos(a) * 0.52, 0.48, sin(a) * 0.52), Vector3(sin(a) * 0.35, 0, -cos(a) * -0.35))
		_shape(n, _drum(0.05, 0.2, 0.16, 6), Color(1.0, 0.42, 0.55), Vector3(0, 1.04, 0))
		_add_col(p, 0.55 * s, cells)
		return
	_shape(n, _capsule(0.36, 3.1), green, Vector3(0, 1.35, 0))
	for i in range(6):
		var a := TAU * i / 6.0
		_shape(n, _capsule(0.045, 2.6), pale, Vector3(cos(a) * 0.35, 1.35, sin(a) * 0.35))
	for side in [-1.0, 1.0]:
		if rng.randf() < 0.2:
			continue
		var y := rng.randf_range(1.0, 1.7)
		var h := rng.randf_range(0.9, 1.4)
		_shape(n, _capsule(0.2, 0.95), green, Vector3(0.52 * side, y, 0), Vector3(0, 0, PI / 2.0))
		_shape(n, _capsule(0.21, h), green, Vector3(0.88 * side, y + h * 0.36, 0))
	_shape(n, _drum(0.05, 0.17, 0.15, 6), Color(1.0, 0.5, 0.6), Vector3(0, 2.95, 0))
	_add_col(p, 0.45 * s, cells)


func _ruins(root: Node3D, c: Vector2, cells: Dictionary, rng: RandomNumberGenerator) -> void:
	var stone := Color(0.86, 0.68, 0.44)
	var dark := Color(0.7, 0.52, 0.32)
	var n := Node3D.new()
	n.position = Vector3(c.x, 0, c.y)
	root.add_child(n)
	_shape(n, _box(Vector3(8.4, 0.14, 5.4)), dark, Vector3(0, 0.02, 0))
	for i in range(3):
		for s in [-1.0, 1.0]:
			var q := Vector2(-3.4 + 3.4 * i, 2.1 * s)
			var h: float = [3.0, 1.1, 2.2, 0.7][rng.randi() % 4]
			_shape(n, _box(Vector3(1.15, 0.3, 1.15)), stone, Vector3(q.x, 0.2, q.y))
			_shape(n, _drum(0.42, 0.38, h), stone, Vector3(q.x, 0.35 + h / 2.0, q.y))
			if h > 2.5:
				_shape(n, _box(Vector3(1.1, 0.28, 1.1)), stone.lightened(0.1), Vector3(q.x, 0.45 + h, q.y))
			else:
				_shape(n, _drum(0.38, 0.3, 0.18), stone.lightened(0.1), Vector3(q.x, 0.42 + h, q.y), Vector3(0.25, 0, 0.2))
			_add_col(c + q, 0.6, cells)
	# columna caida
	_shape(n, _drum(0.38, 0.38, 2.4), stone, Vector3(0.8, 0.45, 0.2), Vector3(0.0, 0.5, PI / 2.0))
	for q in [-0.7, 0.0, 0.7]:
		_add_col(c + Vector2(0.8 + q, 0.2 - q * 0.5), 0.45, cells)


func _obelisk(root: Node3D, p: Vector2, cells: Dictionary) -> void:
	var stone := Color(0.84, 0.64, 0.4)
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	n.rotation = Vector3(0.05, 0.5, 0.06)
	root.add_child(n)
	_shape(n, _box(Vector3(1.8, 0.5, 1.8)), stone.darkened(0.15), Vector3(0, 0.2, 0))
	_shape(n, _drum(0.78, 0.5, 4.2, 4), stone, Vector3(0, 2.5, 0))
	_shape(n, _drum(0.5, 0.0, 0.7, 4), Color(1.0, 0.78, 0.25), Vector3(0, 4.95, 0))
	for i in range(3):
		_shape(n, _drum(0.74 - 0.07 * i, 0.73 - 0.07 * i, 0.1, 4), Color(0.2, 0.62, 0.7), Vector3(0, 1.3 + i * 1.0, 0))
	_add_col(p, 1.0, cells)
	tall.append([p, Models.meshes(n), 0.0, n])


func _build_meadow(k: Vector2i, root: Node3D, cells: Dictionary, rng: RandomNumberGenerator) -> void:
	var o := Vector2(k.x * CHUNK, k.y * CHUNK)
	var safe := absi(k.x) <= 0 and absi(k.y) <= 0
	# 0-6 pradera abierta, 7 arboleda, 8 cementerio, 9 rocas
	var zone := rng.randi() % 10
	var near := absi(k.x) <= 1 and absi(k.y) <= 1
	if near and zone >= 7:
		zone = 0
	if zone == 7:
		# arboleda: 2-3 arboles juntos en una esquina de la zona
		var base := o + Vector2(rng.randf_range(3, 13), rng.randf_range(3, 13))
		for i in range(rng.randi_range(2, 3)):
			var p := base + Vector2(rng.randf_range(-2.2, 2.2), rng.randf_range(-2.2, 2.2))
			var sc := rng.randf_range(0.95, 1.25)
			var tn := _place(root, TREES[rng.randi() % TREES.size()], p, rng.randf() * TAU, sc)
			_add_col(p, 0.5 * sc, cells)
			tall.append([p, Models.meshes(tn), 0.0, tn])
		for i in range(2):
			_place(root, BUSHES[rng.randi() % BUSHES.size()], base + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)), rng.randf() * TAU, rng.randf_range(1.2, 1.8), true, true)
	elif zone == 8:
		var base := o + Vector2(rng.randf_range(3, 9), rng.randf_range(3, 9))
		for gx in range(3):
			if rng.randf() < 0.75:
				var p := base + Vector2(gx * 2.4, 0) + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
				_place(root, GRAVES[rng.randi() % GRAVES.size()], p, rng.randf_range(-0.2, 0.2), 0.55)
				_add_col(p, 0.4, cells)
		var lp := base + Vector2(-1.6, -1.0)
		var lan := _place(root, "halloween/post_lantern.gltf", lp, 0.0, 0.8)
		_add_col(lp, 0.25, cells)
		var gl := Sprite3D.new()
		gl.texture = glow_tex
		gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		gl.modulate = Color(1.0, 0.7, 0.3, 0.8)
		gl.pixel_size = 0.04
		gl.position = Vector3(0, 2.6, 0)
		gl.shaded = false
		lan.add_child(gl)
		if rng.randf() < 0.5:
			var tp := base + Vector2(6.5, 1.5)
			var tn2 := _place(root, DEAD_TREES[rng.randi() % DEAD_TREES.size()], tp, rng.randf() * TAU, 1.0)
			_add_col(tp, 0.4, cells)
			tall.append([tp, Models.meshes(tn2), 0.0, tn2])
	elif zone == 9:
		var p := o + Vector2(rng.randf_range(3, 13), rng.randf_range(3, 13))
		var w := rng.randf_range(1.6, 2.4)
		_place(root, ROCKS[rng.randi() % ROCKS.size()], p, rng.randf() * TAU, w, true, true)
		_add_col(p, 0.42 * w, cells)
	# piedritas y arbustos bajos decorativos (sin choque)
	for i in range(rng.randi_range(1, 3)):
		var p := o + Vector2(rng.randf() * CHUNK, rng.randf() * CHUNK)
		if safe and p.length() < 5.0:
			continue
		if rng.randf() < 0.5:
			_place(root, BUSHES[rng.randi() % BUSHES.size()], p, rng.randf() * TAU, rng.randf_range(0.7, 1.1), true, true)
		else:
			_place(root, ROCKS[rng.randi() % ROCKS.size()], p, rng.randf() * TAU, rng.randf_range(0.35, 0.6), false, true)
	# detalles pequeños
	for i in range(rng.randi_range(0, 2)):
		var p := o + Vector2(rng.randf() * CHUNK, rng.randf() * CHUNK)
		if safe and p.length() < 4.0:
			continue
		_place(root, SMALL[rng.randi() % SMALL.size()], p, rng.randf() * TAU, rng.randf_range(0.7, 1.0), false, true)


## Dentro del agua y fuera de los puentes.
func wet(p: Vector2) -> bool:
	return Scenery.in_river(self, p)


## Empuja un circulo fuera de arboles y rocas.
func push_out(p: Vector2, r: float) -> Vector2:
	var ck := Vector2i(int(floor(p.x / 4.0)), int(floor(p.y / 4.0)))
	for ox in range(-1, 2):
		for oy in range(-1, 2):
			var lst = colliders.get(ck + Vector2i(ox, oy))
			if lst == null:
				continue
			for c in lst:
				var d: Vector2 = p - c[0]
				var rr: float = r + c[1]
				var l := d.length()
				if l < rr and l > 0.001:
					p = c[0] + d / l * rr
	return p
