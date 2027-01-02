extends Node
## Carga modelos 3D (KayKit), crea personajes con animaciones y materiales caricatura.

const M := "res://assets/models/"
const Data = preload("res://scripts/data.gd")
const Outfit = preload("res://scripts/outfit.gd")
const BossAnim = preload("res://scripts/boss_anim.gd")

const ANIM_FILES := {
	"M": ["Rig_Medium_General", "Rig_Medium_MovementBasic", "Rig_Medium_CombatMelee", "Rig_Medium_CombatRanged", "Rig_Medium_Special"],
	"L": ["Rig_Large_General", "Rig_Large_MovementBasic", "Rig_Large_CombatMelee", "Rig_Large_Simulation"],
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
var hurt_mat: StandardMaterial3D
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
	# el heroe destella en rojo al recibir daño (en blanco se perdia la silueta)
	hurt_mat = flash_mat.duplicate()
	hurt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	hurt_mat.albedo_color = Color(1.0, 0.1, 0.05, 0.55)
	boss_flash_mat = flash_mat.duplicate()
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	flash_mat.albedo_color = Color(1.0, 0.96, 0.85, 0.42)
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
	if rig == "M":
		_gun_poses(lib)
	_libs[rig] = lib
	return lib


## Poses de tirador que el paquete no trae: apuntar sin moverse y disparar con las dos manos a la vez.
func _gun_poses(lib: AnimationLibrary) -> void:
	lib.add_animation("Gun_Hold", _still(lib.get_animation("Ranged_1H_Aiming"), 0.72))
	lib.add_animation("Gun_Hold2", _still(lib.get_animation("Ranged_2H_Aiming"), 0.56))
	lib.add_animation("Dual_Hold", _mirror_arm(lib.get_animation("Gun_Hold")))
	var idle := lib.get_animation("Idle_A")
	var low := _still(lib.get_animation("Ranged_1H_Aiming"), 0.19)
	lib.add_animation("Gun_Idle", _with_arms(idle, low, ["r"]))
	lib.add_animation("Dual_Idle", _with_arms(idle, _mirror_arm(low), ["r", "l"]))
	lib.add_animation("Gun2_Idle", _with_arms(idle, _still(lib.get_animation("Ranged_2H_Aiming"), 0.17), ["r", "l"]))
	lib.add_animation("Dual_Shoot", _mirror_arm(lib.get_animation("Ranged_1H_Shooting")))


func _still(a: Animation, t: float) -> Animation:
	var out := Animation.new()
	out.length = 1.0
	out.loop_mode = Animation.LOOP_LINEAR
	for i in range(a.get_track_count()):
		var ty := a.track_get_type(i)
		if not (ty in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]):
			continue
		var k := out.add_track(ty)
		out.track_set_path(k, a.track_get_path(i))
		match ty:
			Animation.TYPE_POSITION_3D: out.position_track_insert_key(k, 0.0, a.position_track_interpolate(i, t))
			Animation.TYPE_ROTATION_3D: out.rotation_track_insert_key(k, 0.0, a.rotation_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D: out.scale_track_insert_key(k, 0.0, a.scale_track_interpolate(i, t))
	return out


## El cuerpo de una animacion con los brazos de otra.
func _with_arms(body: Animation, pose: Animation, sides: Array) -> Animation:
	var out: Animation = body.duplicate()
	out.loop_mode = Animation.LOOP_LINEAR
	for side in sides:
		for b in ["upperarm.", "lowerarm.", "wrist.", "hand.", "handslot."]:
			var tail: String = ":" + b + side
			for i in range(out.get_track_count() - 1, -1, -1):
				if String(out.track_get_path(i)).ends_with(tail):
					out.remove_track(i)
			for i in range(pose.get_track_count()):
				if String(pose.track_get_path(i)).ends_with(tail):
					pose.copy_track(i, out)
	return out


const ARM := ["upperarm.", "lowerarm.", "wrist.", "hand.", "handslot."]
var _left_gun := Basis.IDENTITY

## El brazo izquierdo copia al derecho como en un espejo. Los huesos de un lado y otro no estan girados igual,
## asi que se refleja el movimiento de cada hueso desde su postura de reposo.
func _mirror_arm(a: Animation) -> Animation:
	var out: Animation = a.duplicate()
	for i in range(out.get_track_count() - 1, -1, -1):
		for b in ARM:
			if String(out.track_get_path(i)).ends_with(":" + b + "l"):
				out.remove_track(i)
				break
	var inst: Node = scene("chars/Knight.glb").instantiate()
	var sk: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	var tracks := {}
	for b in ARM:
		var path := NodePath("Rig_Medium/Skeleton3D:" + b + "l")
		var tp := out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(tp, path)
		var tr := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(tr, path)
		tracks[b] = [tp, tr]
	var n := maxi(1, int(ceil(a.length * 30.0)))
	for q in range(n + 1):
		var t := a.length * q / n
		for i in range(a.get_track_count()):
			var bone := sk.find_bone(String(a.track_get_path(i)).get_slice(":", 1))
			if bone < 0:
				continue
			match a.track_get_type(i):
				Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(bone, a.position_track_interpolate(i, t))
				Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(bone, a.rotation_track_interpolate(i, t))
		var parent := _chain(sk, sk.get_bone_parent(sk.find_bone("upperarm.l")), false)
		for b in ARM:
			var r := sk.find_bone(b + "r")
			var l := sk.find_bone(b + "l")
			var moved := _chain(sk, r, false) * _chain(sk, r, true).affine_inverse()
			var goal := _flip(moved) * _chain(sk, l, true)
			var local := parent.affine_inverse() * goal
			out.position_track_insert_key(tracks[b][0], t, local.origin)
			out.rotation_track_insert_key(tracks[b][1], t, local.basis.get_rotation_quaternion())
			parent = goal
	var rr := _chain(sk, sk.find_bone("handslot.r"), true).basis
	var rl := _chain(sk, sk.find_bone("handslot.l"), true).basis
	_left_gun = (rl.inverse() * _flip(Transform3D(rr * Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)).basis).orthonormalized()
	inst.free()
	return out


func _flip(t: Transform3D) -> Transform3D:
	var m := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	return m * t * m


func _chain(sk: Skeleton3D, bone: int, rest: bool) -> Transform3D:
	var t := Transform3D.IDENTITY
	while bone >= 0:
		t = (sk.get_bone_rest(bone) if rest else sk.get_bone_pose(bone)) * t
		bone = sk.get_bone_parent(bone)
	return t


## Coloca el arma en la mano. Los golpes avanzan hacia +X de la mano: el filo de las hachas de una hoja y la boca
## de las pistolas tienen que mirar hacia alli.
func grip(path: String, wp: Node3D, side: String) -> void:
	if is_gun(path):
		if side == "r":
			wp.rotation.y = PI / 2.0
		else:
			library("M")
			wp.basis = _left_gun
		return
	if path.contains("shield") or path.contains("Shield"):
		return
	if path.contains("fistweapon_B") and side == "l":
		return      # la mano izquierda va en espejo: asi las cuchillas miran adelante en las dos
	var b := local_bounds(wp)
	if absf(b.position.x) > b.end.x * 1.25:
		wp.rotation.y = PI


static func is_gun(path: String) -> bool:
	return path.contains("Gun_") or path.contains("shotgun") or path.contains("rossbow")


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
	# heroe vestido: el modelo solo pone el esqueleto y la ropa sale de su equipo
	var dressed: bool = def.has("outfit")
	for mi in meshes(model):
		if dressed:
			mi.visible = false
			continue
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
			if def.get("lava", false):
				var lm: StandardMaterial3D = mi.get_surface_override_material(i).duplicate()
				lm.next_pass = lava_mat()
				mi.set_surface_override_material(i, lm)
		ms.append(mi)
		body_ms.append(mi)
	var skel: Skeleton3D = model.find_child("Skeleton3D", true, false)
	# algun modelo llama distinto a su esqueleto y las animaciones no lo encontrarian
	skel.get_parent().name = "Rig_Large" if def.get("rig", "M") == "L" else "Rig_Medium"
	if dressed:
		var suit := Outfit.new()
		suit.skin = Data.SKINS.get(def.outfit.get("skin", ""), {})
		body_ms = suit.dress(skel, def.outfit.cls, def.outfit.gear, shadow, def.outfit.get("only", ""))
		ms.append_array(body_ms)
	for side in ["r", "l"]:
		var w = def.get("weapon_" + side, "")
		if w != "" and skel:
			var ba := BoneAttachment3D.new()
			ba.bone_name = "handslot." + side
			skel.add_child(ba)
			var wp := prop(w, shadow, def.get("wtint", Color.WHITE))
			ba.add_child(wp)
			grip(w, wp, side)
			if def.has("wscale"):
				wp.scale = Vector3.ONE * float(def.wscale)
			if dressed and String(w).contains("shield") and int(def.outfit.gear.guantes) >= 1:
				for smi in meshes(wp):
					smi.set_surface_override_material(0, Outfit.new().shield_material(def.outfit.cls, def.outfit.gear.guantes))
			weapons.append(wp)
			ms.append_array(meshes(wp))
	if def.has("crown") and skel:
		var hb := BoneAttachment3D.new()
		hb.bone_name = "head"
		skel.add_child(hb)
		var cr := _magma_crown() if def.crown == "magma" else (_lich_crown() if def.crown == "lich" else _nemes())
		hb.add_child(cr)
		ms.append_array(meshes(cr))
	var ap: AnimationPlayer = BossAnim.new() if def.get("boss", false) else AnimationPlayer.new()
	model.add_child(ap)
	if dressed and Data.SKINS.get(def.outfit.get("skin", ""), {}).has("ember"):
		var se := _glow_emitter(Color.html(Data.SKINS[def.outfit.skin].ember), 12, 1.2, 0.22, 1.5, 0.75)
		se.position = Vector3(0, 0.15, 0)
		root.add_child(se)
	if def.has("embers"):
		var em := _glow_emitter(def.embers, 12, 1.3, 0.34, 1.4, 1.1)
		em.position = Vector3(0, 0.3, 0)
		root.add_child(em)
	ap.add_animation_library("", library(def.get("rig", "M")))
	return {"root": root, "model": model, "anim": ap, "meshes": ms, "skel": skel, "weapons": weapons, "body": body_ms, "gear": [], "face": def.get("eyes", false)}


var _lava: StandardMaterial3D

## Grietas de lava que brillan encima de otro material.
func lava_mat() -> StandardMaterial3D:
	if _lava == null:
		_lava = StandardMaterial3D.new()
		_lava.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lava.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_lava.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_lava.albedo_texture = load("res://assets/sprites/fx_lava.png")
		_lava.uv1_triplanar = true
		_lava.uv1_scale = Vector3.ONE * 0.42
		_lava.albedo_color = Color(0.85, 0.62, 0.5)
	return _lava


## Cuernos de roca y llamas del Señor del Magma.
func _magma_crown() -> Node3D:
	var n := Node3D.new()
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.17, 0.12, 0.14)
	rock.roughness = 0.8
	rock.next_pass = lava_mat()
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(1.0, 0.55, 0.1)
	var add := func(r0: float, r1: float, h: float, mat: Material, p: Vector3, rot: Vector3) -> void:
		var m := CylinderMesh.new()
		m.bottom_radius = r0
		m.top_radius = r1
		m.height = h
		m.radial_segments = 7
		m.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.position = p
		mi.rotation = rot
		n.add_child(mi)
	for s in [-1.0, 1.0]:
		add.call(0.24, 0.17, 0.5, rock, Vector3(0.62 * s, 0.86, 0.0), Vector3(0, 0, -1.05 * s))
		add.call(0.17, 0.1, 0.46, rock, Vector3(0.95 * s, 1.16, 0.05), Vector3(0.1, 0, -0.35 * s))
		add.call(0.1, 0.0, 0.42, fire, Vector3(1.0 * s, 1.56, 0.08), Vector3(0.1, 0, 0.18 * s))
	for i in range(5):
		var a := (i - 2) * 0.42
		add.call(0.15, 0.0, 0.62 - absf(i - 2) * 0.12, fire if i % 2 == 0 else rock, Vector3(sin(a) * 0.5, 1.08 + cos(a) * 0.12, -0.12), Vector3(-0.35, 0, -a * 0.8))
	return n


