extends RefCounted
## Poderes del Nigromante: almas que persiguen, esqueletos que pelean por el, garras de hueso,
## cosecha de almas y la Parca. Los lanza powers.gd; el boton de Legion, abilities.gd.

const Data = preload("res://scripts/data.gd")
const SOUL := Color(0.3, 1.0, 0.62)
const DEEP := Color(0.03, 0.5, 0.3)
const MINION_LIFE := 16.0

var g                       # la partida
var pw                      # powers.gd
var minions: Array = []     # {c, pos, t, life, cd, act, state}
var graves: Array = []      # donde cayeron los ultimos enemigos: [pos, hora]
var _free: Array = []       # esqueletos que ya se deshicieron, para reutilizarlos
var _bone_mat: StandardMaterial3D
var _soul_mat: StandardMaterial3D
var _rng_side := 1.0


func setup(powers) -> void:
	pw = powers
	g = pw.g
	_bone_mat = StandardMaterial3D.new()
	_bone_mat.albedo_color = Color(0.66, 0.62, 0.49)
	_bone_mat.roughness = 0.8
	_bone_mat.rim_enabled = true
	_bone_mat.rim = 0.15
	_soul_mat = StandardMaterial3D.new()
	_soul_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_soul_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_soul_mat.albedo_color = Color(SOUL, 0.28)
	_soul_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD


func died(p: Vector2) -> void:
	graves.append([p, g.time])
	if graves.size() > 24:
		graves.pop_front()


func _heal(k: float) -> void:
	if g.hp > 0.0:
		g.hp = minf(g.max_hp, g.hp + g.max_hp * k)


# ------------------------------------------------------------------ ATAQUE BASICO

func attack(lv: int) -> bool:
	var first = g._nearest(g.pos, g.style.range)
	if first == null:
		return false
	g._aim(first.pos - g.pos)
	var mult := 1.0 + 0.3 * (int(lv >= 2) + int(lv >= 4))
	var n := 1 + int(lv >= 3) + int(lv >= 5)
	var w = Save.weapon_item()
	if w != null and w.type == "guadana":
		_reap(first, n, mult, lv)
	else:
		_souls(n, mult, lv)
	return true


## Calaveras que salen del baculo en abanico y se curvan hacia su presa.
func _souls(n: int, mult: float, lv: int) -> void:
	var seen := {}
	var tip: Vector3 = g.Muzzle.point(g.hero)
	g.fx.spark(tip, 1.3, SOUL, 0.14, 3.0)
	for i in range(n):
		var z = g._nearest(g.pos, g.style.range + 2.0, seen)
		if z == null:
			z = g._nearest(g.pos, g.style.range)
		seen[z.id] = true
		_rng_side = -_rng_side
		var d: Vector2 = (z.pos - Vector2(tip.x, tip.z)).normalized().rotated(0.55 * _rng_side if n > 1 or randf() < 0.6 else 0.0)
		_soul(tip, d, z, g._dmg(20.0) * float(g.style.mult) * mult, 1 + int(lv >= 4), 1.0)
	Sfx.play("whoosh", -14.0)


func skull(size: float) -> Node3D:
	var n := Node3D.new()
	var s: Node3D = Models.prop("halloween/skull.gltf", false)
	s.scale = Vector3.ONE * size
	Models.set_overlay(Models.meshes(s), _soul_mat)
	n.add_child(s)
	g.fx.add_child(n)
	var gl: MeshInstance3D = g.fx.billboard("fx_glow", Vector3.ZERO, 1.7 * size, Color(SOUL, 0.55))
	gl.reparent(n, false)
	gl.position = Vector3(0, 0.3 * size, 0)
	g.fx.trail(n, Vector3(0, 0.25 * size, 0), 11, 0.42 * size, Color(0.75, 1.0, 0.85), DEEP, 2.2, 0.0)
	return n


