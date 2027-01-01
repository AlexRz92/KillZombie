extends RefCounted
## Cerebro de los jefes. Cada jefe tiene su repertorio; nunca repite los dos ultimos
## ataques, y a media vida se enfurece y suma ataques nuevos.
## Todo ataque se avisa en el suelo antes de golpear.

const Data = preload("res://scripts/data.gd")
const Muzzle = preload("res://scripts/muzzle.gd")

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
		if m in ["charge", "triple_charge", "hook", "bulwark"] and dist < 3.0:
			continue
		if m in ["slam", "cleave", "combo", "drain"] and dist > 8.0:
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
	var n: String = b[kind] if b.has(kind) else (kind if kind == "Death_A" else b.attack)
	if z.c.anim.has_animation(n):
		z.c.anim.play(n, 0.12, speed)
		if kind != "walk":
			z.c.anim.seek(0.0)


## El golpe cae justo a los `hit` segundos si el jefe lo permite; si no, usa la velocidad de siempre.
func _strike(z: Dictionary, kind: String, hit: float, speed: float) -> void:
	var b: Dictionary = Data.BOSSES[z.def]
	if z.c.anim.has_method("timed"):
		z.c.anim.timed(b.get(kind, b.attack), hit)
	else:
		_anim(z, "attack", speed)


## Boca, punta del baston o mano del jefe en este instante.
func _mz(z: Dictionary, i := 0) -> Vector3:
	return Muzzle.point(z.c, i)


func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Direccion al heroe desde la boca; si esta debajo del jefe, desde el cuerpo.
func _aim_from(z: Dictionary, m: Vector3) -> Vector2:
	var d: Vector2 = g.pos - _xz(m)
	return d.normalized() if d.length() > 1.2 and d.dot(_to_player(z)) > 0.0 else _to_player(z)


## Gesto de escupir o lanzar que llega al golpe justo a los t segundos.
func _spit(z: Dictionary, t: float) -> void:
	_later(z, maxf(0.01, t - 0.24), func():
		if z.c.anim.has_method("timed"):
			_strike(z, "cast", 0.24, 1.5)
		else:
			_anim(z, "cast", 1.5))


## Energia que se junta en la boca o el baston mientras se prepara. La sigue hasta que sale.
func _charge(z: Dictionary, dur: float, col: Color, size := 0.5, i := 0, hold := 0.0) -> void:
	var orb: Node3D = g.fx.fireball(size, col.lightened(0.6), col, 1.3)
	g.add_child(orb)
	orb.position = _mz(z, i)
	orb.scale = Vector3.ONE * 0.05
	var st := {"t": 0.0, "p": 0.0}
	movers.append({"z": z, "fn": func(delta):
		st.t += delta
		st.p -= delta
		if z.dead or z.has("ash") or st.t > dur + hold:
			orb.queue_free()
			return false
		orb.position = _mz(z, i)
		orb.scale = Vector3.ONE * (ease(minf(1.0, st.t / dur), 1.6) + 0.08 * sin(st.t * 40.0) + 0.05)
		if st.p <= 0.0 and st.t < dur:
			# chispas que acuden a la boca
			st.p = 0.07
			g.fx.burst(orb.position, col.lightened(0.3), 3, 1.6, 0.3, 0.3, 0.0, "fx_glow", true)
		return true})


