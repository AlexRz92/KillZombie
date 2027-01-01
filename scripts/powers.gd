extends RefCounted
## Poderes propios de cada rama y rango (ver Data.RANKS). Se lanzan solos y se acumulan:
## un heroe de rango 4 tiene los poderes de los rangos 2, 3 y 4.

const Data = preload("res://scripts/data.gd")

## Segundos entre usos de cada poder, por rama y rango.
const COOLDOWNS := {
	"knight": {2: 3.2, 3: 5.0, 4: 7.0, 5: 10.0},
	"barbarian": {2: 7.0, 3: 6.0, 4: 6.5, 5: 11.0},
	"rogue": {2: 2.8, 3: 6.0, 4: 6.5, 5: 9.0},
	"mage": {2: 4.5, 3: 6.0, 4: 8.0, 5: 11.0},
	"ranger": {2: 2.8, 3: 4.0, 4: 0.3, 5: 10.0},
	"necro": {2: 2.6, 3: 4.6, 4: 6.5, 5: 12.0},
}

var g                      # la partida (game.gd)
var necro = null            # muertos del Nigromante (necro.gd)
var cls := ""
var rank := 1
var color := Color.WHITE
var cds := {}              # rango -> tiempo restante
var jobs: Array = []       # efectos con retraso: [segundos, Callable]
var movers: Array = []     # efectos con movimiento: Callable(delta) -> bool (sigue vivo)
var aura: Node3D
var turret: Node3D           # torreta del pistolero
var _barrels: Array = []
var _t_pos := Vector2.ZERO
var _t_state := 0.0           # segundos desde que cayo; negativo = recogiendose
var _t_side := 0
var _clock := 0.0


func setup(game) -> void:
	g = game
	cls = g.hero_id
	if not Data.RANKS.has(cls):
		return
	rank = clampi(Save.rank_of(cls), 1, Data.MAX_RANK)
	color = Data.rank_info(cls, rank).fx
	for r in range(2, rank + 1):
		cds[r] = 0.8 + 0.6 * r
	if rank >= 3:
		aura = g.fx.runes(color)
		g.fx.add_child(aura) if aura.get_parent() == null else null
	if rank >= 5:
		var em: CPUParticles3D = g.fx.emitter(color.lightened(0.2), 14, 0.9, 0.22, 2.6)
		em.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		em.emission_ring_axis = Vector3.UP
		em.emission_ring_radius = 1.0
		em.emission_ring_inner_radius = 0.6
		em.emission_ring_height = 0.1
		em.local_coords = false
		g.hero.root.add_child(em)
	if cls == "necro":
		necro = preload("res://scripts/necro.gd").new()
		necro.setup(self)
	if cls == "ranger" and rank >= 4:
		_make_turret()


func update(delta: float) -> void:
	if cls == "" or not Data.RANKS.has(cls):
		return
	_clock += delta
	if aura != null:
		aura.position = Vector3(g.pos.x, 0.07, g.pos.y)
		aura.scale = Vector3.ONE * (3.0 + 0.4 * (rank - 3))
	for j in jobs:
		j[0] -= delta
		if j[0] <= 0.0 and g.state == "play":
			(j[1] as Callable).call()
	jobs = jobs.filter(func(j): return j[0] > 0.0)
	var alive: Array = []
	var current := movers
	movers = []
	for m in current:
		if (m as Callable).call(delta):
			alive.append(m)
	movers = alive + movers
	if necro != null:
		necro.update(delta)
	if turret != null:
		_turret_step(delta)
	for r in cds.keys():
		cds[r] -= delta
		if cds[r] <= 0.0 and g.state == "play":
			var ok: bool = _cast(r)
			cds[r] = COOLDOWNS[cls][r] * (1.0 - g.cdr * 0.6) if ok else minf(0.2, COOLDOWNS[cls][r] * 0.25)


func _cast(r: int) -> bool:
	match [cls, r]:
		["knight", 2]: return _wave()
		["knight", 3]: return _shield()
		["knight", 4]: return _holy()
		["knight", 5]: return _swords()
		["barbarian", 2]: return _warcry()
		["barbarian", 3]: return _stomp()
		["barbarian", 4]: return _lava()
		["barbarian", 5]: return _titan()
		["rogue", 2]: return _fan()
		["rogue", 3]: return _bomb()
		["rogue", 4]: return _clones()
		["rogue", 5]: return _dance()
		["mage", 2]: return _orb()
		["mage", 3]: return _nova_and_breath()
		["mage", 4]: return _blizzard()
		["mage", 5]: return _tempest()
		["necro", 2]: return necro.raise_dead()
		["necro", 3]: return necro.bones()
		["necro", 4]: return necro.drain()
		["necro", 5]: return necro.reaper()
		["ranger", 2]: return _sweep_fire()
		["ranger", 3]: return _grenade()
		["ranger", 4]: return _turret_fire()
		["ranger", 5]: return _judgement()
	return false


# ------------------------------------------------------------------ UTILIDADES

func _later(t: float, fn: Callable) -> void:
	jobs.append([t, fn])


func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## Golpea todo lo que haya en el circulo. Devuelve cuantos recibieron el golpe.
func _area(p: Vector2, r: float, dmg: float, knock: float, slow := 0.0, crit := true) -> int:
	var n := 0
	for z in g.enemies:
		if z.dead:
			continue
		var d: Vector2 = z.pos - p
		if d.length() < r + z.r:
			if slow > 0.0 and not z.boss:
				z.slow = maxf(z.slow, slow)
			g._hit(z, dmg, d.normalized() * knock, crit)
			n += 1
	return n


