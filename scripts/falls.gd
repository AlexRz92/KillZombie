extends RefCounted
## Como cae cada enemigo: sale volando, pierde la cabeza, se desarma en huesos o se hace trizas si estaba congelado.
## Tambien el final de los jefes: camara lenta, grietas de luz y estallido de su elemento.

const Data = preload("res://scripts/data.gd")
const Muzzle = preload("res://scripts/muzzle.gd")
const BONY := ["skeleton", "brute", "spitter", "archer"]
const TOPS := ["Head", "Hat", "Helmet", "Visor", "Glasses", "Goggles", "Hood", "Crown", "Eyes", "Jaw", "Skull"]
const MAX_BITS := 16
const BOSS_T := 0.8           # segundos de juego que dura el final de un jefe (a camara lenta son casi tres)

var g
var bits: Array = []          # trozos sueltos: {n, v, w, t}
var finale := {}              # {z, c, t, next, kind, col, done}


func setup(game) -> void:
	g = game


## Estilo de la caida. d = entrada de g.dying; z = enemigo recien muerto.
func drop(d: Dictionary, z: Dictionary) -> void:
	if z.boss or g.warm:
		return
	var c: Dictionary = z.c
	if z.slow > 0.0 and z.get("tint", Models.freeze_mat) == Models.freeze_mat:
		_shatter(d, z)
		return
	if z.m in ["skel", "warrior", "smage"] or z.kind in BONY:
		if randf() < 0.6:
			_bones(d, z)
			return
	var push: Vector2 = z.kb
	var over := clampf(-z.hp / maxf(z.maxhp, 1.0), 0.0, 1.5)
	if push.length() < 2.0 and over < 0.25:
		return
	var dir: Vector2 = push.normalized() if push.length() > 0.5 else (z.pos - g.pos).normalized()
	var up := 4.2 + 3.2 * over + randf() * 1.6
	var air := 2.0 * up / 22.0
	d["v"] = Vector3(dir.x, 0, dir.y) * (3.2 + minf(push.length(), 14.0) * 0.38 + 2.5 * over) + Vector3(0, up, 0)
	d["air"] = air
	d["turns"] = (1.0 if up > 5.6 else 0.0) * (1.0 if randf() < 0.5 else -1.0)
	d["land"] = false
	c.root.rotation.y = atan2(-dir.x, -dir.y)
	if over > 0.3 and randf() < 0.5 and c.has("skel") and bits.size() < MAX_BITS:
		_behead(d, z, dir)


## Vuela, rebota y se arrastra un poco.
func step(d: Dictionary, delta: float) -> void:
	if not d.has("v"):
		return
	var c: Dictionary = d.c
	var v: Vector3 = d.v
	var r: Node3D = c.root
	r.position += v * delta
	if not d.land:
		v.y -= 22.0 * delta
		var k := clampf(d.t / d.air, 0.0, 1.0)
		if d.turns != 0.0:
			# gira sobre su cintura, no sobre los pies
			var a: float = TAU * d.turns * k
			c.model.rotation.x = a
			c.model.position = Vector3(0, 1.0 - cos(a), -sin(a)) * 1.0
		if r.position.y <= 0.0 and v.y < 0.0:
			r.position.y = 0.0
			c.model.rotation.x = 0.0
			c.model.position = Vector3.ZERO
			d.land = true
			v.y = 0.0
			g.fx.burst(Vector3(r.position.x, 0.15, r.position.z), Color(0.7, 0.64, 0.54, 0.6), 5, 2.2, 0.6, 0.45, 0.2)
	else:
		v = v.move_toward(Vector3.ZERO, 16.0 * delta)
		r.position.y = 0.0
	d.v = v


func clear(d: Dictionary) -> void:
	var c: Dictionary = d.c
	c.model.rotation = Vector3.ZERO
	c.model.position = Vector3.ZERO
	c.model.visible = true
	for mi in d.get("hid", []):
		mi.visible = true


func _bit(n: Node3D, p: Vector3, v: Vector3, life := 1.5) -> void:
	n.position = p
	g.add_child(n)
	bits.append({"n": n, "v": v, "w": Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9)), "t": life, "s": n.scale})


