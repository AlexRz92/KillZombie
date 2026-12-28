extends Node
## Carga modelos 3D (KayKit), crea personajes con animaciones y materiales caricatura.

const M := "res://assets/models/"
const Data = preload("res://scripts/data.gd")

const ANIM_FILES := {
	"M": ["Rig_Medium_General", "Rig_Medium_MovementBasic", "Rig_Medium_CombatMelee", "Rig_Medium_CombatRanged", "Rig_Medium_Special"],
	"L": ["Rig_Large_General", "Rig_Large_MovementBasic", "Rig_Large_CombatMelee"],
}
const LOOPS := ["Idle_A", "Idle_B", "Running_A", "Running_B", "Walking_A", "Walking_B", "Walking_C", "Skeletons_Walking",
	"Skeletons_Idle", "Melee_2H_Attack_Spinning", "Ranged_Magic_Spellcasting", "Melee_Unarmed_Idle", "Melee_2H_Idle", "Melee_Blocking"]

var _scenes := {}
var _libs := {}
var _mats := {}
var flash_mat: StandardMaterial3D
var freeze_mat: StandardMaterial3D
var glow_mat: StandardMaterial3D
var boss_flash_mat: StandardMaterial3D
var poison_mat: StandardMaterial3D


func _ready() -> void:
	flash_mat = StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color(1, 1, 1, 0.5)
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	freeze_mat = flash_mat.duplicate()
	freeze_mat.albedo_color = Color(0.2, 0.5, 1.0, 0.32)
	poison_mat = flash_mat.duplicate()
	poison_mat.albedo_color = Color(0.35, 0.9, 0.1, 0.28)
	boss_flash_mat = flash_mat.duplicate()
	boss_flash_mat.albedo_color = Color(1, 0.85, 0.8, 0.18)
	glow_mat = flash_mat.duplicate()
	glow_mat.albedo_color = Color(1.0, 0.45, 0.1, 0.35)


func scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(M + path)
	return _scenes[path]


## Animaciones compartidas por todos los personajes del mismo esqueleto.
func library(rig: String) -> AnimationLibrary:
	if _libs.has(rig):
		return _libs[rig]
	var lib := AnimationLibrary.new()
	for f in ANIM_FILES[rig]:
		var inst: Node = scene("anims/%s.glb" % f).instantiate()
		var ap: AnimationPlayer = inst.get_node("AnimationPlayer")
		for n in ap.get_animation_list():
			if n == "T-Pose" or lib.has_animation(n):
				continue
			var a: Animation = ap.get_animation(n)
			if LOOPS.has(n):
				a.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(n, a)
		inst.free()
	_libs[rig] = lib
	return lib


## Material caricatura (sombreado en escalones + borde iluminado) a partir del original.
func toon(base: Material, tex_override: Texture2D = null, tint := Color.WHITE) -> Material:
	if not (base is StandardMaterial3D):
		return base
	var key := [base.get_instance_id(), tex_override, tint]
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = base.duplicate()
	if tex_override:
		m.albedo_texture = tex_override
	m.albedo_color = tint
	m.roughness = 0.85
	m.metallic = 0.0
	m.metallic_specular = 0.25
	m.rim_enabled = true
	m.rim = 0.12
	m.rim_tint = 0.5
	_mats[key] = m
	return m


func meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		meshes(c, out)
	return out


## Instancia un modelo estatico (accesorio, arbol, arma...) con material caricatura.
func prop(path: String, shadow := true, tint := Color.WHITE) -> Node3D:
	var n: Node3D = scene(path).instantiate()
	for mi in meshes(n):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in range(mi.mesh.get_surface_count()):
			mi.set_surface_override_material(i, toon(mi.mesh.surface_get_material(i), null, tint))
	return n


