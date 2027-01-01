extends RefCounted
## Mascota que acompaña al heroe en la partida. Cada una ayuda a su manera (ver Data.PETS).

const Data = preload("res://scripts/data.gd")
const Muzzle = preload("res://scripts/muzzle.gd")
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
var cd2 := 3.0                # segundo ataque, si lo tiene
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
	cd2 -= delta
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
		"raptor", "tricera":
			# el raptor salta a una presa; el triceratops atraviesa la fila entera
			var ram := id == "tricera"
			if not dash.is_empty():
				dash.t -= delta
				goal = pos + dash.d * 4.0
				spd = 15.0
				for o in g.enemies:
					if not o.dead and not dash.hit.has(o.id) and o.pos.distance_to(pos) < o.r + (1.5 if ram else 1.1):
						dash.hit[o.id] = true
						g._hit(o, _dmg() * (1.0 if ram else 1.3), dash.d * (12.0 if ram else 4.0), true)
						g.fx.impact(Vector3(o.pos.x, 1.0, o.pos.y), def.color)
						if not ram:
							dash.t = 0.0
							_anim("bite")
							act = 0.3
				if dash.t <= 0.0:
					dash = {}
			elif cd <= 0.0:
				var z = g._nearest(pos, 8.0 if ram else 6.5)
				if z != null:
					cd = 2.8 if ram else 1.0
					var dd: Vector2 = (z.pos - pos).normalized()
					dash = {"d": dd, "t": 0.5 if ram else 0.45, "hit": {}}
					look_at = atan2(dd.x, dd.y)
					if ram:
						g.fx.burst(Vector3(pos.x, 0.3, pos.y), Color(0.7, 0.62, 0.5, 0.7), 8, 3.0, 0.7, 0.5)
		"hueso":
			if cd <= 0.0:
				var z = g._nearest(pos, 7.0)
				if z != null:
					goal = z.pos
					spd = g.speed * 1.4
					if pos.distance_to(z.pos) < 2.2 + z.r:
						cd = 1.7
						act = 0.75
						_look(z.pos)
						_anim("cast")
						_after(0.38, func():
							g.fx.slash(Vector3(pos.x, 0, pos.y), face, 2.8, PI, Color(0.8, 0.9, 1.0), 0.22, true, false)
							Sfx.play("slash", -12.0)
							_around(pos, 2.8, 1.0, 5.0, 0.0))
		"toro":
			if cd <= 0.0 and g._nearest(pos, 3.6) != null:
				cd = 3.2
				act = 0.8
				_anim("cast")
				_after(0.38, func():
					g.fx.ring(pos, 3.6, Color(1.0, 0.55, 0.15), 0.4, 0.12, 0.35)
					g.fx.blast(pos, 2.2, Color(1.0, 0.8, 0.3), Color(1.0, 0.35, 0.05))
					g.fx.debris(Vector3(pos.x, 0.3, pos.y), Color(0.4, 0.3, 0.24), 8, 7.0)
					Sfx.play("boom", -14.0)
					_around(pos, 3.6, 1.0, 9.0, 0.9))
			elif cd <= 0.6:
				var z = g._nearest(pos, 8.0)
				if z != null:
					goal = z.pos
		"glacial":
			if cd <= 0.0:
				var z = g._nearest(pos, 7.5)
				if z != null:
					cd = 3.0
					act = 1.0
					_look(z.pos)
					_anim("cast")
					var dd: Vector2 = (z.pos - pos).normalized()
					_after(0.62, func():
						Sfx.play("frost", -12.0)
						for i in range(5):
							var q := pos + dd * (1.4 + 1.35 * i)
							_after(0.02 + 0.06 * i, func():
								_spikes(q, 1.0 + 0.1 * i)
								_around(q, 1.3, 0.75, 2.0, 0.5)))
		"rex":
			if cd2 <= 0.0 and g._nearest(pos, 6.0) != null:
				cd2 = 8.0
				cd = maxf(cd, 1.0)
				act = 0.8
				_anim("bite")
				_after(0.3, func():
					var m := Muzzle.point(c)
					g.fx.spark(m, 2.2, Color(1.0, 0.6, 0.3), 0.2, 4.0)
					for i in range(3):
						g.fx.ring(pos, 3.0 + 1.5 * i, Color(1.0, 0.45, 0.2), 0.35 + 0.1 * i, 0.07, 0.1)
					g.shake = maxf(g.shake, 0.5)
					Sfx.play("roar", -8.0)
					for o in g.enemies:
						if not o.dead and o.pos.distance_to(pos) < 6.0:
							o["vuln"] = 3.0
							if not o.boss:
								o.slow = maxf(o.slow, 1.5))
			elif cd <= 0.0:
				var z = g._nearest(pos, 6.5)
				if z != null:
					goal = z.pos
					spd = g.speed * 1.5
					if pos.distance_to(z.pos) < 2.0 + z.r:
						cd = 1.5
						act = 0.5
						_look(z.pos)
						_anim("bite")
						_after(0.24, func():
							var q := pos + Vector2(sin(face), cos(face)) * 1.5
							g.fx.impact(Vector3(q.x, 1.2, q.y), Color(1.0, 0.5, 0.3), true)
							Sfx.play("hit", -8.0)
							_around(q, 1.7, 1.0, 6.0, 0.0))
		"grifo":
			if cd <= 0.0:
				var z = g._nearest(pos, 9.0)
				if z != null:
					cd = 1.5
					_look(z.pos)
					act = 0.5
					_anim("cast")
					# bate las alas y de cada una sale una pluma; la del medio, del pecho
					_after(0.36, func():
						for i in range(3):
							var o: Vector3 = c.anim.wing_tip(float(i - 1)) if i != 1 else c.anim.mouth()
							var v: Vector2 = (z.pos - Vector2(o.x, o.z)).normalized()
							_spine(v, o)
						Sfx.play("kunai", -12.0))
		"wendigo":
			if cd <= 0.0 and g.hp < g.max_hp:
				cd = 7.0
				act = 0.8
				_anim("cast")
				var col := Color(0.3, 1.0, 0.6)
				# el alma sale de la cornamenta y vuela hasta el heroe
				_after(0.4, func(): _fly(c.anim.mouth() + Vector3(0, 0.7, 0), func(): return Vector3(g.pos.x, 1.4, g.pos.y), 0.35, 1.6, col, 0.28, func(): _heal(col)))
		"lobo":
			if cd <= 0.0:
				var z = g._nearest(pos, 7.0)
				if z != null:
					cd = 3.4
					_look(z.pos)
					act = 0.6
					_anim("cast")
					var ice := Color(0.65, 0.92, 1.0)
					_after(0.34, func():
						# el aullido: ondas desde el hocico y el frio que viaja hasta la presa
						g.fx.spark(c.anim.mouth(), 1.6, ice, 0.25, 3.0)
						g.fx.ring(pos, 2.4, ice, 0.5, 0.06, 0.1)
						_fly(c.anim.mouth(), func(): return Vector3(z.pos.x, 0.6, z.pos.y), 0.22, 0.8, ice, 0.24, func(): _freeze(z.pos)))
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
					act = 0.6
					_anim("cast")
					# baja la cabeza, la sacude hacia arriba y ahi suelta la llamarada
					_after(0.4, func(): _fireball(z.pos))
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


