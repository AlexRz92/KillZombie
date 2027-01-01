extends RefCounted
## Peligros del terreno de cada mapa. Siempre avisan antes de hacer daño.

const Data = preload("res://scripts/data.gd")
const WAVE_FROM := 2          # la primera oleada es tranquila

var g                         # la partida (game.gd)
var kind := ""
var t := 6.0
var hands: Array = []         # {pos, t, node}
var sands: Array = []         # {pos, t, life, node}
var storm := 0.0
var storm_t := 32.0
var storm_dir := Vector2.RIGHT
var wind: CPUParticles3D


func setup(game) -> void:
	g = game
	kind = "" if g.trial != "" else g.chapter.id


func update(delta: float) -> void:
	if kind == "" or kind == "pradera" or g.wave < WAVE_FROM:
		return
	if kind == "cementerio":
		_hands(delta)
	elif kind == "volcan":
		_volcano(delta)
	elif kind == "cumbres":
		_icicles(delta)
		_storm(delta)
	elif kind == "ciudadela":
		_spikes(delta)
	else:
		_sand(delta)
		_storm(delta)


func _dmg() -> float:
	return 9.0 * Data.wave_dmg(maxi(g.wave, 1)) * g.diff.dmg * g.chapter.dmg


# ------------------------------------------------------------------ MANOS DE HUESO

func _hands(delta: float) -> void:
	t -= delta
	if t <= 0.0:
		t = randf_range(5.5, 8.0)
		# apunta un poco por delante de hacia donde camina el heroe
		var p: Vector2 = g.pos + g.joy_vec * 2.2 + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
		for i in range(1 if g.wave < 10 else 2):
			var q := p + (Vector2.ZERO if i == 0 else Vector2(4.4, 0).rotated(randf() * TAU))
			g.fx.telegraph(q, 2.1, 1.1, Color(0.35, 1.0, 0.7, 0.95))
			hands.append({"pos": q, "t": -1.1, "node": null})
	for h in hands:
		h.t += delta
		if h.t >= 0.0 and h.node == null:
			h.node = _make_hands(h.pos)
			g.fx.burst(Vector3(h.pos.x, 0.3, h.pos.y), Color(0.35, 0.3, 0.32, 0.8), 14, 4.0, 0.8, 0.7, 0.5)
			g.fx.debris(Vector3(h.pos.x, 0.3, h.pos.y), Color(0.25, 0.21, 0.22), 10, 6.0)
			Sfx.play("rumble", -6.0)
			if g.pos.distance_to(h.pos) < 2.3:
				g._hurt(_dmg())
				g.player_slow = maxf(g.player_slow, 1.3)
		if h.node != null:
			var up: float = minf(1.0, h.t / 0.12) * clampf((1.5 - h.t) / 0.35, 0.0, 1.0)
			h.node.position.y = -1.7 * (1.0 - up)
			for i in range(h.node.get_child_count()):
				h.node.get_child(i).rotation.x = 0.16 * sin(h.t * 11.0 + i * 1.7)
			if h.t > 1.5:
				h.node.queue_free()
	hands = hands.filter(func(h): return h.t <= 1.5)


## Cinco brazos de esqueleto con sus dedos abiertos.
func _make_hands(p: Vector2) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(p.x, -1.7, p.y)
	g.add_child(root)
	var bone := Color(0.66, 0.63, 0.5)
	for i in range(5):
		var arm := Node3D.new()
		var a := TAU * i / 5.0 + randf_range(-0.2, 0.2)
		var r := 0.0 if i == 0 else 1.35
		arm.position = Vector3(cos(a) * r, 0, sin(a) * r)
		arm.rotation.y = randf() * TAU
		arm.scale = Vector3.ONE * randf_range(1.0, 1.35)
		root.add_child(arm)
		for s in [-0.07, 0.07]:
			g.world._shape(arm, g.world._drum(0.06, 0.05, 1.1, 6), bone, Vector3(s, 0.55, 0))
		g.world._shape(arm, g.world._box(Vector3(0.36, 0.3, 0.13)), bone, Vector3(0, 1.22, 0))
		for f in range(4):
			var x := -0.15 + 0.1 * f
			g.world._shape(arm, g.world._drum(0.042, 0.035, 0.26, 5), bone, Vector3(x * 1.15, 1.48, 0.03), Vector3(0.25, 0, -x * 1.2))
			g.world._shape(arm, g.world._drum(0.036, 0.015, 0.24, 5), bone, Vector3(x * 1.4, 1.68, 0.13), Vector3(0.75, 0, -x * 1.2))
		g.world._shape(arm, g.world._drum(0.045, 0.02, 0.3, 5), bone, Vector3(0.27, 1.3, 0.06), Vector3(0.3, 0, -0.9))
	return root