## Crea un personaje animado. def = {model, rig, tex, hide, scale, tint, weapon_r, weapon_l}
func character(def: Dictionary, shadow := true) -> Dictionary:
	var root := Node3D.new()
	var model: Node3D = scene("chars/%s.glb" % def.model).instantiate()
	root.add_child(model)
	var s: float = def.get("scale", 1.0)
	model.scale = Vector3(s, s, s)
	var tex: Texture2D = null
	if def.has("tex"):
		tex = load("res://assets/textures/%s.png" % def.tex)
	var tint: Color = def.get("tint", Color.WHITE)
	var hide: Array = def.get("hide", [])
	var ms: Array = []
	var body_ms: Array = []
	var weapons: Array = []
	for mi in meshes(model):
		var hidden := false
		for h in hide:
			if String(mi.name).ends_with(h):
				hidden = true
		if hidden:
			mi.visible = false
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in range(mi.mesh.get_surface_count()):
			mi.set_surface_override_material(i, toon(mi.mesh.surface_get_material(i), tex, tint))
		ms.append(mi)
		body_ms.append(mi)
	var skel: Skeleton3D = model.find_child("Skeleton3D", true, false)
	for side in ["r", "l"]:
		var w = def.get("weapon_" + side, "")
		if w != "" and skel:
			var ba := BoneAttachment3D.new()
			ba.bone_name = "handslot." + side
			skel.add_child(ba)
			var wp := prop(w, shadow)
			ba.add_child(wp)
			weapons.append(wp)
			ms.append_array(meshes(wp))
	var ap := AnimationPlayer.new()
	model.add_child(ap)
	ap.add_animation_library("", library(def.get("rig", "M")))
	return {"root": root, "model": model, "anim": ap, "meshes": ms, "skel": skel, "weapons": weapons, "body": body_ms, "gear": []}


var _sizes := {}

## Tamaño real (con transformaciones internas) de un modelo, en unidades.
func size_of(path: String) -> Vector3:
	if _sizes.has(path):
		return _sizes[path]
	var n: Node3D = scene(path).instantiate()
	var ab := AABB()
	var first := true
	var stack: Array = [[n, Transform3D.IDENTITY]]
	while stack.size() > 0:
		var it: Array = stack.pop_back()
		var node: Node = it[0]
		var tr: Transform3D = it[1]
		if node is Node3D and node != n:
			tr = tr * (node as Node3D).transform
		if node is MeshInstance3D:
			var a: AABB = tr * (node as MeshInstance3D).get_aabb()
			ab = a if first else ab.merge(a)
			first = false
		for c in node.get_children():
			stack.append([c, tr])
	n.free()
	_sizes[path] = ab.size
	return ab.size


func set_overlay(ms: Array, mat: Material) -> void:
	for mi in ms:
		mi.material_overlay = mat