## Los enemigos mas cercanos, hasta n.
func _targets(max_d: float, n: int) -> Array:
	var out: Array = []
	for z in g.enemies:
		if not z.dead and z.pos.distance_to(g.pos) < max_d:
			out.append(z)
	out.sort_custom(func(a, b): return a.pos.distance_squared_to(g.pos) < b.pos.distance_squared_to(g.pos))
	return out.slice(0, n)


## El enemigo con mas companeros alrededor (para los poderes de zona).
func _cluster(max_d: float):
	var best = null
	var bn := -1
	var near := _targets(max_d, 20)
	for z in near:
		var n := 0
		for o in near:
			if o.pos.distance_to(z.pos) < 4.0:
				n += 1
		if z.boss:
			n += 6
		if n > bn:
			bn = n
			best = z
	return best


func _chest(z: Dictionary) -> Vector3:
	return _v3(z.pos, 2.4 if z.boss else 1.2)


# ------------------------------------------------------------------ ATAQUE BASICO DEL MAGO

## Rango 1: un solo rayo. Luego salta entre enemigos y en el rango 5 caen dos.
func mage_attack(lv: int) -> bool:
	var first = g._nearest(g.pos, g.style.range)
	if first == null:
		return false
	g._aim(first.pos - g.pos)
	# el mago no suma proyectiles: cada nivel del ataque solo hace el rayo mas fuerte
	var mult := 1.0 + 0.3 * (lv - 1)
	var dmg: float = g._dmg(17.0) * float(g.style.mult) * mult
	var jumps := 0 if rank == 1 else (2 if rank < 4 else 3)
	var staff: Vector3 = g.Muzzle.point(g.hero)      # punta del baston
	var hit := {}
	var strikes := 2 if rank >= 5 else 1
	for k in range(strikes):
		var cur = first if k == 0 else g._nearest(g.pos, g.style.range, hit)
		var from := staff
		var d := dmg
		for i in range(1 + jumps):
			if cur == null:
				break
			hit[cur.id] = true
			var to := _chest(cur)
			g.fx.bolt(from, to)
			g.fx.spark(to, 1.1 + 0.15 * rank, color, 0.16, 3.0)
			if rank >= 3 and i == 0:
				g.fx.bolt(to + Vector3(1.0, 12.0, -1.0), to)
			g._hit(cur, d, Vector2.ZERO, i == 0)
			if i == 0:
				g.legend.proc(cur)
			from = to
			d *= 0.65
			cur = g._nearest(cur.pos, 6.0, hit)
	g.fx.flash_light(staff, color, 2.5, 5.0, 0.12)
	Sfx.play("bolt", -9.0)
	return true


# ------------------------------------------------------------------ MAGO

func _orb() -> bool:
	var t = g._nearest(g.pos, 13.0)
	if t == null:
		return false
	var dir: Vector2 = (t.pos - g.pos).normalized()
	var node: Node3D = g.fx.fireball(1.0, Color(0.9, 0.97, 1.0), Color(0.15, 0.35, 1.0), 1.3)
	g.add_child(node)
	g.fx.trail(node, Vector3.ZERO, 16, 0.6, Color(0.8, 0.95, 1.0), Color(0.15, 0.3, 1.0), 2.4)
	var tip: Vector3 = g.Muzzle.point(g.hero)
	var st := {"p": Vector2(tip.x, tip.z), "t": 0.0, "tick": 0.0}
	var dmg: float = g._dmg(9.0 + rank)
	movers.append(func(delta):
		st.t += delta
		st.tick -= delta
		st.p += dir * 4.5 * delta
		node.position = _v3(st.p, lerpf(tip.y, 1.6, minf(1.0, st.t * 3.0)) + sin(st.t * 9.0) * 0.15)
		if st.tick <= 0.0:
			st.tick = 0.28
			var n := 0
			for z in g.enemies:
				if n >= 4:
					break
				if not z.dead and z.pos.distance_to(st.p) < 3.8 + z.r:
					n += 1
					g.fx.bolt(node.position, _chest(z))
					g._hit(z, dmg, Vector2.ZERO, false)
			if n > 0:
				Sfx.play("bolt", -12.0)
		if st.t < 2.8:
			return true
		g.fx.impact(node.position, Color(0.5, 0.75, 1.0), true)
		g.fx.ring(st.p, 2.5, Color(0.45, 0.7, 1.0), 0.35, 0.12, 0.4)
		_area(st.p, 2.5, dmg * 2.0, 6.0)
		node.queue_free()
		return false)
	return true


func _nova_and_breath() -> bool:
	var nova := _nova()
	var breath: bool = g._do_dragon(maxi(3, rank))
	return nova or breath


func _nova() -> bool:
	if g._nearest(g.pos, 7.0) == null:
		return false
	var p: Vector2 = g.pos
	g.fx.blast(p, 3.2, Color(1.0, 0.75, 0.2), Color(0.95, 0.3, 0.03))
	for i in range(8):
		var q := p + Vector2.RIGHT.rotated(TAU * i / 8.0) * 3.8
		_later(0.12, func():
			g.fx.blast(q, 1.6, Color(1.0, 0.75, 0.2), Color(0.95, 0.3, 0.03)))
	g.fx.ring(p, 6.0, Color(0.95, 0.4, 0.05), 0.55, 0.09, 0.15)
	_area(p, 5.6, g._dmg(34.0), 10.0)
	_burn(p, 4.5, g._dmg(6.0), 3.0)
	g.shake = maxf(g.shake, 0.9)
	Sfx.play("boom", -5.0)
	return true


