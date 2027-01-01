extends RefCounted
## Habilidad unica de cada rama y su boton en pantalla (abajo a la derecha).

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")

const SIZE := 118.0

var g                      # la partida (game.gd)
var def := {}              # vacio si el heroe no tiene rama
var power := 1.0           # crece con el rango
var cd_left := 3.0
var buff_t := 0.0          # furia del barbaro
var queue: Array = []      # golpes encadenados del picaro: [tiempo restante, ids ya golpeados]
var btn: Control
var lbl: Label
var _fury_fx := 0.0
var _home := Vector2.ZERO    # el picaro vuelve aqui al terminar la cadena


func setup(game) -> void:
	g = game
	def = Data.ABILITIES.get(g.hero_id, {})
	power = 1.0 + 0.15 * (Save.rank_of(g.hero_id) - 1)
	if def.is_empty() or g.sim_mode:
		return
	btn = Control.new()
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.offset_left = -SIZE - 16
	btn.offset_right = -16
	btn.offset_top = -SIZE - 90
	btn.offset_bottom = -90
	btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.draw.connect(_draw_button)
	g.hud.add_child(btn)
	var ic := UI.icon(def.icon, 76)
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 20
	ic.offset_top = 16
	ic.offset_right = -20
	ic.offset_bottom = -24
	btn.add_child(ic)
	lbl = UI.label(def.name, 14, Color.WHITE, 5)
	lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	lbl.offset_top = -24
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.add_child(lbl)


func _draw_button() -> void:
	var c := Vector2(SIZE, SIZE) / 2.0
	var col: Color = Data.HEROES[g.hero_id].color
	var ready := cd_left <= 0.0
	btn.draw_circle(c, SIZE * 0.5, Color(0.08, 0.04, 0.14, 0.85))
	btn.draw_circle(c, SIZE * 0.43, Color(col.darkened(0.1 if ready else 0.6), 0.9))
	var frac := 1.0 - clampf(cd_left / float(def.cd), 0.0, 1.0)
	var rim := Color("#ffe27a") if ready else col.lightened(0.2)
	btn.draw_arc(c, SIZE * 0.465, -PI / 2.0, -PI / 2.0 + TAU * frac, 48, rim, 8.0, true)
	if ready:
		var pulse := 0.5 + 0.5 * sin(g.time * 6.0)
		btn.draw_arc(c, SIZE * 0.53 + pulse * 4.0, 0, TAU, 48, Color(rim, 0.5 * (1.0 - pulse)), 4.0, true)


func hit_test(p: Vector2) -> bool:
	return btn != null and btn.get_global_rect().grow(10).has_point(p)


func update(delta: float) -> void:
	if def.is_empty():
		return
	cd_left = maxf(0.0, cd_left - delta)
	if buff_t > 0.0:
		buff_t -= delta
		_fury_fx -= delta
		if _fury_fx <= 0.0:
			_fury_fx = 0.12
			g.fx.burst(Vector3(g.pos.x, 0.8, g.pos.y), Color(1.0, 0.3, 0.1), 4, 1.6, 0.45, 0.5, -3.0, "fx_spark", true)
	for q in queue:
		q[0] -= delta
		if q[0] <= 0.0:
			_shadow_strike(q[1])
	var had := not queue.is_empty()
	queue = queue.filter(func(q): return q[0] > 0.0)
	if had and queue.is_empty():
		g.pos = g.world.push_out(_home, 0.6)
		g.hurt_cd = maxf(g.hurt_cd, 0.6)
		g.fx.burst(Vector3(g.pos.x, 1.0, g.pos.y), Color(0.2, 0.9, 0.45), 14, 2.5, 0.7, 0.5, -1.0, "fx_spark", true)
	if btn:
		lbl.text = def.name if cd_left <= 0.0 else "%d" % int(ceil(cd_left))
		btn.queue_redraw()
	if g.sim_mode and cd_left <= 0.0 and g._nearest(g.pos, 6.0) != null:
		use()