## Corona de oro viejo del Rey Lich, encajada sobre la capucha, con puntas altas y gemas de alma.
func _lich_crown() -> Node3D:
	var n := Node3D.new()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.86, 0.62, 0.2)
	gold.metallic = 0.35
	gold.roughness = 0.45
	gold.rim_enabled = true
	gold.rim = 0.4
	var soul := StandardMaterial3D.new()
	soul.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	soul.albedo_color = Color(0.35, 1.0, 0.7)
	var add := func(r0: float, r1: float, h: float, seg: int, mat: Material, p: Vector3, rot: Vector3) -> void:
		var m := CylinderMesh.new()
		m.bottom_radius = r0
		m.top_radius = r1
		m.height = h
		m.radial_segments = seg
		m.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.position = p
		mi.rotation = rot
		n.add_child(mi)
	add.call(0.6, 0.64, 0.17, 16, gold, Vector3(0, 0.78, -0.03), Vector3.ZERO)
	add.call(0.66, 0.66, 0.05, 16, gold, Vector3(0, 0.71, -0.03), Vector3.ZERO)
	for i in range(8):
		var a := TAU * i / 8.0
		var tall := 0.52 if i % 2 == 0 else 0.3
		var d := Vector3(sin(a), 0, cos(a))
		# puntas que se abren hacia fuera
		add.call(0.13, 0.0, tall, 4, gold, Vector3(0, 0.84 + tall * 0.5, -0.03) + d * (0.63 + tall * 0.1), Vector3(cos(a) * 0.2, 0, -sin(a) * 0.2))
		if i % 2 == 0:
			add.call(0.07, 0.0, 0.1, 6, soul, Vector3(0, 0.8, -0.03) + d * 0.68, Vector3(PI / 2.0, a, 0))
	return n