func _soul(from: Vector3, dir: Vector2, target, dmg: float, hits: int, size: float) -> void:
	var node := skull(size)
	node.position = from
	var st := {"p": Vector2(from.x, from.z), "y": from.y, "v": dir, "t": 0.0, "z": target, "left": hits, "hit": {}}
	pw.movers.append(func(delta):
		st.t += delta
		if st.z == null or st.z.dead:
			st.z = g._nearest(st.p, 9.0, st.hit)
		if st.z != null:
			var want: Vector2 = (st.z.pos - st.p).normalized()
			st.v = st.v.rotated(clampf(st.v.angle_to(want), -1.0, 1.0) * minf(1.0, delta * (5.0 + st.t * 16.0))).normalized()
		st.p += st.v * (10.0 + 9.0 * minf(1.0, st.t * 2.0)) * delta
		st.y = lerpf(st.y, 1.2, 1.0 - exp(-5.0 * delta))
		node.position = pw._v3(st.p, st.y + sin(st.t * 11.0) * 0.12)
		node.rotation = Vector3(0.1, atan2(st.v.x, st.v.y), sin(st.t * 9.0) * 0.25)
		for z in g.enemies:
			if z.dead or st.hit.has(z.id) or z.pos.distance_to(st.p) > z.r + 0.45:
				continue
			st.hit[z.id] = true
			g.fx.impact(node.position, SOUL)
			g.fx.burst(node.position, SOUL, 6, 3.0, 0.35, 0.4, 2.0, "fx_glow", true)
			g._hit(z, dmg, st.v * 4.0, true)
			if hits < 9:
				g.legend.proc(z)
			st.left -= 1
			st.z = null
			break
		if st.left > 0 and st.t < 1.9:
			return true
		node.queue_free()
		return false)


## Con guadaña: una media luna de almas que atraviesa la fila.
func _reap(first: Dictionary, n: int, mult: float, lv: int) -> void:
	var dir: Vector2 = (first.pos - g.pos).normalized()
	var dmg: float = g._dmg(17.0) * float(g.style.mult) * mult
	g.fx.slash(pw._v3(g.pos), dir.angle(), 3.0, 1.2, SOUL, 0.18, false, randf() < 0.5)
	for i in range(n):
		var d := dir.rotated((i - (n - 1) / 2.0) * 0.42)
		var node: Node3D = g.fx.crescent(2.1, Color(0.16, 0.85, 0.5))
		g.add_child(node)
		node.rotation.y = atan2(d.x, d.y)
		var st := {"p": g.pos + d * 0.8, "t": 0.0, "hit": {}}
		pw.movers.append(func(delta):
			st.t += delta
			st.p += d * 15.0 * delta
			node.position = pw._v3(st.p, 1.0)
			node.scale = Vector3.ONE * (0.75 + st.t * 0.7)
			for z in g.enemies:
				if not z.dead and not st.hit.has(z.id) and z.pos.distance_to(st.p) < z.r + 1.25 * node.scale.x:
					st.hit[z.id] = true
					g.fx.impact(pw._chest(z), SOUL)
					g._hit(z, dmg, d * 6.0, true)
					g.legend.proc(z)
			if st.t < (0.62 if lv < 4 else 0.8):
				return true
			node.queue_free()
			return false)
	Sfx.play("slash", -3.0)


# ------------------------------------------------------------------ RANGO 2: LEVANTAR MUERTOS

func raise_dead() -> bool:
	var want: int = pw.rank
	if minions.filter(func(m): return not m.extra).size() >= want or g._nearest(g.pos, 13.0) == null:
		return false
	summon(false)
	return true


## El muerto sale de donde cayo un enemigo, o de al lado del heroe.
func summon(extra: bool) -> void:
	var p: Vector2 = g.pos + Vector2.RIGHT.rotated(randf() * TAU) * 2.0
	while not graves.is_empty():
		var q: Array = graves.pop_back()
		if q[0].distance_to(g.pos) < 8.0 and g.time - q[1] < 8.0:
			p = q[0]
			break
	p = g.world.push_out(p, 0.6)
	var big: bool = not extra and pw.rank >= 4 and minions.filter(func(m): return m.big).is_empty()
	var c: Dictionary
	for f in _free:
		if f.big == big:
			c = f
			_free.erase(f)
			break
	if c.is_empty():
		c = Models.character({"model": "Skeleton_Warrior", "scale": 1.3, "tint": Color(0.5, 0.86, 0.68), "weapon_r": "skel/Skeleton_Axe.gltf", "weapon_l": "skel/Skeleton_Shield_Small_A.gltf"} if big
			else {"model": "Skeleton_Minion", "scale": 0.95, "tint": Color(0.5, 0.86, 0.68), "weapon_r": "skel/Skeleton_Blade.gltf"}, false)
		c["big"] = big
		var sh: MeshInstance3D = g.fx.flat("fx_shadow", Vector3.ZERO, 2.0, Color(0, 0, 0, 0.4), false)
		sh.reparent(c.root, false)
		sh.position = Vector3(0, 0.03, 0)
		var ring: MeshInstance3D = g.fx.flat("fx_aura", Vector3.ZERO, 1.9, Color(SOUL, 0.5), true)
		ring.reparent(c.root, false)
		ring.position = Vector3(0, 0.05, 0)
		g.add_child(c.root)
	c.root.visible = true
	c.root.position = pw._v3(p)
	c.model.position.y = -2.2
	c.anim.play("Skeletons_Awaken_Standing" if c.anim.has_animation("Skeletons_Awaken_Standing") else "Idle_A", 0.0, 1.6)
	minions.append({"c": c, "pos": p, "t": 0.0, "life": MINION_LIFE if not extra else 11.0, "cd": 0.0, "act": 0.0, "big": big, "extra": extra, "face": randf() * TAU, "anim": ""})
	g.fx.burst(pw._v3(p, 0.2), Color(0.35, 0.28, 0.24, 0.8), 10, 3.2, 0.8, 0.6, 0.5)
	g.fx.debris(pw._v3(p, 0.2), Color(0.32, 0.26, 0.22), 6, 5.0)
	g.fx.ring(p, 1.7, SOUL, 0.45, 0.09, 0.3)
	g.fx.pillar(p, 0.35, SOUL, 4.0, 0.45)
	Sfx.play("rumble", -12.0)