## Zona en llamas que sigue quemando unos segundos.
func _burn(p: Vector2, r: float, dmg: float, dur: float) -> void:
	var em: CPUParticles3D = g.fx.emitter(Color(1.0, 0.42, 0.06), 40, 0.7, 0.75, 2.8)
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	em.emission_ring_axis = Vector3.UP
	em.emission_ring_radius = r
	em.emission_ring_inner_radius = 0.0
	em.emission_ring_height = 0.1
	em.position = _v3(p, 0.2)
	g.add_child(em)
	var li := OmniLight3D.new()
	li.light_color = Color(1.0, 0.45, 0.1)
	li.light_energy = 1.8
	li.omni_range = r * 1.8
	li.position = _v3(p, 1.0)
	g.add_child(li)
	g.fx.scorch(p, r * 0.8)
	var st := {"t": 0.0, "tick": 0.0}
	movers.append(func(delta):
		st.t += delta
		st.tick -= delta
		li.light_energy = 1.8 * clampf((dur - st.t) / 0.8, 0.0, 1.0) * (0.85 + 0.15 * sin(st.t * 23.0))
		if st.t < dur and st.tick <= 0.0:
			st.tick = 0.5
			_area(p, r, dmg, 0.0, 0.0, false)
		if st.t >= dur:
			em.emitting = false
		if st.t < dur + 0.8:
			return true
		em.queue_free()
		li.queue_free()
		return false)


func _blizzard() -> bool:
	var t = _cluster(13.0)
	if t == null:
		return false
	var p: Vector2 = t.pos
	var r := 5.0
	g.fx.ring(p, r, Color(0.6, 0.88, 1.0), 0.7, 0.07, 0.45)
	g.fx.frost_nova(p, r * 0.6)
	for i in range(26):
		_later(0.1 + 0.11 * i, func():
			var q: Vector2 = p + Vector2.RIGHT.rotated(randf() * TAU) * sqrt(randf()) * r
			_ice_fall(q, g._dmg(15.0)))
	Sfx.play("frost")
	return true


func _ice_fall(q: Vector2, dmg: float) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.28
	cm.bottom_radius = 0.0
	cm.height = 1.9
	cm.radial_segments = 5
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = g.fx.smat("ice", {"fade": 1.0})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = _v3(q, 11.0)
	g.add_child(mi)
	g.fx.trail(mi, Vector3.ZERO, 8, 0.22, Color(0.9, 0.98, 1.0), Color(0.35, 0.65, 1.0), 2.0, 0.0)
	var st := {"t": 0.0}
	movers.append(func(delta):
		st.t += delta
		mi.position.y = lerpf(11.0, 0.7, minf(1.0, st.t / 0.28))
		if st.t < 0.28:
			return true
		g.fx.burst(_v3(q, 0.4), Color(0.8, 0.95, 1.0), 10, 5.0, 0.24, 0.45, -8.0, "fx_spark", true)
		g.fx.ring(q, 1.5, Color(0.6, 0.85, 1.0), 0.28, 0.14, 0.4)
		for z in g.enemies:
			if not z.dead and z.pos.distance_to(q) < 1.5 + z.r:
				if not z.boss:
					z.slow = 1.6
					z["tint"] = Models.freeze_mat
					Models.set_overlay(z.c.meshes, Models.freeze_mat)
				g._hit(z, dmg, Vector2.ZERO, true)
		mi.queue_free()
		return false)


func _tempest() -> bool:
	if g._nearest(g.pos, 14.0) == null:
		return false
	g._banner("¡TEMPESTAD DIVINA!", Color(0.85, 0.7, 1.0))
	g.fx.ring(g.pos, 13.0, Color(0.6, 0.55, 1.0), 0.9, 0.05, 0.25)
	for i in range(24):
		_later(0.09 * i, func():
			var list := _targets(14.0, 30)
			var q: Vector2 = g.pos + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(2.0, 11.0)
			if not list.is_empty() and randf() < 0.85:
				q = list[randi() % list.size()].pos
			sky_strike(q, 2.4, g._dmg(34.0), Color(0.7, 0.6, 1.0))
			if i % 4 == 0:
				Sfx.play("bolt", -5.0))
	return true


## Rayo grueso desde el cielo con columna de luz y explosion electrica.
func sky_strike(q: Vector2, r: float, dmg: float, col: Color) -> void:
	var b := _v3(q, 0.2)
	g.fx.bolt(b + Vector3(randf_range(-2, 2), 16.0, randf_range(-2, 2)), b)
	g.fx.pillar(q, r * 0.2, col, 12.0, 0.22)
	g.fx.ring(q, r, col, 0.3, 0.08, 0.15)
	g.fx.spark(b + Vector3(0, 0.8, 0), r * 1.0, col, 0.18, 4.0)
	g.fx.flash_light(b + Vector3(0, 2, 0), col, 2.0, r * 2.5, 0.2)
	g.fx.scorch(q, r * 0.5)
	_area(q, r, dmg, 4.0, 0.6)
	g.shake = maxf(g.shake, 0.5)


# ------------------------------------------------------------------ GUERRERO