# ------------------------------------------------------------------ VOLCAN

var geysers: Array = []       # {pos, r, t}: aviso y, al llegar a cero, fuego
var fires: Array = []         # {pos, r, t}: suelo en llamas que quema al pisarlo
var erupt := 0.0
var erupt_t := 26.0
var ember_t := 0.0


func _volcano(delta: float) -> void:
	t -= delta
	if t <= 0.0:
		t = randf_range(5.0, 7.5)
		var p: Vector2 = g.pos + g.joy_vec * 2.4 + Vector2(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8))
		for i in range(1 if g.wave < 8 else (2 if g.wave < 15 else 3)):
			_geyser(p + (Vector2.ZERO if i == 0 else Vector2(4.6, 0).rotated(randf() * TAU)), 2.0, 1.15, true)
	erupt_t -= delta
	if erupt_t <= 0.0:
		erupt_t = 40.0
		erupt = 6.5
		if g.boss == null:
			g._banner("¡ERUPCIÓN!", Color("#ff7a3a"))
		Sfx.play("rumble")
		Sfx.buzz(200)
		g.shake = maxf(g.shake, 1.4)
	if erupt > 0.0:
		erupt -= delta
		ember_t -= delta
		if ember_t <= 0.0:
			ember_t = 0.36
			_geyser(g.pos + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0.0, 7.5), 1.9, 1.0, false)
	for q in geysers:
		q.t -= delta
		if q.rock != null:
			q.rock.position = Vector3(q.pos.x + 3.0 * maxf(0.0, q.t), 0.4 + 15.0 * maxf(0.0, q.t), q.pos.y - 3.0 * maxf(0.0, q.t))
			q.rock.rotation += Vector3(5, 3, 2) * delta
		if q.t <= 0.0:
			if q.rock != null:
				q.rock.queue_free()
			g.fx.blast(q.pos, q.r, Color(1.0, 0.95, 0.6), Color(1.0, 0.35, 0.05))
			g.fx.pillar(q.pos, 0.9, Color(1.0, 0.45, 0.08), 8.0 if q.rock == null else 3.0, 0.5)
			Sfx.play("boom", -10.0)
			g.shake = maxf(g.shake, 0.35)
			if g.pos.distance_to(q.pos) < q.r + 0.2:
				g._hurt(_dmg())
			for z in g.enemies:
				if not z.dead and not z.boss and z.pos.distance_to(q.pos) < q.r + z.r:
					g._hit(z, z.maxhp * 0.25, (z.pos - q.pos).normalized() * 6.0, false)
			if q.fire:
				burn(q.pos, 1.8, 3.0)
	geysers = geysers.filter(func(q): return q.t > 0.0)
	for f in fires:
		f.t -= delta
		if f.t > 0.3 and g.pos.distance_to(f.pos) < f.r:
			g._hurt(_dmg() * 0.55)
	fires = fires.filter(func(f): return f.t > 0.0)


func _geyser(p: Vector2, r: float, wait: float, from_ground: bool) -> void:
	g.fx.telegraph(p, r, wait, Color(1.0, 0.95, 0.45, 1.0))
	var rock = null
	if not from_ground:
		rock = g.fx.meteor_rock(0.55)
		g.add_child(rock)
		rock.position = Vector3(p.x + 3.0, 15.0, p.y - 3.0)
	geysers.append({"pos": p, "r": r, "t": wait, "rock": rock, "fire": from_ground})


## Deja el suelo ardiendo. Tambien lo usan los magmitos al morir.
func burn(p: Vector2, r: float, life: float) -> void:
	g.fx.poison_pool(p, r, life, Color(1.0, 0.33, 0.03), Color(1.0, 0.85, 0.35))
	fires.append({"pos": p, "r": r * 0.85, "t": life})