## Daño en un circulo. stun = segundos que los deja quietos.
func _around(p: Vector2, r: float, k: float, kb: float, stun: float) -> void:
	for o in g.enemies:
		if o.dead or o.pos.distance_to(p) > r + o.r:
			continue
		if stun > 0.0 and not o.boss:
			o["stun"] = maxf(o.get("stun", 0.0), stun)
		g._hit(o, _dmg() * k, (o.pos - p).normalized() * kb, true)


## Puas de hielo que brotan y se hunden.
func _spikes(p: Vector2, r: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.y)
	for i in range(4):
		var m := CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = r * (0.3 if i == 0 else 0.2)
		m.height = r * (1.9 if i == 0 else 1.1)
		m.radial_segments = 5
		m.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = g.bosses._ice_mat()
		var a := TAU * i / 3.0 + randf()
		var q := 0.0 if i == 0 else r * 0.45
		mi.position = Vector3(cos(a) * q, m.height * 0.42, sin(a) * q)
		mi.rotation = Vector3(sin(a), 0, -cos(a)) * (0.0 if i == 0 else 0.35)
		root.add_child(mi)
	g.add_child(root)
	root.scale = Vector3(1, 0.05, 1)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_property(root, "scale", Vector3(0.7, 0.01, 0.7), 0.2)
	tw.tween_callback(root.queue_free)


func _look(p: Vector2) -> void:
	look_at = atan2(p.x - pos.x, p.y - pos.y)


func _strike(z: Dictionary, k: float) -> void:
	_look(z.pos)
	act = 0.35
	_anim("bite")
	# el daño entra cuando la mordida o la zarpa llega
	_after(0.17, func():
		if not z.dead:
			g._hit(z, _dmg() * k, (z.pos - pos).normalized() * 5.0, true))


func _after(t: float, fn: Callable) -> void:
	var tw: Tween = c.root.create_tween()
	tw.tween_interval(t)
	tw.tween_callback(func():
		if g.state == "play":
			fn.call())


## Algo que vuela desde a hasta donde este el objetivo y al llegar hace su efecto.
func _fly(a: Vector3, to: Callable, dur: float, h: float, col: Color, size: float, done: Callable) -> void:
	var n: Node3D = g._enemy_orb(col, size)
	g.add_child(n)
	n.position = a
	var tw := n.create_tween()
	tw.tween_method(func(u: float): n.position = a.lerp(to.call(), u) + Vector3(0, sin(u * PI) * h, 0), 0.0, 1.0, dur)
	tw.tween_callback(func():
		n.queue_free()
		if g.state == "play":
			done.call())


func _heal(col: Color) -> void:
	g.hp = minf(g.max_hp, g.hp + g.max_hp * 0.045 * mult)
	g.fx.ring(g.pos, 1.8, col, 0.5, 0.08, 0.2)
	g.fx.burst(Vector3(g.pos.x, 0.8, g.pos.y), col, 12, 1.6, 0.4, 0.9, 2.5, "fx_glow", true)
	g.fx.number(Vector3(g.pos.x, 3.2, g.pos.y), "+%d" % int(g.max_hp * 0.045 * mult), Color("#7aff9a"), 1.0)
	Sfx.play("upgrade", -12.0)


func _freeze(p: Vector2) -> void:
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


func _spine(d: Vector2, o: Vector3) -> void:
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
	g.shots.append({"k": "spine", "node": n, "pos": Vector2(o.x, o.z), "vel": d * 14.0, "dmg": _dmg() * 0.6, "life": 0.8, "pierce": 3, "hit": {}, "y": clampf(o.y, 0.9, 1.7)})


## Bola de fuego en arco que explota al caer.
func _fireball(to: Vector2) -> void:
	var n: Node3D = g._enemy_orb(Color(1.0, 0.45, 0.1), 0.3)
	g.add_child(n)
	g.fx.trail(n, Vector3.ZERO, 10, 0.35, Color(1.0, 0.85, 0.4), Color(1.0, 0.25, 0.05), 2.0, 0.0)
	n.position = c.anim.mouth()
	g.fx.spark(n.position, 1.6, Color(1.0, 0.7, 0.3), 0.14, 3.0)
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