func _wave() -> bool:
	var t = g._nearest(g.pos, 11.0)
	if t == null:
		return false
	var dir: Vector2 = (t.pos - g.pos).normalized()
	g._aim(dir)
	var waves := 1 if rank < 4 else 3
	var dmg: float = g._dmg(22.0 + 3.0 * rank)
	for i in range(waves):
		var d := dir.rotated((i - (waves - 1) / 2.0) * 0.5)
		var node: Node3D = g.fx.crescent(3.3, Color(0.35, 0.72, 1.0))
		g.add_child(node)
		node.rotation.y = atan2(d.x, d.y)
		var st := {"p": g.pos + d, "t": 0.0, "hit": {}}
		movers.append(func(delta):
			st.t += delta
			st.p += d * 15.0 * delta
			node.position = _v3(st.p, 1.0)
			node.scale = Vector3.ONE * (0.7 + st.t * 0.9)
			for z in g.enemies:
				if not z.dead and not st.hit.has(z.id) and z.pos.distance_to(st.p) < z.r + 2.0 * node.scale.x:
					st.hit[z.id] = true
					g.fx.impact(_chest(z), color)
					g._hit(z, dmg, d * 8.0, true)
			if st.t < 0.75:
				return true
			node.queue_free()
			return false)
	Sfx.play("whoosh", -4.0)
	return true


func _shield() -> bool:
	var first = g._nearest(g.pos, 12.0)
	if first == null:
		return false
	var node: Node3D = Models.prop("items/shield_badge_color.gltf", false)
	Models.set_overlay(Models.meshes(node), Models.glow_mat)
	node.scale = Vector3.ONE * 1.7
	g.add_child(node)
	g.fx.trail(node, Vector3.ZERO, 12, 0.35, Color(0.9, 0.97, 1.0), Color(0.2, 0.5, 1.0), 2.4, 0.0)
	var st := {"p": g.pos, "t": 0.0, "left": 6 + rank, "hit": {}, "z": first}
	var dmg: float = g._dmg(30.0)
	movers.append(func(delta):
		st.t += delta
		var z = st.z
		var goal: Vector2 = g.pos if z == null else z.pos
		st.p = st.p.move_toward(goal, 24.0 * delta)
		node.position = _v3(st.p, 1.3)
		node.rotation = Vector3(PI / 2.0, st.t * 22.0, 0)
		if st.p.distance_to(goal) < 0.5:
			if z == null:
				node.queue_free()
				return false
			if not z.dead:
				st.hit[z.id] = true
				g.fx.impact(_chest(z), Color(0.35, 0.6, 1.0))
				g.fx.ring(z.pos, 1.8, Color(0.5, 0.75, 1.0), 0.25, 0.14, 0.4)
				_area(z.pos, 1.4, dmg, 7.0)
				Sfx.play("hit", -4.0)
			st.left -= 1
			st.z = g._nearest(st.p, 9.0, st.hit) if st.left > 0 else null
		if st.t < 4.0:
			return true
		node.queue_free()
		return false)
	Sfx.play("whoosh", -4.0)
	return true


func _holy() -> bool:
	if g._nearest(g.pos, 10.0) == null:
		return false
	var gold := Color(1.0, 0.86, 0.4)
	g.fx.ring(g.pos, 4.0, gold, 0.6, 0.1, 0.45)
	g.fx.pillar(g.pos, 0.8, gold, 9.0, 0.6)
	g.hp = minf(g.max_hp, g.hp + g.max_hp * 0.06)
	g.fx.number(_v3(g.pos, 3.0), "+%d" % int(g.max_hp * 0.06), Color("#7dff8a"), 1.1)
	var list := _targets(11.0, 7)
	for i in range(list.size()):
		var q: Vector2 = list[i].pos
		g.fx.telegraph(q, 2.2, 0.2 + 0.08 * i, Color(1.0, 0.85, 0.35, 0.9))
		_later(0.2 + 0.08 * i, func():
			g.fx.pillar(q, 0.6, gold, 11.0, 0.5)
			g.fx.ring(q, 2.2, gold, 0.35, 0.08, 0.15)
			g.fx.burst(_v3(q, 0.3), gold, 16, 3.0, 0.3, 0.9, 5.0, "fx_spark", true)
			g.fx.flash_light(_v3(q, 2.0), gold, 1.5, 5.0, 0.3)
			_area(q, 2.2, g._dmg(40.0), 3.0, 1.0))
	Sfx.play("levelup", -8.0)
	return true


func _swords() -> bool:
	if g._nearest(g.pos, 14.0) == null:
		return false
	g._banner("¡ESPADAS DEL JUICIO!", Color("#ffd35a"))
	for i in range(14):
		_later(0.09 * i, func():
			var list := _targets(12.0, 24)
			var q: Vector2 = g.pos + Vector2.RIGHT.rotated(TAU * i / 14.0) * randf_range(3.0, 9.0)
			if not list.is_empty() and i % 3 != 2:
				q = list[randi() % list.size()].pos
			_giant_sword(q))
	return true


func _giant_sword(q: Vector2) -> void:
	var gold := Color(1.0, 0.82, 0.3)
	g.fx.telegraph(q, 2.8, 0.45, Color(1.0, 0.8, 0.25, 0.95))
	var node: Node3D = g.fx.sword(Color(0.82, 0.9, 1.0), 0.2)
	g.add_child(node)
	node.rotation.x = PI
	node.scale = Vector3.ONE * 3.0
	node.position = _v3(q, 18.0)
	g.fx.trail(node, Vector3(0, -0.2, 0), 8, 0.32, Color(1.0, 0.92, 0.6), gold, 1.2, 0.0)
	var st := {"t": 0.0, "done": false}
	movers.append(func(delta):
		st.t += delta
		if not st.done:
			var k := minf(1.0, st.t / 0.45)
			node.position.y = lerpf(18.0, 3.6, k * k)
			if k >= 1.0:
				st.done = true
				g.fx.blast(q, 2.6, Color(1.0, 0.92, 0.55), Color(0.95, 0.65, 0.08))
				g.fx.pillar(q, 0.55, gold, 12.0, 0.35)
				g.fx.debris(_v3(q, 0.3), Color(0.5, 0.42, 0.3), 10, 8.0)
				_area(q, 2.8, g._dmg(55.0), 11.0, 0.8)
				g.shake = maxf(g.shake, 0.8)
				Sfx.play("boom", -7.0)
			return true
		if st.t > 1.1:
			node.position.y -= delta * 9.0
		if st.t < 1.5:
			return true
		node.queue_free()
		return false)