func _behead(d: Dictionary, z: Dictionary, dir: Vector2) -> void:
	var c: Dictionary = z.c
	var hid: Array = []
	var node := Node3D.new()
	var s: float = c.model.scale.x
	for mi in c.meshes:
		if not mi.visible or mi.mesh == null:
			continue
		var top := false
		for k in TOPS:
			if String(mi.name).ends_with("_" + k):
				top = true
		if not top:
			continue
		hid.append(mi)
		mi.visible = false
		if mi.skin == null:
			continue        # lo que cuelga del hueso ya se va con la cabeza oculta
		var q := MeshInstance3D.new()
		q.mesh = mi.mesh
		for i in range(mi.mesh.get_surface_count()):
			q.set_surface_override_material(i, mi.get_surface_override_material(i))
		q.position = Vector3(0, -1.62, 0)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(q)
	if node.get_child_count() == 0:
		for mi in hid:
			mi.visible = true
		node.free()
		return
	d["hid"] = hid
	node.scale = Vector3.ONE * s
	node.rotation.y = c.root.rotation.y
	_bit(node, Vector3(z.pos.x, 1.62 * s, z.pos.y), Vector3(dir.x * 4.5, 8.5 + randf() * 2.0, dir.y * 4.5), 1.9)
	g.fx.burst(Vector3(z.pos.x, 1.4 * s, z.pos.y), Color(0.2, 0.28, 0.12, 0.85), 7, 3.4, 0.45, 0.5, -6.0)


func _bones(d: Dictionary, z: Dictionary) -> void:
	z.c.model.visible = false
	d["t"] = 1.1
	var p := Vector3(z.pos.x, 0.9, z.pos.y)
	g.fx.debris(p, Color(0.86, 0.83, 0.72), 9, 7.0)
	g.fx.burst(p, Color(0.8, 0.78, 0.68, 0.6), 6, 2.6, 0.7, 0.5, 0.2)
	if bits.size() < MAX_BITS:
		var k: Vector2 = z.kb.limit_length(6.0) * 0.6
		for q in [["halloween/skull.gltf", 0.95, 1.5], ["halloween/bone_A.gltf", 1.0, 0.9]]:
			var n: Node3D = Node3D.new()
			var m: Node3D = Models.prop(q[0], false)
			m.scale = Vector3.ONE * q[1]
			n.add_child(m)
			_bit(n, Vector3(z.pos.x, q[2], z.pos.y), Vector3(k.x + randf_range(-2, 2), randf_range(5.5, 8.5), k.y + randf_range(-2, 2)))


func _shatter(d: Dictionary, z: Dictionary) -> void:
	z.c.model.visible = false
	d["t"] = 1.1
	var p := Vector3(z.pos.x, 1.0, z.pos.y)
	g.fx.debris(p, Color(0.62, 0.86, 1.0), 14, 9.0)
	g.fx.burst(p, Color(0.8, 0.95, 1.0), 12, 6.0, 0.26, 0.45, -8.0, "fx_spark", true)
	g.fx.burst(p, Color(0.75, 0.9, 1.0, 0.5), 5, 1.6, 1.0, 0.6, 0.3)
	Sfx.play("frost", -12.0)


func update(delta: float) -> void:
	for b in bits:
		b.t -= delta
		b.v.y -= 22.0 * delta
		b.n.position += b.v * delta
		b.n.rotation += b.w * delta
		if b.n.position.y < 0.25 and b.v.y < 0.0:
			b.n.position.y = 0.25
			b.v = Vector3(b.v.x * 0.55, -b.v.y * 0.42, b.v.z * 0.55)
			b.w *= 0.5
			if b.v.y < 1.2:
				b.v.y = 0.0
				b.w = Vector3.ZERO
		if b.t < 0.3:
			b.n.scale = b.s * maxf(0.01, b.t / 0.3)
		if b.t <= 0.0:
			b.n.queue_free()
	bits = bits.filter(func(b): return b.t > 0.0)
	if not finale.is_empty():
		_finale(delta)


# ------------------------------------------------------------------ FINAL DE JEFE

static func element(id: String) -> String:
	if id in ["hielo"]:
		return "ice"
	if id in ["automata"]:
		return "machine"
	if id in ["magma", "demon", "caballero", "pharaoh"]:
		return "fire"
	if id in ["lich", "wraith", "vampiro", "necro", "golem", "bones", "engendro"]:
		return "soul"
	return "earth"


