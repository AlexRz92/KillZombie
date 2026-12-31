extends RefCounted
## Cerebro de los jefes. Cada jefe tiene su repertorio; nunca repite los dos ultimos
## ataques, y a media vida se enfurece y suma ataques nuevos.
## Todo ataque se avisa en el suelo antes de golpear.

const Data = preload("res://scripts/data.gd")

const RED := Color(1.0, 0.18, 0.12, 0.95)

var g                    # la partida (game.gd)
var jobs: Array = []     # {t, fn, z}: golpes con retraso
var movers: Array = []   # {fn, z}: fn(delta) -> bool (sigue vivo)


func setup(game) -> void:
	g = game


## Devuelve la velocidad del jefe este cuadro.
func update(z: Dictionary, dir: Vector2, dist: float, delta: float) -> Vector2:
	var b: Dictionary = Data.BOSSES[z.def]
	if not z.has("enraged") and z.hp < z.maxhp * 0.5:
		_enrage(z)
	z.busy = maxf(0.0, z.busy - delta)
	z.atk -= delta
	if z.drive > 0.0:
		# embestida en curso
		z.drive -= delta
		z.face = atan2(z.dir.x, z.dir.y)
		if randf() < delta * 30.0:
			g.fx.burst(_v3(z.pos, 0.3), Color(0.7, 0.6, 0.45, 0.7), 3, 2.0, 1.0, 0.5)
		if z.drive <= 0.0:
			_anim(z, "walk")
			g.shake = maxf(g.shake, 0.8)
		return z.dir * 17.0
	if z.busy > 0.0:
		return Vector2.ZERO
	if z.atk <= 0.0:
		_pick_move(z, dist)
		return Vector2.ZERO
	if z.act <= 0.0 and z.c.anim.current_animation != b.walk:
		_anim(z, "walk")
	var sp: float = z.speed * (0.5 if z.slow > 0.0 else 1.0)
	if b.get("kite", false):
		if dist < 6.0:
			return -dir * sp
		if dist < 9.0:
			return dir.orthogonal() * sp * 0.7
	return dir * sp


## Ejecuta lo pendiente. Se llama una vez por cuadro.
func tick(delta: float) -> void:
	var due: Array = []
	for j in jobs:
		j.t -= delta
		if j.t <= 0.0:
			due.append(j)
	jobs = jobs.filter(func(j): return j.t > 0.0)
	for j in due:
		if not j.z.dead and g.state == "play":
			(j.fn as Callable).call()
	var cur := movers
	movers = []
	var keep: Array = []
	for m in cur:
		if (m.fn as Callable).call(delta):
			keep.append(m)
	movers = keep + movers


func _enrage(z: Dictionary) -> void:
	z["enraged"] = true
	z.speed *= 1.25
	g._banner("¡%s SE ENFURECE!" % String(z.name).to_upper(), Color("#ff4a3a"))
	Sfx.play("roar")
	g.shake = 1.6
	g.fx.ring(z.pos, 6.0, Color(1.0, 0.2, 0.1), 0.6)
	g.fx.pillar(z.pos, 1.2, Color(1.0, 0.2, 0.05), 9.0, 0.8)


func _moves(z: Dictionary) -> Array:
	var b: Dictionary = Data.BOSSES[z.def]
	var out: Array = b.moves.duplicate()
	if z.has("enraged"):
		out.append_array(b.rage)
	return out


## Elige un ataque distinto a los dos ultimos y que tenga sentido a esa distancia.
func _pick_move(z: Dictionary, dist: float) -> void:
	var pool: Array = []
	for m in _moves(z):
		if z.last.has(m):
			continue
		if m in ["charge", "triple_charge", "hook"] and dist < 3.0:
			continue
		if m in ["slam", "cleave"] and dist > 8.0:
			continue
		pool.append(m)
	if pool.is_empty():
		pool = _moves(z).filter(func(m): return z.last.is_empty() or m != z.last[-1])
	var move: String = pool[randi() % pool.size()]
	z.last.append(move)
	if z.last.size() > 2:
		z.last.pop_front()
	var rest := 1.3 if z.has("enraged") else 2.3
	if z.has("rest"):
		# guardianes de ascenso: atacan mucho mas seguido
		rest = float(z.rest) * (0.6 if z.has("enraged") else 1.0)
	var dur := _start(z, move)
	z.busy = dur
	z.act = dur
	z.atk = dur + rest


