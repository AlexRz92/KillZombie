extends RefCounted
## Mascota que acompaña al heroe en la partida. Cada una ayuda a su manera (ver Data.PETS).

const Data = preload("res://scripts/data.gd")
const DIR := "res://assets/models/pets/"
const SIZE := 1.4             # en la partida, para que se luzcan al lado del heroe (2,5)
const Rig = preload("res://scripts/beast_rig.gd")

var g                         # la partida (game.gd)
var id := ""
var def := {}
var c := {}                   # modelo
var pos := Vector2.ZERO
var face := 0.0
var mult := 1.0
var cd := 1.0
var act := 0.0                # tiempo que queda de la animacion de ataque
var dash := {}                # embestida de la hidra
var side := 1.0


## Modelo de una mascota (Grab3D, CC0). La usan la partida y la pantalla de mascotas.
static func build(pid: String) -> Dictionary:
	var d: Dictionary = Data.PETS[pid]
	var root := Node3D.new()
	var model := Node3D.new()
	root.add_child(model)
	var inst: Node3D = load(DIR + pid + ".glb").instantiate()
	model.add_child(inst)
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "beast.gdshader")
	var ms: Array = Models.meshes(inst)
	var skin: BaseMaterial3D = ms[0].mesh.surface_get_material(0)
	m.set_shader_parameter("tex", skin.albedo_texture)
	m.set_shader_parameter("glow", skin.emission_texture)
	m.set_shader_parameter("rim_col", d.rim)
	m.set_shader_parameter("hinge", d.get("hinge", Vector2(0.2, 1.0)))
	m.set_shader_parameter("hip", d.get("hip", 0.5))
	m.set_shader_parameter("stride", d.get("stride", 0.7))
	m.set_shader_parameter("neck_sway", d.get("sway", 0.05))
	for mi in ms:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = m
		mi.extra_cull_margin = 1.0
	var rig := Rig.new()
	rig.mats = [m]
	rig.model = model
	rig.fly = d.get("fly", 0.0)
	rig.wings = d.has("hinge")
	root.add_child(rig)
	if d.has("embers"):
		model.add_child(_embers(d.embers, d.color, 0.9 + rig.fly))
	return {"root": root, "model": model, "anim": rig, "meshes": ms}


## Brasas que suben del cuerpo.
static func _embers(n: int, col: Color, y: float) -> CPUParticles3D:
	var em := CPUParticles3D.new()
	em.amount = n
	em.lifetime = 0.9
	em.preprocess = 0.9
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = 0.55
	em.direction = Vector3.UP
	em.spread = 14.0
	em.gravity = Vector3(0, 1.3, 0)
	em.initial_velocity_min = 0.4
	em.initial_velocity_max = 0.9
	em.scale_amount_min = 0.07
	em.scale_amount_max = 0.18
	var gr := Gradient.new()
	gr.set_color(0, Color(col.lightened(0.5), 0.0))
	gr.add_point(0.25, Color(col, 0.85))
	gr.set_color(gr.get_point_count() - 1, Color(col.darkened(0.4), 0.0))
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
	em.position = Vector3(0, y, -0.1)
	return em


func setup(game) -> void:
	g = game
	id = Save.pet
	if not Data.PETS.has(id) or not Save.pets.has(id) or g.trial != "" or g.warm:
		id = ""
		return
	def = Data.PETS[id]
	mult = Data.pet_mult(Save.pets[id].lvl)
	c = build(id)
	c.model.scale = Vector3.ONE * SIZE
	var sh: MeshInstance3D = g.fx.flat("fx_shadow", Vector3.ZERO, 1.0, Color(0, 0, 0, 0.45), false)
	sh.reparent(c.root, false)
	sh.position = Vector3(0, 0.03, 0)
	g.add_child(c.root)
	pos = g.pos + Vector2(-2.4, 1.2)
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
	var goal: Vector2 = g.pos + Vector2(2.4 * side, 1.2)
	var spd: float = g.speed * 1.25
	match id:
		"sable":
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
				var z = g._nearest(pos, 2.6)
				if z != null:
					cd = 0.9
					_strike(z, 1.0)
		"guiverno":
			if cd <= 0.0:
				var z = g._nearest(pos, 9.0)
				if z != null:
					cd = 1.5
					_look(z.pos)
					for i in range(3):
						_spine(((z.pos - pos) as Vector2).normalized().rotated((i - 1) * 0.22))
					Sfx.play("kunai", -12.0)
		"fenix":
			if cd <= 0.0 and g.hp < g.max_hp:
				cd = 7.0
				act = 0.8
				_anim("cast")
				g.hp = minf(g.max_hp, g.hp + g.max_hp * 0.045 * mult)
				var col := Color(1.0, 0.62, 0.2)
				g.fx.ring(g.pos, 1.8, col, 0.5, 0.08, 0.2)
				g.fx.burst(Vector3(g.pos.x, 0.8, g.pos.y), col, 12, 1.6, 0.4, 0.9, 2.5, "fx_glow", true)
				g.fx.number(Vector3(g.pos.x, 3.2, g.pos.y), "+%d" % int(g.max_hp * 0.045 * mult), Color("#7aff9a"), 1.0)
				Sfx.play("upgrade", -12.0)
		"mamut":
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
		"hidra":
			if not dash.is_empty():
				dash.t -= delta
				var z: Dictionary = dash.z
				goal = z.pos
				spd = 16.0
				if z.dead or dash.t <= 0.0:
					dash = {}
				elif pos.distance_to(z.pos) < z.r + 1.3:
					# una mordida por cabeza
					_strike(z, 0.4)
					var tw: Tween = c.root.create_tween()
					for i in range(3):
						tw.tween_callback(func():
							if g.state != "play":
								return
							g.fx.impact(Vector3(z.pos.x + (i - 1) * 0.5, 1.0 + 0.3 * i, z.pos.y), Color(0.85, 0.4, 1.0))
							if i > 0 and not z.dead:
								_anim("idle")
								_strike(z, 0.4))
						tw.tween_interval(0.11)
					dash = {}
			elif cd <= 0.0:
				var z = g._nearest(pos, 7.0)
				if z != null:
					cd = 1.5
					dash = {"z": z, "t": 0.7}
		"dragon":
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
			pos = g.pos + Vector2(2.4 * side, 1.2)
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
	n.position = Vector3(pos.x + sin(face) * 1.3, 2.0, pos.y + cos(face) * 1.3)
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
