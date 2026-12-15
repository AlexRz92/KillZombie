extends Node2D
# Zombie Survivors - vista desde arriba, estilo caricatura.
# Todo se dibuja por codigo (no hay imagenes externas).

const MAX_LEVEL := 5
const MAX_ZOMBIES := 350

const WEAPONS := {
	"baston": {"name": "Baston de madera", "desc": "Golpea en arco al zombi mas cercano", "color": Color(0.7, 0.45, 0.2)},
	"pistola": {"name": "Pistola", "desc": "Dispara balas que atraviesan zombis", "color": Color(1.0, 0.9, 0.3)},
	"espada": {"name": "Espadas de fuego", "desc": "Espadas que giran a tu alrededor", "color": Color(1.0, 0.5, 0.1)},
	"rayo": {"name": "Rayo", "desc": "Salta entre varios zombis", "color": Color(0.5, 0.9, 1.0)},
	"nova": {"name": "Nova de hielo", "desc": "Onda que daña y ralentiza", "color": Color(0.5, 0.75, 1.0)},
	"meteoro": {"name": "Meteoros", "desc": "Bolas de fuego caen del cielo", "color": Color(1.0, 0.3, 0.1)},
}

const PASSIVES := {
	"vel": {"name": "Botas veloces", "desc": "+12% velocidad de movimiento"},
	"vida": {"name": "Corazon fuerte", "desc": "+25 vida maxima y te curas 25"},
	"iman": {"name": "Iman", "desc": "+40% de alcance para recoger gemas"},
	"dano": {"name": "Furia", "desc": "+15% de daño en todas las armas"},
	"cura": {"name": "Pocion", "desc": "Recuperas el 50% de tu vida"},
}

var state := "play"  # play, levelup, dead
var time_alive := 0.0
var kills := 0
var next_id := 1

var player_pos := Vector2.ZERO
var face := 1.0
var hp := 100.0
var max_hp := 100.0
var speed := 150.0
var dmg_mult := 1.0
var magnet := 1.0
var hurt_cd := 0.0
var level := 1
var xp := 0
var xp_next := 8

var weapons := {"baston": 1}
var wt := {}  # temporizadores de armas
var orbit_ang := 0.0

var zombies: Array = []
var projectiles: Array = []
var gems: Array = []
var effects: Array = []
var spawn_acc := 0.0

var choices: Array = []

var cam: Camera2D
var hud: Control
var font: Font

var joy_active := false
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO


func _ready() -> void:
	randomize()
	font = ThemeDB.fallback_font
	cam = Camera2D.new()
	add_child(cam)
	var layer := CanvasLayer.new()
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	add_child(layer)
	hud.draw.connect(_draw_hud)
	for id in WEAPONS.keys():
		wt[id] = 0.5


