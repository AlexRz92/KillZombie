extends RefCounted
## El tiempo de cada mapa: lluvia con truenos, bancos de niebla, ceniza, nieve y calima.
## Solo es ambiente, salvo el rayo, que de vez en cuando cae sobre un enemigo.

var g
var kind := ""
var rain := 0.0              # 0 seco, 1 a cantaros
var goal := 0.0
var change := 22.0
var bolt_t := 8.0
var flash := 0.0
var falls: CPUParticles3D
var splash: CPUParticles3D
var sun0 := 1.0
var amb0 := 0.4


func setup(game) -> void:
	g = game
	kind = g.chapter.id
	sun0 = g.world.sun.light_energy
	amb0 = g.world.env.ambient_light_energy
	change = randf_range(14.0, 40.0)
	match kind:
		"pradera", "ciudadela":
			falls = _rain()
			splash = _splash()
			falls.emitting = false
			splash.emitting = false
			if kind == "ciudadela":
				goal = 1.0
				change = 60.0
		"cementerio":
			falls = _flakes(9, 9.0, 9.0, Color(0.7, 0.85, 0.95, 0.1), 0.0, "fx_puff")
			falls.emission_box_extents = Vector3(13, 0.3, 14)
			falls.direction = Vector3(1, 0, 0.2)
			falls.initial_velocity_min = 0.5
			falls.initial_velocity_max = 1.1
			falls.position.y = 0.6
		"volcan":
			falls = _flakes(46, 6.0, 0.16, Color(0.62, 0.58, 0.58, 0.75), -0.9, "fx_puff")
		"cumbres":
			falls = _flakes(110, 5.0, 0.15, Color(1.0, 1.0, 1.0, 0.95), -2.3, "fx_glow")


func _base(n: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(4, int(n * g.Gfx.k()))
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gravity = Vector3.ZERO
	p.preprocess = life
	g.fx.add_child(p)
	return p


func _quad(size: Vector2, tex: String, col: Color, board := BaseMaterial3D.BILLBOARD_ENABLED) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.billboard_mode = board
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	if tex != "":
		m.albedo_texture = g.fx.tex(tex)
	q.material = m
	return q


func _flakes(n: int, life: float, size: float, col: Color, fall: float, tex: String) -> CPUParticles3D:
	var p := _base(n, life)
	p.emission_box_extents = Vector3(12, 1.0, 14)
	p.position.y = 8.0 if fall < 0.0 else 0.6
	p.direction = Vector3(0.35, -1, 0.1)
	p.spread = 14.0
	p.initial_velocity_min = absf(fall) * 0.7
	p.initial_velocity_max = absf(fall) * 1.2
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0))
	gr.add_point(0.2, Color.WHITE)
	gr.add_point(0.8, Color.WHITE)
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = gr
	p.mesh = _quad(Vector2(size, size), tex, col)
	return p


func _rain() -> CPUParticles3D:
	var p := _base(130, 0.5)
	p.emission_box_extents = Vector3(11, 1.0, 14)
	p.position.y = 9.5
	p.direction = Vector3(0.12, -1, 0)
	p.spread = 1.0
	p.initial_velocity_min = 19.0
	p.initial_velocity_max = 24.0
	p.mesh = _quad(Vector2(0.035, 1.1), "", Color(0.78, 0.88, 1.0, 0.42), BaseMaterial3D.BILLBOARD_FIXED_Y)
	return p


func _splash() -> CPUParticles3D:
	var p := _base(40, 0.3)
	p.emission_box_extents = Vector3(9, 0.0, 11)
	p.position.y = 0.08
	p.initial_velocity_max = 0.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.2))
	cv.add_point(Vector2(1, 1))
	p.scale_amount_curve = cv
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.8))
	gr.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = gr
	var q := _quad(Vector2(0.5, 0.5), "fx_shock", Color(0.8, 0.9, 1.0, 0.55), BaseMaterial3D.BILLBOARD_DISABLED)
	q.orientation = PlaneMesh.FACE_Y
	p.mesh = q
	return p


func update(delta: float) -> void:
	if falls == null:
		return
	falls.position.x = g.pos.x
	falls.position.z = g.pos.y
	if splash == null:
		return
	splash.position.x = g.pos.x
	splash.position.z = g.pos.y
	change -= delta
	if change <= 0.0:
		goal = 0.0 if goal > 0.0 else 1.0
		change = randf_range(35.0, 55.0) if goal > 0.0 else randf_range(45.0, 80.0)
	rain = move_toward(rain, goal, delta * 0.25)
	falls.emitting = rain > 0.25
	splash.emitting = rain > 0.35
	flash = maxf(0.0, flash - delta * 3.4)
	var fl := flash * (0.6 + 0.4 * sin(flash * 40.0))
	g.world.sun.light_energy = sun0 * (1.0 - 0.45 * rain) + 2.0 * fl
	g.world.env.ambient_light_energy = amb0 * (1.0 + 0.25 * rain) + 0.5 * fl
	if rain < 0.9:
		return
	bolt_t -= delta
	if bolt_t > 0.0:
		return
	bolt_t = randf_range(6.0, 12.0)
	flash = 1.0
	Sfx.play("rumble", -3.0)
	var list: Array = g.enemies.filter(func(z): return not z.dead and z.pos.distance_to(g.pos) < 11.0)
	if list.is_empty():
		return
	var z: Dictionary = list[randi() % list.size()]
	var b := Vector3(z.pos.x, 0.3, z.pos.y)
	g.fx.bolt(b + Vector3(1.5, 15.0, -2.0), b)
	g.fx.spark(b + Vector3(0, 0.8, 0), 3.0, Color(0.75, 0.88, 1.0), 0.2, 5.0)
	g.fx.scorch(z.pos, 1.3)
	Sfx.play("bolt", -2.0)
	g._hit(z, z.maxhp * (0.03 if z.boss else 0.6), Vector2.ZERO, false)
