extends RefCounted
## Misiones dentro de la partida. En cada mapa salen tres, una por oleada señalada: rescatar, defender y cazar.
## Cumplir una por primera vez en un mapa da un huevo y su medalla; despues, oro.

const Data = preload("res://scripts/data.gd")
const Ev = preload("res://scripts/events.gd")
const WHEN := [5, 9, 13]
const KINDS := ["rescate", "defensa", "caza"]
const INFO := {
	"rescate": {"name": "Rescate", "icon": "u_lock", "goal": "¡LIBERA AL PRISIONERO!", "tip": "Quédate en el círculo", "col": Color(1.0, 0.82, 0.3)},
	"defensa": {"name": "Defensa", "icon": "s_barrier", "goal": "¡DEFIENDE EL CRISTAL!", "tip": "Que no lo rompan", "col": Color(0.35, 0.85, 1.0)},
	"caza": {"name": "Caza", "icon": "u_crown", "goal": "¡CAZA AL FUGITIVO!", "tip": "Lleva un botín", "col": Color(1.0, 0.4, 0.55)},
}

var g
var order: Array = []
var cur := {}
var last_wave := 0
var box: Control
var bar: ProgressBar
var txt: Label
var force := ""


func setup(game) -> void:
	g = game
	order = KINDS.duplicate()
	order.shuffle()
	# primero las que faltan en este mapa
	order.sort_custom(func(a, b): return int(_got(a)) < int(_got(b)))


func _got(k: String) -> bool:
	return (int(Save.missions[Save.chapter]) >> KINDS.find(k)) & 1 == 1


func idle() -> bool:
	return cur.is_empty()


func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func update(delta: float) -> void:
	if g.trial != "" or g.warm or g.endless or g.rules.kind != "":
		return
	if cur.is_empty():
		var i := WHEN.find(g.wave)
		if i >= 0 and g.wave != last_wave and g.wave_state == "active" and g.wave_t > 2.5 and g.boss == null and g.events.cur.is_empty():
			last_wave = g.wave
			_start(force if force != "" else order[i])
		return
	cur.t += delta
	match cur.k:
		"rescate": _rescue(delta)
		"defensa": _defend(delta)
		"caza": _hunt(delta)


func _start(k: String) -> void:
	var inf: Dictionary = INFO[k]
	var d := Vector2.RIGHT.rotated(randf() * TAU)
	var p: Vector2 = g.world.push_out(g.pos + Vector2(d.x * 7.0, d.y * 8.0), 2.4)
	cur = {"k": k, "pos": p, "t": 0.0, "col": inf.col, "v": 0.0, "node": Node3D.new()}
	g.add_child(cur.node)
	cur.node.position = _v3(p)
	match k:
		"rescate": _make_cage(cur.node)
		"defensa": _make_crystal(cur.node)
		"caza": _make_thief(p)
	g._banner(inf.goal, inf.col.lightened(0.25))
	Sfx.play("horn", -2.0)
	g.fx.pillar(p, 1.0, inf.col, 12.0, 0.9)
	if not g.sim_mode:
		_hud(inf)


## Cartel con el objetivo y su barra, debajo del marcador.
func _hud(inf: Dictionary) -> void:
	var UI = g.UI
	box = PanelContainer.new()
	var sb: StyleBoxFlat = UI.box(Color(0.06, 0.03, 0.13, 0.86), inf.col, 15, 3, 0)
	sb.set_content_margin_all(7)
	box.add_theme_stylebox_override("panel", sb)
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -150
	box.offset_right = 150
	box.offset_top = 118 + UI.safe_top(g)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.hud.add_child(box)
	var h: HBoxContainer = UI.hbox(8)
	box.add_child(h)
	h.add_child(UI.icon(inf.icon, 42))
	var v: VBoxContainer = UI.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	txt = UI.label(inf.tip, 16, Color.WHITE, 5)
	v.add_child(txt)
	bar = UI.bar("blue", 15)
	bar.max_value = 1.0
	v.add_child(bar)


func _show(v: float, s: String) -> void:
	if is_instance_valid(bar):
		bar.value = clampf(v, 0.0, 1.0)
		txt.text = s