# ---------------------------------------------------------------- INPUT

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if state == "levelup":
				_click_card(event.position)
			elif state == "dead":
				get_tree().reload_current_scene()
			else:
				joy_active = true
				joy_origin = event.position
				joy_vec = Vector2.ZERO
		else:
			joy_active = false
			joy_vec = Vector2.ZERO
	elif event is InputEventMouseMotion and joy_active:
		joy_vec = ((event.position - joy_origin) / 60.0).limit_length(1.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if state == "levelup":
			if event.keycode == KEY_1:
				_pick(0)
			elif event.keycode == KEY_2:
				_pick(1)
			elif event.keycode == KEY_3:
				_pick(2)
		elif state == "dead" and (event.keycode == KEY_R or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER):
			get_tree().reload_current_scene()


func _card_rect(i: int) -> Rect2:
	var w: float = hud.size.x
	return Rect2(30, 230 + i * 190, w - 60, 170)


func _click_card(pos: Vector2) -> void:
	for i in range(choices.size()):
		if _card_rect(i).has_point(pos):
			_pick(i)
			return


# ---------------------------------------------------------------- LOOP

func _process(delta: float) -> void:
	delta = min(delta, 0.05)
	if state == "play":
		time_alive += delta
		_update_player(delta)
		_update_spawns(delta)
		_update_zombies(delta)
		_update_weapons(delta)
		_update_projectiles(delta)
		_update_gems(delta)
		_update_effects(delta)
		_cleanup()
		_check_levelup()
	elif state == "levelup":
		_update_effects(0.0)
	cam.position = player_pos
	queue_redraw()
	hud.queue_redraw()


func _update_player(delta: float) -> void:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1
	if v == Vector2.ZERO:
		v = joy_vec
	else:
		v = v.normalized()
	player_pos += v * speed * delta
	if abs(v.x) > 0.1:
		face = sign(v.x)
	hurt_cd = max(0.0, hurt_cd - delta)
	orbit_ang += delta * 3.0


func _update_spawns(delta: float) -> void:
	var rate := 1.3 + time_alive / 22.0
	spawn_acc += rate * delta
	while spawn_acc >= 1.0:
		spawn_acc -= 1.0
		if zombies.size() < MAX_ZOMBIES:
			_spawn_zombie()


func _spawn_zombie() -> void:
	var ang := randf() * TAU
	var pos := player_pos + Vector2.RIGHT.rotated(ang) * 620.0
	var kind := "normal"
	var roll := randf()
	if time_alive > 120.0 and roll < 0.12:
		kind = "tank"
	elif time_alive > 45.0 and roll < 0.35:
		kind = "fast"
	var scale_hp := 1.0 + time_alive / 80.0
	var z := {"id": next_id, "pos": pos, "kind": kind, "dead": false, "flash": 0.0,
		"kb": Vector2.ZERO, "slow": 0.0, "ocd": 0.0, "ph": randf() * TAU, "wob": randf_range(0.85, 1.15)}
	next_id += 1
	match kind:
		"fast":
			z["hp"] = 12.0 * scale_hp
			z["speed"] = 105.0
			z["r"] = 11.0
			z["dmg"] = 6.0
			z["xp"] = 2
		"tank":
			z["hp"] = 120.0 * scale_hp
			z["speed"] = 45.0
			z["r"] = 21.0
			z["dmg"] = 16.0
			z["xp"] = 6
		_:
			z["hp"] = 22.0 * scale_hp
			z["speed"] = 62.0
			z["r"] = 14.0
			z["dmg"] = 9.0
			z["xp"] = 1
	z["maxhp"] = z["hp"]
	zombies.append(z)


func _update_zombies(delta: float) -> void:
	for z in zombies:
		if z.dead:
			continue
		z.flash = max(0.0, z.flash - delta * 4.0)
		z.ocd = max(0.0, z.ocd - delta)
		z.slow = max(0.0, z.slow - delta)
		var to_p: Vector2 = player_pos - z.pos
		var dist := to_p.length()
		if dist > 1000.0:
			var ang := randf() * TAU
			z.pos = player_pos + Vector2.RIGHT.rotated(ang) * 620.0
			continue
		var sp: float = z.speed * z.wob * (0.4 if z.slow > 0.0 else 1.0)
		var dir: Vector2 = to_p / maxf(dist, 0.001)
		z.pos += dir * sp * delta + z.kb * delta
		z.kb = z.kb.move_toward(Vector2.ZERO, 700.0 * delta)
		if dist < z.r + 12.0 and hurt_cd <= 0.0:
			hp -= z.dmg
			hurt_cd = 0.6
			_add_text(player_pos + Vector2(0, -40), "-" + str(int(z.dmg)), Color(1, 0.3, 0.3))
			if hp <= 0.0:
				hp = 0.0
				state = "dead"
				joy_active = false


func _update_weapons(delta: float) -> void:
	for id in weapons.keys():
		wt[id] -= delta
		if id == "espada":
			_orbit_swords()
			continue
		if wt[id] <= 0.0:
			var lvl: int = weapons[id]
			var fired := false
			match id:
				"baston":
					fired = _fire_baston(lvl)
				"pistola":
					fired = _fire_pistola(lvl)
				"rayo":
					fired = _fire_rayo(lvl)
				"nova":
					fired = _fire_nova(lvl)
				"meteoro":
					fired = _fire_meteoro(lvl)
			if fired:
				wt[id] = _cooldown(id, lvl)
			else:
				wt[id] = 0.1


func _cooldown(id: String, lvl: int) -> float:
	match id:
		"baston": return 0.95 - 0.1 * lvl
		"pistola": return 0.8 - 0.1 * lvl
		"rayo": return 2.0 - 0.25 * lvl
		"nova": return 4.5 - 0.5 * lvl
		"meteoro": return 3.2 - 0.4 * lvl
	return 1.0


func _nearest(pos: Vector2, max_d: float, exclude: Array = []) -> Variant:
	var best = null
	var bd := max_d * max_d
	for z in zombies:
		if z.dead or exclude.has(z.id):
			continue
		var d: float = z.pos.distance_squared_to(pos)
		if d < bd:
			bd = d
			best = z
	return best


func _fire_baston(lvl: int) -> bool:
	var t = _nearest(player_pos, 230.0)
	if t == null:
		return false
	var ang: float = (t.pos - player_pos).angle()
	var reach := 70.0 + 9.0 * lvl
	var half := deg_to_rad(55.0 + 8.0 * lvl)
	var dmg := (14.0 + 7.0 * lvl) * dmg_mult
	var full := lvl >= 5
	var back := lvl >= 3
	for z in zombies:
		if z.dead:
			continue
		var d: Vector2 = z.pos - player_pos
		if d.length() > reach + z.r:
			continue
		var a := d.angle()
		var ok := full or absf(angle_difference(ang, a)) < half
		if back and absf(angle_difference(ang + PI, a)) < half:
			ok = true
		if ok:
			_hit(z, dmg, d.normalized() * 260.0)
	effects.append({"k": "arc", "pos": player_pos, "ang": ang, "r": reach, "half": half, "full": full, "t": 0.0, "dur": 0.22})
	if back:
		effects.append({"k": "arc", "pos": player_pos, "ang": ang + PI, "r": reach, "half": half, "full": full, "t": 0.0, "dur": 0.22})
	return true


func _fire_pistola(lvl: int) -> bool:
	var t = _nearest(player_pos, 450.0)
	if t == null:
		return false
	var base: float = (t.pos - player_pos).angle()
	var count := 1 + lvl / 2
	var spread := deg_to_rad(10.0)
	for i in range(count):
		var off := (i - (count - 1) / 2.0) * spread
		var dirv := Vector2.RIGHT.rotated(base + off)
		projectiles.append({"pos": player_pos + dirv * 16.0, "vel": dirv * 520.0, "dmg": (9.0 + 3.0 * lvl) * dmg_mult,
			"life": 1.2, "pierce": 1 + lvl / 2, "hit": []})
	return true


func _orbit_swords() -> void:
	var lvl: int = weapons["espada"]
	var n := lvl + 1
	var rad := 70.0 + 7.0 * lvl
	var dmg := (10.0 + 4.0 * lvl) * dmg_mult
	for i in range(n):
		var a := orbit_ang * 1.4 + TAU * i / n
		var p := player_pos + Vector2.RIGHT.rotated(a) * rad
		for z in zombies:
			if z.dead or z.ocd > 0.0:
				continue
			if z.pos.distance_to(p) < z.r + 16.0:
				z.ocd = 0.35
				_hit(z, dmg, (z.pos - player_pos).normalized() * 160.0)


func _fire_rayo(lvl: int) -> bool:
	var t = _nearest(player_pos, 380.0)
	if t == null:
		return false
	var chain := 2 + lvl
	var dmg := (20.0 + 8.0 * lvl) * dmg_mult
	var hit_ids: Array = []
	var from := player_pos + Vector2(0, -10)
	var cur = t
	for i in range(chain):
		if cur == null:
			break
		hit_ids.append(cur.id)
		_add_bolt(from, cur.pos)
		_hit(cur, dmg, Vector2.ZERO)
		from = cur.pos
		cur = _nearest(from, 220.0, hit_ids)
	return true


func _fire_nova(lvl: int) -> bool:
	if _nearest(player_pos, 260.0) == null:
		return false
	var rad := 110.0 + 22.0 * lvl
	var dmg := (16.0 + 9.0 * lvl) * dmg_mult
	for z in zombies:
		if z.dead:
			continue
		var d: Vector2 = z.pos - player_pos
		if d.length() < rad + z.r:
			_hit(z, dmg, d.normalized() * 220.0)
			z.slow = 2.5
	effects.append({"k": "ring", "pos": player_pos, "r": rad, "t": 0.0, "dur": 0.5})
	return true


func _fire_meteoro(lvl: int) -> bool:
	if _nearest(player_pos, 450.0) == null:
		return false
	var count := 1 + lvl / 2
	for i in range(count):
		var t = _nearest(player_pos + Vector2(randf_range(-80, 80), randf_range(-80, 80)), 450.0)
		if t == null:
			break
		effects.append({"k": "meteor", "pos": t.pos + Vector2(randf_range(-30, 30), randf_range(-30, 30)),
			"t": -0.15 * i, "dur": 0.7, "dmg": (45.0 + 20.0 * lvl) * dmg_mult, "r": 75.0})
	return true


func _add_bolt(a: Vector2, b: Vector2) -> void:
	var pts := PackedVector2Array()
	var steps := 6
	var perp := (b - a).orthogonal().normalized()
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / steps)
		if i > 0 and i < steps:
			p += perp * randf_range(-14, 14)
		pts.append(p)
	effects.append({"k": "bolt", "pts": pts, "t": 0.0, "dur": 0.25})