# ------------------------------------------------------------------ CUMBRES: CARAMBANOS

var ices: Array = []          # {pos, t, node}


func _icicles(delta: float) -> void:
	t -= delta
	if t <= 0.0:
		t = randf_range(4.5, 7.0)
		var p: Vector2 = g.pos + g.joy_vec * 2.4 + Vector2(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8))
		for i in range(2 if g.wave < 8 else (3 if g.wave < 15 else 4)):
			var q := p + (Vector2.ZERO if i == 0 else Vector2(randf_range(2.6, 4.4), 0).rotated(randf() * TAU))
			g.fx.telegraph(q, 1.6, 1.0 + 0.15 * i, Color(0.45, 0.8, 1.0, 0.95))
			var n: MeshInstance3D = g.world._shape(g, g.world._drum(0.0, 0.5, 2.6, 6), Color(0.45, 0.78, 1.0), Vector3(q.x, 20.0, q.y))
			ices.append({"pos": q, "t": 1.0 + 0.15 * i, "node": n})
	for q in ices:
		q.t -= delta
		q.node.position.y = 1.3 + 17.0 * clampf(q.t / 0.35, 0.0, 1.0)
		if q.t <= 0.0:
			q.node.queue_free()
			g.fx.debris(Vector3(q.pos.x, 0.6, q.pos.y), Color(0.62, 0.86, 1.0), 10, 8.0)
			g.fx.ring(q.pos, 1.7, Color(0.6, 0.88, 1.0), 0.3, 0.12, 0.35)
			g.fx.burst(Vector3(q.pos.x, 0.4, q.pos.y), Color(0.9, 0.96, 1.0, 0.8), 7, 3.0, 0.9, 0.5, 0.4)
			Sfx.play("frost", -12.0)
			if g.pos.distance_to(q.pos) < 1.8:
				g._hurt(_dmg())
				g.player_slow = maxf(g.player_slow, 1.2)
			for z in g.enemies:
				if not z.dead and not z.boss and z.pos.distance_to(q.pos) < 1.6 + z.r:
					z.slow = 2.0
					z["tint"] = Models.freeze_mat
					g._hit(z, z.maxhp * 0.25, Vector2.ZERO, false)
	ices = ices.filter(func(q): return q.t > 0.0)


# ------------------------------------------------------------------ CIUDADELA: PUAS

var traps: Array = []         # {pos, t, node}


func _spikes(delta: float) -> void:
	t -= delta
	if t <= 0.0:
		t = randf_range(4.5, 6.5)
		# una fila de losas que cruza por donde va a pasar el heroe
		var c: Vector2 = g.pos + g.joy_vec * 2.6
		var d := Vector2.RIGHT.rotated(randf() * TAU)
		var n := 3 if g.wave < 8 else (4 if g.wave < 15 else 5)
		for i in range(n):
			var p: Vector2 = c + d * (i - (n - 1) / 2.0) * 2.9
			g.fx.telegraph(p, 1.5, 0.95 + 0.1 * i, Color(1.0, 0.3, 0.6, 0.95))
			var node: Node3D = Models.prop("dungeon/floor_tile_big_spikes.gltf", false, Color(0.8, 0.72, 0.9))
			node.scale = Vector3.ONE * 0.62
			node.position = Vector3(p.x, -2.0, p.y)
			g.add_child(node)
			traps.append({"pos": p, "t": -0.95 - 0.1 * i, "node": node, "hit": false})
	for q in traps:
		q.t += delta
		if q.t < 0.0:
			continue
		if not q.hit:
			q.hit = true
			g.fx.debris(Vector3(q.pos.x, 0.3, q.pos.y), Color(0.4, 0.36, 0.46), 7, 6.0)
			Sfx.play("kunai", -4.0)
			Sfx.play("rumble", -12.0)
			if g.pos.distance_to(q.pos) < 1.55:
				g._hurt(_dmg() * 1.1)
			for z in g.enemies:
				if not z.dead and not z.boss and z.pos.distance_to(q.pos) < 1.5 + z.r:
					g._hit(z, z.maxhp * 0.35, Vector2.ZERO, false)
		q.node.position.y = lerpf(-1.5, 0.0, minf(1.0, q.t / 0.08)) - 1.6 * clampf((q.t - 0.8) / 0.35, 0.0, 1.0)
		if q.t > 1.2:
			q.node.queue_free()
	traps = traps.filter(func(q): return q.t <= 1.2)