# ------------------------------------------------------------------ BARBARO

## Rugido: aturde y deja vulnerables a los de alrededor. No mata por si solo, abre la puerta.
func _warcry() -> bool:
	if g._nearest(g.pos, 7.0) == null:
		return false
	var p: Vector2 = g.pos
	var red := Color(1.0, 0.3, 0.1)
	g.fx.ring(p, 7.5, red, 0.45, 0.1, 0.25)
	for i in range(1, 3):
		_later(0.12 * i, func():
			g.fx.ring(p, 7.5, red.lightened(0.3), 0.45, 0.06, 0.1))
	g.fx.spark(_v3(p, 2.6), 3.6, Color(1.0, 0.6, 0.2), 0.25, 6.0)
	g.fx.burst(_v3(p, 0.3), Color(0.7, 0.6, 0.5, 0.7), 26, 10.0, 0.9, 0.55, 0.5)
	var dmg: float = g._dmg(10.0 + 2.0 * rank)
	for z in g.enemies:
		if z.dead or z.pos.distance_to(p) > 7.5 + z.r:
			continue
		z["vuln"] = 4.0
		if not z.boss:
			z["stun"] = 1.6
			_stars(z, 1.6)
		g._hit(z, dmg, Vector2.ZERO, false)
	g.shake = maxf(g.shake, 0.9)
	Sfx.play("roar", -4.0)
	return true


## Estrellitas sobre la cabeza del aturdido.
func _stars(z: Dictionary, dur: float) -> void:
	var root := Node3D.new()
	for i in range(3):
		var s: MeshInstance3D = g.fx.billboard("fx_spark", Vector3.ZERO, 0.55, Color(1.0, 0.9, 0.3))
		s.reparent(root, false)
		s.position = Vector3(cos(TAU * i / 3.0) * 0.55, 0, sin(TAU * i / 3.0) * 0.55)
	g.add_child(root)
	var st := {"t": 0.0}
	movers.append(func(delta):
		st.t += delta
		if st.t < dur and not z.dead:
			root.position = _v3(z.pos, 2.7)
			root.rotation.y += delta * 6.0
			return true
		root.queue_free()
		return false)


## Hachas gigantes que salen en espiral desde el heroe.
func _stomp() -> bool:
	if g._nearest(g.pos, 10.0) == null:
		return false
	var p: Vector2 = g.pos
	var dmg: float = g._dmg(24.0 + 3.0 * rank)
	var hit := {}
	for i in range(7):
		var node: Node3D = Models.prop("items/axe_2handed.gltf", false)
		node.scale = Vector3.ONE * 2.0
		node.position = _v3(p, 1.1)
		g.add_child(node)
		var em: CPUParticles3D = g.fx.emitter(Color(1.0, 0.45, 0.08), 12, 0.3, 0.4, 0.5)
		em.local_coords = false
		node.add_child(em)
		var st := {"t": 0.0}
		var a0 := TAU * i / 7.0
		movers.append(func(delta):
			st.t += delta
			var u: float = st.t / 1.4
			var q: Vector2 = p.lerp(g.pos, 0.7) + Vector2.RIGHT.rotated(a0 + st.t * 6.0) * (1.2 + 7.0 * sin(u * PI * 0.75))
			node.position = _v3(q, 1.1)
			# tumbada, para que desde arriba se vea la hoja del hacha y no el filo
			node.rotation = Vector3(PI / 2.0, st.t * 22.0, 0)
			for z in g.enemies:
				if not z.dead and z.pos.distance_to(q) < z.r + 1.5 and _clock > hit.get(z.id, 0.0):
					hit[z.id] = _clock + 0.35
					g.fx.impact(_chest(z), Color(0.95, 0.45, 0.08))
					g._hit(z, dmg, (z.pos - p).normalized() * 6.0, true)
			if st.t < 1.4:
				return true
			g.fx.burst(node.position, Color(1.0, 0.5, 0.1), 8, 4.0, 0.3, 0.4, -6.0, "fx_spark", true)
			node.queue_free()
			return false)
	g.fx.ring(p, 8.0, Color(1.0, 0.55, 0.2), 0.55, 0.12, 0.4)
	g.shake = maxf(g.shake, 0.9)
	Sfx.play("whoosh", -2.0)
	return true


func _lava() -> bool:
	var list := _targets(12.0, 30)
	if list.is_empty():
		return false
	list.shuffle()
	for i in range(mini(5, list.size())):
		var q: Vector2 = list[i].pos
		g.fx.telegraph(q, 2.6, 0.5 + 0.1 * i, Color(1.0, 0.35, 0.05, 0.95))
		_later(0.5 + 0.1 * i, func():
			g.fx.pillar(q, 0.9, Color(0.98, 0.38, 0.02), 6.0, 0.6)
			g.fx.blast(q, 2.4, Color(1.0, 0.7, 0.15), Color(0.85, 0.2, 0.01))
			g.fx.burst(_v3(q, 0.5), Color(1.0, 0.42, 0.04), 16, 7.0, 0.4, 0.9, -16.0, "fx_puff")
			_area(q, 2.6, g._dmg(40.0), 6.0)
			_burn(q, 2.2, g._dmg(8.0), 2.5)
			g.shake = maxf(g.shake, 0.6)
			Sfx.play("boom", -9.0))
	return true


