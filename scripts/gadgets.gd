extends RefCounted
## Poderes que no son "disparar algo": un guardian que pelea solo, una barrera que
## absorbe golpes y minas que se quedan en el suelo.

const Data = preload("res://scripts/data.gd")

var g                       # la partida (game.gd)
var legion := false
var guards: Array = []      # aliados: {c, pos, cd, face, swing}
var mines: Array = []       # {node, core, pos, t}
var mine_t := 1.0
var charges := 0
var aegis := false
var max_charges := 0
var recharge := 0.0
var dome: MeshInstance3D
static var _dome_shader: Shader
var motes: Array = []
var _dome_hit := 0.0
var _clock := 0.0


func setup(game) -> void:
	g = game


func update(delta: float) -> void:
	_clock += delta
	if g.skills.has("guardian"):
		_guards(g.skills.guardian, delta)
	if g.skills.has("barrier"):
		_barrier(g.skills.barrier, delta)
	if g.skills.has("mines"):
		_mines(g.skills.mines, delta)


# ------------------------------------------------------------------ GUARDIAN ESPIRITUAL

func _guards(lv: int, delta: float) -> void:
	var evo := lv >= Data.EVOLVED
	if evo and not legion:
		# la legion entra vestida de oro
		legion = true
		for a in guards:
			a.c.root.queue_free()
		guards = []
	var want := 3 if evo else (2 if lv >= 5 else 1)
	while guards.size() < want:
		_summon()
	var dmg: float = g._dmg(14.0) * (1.4 if lv >= 2 else 1.0) * (1.45 if evo else 1.0)
	var rate := 0.75 if lv >= 3 else 1.0
	var reach := 2.9 if lv >= 4 else 2.3
	var taken := {}
	for i in range(guards.size()):
		var a: Dictionary = guards[i]
		var c: Dictionary = a.c
		# pelea cerca del heroe: busca presa solo a su alrededor
		var t = g._nearest(g.pos, 9.0, taken)
		if t == null:
			t = g._nearest(g.pos, 9.0)
		else:
			taken[t.id] = true
		var home: Vector2 = g.pos + [Vector2(-2.2, 0.8), Vector2(2.2, 0.8), Vector2(0.0, -2.2)][i]
		var goal := home
		var stop := 0.2
		if t != null:
			goal = t.pos
			stop = t.r + 1.2
		var to: Vector2 = goal - a.pos
		var dist := to.length()
		a.cd -= delta
		a.swing = maxf(0.0, a.swing - delta)
		var moving := false
		if a.pos.distance_to(g.pos) > 16.0:
			a.pos = home
		elif dist > stop:
			a.pos += to / dist * minf(8.5 * delta, dist - stop)
			moving = true
		if to.length() > 0.1:
			a.face = lerp_angle(a.face, atan2(to.x, to.y), minf(1.0, delta * 12.0))
		if t != null and a.cd <= 0.0 and a.pos.distance_to(t.pos) < reach + t.r:
			a.cd = rate
			a.swing = 0.45
			c.anim.play("Melee_1H_Attack_Slice_Horizontal", 0.05, 1.5)
			var ang: float = (t.pos - a.pos).angle()
			g.fx.slash(Vector3(a.pos.x, 0, a.pos.y), ang, reach, 1.2, Color(1.0, 0.8, 0.3) if evo else Color(0.45, 0.9, 1.0), 0.18, false, randf() < 0.5)
			for z in g.enemies:
				if z.dead:
					continue
				var d: Vector2 = z.pos - a.pos
				if d.length() < reach + z.r and absf(angle_difference(ang, d.angle())) < 1.3:
					g.fx.impact(Vector3(z.pos.x, 1.2, z.pos.y), Color(0.5, 0.9, 1.0))
					g._hit(z, dmg, d.normalized() * 3.0, true)
		if a.swing <= 0.0:
			var an := "Running_A" if moving else "Idle_A"
			if c.anim.current_animation != an:
				c.anim.play(an, 0.15)
		c.root.position = Vector3(a.pos.x, 0, a.pos.y)
		c.root.rotation.y = a.face