# ------------------------------------------------------------------ UTILIDADES

func _later(z: Dictionary, t: float, fn: Callable) -> void:
	jobs.append({"t": t, "fn": fn, "z": z})


func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _anim(z: Dictionary, kind: String, speed := 1.0) -> void:
	var b: Dictionary = Data.BOSSES[z.def]
	var n: String = b[kind] if b.has(kind) else b.attack
	if z.c.anim.has_animation(n):
		z.c.anim.play(n, 0.12, speed)
		if kind != "walk":
			z.c.anim.seek(0.0)


func _to_player(z: Dictionary) -> Vector2:
	var d: Vector2 = g.pos - z.pos
	return d.normalized() if d.length() > 0.01 else Vector2.RIGHT


func _face(z: Dictionary, d: Vector2) -> void:
	z.face = atan2(d.x, d.y)


## Golpe de zona avisado: circulo rojo, espera y daño.
func _blast(z: Dictionary, p: Vector2, r: float, wait: float, mult: float, hot: Color, mid: Color) -> void:
	g.fx.telegraph(p, r, wait, RED)
	_later(z, wait, func():
		g.fx.blast(p, r, hot, mid)
		g.fx.debris(_v3(p, 0.3), Color(0.42, 0.34, 0.26), 6, 8.0)
		g.shake = maxf(g.shake, 0.6)
		if p.distance_to(g.pos) < r + 0.3:
			g._hurt(z.dmg * mult))


func _line_hit(p: Vector2, d: Vector2, length: float, half: float) -> bool:
	var rel: Vector2 = g.pos - p
	var along := rel.dot(d)
	return along > 0.0 and along < length and absf(rel.cross(d)) < half + 0.4


# ------------------------------------------------------------------ REPERTORIO