## Lanza algo en arco desde a hasta b.
func _lob(z: Dictionary, a: Vector3, b: Vector3, h: float, dur: float, col: Color, size := 0.35) -> void:
	var orb: Node3D = g._enemy_orb(col, size)
	g.add_child(orb)
	orb.position = a
	var st := {"t": 0.0}
	movers.append({"z": z, "fn": func(delta):
		st.t += delta
		var k: float = minf(1.0, st.t / dur)
		orb.position = a.lerp(b, k) + Vector3(0, sin(k * PI) * h, 0)
		if k < 1.0:
			return true
		orb.queue_free()
		return false})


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
			_strike(z, "attack", 0.95, 0.8)
			g.fx.telegraph(z.pos, 5.5, 0.95, RED)
			_later(z, 0.95, func(): g._shockwave(z.pos, 5.5, z.dmg * 1.3))
			return 1.35
		"double_slam":
			_strike(z, "attack", 0.9, 0.8)
			var p: Vector2 = z.pos
			g.fx.telegraph(p, 4.2, 0.9, RED)
			_later(z, 0.9, func():
				g._shockwave(p, 4.2, z.dmg)
				_strike(z, "attack", 0.8, 1.1)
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
					if Data.BOSSES[z.def].has("windup"):
						_anim(z, "windup", 1.25)
					else:
						_strike(z, "swipe", 1.1, 0.6)
					g.fx.line_warn(z.pos, dd, 12.0, 0.75)
					_later(z, 0.75, func():
						_anim(z, "run", 1.7)
						Sfx.play("roar", -8.0)
						z.drive = 0.6))
			return 1.35 * n + 0.2
		"leap":
			var from: Vector2 = z.pos
			var to: Vector2 = g.pos
			_strike(z, "leap", 1.05, 0.7)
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
			_strike(z, "cast", 0.55, 1.0)
			g.fx.runes_burst(z.pos, 3.0, col)
			_charge(z, 0.55, col, 0.7, 0, 0.95)
			for w in range(3):
				_later(z, 0.55 + 0.45 * w, func():
					var m := _mz(z)
					g.fx.spark(m, 2.6, col.lightened(0.4), 0.15, 3.0)
					for i in range(14):
						var v := Vector2.RIGHT.rotated(TAU * i / 14.0 + w * 0.22)
						g._enemy_shot(z.pos, v, z.dmg * 0.45, "boss", 5.5, col, m + Vector3(v.x, 0, v.y) * 0.5)
					Sfx.play("spit", -4.0))
			return 1.9
		"fan":
			g.fx.line_warn(z.pos, d, 11.0, 0.55, 4.0)
			_charge(z, 0.5, col, 0.55)
			for w in range(3):
				_spit(z, 0.55 + 0.4 * w)
				_later(z, 0.55 + 0.4 * w, func():
					var m := _mz(z)
					var base := _aim_from(z, m).angle()
					g.fx.spark(m, 2.0, col.lightened(0.4), 0.12, 3.0)
					_face(z, _to_player(z))
					for i in range(7):
						g._enemy_shot(z.pos, Vector2.RIGHT.rotated(base + (i - 3) * 0.17 + (0.08 if w == 1 else 0.0)), z.dmg * 0.45, "boss", 8.0, col, m)
					Sfx.play("spit", -4.0))
			return 1.8
		"spiral":
			_strike(z, "cast", 0.5, 0.6)
			g.fx.runes_burst(z.pos, 3.0, col)
			_charge(z, 0.5, col, 0.7, 0, 2.35)
			var a0 := randf() * TAU
			var sgn := 1.0 if randf() < 0.5 else -1.0
			for i in range(26):
				_later(z, 0.5 + 0.09 * i, func():
					var m := _mz(z)
					for k in range(2):
						var v := Vector2.RIGHT.rotated(a0 + sgn * i * 0.33 + PI * k)
						g._enemy_shot(z.pos, v, z.dmg * 0.4, "boss", 5.0, col, m + Vector3(v.x, 0, v.y) * 0.45))
			Sfx.play("spit")
			return 3.0
		"summon":
			_anim(z, "summon")
			g.fx.runes_burst(z.pos, 4.0, col)
			Sfx.play("roar", -6.0)
			_later(z, 0.7, func(): _call_minions(z, 5))
			return 1.3
		"rain":
			# primero los lanza al cielo; luego caen
			_strike(z, "cast", 0.3, 1.1)
			for k in range(3):
				_later(z, 0.12 + 0.13 * k, func(): _lob(z, _mz(z), _mz(z) + Vector3(randf_range(-2, 2), 15, randf_range(-2, 1)), 0.0, 0.45, col, 0.5))
			for i in range(10):
				_later(z, 0.22 * i + 0.01, func():
					var q: Vector2 = g.pos + (Vector2.ZERO if i % 3 == 0 else Vector2.RIGHT.rotated(randf() * TAU) * randf_range(2.0, 6.0))
					_blast(z, q, 2.2, 0.85, 0.9, col.lightened(0.55), col)
					var boss_def: Dictionary = Data.BOSSES[z.def]
					if boss_def.has("ice"):
						_later(z, 0.85, func(): _ice(z, q, 1.5))
					_later(z, 0.55, func():
						var rock: Node3D = _hailstone() if boss_def.has("ice") else (_rocket() if boss_def.has("rocket") else g.fx.meteor_rock(0.6))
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
			_strike(z, "attack", 0.95, 0.6)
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
			_strike(z, "attack", 0.85, 0.6)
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
						if w == 0:
							_strike(z, "attack", 0.98, 1.2)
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
			_spit(z, 0.3)
			var web: bool = Data.BOSSES[z.def].get("web", false)
			for i in range(5):
				var q: Vector2 = g.pos if i == 0 else g.pos + Vector2.RIGHT.rotated(TAU * i / 4.0 + randf()) * randf_range(3.0, 5.5)
				g.fx.telegraph(q, 2.4, 0.9, RED)
				_later(z, 0.3, func(): _lob(z, _mz(z), _v3(q, 0.2), 2.6, 0.6, col, 0.45))
				_later(z, 0.9, func(): _zone(z, q, 2.4, 5.0, col, web))
			return 1.4
		"hook":
			_strike(z, "swipe", 0.7, 0.6)
			var p: Vector2 = z.pos
			g.fx.line_warn(p, d, 13.0, 0.7, 1.8)
			_later(z, 0.7, func():
				g.fx.beam(_mz(z), _v3(p + d * 13.0, 1.0), 0.25, Color(0.85, 0.85, 0.9), 0.3)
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
				_strike(z, "attack", 0.55, 0.9)
				g.fx.pillar(behind, 1.0, col, 8.0, 0.5))
			_later(z, 1.0, func():
				g.fx.slash(_v3(z.pos), _to_player(z).angle(), 3.8, PI, col, 0.3, true, false)
				g.fx.ring(behind, 3.8, col, 0.35, 0.12, 0.3)
				if behind.distance_to(g.pos) < 4.1:
					g._hurt(z.dmg * 1.3))
			return 1.5
		"sweep":
			if z.c.anim.has_method("timed"):
				_strike(z, "cast", 0.85, 0.5)
			else:
				_anim(z, "cast", 0.5)
			_charge(z, 0.88, col, 0.55, 0, 2.2)
			z["turn"] = 22.0
			var p: Vector2 = z.pos
			var sgn := 1.0 if randf() < 0.5 else -1.0
			var a0 := d.angle() - sgn * 1.2
			g.fx.line_warn(p, Vector2.RIGHT.rotated(a0), 12.0, 0.9, 1.4)
			var beam := _beam_node(col)
			var st := {"t": 0.0}
			movers.append({"z": z, "fn": func(delta):
				st.t += delta
				if z.dead or st.t > 3.1:
					z.erase("turn")
					beam.queue_free()
					return false
				beam.visible = st.t > 0.9
				var a: float = a0 + sgn * maxf(0.0, st.t - 0.9) * 1.7
				var dd := Vector2.RIGHT.rotated(a)
				_face(z, dd)
				# de la boca (o el baston) al suelo
				var m := _mz(z)
				var e := _v3(p + dd * 12.6, 0.5)
				beam.position = (m + e) * 0.5
				beam.quaternion = Quaternion(Vector3.RIGHT, (e - m).normalized())
				beam.scale = Vector3(m.distance_to(e) / 12.0, 1, 1)
				if beam.visible and g.state == "play" and _line_hit(p, dd, 12.6, 0.45):
					g._hurt(z.dmg * 0.9)
				return true})
			_later(z, 0.9, func(): Sfx.play("bolt"))
			return 3.2
		"glacier":
			# pisotea y del suelo brotan hileras de hielo que frenan
			_strike(z, "attack", 0.9, 0.9)
			var p: Vector2 = z.pos
			var off := d.angle()
			g.fx.telegraph(p, 3.4, 0.9, RED)
			_later(z, 0.9, func():
				g._shockwave(p, 3.4, z.dmg)
				for i in range(7):
					var dd := Vector2.RIGHT.rotated(off + TAU * i / 7.0)
					g.fx.line_warn(p + dd * 3.0, dd, 10.5, 0.7, 1.9)
					for s in range(6):
						_later(z, 0.62 + 0.11 * s, func(): _ice(z, p + dd * (4.0 + 1.75 * s), 1.15 + 0.12 * s)))
			return 2.6
		"combo":
			# tres golpes seguidos del arma, avanzando con cada uno; cada jefe tiene los suyos
			var hits: Array = Data.BOSSES[z.def].combo
			for i in range(hits.size()):
				_later(z, 0.86 * i + 0.01, func(): _combo_hit(z, hits[i], i))
			return 0.86 * hits.size() + 0.45
		"bulwark":
			# se cubre con el escudo (los golpes casi no le hacen nada) y responde con un embate
			_anim(z, "windup")
			z["guard"] = true
			z["turn"] = 9.0
			var st := {"t": 0.0, "p": 0.0}
			g.fx.ring(z.pos, 3.0, Color(0.75, 0.88, 1.0), 0.5, 0.1, 0.25)
			movers.append({"z": z, "fn": func(delta):
				st.t += delta
				st.p -= delta
				if z.dead or st.t > 1.5:
					z.erase("guard")
					return false
				_face(z, _to_player(z))
				if st.p <= 0.0:
					st.p = 0.3
					g.fx.spark(Muzzle.bone(z.c, "handslot.l", Vector3(0, 0, 0.4)), 1.6, Color(0.8, 0.92, 1.0), 0.2, 3.0)
				return true})
			_later(z, 1.5, func():
				z.erase("turn")
				var from: Vector2 = z.pos
				var dd := _to_player(z)
				var far := minf(9.0, from.distance_to(g.pos) + 1.5)
				_face(z, dd)
				g.fx.line_warn(from, dd, far + 1.5, 0.55, 3.4)
				z.c.anim.timed("Melee_Block_Attack", 0.72)
				var s2 := {"t": 0.0, "hit": false}
				movers.append({"z": z, "fn": func(delta):
					s2.t += delta
					if z.dead:
						return false
					var k := clampf((s2.t - 0.5) / 0.26, 0.0, 1.0)
					z.pos = from + dd * far * k * k
					if k > 0.0 and randf() < delta * 40.0:
						g.fx.burst(_v3(z.pos, 0.3), Color(0.7, 0.6, 0.45, 0.7), 3, 2.0, 1.0, 0.5)
					if k > 0.0 and not s2.hit and z.pos.distance_to(g.pos) < z.r + 1.5:
						s2.hit = true
						g._hurt(z.dmg * 1.3)
						g.fx.spark(_v3(g.pos, 1.3), 3.0, Color(1.0, 0.85, 0.6), 0.2, 4.0)
						g.shake = maxf(g.shake, 1.4)
						Sfx.play("boom", -3.0)
					return k < 1.0}))
			return 2.75
		"storm":
			# levanta el tridente, el rayo cae en las puntas y de ahi salta al suelo
			z.c.anim.timed("Melee_Dualwield_Slash", 2.9)
			_charge(z, 0.6, Color(0.45, 0.85, 1.0), 0.6, 0, 1.6)
			_later(z, 0.35, func():
				g.fx.bolt(_mz(z) + Vector3(0, 11, 0), _mz(z))
				g.fx.flash_light(_mz(z), Color(0.5, 0.85, 1.0), 6.0, 9.0, 0.25)
				Sfx.play("bolt"))
			for i in range(7):
				_later(z, 0.45 + 0.27 * i, func():
					var q: Vector2 = g.pos + (Vector2.ZERO if i % 2 == 0 else Vector2.RIGHT.rotated(randf() * TAU) * randf_range(2.0, 4.0))
					g.fx.telegraph(q, 2.0, 0.72, RED)
					_later(z, 0.72, func():
						var m := _mz(z)
						var top := (m + _v3(q)) * 0.5 + Vector3(0, 5.5, 0)
						g.fx.bolt(m, top)
						g.fx.bolt(top, _v3(q, 0.1))
						g.fx.ring(q, 2.0, Color(0.5, 0.9, 1.0), 0.3, 0.12, 0.4)
						g.fx.spark(_v3(q, 0.4), 2.6, Color(0.6, 0.92, 1.0), 0.16, 4.0)
						g.fx.scorch(q, 1.2)
						Sfx.play("bolt", -4.0)
						if q.distance_to(g.pos) < 2.25:
							g._hurt(z.dmg * 0.9)))
			return 3.2
		"axethrow":
			# lanza el hacha girando: va, se queda un instante y vuelve a la mano
			_strike(z, "swipe", 0.72, 0.8)
			z["turn"] = 9.0
			var from: Vector2 = z.pos
			var far := clampf(from.distance_to(g.pos) + 3.5, 8.0, 13.0)
			g.fx.line_warn(from, d, far + 1.0, 0.72, 3.2)
			_later(z, 0.72, func():
				var held: Node3D = z.c.weapons[0]
				var m := Muzzle.bone(z.c, "handslot.r")
				var axe: Node3D = Models.prop(Data.MODELS[z.m].weapon_r, true)
				var hub := Node3D.new()
				g.add_child(hub)
				hub.add_child(axe)
				# tumbada y girando sobre el centro de la hoja
				axe.rotation.x = PI / 2.0
				axe.scale = Vector3.ONE * 1.7
				axe.position = Vector3(0, 0, -0.9)
				hub.position = m
				held.visible = false
				g.fx.trail(axe, Vector3(0, 1.0, 0), 12, 0.5, Color(1.0, 1.0, 0.9), Color(0.6, 0.95, 0.3), 1.6)
				Sfx.play("whoosh")
				var st := {"t": 0.0, "cd": 0.0}
				var start := _xz(m)
				movers.append({"z": z, "fn": func(delta):
					st.t += delta
					st.cd -= delta
					if z.dead or st.t > 1.55:
						held.visible = true
						hub.queue_free()
						return false
					var at: Vector2
					if st.t < 0.6:
						at = start.lerp(from + d * far, 1.0 - pow(1.0 - st.t / 0.6, 2.0))
					elif st.t < 0.85:
						at = from + d * far
					else:
						at = (from + d * far).lerp(_xz(Muzzle.bone(z.c, "handslot.r")), pow((st.t - 0.85) / 0.7, 1.6))
					hub.position = _v3(at, lerpf(hub.position.y, 1.3, 1.0 - exp(-7.0 * delta)))
					hub.rotation.y -= delta * 21.0
					if st.cd <= 0.0 and at.distance_to(g.pos) < 1.9:
						st.cd = 0.5
						g._hurt(z.dmg * 1.05)
					return true}))
			_later(z, 2.2, func():
				z.erase("turn")
				_anim(z, "walk")
				g.fx.spark(Muzzle.bone(z.c, "handslot.r"), 1.6, Color(1.0, 1.0, 0.8), 0.15, 3.0)
				g.shake = maxf(g.shake, 0.4)
				Sfx.play("hit"))
			return 2.55
		"warcry":
			# ruge con todo el cuerpo: la onda empuja, llegan refuerzos y corre mas rapido un rato
			_anim(z, "summon", 1.15)
			g.fx.telegraph(z.pos, 5.0, 0.8, RED)
			_later(z, 0.8, func():
				Sfx.play("roar", 2.0)
				Sfx.buzz(160)
				g.shake = maxf(g.shake, 1.4)
				var m := Muzzle.face(z.c)
				for w in range(3):
					_later(z, 0.01 + 0.16 * w, func():
						for k in range(8):
							_sonic(m, Vector2.RIGHT.rotated(TAU * k / 8.0), 4.4, col))
				g.fx.ring(z.pos, 5.0, col, 0.5, 0.12, 0.35)
				if z.pos.distance_to(g.pos) < 5.3:
					g.player_slow = maxf(g.player_slow, 1.0)
					g._hurt(z.dmg)
				if not z.has("haste"):
					z["haste"] = true
					z.speed *= 1.3
					_later(z, 6.0, func():
						z.erase("haste")
						z.speed /= 1.3)
				_call_minions(z, 3))
			return 1.9
		"bats":
			# la capa se abre en una bandada que te persigue; girar en redondo la despista
			_strike(z, "cast", 0.55, 1.0)
			_charge(z, 0.5, col, 0.5)
			g.fx.runes_burst(z.pos, 3.0, col)
			for i in range(9):
				_later(z, 0.55 + 0.09 * i, func(): _bat(z, _to_player(z).angle() + (i - 4) * 0.42))
			_later(z, 0.55, func(): Sfx.play("whoosh"))
			return 1.9
		"drain":
			# lazo de sangre: si no sales del circulo te roba vida
			_strike(z, "cast", 0.9, 0.7)
			_charge(z, 0.9, col, 0.55, 0, 2.2)
			z["turn"] = 12.0
			g.fx.telegraph(z.pos, 6.0, 0.9, Color(1.0, 0.1, 0.25, 0.95))
			var st := {"t": 0.0, "tick": 0.0, "flow": 0.0}
			var p: Vector2 = z.pos
			movers.append({"z": z, "fn": func(delta):
				st.t += delta
				if z.dead or st.t > 3.0:
					z.erase("turn")
					return false
				if st.t < 0.9:
					return true
				st.tick -= delta
				st.flow -= delta
				_face(z, _to_player(z))
				var near: bool = g.state == "play" and p.distance_to(g.pos) < 6.2
				if st.flow <= 0.0:
					st.flow = 0.07
					if near:
						_lob(z, _v3(g.pos, 1.3) + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), 0), _mz(z), 0.9, 0.38, col, 0.17)
					var a := randf() * TAU
					g.fx.burst(_v3(p + Vector2.RIGHT.rotated(a) * 6.0, 0.2), col, 2, 0.8, 0.35, 0.5, 1.5, "fx_glow", true)
				if st.tick <= 0.0:
					st.tick = 0.42
					g.fx.ring(p, 6.0, col, 0.4, 0.05, 0.08)
					if near:
						g._hurt(z.dmg * 0.42)
						z.hp = minf(z.maxhp, z.hp + z.maxhp * 0.006)
						g.fx.burst(_mz(z), Color(1.0, 0.3, 0.4), 5, 1.5, 0.4, 0.4, 1.0, "fx_glow", true)
				return true})
			return 3.1
		"steam":
			# abre las valvulas: cuatro chorros de vapor hirviendo que giran con el
			_anim(z, "summon", 0.9)
			var p: Vector2 = z.pos
			var sgn := 1.0 if randf() < 0.5 else -1.0
			var a0 := d.angle() + PI / 4.0
			for k in range(4):
				g.fx.line_warn(p, Vector2.RIGHT.rotated(a0 + k * PI / 2.0), 10.5, 0.85, 2.0)
			_later(z, 0.85, func(): Sfx.play("fire", 1.0))
			var jets: Array = []
			var st := {"t": 0.0}
			movers.append({"z": z, "fn": func(delta):
				st.t += delta
				if z.dead or st.t > 3.3:
					for j in jets:
						g.fx.flame_stop(j)
					return false
				if st.t < 0.85:
					return true
				if jets.is_empty():
					for k in range(4):
						var j: Node3D = g.fx.steam_jet(10.0)
						g.add_child(j)
						jets.append(j)
				var a: float = a0 + sgn * 0.62 * maxf(0.0, st.t - 1.05)
				for k in range(4):
					var dd := Vector2.RIGHT.rotated(a + k * PI / 2.0)
					jets[k].position = _v3(p + dd * 1.0, 1.5)
					jets[k].basis = Basis.looking_at(_v3(dd, -0.1), Vector3.UP, true)
					if g.state == "play" and st.t > 1.0 and _line_hit(p, dd, 10.0, 0.6):
						g._hurt(z.dmg * 0.8)
				g.shake = maxf(g.shake, 0.2)
				return true})
			return 3.4
	return 1.0


