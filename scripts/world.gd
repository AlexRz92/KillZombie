extends Node3D
## Escenario 3D infinito: suelo con pasto sin costuras, luz, niebla y decoracion por zonas.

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
		grass_meshes.append([mi.mesh, Models.toon(mi.mesh.surface_get_material(0)), maxf(0.1, mi.mesh.get_aabb().size.y)])
		n.free()


func _setup_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9fc6e8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#9fb4ff")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.9
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = false
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 42, 0)
	sun.light_color = Color("#ffe6bc")
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_blur = 1.4
	sun.shadow_opacity = 0.85
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)


func _setup_ground() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D noise_big : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_small : repeat_enable, filter_linear_mipmap;
uniform vec3 grass_a : source_color = vec3(0.21, 0.42, 0.16);
uniform vec3 grass_b : source_color = vec3(0.15, 0.32, 0.13);
uniform vec3 grass_c : source_color = vec3(0.28, 0.48, 0.18);
uniform vec3 dirt : source_color = vec3(0.55, 0.43, 0.29);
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
	float d = smoothstep(0.66, 0.70, n3);
	vec3 dd = dirt * (0.9 + 0.15 * n2);
	ALBEDO = mix(g, dd, d);
	ROUGHNESS = 1.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for p in [["noise_big", 0.9, 256], ["noise_small", 3.0, 256]]:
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
	if c == center:
		return
	center = c
	var keep := {}
	for dz in range(-RANGE - 1, RANGE + 1):
		for dx in range(-RANGE, RANGE + 1):
			var k := c + Vector2i(dx, dz)
			keep[k] = true
			if not chunks.has(k):
				chunks[k] = _build_chunk(k)
	tall = tall.filter(func(t): return is_instance_valid(t[3]))
	for k in chunks.keys():
		if not keep.has(k):
			chunks[k].node.queue_free()
			for ck in chunks[k].cells:
				colliders.erase(ck)
			chunks.erase(k)


func _add_col(p: Vector2, r: float, cells: Dictionary) -> void:
	var ck := Vector2i(int(floor(p.x / 4.0)), int(floor(p.y / 4.0)))
	if not colliders.has(ck):
		colliders[ck] = []
	colliders[ck].append([p, r])
	cells[ck] = true


## Coloca un modelo; si fit > 0, sc es el ancho deseado en unidades.
func _place(root: Node3D, path: String, p: Vector2, rot: float, sc: float, shadow := true, fit := false) -> Node3D:
	if fit:
		var sz := Models.size_of(path)
		sc = sc / maxf(0.05, maxf(sz.x, sz.z))
	var n := Models.prop(path, shadow)
	n.position = Vector3(p.x, 0, p.y)
	n.rotation.y = rot
	n.scale = Vector3(sc, sc, sc)
	root.add_child(n)
	return n


func _build_chunk(k: Vector2i) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var cells := {}
	var o := Vector2(k.x * CHUNK, k.y * CHUNK)
	var safe := absi(k.x) <= 0 and absi(k.y) <= 0
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash(k.x, k.y, 1)
	# 0-6 pradera abierta, 7 arboleda, 8 cementerio, 9 rocas
	var theme := rng.randi() % 10
	var near := absi(k.x) <= 1 and absi(k.y) <= 1
	if near and theme >= 7:
		theme = 0
	if theme == 7:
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
	elif theme == 8:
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
	elif theme == 9:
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
	# pasto (multimesh: muy barato)
	for gi in range(grass_meshes.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = grass_meshes[gi][0]
		var n := 14
		mm.instance_count = n
		var gsz: float = grass_meshes[gi][2]
		for i in range(n):
			var p := o + Vector2(rng.randf() * CHUNK, rng.randf() * CHUNK)
			var s := rng.randf_range(0.45, 0.75) / gsz
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(p.x, 0, p.y)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = grass_meshes[gi][1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	return {"node": root, "cells": cells}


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