func _summon() -> void:
	var c: Dictionary = Models.character(Data.hero_model("knight"), false)
	g.add_child(c.root)
	c.root.scale = Vector3.ONE * (1.3 if legion else 1.1)
	var tone := Color(1.0, 0.72, 0.15) if legion else Color(0.3, 0.82, 1.0)
	var tint := StandardMaterial3D.new()
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color(1.0, 0.6, 0.05, 0.36) if legion else Color(0.1, 0.55, 1.0, 0.62)
	if legion:
		# estatuas de oro macizo, con sus luces y sombras
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.88, 0.5, 0.06)
		gold.roughness = 0.35
		gold.metallic_specular = 0.8
		gold.rim_enabled = true
		gold.rim = 0.5
		gold.rim_tint = 0.4
		for mi in c.meshes:
			mi.material_override = gold
	else:
		Models.set_overlay(c.meshes, tint)
	var glow: MeshInstance3D = g.fx.billboard("fx_glow", Vector3.ZERO, 3.2, Color(tone, 0.5))
	glow.reparent(c.root, false)
	glow.position = Vector3(0, 1.3, 0)
	# circulo azul a sus pies para no confundirlo con un enemigo
	var mark: MeshInstance3D = g.fx.runes(tone)
	mark.get_parent().remove_child(mark) if mark.get_parent() != null else null
	c.root.add_child(mark)
	mark.position = Vector3(0, 0.08, 0)
	mark.scale = Vector3.ONE * 2.6
	var p: Vector2 = g.pos + Vector2(2.0 if guards.is_empty() else -2.0, 0.5)
	c.root.position = Vector3(p.x, 0, p.y)
	c.anim.play("Idle_A")
	g.fx.pillar(p, 0.7, tone, 7.0, 0.5)
	g.fx.ring(p, 2.0, tone, 0.45, 0.1, 0.4)
	guards.append({"c": c, "pos": p, "cd": 0.5, "face": 0.0, "swing": 0.0})


# ------------------------------------------------------------------ BARRERA SAGRADA

func _barrier(lv: int, delta: float) -> void:
	aegis = lv >= Data.EVOLVED
	var top := 1 + int(lv >= 3) + int(lv >= 5) + int(aegis)
	if dome == null:
		_make_dome()
		charges = top
	if top > max_charges:
		charges += top - max_charges
		max_charges = top
	var every := 11.0 - 1.0 * lv
	if charges < top:
		recharge += delta
		if recharge >= every:
			recharge = 0.0
			charges += 1
			g.fx.ring(g.pos, 2.4, Color(1.0, 0.85, 0.4), 0.4, 0.1, 0.4)
			Sfx.play("upgrade", -12.0)
	_dome_hit = maxf(0.0, _dome_hit - delta * 3.0)
	dome.visible = charges > 0 or _dome_hit > 0.0
	dome.position = Vector3(g.pos.x, 1.2, g.pos.y)
	var m: ShaderMaterial = dome.material_override
	m.set_shader_parameter("power", 0.55 + 0.15 * charges + _dome_hit)
	dome.scale = Vector3.ONE * (1.0 + 0.15 * _dome_hit)
	for i in range(motes.size()):
		var s: Node3D = motes[i]
		s.visible = i < charges
		var a := _clock * 2.4 + TAU * i / maxf(1.0, float(charges))
		s.position = Vector3(g.pos.x + cos(a) * 1.75, 1.5, g.pos.y + sin(a) * 1.75)
		s.rotation.y = atan2(cos(a), sin(a))


func _make_dome() -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.7
	sm.height = 3.2
	sm.radial_segments = 24
	sm.rings = 14
	dome = MeshInstance3D.new()
	dome.mesh = sm
	if _dome_shader == null:
		_dome_shader = Shader.new()
		_dome_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_back;
uniform float power = 0.7;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float band = smoothstep(0.93, 1.0, sin(UV.y * 34.0 - TIME * 3.0)) * 0.12;
	ALBEDO = vec3(1.0, 0.78, 0.3);
	ALPHA = clamp((rim * 0.85 + band) * power, 0.0, 0.85);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _dome_shader
	dome.material_override = mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(dome)
	for i in range(4):
		var s: Node3D = Models.prop("items/shield_badge_color.gltf", false)
		s.scale = Vector3.ONE * 0.7
		g.add_child(s)
		s.visible = false
		motes.append(s)


## Devuelve true si la barrera se traga el golpe.
func absorb() -> bool:
	if charges <= 0:
		return false
	charges -= 1
	recharge = 0.0
	_dome_hit = 1.0
	g.hurt_cd = 0.9
	g.fx.ring(g.pos, 3.4, Color(1.0, 0.85, 0.4), 0.4, 0.12, 0.35)
	g.fx.spark(Vector3(g.pos.x, 1.8, g.pos.y), 3.2, Color(1.0, 0.85, 0.4), 0.2, 4.0)
	g.fx.number(Vector3(g.pos.x, 3.2, g.pos.y), "BLOQUEO", Color("#ffd35a"), 0.9)
	Sfx.play("hit", -2.0)
	if aegis:
		g.fx.blast(g.pos, 5.0, Color(1.0, 0.97, 0.8), Color(1.0, 0.72, 0.2))
		g.fx.pillar(g.pos, 1.4, Color(1.0, 0.85, 0.4), 9.0, 0.5)
		g.shake = maxf(g.shake, 0.8)
		for z in g.enemies:
			if not z.dead and z.pos.distance_to(g.pos) < 5.0 + z.r:
				if not z.boss:
					z["stun"] = 1.0
				g._hit(z, g._dmg(55.0), Vector2.ZERO, false)
	for z in g.enemies:
		if not z.dead and not z.boss and z.pos.distance_to(g.pos) < 3.0 + z.r:
			z.kb += (z.pos - g.pos).normalized() * 9.0
	return true