func _cleave(z: Dictionary, d: Vector2) -> void:
	_strike(z, "swipe", 0.75, 0.75)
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


## Puntas de hielo que brotan de golpe; frenan a quien tocan.
func _ice(z: Dictionary, p: Vector2, r: float) -> void:
	var root := Node3D.new()
	root.position = _v3(p)
	for i in range(5):
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = r * (0.34 if i == 0 else 0.22)
		cm.height = r * (2.3 if i == 0 else randf_range(1.0, 1.6))
		cm.radial_segments = 5
		cm.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = _ice_mat()
		var a := TAU * i / 4.0 + randf() * 0.6
		var k := 0.0 if i == 0 else r * 0.55
		mi.position = Vector3(cos(a) * k, cm.height * 0.42, sin(a) * k)
		mi.rotation = Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35) * (0.0 if i == 0 else 1.0)
		root.add_child(mi)
	g.add_child(root)
	root.scale = Vector3(1, 0.05, 1)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7)
	tw.tween_property(root, "scale", Vector3(0.7, 0.01, 0.7), 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)
	g.fx.burst(_v3(p, 0.4), Color(0.75, 0.93, 1.0), 6, 3.0, 0.5, 0.45, 0.5, "fx_glow", true)
	Sfx.play("frost", -16.0)
	if p.distance_to(g.pos) < r + 0.35:
		g.player_slow = maxf(g.player_slow, 1.4)
		g._hurt(z.dmg * 0.9)