func _play(m: Dictionary, n: String, blend := 0.15, speed := 1.0) -> void:
	if m.anim == n:
		return
	m.anim = n
	m.c.anim.play(n, blend, speed)


func update(delta: float) -> void:
	for m in minions:
		m.t += delta
		var c: Dictionary = m.c
		if m.t < 0.7:
			c.model.position.y = lerpf(-2.2, 0.0, ease(m.t / 0.7, 0.45))
			continue
		c.model.position.y = 0.0
		if m.t > m.life:
			if not m.has("gone"):
				m["gone"] = true
				g.fx.burst(pw._v3(m.pos, 0.8), SOUL, 10, 2.0, 0.5, 0.7, 2.5, "fx_glow", true)
				_play(m, "Skeletons_Death" if c.anim.has_animation("Skeletons_Death") else "Death_A", 0.1, 1.5)
			c.model.position.y = -maxf(0.0, m.t - m.life - 0.7) * 2.2
			continue
		m.cd -= delta
		m.act = maxf(0.0, m.act - delta)
		if m.pos.distance_to(g.pos) > 13.0:
			m.pos = g.world.push_out(g.pos + Vector2.RIGHT.rotated(randf() * TAU) * 2.2, 0.6)
			g.fx.burst(pw._v3(m.pos, 0.8), SOUL, 8, 2.0, 0.6, 0.45, 1.0, "fx_glow", true)
		var z = g._nearest(m.pos, 9.0)
		var goal: Vector2 = g.pos + Vector2.RIGHT.rotated(TAU * minions.find(m) / maxf(1.0, minions.size()) + g.time * 0.3) * 2.4
		var reach := 1.3 if not m.big else 1.8
		if z != null:
			goal = z.pos
		var d: Vector2 = goal - m.pos
		if z != null and d.length() < reach + z.r:
			m.face = atan2(d.x, d.y)
			if m.cd <= 0.0:
				m.cd = 0.95 if not m.big else 1.3
				m.act = 0.6
				m.anim = ""
				_play(m, "Melee_1H_Attack_Slice_Diagonal" if not m.big else "Melee_2H_Attack_Spin", 0.08, 1.5)
				var dmg: float = g._dmg(11.0 + 1.5 * pw.rank) * (2.0 if m.big else 1.0)
				pw._later(0.26 if not m.big else 0.42, func():
					if m.has("gone"):
						return
					g.fx.slash(pw._v3(m.pos), -m.face + PI / 2.0, reach + 0.9, 1.1 if not m.big else PI, SOUL, 0.16, m.big, randf() < 0.5)
					for o in g.enemies:
						if not o.dead and o.pos.distance_to(m.pos) < reach + 0.7 + o.r and (m.big or (o.pos - m.pos).normalized().dot(Vector2(sin(m.face), cos(m.face))) > 0.1):
							g._hit(o, dmg, (o.pos - m.pos).normalized() * 3.0, true))
		elif d.length() > 0.5 and m.act <= 0.0:
			m.pos = g.world.push_out(m.pos + d.normalized() * minf(d.length() / delta, 6.2) * delta, 0.5)
			for o in minions:
				if o != m and o.pos.distance_to(m.pos) < 1.0 and o.pos != m.pos:
					m.pos += (m.pos - o.pos).normalized() * 1.5 * delta
			m.face = atan2(d.x, d.y)
			_play(m, "Running_A", 0.15, 1.15)
		elif m.act <= 0.0:
			_play(m, "Idle_A")
		c.root.position = pw._v3(m.pos)
		c.root.rotation.y = lerp_angle(c.root.rotation.y, m.face, 1.0 - exp(-14.0 * delta))
	for m in minions:
		if m.t > m.life + 1.6:
			m.c.root.visible = false
			_free.append(m.c)
	minions = minions.filter(func(m): return m.t <= m.life + 1.6)


