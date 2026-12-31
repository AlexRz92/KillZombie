extends RefCounted
## Mascota que acompaña al heroe en la partida. Cada una ayuda a su manera (ver Data.PETS).

const Data = preload("res://scripts/data.gd")
const DIR := "res://assets/models/pets/"
const SIZE := 0.62            # las del paquete miden 1,4; el heroe, 2,5
const ANIMS := {"idle": "idle", "walk": "walk", "run": "run", "bite": "eat", "cast": "gesture-positive", "dance": "dance"}

const CROWN_Y := 1.47

static var _libs := {}

var g                         # la partida (game.gd)
var id := ""
var def := {}
var c := {}                   # modelo
var pos := Vector2.ZERO
var face := 0.0
var mult := 1.0
var cd := 1.0
var act := 0.0                # tiempo que queda de la animacion de ataque
var dash := {}                # embestida del dino
var side := 1.0


## Modelo de una mascota (Kenney, CC0). La usan la partida y la pantalla de mascotas.
static func build(pid: String) -> Dictionary:
	var d: Dictionary = Data.PETS[pid]
	var root := Node3D.new()
	var model := Node3D.new()
	model.scale = Vector3.ONE * SIZE
	root.add_child(model)
	var inst: Node3D = load(DIR + d.file + ".glb").instantiate()
	inst.position.y = d.get("lift", 0.0)
	model.add_child(inst)
	var ms: Array = Models.meshes(inst)
	for mi in ms:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in range(mi.mesh.get_surface_count()):
			mi.set_surface_override_material(i, Models.toon(mi.mesh.surface_get_material(i), null, Color(0.92, 0.92, 0.92)))
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if not _libs.has(pid):
		var lib := AnimationLibrary.new()
		for k in ANIMS:
			if ap.has_animation(ANIMS[k]):
				var a: Animation = ap.get_animation(ANIMS[k]).duplicate()
				a.loop_mode = Animation.LOOP_NONE if k in ["bite", "cast"] else Animation.LOOP_LINEAR
				lib.add_animation(k, a)
		_libs[pid] = lib
	for n in ap.get_animation_library_list():
		ap.remove_animation_library(n)
	ap.add_animation_library("", _libs[pid])
	if d.get("royal", false):
		_royal(inst.find_child("body", true, false), ms)
	return {"root": root, "model": model, "anim": ap, "meshes": ms}


## Corona de oro y brasas en la melena: la legendaria se reconoce de lejos.
static func _royal(body: Node3D, ms: Array) -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.7, 0.12)
	gold.roughness = 0.35
	gold.metallic_specular = 0.8
	gold.rim_enabled = true
	gold.rim = 0.4
	var gem := StandardMaterial3D.new()
	gem.albedo_color = Color(0.95, 0.12, 0.2)
	gem.roughness = 0.2
	var crown := Node3D.new()
	body.add_child(crown)
	crown.position = Vector3(0, CROWN_Y, 0.1)
	crown.rotation.x = -0.1
	crown.scale = Vector3.ONE * 1.25
	var add := func(m: Mesh, mat: Material, p: Vector3, rot := Vector3.ZERO) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.position = p
		mi.rotation = rot
		crown.add_child(mi)
		ms.append(mi)
	var band := CylinderMesh.new()
	band.bottom_radius = 0.33
	band.top_radius = 0.37
	band.height = 0.16
	band.radial_segments = 14
	add.call(band, gold, Vector3.ZERO)
	for i in range(7):
		var a := TAU * i / 7.0
		var sp := CylinderMesh.new()
		sp.bottom_radius = 0.1
		sp.top_radius = 0.0
		sp.height = 0.26
		sp.radial_segments = 6
		add.call(sp, gold, Vector3(sin(a) * 0.32, 0.18, cos(a) * 0.32), Vector3(cos(a) * 0.18, 0, -sin(a) * 0.18))
	var ball := SphereMesh.new()
	ball.radius = 0.07
	ball.height = 0.14
	ball.radial_segments = 8
	ball.rings = 4
	for i in range(3):
		var a := (i - 1) * 0.75
		add.call(ball, gem, Vector3(sin(a) * 0.36, 0.0, cos(a) * 0.36))
	var em := CPUParticles3D.new()
	em.amount = 16
	em.lifetime = 0.8
	em.preprocess = 0.8
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = 0.55
	em.direction = Vector3.UP
	em.spread = 14.0
	em.gravity = Vector3(0, 1.6, 0)
	em.initial_velocity_min = 0.5
	em.initial_velocity_max = 1.1
	em.scale_amount_min = 0.14
	em.scale_amount_max = 0.34
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.85, 0.35, 0.0))
	gr.add_point(0.25, Color(1.0, 0.6, 0.12, 0.85))
	gr.set_color(gr.get_point_count() - 1, Color(0.95, 0.12, 0.02, 0.0))
	em.color_ramp = gr
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = load("res://assets/sprites/fx_glow.png")
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	q.material = m
	em.mesh = q
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	em.position = Vector3(0, CROWN_Y * 0.7, -0.35)
	body.add_child(em)


