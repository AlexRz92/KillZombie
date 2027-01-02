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

## Las mascotas cambian al llegar a estos niveles. Cada forma tiene sus colores; las puas y el fuego los pone _evolve().
const EVO := {
	"raptor": [{"LightBrown": "ff9a3a", "Brown": "1a2a5a", "Black": "0a0e1c", "glow": "3ad0ff"}, {"LightBrown": "ffd24a", "Brown": "12101c", "Black": "050508", "glow": "3affd0"}],
	"rex": [{"LightYellow": "ffb04a", "LightGreen": "7a1a1a", "Green": "1c0c14", "Black": "0a0608", "Red": "ff7a2a", "glow": "ff6a1a"}, {"LightYellow": "ffe08a", "LightGreen": "3a0a4a", "Green": "0e0618", "Black": "050308", "Red": "ff4aff", "glow": "ff3aff"}],
	"tricera": [{"LightBrown": "ffe8a8", "Purple": "2a3a8a", "Brown": "3a5ae0", "glow": "6ab8ff"}, {"LightBrown": "ffd24a", "Purple": "0e1838", "Brown": "1c2c6a", "glow": "ffc83a"}],
	"toro": [{"Main": "1a0a10", "Muzzle": "8a2a1a", "Main_Light": "5a1a14", "glow": "ff4a1a"}, {"Main": "08060c", "Muzzle": "3a1a5a", "Main_Light": "2a0a4a", "Horns": "c86aff", "Hooves": "a83aff", "Eye_White": "e0a0ff", "glow": "a84aff"}],
	"hueso": [{"glow": "3affa0"}, {"glow": "ffc83a"}],
	"glacial": [{"glow": "3ac0ff"}, {"glow": "b46aff"}],
}
const EVO_KAY := {
	"hueso": [{"model": "Skeleton_Warrior", "scale": 0.74, "tint": Color(0.72, 1.0, 0.86), "weapon_r": "skel/Skeleton_Mace.gltf", "weapon_l": "skel/Skeleton_Shield_Small_A.gltf"},
		{"model": "Skeleton_Warrior", "scale": 0.86, "tint": Color(1.0, 0.82, 0.42), "crown": "lich", "hide": ["Helmet"], "weapon_r": "reaper/guadana_3.gltf", "weapon_l": "bosses/paladin_shield.gltf"}],
	"glacial": [{"model": "FrostGolem", "rig": "L", "scale": 0.45, "tint": Color(0.46, 0.68, 1.0), "weapon_r": "bosses/FrostGolem_Axe_Large.gltf"},
		{"model": "FrostGolem", "rig": "L", "scale": 0.52, "tint": Color(0.72, 0.5, 1.0), "weapon_r": "bosses/FrostGolem_Axe_Large.gltf"}],
}

static var _libs := {}


static func build(id: String, scale := 1.0, form := 1) -> Dictionary:
	var d: Dictionary = DEFS[id].duplicate()
	if form > 1:
		scale *= 1.0 + 0.1 * (form - 1)
		if EVO_KAY.has(id):
			d["kay"] = EVO_KAY[id][form - 2]
		if d.has("pal"):
			d["pal"] = (d.pal as Dictionary).merged(EVO[id][form - 2], true)
		d["ember"] = EVO[id][form - 2].glow
	var c: Dictionary = _kay(id, d, scale) if d.has("kay") else _qua(id, d, scale)
	if d.has("ember"):
		var em: CPUParticles3D = Models._glow_emitter(Color.html(d.ember), 9, 1.0, 0.16 * scale, 1.2, 0.5 * scale)
		em.position = Vector3(0, 0.25, 0)
		c.root.add_child(em)
	if form > 1:
		_evolve(id, c, form, Color.html(EVO[id][form - 2].glow), scale)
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