static var _ice_m: StandardMaterial3D

static func _ice_mat() -> StandardMaterial3D:
	if _ice_m == null:
		_ice_m = StandardMaterial3D.new()
		_ice_m.albedo_color = Color(0.62, 0.88, 1.0)
		_ice_m.roughness = 0.15
		_ice_m.emission_enabled = true
		_ice_m.emission = Color(0.2, 0.6, 1.0)
		_ice_m.emission_energy_multiplier = 0.45
		_ice_m.rim_enabled = true
		_ice_m.rim = 0.8
	return _ice_m


## Un arco de la onda de un grito: aro vertical que se abre al alejarse de la boca.
func _sonic(m: Vector3, d: Vector2, far: float, col: Color) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.0
	t.rings = 24
	t.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = t
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(col.lightened(0.35), 0.75)
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	var end := _v3(_xz(m) + d * far, lerpf(m.y, 1.1, clampf(far / 9.0, 0.0, 1.0)))
	mi.position = m.lerp(end, 0.6)
	mi.quaternion = Quaternion(Vector3.UP, (end - m).normalized())
	var r := 0.45 + far * 0.34
	mi.scale = Vector3(r * 0.5, 1.0, r * 0.5)
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "position", end, 0.22)
	tw.tween_property(mi, "scale", Vector3(r, 1.0, r), 0.28).set_ease(Tween.EASE_OUT)
	tw.tween_property(mt, "albedo_color:a", 0.0, 0.3)
	tw.chain().tween_callback(mi.queue_free)