# ------------------------------------------------------------------ EFECTOS DEL EQUIPO
const GEAR_COL := [Color(0.85, 0.92, 1.0), Color(0.3, 0.72, 1.0), Color(0.78, 0.38, 1.0), Color(1.0, 0.68, 0.18)]
const RIM_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float power = 2.2;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), power);
	ALBEDO = color.rgb * energy;
	ALPHA = clamp(f, 0.0, 1.0) * color.a;
}
"""
var _rim_shader: Shader


func rim_mat(col: Color, energy: float, power := 2.2) -> ShaderMaterial:
	if _rim_shader == null:
		_rim_shader = Shader.new()
		_rim_shader.code = RIM_CODE
	var m := ShaderMaterial.new()
	m.shader = _rim_shader
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("power", power)
	return m


func _next_pass(ms: Array, mat: Material) -> void:
	for mi in ms:
		for i in range(mi.mesh.get_surface_count()):
			var m = mi.get_surface_override_material(i)
			if m is BaseMaterial3D:
				m.next_pass = mat


func _glow_emitter(col: Color, amount: int, life: float, size: float, up: float, radius := 0.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 40.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0, up, 0)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	if radius > 0.0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = radius
		p.emission_ring_inner_radius = radius * 0.7
		p.emission_ring_height = 0.1
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(col.lightened(0.4), 0.9))
	grad.set_color(1, Color(col, 0.0))
	p.color_ramp = grad
	var qm := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = load("res://assets/sprites/fx_glow.png")
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = m
	p.mesh = qm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _gear_quad(tex_path: String, col: Color, size: float, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	qm.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = load(tex_path)
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = m
	mi.mesh = qm
	mi.position.y = y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Aplica los efectos visuales del equipo segun nivel y rareza.
## weapon_item: item del arma (o null). body_tier/body_rar: resumen del resto del equipo.
func apply_gear_fx(c: Dictionary, weapon_item, body_tier: int, body_rar: int) -> void:
	for n in c.gear:
		if is_instance_valid(n):
			n.queue_free()
	c.gear = []
	# ---- arma
	var wt := 0
	var wcol := GEAR_COL[0]
	if weapon_item != null:
		wt = Data.gear_tier(weapon_item)
		wcol = GEAR_COL[weapon_item.r]
	var wnode: Node3D = c.weapons[0] if c.weapons.size() > 0 else null
	if wnode != null:
		var wmeshes := meshes(wnode)
		_next_pass(wmeshes, rim_mat(wcol, 0.55 + 0.18 * wt, 1.8) if wt >= 1 or (weapon_item != null and weapon_item.r >= 2) else null)
		var sz: Vector3 = Vector3(0.5, 1.5, 0.2)
		if wt >= 2:
			var em := _glow_emitter(wcol, 6 + 3 * wt, 0.7, 0.3, 1.2)
			em.position = Vector3(0, 0.9, 0)
			wnode.add_child(em)
			c.gear.append(em)
		if wt >= 3:
			var gl := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(1.3, 1.3)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_texture = load("res://assets/sprites/fx_glow.png")
			m.albedo_color = Color(wcol, 0.3)
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			qm.material = m
			gl.mesh = qm
			gl.position = Vector3(0, 0.8, 0)
			gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wnode.add_child(gl)
			c.gear.append(gl)
		if wt >= 4:
			var fl := _glow_emitter(Color(1.0, 0.5, 0.12) if wcol == GEAR_COL[3] else wcol, 8, 0.45, 0.3, 2.2)
			fl.position = Vector3(0, 0.7, 0)
			wnode.add_child(fl)
			c.gear.append(fl)
			var li := OmniLight3D.new()
			li.light_color = wcol
			li.light_energy = 0.45
			li.omni_range = 3.5
			li.position = Vector3(0, 0.9, 0)
			wnode.add_child(li)
			c.gear.append(li)
	# ---- cuerpo
	var bcol: Color = GEAR_COL[body_rar]
	_next_pass(c.body, rim_mat(bcol, 0.45 + 0.2 * body_tier, 2.6) if body_tier >= 1 else null)
	if body_tier >= 2:
		var ring := _gear_quad("res://assets/sprites/fx_aura.png", Color(bcol, 0.55), 3.2, 0.06)
		c.root.add_child(ring)
		c.gear.append(ring)
		c["ring"] = ring
	if body_tier >= 3:
		var orb := _glow_emitter(bcol, 14, 1.1, 0.3, 1.0, 1.3)
		orb.position = Vector3(0, 0.2, 0)
		c.root.add_child(orb)
		c.gear.append(orb)
	if body_tier >= 4:
		var col_m := _gear_quad("res://assets/sprites/fx_glow.png", Color(bcol, 0.22), 4.2, 0.08)
		c.root.add_child(col_m)
		c.gear.append(col_m)
		var li2 := OmniLight3D.new()
		li2.light_color = bcol
		li2.light_energy = 0.6
		li2.omni_range = 6.0
		li2.position = Vector3(0, 1.4, 0)
		c.root.add_child(li2)
		c.gear.append(li2)