func _titan() -> bool:
	if g._nearest(g.pos, 12.0) == null:
		return false
	g._banner("¡IRA DEL TITÁN!", Color("#ff6a2a"))
	var p: Vector2 = g.pos
	g.fx.pillar(p, 1.1, Color(0.95, 0.32, 0.03), 14.0, 0.8)
	g.fx.ring(p, 12.0, Color(1.0, 0.4, 0.08), 0.9, 0.14, 0.4)
	for wave in range(3):
		var r := 3.0 + 3.0 * wave
		var n := 5 + 3 * wave
		_later(0.22 * wave + 0.1, func():
			for i in range(n):
				var q: Vector2 = p + Vector2.RIGHT.rotated(TAU * i / n + wave * 0.4) * r
				g.fx.blast(q, 1.7, Color(1.0, 0.68, 0.15), Color(0.85, 0.22, 0.02))
				g.fx.debris(_v3(q, 0.3), Color(0.35, 0.25, 0.18), 5, 9.0)
			for z in g.enemies:
				if not z.dead and absf(z.pos.distance_to(p) - r) < 2.2 + z.r:
					g._hit(z, g._dmg(55.0), (z.pos - p).normalized() * 12.0, true)
			g.shake = maxf(g.shake, 1.8)
			Sfx.play("boom", -2.0))
	g.hurt_cd = maxf(g.hurt_cd, 1.0)
	return true


# ------------------------------------------------------------------ DAGAS

func _fan() -> bool:
	var t = g._nearest(g.pos, 11.0)
	if t == null:
		return false
	var base: float = (t.pos - g.pos).angle()
	var n := 5 + rank
	for i in range(n):
		var v := Vector2.RIGHT.rotated(base + (i - (n - 1) / 2.0) * 0.15)
		var node: Node3D = Models.prop("weapons/dagger_A.gltf", false)
		node.scale = Vector3.ONE * 1.7
		g.add_child(node)
		g.fx.trail(node, Vector3.ZERO, 6, 0.14, Color(0.95, 1.0, 0.95), color, 2.4, 0.0)
		g.shots.append({"k": "kunai", "node": node, "pos": g.pos + v * 0.5, "vel": v * 20.0, "dmg": g._dmg(11.0),
			"life": 0.6, "pierce": 3, "hit": {}, "y": 1.3})
	Sfx.play("kunai", -4.0)
	return true


func _bomb() -> bool:
	var t = _cluster(11.0)
	if t == null:
		return false
	var from: Vector2 = g.pos
	var to: Vector2 = t.pos
	var node: Node3D = g.fx.fireball(0.4, Color(0.85, 1.0, 0.5), Color(0.2, 0.7, 0.1), 2.0)
	g.add_child(node)
	g.fx.trail(node, Vector3.ZERO, 10, 0.3, Color(0.8, 1.0, 0.5), Color(0.2, 0.6, 0.1), 1.6)
	var st := {"t": 0.0}
	movers.append(func(delta):
		st.t += delta
		var k := minf(1.0, st.t / 0.45)
		node.position = _v3(from.lerp(to, k), 1.2 + sin(k * PI) * 4.0)
		if k < 1.0:
			return true
		node.queue_free()
		g.fx.blast(to, 3.2, Color(0.8, 1.0, 0.35), Color(0.2, 0.6, 0.08))
		g.fx.burst(_v3(to, 0.8), Color(0.3, 0.65, 0.2, 0.7), 22, 4.0, 1.6, 1.6, 0.8)
		_area(to, 3.2, g._dmg(26.0), 4.0, 1.5)
		g._make_pool(to, 3)
		Sfx.play("boom", -9.0)
		return false)
	return true


func _clones() -> bool:
	var list := _targets(11.0, 12)
	if list.is_empty():
		return false
	list.shuffle()
	for i in range(mini(4, list.size())):
		_clone(list[i], i * 0.1)
	Sfx.play("whoosh", -5.0)
	return true


## Un doble oscuro que salta hasta la victima, la corta y se deshace.
func _clone(z: Dictionary, delay: float) -> void:
	var c: Dictionary = Models.character(Data.hero_model("rogue"), false)
	g.add_child(c.root)
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color = Color(0.13, 0.02, 0.24, 0.86)
	Models.set_overlay(c.meshes, shade)
	c.root.visible = false
	var from: Vector2 = g.pos
	var st := {"t": -delay, "done": false}
	movers.append(func(delta):
		st.t += delta
		if st.t < 0.0:
			return true
		if not c.root.visible:
			c.root.visible = true
			c.anim.play("Melee_Dualwield_Attack_Slice", 0.0, 1.6)
			g.fx.burst(_v3(from, 1.0), Color(0.45, 0.2, 0.8), 10, 2.0, 0.8, 0.45, 0.5, "fx_glow", true)
		var dir: Vector2 = (z.pos - from).normalized()
		var goal: Vector2 = z.pos - dir * 1.1
		var k := minf(1.0, st.t / 0.18)
		c.root.position = _v3(from.lerp(goal, k), sin(k * PI) * 0.8)
		c.root.rotation.y = atan2(dir.x, dir.y)
		if k >= 1.0 and not st.done:
			st.done = true
			g.fx.slash(_v3(goal), dir.angle(), 3.0, 1.3, Color(0.75, 0.4, 1.0), 0.22, false, randf() < 0.5)
			if not z.dead:
				g.fx.impact(_chest(z), Color(0.8, 0.5, 1.0), true)
			_area(z.pos, 2.0, g._dmg(42.0), 5.0)
			Sfx.play("slash", -6.0)
		if st.t < 0.55:
			return true
		g.fx.burst(c.root.position + Vector3(0, 1.0, 0), Color(0.35, 0.15, 0.6, 0.8), 14, 2.2, 0.9, 0.5, 1.0)
		c.root.queue_free()
		return false)