## Puas que brillan a lo largo del lomo, contorno encendido y, en la ultima forma, un circulo de poder a los pies.
static func _evolve(id: String, c: Dictionary, form: int, col: Color, scale: float) -> void:
	var rim: ShaderMaterial = Models.rim_mat(col, 0.45 + 0.35 * (form - 1), 2.2)
	for mi in c.meshes:
		for i in range(mi.mesh.get_surface_count()):
			var m: Material = mi.get_surface_override_material(i)
			if m == null:
				continue
			m = m.duplicate()
			m.next_pass = rim
			mi.set_surface_override_material(i, m)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = col
	glow.emission_enabled = true
	glow.emission = col
	glow.emission_energy_multiplier = 0.7 + 0.3 * form
	glow.roughness = 0.4
	if DEFS[id].has("file"):
		_spines(c, form, glow)
	if form >= 3:
		var ring := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.2, 2.2) * scale
		q.orientation = PlaneMesh.FACE_Y
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rm.albedo_texture = load("res://assets/sprites/fx_aura.png")
		rm.albedo_color = Color(col, 0.75)
		q.material = rm
		ring.mesh = q
		ring.position = Vector3(0, 0.05, 0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.root.add_child(ring)


## Las puas salen de la parte mas alta del cuerpo y cada una sigue al hueso que tiene debajo.
static func _spines(c: Dictionary, form: int, mat: Material) -> void:
	var skel: Skeleton3D = c.skel
	var rests: Array = []
	for i in range(skel.get_bone_count()):
		var g := Transform3D.IDENTITY
		var b := i
		while b >= 0:
			g = skel.get_bone_rest(b) * g
			b = skel.get_bone_parent(b)
		rests.append(g)
	# eje largo y eje vertical de cada modelo, en el espacio del esqueleto
	var to_root := Transform3D.IDENTITY
	var n: Node = skel
	while n != c.model:
		to_root = (n as Node3D).transform * to_root
		n = n.get_parent()
	var inv := to_root.affine_inverse()
	var pts := PackedVector3Array()
	for mi in c.meshes:
		for s in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones = arr[Mesh.ARRAY_BONES]
			var wts = arr[Mesh.ARRAY_WEIGHTS]
			var skin: Skin = mi.skin
			if skin == null or bones == null:
				continue
			for i in range(0, v.size(), 2):
				# el vertice se posa con su hueso mas fuerte, como hace el motor
				var k: int = bones[i * 4]
				var bi := skin.get_bind_bone(k)
				if bi < 0:
					bi = skel.find_bone(skin.get_bind_name(k))
				if bi >= 0:
					pts.append(to_root * (rests[bi] * (skin.get_bind_pose(k) * v[i])))
	if pts.is_empty():
		return
	var box := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		box = box.expand(p)
	var count := 5 if form == 2 else 8
	var L := box.size.z
	for i in range(count):
		var u := (i + 0.5) / count
		var z := box.position.z + L * lerpf(0.16, 0.8, u)
		var top := Vector3(0, -1e9, z)
		for p in pts:
			if absf(p.z - z) < L * 0.05 and absf(p.x - box.get_center().x) < box.size.x * 0.16 and p.y > top.y:
				top = p
		if top.y < box.position.y:
			continue
		top.x = box.get_center().x
		var h := L * (0.085 if form == 2 else 0.13) * (0.55 + 0.75 * sin(PI * clampf(u * 1.05, 0.0, 1.0)))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = h * 0.3
		cone.height = h
		cone.radial_segments = 4
		cone.rings = 1
		var m := MeshInstance3D.new()
		m.mesh = cone
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var near := 0
		var bd := 1e9
		for b in range(rests.size()):
			var d: float = (to_root * (rests[b] as Transform3D).origin).distance_squared_to(top)
			if d < bd:
				bd = d
				near = b
		var ba := BoneAttachment3D.new()
		ba.bone_name = skel.get_bone_name(near)
		skel.add_child(ba)
		ba.add_child(m)
		var want := Transform3D(Basis(Vector3.RIGHT, -0.5), top + Vector3(0, h * 0.36, -h * 0.16))
		m.transform = (rests[near] as Transform3D).affine_inverse() * inv * want