func setup(game) -> void:
	g = game
	id = Save.pet
	if not Data.PETS.has(id) or not Save.pets.has(id) or g.trial != "" or g.warm:
		id = ""
		return
	def = Data.PETS[id]
	mult = Data.pet_mult(Save.pets[id].lvl)
	c = build(id)
	var sh: MeshInstance3D = g.fx.flat("fx_shadow", Vector3.ZERO, 1.0, Color(0, 0, 0, 0.45), false)
	sh.reparent(c.root, false)
	sh.position = Vector3(0, 0.03, 0)
	g.add_child(c.root)
	pos = g.pos + Vector2(-1.6, 1.2)
	_anim("walk")


## walk, run, idle, bite (morder) y cast (lanzar algo)
func _anim(k: String) -> void:
	if c.anim.current_animation != k:
		c.anim.play(k, 0.1)


func _dmg() -> float:
	return g._dmg(def.dmg) * mult


func update(delta: float) -> void:
	if id == "":
		return
	cd -= delta
	act = maxf(0.0, act - delta)
	if g.moving:
		side = -1.0 if g.joy_vec.x > 0.1 else (1.0 if g.joy_vec.x < -0.1 else side)
	var goal: Vector2 = g.pos + Vector2(1.7 * side, 1.0)
	var spd: float = g.speed * 1.25
	match id:
		"perro":
			# corre hasta la gema o moneda suelta mas cercana y la manda hacia el heroe
			var best = null
			var bd := 9.0
			for p in g.pickups:
				if p.vac or not (p.k == "gem" or p.k == "coin"):
					continue
				var d: float = p.pos.distance_to(pos)
				if d < bd and p.pos.distance_to(g.pos) < 10.0:
					bd = d
					best = p
			if best != null:
				goal = best.pos
				spd = g.speed * 1.7
				if bd < 1.2:
					for p in g.pickups:
						if (p.k == "gem" or p.k == "coin") and p.pos.distance_to(pos) < 2.6:
							p.vac = true
			if cd <= 0.0:
				var z = g._nearest(pos, 2.2)
				if z != null:
					cd = 0.9
					_strike(z, 1.0)
		"abeja":
			if cd <= 0.0:
				var z = g._nearest(pos, 9.0)
				if z != null:
					cd = 1.5
					_look(z.pos)
					for i in range(3):
						_spine(((z.pos - pos) as Vector2).normalized().rotated((i - 1) * 0.22))
					Sfx.play("kunai", -12.0)
		"panda":
			if cd <= 0.0 and g.hp < g.max_hp:
				cd = 7.0
				act = 0.8
				_anim("cast")
				g.hp = minf(g.max_hp, g.hp + g.max_hp * 0.045 * mult)
				var col := Color(0.4, 1.0, 0.6)
				g.fx.ring(g.pos, 1.8, col, 0.5, 0.08, 0.2)
				g.fx.burst(Vector3(g.pos.x, 0.8, g.pos.y), col, 12, 1.6, 0.4, 0.9, 2.5, "fx_glow", true)
				g.fx.number(Vector3(g.pos.x, 3.2, g.pos.y), "+%d" % int(g.max_hp * 0.045 * mult), Color("#7aff9a"), 1.0)
				Sfx.play("upgrade", -12.0)
		"pinguino":
			if cd <= 0.0:
				var z = g._nearest(pos, 7.0)
				if z != null:
					cd = 3.4
					_look(z.pos)
					act = 0.6
					_anim("cast")
					var p: Vector2 = z.pos
					g.fx.ring(p, 3.2, Color(0.65, 0.9, 1.0), 0.4, 0.08, 0.3)
					g.fx.burst(Vector3(p.x, 1.0, p.y), Color(0.7, 0.92, 1.0), 14, 3.4, 0.7, 0.6, 0.5, "fx_glow", true)
					for o in g.enemies:
						if not o.dead and o.pos.distance_to(p) < 3.2 + o.r:
							o.slow = maxf(o.slow, 1.6)
							o["tint"] = Models.freeze_mat
							if not o.boss:
								o["stun"] = maxf(o.get("stun", 0.0), 0.8)
							g._hit(o, _dmg(), Vector2.ZERO, false)
					Sfx.play("frost", -12.0)
		"tigre":
			if not dash.is_empty():
				dash.t -= delta
				var z: Dictionary = dash.z
				goal = z.pos
				spd = 16.0
				if z.dead or dash.t <= 0.0:
					dash = {}
				elif pos.distance_to(z.pos) < z.r + 0.9:
					_strike(z, 1.0)
					g.fx.impact(Vector3(z.pos.x, 1.2, z.pos.y), Color(1.0, 0.8, 0.4))
					dash = {}
			elif cd <= 0.0:
				var z = g._nearest(pos, 7.0)
				if z != null:
					cd = 1.5
					dash = {"z": z, "t": 0.7}
		"leon":
			if cd <= 0.0:
				var z = g._nearest(pos, 9.0)
				if z != null:
					cd = 2.2
					_look(z.pos)
					act = 0.5
					_anim("cast")
					_fireball(z.pos)
	var d := goal - pos
	if act <= 0.0 or not dash.is_empty():
		if pos.distance_to(g.pos) > 16.0:
			pos = g.pos + Vector2(1.7 * side, 1.0)
		elif d.length() > 0.35:
			pos += d.limit_length(1.0) * minf(spd, d.length() * 5.0) * delta
			face = lerp_angle(face, atan2(d.x, d.y), minf(1.0, delta * 10.0))
			_anim("run" if d.length() > 1.6 else "walk")
		else:
			_anim("idle")
	c.root.position = Vector3(pos.x, 0, pos.y)
	c.root.rotation.y = face


