extends RefCounted
## Mascotas de Quaternius (dinosaurios y toro) y de KayKit, con las mismas animaciones por nombre que las bestias:
## walk, run, idle, bite, cast y dance.

const Data = preload("res://scripts/data.gd")
const DIR := "res://assets/models/pets/"
## file = modelo de Quaternius con su tamaño y colores nuevos por material; kay = personaje de KayKit en pequeño
const DEFS := {
	"raptor": {"file": "Velociraptor", "size": 2.5, "pal": {"LightBrown": "e8a24a", "Brown": "1f7a78", "Black": "12202a"}, "eye": "ffe23a"},
	"rex": {"file": "Trex", "size": 2.9, "pal": {"LightYellow": "f0c070", "LightGreen": "b8402a", "Green": "5a1420", "Black": "1a0c10", "Red": "ff5a3a"}, "eye": "ffd02a", "ember": "ff6a2a"},
	"tricera": {"file": "Triceratops", "size": 2.6, "pal": {"LightBrown": "e8dcc0", "Purple": "4a5f9a", "Brown": "8a7ad0"}, "eye": "8ae8ff"},
	"toro": {"file": "Bull", "size": 2.5, "pal": {"Main": "2a1a22", "Muzzle": "6a3a34", "Hooves": "ff7a2a", "Main_Light": "4a2a30", "Eye_White": "ffb03a", "Eye_Black": "ff3a1a", "Horns": "ffb04a"}, "glow": ["Horns", "Hooves", "Eye_White", "Eye_Black"], "ember": "ff7a2a"},
	"hueso": {"kay": {"model": "Skeleton_Warrior", "scale": 0.62, "weapon_r": "skel/Skeleton_Axe.gltf", "weapon_l": "skel/Skeleton_Shield_Small_A.gltf"}},
	"glacial": {"kay": {"model": "FrostGolem", "rig": "L", "scale": 0.4, "tint": Color(0.66, 0.84, 1.0)}, "ember": "8adcff"},
}
const QUA := {"walk": ["Walk"], "run": ["Run", "Gallop"], "idle": ["Idle"], "bite": ["Attack", "Attack_Headbutt"], "cast": ["Attack_Kick", "Attack"], "dance": ["Jump", "Gallop_Jump"]}
const KAY := {
	"M": {"walk": "Walking_A", "run": "Running_A", "idle": "Idle_A", "bite": "Melee_1H_Attack_Chop", "cast": "Melee_2H_Attack_Spin", "dance": "Cheering"},
	"L": {"walk": "Walking_A", "run": "Running_A", "idle": "Idle_A", "bite": "Melee_Unarmed_Punch", "cast": "Melee_Unarmed_Smash", "dance": "Flexing"},
}

static var _libs := {}


static func build(id: String, scale := 1.0) -> Dictionary:
	var d: Dictionary = DEFS[id]
	var c: Dictionary = _kay(id, d, scale) if d.has("kay") else _qua(id, d, scale)
	if d.has("ember"):
		var em: CPUParticles3D = Models._glow_emitter(Color.html(d.ember), 9, 1.0, 0.16 * scale, 1.2, 0.5 * scale)
		em.position = Vector3(0, 0.25, 0)
		c.root.add_child(em)
	return c


static func _kay(id: String, d: Dictionary, scale: float) -> Dictionary:
	var def: Dictionary = d.kay.duplicate()
	def.scale = float(def.scale) * scale
	var c: Dictionary = Models.character(def, false)
	var rig: String = def.get("rig", "M")
	if not _libs.has(id):
		var src: AnimationLibrary = Models.library(rig)
		var lib := AnimationLibrary.new()
		for k in KAY[rig]:
			_put(lib, k, src.get_animation(KAY[rig][k] if src.has_animation(KAY[rig][k]) else "Idle_A"))
		_libs[id] = lib
	c.anim.remove_animation_library("")
	c.anim.add_animation_library("", _libs[id])
	# el juego cambia la escala de model (aplastamiento, vitrina): la del muñeco va dentro
	var hold := Node3D.new()
	c.root.add_child(hold)
	c.model.reparent(hold, false)
	c.model = hold
	return c


static func _put(lib: AnimationLibrary, k: String, a: Animation) -> void:
	var n: Animation = a.duplicate()
	n.loop_mode = Animation.LOOP_LINEAR if k in ["walk", "run", "idle"] else Animation.LOOP_NONE
	lib.add_animation(k, n)


static func _qua(id: String, d: Dictionary, scale: float) -> Dictionary:
	var root := Node3D.new()
	var model := Node3D.new()
	root.add_child(model)
	var inst: Node3D = load(DIR + d.file + ".glb").instantiate()
	model.add_child(inst)
	var ms: Array = Models.meshes(inst)
	for mi in ms:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 2.0
		for i in range(mi.mesh.get_surface_count()):
			var base: StandardMaterial3D = mi.mesh.surface_get_material(i)
			var m := StandardMaterial3D.new()
			m.albedo_color = Color.html(d.pal.get(base.resource_name, "888888"))
			m.roughness = 0.8
			m.metallic_specular = 0.25
			m.rim_enabled = true
			m.rim = 0.25
			m.rim_tint = 0.5
			if d.get("glow", []).has(base.resource_name):
				m.emission_enabled = true
				m.emission = m.albedo_color
				m.emission_energy_multiplier = 1.1
			mi.set_surface_override_material(i, m)
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if not _libs.has(id):
		var found := {}
		for full in ap.get_animation_list():
			var n := String(full).get_slice("|", String(full).get_slice_count("|") - 1)
			for p in ["TRex_", "Velociraptor_", "Triceratops_"]:
				n = n.trim_prefix(p)
			found[n] = ap.get_animation(full)
		var lib := AnimationLibrary.new()
		for k in QUA:
			for cand in QUA[k]:
				if found.has(cand):
					_put(lib, k, found[cand])
					break
		_libs[id] = lib
	for n in ap.get_animation_library_list():
		ap.remove_animation_library(n)
	ap.add_animation_library("", _libs[id])
	# cada paquete viene a una escala: se mide ya posado y se lleva al largo que toca
	var skel: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	var box := _span(inst, skel)
	var k := float(d.size) * scale / maxf(0.01, box.size[box.size.max_axis_index()])
	inst.scale *= k
	inst.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
	return {"root": root, "model": model, "anim": ap, "meshes": ms, "skel": skel, "weapons": [], "body": ms, "gear": []}


## Caja que ocupan los huesos, en el espacio del modelo.
static func _span(inst: Node3D, skel: Skeleton3D) -> AABB:
	var t := Transform3D.IDENTITY
	var n: Node = skel
	while n != inst:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	t = inst.transform * t
	var out := AABB()
	for i in range(skel.get_bone_count()):
		var b := i
		var g := Transform3D.IDENTITY
		while b >= 0:
			g = skel.get_bone_rest(b) * g
			b = skel.get_bone_parent(b)
		var p: Vector3 = t * g.origin
		out = AABB(p, Vector3.ZERO) if i == 0 else out.expand(p)
	return out
