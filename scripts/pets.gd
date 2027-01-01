extends RefCounted
## Mascota que acompaña al heroe en la partida. Cada una ayuda a su manera (ver Data.PETS).

const Data = preload("res://scripts/data.gd")
const SIZE := 1.4             # en la partida, para que se luzcan al lado del heroe (2,5)
const Beasts = preload("res://scripts/beasts.gd")

var g                         # la partida (game.gd)
var id := ""
var def := {}
var c := {}                   # modelo
var pos := Vector2.ZERO
var face := 0.0
var look_at := 0.0
var vel := Vector2.ZERO
var mult := 1.0
var cd := 1.0
var act := 0.0                # tiempo que queda de la animacion de ataque
var dash := {}                # salto del hombre lobo
var side := 1.0


func setup(game) -> void:
	g = game
	id = Save.pet
	if not Data.PETS.has(id) or not Save.pets.has(id) or g.trial != "" or g.warm:
		id = ""
		return
	def = Data.PETS[id]
	mult = Data.pet_mult(Save.pets[id].lvl)
	c = Beasts.build(id, SIZE)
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
		"grifo":
			if cd <= 0.0:
				var z = g._nearest(pos, 9.0)
				if z != null:
					cd = 1.5
					_look(z.pos)
					for i in range(3):
						_spine(((z.pos - pos) as Vector2).normalized().rotated((i - 1) * 0.22))
					Sfx.play("kunai", -12.0)
		"wendigo":
			if cd <= 0.0 and g.hp < g.max_hp:
				cd = 7.0
				act = 0.8
				_anim("cast")
				g.hp = minf(g.max_hp, g.hp + g.max_hp * 0.045 * mult)
				var col := Color(0.3, 1.0, 0.6)
				g.fx.ring(g.pos, 1.8, col, 0.5, 0.08, 0.2)
				g.fx.burst(Vector3(g.pos.x, 0.8, g.pos.y), col, 12, 1.6, 0.4, 0.9, 2.5, "fx_glow", true)
				g.fx.number(Vector3(g.pos.x, 3.2, g.pos.y), "+%d" % int(g.max_hp * 0.045 * mult), Color("#7aff9a"), 1.0)
				Sfx.play("upgrade", -12.0)
		"lobo":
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
		"licantropo":
			if not dash.is_empty():
				dash.t -= delta
				var z: Dictionary = dash.z
				goal = z.pos
				spd = 16.0
				if z.dead or dash.t <= 0.0:
					dash = {}
				elif pos.distance_to(z.pos) < z.r + 1.3:
					# tres zarpazos seguidos
					_strike(z, 0.4)
					var tw: Tween = c.root.create_tween()
					for i in range(3):
						tw.tween_callback(func():
							if g.state != "play":
								return
							g.fx.impact(Vector3(z.pos.x + (i - 1) * 0.5, 1.0 + 0.3 * i, z.pos.y), Color(0.8, 0.5, 1.0))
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
		"corcel":
			if cd <= 0.0:
				var z = g._nearest(pos, 9.0)
				if z != null:
					cd = 2.2
					_look(z.pos)
					act = 0.5
					_anim("cast")
					_fireball(z.pos)
	var d := goal - pos
	var want := Vector2.ZERO
	if pos.distance_to(g.pos) > 16.0:
		pos = g.pos + Vector2(2.4 * side, 1.2)
		vel = Vector2.ZERO
	elif act <= 0.0 or not dash.is_empty():
		if d.length() > 0.35:
			want = d.limit_length(1.0) * minf(spd, d.length() * 4.0)
			look_at = atan2(d.x, d.y)
			_anim("run" if d.length() > 1.6 else "walk")
		else:
			_anim("idle")
	# acelera y frena con peso; mientras ataca todavia se desliza con el impulso que traia
	vel = vel.lerp(want, 1.0 - exp(-(9.0 if dash.is_empty() else 16.0) * delta))
	pos += vel * delta
	face = lerp_angle(face, look_at, 1.0 - exp(-13.0 * delta))
	c.root.position = Vector3(pos.x, 0, pos.y)
	c.root.rotation.y = face


func _look(p: Vector2) -> void:
	look_at = atan2(p.x - pos.x, p.y - pos.y)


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
	mi.material_override = g.fx._flat_mat(Color(1.0, 0.82, 0.35))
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