## Tocado de faraon a rayas, con cobra y barba postiza. Va sobre el hueso de la cabeza.
func _nemes() -> Node3D:
	var n := Node3D.new()
	n.rotation.x = -0.3
	n.scale = Vector3.ONE * 0.92
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.93, 0.62, 0.12)
	gold.roughness = 0.45
	gold.metallic_specular = 0.7
	gold.rim_enabled = true
	gold.rim = 0.3
	var blue := gold.duplicate()
	blue.albedo_color = Color(0.07, 0.2, 0.52)
	var add := func(mesh: Mesh, mat: Material, p: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = p
		mi.rotation = rot
		mi.scale = sc
		n.add_child(mi)
	# casquete: anillos apilados que se cierran hacia arriba, alternando color
	for i in range(8):
		var a0 := PI * 0.5 * i / 8.0
		var a1 := PI * 0.5 * (i + 1) / 8.0
		var ring := CylinderMesh.new()
		ring.bottom_radius = 0.66 * cos(a0)
		ring.top_radius = 0.66 * cos(a1)
		ring.height = 0.56 * (sin(a1) - sin(a0))
		ring.radial_segments = 20
		ring.rings = 1
		add.call(ring, gold if i % 2 == 0 else blue, Vector3(0, 0.52 + 0.28 * (sin(a0) + sin(a1)), -0.03))
	# caidas a los lados y detras, tambien a rayas
	for i in range(9):
		var y := 0.52 - 0.105 * i
		var w := 0.2 + 0.018 * i
		var bx := BoxMesh.new()
		bx.size = Vector3(w, 0.106, 0.34)
		var m = gold if i % 2 == 1 else blue
		for s in [-1.0, 1.0]:
			add.call(bx, m, Vector3((0.6 + 0.016 * i) * s, y, 0.06 + 0.02 * i), Vector3(0, 0, 0.05 * s))
		var bk := BoxMesh.new()
		bk.size = Vector3(1.16, 0.106, 0.2)
		add.call(bk, m, Vector3(0, y, -0.5))
	# diadema, cobra y barba
	var band := CylinderMesh.new()
	band.bottom_radius = 0.69
	band.top_radius = 0.68
	band.height = 0.1
	band.radial_segments = 20
	add.call(band, gold, Vector3(0, 0.56, -0.03))
	var neck := CylinderMesh.new()
	neck.bottom_radius = 0.07
	neck.top_radius = 0.1
	neck.height = 0.34
	neck.radial_segments = 8
	add.call(neck, gold, Vector3(0, 0.76, 0.66), Vector3(0.18, 0, 0), Vector3(1.3, 1, 0.6))
	var hd := SphereMesh.new()
	hd.radius = 0.1
	hd.height = 0.18
	hd.radial_segments = 8
	hd.rings = 4
	var red := gold.duplicate()
	red.albedo_color = Color(0.85, 0.1, 0.08)
	add.call(hd, red, Vector3(0, 0.95, 0.73))
	var beard := CylinderMesh.new()
	beard.bottom_radius = 0.1
	beard.top_radius = 0.06
	beard.height = 0.34
	beard.radial_segments = 8
	add.call(beard, blue, Vector3(0, -0.12, 0.5), Vector3(-0.15, 0, 0))
	return n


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
		if mi.material_override is ShaderMaterial and mi.material_override.get_shader_parameter("rim_col") != null:
			# bestias: la malla se deforma en el shader, asi que el destello va dentro y no encima
			mi.material_override.set_shader_parameter("over", mat.albedo_color if mat is BaseMaterial3D else Color(0, 0, 0, 0))
			continue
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
			if m is BaseMaterial3D or m is ShaderMaterial:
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
	grad.set_color(0, Color(col.lightened(0.25), 0.75))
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
	m.billboard_keep_scale = true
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


## Caja que ocupa un modelo, en sus propias coordenadas.
func local_bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while stack.size() > 0:
		var it: Array = stack.pop_back()
		var node: Node = it[0]
		var tr: Transform3D = it[1]
		if node is Node3D and node != root:
			tr = tr * (node as Node3D).transform
		if node is MeshInstance3D:
			var a: AABB = tr * (node as MeshInstance3D).get_aabb()
			out = a if first else out.merge(a)
			first = false
		for ch in node.get_children():
			stack.append([ch, tr])
	return out


## Brillo pegado al arma: chispas repartidas a lo largo de la hoja (o de las palas del arco) y un
## destello pequeno en la punta. Nunca mas grande que el arma.
func _weapon_fx(c: Dictionary, wnode: Node3D, wt: int, col: Color, light: bool) -> void:
	if wt < 2:
		return
	var box := local_bounds(wnode)
	var axis := box.size.max_axis_index()
	var center := box.get_center()
	var length: float = box.size[axis]
	# el arco se agarra por el centro; en las demas el efecto va hacia el extremo alejado del mango
	var bow := false
	var dir := Vector3.ZERO
	dir[axis] = 1.0 if center[axis] >= 0.0 else -1.0
	var tip := center + dir * length * 0.4
	var mid := center if bow else center + dir * length * 0.2
	var extents := box.size * 0.3
	extents[axis] = length * (0.45 if bow else 0.28)

	var em := _glow_emitter(col, 4 + 2 * wt, 0.45, 0.13, 0.35)
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	em.emission_box_extents = extents
	em.position = mid
	em.initial_velocity_max = 0.25
	wnode.add_child(em)
	c.gear.append(em)
	if wt >= 3 and not bow:
		var gl := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.42, 0.42)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = load("res://assets/sprites/fx_glow.png")
		m.albedo_color = Color(col, 0.22)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		qm.material = m
		gl.mesh = qm
		gl.position = tip
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wnode.add_child(gl)
		c.gear.append(gl)
	if wt >= 4:
		var fl := _glow_emitter(Color(1.0, 0.5, 0.12) if col == GEAR_COL[3] else col, 6, 0.35, 0.14, 1.2)
		fl.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		fl.emission_box_extents = extents
		fl.position = mid
		wnode.add_child(fl)
		c.gear.append(fl)
		if light:
			var li := OmniLight3D.new()
			li.light_color = col
			li.light_energy = 0.25
			li.omni_range = 2.5
			li.position = mid
			wnode.add_child(li)
			c.gear.append(li)