func _call_minions(z: Dictionary, n: int) -> void:
	var b: Dictionary = Data.BOSSES[z.def]
	for i in range(n):
		if g.enemies.size() >= Data.MAX_ALIVE + 14:
			return
		var q: Vector2 = z.pos + Vector2.RIGHT.rotated(TAU * i / n) * 3.0
		var nz: Dictionary = g._spawn(b.minion, q)
		nz.wave = -1
		g.fx.pillar(q, 0.5, b.color, 4.0, 0.4)
		g.fx.burst(_v3(q, 0.3), b.color, 10, 3.0, 0.8, 0.6, 0.0, "fx_glow", true)


## Un golpe del combo. how = [animacion, "arc" (corte), "stab" (estocada en linea) o "slam" (al suelo)].
func _combo_hit(z: Dictionary, how: Array, i: int) -> void:
	var from: Vector2 = z.pos
	var dd := _to_player(z)
	var col: Color = Data.BOSSES[z.def].color
	var gap := from.distance_to(g.pos)
	var step := clampf(gap - z.r - 1.2, 0.4, 3.0)
	_face(z, dd)
	z.c.anim.timed(how[0], 0.62)
	match how[1]:
		"stab": g.fx.line_warn(from, dd, step + 6.2, 0.62, 2.2)
		"slam": g.fx.telegraph(from + dd * (step + 2.2), 3.0, 0.62, RED)
		_:
			for k in range(-1, 2):
				g.fx.telegraph(from + dd * step + dd.rotated(k * 0.62) * 3.0, 1.9, 0.62, RED)
	var st := {"t": 0.0}
	movers.append({"z": z, "fn": func(delta):
		st.t += delta
		if z.dead:
			return false
		z.pos = from + dd * step * smoothstep(0.34, 0.6, st.t)
		return st.t < 0.6})
	_later(z, 0.62, func():
		var p: Vector2 = from + dd * step
		var hit := false
		match how[1]:
			"stab":
				hit = _line_hit(p, dd, 6.0, 0.85)
				g.fx.beam(_v3(p + dd * 1.5, 1.5), _v3(p + dd * 6.0, 1.3), 0.35, col, 0.18)
				g.fx.spark(_v3(p + dd * 5.6, 1.4), 2.0, col.lightened(0.4), 0.14, 3.0)
				Sfx.play("whoosh")
			"slam":
				hit = (p + dd * 2.2).distance_to(g.pos) < 3.2
				g.fx.ring(p + dd * 2.2, 3.0, col, 0.4, 0.12, 0.35)
				g.fx.debris(_v3(p + dd * 2.2, 0.3), Color(0.42, 0.34, 0.26), 12, 9.0)
				g.fx.scorch(p + dd * 2.2, 1.8)
				if Data.BOSSES[z.def].has("ice"):
					_ice(z, p + dd * 2.2, 1.5)
				Sfx.play("boom", -3.0)
			_:
				var rel: Vector2 = g.pos - p
				hit = rel.length() < 5.0 and (rel.length() < 1.2 or absf(dd.angle_to(rel)) < 1.1)
				g.fx.slash(_v3(p), dd.angle(), 5.0, 1.1, col.lightened(0.25), 0.22, false, i % 2 == 0)
				Sfx.play("slash")
		g.shake = maxf(g.shake, 0.9 if how[1] == "slam" else 0.5)
		if hit:
			g._hurt(z.dmg * (1.25 if how[1] == "slam" else 0.95)))