func _dance() -> bool:
	if g._nearest(g.pos, 9.0) == null:
		return false
	g._banner("¡DANZA DE LA MUERTE!", Color("#d060ff"))
	g.hurt_cd = maxf(g.hurt_cd, 1.8)
	for i in range(18):
		_later(0.09 * i, func():
			var p: Vector2 = g.pos
			var col := Color(0.85, 0.25, 1.0) if i % 2 == 0 else Color(0.4, 1.0, 0.55)
			if i % 3 == 0:
				g.fx.slash(_v3(p), i * 2.4, 3.0 + (i % 9) * 0.3, PI, col, 0.22, true, i % 2 == 0)
			var list := _targets(9.0, 20)
			if not list.is_empty():
				var z: Dictionary = list[randi() % list.size()]
				g.fx.slash(_v3(z.pos), randf() * TAU, 2.4, 1.2, col, 0.18, false, false)
				g.fx.spark(_chest(z), 2.6, col.lightened(0.3), 0.18, 4.0)
			_area(p, 7.5, g._dmg(12.0), 2.0, 0.4)
			g.shake = maxf(g.shake, 0.4)
			if i % 3 == 0:
				Sfx.play("slash", -5.0))
	return true


# ------------------------------------------------------------------ PISTOLERO

## Rafaga en abanico: barre de un lado al otro sin soltar el gatillo.
func _sweep_fire() -> bool:
	var t = g._nearest(g.pos, 13.0)
	if t == null:
		return false
	var base: float = (t.pos - g.pos).angle()
	var n := 5 + 2 * rank
	var sgn := 1.0 if randf() < 0.5 else -1.0
	for i in range(n):
		_later(0.005 + 0.03 * i, func():
			var v := Vector2.RIGHT.rotated(base + sgn * (float(i) / (n - 1) - 0.5) * 0.95)
			g._aim(v)
			var m: Vector3 = g.Guns.muzzle(g.hero, i % 2)
			g.guns.shoot(m, v, g._dmg(12.0) * (3.0 + rank) / n, 3, 30.0, 0.5, color)
			g.guns.flash(m, v, 1.1, i % 2 == 0)
			Sfx.play("gun", -11.0))
	return true


## Granada: vuela en arco, rebota una vez y revienta.
func _grenade() -> bool:
	var t = _cluster(13.0)
	if t == null:
		return false
	var a := _v3(g.pos, 1.5)
	var b: Vector2 = t.pos
	g._aim(b - g.pos)
	var node: Node3D = Models.prop("items/smokebomb.gltf", false, Color(0.62, 0.68, 0.6))
	node.scale = Vector3.ONE * 1.15
	g.add_child(node)
	g.fx.trail(node, Vector3(0, 0.35, 0), 12, 0.2, Color(1.0, 0.9, 0.6), Color(1.0, 0.4, 0.05), 2.0)
	var hop: Vector2 = (b - g.pos).normalized() * 0.9
	var st := {"t": 0.0}
	g.fx.telegraph(b, 3.6, 0.72, Color(1.0, 0.7, 0.25, 0.7))
	movers.append(func(delta):
		st.t += delta
		var k: float = st.t / 0.5
		if k < 1.0:
			node.position = a.lerp(_v3(b - hop, 0.2), k) + Vector3(0, sin(k * PI) * 3.4, 0)
		else:
			var q: float = minf(1.0, (st.t - 0.5) / 0.22)
			node.position = _v3((b - hop).lerp(b, q), 0.2 + sin(q * PI) * 0.7)
		node.rotation += Vector3(9.0, 3.0, 5.0) * delta
		if st.t < 0.72:
			return true
		g.fx.blast(b, 3.6, Color(1.0, 0.75, 0.2), Color(0.95, 0.3, 0.03))
		g.fx.debris(_v3(b, 0.3), Color(0.4, 0.34, 0.28), 12, 9.0)
		g.fx.scorch(b, 2.4)
		_area(b, 3.6, g._dmg(45.0), 10.0)
		g.shake = maxf(g.shake, 0.9)
		Sfx.play("boom", -5.0)
		node.queue_free()
		return false)
	Sfx.play("whoosh", -6.0)
	return true


## Torreta: se clava cerca del heroe, apunta sola y se muda cuando él se aleja.
func _make_turret() -> void:
	turret = Node3D.new()
	g.add_child(turret)
	var m: Node3D = Models.prop("items/turret_base.gltf", true)
	m.scale = Vector3.ONE * 1.25
	turret.add_child(m)
	for s in [-1.0, 1.0]:
		var gun: Node3D = Models.prop("guns/Gun_Pistol.gltf", false)
		gun.scale = Vector3.ONE * 1.5
		gun.position = Vector3(0.42 * s, 1.0, 0.15)
		turret.add_child(gun)
		_barrels.append(gun)
	_t_pos = g.pos + Vector2(1.8, -1.0)
	turret.position = _v3(_t_pos, 9.0)
	_t_state = 0.0