# ------------------------------------------------------------------ MINAS RUNICAS

func _mines(lv: int, delta: float) -> void:
	var evo := lv >= Data.EVOLVED
	var top := 5 + (2 if lv >= 2 else 0) + (3 if evo else 0)
	mine_t -= delta
	if mine_t <= 0.0:
		mine_t = g._cd(3.0 - 0.2 * lv)
		for i in range(2 if lv >= 5 else 1):
			var p: Vector2 = g.pos - Vector2(sin(g.facing), cos(g.facing)) * 1.7
			if i == 1:
				p += Vector2(2.6, 0).rotated(randf() * TAU)
			if mines.size() >= top:
				_free_mine(mines.pop_front())
			_drop_mine(p, evo)
	var rad := 2.6 + (0.8 if lv >= 3 else 0.0) + (0.8 if evo else 0.0)
	var dmg: float = g._dmg(30.0) * (1.4 if lv >= 4 else 1.0) * (1.2 if evo else 1.0)
	var keep: Array = []
	for m in mines:
		m.t += delta
		var armed: bool = m.t > 0.7
		var core: Node3D = m.core
		core.visible = armed and fmod(m.t * 2.5, 1.0) < 0.6
		var boom := false
		if m.has("fuse"):
			# en cadena: tiembla y jala a los de alrededor antes de estallar
			m.fuse -= delta
			core.visible = true
			m.node.scale = Vector3.ONE * (1.6 + 0.25 * sin(m.t * 60.0))
			for z in g.enemies:
				if not z.dead and not z.boss and z.pos.distance_to(m.pos) < 5.0:
					z.pos = z.pos.move_toward(m.pos, 7.0 * delta)
			boom = m.fuse <= 0.0
		elif armed:
			for z in g.enemies:
				if not z.dead and z.pos.distance_to(m.pos) < z.r + 1.0:
					if evo:
						m["fuse"] = 0.35
						g.fx.ring(m.pos, 5.0, Color(1.0, 0.8, 0.3), 0.35, 0.06, 0.15)
					else:
						boom = true
					break
		if not boom:
			keep.append(m)
			continue
		g.fx.blast(m.pos, rad, Color(1.0, 0.8, 0.35), Color(0.9, 0.25, 0.05))
		g.fx.debris(Vector3(m.pos.x, 0.3, m.pos.y), Color(0.35, 0.28, 0.22), 10, 8.0)
		if not evo or randf() < 0.3:
			g.fx.scorch(m.pos, rad * 0.7)
		if evo:
			g._pickup("coin", m.pos, 1)
			for o in mines:
				if o != m and not o.has("fuse") and o.pos.distance_to(m.pos) < 5.0:
					o["fuse"] = 0.3
		for z in g.enemies:
			if not z.dead and z.pos.distance_to(m.pos) < rad + z.r:
				g._hit(z, dmg, Vector2.ZERO, true)
		g.shake = maxf(g.shake, 0.6)
		Sfx.play("boom", -7.0)
		_free_mine(m)
	mines = keep


func _flat(col: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.45
	m.metallic = 0.6
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m


func _part(root: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	root.add_child(mi)
	return mi


func _drop_mine(p: Vector2, gold := false) -> void:
	var root := Node3D.new()
	var body := CylinderMesh.new()
	body.top_radius = 0.42
	body.bottom_radius = 0.6
	body.height = 0.3
	body.radial_segments = 12
	_part(root, body, _flat(Color(1.0, 0.72, 0.18), 0.35) if gold else _flat(Color(0.24, 0.24, 0.28)), Vector3(0, 0.16, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.42
	rim.outer_radius = 0.54
	_part(root, rim, _flat(Color(0.75, 0.55, 0.2)), Vector3(0, 0.3, 0))
	var spike := CylinderMesh.new()
	spike.top_radius = 0.0
	spike.bottom_radius = 0.1
	spike.height = 0.28
	for i in range(6):
		var a := TAU * i / 6.0
		_part(root, spike, _flat(Color(0.6, 0.62, 0.68)), Vector3(cos(a) * 0.34, 0.42, sin(a) * 0.34))
	var bulb := SphereMesh.new()
	bulb.radius = 0.17
	bulb.height = 0.34
	var core := _part(root, bulb, _flat(Color(1.0, 0.18, 0.08), 2.5), Vector3(0, 0.42, 0))
	g.add_child(root)
	root.position = Vector3(p.x, 0, p.y)
	root.scale = Vector3.ONE * 1.4
	mines.append({"node": root, "core": core, "pos": p, "t": 0.0})


func _free_mine(m: Dictionary) -> void:
	(m.node as Node3D).queue_free()
