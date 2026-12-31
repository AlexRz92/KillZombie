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
			g._banner("¡TORMENTA DE ARENA!", Color("#ffc25a"))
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
		gr.set_color(0, Color(0.93, 0.74, 0.45, 0.0))
		gr.add_point(0.3, Color(0.93, 0.74, 0.45, 0.32))
		gr.set_color(gr.get_point_count() - 1, Color(0.88, 0.68, 0.4, 0.0))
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
