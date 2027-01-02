extends RefCounted
## Poderes que no son "disparar algo": un disco de sierra que rebota, una barrera que
## absorbe golpes y minas que se quedan en el suelo.

const Data = preload("res://scripts/data.gd")

var g                       # la partida (game.gd)
var saws: Array = []        # {node, pos, v, t, hit, a, sp}
var saw_t := 0.5
var saw_evo := false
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
	if g.skills.has("saw"):
		_saws(g.skills.saw, delta)
	if g.skills.has("barrier"):
		_barrier(g.skills.barrier, delta)
	if g.skills.has("mines"):
		_mines(g.skills.mines, delta)


# ------------------------------------------------------------------ DISCO DE SIERRA

const FRAME := [Vector2(-5.0, -8.6), Vector2(5.0, 4.6)]      # bordes de la pantalla, respecto al heroe

static var _disc: ArrayMesh
static var _steel: StandardMaterial3D
static var _hot: StandardMaterial3D


func _saws(lv: int, delta: float) -> void:
	var evo := lv >= Data.EVOLVED
	var n := 4 if evo else 1 + int(lv >= 3) + int(lv >= 5)
	var r := (1.0 if lv >= 4 else 0.78) * (1.15 if evo else 1.0)
	var dmg: float = g._dmg(15.0) * (1.4 if lv >= 2 else 1.0) * (1.45 if evo else 1.0)
	var spd := 11.5 if lv >= 5 else 9.0
	if evo != saw_evo:
		saw_evo = evo
		for s in saws:
			s.node.queue_free()
		saws = []
		saw_t = 0.0
	saw_t -= delta
	if saws.is_empty() and saw_t <= 0.0 and g._nearest(g.pos, 9.0) != null:
		var t = g._nearest(g.pos, 9.0)
		for i in range(n):
			var d: Vector2 = (t.pos - g.pos).normalized().rotated(TAU * i / n + randf_range(-0.2, 0.2))
			saws.append({"node": _saw_node(evo, r), "pos": g.pos + d * 0.8, "v": d, "t": 0.0, "hit": {}, "a": randf() * TAU, "sp": 0.0})
		saw_t = (5.2 - 0.2 * lv) * (1.0 - g.cdr)
		Sfx.play("saw", -5.0)
	var life := 1e9 if evo else (4.6 if lv >= 4 else 3.4)
	for s in saws:
		s.t += delta
		s.a -= delta * 26.0
		s.pos += s.v * spd * delta
		# rebota en los bordes de lo que se ve, que se mueven con el heroe
		var rel: Vector2 = s.pos - g.pos
		for ax in range(2):
			if rel[ax] < FRAME[0][ax] or rel[ax] > FRAME[1][ax]:
				rel[ax] = clampf(rel[ax], FRAME[0][ax], FRAME[1][ax])
				var into: bool = (s.v[ax] < 0.0) == (rel[ax] <= FRAME[0][ax] + 0.01)
				if into:
					s.v[ax] = -s.v[ax]
					# sale apuntando a alguien, para que cada rebote cuente
					var z = g._nearest(g.pos + rel, 11.0)
					if z != null:
						var w: Vector2 = (z.pos - g.pos - rel).normalized()
						if w[ax] * s.v[ax] > 0.0:
							s.v = s.v.lerp(w, 0.75).normalized()
					g.fx.spark(Vector3(g.pos.x + rel.x, 0.8, g.pos.y + rel.y), 1.2, Color(1.0, 0.8, 0.4), 0.12, 4.0)
				s.pos = g.pos + rel
		var grow := minf(1.0, s.t / 0.15) * clampf((life - s.t) / 0.2, 0.0, 1.0)
		s.node.position = Vector3(s.pos.x, r * 0.92, s.pos.y)
		s.node.rotation = Vector3(0, atan2(s.v.x, s.v.y), 0.55 if s.v.y > 0.0 else -0.55)
		s.node.scale = Vector3.ONE * maxf(0.02, grow)
		s.node.get_child(0).rotation.x = -s.a
		s.sp -= delta
		if s.sp <= 0.0:
			s.sp = 0.09
			g.fx.burst(Vector3(s.pos.x, 0.12, s.pos.y), Color(1.0, 0.45, 0.1) if evo else Color(1.0, 0.82, 0.5), 2, 2.6, 0.2, 0.3, 3.0, "fx_spark", true)
		for z in g.enemies:
			if z.dead or z.pos.distance_to(s.pos) > r + z.r or _clock < s.hit.get(z.id, 0.0):
				continue
			s.hit[z.id] = _clock + 0.5
			g.fx.impact(Vector3(z.pos.x, 1.1, z.pos.y), Color(1.0, 0.6, 0.25))
			g._hit(z, dmg, s.v * 5.0, true)
			if evo and g.hp > 0.0:
				g.hp = minf(g.max_hp, g.hp + g.max_hp * 0.0025)
	for s in saws:
		if s.t >= life:
			s.node.queue_free()
	saws = saws.filter(func(s): return s.t < life)


## Disco dentado de acero, de canto. El evolucionado va al rojo vivo y deja estela.
func _saw_node(evo: bool, r: float) -> Node3D:
	if _disc == null:
		_steel = StandardMaterial3D.new()
		_steel.albedo_color = Color(0.72, 0.76, 0.84)
		_steel.metallic = 0.35
		_steel.roughness = 0.35
		_steel.rim_enabled = true
		_steel.rim = 0.5
		_hot = _steel.duplicate()
		_hot.albedo_color = Color(0.5, 0.12, 0.06)
		_hot.emission_enabled = true
		_hot.emission = Color(1.0, 0.3, 0.05)
		_hot.emission_energy_multiplier = 1.3
		_disc = _saw_mesh()
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _disc
	mi.material_override = _hot if evo else _steel
	mi.scale = Vector3.ONE * r
	n.add_child(mi)
	g.add_child(n)
	g.fx.trail(n, Vector3(0, -r * 0.5, 0), 10, 0.3, Color(1.0, 0.85, 0.5), Color(1.0, 0.3, 0.05) if evo else Color(0.6, 0.66, 0.8), 1.6, 0.0)
	return n


static func _saw_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var teeth := 12
	var ring: Array = []
	for i in range(teeth):
		# cada diente: base, punta adelantada y caida
		for q in [[0.0, 0.8], [0.62, 1.06], [0.7, 0.8]]:
			var a: float = TAU * (i + q[0]) / teeth
			ring.append(Vector3(0, cos(a) * q[1], sin(a) * q[1]))
	var m := ring.size()
	for sg in [1.0, -1.0]:
		var c := Vector3(0.1 * sg, 0, 0)
		var inner: Array = ring.map(func(p): return Vector3(0.085 * sg, p.y * 0.55, p.z * 0.55))
		for i in range(m):
			var j := (i + 1) % m
			for t in [[c, inner[i], inner[j], 0.0], [inner[i], ring[i], ring[j], 1.0], [inner[i], ring[j], inner[j], 1.0]]:
				var nr: Vector3 = ((t[1] - t[0]) as Vector3).cross(t[2] - t[0]).normalized()
				var v: Array = [t[0], t[1], t[2]]
				if nr.x * sg < 0.0:
					v = [t[0], t[2], t[1]]
					nr = -nr
				for p in [v[0], v[2], v[1]]:
					st.set_normal(nr)
					st.add_vertex(p)
	return st.commit()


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