## Lanza el ataque y devuelve cuanto tiempo queda ocupado el jefe.
func _start(z: Dictionary, move: String) -> float:
	var d := _to_player(z)
	_face(z, d)
	var col: Color = Data.BOSSES[z.def].color
	match move:
		"slam":
			_anim(z, "attack", 0.8)
			g.fx.telegraph(z.pos, 5.5, 0.95, RED)
			_later(z, 0.95, func(): g._shockwave(z.pos, 5.5, z.dmg * 1.3))
			return 1.35
		"double_slam":
			_anim(z, "attack", 0.8)
			var p: Vector2 = z.pos
			g.fx.telegraph(p, 4.2, 0.9, RED)
			_later(z, 0.9, func():
				g._shockwave(p, 4.2, z.dmg)
				_anim(z, "attack", 1.1)
				for i in range(12):
					_blast(z, p + Vector2.RIGHT.rotated(TAU * i / 12.0) * 6.8, 2.3, 0.85, 1.0, col.lightened(0.5), col))
			return 2.0
		"charge", "triple_charge":
			var n := 3 if move == "triple_charge" else 1
			for i in range(n):
				_later(z, 1.35 * i + 0.01, func():
					var dd := _to_player(z)
					_face(z, dd)
					z.dir = dd
					_anim(z, "attack", 0.6)
					g.fx.line_warn(z.pos, dd, 12.0, 0.75)
					_later(z, 0.75, func():
						_anim(z, "run", 1.7)
						Sfx.play("roar", -8.0)
						z.drive = 0.6))
			return 1.35 * n + 0.2
		"leap":
			var from: Vector2 = z.pos
			var to: Vector2 = g.pos
			_anim(z, "attack", 0.7)
			g.fx.telegraph(to, 4.0, 1.05, RED)
			var st := {"t": 0.0}
			movers.append({"z": z, "fn": func(delta):
				st.t += delta
				if z.dead:
					return false
				var k := clampf((st.t - 0.35) / 0.7, 0.0, 1.0)
				z.pos = from.lerp(to, k)
				z.c.model.position.y = sin(k * PI) * 6.0
				if st.t < 1.05:
					return true
				z.c.model.position.y = 0.0
				g._shockwave(to, 4.0, z.dmg * 1.4)
				return false})
			return 1.5
		"volley_ring":
			_anim(z, "cast")
			g.fx.runes_burst(z.pos, 3.0, col)
			for w in range(3):
				_later(z, 0.55 + 0.45 * w, func():
					for i in range(14):
						var a := TAU * i / 14.0 + w * 0.22
						g._enemy_shot(z.pos, Vector2.RIGHT.rotated(a), z.dmg * 0.45, "boss", 5.5, col)
					Sfx.play("spit", -4.0))
			return 1.9
		"fan":
			_anim(z, "cast")
			g.fx.line_warn(z.pos, d, 11.0, 0.55, 4.0)
			for w in range(3):
				_later(z, 0.55 + 0.4 * w, func():
					var base := _to_player(z).angle()
					_face(z, _to_player(z))
					for i in range(7):
						g._enemy_shot(z.pos, Vector2.RIGHT.rotated(base + (i - 3) * 0.17 + (0.08 if w == 1 else 0.0)), z.dmg * 0.45, "boss", 8.0, col)
					Sfx.play("spit", -4.0))
			return 1.8
		"spiral":
			_anim(z, "cast", 0.6)
			g.fx.runes_burst(z.pos, 3.0, col)
			var a0 := randf() * TAU
			var sgn := 1.0 if randf() < 0.5 else -1.0
			for i in range(26):
				_later(z, 0.5 + 0.09 * i, func():
					for k in range(2):
						g._enemy_shot(z.pos, Vector2.RIGHT.rotated(a0 + sgn * i * 0.33 + PI * k), z.dmg * 0.4, "boss", 5.0, col))
			Sfx.play("spit")
			return 3.0
		"summon":
			_anim(z, "summon")
			var kind: String = Data.BOSSES[z.def].minion
			g.fx.runes_burst(z.pos, 4.0, col)
			Sfx.play("roar", -6.0)
			_later(z, 0.7, func():
				for i in range(5):
					if g.enemies.size() >= Data.MAX_ALIVE + 14:
						break
					var q: Vector2 = z.pos + Vector2.RIGHT.rotated(TAU * i / 5.0) * 3.0
					var nz: Dictionary = g._spawn(kind, q)
					nz.wave = -1
					g.fx.pillar(q, 0.5, col, 4.0, 0.4)
					g.fx.burst(_v3(q, 0.3), col, 10, 3.0, 0.8, 0.6, 0.0, "fx_glow", true))
			return 1.3
		"rain":
			_anim(z, "cast")
			for i in range(10):
				_later(z, 0.22 * i + 0.01, func():
					var q: Vector2 = g.pos + (Vector2.ZERO if i % 3 == 0 else Vector2.RIGHT.rotated(randf() * TAU) * randf_range(2.0, 6.0))
					_blast(z, q, 2.2, 0.85, 0.9, col.lightened(0.55), col)
					_later(z, 0.55, func():
						var rock: Node3D = g.fx.meteor_rock(0.6)
						g.add_child(rock)
						rock.position = _v3(q, 11.0)
						var st := {"t": 0.0}
						movers.append({"z": z, "fn": func(delta):
							st.t += delta
							rock.position.y = lerpf(11.0, 0.4, minf(1.0, st.t / 0.3))
							if st.t < 0.3:
								return true
							rock.queue_free()
							return false})))
			return 2.4
		"erupt":
			# el suelo revienta en anillos que se alejan; entre explosion y explosion queda hueco
			_anim(z, "attack", 0.6)
			g.fx.runes_burst(z.pos, 4.0, col)
			var p: Vector2 = z.pos
			var off := randf() * TAU
			for w in range(3):
				_later(z, 0.55 * w + 0.01, func():
					var n := 6 + 3 * w
					for i in range(n):
						var q := p + Vector2.RIGHT.rotated(off * (w + 1) + TAU * i / n) * (3.2 + 3.1 * w)
						_blast(z, q, 1.7, 0.95, 1.0, Color(1.0, 0.95, 0.6), Color(1.0, 0.35, 0.05))
						_later(z, 0.95, func(): g.fx.pillar(q, 0.7, Color(1.0, 0.45, 0.08), 6.0, 0.45)))
			for w in range(3):
				_later(z, 0.95 + 0.55 * w, func(): Sfx.play("boom", -5.0))
			return 2.6
		"cross":
			_anim(z, "attack", 0.6)
			var p: Vector2 = z.pos
			var off := d.angle()
			for w in range(2):
				_later(z, 1.0 * w + 0.01, func():
					var dirs: Array = []
					for i in range(4):
						dirs.append(Vector2.RIGHT.rotated(off + PI / 4.0 * w + PI / 2.0 * i))
					for dd in dirs:
						g.fx.line_warn(p, dd, 15.0, 0.85, 2.2)
					_later(z, 0.85, func():
						_anim(z, "attack", 1.2)
						for dd in dirs:
							g.fx.crack_line(p + dd, dd, 14.0, 1.0)
							for s in range(1, 8):
								g.fx.pillar(p + dd * (2.0 * s), 0.45, col, 3.5, 0.35)
							if _line_hit(p, dd, 15.0, 1.1):
								g._hurt(z.dmg * 1.1)
						g.shake = maxf(g.shake, 0.9)
						Sfx.play("boom", -5.0)))
			return 2.4
		"pools":
			_anim(z, "cast")
			var web: bool = Data.BOSSES[z.def].get("web", false)
			for i in range(5):
				var q: Vector2 = g.pos if i == 0 else g.pos + Vector2.RIGHT.rotated(TAU * i / 4.0 + randf()) * randf_range(3.0, 5.5)
				g.fx.telegraph(q, 2.4, 0.9, RED)
				_later(z, 0.9, func(): _zone(z, q, 2.4, 5.0, col, web))
			return 1.4
		"hook":
			_anim(z, "attack", 0.6)
			var p: Vector2 = z.pos
			g.fx.line_warn(p, d, 13.0, 0.7, 1.8)
			_later(z, 0.7, func():
				g.fx.beam(_v3(p, 1.4), _v3(p + d * 13.0, 1.4), 0.25, Color(0.85, 0.85, 0.9), 0.3)
				Sfx.play("whoosh")
				if _line_hit(p, d, 13.0, 0.9):
					g._hurt(z.dmg * 0.6)
					var goal: Vector2 = z.pos + d * (z.r + 1.6)
					var st := {"t": 0.0, "from": g.pos}
					movers.append({"z": z, "fn": func(delta):
						st.t += delta
						g.pos = st.from.lerp(goal, minf(1.0, st.t / 0.25))
						return st.t < 0.25 and g.state == "play"})
					_later(z, 0.3, func(): _cleave(z, d)))
			return 2.1
		"cleave":
			_cleave(z, d)
			return 1.3
		"teleport":
			var behind: Vector2 = g.pos - d.rotated(randf_range(-0.6, 0.6)) * -3.2
			g.fx.burst(_v3(z.pos, 1.5), col, 24, 5.0, 1.0, 0.6, 1.0, "fx_glow", true)
			z.c.root.visible = false
			g.fx.telegraph(behind, 3.8, 1.0, RED)
			_later(z, 0.45, func():
				z.pos = behind
				z.c.root.visible = true
				_face(z, _to_player(z))
				_anim(z, "attack", 0.9)
				g.fx.pillar(behind, 1.0, col, 8.0, 0.5))
			_later(z, 1.0, func():
				g.fx.slash(_v3(z.pos), _to_player(z).angle(), 3.8, PI, col, 0.3, true, false)
				g.fx.ring(behind, 3.8, col, 0.35, 0.12, 0.3)
				if behind.distance_to(g.pos) < 4.1:
					g._hurt(z.dmg * 1.3))
			return 1.5
		"sweep":
			_anim(z, "cast", 0.5)
			var p: Vector2 = z.pos
			var sgn := 1.0 if randf() < 0.5 else -1.0
			var a0 := d.angle() - sgn * 1.2
			g.fx.line_warn(p, Vector2.RIGHT.rotated(a0), 12.0, 0.9, 1.4)
			var beam := _beam_node(col)
			var st := {"t": 0.0}
			movers.append({"z": z, "fn": func(delta):
				st.t += delta
				if z.dead or st.t > 3.1:
					beam.queue_free()
					return false
				beam.visible = st.t > 0.9
				var a: float = a0 + sgn * maxf(0.0, st.t - 0.9) * 1.7
				var dd := Vector2.RIGHT.rotated(a)
				_face(z, dd)
				beam.position = _v3(p + dd * 6.6, 1.1)
				beam.rotation.y = -a
				if beam.visible and g.state == "play" and _line_hit(p, dd, 12.6, 0.45):
					g._hurt(z.dmg * 0.9)
				return true})
			_later(z, 0.9, func(): Sfx.play("bolt"))
			return 3.2
	return 1.0