func _hit(z: Dictionary, dmg: float, knock: Vector2) -> void:
	if z.dead:
		return
	z.hp -= dmg
	z.flash = 1.0
	z.kb += knock
	_add_text(z.pos + Vector2(randf_range(-8, 8), -26), str(int(dmg)), Color(1, 0.95, 0.5))
	if z.hp <= 0.0:
		z.dead = true
		kills += 1
		gems.append({"pos": z.pos, "val": z.xp})
		effects.append({"k": "poof", "pos": z.pos, "t": 0.0, "dur": 0.35})


func _add_text(pos: Vector2, s: String, c: Color) -> void:
	if effects.size() < 250:
		effects.append({"k": "text", "pos": pos, "s": s, "c": c, "t": 0.0, "dur": 0.6})


func _update_projectiles(delta: float) -> void:
	for p in projectiles:
		p.pos += p.vel * delta
		p.life -= delta
		for z in zombies:
			if z.dead or p.hit.has(z.id):
				continue
			if z.pos.distance_to(p.pos) < z.r + 7.0:
				p.hit.append(z.id)
				_hit(z, p.dmg, p.vel.normalized() * 120.0)
				p.pierce -= 1
				if p.pierce <= 0:
					p.life = 0.0
					break
	projectiles = projectiles.filter(func(p): return p.life > 0.0)