# ------------------------------------------------------------------ RANGO 3: GARRAS DE HUESO

func bones() -> bool:
	var t = pw._cluster(11.0)
	if t == null:
		return false
	var dir: Vector2 = (t.pos - g.pos).normalized()
	g._aim(dir)
	var from: Vector2 = g.pos
	var hit := {}
	for i in range(8):
		var q := from + dir * (1.5 + 1.25 * i) + dir.orthogonal() * sin(i * 1.7) * 0.5
		pw._later(0.04 + 0.055 * i, func():
			claw(q, 0.85 + 0.09 * i)
			for z in g.enemies:
				if not z.dead and not hit.has(z.id) and z.pos.distance_to(q) < 1.7 + z.r:
					hit[z.id] = true
					if not z.boss:
						z["stun"] = maxf(z.get("stun", 0.0), 0.8)
					g._hit(z, g._dmg(40.0), dir * 2.0, true)
			if i % 3 == 0:
				Sfx.play("rumble", -12.0)
			g.shake = maxf(g.shake, 0.35))
	return true


## Puñado de costillas curvas que salen de la tierra, aguantan y se hunden.
func claw(p: Vector2, r: float) -> void:
	var root := Node3D.new()
	root.position = pw._v3(p, -2.4 * r)
	root.rotation.y = randf() * TAU
	for i in range(6):
		var a := TAU * i / 6.0
		var arm := Node3D.new()
		arm.rotation.y = a
		root.add_child(arm)
		var h := r * randf_range(0.75, 1.1)
		for k in range(4):
			# cuatro tramos que se cierran hacia dentro, como una mano
			var mi := MeshInstance3D.new()
			mi.mesh = g.world._drum(r * (0.17 - 0.035 * k), r * (0.135 - 0.035 * k) if k < 3 else 0.0, h * 0.62, 6)
			mi.material_override = _bone_mat
			mi.position = Vector3(0, h * (0.28 + 0.54 * k), r * (0.62 - 0.09 * k * k))
			mi.rotation.x = -0.05 - 0.24 * k
			arm.add_child(mi)
	g.add_child(root)
	var tw := root.create_tween()
	tw.tween_property(root, "position:y", 0.0, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(root, "position:y", -2.6 * r, 0.28).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)
	g.fx.burst(pw._v3(p, 0.2), Color(0.5, 0.45, 0.38, 0.75), 7, 3.4, 0.7, 0.45, 0.5)
	g.fx.spark(pw._v3(p, 0.6), 1.5 * r, SOUL, 0.14, 2.0)


# ------------------------------------------------------------------ RANGO 4: COSECHA DE ALMAS

func drain() -> bool:
	var list: Array = pw._targets(10.5, 6)
	if list.is_empty():
		return false
	var dmg: float = g._dmg(11.0)
	g.fx.ring(g.pos, 3.0, SOUL, 0.5, 0.08, 0.3)
	for z in list:
		if not z.boss:
			z.slow = maxf(z.slow, 1.2)
		for k in range(5):
			pw._later(0.01 + 0.2 * k, func():
				if z.dead:
					return
				_wisp(pw._chest(z))
				g._hit(z, dmg, (g.pos - z.pos).normalized() * 1.5, false)
				_heal(0.0035))
	pw._later(1.1, func():
		g.fx.burst(pw._v3(g.pos, 1.2), SOUL, 14, 2.4, 0.5, 0.7, 2.0, "fx_glow", true)
		g.fx.number(pw._v3(g.pos, 3.0), "+%d" % int(g.max_hp * 0.0175 * list.size()), Color("#7dff8a"), 1.1))
	Sfx.play("frost", -10.0)
	return true