func _end(win: bool) -> void:
	var k: String = cur.k
	var p: Vector2 = cur.pos
	var col: Color = cur.col
	var n: Node3D = cur.node
	cur = {}
	if is_instance_valid(box):
		box.queue_free()
	if not win:
		g._banner("MISIÓN FALLIDA", Color("#b8a8c8"))
		if is_instance_valid(n):
			n.queue_free()
		return
	var first := not _got(k)
	Save.missions[Save.chapter] = int(Save.missions[Save.chapter]) | (1 << KINDS.find(k))
	Save.goal.track("missions", 1)
	g.missions_n += 1
	var gold := int((26 + 6 * g.wave) * g.gold_mult)
	g.run_gold += gold
	if first:
		Save.eggs += 1
		g._banner("¡CUMPLIDA!  +1 HUEVO", Color("#8dff8d"))
	else:
		g._banner("¡CUMPLIDA!  +%d ORO" % gold, Color("#8dff8d"))
	Sfx.play("legend", -2.0)
	g.fx.runes_burst(p, 4.0, col)
	g.fx.burst(_v3(p, 1.2), Color(1.0, 0.85, 0.35), 24, 6.0, 0.35, 0.9, -5.0, "fx_spark", true)
	for i in range(8):
		g._pickup("gem", p + Vector2.RIGHT.rotated(TAU * i / 8.0) * 1.6, 4 + int(g.wave / 3))
	if is_instance_valid(n):
		var tw := n.create_tween()
		tw.tween_interval(1.6)
		tw.tween_property(n, "scale", Vector3.ONE * 0.02, 0.3)
		tw.tween_callback(n.queue_free)


# ------------------------------------------------------------------ RESCATE

func _make_cage(n: Node3D) -> void:
	var who: Dictionary = Models.character({"model": ["Rogue", "Engineer", "Druid", "Ranger"][randi() % 4], "hide": ["Backpack"]}, true)
	n.add_child(who.root)
	who.anim.play("Idle_B")
	cur["who"] = who
	var cage := Node3D.new()
	n.add_child(cage)
	cur["cage"] = cage
	var wood := Color(0.42, 0.28, 0.18)
	for i in range(8):
		var a := TAU * i / 8.0
		g.world._shape(cage, g.world._drum(0.08, 0.08, 2.9, 6), Color(0.36, 0.37, 0.42), Vector3(cos(a) * 1.15, 1.45, sin(a) * 1.15))
	for y in [0.1, 2.9]:
		g.world._shape(cage, g.world._drum(1.32, 1.32, 0.2, 12), wood, Vector3(0, y, 0))
	_circle(n, 3.0)


func _circle(n: Node3D, r: float) -> void:
	var a: MeshInstance3D = g.fx.flat("fx_aura", Vector3.ZERO, r * 2.1, Color(cur.col, 0.85), true)
	a.reparent(n, false)
	a.position = Vector3(0, 0.05, 0)
	cur["ring"] = a


func _rescue(delta: float) -> void:
	var inside: bool = g.pos.distance_to(cur.pos) < 3.0
	cur.v = clampf(cur.v + (delta / 6.0 if inside else -delta / 14.0), 0.0, 1.0)
	_show(cur.v, "Rompiendo la jaula…" if inside else "Entra en el círculo")
	cur.cage.position = Vector3(randf_range(-0.04, 0.04), 0, randf_range(-0.04, 0.04)) if inside else Vector3.ZERO
	if cur.v >= 1.0:
		cur.cage.queue_free()
		g.fx.debris(_v3(cur.pos, 1.2), Color(0.42, 0.3, 0.2), 16, 9.0)
		g.fx.debris(_v3(cur.pos, 1.2), Color(0.45, 0.46, 0.52), 10, 9.0)
		Sfx.play("shield", 0.0)
		cur.ring.queue_free()
		cur.who.anim.play("Cheering" if cur.who.anim.has_animation("Cheering") else "Idle_A", 0.15)
		g.hp = minf(g.max_hp, g.hp + g.max_hp * 0.35)
		g.fx.number(_v3(g.pos, 3.0), "+%d" % int(g.max_hp * 0.35), Color("#7dff8a"), 1.2)
		_end(true)
	elif cur.t > 45.0:
		_end(false)


# ------------------------------------------------------------------ DEFENSA

