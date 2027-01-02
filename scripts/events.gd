extends RefCounted
## Sucesos de la partida: cofre maldito, mercader, altar y emboscada. Salen entre jefe y jefe.
## Todo se hace caminando: se toca con los pies, sin botones.

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const WHEN := [3, 6, 10, 14, 18]
const KINDS := ["cofre", "mercader", "altar", "emboscada"]

var g
var cur := {}                # {k, pos, node, t, ...}
var last := ""
var done_wave := 0
var arrow: Control
var buff := {}               # {k, t}
var force := ""              # para las pruebas


func setup(game) -> void:
	g = game
	if g.warm or g.sim_mode or g.trial != "":
		return
	arrow = Control.new()
	arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.draw.connect(_draw_arrow)
	g.hud.add_child(arrow)


var near_secret := false
var told := false


## Al acercarse a la camara secreta sale un aviso y la flecha señala hacia ella.
func _hint() -> void:
	var was := near_secret
	near_secret = g.world.secret.x < 9000 and g.pos.distance_to(Vector2(g.world.secret) * 16.0 + Vector2(8, 11)) < 34.0
	if near_secret and not told and not g.sim_mode and g.boss == null:
		told = true
		g._banner("ALGO BRILLA CERCA…", Color("#ffe27a"))
		Sfx.play("holy", -8.0)
	if arrow != null and (near_secret or was or not g.missions.idle()):
		arrow.queue_redraw()


func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func update(delta: float) -> void:
	if g.trial != "" or g.warm:
		return
	_buff(delta)
	_hint()
	if cur.is_empty():
		var w: int = g.wave
		var due: bool = WHEN.has(w) or (w > 20 and w % 4 == 2)
		if due and w != done_wave and g.missions.idle() and g.wave_state == "active" and g.wave_t > 4.0 and g.boss == null:
			done_wave = w
			var opts := KINDS.filter(func(k): return k != last)
			if g.sim_mode:
				opts = ["emboscada", "cofre"]
			_start(force if force != "" else opts[randi() % opts.size()])
		return
	cur.t += delta
	match cur.k:
		"cofre": _chest(delta)
		"mercader": _shop(delta)
		"altar": _altar(delta)
	if arrow != null:
		arrow.queue_redraw()


func _start(k: String) -> void:
	last = k
	var dir: Vector2 = Vector2.RIGHT.rotated(randf() * TAU)
	var p: Vector2 = g.world.push_out(g.pos + Vector2(dir.x * 6.5, dir.y * 7.0), 2.2)
	match k:
		"emboscada":
			_ambush()
			return
		"cofre":
			var n: Node3D = Models.prop("dungeon/chest_large_gold.gltf", true)
			n.scale = Vector3.ONE * 1.25
			cur = {"k": k, "pos": p, "node": n, "t": 0.0, "state": "wait", "foes": [], "col": Color(0.9, 0.15, 0.35)}
			_aura(n, cur.col)
			g._banner("COFRE MALDITO", Color("#ff5a7a"))
		"mercader":
			_make_shop(p)
			g._banner("MERCADER", Color("#ffd35a"))
		"altar":
			var n := Node3D.new()
			var s: Node3D = Models.prop("halloween/shrine_candles.gltf", true)
			s.scale = Vector3.ONE * 1.2
			n.add_child(s)
			cur = {"k": k, "pos": p, "node": n, "t": 0.0, "kind": ["furia", "escudo", "codicia"][randi() % 3], "col": Color(0.5, 0.8, 1.0)}
			cur.col = {"furia": Color(1.0, 0.35, 0.15), "escudo": Color(0.4, 0.75, 1.0), "codicia": Color(1.0, 0.82, 0.25)}[cur.kind]
			_aura(n, cur.col)
			_tag(n, {"furia": "ALTAR DE FURIA", "escudo": "ALTAR DE HIERRO", "codicia": "ALTAR DE CODICIA"}[cur.kind], 2.6, cur.col.lightened(0.3))
			g._banner("UN ALTAR HA DESPERTADO", cur.col.lightened(0.3))
	g.add_child(cur.node)
	cur.node.position = _v3(p)
	g.fx.pillar(p, 1.0, cur.col, 12.0, 0.9)
	g.fx.ring(p, 3.5, cur.col, 0.6, 0.08, 0.25)
	Sfx.play("epic", -6.0)


func _aura(n: Node3D, col: Color) -> void:
	var a: MeshInstance3D = g.fx.flat("fx_aura", Vector3.ZERO, 5.2, Color(col, 0.8), true)
	a.reparent(n, false)
	a.position = Vector3(0, 0.05, 0)
	a.scale = Vector3.ONE / n.scale.x * 1.0
	var em: CPUParticles3D = g.fx.emitter(col, 14, 1.3, 0.3, 1.8)
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = 1.2
	n.add_child(em)
	n.set_meta("aura", a)


func _tag(n: Node3D, text: String, y: float, col: Color, size := 40) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UI.font()
	l.font_size = size
	l.outline_size = 14
	l.outline_modulate = Color("#170a2c")
	l.modulate = col
	l.pixel_size = 0.016
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0, y, 0)
	n.add_child(l)
	return l