## Jiron de alma que vuela del enemigo al heroe.
func _wisp(from: Vector3) -> void:
	var n: MeshInstance3D = g.fx.billboard("fx_glow", from, 0.85, Color(0.55, 1.0, 0.75))
	g.fx.trail(n, Vector3.ZERO, 12, 0.3, Color(0.8, 1.0, 0.9), DEEP, 2.2, 0.0)
	var side := Vector3(randf_range(-1.6, 1.6), randf_range(0.8, 2.4), randf_range(-1.6, 1.6))
	var st := {"t": 0.0}
	pw.movers.append(func(delta):
		st.t += delta
		var k: float = minf(1.0, st.t / 0.42)
		var to: Vector3 = pw._v3(g.pos, 1.3)
		n.position = from.lerp(to, k * k) + side * sin(k * PI)
		if k < 1.0:
			return true
		n.queue_free()
		return false)


# ------------------------------------------------------------------ RANGO 5: LA PARCA

func reaper() -> bool:
	if g._nearest(g.pos, 10.0) == null:
		return false
	g._banner("¡LA PARCA!", Color("#6affb0"))
	var c: Dictionary = Models.character({"model": "Necromancer", "scale": 1.9, "weapon_r": "reaper/guadana_3.gltf"}, false)
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color = Color(0.0, 0.2, 0.13, 0.6)
	var body: Array = c.body
	Models.set_overlay(body, shade)
	for w in c.weapons:
		w.scale = Vector3.ONE * 1.5
	g.add_child(c.root)
	var em: CPUParticles3D = g.fx.emitter(SOUL, 26, 0.9, 0.7, 2.4)
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = 1.4
	em.position = Vector3(0, 1.0, 0)
	c.root.add_child(em)
	c.anim.play("Melee_2H_Attack_Spinning", 0.1, 1.15)
	g.hurt_cd = maxf(g.hurt_cd, 0.8)
	var st := {"t": 0.0, "tick": 0.0, "k": 0}
	pw.movers.append(func(delta):
		st.t += delta
		st.tick -= delta
		var grow := minf(1.0, st.t / 0.35) * clampf((2.6 - st.t) / 0.35, 0.02, 1.0)
		c.root.position = pw._v3(g.pos + Vector2(0, -2.9), 0.9 + sin(st.t * 3.0) * 0.2)
		c.root.scale = Vector3.ONE * grow
		if st.tick <= 0.0 and st.t > 0.3 and st.t < 2.25:
			st.tick = 0.32
			st.k += 1
			g.fx.slash(pw._v3(g.pos), st.k * 2.1, 7.6, PI, SOUL, 0.3, true, false)
			for i in range(3):
				var q: Vector2 = g.pos + Vector2.RIGHT.rotated(st.k * 1.3 + TAU * i / 3.0) * 5.5
				g.fx.burst(pw._v3(q, 0.8), SOUL, 5, 3.0, 0.5, 0.5, 2.0, "fx_glow", true)
			pw._area(g.pos, 7.6, g._dmg(34.0), 3.0, 0.5)
			_heal(0.008)
			g.shake = maxf(g.shake, 0.6)
			Sfx.play("slash", -2.0)
		if st.t < 2.6:
			return true
		c.root.queue_free()
		return false)
	Sfx.play("roar", -6.0)
	return true


# ------------------------------------------------------------------ BOTON: LEGION

func legion(power: float) -> void:
	# los caidos revientan primero; luego se levantan todos
	var n := 0
	for q in graves:
		if q[0].distance_to(g.pos) < 11.0 and g.time - q[1] < 9.0 and n < 10:
			var p: Vector2 = q[0]
			pw._later(0.05 * n + 0.01, func():
				g.fx.blast(p, 2.3, Color(0.7, 1.0, 0.75), Color(0.05, 0.6, 0.3))
				g.fx.debris(pw._v3(p, 0.4), Color(0.85, 0.82, 0.7), 7, 7.0)
				pw._area(p, 2.5, g._dmg(38.0) * power, 8.0)
				Sfx.play("boom", -10.0))
			n += 1
	pw._area(g.pos, 5.0, g._dmg(26.0) * power, 10.0, 1.5)
	g.fx.runes_burst(g.pos, 5.0, SOUL)
	for i in range(5 + int(pw.rank / 2)):
		pw._later(0.12 + 0.07 * i, func(): summon(true))
	Sfx.play("roar", -2.0)