func use() -> void:
	if def.is_empty() or cd_left > 0.0 or g.state != "play":
		return
	cd_left = float(def.cd) * (1.0 - g.cdr * 0.5)
	var p: Vector2 = g.pos
	var col: Color = Data.HEROES[g.hero_id].color
	var at := Vector3(p.x, 1.2, p.y)
	g.fx.flash_light(at + Vector3(0, 1, 0), col, 7.0, 10.0, 0.45)
	g.fx.ring(p, 3.0, col.lightened(0.3), 0.4, 0.12, 0.35)
	g.shake = maxf(g.shake, 1.0)
	g._banner(def.name.to_upper(), col.lightened(0.3))
	match g.hero_id:
		"knight":
			g.hurt_cd = maxf(g.hurt_cd, 3.5)
			g.fx.ring(p, 6.0, Color(0.55, 0.8, 1.0), 0.6, 0.14, 0.5)
			g.fx.debris(Vector3(p.x, 0.3, p.y), Color(0.6, 0.75, 1.0), 18, 10.0)
			_area(p, 6.0, g._dmg(45.0) * power, 16.0, 2.5)
			g.fx.burst(at, Color(0.6, 0.85, 1.0), 30, 6.0, 0.5, 1.0, -2.0, "fx_spark", true)
			Sfx.play("boom")
		"barbarian":
			buff_t = 7.0
			g.fx.scorch(p, 3.5)
			g.fx.debris(Vector3(p.x, 0.3, p.y), Color(0.45, 0.33, 0.25), 22, 11.0)
			_area(p, 5.0, g._dmg(40.0) * power, 12.0, 1.0)
			Sfx.play("roar")
		"rogue":
			g.hurt_cd = maxf(g.hurt_cd, 1.6)
			var seen := {}
			_home = p
			for i in range(8 + Save.rank_of("rogue")):
				queue.append([0.02 + i * 0.09, seen])
			Sfx.play("slash")
		"mage":
			g.fx.frost_nova(p, 7.0)
			_area(p, 7.0, g._dmg(20.0) * power, 6.0, 3.0)
			for i in range(6 + Save.rank_of("mage")):
				var z = g._nearest(p + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(1.0, 8.0), 14.0)
				var target: Vector2 = z.pos if z != null else p + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(2.0, 7.0)
				var ball: Node3D = g.fx.fireball(0.5, Color(0.95, 0.8, 1.0), Color(0.6, 0.2, 1.0), 2.8)
				g.add_child(ball)
				var dur := 0.55 + 0.14 * i
				g.fx.telegraph(target, 2.6, dur, Color(0.75, 0.35, 1.0, 0.9))
				g.timed.append({"t": dur, "dur": dur, "k": "meteor", "pos": target, "r": 2.6, "node": ball, "dmg": g._dmg(38.0) * power})
			Sfx.play("frost")
		"necro":
			g.powers.necro.legion(power)
		"ranger":
			# gira sobre si mismo vaciando el cargador en espiral
			var n := 20 + 2 * Save.rank_of("ranger")
			var a0: float = Vector2(sin(g.facing), cos(g.facing)).angle()
			for i in range(n):
				g.powers._later(0.005 + 0.032 * i, func():
					var v := Vector2.RIGHT.rotated(a0 + TAU * i / n * 2.0)
					g._aim(v)
					g.moves.hip = g.facing
					var m: Vector3 = g.Guns.muzzle(g.hero, i % 2)
					g.guns.shoot(m, v, g._dmg(24.0) * power, 8, 28.0, 0.62, Color(1.0, 0.7, 0.25), 1.2)
					g.guns.flash(m, v, 1.2, i % 3 == 0)
					Sfx.play("gun", -8.0))


func _area(p: Vector2, r: float, dmg: float, knock: float, slow: float) -> void:
	for z in g.enemies:
		if z.dead:
			continue
		var d: Vector2 = z.pos - p
		if d.length() < r + z.r:
			if not z.boss:
				z.slow = slow
			g._hit(z, dmg, d.normalized() * knock, true)


func _shadow_strike(seen: Dictionary) -> void:
	if g.state != "play":
		return
	var z = g._nearest(g.pos, 11.0, seen)
	if z == null:
		z = g._nearest(g.pos, 11.0)
	if z == null:
		return
	seen[z.id] = true
	var from := Vector3(g.pos.x, 1.2, g.pos.y)
	var dir: Vector2 = (z.pos - g.pos).normalized()
	if not z.boss:
		g.pos = z.pos - dir * 0.9
	g.facing = atan2(dir.x, dir.y)
	g.fx.burst(from, Color(0.2, 0.9, 0.45), 8, 2.0, 0.6, 0.4, -1.0, "fx_spark", true)
	g.fx.impact(Vector3(z.pos.x, 1.3, z.pos.y), Color(0.5, 1.0, 0.6), true)
	g.hurt_cd = maxf(g.hurt_cd, 0.4)
	g._hit(z, g._dmg(34.0) * power, dir * 3.0, true)
	Sfx.play("slash", -4.0)