func _update_gems(delta: float) -> void:
	var mr := 90.0 * magnet
	for g in gems:
		var d: float = g.pos.distance_to(player_pos)
		if d < mr:
			g.pos = g.pos.move_toward(player_pos, (260.0 + (mr - d) * 4.0) * delta)
		if d < 16.0:
			xp += g.val
			g["got"] = true
	gems = gems.filter(func(g): return not g.has("got"))


func _update_effects(delta: float) -> void:
	for e in effects:
		e.t += delta
		if e.k == "meteor" and e.t >= e.dur and not e.has("done"):
			e["done"] = true
			for z in zombies:
				if z.dead:
					continue
				var d: Vector2 = z.pos - e.pos
				if d.length() < e.r + z.r:
					_hit(z, e.dmg, d.normalized() * 200.0)
			effects.append({"k": "boom", "pos": e.pos, "r": e.r, "t": 0.0, "dur": 0.4})
	effects = effects.filter(func(e): return e.t < e.dur or (e.k == "meteor" and not e.has("done")))


func _cleanup() -> void:
	zombies = zombies.filter(func(z): return not z.dead)


# ---------------------------------------------------------------- NIVELES

func _check_levelup() -> void:
	if xp >= xp_next and state == "play":
		xp -= xp_next
		level += 1
		xp_next = int(xp_next * 1.3) + 3
		_build_choices()
		state = "levelup"
		joy_active = false
		joy_vec = Vector2.ZERO


func _build_choices() -> void:
	var pool: Array = []
	for id in WEAPONS.keys():
		if weapons.has(id):
			if weapons[id] < MAX_LEVEL:
				pool.append({"kind": "weapon", "id": id, "title": WEAPONS[id].name + "  (Nv " + str(weapons[id] + 1) + ")",
					"desc": "Mejora: " + WEAPONS[id].desc})
		else:
			pool.append({"kind": "weapon", "id": id, "title": "NUEVO: " + WEAPONS[id].name, "desc": WEAPONS[id].desc})
	for id in PASSIVES.keys():
		pool.append({"kind": "passive", "id": id, "title": PASSIVES[id].name, "desc": PASSIVES[id].desc})
	pool.shuffle()
	choices = pool.slice(0, 3)