func _make_crystal(n: Node3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.5, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(0.15, 0.55, 1.0)
	mat.emission_energy_multiplier = 0.45
	mat.roughness = 0.15
	mat.rim_enabled = true
	cur["mat"] = mat
	var gem := Node3D.new()
	n.add_child(gem)
	cur["gem"] = gem
	for q in [[0.72, 0.0, 1.35, 2.75], [0.0, 0.72, 0.95, 1.6]]:
		var m: MeshInstance3D = g.world._shape(gem, g.world._drum(q[0], q[1], q[2], 6), Color.WHITE, Vector3(0, q[3], 0))
		m.material_override = mat
	g.world._shape(n, g.world._drum(1.15, 0.85, 0.6, 8), Color(0.3, 0.3, 0.38), Vector3(0, 0.25, 0))
	_circle(n, 3.4)
	cur["hp"] = 1.0
	cur["tick"] = 3.0


func _defend(delta: float) -> void:
	var p: Vector2 = cur.pos
	cur.gem.rotation.y += delta * 1.2
	cur.gem.position.y = 0.14 * sin(cur.t * 2.4)
	# la horda va a por el: los de cerca cambian de objetivo
	var near := 0
	for z in g.enemies:
		if z.dead or z.boss:
			continue
		var d: float = z.pos.distance_to(p)
		if d < 1.9 + z.r:
			near += 1
			if z.act <= 0.0:
				z.act = 0.7
				z.face = atan2(p.x - z.pos.x, p.y - z.pos.y)
				z.c.anim.play(z.attack, 0.1, 1.1)
		elif d < 9.0 and z.act <= 0.0 and z.get("stun", 0.0) <= 0.0:
			z.pos = z.pos.move_toward(p, z.speed * 1.5 * delta)
	cur.hp -= delta * 0.022 * minf(near, 6)
	cur.tick -= delta
	if cur.tick <= 0.0 and g.enemies.size() < 40:
		cur.tick = 3.2
		for i in range(3):
			g._spawn(Data.pick_kind(g.wave_mix), p + Vector2.RIGHT.rotated(randf() * TAU) * 9.5)
	if near > 0 and randf() < delta * 5.0:
		g.fx.spark(_v3(p, 1.9), 1.6, Color(0.6, 0.9, 1.0), 0.12, 4.0)
		Sfx.play("frost", -18.0)
	cur.mat.emission = Color(0.15, 0.55, 1.0).lerp(Color(1.0, 0.1, 0.1), 1.0 - cur.hp)
	cur.mat.albedo_color = Color(0.12, 0.5, 0.95).lerp(Color(1.0, 0.2, 0.2), 1.0 - cur.hp)
	_show(cur.hp, "Resiste %d s" % maxi(0, int(ceil(25.0 - cur.t))))
	if cur.hp <= 0.0:
		g.fx.debris(_v3(p, 1.6), Color(0.5, 0.85, 1.0), 18, 10.0)
		Sfx.play("frost")
		_end(false)
	elif cur.t >= 25.0:
		g.fx.ring(p, 9.0, cur.col, 0.6, 0.08, 0.25)
		for z in g.enemies:
			if not z.dead and not z.boss and z.pos.distance_to(p) < 9.0:
				g._hit(z, z.maxhp * 0.6, (z.pos - p).normalized() * 14.0, false)
		_end(true)


# ------------------------------------------------------------------ CAZA

func _make_thief(p: Vector2) -> void:
	var z: Dictionary = g._spawn("runner", p)
	z.maxhp *= 5.5
	z.hp = z.maxhp
	z["elite"] = true
	z["flee"] = true
	z.xp *= 5
	cur["z"] = z
	cur.node.queue_free()
	cur.node = Node3D.new()
	z.c.root.add_child(cur.node)
	_circle(cur.node, 1.4)
	var bag: Node3D = Models.prop("dungeon/chest_gold.gltf", false)
	bag.scale = Vector3.ONE * 0.5
	bag.position = Vector3(0, 2.5, 0)
	cur.node.add_child(bag)
	cur["bag"] = bag


func _hunt(delta: float) -> void:
	var z: Dictionary = cur.z
	cur.pos = z.pos
	if z.dead:
		if is_instance_valid(cur.node):
			cur.node.get_parent().remove_child(cur.node)
			cur.node.queue_free()
		for i in range(10):
			g._pickup("coin", z.pos + Vector2.RIGHT.rotated(TAU * i / 10.0) * randf_range(0.8, 2.2), 2)
		_end(true)
		return
	cur.bag.rotation.y += delta * 3.0
	# huye, pero da vueltas alrededor: siempre se le puede alcanzar
	var d: Vector2 = z.pos - g.pos
	var away: Vector2 = d.normalized()
	var v: Vector2 = away.rotated(1.15 if int(cur.t / 3.0) % 2 == 0 else -1.15)
	if d.length() < 4.0:
		v = away
	elif d.length() > 8.5:
		v = -away.rotated(0.7)
	var sp: float = g.speed * (0.82 if z.slow <= 0.0 else 0.4) * (1.0 if z.get("stun", 0.0) <= 0.0 else 0.0)
	z.pos = g.world.push_out(z.pos + v * sp * delta, 0.6)
	z.face = atan2(v.x, v.y)
	_show(z.hp / z.maxhp, "Se escapa en %d s" % maxi(0, int(ceil(32.0 - cur.t))))
	if cur.t > 32.0:
		g.fx.burst(_v3(z.pos, 1.0), Color(0.4, 0.38, 0.45, 0.85), 14, 3.0, 1.2, 0.7, 0.5)
		if is_instance_valid(cur.node):
			cur.node.get_parent().remove_child(cur.node)
			cur.node.queue_free()
		z.erase("flee")
		z.erase("elite")
		z.hp = minf(z.hp, z.maxhp * 0.15)
		_end(false)