# ------------------------------------------------------------------ ARENAS MOVEDIZAS

func _sand(delta: float) -> void:
	t -= delta
	if t <= 0.0:
		t = randf_range(7.0, 10.0)
		var p: Vector2 = g.pos + (g.joy_vec if g.joy_vec.length() > 0.2 else Vector2.RIGHT.rotated(randf() * TAU)).normalized() * randf_range(3.0, 5.0)
		g.fx.telegraph(p, 2.9, 0.9, Color(1.0, 0.75, 0.3, 0.9))
		sands.append({"pos": p, "t": -0.9, "on": false})
	for s in sands:
		s.t += delta
		if s.t >= 0.0 and not s.on:
			s.on = true
			g.fx.poison_pool(s.pos, 2.9, 7.0, Color(0.46, 0.29, 0.13), Color(0.72, 0.5, 0.26))
			Sfx.play("rumble", -10.0)
		if s.on and s.t < 6.6:
			# frena y jala hacia el centro, a heroe y enemigos por igual
			var d: Vector2 = s.pos - g.pos
			if d.length() < 2.8:
				g.player_slow = maxf(g.player_slow, 0.15)
				g.pos += d.limit_length(1.0) * 0.9 * delta
			for z in g.enemies:
				if not z.dead and not z.boss and z.pos.distance_to(s.pos) < 2.8:
					z.pos = z.pos.move_toward(s.pos, z.speed * 0.45 * delta)
	sands = sands.filter(func(s): return s.t < 7.0)


# ------------------------------------------------------------------ TORMENTA DE ARENA

func _storm(delta: float) -> void:
	storm_t -= delta
	if storm_t <= 0.0:
		storm_t = 40.0
		storm = 9.0
		storm_dir = Vector2.RIGHT.rotated(randf_range(-0.35, 0.35) + (PI if randf() < 0.5 else 0.0))
		if g.boss == null:
			g._banner("¡VENTISCA!" if kind == "cumbres" else "¡TORMENTA DE ARENA!", Color("#bfe6ff") if kind == "cumbres" else Color("#ffc25a"))
		_blow(true)
		Sfx.play("whoosh", -2.0)
	if storm > 0.0:
		storm -= delta
		g.pos += storm_dir * 1.35 * delta
		for z in g.enemies:
			if not z.dead and not z.boss:
				z.pos += storm_dir * 0.8 * delta
		if storm <= 0.0:
			_blow(false)
	if wind != null:
		wind.position = Vector3(g.pos.x - storm_dir.x * 13.0, 1.6, g.pos.y)


func _blow(on: bool) -> void:
	if wind == null:
		wind = CPUParticles3D.new()
		wind.amount = 60
		wind.lifetime = 1.7
		wind.local_coords = false
		wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		wind.emission_box_extents = Vector3(3.0, 1.6, 13.0)
		wind.spread = 6.0
		wind.gravity = Vector3.ZERO
		wind.initial_velocity_min = 13.0
		wind.initial_velocity_max = 20.0
		wind.scale_amount_min = 1.6
		wind.scale_amount_max = 4.2
		wind.angle_max = 360.0
		var gr := Gradient.new()
		var dust := Color(0.93, 0.74, 0.45) if kind != "cumbres" else Color(0.92, 0.97, 1.0)
		gr.set_color(0, Color(dust, 0.0))
		gr.add_point(0.3, Color(dust, 0.32))
		gr.set_color(gr.get_point_count() - 1, Color(dust, 0.0))
		wind.color_ramp = gr
		var q := QuadMesh.new()
		var m: StandardMaterial3D = g.fx.mat("fx_puff", Color.WHITE, false, true)
		m.vertex_color_use_as_albedo = true
		m.billboard_keep_scale = true
		q.material = m
		wind.mesh = q
		wind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(wind)
	wind.direction = Vector3(storm_dir.x, 0, storm_dir.y)
	wind.emitting = on
