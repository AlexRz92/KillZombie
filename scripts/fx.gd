extends Node3D
## Efectos visuales 3D: cortes, anillos, brillos, rayos, particulas y numeros de dano.

const SPR := "res://assets/sprites/"

var items: Array = []   # {node, t, dur, kind, ...}
var _tex := {}
var _quad_mesh: QuadMesh
var labels: Array = []
var font: Font


func _ready() -> void:
	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2.ONE
	font = load("res://assets/fonts/LilitaOne-Regular.ttf")


func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load(SPR + n + ".png")
	return _tex[n]


func mat(t: String, color: Color, additive := true, billboard := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex(t)
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m


## Cuadrado plano sobre el suelo.
func flat(t: String, pos: Vector3, size: float, color: Color, additive := true, rot := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.material_override = mat(t, color, additive)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.basis = Basis(Vector3.UP, rot) * Basis(Vector3.RIGHT, -PI / 2.0)
	mi.scale = Vector3(size, size, size)
	add_child(mi)
	return mi


func billboard(t: String, pos: Vector3, size: float, color: Color, additive := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.material_override = mat(t, color, additive, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3(size, size, size)
	add_child(mi)
	return mi


func add(node: Node3D, dur: float, kind: String, extra := {}) -> Dictionary:
	var e := {"node": node, "t": 0.0, "dur": dur, "kind": kind, "base": node.scale, "col": Color.WHITE}
	if node is MeshInstance3D and node.material_override:
		e.col = node.material_override.albedo_color
	e.merge(extra)
	items.append(e)
	return e


# ------------------------------------------------------------------ EFECTOS CONCRETOS

func slash(pos: Vector2, ang: float, rng: float, color: Color, full: bool) -> void:
	var n := 3 if full else 1
	for i in range(n):
		var a := ang + TAU * i / n
		var size := rng * 2.3
		var mi := flat("fx_slash", Vector3(pos.x, 1.0, pos.y), size, Color(color, 0.95), true, -a)
		# el centro de giro del dibujo esta a 1/8 del borde izquierdo
		var off := Vector2.RIGHT.rotated(a) * size * 0.375
		mi.position += Vector3(off.x, 0, off.y)
		add(mi, 0.24, "slash", {"spin": 1.6 if full else 0.6, "center": Vector3(pos.x, 1.0, pos.y), "ang": a, "size": size})


func ring(t: String, pos: Vector2, r: float, color: Color, dur := 0.45, grow := true) -> void:
	var mi := flat(t, Vector3(pos.x, 0.08, pos.y), r * 2.0, color)
	add(mi, dur, "ring_grow" if grow else "ring")


func glow(pos: Vector3, size: float, color: Color, dur := 0.35) -> void:
	var mi := billboard("fx_glow", pos, size, color)
	add(mi, dur, "glow")


func warn(pos: Vector2, r: float, dur: float) -> Dictionary:
	var mi := flat("fx_warn", Vector3(pos.x, 0.06, pos.y), r * 2.0, Color(1, 0.2, 0.15, 0.9), false)
	var inner := flat("fx_glow", Vector3(pos.x, 0.05, pos.y), 0.1, Color(1, 0.15, 0.1, 0.5))
	add(inner, dur, "warn_fill", {"r": r})
	return add(mi, dur, "warn")


func line_warn(pos: Vector2, dir: Vector2, length: float, dur: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, 0.02, 2.2)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 0.15, 0.1, 0.35)
	mi.material_override = m
	var c := pos + dir * length / 2.0
	mi.position = Vector3(c.x, 0.05, c.y)
	mi.rotation.y = -dir.angle()
	add_child(mi)
	add(mi, dur, "pulse")


func bolt(a: Vector3, b: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	var dir := b - a
	var perp := Vector3(-dir.z, 0, dir.x).normalized()
	for i in range(9):
		var p := a.lerp(b, i / 8.0)
		if i > 0 and i < 8:
			p += perp * randf_range(-0.5, 0.5) + Vector3(0, randf_range(-0.2, 0.2), 0)
		pts.append(p)
	for w in [0.35, 0.12]:
		for i in range(pts.size() - 1):
			var p0: Vector3 = pts[i]
			var p1: Vector3 = pts[i + 1]
			var s: Vector3 = Vector3(-(p1 - p0).z, 0, (p1 - p0).x).normalized() * float(w)
			st.add_vertex(p0 - s); st.add_vertex(p0 + s); st.add_vertex(p1 + s)
			st.add_vertex(p0 - s); st.add_vertex(p1 + s); st.add_vertex(p1 - s)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.75, 0.9, 1.0, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	add(mi, 0.25, "fade")
	glow(b, 2.2, Color(0.6, 0.85, 1.0, 0.9), 0.3)


## Rafaga de particulas (humo, chispas, fuego...).
func burst(pos: Vector3, color: Color, amount := 12, speed := 3.0, size := 0.6, life := 0.6, gravity := 0.0, t := "fx_puff", additive := false) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.damping_min = speed * 0.8
	p.damping_max = speed * 1.2
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color, 0.0))
	p.color_ramp = grad
	var qm := QuadMesh.new()
	var m := mat(t, Color.WHITE, additive, true)
	m.vertex_color_use_as_albedo = true
	qm.material = m
	p.mesh = qm
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.emitting = true
	add(p, life + 0.2, "none")


func death(pos: Vector2, color := Color(0.65, 0.85, 0.55)) -> void:
	burst(Vector3(pos.x, 0.7, pos.y), Color(color, 0.7), 7, 2.5, 0.45, 0.5, 0.5)
	burst(Vector3(pos.x, 1.0, pos.y), Color(1, 0.95, 0.7), 5, 5.0, 0.25, 0.25, 0.0, "fx_spark", true)


func explosion(pos: Vector2, r: float) -> void:
	var p3 := Vector3(pos.x, 0.5, pos.y)
	glow(p3 + Vector3(0, 0.6, 0), r * 3.2, Color(1.0, 0.55, 0.15, 1.0), 0.4)
	ring("fx_shock", pos, r, Color(1, 0.7, 0.4, 1), 0.4)
	burst(p3, Color(1.0, 0.6, 0.2), 16, r * 3.0, r * 0.9, 0.5, 2.0, "fx_glow", true)
	burst(p3, Color(0.35, 0.3, 0.3, 0.75), 10, r * 2.0, r * 0.7, 0.8, 1.5)
	var sc := flat("fx_shadow", Vector3(pos.x, 0.03, pos.y), r * 2.2, Color(0.1, 0.05, 0.0, 0.55), false)
	add(sc, 2.0, "fade")


func number(pos: Vector3, text: String, color: Color, size := 1.0) -> void:
	if labels.size() > 45:
		return
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 64
	l.outline_size = 18
	l.outline_modulate = Color("#28181f")
	l.modulate = color
	l.pixel_size = 0.012 * size
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.render_priority = 5
	l.outline_render_priority = 4
	l.position = pos
	add_child(l)
	labels.append(l)
	add(l, 0.75, "number", {"vx": randf_range(-0.8, 0.8), "p0": pos, "size": size})


# ------------------------------------------------------------------ ACTUALIZACION

func _process(delta: float) -> void:
	for e in items:
		e.t += delta
		var pr: float = clampf(e.t / e.dur, 0.0, 1.0)
		var n: Node3D = e.node
		match e.kind:
			"slash":
				var a: float = e.ang + (pr - 0.4) * e.spin
				var size: float = e.size * (0.85 + 0.25 * pr)
				var off := Vector2.RIGHT.rotated(a) * size * 0.375
				n.position = e.center + Vector3(off.x, 0, off.y)
				n.basis = Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, -PI / 2.0)
				n.scale = Vector3(size, size, size)
				_alpha(n, e.col, 1.0 - pr * pr)
			"ring_grow":
				var k := 0.25 + 0.75 * (1.0 - pow(1.0 - pr, 2.0))
				n.scale = e.base * k
				_alpha(n, e.col, 1.0 - pr)
			"ring", "fade":
				_alpha(n, e.col, 1.0 - pr)
			"glow":
				n.scale = e.base * (0.6 + 0.5 * pr)
				_alpha(n, e.col, 1.0 - pr)
			"warn":
				_alpha(n, e.col, 0.5 + 0.5 * absf(sin(e.t * 12.0)))
			"warn_fill":
				var s: float = e.r * 2.6 * pr
				n.scale = Vector3(s, s, s)
			"pulse":
				_alpha(n, e.col, 0.5 + 0.5 * absf(sin(e.t * 10.0)))
			"number":
				var l := n as Label3D
				var pop := 1.0 + (0.5 * (1.0 - pr * 6.0) if pr < 0.16 else 0.0)
				l.pixel_size = 0.012 * e.size * pop
				l.position = e.p0 + Vector3(e.vx * pr, 1.4 * pr - 0.6 * pr * pr, 0)
				var c: Color = l.modulate
				c.a = 1.0 - maxf(0.0, pr - 0.6) / 0.4
				l.modulate = c
				l.outline_modulate.a = c.a
	var alive: Array = []
	for e in items:
		if e.t < e.dur:
			alive.append(e)
		else:
			if e.node is Label3D:
				labels.erase(e.node)
			e.node.queue_free()
	items = alive


func _alpha(n: Node3D, col: Color, a: float) -> void:
	if n is MeshInstance3D and n.material_override is StandardMaterial3D:
		n.material_override.albedo_color = Color(col, col.a * a)