## Aplica los efectos visuales del equipo segun nivel y rareza.
## weapon_item: item del arma (o null). body_tier/body_rar: resumen del resto del equipo.
func apply_gear_fx(c: Dictionary, weapon_item, body_tier: int, body_rar: int, full_stars := 0) -> void:
	for n in c.gear:
		if is_instance_valid(n):
			n.queue_free()
	c.gear = []
	# piezas con las 5 estrellas: polvo dorado que sube alrededor del heroe
	if full_stars > 0:
		var dust := _glow_emitter(Color(1.0, 0.85, 0.35), 8 + 3 * full_stars, 1.6, 0.2, 0.9, 0.8)
		dust.position = Vector3(0, 0.1, 0)
		c.root.add_child(dust)
		c.gear.append(dust)
	# ---- arma
	var wt := 0
	var wcol := GEAR_COL[0]
	if weapon_item != null:
		wt = Data.gear_tier(weapon_item)
		wcol = GEAR_COL[weapon_item.r]
	# los efectos se ajustan a la forma real de cada arma (espada, hacha, baston, arco...); el escudo no brilla
	var first := true
	for wnode in c.weapons:
		if String(wnode.scene_file_path).contains("shield"):
			continue
		var rim: Material = null
		if wt >= 1 or (weapon_item != null and weapon_item.r >= 2):
			rim = rim_mat(wcol, 0.3 + 0.08 * wt, 2.6)
		_next_pass(meshes(wnode), rim)
		_weapon_fx(c, wnode, wt, wcol, first)
		first = false
	# ---- cuerpo
	var bcol: Color = GEAR_COL[body_rar]
	_next_pass(c.body, rim_mat(bcol, 0.2 + 0.08 * body_tier, 3.2) if body_tier >= 1 else null)
	if body_tier >= 2:
		var ring := _gear_quad("res://assets/sprites/fx_aura.png", Color(bcol, 0.38), 3.0, 0.06)
		c.root.add_child(ring)
		c.gear.append(ring)
		c["ring"] = ring
	if body_tier >= 3:
		var orb := _glow_emitter(bcol, 14, 1.1, 0.3, 1.0, 1.3)
		orb.position = Vector3(0, 0.2, 0)
		c.root.add_child(orb)
		c.gear.append(orb)
	if body_tier >= 4:
		var col_m := _gear_quad("res://assets/sprites/fx_glow.png", Color(bcol, 0.1), 3.6, 0.08)
		c.root.add_child(col_m)
		c.gear.append(col_m)
		var li2 := OmniLight3D.new()
		li2.light_color = bcol
		li2.light_energy = 0.6
		li2.omni_range = 6.0
		li2.position = Vector3(0, 1.4, 0)
		c.root.add_child(li2)
		c.gear.append(li2)