func _pick(i: int) -> void:
	if i >= choices.size():
		return
	var c: Dictionary = choices[i]
	if c.kind == "weapon":
		weapons[c.id] = weapons.get(c.id, 0) + 1
		wt[c.id] = 0.2
	else:
		match c.id:
			"vel": speed *= 1.12
			"vida":
				max_hp += 25.0
				hp = min(max_hp, hp + 25.0)
			"iman": magnet *= 1.4
			"dano": dmg_mult *= 1.15
			"cura": hp = min(max_hp, hp + max_hp * 0.5)
	state = "play"
	_check_levelup()


# ---------------------------------------------------------------- DIBUJO MUNDO

func _hash(cx: int, cy: int) -> int:
	return ((cx * 73856093) ^ (cy * 19349663)) & 0xffff


func _draw() -> void:
	var vs := get_viewport_rect().size
	var tl := player_pos - vs / 2.0 - Vector2(80, 80)
	var cell := 64
	var x0 := int(floor(tl.x / cell))
	var y0 := int(floor(tl.y / cell))
	var nx := int(vs.x / cell) + 4
	var ny := int(vs.y / cell) + 4
	var deco: Array = []
	for cy in range(y0, y0 + ny):
		for cx in range(x0, x0 + nx):
			var c := Color(0.36, 0.66, 0.3) if (cx + cy) % 2 == 0 else Color(0.33, 0.62, 0.28)
			draw_rect(Rect2(cx * cell, cy * cell, cell, cell), c)
			var h := _hash(cx, cy)
			if h % 11 == 0 and (absi(cx) > 2 or absi(cy) > 2):
				deco.append([cx, cy, h])
	for d in deco:
		_draw_deco(Vector2(d[0] * cell + 32 + (d[2] % 20) - 10, d[1] * cell + 40), d[2])

	for g in gems:
		var p: Vector2 = g.pos + Vector2(0, sin(time_alive * 5.0 + g.pos.x) * 2.0)
		var col := Color(0.4, 0.8, 1.0) if g.val < 3 else Color(1.0, 0.6, 0.9)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(6, 0), p + Vector2(0, 7), p + Vector2(-6, 0)]), col)
		draw_polyline(PackedVector2Array([p + Vector2(0, -7), p + Vector2(6, 0), p + Vector2(0, 7), p + Vector2(-6, 0), p + Vector2(0, -7)]), Color(1, 1, 1, 0.8), 1.5)

	# sombras de efectos que van en el suelo
	for e in effects:
		if e.k == "meteor" and e.t > 0.0:
			var pr: float = clamp(e.t / e.dur, 0.0, 1.0)
			_draw_ellipse(e.pos, e.r * pr, Color(0, 0, 0, 0.3 * pr))
			draw_arc(e.pos, e.r, 0, TAU, 32, Color(1, 0.3, 0.1, 0.4), 2.0)

	var sorted := zombies.duplicate()
	sorted.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	var drawn_player := false
	for z in sorted:
		if not drawn_player and z.pos.y > player_pos.y:
			_draw_player()
			drawn_player = true
		_draw_zombie(z)
	if not drawn_player:
		_draw_player()

	_draw_weapons_visual()

	for p in projectiles:
		draw_circle(p.pos, 6.0, Color(1.0, 0.9, 0.3))
		draw_circle(p.pos, 3.0, Color(1, 1, 1))
		draw_line(p.pos, p.pos - p.vel.normalized() * 16.0, Color(1, 0.8, 0.2, 0.6), 4.0)

	for e in effects:
		_draw_effect(e)


func _draw_deco(p: Vector2, h: int) -> void:
	var k := h % 3
	_draw_ellipse(p + Vector2(0, 6), 18.0, Color(0, 0, 0, 0.18))
	if k == 0:
		draw_rect(Rect2(p.x - 4, p.y - 6, 8, 12), Color(0.45, 0.3, 0.15))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-22, -4), p + Vector2(22, -4), p + Vector2(0, -42)]), Color(0.12, 0.45, 0.25))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-17, -22), p + Vector2(17, -22), p + Vector2(0, -56)]), Color(0.16, 0.55, 0.3))
	elif k == 1:
		draw_circle(p + Vector2(0, -4), 12.0, Color(0.6, 0.6, 0.62))
		draw_circle(p + Vector2(-3, -7), 6.0, Color(0.75, 0.75, 0.78))
	else:
		for i in range(3):
			var q := p + Vector2((i - 1) * 9, (i % 2) * 5)
			draw_line(q, q + Vector2(0, -10), Color(0.2, 0.55, 0.2), 2.0)
			draw_circle(q + Vector2(0, -12), 4.0, Color(1.0, 0.9, 0.3) if i != 1 else Color(1, 0.6, 0.8))


