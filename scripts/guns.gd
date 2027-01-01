extends RefCounted
## Armas de fuego del Pistolero. La rareza del arma cambia el modelo y tambien la forma de disparar:
## pistola, dos pistolas, escopeta y rifle. Todo sale de la boca del cañon.

const Data = preload("res://scripts/data.gd")

var g                 # la partida (game.gd)
var kind := 0         # 0 pistola, 1 dos pistolas, 2 escopeta, 3 rifle, 4 ballesta


func setup(game) -> void:
	g = game
	var w = Save.weapon_item()
	kind = 0 if w == null else (4 if w.type == "ballesta" else clampi(int(w.r), 0, 3))


## Boca del cañon que lleva en la mano `i` (0 derecha, 1 izquierda), en este instante.
static func muzzle(c: Dictionary, i := 0) -> Vector3:
	var ws: Array = c.get("weapons", [])
	if ws.is_empty() or not (ws[0] as Node3D).is_inside_tree():
		return c.root.position + Vector3(0, 1.3, 0)
	var w: Node3D = ws[mini(i, ws.size() - 1)]
	if not w.has_meta("muzzle"):
		var b := Models.local_bounds(w)
		w.set_meta("muzzle", Vector3(b.get_center().x, b.end.y * 0.5, b.end.z))
	return w.global_transform * (w.get_meta("muzzle") as Vector3)


## Bala trazadora: punta brillante y estela.
func bullet(col: Color, size := 1.0, width := 0.17) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _slug()
	mi.material_override = g.fx._flat_mat(col.lightened(0.3))
	mi.scale = Vector3.ONE * size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	g.add_child(n)
	g.fx.trail(n, Vector3.ZERO, 7, width * size, col.lightened(0.45), col, 1.8, 0.0)
	return n


static var _mesh: CapsuleMesh

static func _slug() -> Mesh:
	if _mesh == null:
		_mesh = CapsuleMesh.new()
		_mesh.radius = 0.075
		_mesh.height = 0.55
		_mesh.radial_segments = 8
		_mesh.rings = 2
	return _mesh


## Fogonazo, humo y casquillo.
func flash(p: Vector3, d: Vector2, size := 1.0, shell := true) -> void:
	var v := Vector3(d.x, 0, d.y)
	g.fx.spark(p + v * 0.15, 1.5 * size, Color(1.0, 0.82, 0.4), 0.07, 5.0)
	g.fx.spark(p + v * 0.55 * size, 0.9 * size, Color(1.0, 0.6, 0.2), 0.06, 3.0)
	g.fx.burst(p + v * 0.3, Color(0.75, 0.72, 0.7, 0.4), 2, 0.9, 0.34 * size, 0.45, 1.4)
	if shell and not g.sim_mode:
		_shell(p - v * 0.55, d)


func _shell(p: Vector3, d: Vector2) -> void:
	var n: Node3D = Models.prop("guns/Bullet.gltf", false, Color(1.0, 0.82, 0.5))
	n.scale = Vector3.ONE * 0.75
	g.add_child(n)
	var side := d.orthogonal() * -1.0
	var st := {"t": 0.0, "v": Vector3(side.x, 0, side.y) * randf_range(1.8, 2.8) + Vector3(0, randf_range(2.6, 3.6), 0), "b": false}
	n.position = p
	g.powers.movers.append(func(delta):
		st.t += delta
		st.v.y -= 13.0 * delta
		n.position += st.v * delta
		n.rotation += Vector3(14, 6, 9) * delta * (0.25 if st.b else 1.0)
		if n.position.y < 0.08:
			n.position.y = 0.08
			st.v = Vector3(st.v.x * 0.5, 1.3 if not st.b else 0.0, st.v.z * 0.5)
			st.b = true
		if st.t < 0.9:
			return true
		n.queue_free()
		return false)


