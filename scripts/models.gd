extends Node
## Carga modelos 3D (KayKit), crea personajes con animaciones y materiales caricatura.

const M := "res://assets/models/"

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


func _ready() -> void:
	flash_mat = StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color(1, 1, 1, 0.5)
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	freeze_mat = flash_mat.duplicate()
	freeze_mat.albedo_color = Color(0.2, 0.5, 1.0, 0.32)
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
	var skel: Skeleton3D = model.find_child("Skeleton3D", true, false)
	for side in ["r", "l"]:
		var w = def.get("weapon_" + side, "")
		if w != "" and skel:
			var ba := BoneAttachment3D.new()
			ba.bone_name = "handslot." + side
			skel.add_child(ba)
			var wp := prop(w, shadow)
			ba.add_child(wp)
			ms.append_array(meshes(wp))
	var ap := AnimationPlayer.new()
	model.add_child(ap)
	ap.add_animation_library("", library(def.get("rig", "M")))
	return {"root": root, "model": model, "anim": ap, "meshes": ms, "skel": skel}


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