## Arranca el final: la partida se frena, la camara se acerca y la horda cae con su amo.
func boss_end(z: Dictionary) -> void:
	var b: Dictionary = Data.BOSSES[z.def]
	finale = {"z": z, "c": z.c, "t": 0.0, "next": 0.0, "n": 0, "kind": element(b.id), "col": b.color, "done": false}
	g.hurt_cd = 3.0
	if g.sim_mode or g.warm:
		_burst()
		return
	g._slow(0.3)
	g.fx.spark(Vector3(z.pos.x, 2.4, z.pos.y), 7.0, Color.WHITE, 0.2, 6.0)
	g.fx.ring(z.pos, 6.0, b.color, 0.5, 0.06, 0.2)
	Sfx.play("boss_die", 2.0)


func _finale(delta: float) -> void:
	var f := finale
	var z: Dictionary = f.z
	f.t += delta
	g.hurt_cd = maxf(g.hurt_cd, 0.5)
	if f.done:
		if f.t > BOSS_T + 0.45:
			finale = {}
		return
	f.next -= delta
	if f.next <= 0.0:
		f.next = lerpf(0.16, 0.05, f.t / BOSS_T)
		f.n += 1
		# grietas de luz que le salen del cuerpo
		var a := randf() * TAU
		var o := Vector3(cos(a) * z.r * 0.5, randf_range(0.8, 3.0), sin(a) * z.r * 0.5)
		var at := Vector3(z.pos.x, 0, z.pos.y) + o
		var col: Color = f.col
		g.fx.beam(at, at + (Vector3(o.x, 0.5, o.z)).normalized() * randf_range(3.0, 5.5), 0.14, col.lightened(0.4), 0.22)
		g.fx.spark(at, 1.9, col.lightened(0.3), 0.14, 4.0)
		g.shake = maxf(g.shake, 0.4 + f.t * 0.6)
		f.c.model.position.x = randf_range(-0.1, 0.1)
		if f.n % 3 == 0:
			Sfx.play("hit", -6.0 + 4.0 * f.t)
		if f.n % 2 == 0:
			Models.set_overlay(f.c.meshes, Models.boss_flash_mat)
		else:
			Models.set_overlay(f.c.meshes, null)
	if f.t >= BOSS_T:
		_burst()


func _burst() -> void:
	var f := finale
	var z: Dictionary = f.z
	var p: Vector2 = z.pos
	var v3 := Vector3(p.x, 1.4, p.y)
	f.done = true
	f.t = BOSS_T
	f.c.model.visible = false
	if f.c.has("shadow"):
		f.c.shadow.visible = false
	Engine.time_scale = 1.0
	g.shake = 2.6
	Sfx.buzz(260)
	Sfx.play("boom", 2.0)
	Sfx.music.pitch_scale = 1.0
	var col: Color = f.col
	g.fx.pillar(p, 1.7, col, 16.0, 0.9)
	g.fx.ring(p, 11.0, col, 0.8, 0.07, 0.25)
	match f.kind:
		"ice":
			g.fx.frost_nova(p, 8.0)
			for i in range(3):
				g.fx.debris(v3 + Vector3(0, i, 0), Color(0.62, 0.86, 1.0), 16, 13.0)
			Sfx.play("frost")
		"fire":
			g.fx.explosion(p, 6.0)
			for i in range(6):
				g.fx.blast(p + Vector2.RIGHT.rotated(TAU * i / 6.0) * 3.6, 2.2, Color(1.0, 0.78, 0.25), Color(0.95, 0.3, 0.03))
		"machine":
			g.fx.explosion(p, 5.5)
			for i in range(3):
				g.fx.debris(v3, Color(0.45, 0.36, 0.3), 14, 14.0)
			g.fx.burst(v3, Color(1.0, 0.85, 0.4), 30, 11.0, 0.26, 0.9, -14.0, "fx_spark", true)
		"soul":
			g.fx.blast(p, 5.0, col.lightened(0.6), col)
			g.fx.burst(v3, col.lightened(0.3), 34, 4.5, 0.9, 1.5, 4.0, "fx_glow", true)
			g.fx.debris(v3, Color(0.86, 0.83, 0.72), 18, 12.0)
		_:
			g.fx.explosion(p, 5.0)
			g.fx.debris(v3, Color(0.42, 0.34, 0.26), 22, 13.0)
	# la horda cae con su amo
	for o in g.enemies.duplicate():
		if not o.dead and not o.boss and o.pos.distance_to(p) < 17.0:
			o.kb = (o.pos - p).normalized() * 11.0
			o.hp = -o.maxhp * 0.6
			g._kill(o)
	g._boss_reward(z)