## Murcielago de sombra: vuela hacia ti pero gira despacio, asi que se le puede esquivar.
func _bat(z: Dictionary, ang: float) -> void:
	var n := Node3D.new()
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.46
	sm.radial_segments = 8
	sm.rings = 4
	body.mesh = sm
	body.rotation.x = PI / 2.0
	var dark: StandardMaterial3D = g.fx._flat_mat(Color(0.14, 0.03, 0.08))
	body.material_override = dark
	n.add_child(body)
	for s in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.06
		em.height = 0.12
		em.radial_segments = 6
		em.rings = 3
		eye.mesh = em
		eye.material_override = g.fx._flat_mat(Color(1.0, 0.25, 0.2))
		eye.position = Vector3(0.09 * s, 0.08, 0.2)
		n.add_child(eye)
	var wings: Array = []
	for s in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		w.mesh = _wing_mesh(s)
		w.material_override = g.fx._flat_mat(Color(0.5, 0.04, 0.12))
		(w.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		n.add_child(w)
		wings.append(w)
	g.add_child(n)
	n.scale = Vector3.ONE * 1.25
	var m := _mz(z)
	g.fx.trail(n, Vector3.ZERO, 10, 0.3, Color(1.0, 0.3, 0.35), Color(0.5, 0.0, 0.1), 1.6)
	var st := {"t": 0.0, "p": _xz(m), "a": ang, "h": m.y, "ph": randf() * TAU}
	movers.append({"z": z, "fn": func(delta):
		st.t += delta
		var want: float = (g.pos - st.p).angle()
		st.a = rotate_toward(st.a, want, (1.9 if st.t > 0.25 else 0.0) * delta)
		st.p += Vector2.RIGHT.rotated(st.a) * 7.2 * delta
		st.h = lerpf(st.h, 1.25, 1.0 - exp(-3.0 * delta))
		n.position = _v3(st.p, st.h + sin(st.t * 9.0 + st.ph) * 0.18)
		n.rotation.y = PI / 2.0 - st.a
		for i in range(2):
			wings[i].rotation.z = sin(st.t * 24.0 + st.ph) * 0.75 * (1.0 if i == 1 else -1.0)
		var got: bool = g.state == "play" and st.p.distance_to(g.pos) < 0.95
		if got:
			g._hurt(z.dmg * 0.5)
		if got or st.t > 3.6 or z.dead:
			g.fx.burst(n.position, Color(0.8, 0.05, 0.15), 6, 2.5, 0.5, 0.4, 0.5, "fx_glow", true)
			n.queue_free()
			return false
		return true})


static var _wings := {}

static func _wing_mesh(s: float) -> ArrayMesh:
	if _wings.has(s):
		return _wings[s]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# ala con tres dedos
	var root_f := Vector3(0.1 * s, 0.05, 0.14)
	var root_b := Vector3(0.1 * s, 0.02, -0.16)
	var tips := [Vector3(0.75 * s, 0.12, 0.2), Vector3(0.95 * s, 0.05, -0.12), Vector3(0.62 * s, 0.02, -0.1), Vector3(0.58 * s, 0.0, -0.36), Vector3(0.36 * s, 0.0, -0.18)]
	var pts: Array = tips + [root_b]
	for i in range(pts.size() - 1):
		for v in [root_f, pts[i], pts[i + 1]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	_wings[s] = st.commit()
	return _wings[s]


func _hailstone() -> Node3D:
	var root := Node3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.0
	cm.height = 2.2
	cm.radial_segments = 6
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = _ice_mat()
	root.add_child(mi)
	return root


func _rocket() -> Node3D:
	var root := Node3D.new()
	var mi: Node3D = Models.prop("guns/Bullet.gltf", false, Color(1.0, 0.7, 0.55))
	mi.rotation.x = PI / 2.0
	mi.scale = Vector3.ONE * 5.0
	root.add_child(mi)
	var f: Node3D = g.fx.fireball(0.4)
	f.position.y = 1.0
	root.add_child(f)
	return root