func _turret_step(delta: float) -> void:
	_t_state += delta
	if _t_state < 0.0:
		# se recoge antes de mudarse
		turret.scale = Vector3.ONE * maxf(0.02, -_t_state / 0.2)
		if _t_state + delta >= 0.0:
			_t_pos = g.pos + Vector2.RIGHT.rotated(randf() * TAU) * 2.2
			_t_state = 0.0
		return
	turret.scale = Vector3.ONE
	var k := minf(1.0, _t_state / 0.32)
	turret.position = _v3(_t_pos, 9.0 * (1.0 - k * k))
	if k >= 1.0 and _t_state - delta < 0.32:
		g.fx.burst(_v3(_t_pos, 0.2), Color(0.7, 0.62, 0.5, 0.7), 12, 4.0, 0.8, 0.5)
		g.fx.ring(_t_pos, 1.8, color, 0.3, 0.12, 0.3)
		Sfx.play("hit", -8.0)
	for b in _barrels:
		b.position.z = lerpf(b.position.z, 0.15, 1.0 - exp(-14.0 * delta))
	if k >= 1.0 and g.pos.distance_to(_t_pos) > 8.5:
		_t_state = -0.2
		return
	var z = g._nearest(_t_pos, 11.5)
	if z != null:
		var d: Vector2 = z.pos - _t_pos
		turret.rotation.y = lerp_angle(turret.rotation.y, atan2(d.x, d.y), 1.0 - exp(-13.0 * delta))


func _turret_fire() -> bool:
	if turret == null or _t_state < 0.5:
		return false
	var z = g._nearest(_t_pos, 11.5)
	if z == null:
		return false
	var d := Vector2(sin(turret.rotation.y), cos(turret.rotation.y))
	if absf(d.angle_to(z.pos - _t_pos)) > 0.3:
		return false
	_t_side = 1 - _t_side
	var b: Node3D = _barrels[_t_side]
	var m := b.global_transform * Vector3(0, 0.12, 0.5)
	b.position.z = -0.12
	g.guns.shoot(m, (z.pos - Vector2(m.x, m.z)).normalized(), g._dmg(8.5), 2, 30.0, 0.5, Color(0.5, 0.9, 1.0))
	g.guns.flash(m, d, 0.9, _t_side == 0)
	Sfx.play("gun", -15.0)
	return true


## Cañonazo que atraviesa la pantalla y despues bombardeo.
func _judgement() -> bool:
	var t = _cluster(15.0)
	if t == null:
		return false
	var p: Vector2 = g.pos
	var dir: Vector2 = (t.pos - p).normalized()
	var hot := Color(1.0, 0.72, 0.25)
	g._aim(dir)
	g._banner("¡JUICIO FINAL!", Color("#ffe27a"))
	g.fx.line_warn(p, dir, 18.0, 0.45, 3.4)
	for i in range(4):
		_later(0.1 * i + 0.01, func():
			g._aim(dir)
			g.fx.spark(g.Guns.muzzle(g.hero), 1.0 + 0.6 * i, hot, 0.14, 6.0))
	_later(0.45, func():
		g._aim(dir)
		var a: Vector3 = g.Guns.muzzle(g.hero)
		var b := _v3(p + dir * 19.0, 1.2)
		g.fx.beam(a, b, 1.5, hot, 0.5)
		g.guns.flash(a, dir, 3.2)
		g.fx.flash_light(a + Vector3(0, 1, 0), hot, 2.5, 9.0, 0.4)
		g.moves.push_v -= 5.0
		for i in range(1, 7):
			var q: Vector2 = p + dir * (3.0 * i)
			g.fx.ring(q, 1.8, hot, 0.4, 0.08, 0.1)
			g.fx.burst(_v3(q, 1.0), hot, 10, 5.0, 0.3, 0.6, -3.0, "fx_spark", true)
		for z in g.enemies:
			if z.dead:
				continue
			var rel: Vector2 = z.pos - p
			var along: float = rel.dot(dir)
			if along > 0.0 and along < 19.0 and absf(rel.cross(dir)) < 1.9 + z.r:
				g._hit(z, g._dmg(120.0), dir * 10.0, true)
		g.shake = maxf(g.shake, 1.6)
		Sfx.play("shotgun", 0.0)
		Sfx.play("boom", -3.0))
	for i in range(30):
		_later(0.7 + 0.05 * i, func():
			var list := _targets(13.0, 30)
			var q: Vector2 = g.pos + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(2.0, 10.0)
			if not list.is_empty() and randf() < 0.75:
				q = list[randi() % list.size()].pos
			var node: Node3D = g.guns.bullet(Color(1.0, 0.45, 0.08), 3.0, 0.16)
			var from := _v3(q + Vector2(4.0, -3.0), 14.0)
			var to := _v3(q, 0.3)
			node.position = from
			node.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
			var st := {"t": 0.0}
			movers.append(func(delta):
				st.t += delta
				node.position = from.lerp(to, minf(1.0, st.t / 0.25))
				if st.t < 0.25:
					return true
				if i % 3 == 0:
					g.fx.blast(q, 1.7, Color(1.0, 0.75, 0.2), Color(0.95, 0.3, 0.03))
					Sfx.play("boom", -12.0)
				else:
					g.fx.spark(_v3(q, 0.5), 2.0, hot, 0.14, 4.0)
					g.fx.ring(q, 1.4, hot, 0.22, 0.14, 0.35)
				_area(q, 1.4, g._dmg(24.0), 3.0)
				node.queue_free()
				return false))
	return true