func _draw_ellipse(p: Vector2, r: float, c: Color) -> void:
	draw_set_transform(p, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, r, c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_player() -> void:
	if hurt_cd > 0.0 and int(time_alive * 20.0) % 2 == 0:
		return
	var moving := joy_vec.length() > 0.1 or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_D)
	var bob := absf(sin(time_alive * 12.0)) * 3.0 if moving else sin(time_alive * 3.0) * 1.0
	_draw_ellipse(player_pos + Vector2(0, 14), 14.0, Color(0, 0, 0, 0.3))
	draw_set_transform(player_pos + Vector2(0, -bob), 0.0, Vector2(face, 1.0))
	# baston en mano
	draw_line(Vector2(8, 4), Vector2(24, -12), Color(0.5, 0.32, 0.15), 4.0)
	# piernas y cuerpo
	draw_rect(Rect2(-6, 8, 5, 7), Color(0.25, 0.2, 0.5))
	draw_rect(Rect2(1, 8, 5, 7), Color(0.25, 0.2, 0.5))
	draw_rect(Rect2(-8, -4, 16, 15), Color(0.85, 0.25, 0.2))
	# cabeza
	draw_circle(Vector2(0, -14), 11.0, Color(0.98, 0.8, 0.65))
	draw_circle(Vector2(0, -20), 11.0, Color(1.0, 0.82, 0.25))
	draw_circle(Vector2(0, -12), 9.5, Color(0.98, 0.8, 0.65))
	draw_circle(Vector2(3, -12), 1.8, Color(0.1, 0.1, 0.15))
	draw_circle(Vector2(-3.5, -12), 1.8, Color(0.1, 0.1, 0.15))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_zombie(z: Dictionary) -> void:
	var s: float = z.r / 14.0
	var bob := sin(time_alive * 8.0 * z.wob + z.ph) * 2.0
	var fx := 1.0 if player_pos.x >= z.pos.x else -1.0
	_draw_ellipse(z.pos + Vector2(0, 14 * s), 14.0 * s, Color(0, 0, 0, 0.3))
	draw_set_transform(z.pos + Vector2(0, bob), 0.0, Vector2(fx * s, s))
	var fl: float = z.flash
	var skin := Color(0.45, 0.75, 0.4).lerp(Color.WHITE, fl)
	var cloth := Color(0.3, 0.3, 0.45).lerp(Color.WHITE, fl)
	if z.kind == "fast":
		cloth = Color(0.6, 0.25, 0.25).lerp(Color.WHITE, fl)
		skin = Color(0.6, 0.8, 0.35).lerp(Color.WHITE, fl)
	elif z.kind == "tank":
		cloth = Color(0.25, 0.2, 0.2).lerp(Color.WHITE, fl)
		skin = Color(0.35, 0.6, 0.35).lerp(Color.WHITE, fl)
	# brazos hacia adelante
	draw_line(Vector2(4, -2), Vector2(18, -6 + sin(time_alive * 6.0 + z.ph) * 2.0), skin, 4.0)
	draw_line(Vector2(-4, -2), Vector2(12, 2), skin, 4.0)
	draw_rect(Rect2(-6, 8, 5, 7), cloth)
	draw_rect(Rect2(1, 8, 5, 7), cloth)
	draw_rect(Rect2(-8, -4, 16, 15), cloth)
	draw_circle(Vector2(0, -13), 11.0, skin)
	draw_circle(Vector2(3, -14), 3.0, Color.WHITE)
	draw_circle(Vector2(-4, -14), 3.0, Color.WHITE)
	draw_circle(Vector2(3.5, -14), 1.5, Color(0.8, 0.1, 0.1))
	draw_circle(Vector2(-3.5, -14), 1.5, Color(0.8, 0.1, 0.1))
	draw_line(Vector2(-4, -8), Vector2(4, -8), Color(0.2, 0.1, 0.1), 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if z.hp < z.maxhp:
		var w: float = 26.0 * s
		var bp: Vector2 = z.pos + Vector2(-w / 2.0, -34.0 * s)
		draw_rect(Rect2(bp, Vector2(w, 4)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bp, Vector2(w * clamp(z.hp / z.maxhp, 0.0, 1.0), 4)), Color(0.9, 0.2, 0.2))


func _draw_weapons_visual() -> void:
	if weapons.has("espada"):
		var lvl: int = weapons["espada"]
		var n := lvl + 1
		var rad := 70.0 + 7.0 * lvl
		for i in range(n):
			var a := orbit_ang * 1.4 + TAU * i / n
			var p := player_pos + Vector2.RIGHT.rotated(a) * rad
			var d := Vector2.RIGHT.rotated(a + PI / 2.0)
			draw_circle(p, 22.0, Color(1.0, 0.5, 0.1, 0.25))
			draw_line(p - d * 14.0, p + d * 14.0, Color(1.0, 0.85, 0.3), 7.0)
			draw_line(p - d * 12.0, p + d * 14.0, Color(1.0, 1.0, 0.8), 3.0)
			draw_line(p - d * 14.0, p - d * 18.0, Color(0.5, 0.3, 0.1), 5.0)
		draw_arc(player_pos, rad, 0, TAU, 48, Color(1.0, 0.6, 0.2, 0.15), 2.0)


func _draw_effect(e: Dictionary) -> void:
	var pr: float = clamp(e.t / e.dur, 0.0, 1.0)
	match e.k:
		"arc":
			var a0: float = e.ang - e.half
			var a1: float = e.ang + e.half
			if e.full:
				a0 = 0.0
				a1 = TAU
			draw_arc(e.pos, e.r * (0.6 + 0.4 * pr), a0, a1, 24, Color(1, 1, 1, 1.0 - pr), 10.0 * (1.0 - pr) + 2.0)
			draw_arc(e.pos, e.r * (0.55 + 0.4 * pr), a0, a1, 24, Color(1.0, 0.85, 0.4, 0.7 * (1.0 - pr)), 5.0)
		"ring":
			draw_arc(e.pos, e.r * pr, 0, TAU, 48, Color(0.6, 0.85, 1.0, 1.0 - pr), 8.0)
			draw_circle(e.pos, e.r * pr, Color(0.6, 0.85, 1.0, 0.15 * (1.0 - pr)))
		"bolt":
			draw_polyline(e.pts, Color(0.5, 0.9, 1.0, 1.0 - pr), 7.0)
			draw_polyline(e.pts, Color(1, 1, 1, 1.0 - pr), 3.0)
		"boom":
			draw_circle(e.pos, e.r * (0.5 + 0.5 * pr), Color(1.0, 0.5, 0.1, 0.6 * (1.0 - pr)))
			draw_circle(e.pos, e.r * 0.6 * pr, Color(1.0, 0.9, 0.4, 0.8 * (1.0 - pr)))
		"meteor":
			if e.t > 0.0:
				var p: Vector2 = e.pos + Vector2(60.0 * (1.0 - pr), -420.0 * (1.0 - pr))
				draw_circle(p, 20.0, Color(1.0, 0.35, 0.1))
				draw_circle(p, 12.0, Color(1.0, 0.85, 0.3))
				draw_line(p, p + Vector2(40, -140) * 0.5, Color(1.0, 0.5, 0.1, 0.5), 14.0)
		"poof":
			draw_circle(e.pos, 10.0 + 14.0 * pr, Color(0.8, 0.9, 0.8, 0.5 * (1.0 - pr)))
		"text":
			var p2: Vector2 = e.pos + Vector2(0, -30.0 * pr)
			var col: Color = e.c
			col.a = 1.0 - pr * pr
			draw_string_outline(font, p2, e.s, HORIZONTAL_ALIGNMENT_CENTER, -1, 16, 4, Color(0, 0, 0, col.a))
			draw_string(font, p2, e.s, HORIZONTAL_ALIGNMENT_CENTER, -1, 16, col)


# ---------------------------------------------------------------- HUD

func _text(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	hud.draw_string_outline(font, pos, s, align, width, size, 5, Color(0, 0, 0, 0.9))
	hud.draw_string(font, pos, s, align, width, size, col)


func _draw_hud() -> void:
	var w: float = hud.size.x
	var h: float = hud.size.y
	# barra de experiencia
	hud.draw_rect(Rect2(0, 0, w, 22), Color(0, 0, 0, 0.55))
	hud.draw_rect(Rect2(0, 0, w * clamp(float(xp) / xp_next, 0.0, 1.0), 22), Color(0.3, 0.6, 1.0))
	_text(Vector2(0, 17), "Nivel " + str(level), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
	# vida
	hud.draw_rect(Rect2(14, 34, 190, 20), Color(0, 0, 0, 0.6))
	hud.draw_rect(Rect2(14, 34, 190 * clamp(hp / max_hp, 0.0, 1.0), 20), Color(0.9, 0.2, 0.25))
	hud.draw_rect(Rect2(14, 34, 190, 20), Color.WHITE, false, 2.0)
	_text(Vector2(14, 50), str(int(hp)) + " / " + str(int(max_hp)), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 190)
	# tiempo y bajas
	var secs := int(time_alive)
	_text(Vector2(0, 52), "%02d:%02d" % [secs / 60, secs % 60], 22, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, w - 14)
	_text(Vector2(0, 76), "Zombis: " + str(kills), 16, Color(1, 0.9, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, w - 14)
	# armas
	var x := 14.0
	for id in weapons.keys():
		var c: Color = WEAPONS[id].color
		hud.draw_rect(Rect2(x, h - 62, 48, 48), Color(0, 0, 0, 0.55))
		hud.draw_rect(Rect2(x, h - 62, 48, 48), c, false, 3.0)
		hud.draw_circle(Vector2(x + 24, h - 42), 12.0, c)
		_text(Vector2(x, h - 18), "Nv " + str(weapons[id]), 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 48)
		x += 54.0
	# joystick
	if joy_active and state == "play":
		hud.draw_arc(joy_origin, 50.0, 0, TAU, 32, Color(1, 1, 1, 0.4), 4.0)
		hud.draw_circle(joy_origin + joy_vec * 50.0, 22.0, Color(1, 1, 1, 0.5))
	elif state == "play" and time_alive < 8.0:
		_text(Vector2(0, h - 100), "Mueve con WASD / flechas o arrastra el dedo. Atacas solo.", 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)

	if state == "levelup":
		hud.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.7))
		_text(Vector2(0, 130), "¡SUBISTE DE NIVEL!", 34, Color(1, 0.9, 0.3), HORIZONTAL_ALIGNMENT_CENTER, w)
		_text(Vector2(0, 175), "Elige una mejora (toca o pulsa 1, 2, 3)", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
		for i in range(choices.size()):
			var r := _card_rect(i)
			var c: Dictionary = choices[i]
			var col := Color(0.85, 0.6, 0.2)
			if c.kind == "weapon":
				col = WEAPONS[c.id].color
			hud.draw_rect(r, Color(0.16, 0.12, 0.25, 0.95))
			hud.draw_rect(r, col, false, 4.0)
			hud.draw_circle(Vector2(r.position.x + 50, r.position.y + 85), 28.0, col)
			_text(Vector2(r.position.x + 41, r.position.y + 96), str(i + 1), 28, Color.WHITE)
			_text(Vector2(r.position.x + 100, r.position.y + 70), c.title, 22, Color.WHITE)
			_text(Vector2(r.position.x + 100, r.position.y + 105), c.desc, 14, Color(0.85, 0.85, 0.95))

	if state == "dead":
		hud.draw_rect(Rect2(0, 0, w, h), Color(0.4, 0, 0, 0.65))
		_text(Vector2(0, 330), "¡TE COMIERON!", 40, Color(1, 0.4, 0.4), HORIZONTAL_ALIGNMENT_CENTER, w)
		var secs2 := int(time_alive)
		_text(Vector2(0, 400), "Sobreviviste %02d:%02d" % [secs2 / 60, secs2 % 60], 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
		_text(Vector2(0, 435), "Zombis eliminados: " + str(kills) + "   Nivel: " + str(level), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
		_text(Vector2(0, 520), "Toca la pantalla o pulsa R para reiniciar", 18, Color(1, 0.9, 0.5), HORIZONTAL_ALIGNMENT_CENTER, w)