func _look(p: Vector2) -> void:
	face = atan2(p.x - pos.x, p.y - pos.y)


func _strike(z: Dictionary, k: float) -> void:
	_look(z.pos)
	act = 0.35
	_anim("bite")
	g._hit(z, _dmg() * k, (z.pos - pos).normalized() * 5.0, true)


func _spine(d: Vector2) -> void:
	act = 0.4
	_anim("cast")
	var n := Node3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = 0.09
	m.height = 0.6
	m.radial_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = g.fx._flat_mat(Color(0.8, 1.0, 0.45))
	mi.rotation.x = PI / 2.0
	n.add_child(mi)
	g.add_child(n)
	n.rotation.y = atan2(d.x, d.y)
	g.shots.append({"k": "spine", "node": n, "pos": pos + d * 0.6, "vel": d * 14.0, "dmg": _dmg() * 0.6, "life": 0.8, "pierce": 3, "hit": {}, "y": 0.9})


## Bola de fuego en arco que explota al caer.
func _fireball(to: Vector2) -> void:
	var n: Node3D = g._enemy_orb(Color(1.0, 0.45, 0.1), 0.3)
	g.add_child(n)
	g.fx.trail(n, Vector3.ZERO, 10, 0.35, Color(1.0, 0.85, 0.4), Color(1.0, 0.25, 0.05), 2.0, 0.0)
	n.position = Vector3(pos.x, 1.0, pos.y)
	var from := n.position
	var tw := n.create_tween()
	tw.tween_method(func(u: float):
		n.position = from.lerp(Vector3(to.x, 0.4, to.y), u) + Vector3(0, sin(u * PI) * 2.2, 0), 0.0, 1.0, 0.45)
	tw.tween_callback(func():
		n.queue_free()
		if g.state != "play":
			return
		g.fx.blast(to, 2.4, Color(1.0, 0.95, 0.6), Color(1.0, 0.35, 0.05))
		Sfx.play("boom", -14.0)
		for o in g.enemies:
			if not o.dead and o.pos.distance_to(to) < 2.4 + o.r:
				g._hit(o, _dmg(), (o.pos - to).normalized() * 5.0, false))