func shoot(from: Vector3, d: Vector2, dmg: float, pierce: int, spd := 30.0, life := 0.5, col := Color(1.0, 0.8, 0.35), size := 1.0, kb := 3.0) -> void:
	var n := bullet(col, size)
	n.position = from
	g.shots.append({"k": "bullet", "node": n, "pos": Vector2(from.x, from.z), "vel": d * spd, "life": life,
		"dmg": dmg, "pierce": pierce, "hit": {}, "y": from.y, "kb": kb, "col": col})


## Ataque basico. El daño total es parecido en las cuatro; lo que cambia es como se reparte.
func attack(lv: int, mult: float) -> bool:
	var reach: float = g.style.range * [1.0, 0.95, 0.72, 1.15, 1.1][kind]
	var t = g._nearest(g.pos, reach)
	if t == null:
		return false
	g._aim(t.pos - g.pos)
	var n := 1 + int(lv >= 3) + int(lv >= 5)
	var pierce: int = g.style.pierce + int(lv >= 4)
	var dmg: float = g._dmg(13.0) * g.style.mult * mult
	match kind:
		0:
			_volley(0, n, dmg, pierce, 0.15)
		1:
			_volley(0, n, dmg * 0.56, pierce, 0.15)
			g.powers._later(0.1, func(): _volley(1, n, dmg * 0.56, pierce, 0.15))
		2:
			var p := muzzle(g.hero)
			var d := _dir(p)
			var k := 4 + 2 * n
			for i in range(k):
				var a := (i - (k - 1) / 2.0) * (0.72 / k) + randf_range(-0.03, 0.03)
				shoot(p, d.rotated(a), dmg * 0.34, maxi(1, pierce - 1), randf_range(25.0, 29.0), 0.34, Color(1.0, 0.66, 0.25), 0.8, 6.0)
			flash(p, d, 1.9)
			g.moves.push_v -= 2.2
			g.shake = maxf(g.shake, 0.22)
			Sfx.play("shotgun", -7.0)
		4:
			# virote pesado: pocos, lentos, y atraviesan media horda
			var p := muzzle(g.hero)
			var d := _dir(p)
			for i in range(n):
				var v := d.rotated((i - (n - 1) / 2.0) * 0.16)
				var b: Node3D = Models.prop("items/arrow_crossbow.gltf", false)
				b.scale = Vector3.ONE * 1.7
				g.add_child(b)
				b.position = p
				g.fx.trail(b, Vector3.ZERO, 9, 0.2, Color(1.0, 1.0, 0.9), g.style.fx, 1.8, 0.0)
				g.shots.append({"k": "bolt", "node": b, "pos": Vector2(p.x, p.z), "vel": v * 25.0, "life": 0.62,
					"dmg": dmg * 1.12, "pierce": pierce + 4, "hit": {}, "y": p.y, "kb": 5.0, "col": g.style.fx})
			g.fx.spark(p, 1.3, g.style.fx, 0.1, 3.0)
			g.moves.push_v -= 1.4
			Sfx.play("kunai", -4.0)
		3:
			for i in range(3):
				g.powers._later(0.005 + 0.065 * i, func(): _volley(0, n, dmg * 0.4, pierce + 1, 0.12, 36.0))
	return true


func _dir(p: Vector3) -> Vector2:
	# al enemigo mas cercano desde el cañon; si no queda ninguno, hacia donde mira
	var t = g._nearest(g.pos, g.style.range * 1.3)
	if t != null:
		var d: Vector2 = t.pos - Vector2(p.x, p.z)
		if d.length() > 0.8:
			return d.normalized()
	return Vector2(sin(g.facing), cos(g.facing))


func _volley(hand: int, n: int, dmg: float, pierce: int, spread: float, spd := 30.0) -> void:
	var p := muzzle(g.hero, hand)
	var d := _dir(p)
	for i in range(n):
		shoot(p, d.rotated((i - (n - 1) / 2.0) * spread), dmg, pierce, spd, 0.5, g.style.fx)
	flash(p, d, 1.15 if kind == 3 else 1.0)
	if hand == 1 or kind == 3:
		g.moves.push_v -= 1.0
	Sfx.play("gun", -9.0)