func _leave(sink := true) -> void:
	var n: Node3D = cur.get("node")
	cur = {}
	if arrow != null:
		arrow.queue_redraw()
	if n == null:
		return
	if not sink:
		n.queue_free()
		return
	var tw := n.create_tween()
	tw.tween_property(n, "scale", n.scale * 0.02, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(n.queue_free)


# ------------------------------------------------------------------ EMBOSCADA

func _ambush() -> void:
	g._banner("¡EMBOSCADA!", Color("#ff6a3a"))
	Sfx.play("roar", -2.0)
	var n := 10 + int(g.wave / 2)
	for i in range(n):
		if g.enemies.size() >= Data.MAX_ALIVE + 8:
			break
		var p: Vector2 = g.pos + Vector2.RIGHT.rotated(TAU * i / n) * 8.5
		g.fx.burst(_v3(p, 0.4), Color(0.4, 0.34, 0.3, 0.8), 5, 2.6, 1.0, 0.6, 0.5)
		var z: Dictionary = g._spawn(Data.pick_kind(g.wave_mix), p)
		z.xp *= 2
		z.speed *= 1.1


# ------------------------------------------------------------------ COFRE MALDITO

func _chest(_delta: float) -> void:
	var p: Vector2 = cur.pos
	if cur.state == "wait":
		if g.sim_mode or g.pos.distance_to(p) < 1.9:
			cur.state = "fight"
			g._banner("¡VENCE A LOS GUARDIANES!", Color("#ff5a7a"))
			Sfx.play("roar")
			g.shake = 1.0
			var kinds: Array = g.chapter.special.filter(func(k): return k not in ["bomber", "ghost", "bat"] and Data.SPECIALS[k][0] <= maxi(g.wave, 4))
			for i in range(4 + int(g.wave / 5)):
				var q: Vector2 = p + Vector2.RIGHT.rotated(TAU * i / 5.0) * 4.0
				g.fx.pillar(q, 0.6, cur.col, 7.0, 0.5)
				var z: Dictionary = g._spawn(kinds[randi() % kinds.size()], q)
				z.maxhp *= 2.6
				z.hp = z.maxhp
				z.dmg *= 1.15
				z["elite"] = true
				z.xp *= 3
				var ring: MeshInstance3D = g.fx.flat("fx_aura", Vector3.ZERO, 2.6, Color(cur.col, 0.9), true)
				ring.reparent(z.c.root, false)
				ring.position = Vector3(0, 0.06, 0)
				cur.foes.append([z, ring])
		elif cur.t > 45.0:
			_leave()
		return
	var left := 0
	for q in cur.foes:
		if not q[0].dead:
			left += 1
		elif is_instance_valid(q[1]):
			q[1].queue_free()
	if left > 0:
		return
	g.fx.explosion(p, 2.5, Color(1.0, 0.9, 0.5), Color(1.0, 0.7, 0.2))
	for i in range(10):
		g._pickup("coin", p + Vector2.RIGHT.rotated(TAU * i / 10.0) * randf_range(1.0, 2.4), 3)
	g._open_chest(p)
	_leave()


# ------------------------------------------------------------------ MERCADER

func _make_shop(p: Vector2) -> void:
	var n := Node3D.new()
	var who: Dictionary = Models.character({"model": "Engineer"}, true)
	who.root.position = Vector3(0, 0, -1.5)
	who.anim.play("Cheering" if who.anim.has_animation("Cheering") else "Idle_A")
	who.anim.queue("Idle_A")
	n.add_child(who.root)
	for q in [["dungeon/keg.gltf", -2.5, -1.7, 0.62], ["dungeon/crates_stacked.gltf", 2.5, -1.7, 0.66], ["halloween/post_lantern.gltf", -1.5, -2.1, 0.75]]:
		var m: Node3D = Models.prop(q[0], true)
		m.position = Vector3(q[1], 0, q[2])
		m.scale = Vector3.ONE * q[3]
		n.add_child(m)
	var base: int = 22 + 5 * int(g.wave)
	var deals := [["cura", "VIDA", base, "items/potion_large_red.gltf", 1.5, Color(1.0, 0.35, 0.4)], ["poder", "PODER", int(base * 1.7), "reaper/baculo_2.gltf", 0.8, Color(0.5, 0.85, 1.0)],
		["botin", "COFRE", int(base * 2.2), "dungeon/chest_gold.gltf", 0.8, Color(1.0, 0.82, 0.3)]]
	var list: Array = []
	for i in range(3):
		var d: Array = deals[i]
		var pad := Node3D.new()
		pad.position = Vector3((i - 1) * 2.5, 0, 1.3)
		n.add_child(pad)
		var ring: MeshInstance3D = g.fx.flat("fx_aura", Vector3.ZERO, 2.3, Color(d[5], 0.85), true)
		ring.reparent(pad, false)
		ring.position = Vector3(0, 0.05, 0)
		var it: Node3D = Models.prop(d[3], false)
		it.scale = Vector3.ONE * d[4]
		it.position = Vector3(0, 0.55, 0)
		pad.add_child(it)
		_tag(pad, d[1], 2.85, Color.WHITE, 34)
		var pr := _tag(pad, "%d oro" % d[2], 2.25, Color("#ffd84a"), 34)
		list.append({"id": d[0], "cost": d[2], "pos": p + Vector2(pad.position.x, pad.position.z), "pad": pad, "item": it, "price": pr, "hold": 0.0, "sold": false})
	cur = {"k": "mercader", "pos": p, "node": n, "t": 0.0, "deals": list, "col": Color(1.0, 0.82, 0.35)}


func _shop(delta: float) -> void:
	var near := false
	for d in cur.deals:
		if d.sold:
			continue
		d.item.rotation.y += delta * 1.6
		d.price.modulate = Color("#ffd84a") if g.run_gold >= d.cost else Color("#ff6a6a")
		if g.pos.distance_to(d.pos) < 0.95:
			near = true
			d.hold += delta
			d.pad.scale = Vector3.ONE * (1.0 + 0.15 * minf(1.0, d.hold / 0.45))
			if d.hold > 0.45 and g.run_gold >= d.cost:
				_buy(d)
		else:
			d.hold = 0.0
			d.pad.scale = Vector3.ONE
	if cur.t > 40.0 and not near or cur.deals.all(func(d): return d.sold):
		g.fx.burst(_v3(cur.pos, 1.0), Color(0.5, 0.45, 0.6, 0.8), 16, 3.0, 1.2, 0.7, 0.6)
		_leave(false)


func _buy(d: Dictionary) -> void:
	d.sold = true
	g.run_gold -= d.cost
	d.pad.queue_free()
	Sfx.play("coin")
	Sfx.play("upgrade")
	g.fx.pillar(d.pos, 0.7, Color(1.0, 0.85, 0.4), 7.0, 0.5)
	match d.id:
		"cura":
			g.hp = g.max_hp
			g.fx.number(_v3(g.pos, 3.0), "VIDA LLENA", Color("#4ade6a"), 1.1)
		"poder":
			g.xp = g.xp_next
		"botin":
			g._open_chest(d.pos)


# ------------------------------------------------------------------ ALTAR

func _altar(_delta: float) -> void:
	if g.pos.distance_to(cur.pos) < 2.0:
		buff = {"k": cur.kind, "t": 18.0}
		match cur.kind:
			"furia": g.dmg_mult *= 1.5
			"escudo": g.defense += 25.0
			"codicia":
				g.gold_mult *= 2.0
				g.xp_mult *= 1.6
		g._banner({"furia": "¡+50% DE DAÑO!", "escudo": "¡PIEL DE HIERRO!", "codicia": "¡ORO Y GEMAS DOBLES!"}[cur.kind], cur.col.lightened(0.3))
		g.fx.runes_burst(g.pos, 4.0, cur.col)
		g.fx.pillar(g.pos, 1.2, cur.col, 11.0, 0.7)
		Sfx.play("legend", -4.0)
		buff["em"] = g.fx.emitter(cur.col, 18, 0.8, 0.3, 2.2)
		g.hero.root.add_child(buff.em)
		_leave()
	elif cur.t > 35.0:
		_leave()


func _buff(delta: float) -> void:
	if buff.is_empty():
		return
	buff.t -= delta
	if buff.t > 0.0:
		return
	match buff.k:
		"furia": g.dmg_mult /= 1.5
		"escudo": g.defense -= 25.0
		"codicia":
			g.gold_mult /= 2.0
			g.xp_mult /= 1.6
	if is_instance_valid(buff.em):
		buff.em.queue_free()
	buff = {}


# ------------------------------------------------------------------ FLECHA

## Señala el suceso cuando queda fuera de la pantalla.
func _draw_arrow() -> void:
	if g.state != "play":
		return
	var who: Dictionary = cur if cur.has("pos") else (g.missions.cur if g.missions.cur.has("pos") else {})
	if who.is_empty() and near_secret:
		who = {"pos": Vector2(g.world.secret) * 16.0 + Vector2(8, 11), "col": Color(1.0, 0.82, 0.3)}
	if who.is_empty():
		return
	var vs := arrow.size
	var at: Vector2 = g.cam.unproject_position(_v3(who.pos, 1.0))
	var box := Rect2(Vector2(46, 190), vs - Vector2(92, 190 + 150))
	if box.has_point(at):
		return
	var c := box.get_center()
	var d := (at - c).normalized()
	var k := minf(box.size.x * 0.5 / maxf(absf(d.x), 0.001), box.size.y * 0.5 / maxf(absf(d.y), 0.001))
	var p := c + d * (k + sin(g.time * 6.0) * 5.0)
	var s := d.orthogonal()
	var col: Color = who.col
	arrow.draw_circle(p, 25.0, Color(0.08, 0.03, 0.15, 0.85))
	arrow.draw_arc(p, 25.0, 0, TAU, 32, col, 4.0, true)
	arrow.draw_colored_polygon(PackedVector2Array([p + d * 15.0, p - d * 9.0 + s * 11.0, p - d * 4.0, p - d * 9.0 - s * 11.0]), col.lightened(0.35))