func _cleave(z: Dictionary, d: Vector2) -> void:
	_anim(z, "attack", 0.75)
	_face(z, d)
	var p: Vector2 = z.pos
	var r := 6.0
	for i in range(3):
		var a := d.rotated((i - 1) * 0.6)
		g.fx.telegraph(p + a * 3.6, 2.2, 0.75, RED)
	_later(z, 0.75, func():
		g.fx.slash(_v3(p), d.angle(), r, 1.15, Color(1.0, 0.35, 0.2), 0.28, false, randf() < 0.5)
		g.fx.debris(_v3(p + d * 3.0, 0.3), Color(0.42, 0.34, 0.26), 12, 10.0)
		g.shake = maxf(g.shake, 0.9)
		Sfx.play("boom", -4.0)
		var rel: Vector2 = g.pos - p
		if rel.length() < r and absf(d.angle_to(rel)) < 1.15:
			g._hurt(z.dmg * 1.4))


## Charco en el suelo: daña mientras estes dentro; la telaraña ademas frena.
func _zone(z: Dictionary, p: Vector2, r: float, life: float, col: Color, web: bool) -> void:
	var disc: MeshInstance3D = g.fx.flat("fx_glow", _v3(p, 0.09), r * 2.6, Color(col, 0.85), false)
	var rim: MeshInstance3D = g.fx.runes(col)
	rim.position = _v3(p, 0.1)
	rim.scale = Vector3.ONE * r * 2.0
	var em: CPUParticles3D = g.fx.emitter(col, 18, 0.9, 0.7, 1.4)
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	em.emission_ring_axis = Vector3.UP
	em.emission_ring_radius = r * 0.85
	em.emission_ring_inner_radius = 0.0
	em.emission_ring_height = 0.05
	em.position = _v3(p, 0.2)
	g.add_child(em)
	var st := {"t": 0.0}
	movers.append({"z": z, "fn": func(delta):
		st.t += delta
		if st.t < life and not z.dead:
			if g.state == "play" and p.distance_to(g.pos) < r:
				if web:
					g.player_slow = 0.4
				g._hurt(z.dmg * 0.4)
			return true
		disc.queue_free()
		rim.queue_free()
		em.queue_free()
		return false})


func _beam_node(col: Color) -> Node3D:
	var root := Node3D.new()
	for k in range(2):
		var bm := BoxMesh.new()
		bm.size = Vector3(12.0, 0.25 if k == 0 else 0.7, 0.25 if k == 0 else 0.8)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1, 1, 1, 0.95) if k == 0 else Color(col, 0.55)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.visible = false
	g.add_child(root)
	return root
