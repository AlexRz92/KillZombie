extends Node2D
## Partida: sobrevive a las hordas, sube de nivel, vence jefes.

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")

const MAX_ZOMBIES := 220
const MAX_GEMS := 220
const SPAWN_DIST := 640.0
const CELL := 48.0
const DECO_CELL := 170.0
const TALL_DECO := ["e_pine", "e_tree", "e_bush", "e_rock", "e_grave", "e_skullpole", "e_pine", "e_bush"]
const FLAT_DECO := ["e_flowers", "e_mushroom", "e_logs", "e_flowers"]

var state := "play"   # play, levelup, pause, end
var time := 0.0
var kills := 0
var run_gold := 0
var run_loot: Array = []
var next_id := 1

# heroe
var pos := Vector2.ZERO
var face := 1.0
var moving := false
var hp := 100.0
var max_hp := 100.0
var base_atk := 10.0
var defense := 0.0
var crit := 0.05
var speed := 165.0
var cdr := 0.0
var dmg_mult := 1.0
var magnet := 1.0
var hurt_cd := 0.0
var level := 1
var xp := 0
var xp_next := 6
var wtype := "espada"
var style: Dictionary
var hero_tex: Texture2D
var hero_w: Texture2D
var held_tex: Texture2D
var swing_t := 9.0
var swing_ang := 0.0
var swing_dur := 0.22

var skills := {"slash": 1}
var timers := {}
var orbit_ang := 0.0
var aura_t := 0.0

var zombies: Array = []
var shots: Array = []        # proyectiles del heroe
var eshots: Array = []       # proyectiles enemigos
var pickups: Array = []
var fx: Array = []
var texts: Array = []
var spawn_acc := 0.0
var boss_idx := 0
var boss = null
var horde_t := 60.0
var shake := 0.0
var choices: Array = []

# entrada
var joy_on := false
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO

# nodos
var cam: Camera2D
var hud: Control
var font: Font
var lbl_time: Label
var lbl_kills: Label
var lbl_gold: Label
var lbl_level: Label
var xp_bar: ProgressBar
var boss_panel: Control
var boss_bar: ProgressBar
var boss_name: Label
var skill_row: HFlowContainer
var joy_draw: Control
var overlay: Control
var tex := {}


func T(n: String) -> Texture2D:
	if not tex.has(n):
		tex[n] = load("res://assets/sprites/%s.png" % n)
	return tex[n]


# ================================================================== INICIO

func _ready() -> void:
	randomize()
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	font = UI.font()
	var st := Save.hero_stats()
	max_hp = st.hp
	hp = max_hp
	base_atk = st.atk
	defense = st.def
	crit = st.crit
	speed = 165.0 * (1.0 + st.spd)
	cdr = st.cdr
	wtype = Save.weapon_type()
	style = Data.WEAPON_STYLE[wtype]
	var ar := Save.armor_rarity()
	hero_tex = T("hero_%d" % ar)
	hero_w = T("hero_%d_w" % ar)
	held_tex = T(Data.ITEMS[wtype].held)
	for k in Data.SKILLS.keys():
		timers[k] = 0.6
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	add_child(cam)
	_build_hud()
	_refresh_skills()
	Sfx.start_music()
	_banner("¡SOBREVIVE!", Color("#ffcf3a"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if state == "play":
			_show_pause()


# ================================================================== ENTRADA

func _unhandled_input(event: InputEvent) -> void:
	if state != "play":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			joy_on = true
			joy_origin = event.position
			joy_vec = Vector2.ZERO
		else:
			joy_on = false
			joy_vec = Vector2.ZERO
	elif event is InputEventMouseMotion and joy_on:
		var d: Vector2 = event.position - joy_origin
		if d.length() > 70.0:
			joy_origin = event.position - d.normalized() * 70.0
			d = event.position - joy_origin
		joy_vec = (d / 55.0).limit_length(1.0)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_show_pause()


# ================================================================== BUCLE

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if state == "play":
		time += delta
		_update_player(delta)
		_update_spawns(delta)
		_update_zombies(delta)
		_update_skills(delta)
		_update_shots(delta)
		_update_eshots(delta)
		_update_pickups(delta)
		_update_fx(delta)
		zombies = zombies.filter(func(z): return not z.dead)
		_check_level()
		if time >= Data.WIN_TIME and state == "play":
			_end(true)
		_update_hud()
	shake = maxf(0.0, shake - delta * 18.0)
	cam.position = pos
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	queue_redraw()
	joy_draw.queue_redraw()


func _update_player(delta: float) -> void:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1
	v = v.normalized() if v != Vector2.ZERO else joy_vec
	moving = v.length() > 0.1
	pos += v * speed * delta
	if absf(v.x) > 0.1:
		face = signf(v.x)
	hurt_cd = maxf(0.0, hurt_cd - delta)
	swing_t += delta
	orbit_ang += delta


func _hp_scale() -> float:
	return 1.0 + time / 70.0 + pow(time / 260.0, 2.0)


func _update_spawns(delta: float) -> void:
	# jefes
	if boss == null and boss_idx < 64:
		var bt: float = Data.BOSS_TIMES[boss_idx] if boss_idx < Data.BOSS_TIMES.size() else 480.0 + 60.0 * (boss_idx - 3)
		if time >= bt:
			_spawn_boss()
	var rate := 1.1 + time / 16.0
	if boss != null:
		rate *= 0.45
	spawn_acc += rate * delta
	while spawn_acc >= 1.0:
		spawn_acc -= 1.0
		if zombies.size() < MAX_ZOMBIES:
			_spawn(_pick_kind(), pos + Vector2.RIGHT.rotated(randf() * TAU) * SPAWN_DIST)
	horde_t -= delta
	if horde_t <= 0.0:
		horde_t = 60.0
		_banner("¡HORDA!", Color("#ff6a4a"))
		Sfx.play("roar", -6.0)
		var n := 18 + int(time / 30.0)
		for i in range(n):
			if zombies.size() >= MAX_ZOMBIES:
				break
			_spawn("runner" if i % 3 == 0 else "normal", pos + Vector2.RIGHT.rotated(TAU * i / n) * (SPAWN_DIST - 60.0))


func _pick_kind() -> String:
	var r := randf()
	if time > 150.0 and r < 0.09: return "bomber"
	if time > 100.0 and r < 0.18: return "brute"
	if time > 75.0 and r < 0.30: return "spitter"
	if time > 30.0 and r < 0.52: return "runner"
	return "normal"


func _spawn(kind: String, p: Vector2) -> Dictionary:
	var e: Dictionary = Data.ENEMIES[kind]
	var hs := _hp_scale()
	var z := {"id": next_id, "kind": kind, "pos": p, "hp": e.hp * hs, "maxhp": e.hp * hs, "speed": e.speed,
		"r": e.r, "dmg": e.dmg * (1.0 + time / 240.0), "xp": e.xp, "tex": T(e.tex), "wtex": T(e.tex + "_w"),
		"scale": e.scale, "flash": 0.0, "kb": Vector2.ZERO, "slow": 0.0, "hitcd": {}, "ph": randf() * TAU,
		"wob": randf_range(0.85, 1.15), "dead": false, "boss": false, "atk": randf_range(1.0, 2.5), "face": 1.0}
	next_id += 1
	zombies.append(z)
	return z


func _spawn_boss() -> void:
	var b: Dictionary = Data.BOSSES[boss_idx % 3]
	var loop := 1.0 + float(boss_idx / 3) * 1.5
	var p := pos + Vector2.RIGHT.rotated(randf() * TAU) * 420.0
	var z := {"id": next_id, "kind": b.id, "pos": p, "hp": b.hp * loop * (1.0 + time / 300.0), "speed": b.speed,
		"r": b.r, "dmg": b.dmg * loop, "xp": 40, "tex": T(b.tex), "wtex": T(b.tex + "_w"), "scale": b.scale,
		"flash": 0.0, "kb": Vector2.ZERO, "slow": 0.0, "hitcd": {}, "ph": 0.0, "wob": 1.0, "dead": false,
		"boss": true, "name": b.name, "atk": 2.5, "phase": "walk", "pt": 0.0, "dir": Vector2.ZERO, "atk2": 4.0, "face": 1.0}
	z["maxhp"] = z.hp
	next_id += 1
	zombies.append(z)
	boss = z
	boss_idx += 1
	boss_name.text = b.name
	boss_panel.visible = true
	Sfx.play("roar")
	shake = 14.0
	_banner("¡JEFE: %s!" % b.name.to_upper(), Color("#ff4a5a"))


# ================================================================== ZOMBIS

func _update_zombies(delta: float) -> void:
	# separacion con rejilla espacial
	var grid := {}
	for z in zombies:
		var key := Vector2i(int(floor(z.pos.x / CELL)), int(floor(z.pos.y / CELL)))
		if not grid.has(key):
			grid[key] = []
		grid[key].append(z)
	for z in zombies:
		if z.dead:
			continue
		z.flash = maxf(0.0, z.flash - delta * 5.0)
		z.slow = maxf(0.0, z.slow - delta)
		var to_p: Vector2 = pos - z.pos
		var dist := to_p.length()
		if dist > 1100.0 and not z.boss:
			z.pos = pos + Vector2.RIGHT.rotated(randf() * TAU) * SPAWN_DIST
			continue
		var dir: Vector2 = to_p / maxf(dist, 0.001)
		var sp: float = z.speed * z.wob * (0.35 if z.slow > 0.0 else 1.0)
		var vel := dir * sp
		if z.boss:
			vel = _boss_ai(z, dir, dist, delta)
		elif z.kind == "spitter":
			z.atk -= delta
			if dist < 260.0:
				vel = Vector2.ZERO if dist > 180.0 else -dir * sp * 0.6
				if z.atk <= 0.0:
					z.atk = 2.6
					eshots.append({"k": "fx_acid", "pos": z.pos + Vector2(0, -20), "vel": dir * 210.0, "dmg": z.dmg, "life": 2.5})
					Sfx.play("spit", -8.0)
		# empuje entre zombis
		var push := Vector2.ZERO
		var c := Vector2i(int(floor(z.pos.x / CELL)), int(floor(z.pos.y / CELL)))
		for ox in range(-1, 2):
			for oy in range(-1, 2):
				var lst = grid.get(c + Vector2i(ox, oy))
				if lst == null:
					continue
				for o in lst:
					if o == z:
						continue
					var d: Vector2 = z.pos - o.pos
					var rr: float = (z.r + o.r) * 0.8
					var l2 := d.length_squared()
					if l2 < rr * rr and l2 > 0.01:
						var l := sqrt(l2)
						push += d / l * (rr - l) * (0.3 if z.boss else 1.0)
		z.pos += vel * delta + z.kb * delta + push * minf(1.0, delta * 8.0)
		z.kb = z.kb.move_toward(Vector2.ZERO, 900.0 * delta)
		if absf(dir.x) > 0.2:
			z.face = signf(dir.x)
		# contacto con el heroe
		if dist < z.r + 16.0:
			if z.kind == "bomber":
				_explode_bomber(z)
			elif hurt_cd <= 0.0:
				_hurt(z.dmg)


func _boss_ai(z: Dictionary, dir: Vector2, dist: float, delta: float) -> Vector2:
	var sp: float = z.speed * (0.5 if z.slow > 0.0 else 1.0)
	z.atk -= delta
	match z.kind:
		"king":
			if z.phase == "tele":
				z.pt -= delta
				if z.pt <= 0.0:
					z.phase = "walk"
					_shockwave(z.pos, 160.0, z.dmg * 1.3)
				return Vector2.ZERO
			if z.atk <= 0.0 and dist < 260.0:
				z.atk = 3.2
				z.phase = "tele"
				z.pt = 0.9
				fx.append({"k": "warn", "pos": z.pos, "r": 160.0, "t": 0.0, "dur": 0.9})
				return Vector2.ZERO
			return dir * sp
		"necro":
			z.atk2 -= delta
			if z.atk <= 0.0:
				z.atk = 2.6
				for i in range(12):
					var a := TAU * i / 12.0 + time
					eshots.append({"k": "fx_fireball", "pos": z.pos + Vector2(0, -40), "vel": Vector2.RIGHT.rotated(a) * 150.0,
						"dmg": z.dmg * 0.7, "life": 4.0, "tint": Color(0.6, 1.0, 0.5)})
				Sfx.play("spit")
			if z.atk2 <= 0.0:
				z.atk2 = 5.5
				for i in range(6):
					if zombies.size() < MAX_ZOMBIES + 20:
						var nz := _spawn("normal", z.pos + Vector2.RIGHT.rotated(TAU * i / 6.0) * 70.0)
						fx.append({"k": "puff", "pos": nz.pos, "t": 0.0, "dur": 0.5, "c": Color(0.7, 0.4, 1.0)})
			if dist < 200.0:
				return -dir * sp
			if dist > 300.0:
				return dir * sp
			return dir.orthogonal() * sp * 0.6
		"abom":
			if z.phase == "tele":
				z.pt -= delta
				if z.pt <= 0.0:
					z.phase = "charge"
					z.pt = 0.75
					Sfx.play("roar", -6.0)
				return Vector2.ZERO
			if z.phase == "charge":
				z.pt -= delta
				if z.pt <= 0.0:
					z.phase = "walk"
					shake = 8.0
				return z.dir * 560.0
			if z.atk <= 0.0 and dist < 420.0:
				z.atk = 3.6
				z.phase = "tele"
				z.pt = 0.8
				z.dir = dir
				fx.append({"k": "line", "pos": z.pos, "dir": dir, "t": 0.0, "dur": 0.8, "len": 420.0})
				return Vector2.ZERO
			return dir * sp
	return dir * sp


func _shockwave(p: Vector2, r: float, dmg: float) -> void:
	fx.append({"k": "ring", "tex": "fx_shock", "pos": p, "r": r, "t": 0.0, "dur": 0.4})
	fx.append({"k": "glow", "pos": p, "r": r * 0.9, "t": 0.0, "dur": 0.35, "c": Color(1.0, 0.6, 0.3)})
	for i in range(8):
		fx.append({"k": "puff", "pos": p + Vector2.RIGHT.rotated(TAU * i / 8.0) * r * 0.8, "t": 0.0, "dur": 0.5, "c": Color(0.8, 0.7, 0.55)})
	Sfx.play("boom")
	shake = 16.0
	if p.distance_to(pos) < r + 10.0:
		_hurt(dmg)


func _explode_bomber(z: Dictionary) -> void:
	if z.dead:
		return
	z.dead = true
	kills += 1
	fx.append({"k": "glow", "pos": z.pos, "r": 90.0, "t": 0.0, "dur": 0.35, "c": Color(1.0, 0.8, 0.2)})
	fx.append({"k": "ring", "tex": "fx_shock", "pos": z.pos, "r": 85.0, "t": 0.0, "dur": 0.35})
	Sfx.play("boom", -3.0)
	shake = maxf(shake, 8.0)
	if z.pos.distance_to(pos) < 85.0:
		_hurt(z.dmg)
	for o in zombies:
		if not o.dead and o != z and o.pos.distance_to(z.pos) < 85.0:
			_hit(o, 40.0 * _hp_scale(), (o.pos - z.pos).normalized() * 300.0, false)
	_drop(z)


func _hurt(dmg: float) -> void:
	if hurt_cd > 0.0 or state != "play":
		return
	var d := dmg * 30.0 / (30.0 + defense)
	hp -= d
	hurt_cd = 0.55
	shake = maxf(shake, 6.0)
	Sfx.play("hurt")
	_text(pos + Vector2(0, -70), str(int(ceil(d))), Color("#ff4a4a"), 26)
	if hp <= 0.0:
		hp = 0.0
		_end(false)


# ================================================================== HABILIDADES

func _cd(base: float) -> float:
	return base * (1.0 - cdr) * pow(0.92, skills.get("clock", 0))


func _dmg(base: float) -> float:
	return base * base_atk / 10.0 * dmg_mult


func _nearest(p: Vector2, max_d: float, exclude := {}) -> Variant:
	var best = null
	var bd := max_d * max_d
	for z in zombies:
		if z.dead or exclude.has(z.id):
			continue
		var d: float = z.pos.distance_squared_to(p)
		if d < bd:
			bd = d
			best = z
	return best


func _update_skills(delta: float) -> void:
	for id in skills.keys():
		if Data.SKILLS[id].type != "weapon":
			continue
		var lv: int = skills[id]
		if id == "fire":
			_orbit(lv, delta)
			continue
		if id == "aura":
			_aura(lv, delta)
			continue
		timers[id] -= delta
		if timers[id] > 0.0:
			continue
		var ok := false
		match id:
			"slash": ok = _do_slash(lv)
			"kunai": ok = _do_kunai(lv)
			"bolt": ok = _do_bolt(lv)
			"frost": ok = _do_frost(lv)
			"meteor": ok = _do_meteor(lv)
			"boomerang": ok = _do_boomerang(lv)
		timers[id] = _cd(_base_cd(id, lv)) if ok else 0.1
	# segundo golpe del nivel 5
	if skills.slash >= 5 and swing_t > 0.16 and swing_t < 0.16 + 0.05 and not timers.has("_double"):
		timers["_double"] = true
		_slash_hit(swing_ang + PI * 0.15, skills.slash, 0.8)
	if swing_t > 0.4:
		timers.erase("_double")


func _base_cd(id: String, lv: int) -> float:
	match id:
		"slash": return style.cd
		"kunai": return 1.1 - 0.06 * lv
		"bolt": return 2.4 - (0.6 if lv >= 4 else 0.0)
		"frost": return 4.0 - 0.3 * lv
		"meteor": return 3.4 - 0.25 * lv
		"boomerang": return 2.3
	return 1.0


func _do_slash(lv: int) -> bool:
	var rng: float = style.range * (1.25 if lv >= 4 else 1.0)
	var t = _nearest(pos, rng + 50.0)
	if t == null:
		return false
	swing_ang = (t.pos - pos).angle()
	face = 1.0 if cos(swing_ang) >= 0.0 else -1.0
	swing_t = 0.0
	_slash_hit(swing_ang, lv, 1.0)
	if lv >= 3 and style.arc < 360.0:
		_slash_hit(swing_ang + PI, lv, 0.7)
	Sfx.play("slash")
	return true


func _slash_hit(ang: float, lv: int, mult: float) -> void:
	var rng: float = style.range * (1.25 if lv >= 4 else 1.0)
	var half := deg_to_rad(style.arc) / 2.0
	var dmg: float = _dmg(12.0) * style.mult * mult * (1.0 + 0.3 * (int(lv >= 2) + int(lv >= 4)))
	var center := pos + Vector2(0, -18)
	for z in zombies:
		if z.dead:
			continue
		var d: Vector2 = z.pos - center
		if d.length() > rng + z.r:
			continue
		if style.arc < 360.0 and absf(angle_difference(ang, d.angle())) > half + 0.2:
			continue
		_hit(z, dmg, d.normalized() * style.kb, true)
	fx.append({"k": "slash", "pos": center, "ang": ang, "r": rng, "t": 0.0, "dur": 0.22, "full": style.arc >= 360.0,
		"narrow": style.arc < 60.0})


func _do_kunai(lv: int) -> bool:
	var t = _nearest(pos, 480.0)
	if t == null:
		return false
	var n := 1 + int(lv >= 2) + int(lv >= 4) + (2 if lv >= 5 else 0)
	var base: float = (t.pos - pos).angle()
	for i in range(n):
		var a := base + (i - (n - 1) / 2.0) * 0.16
		var v := Vector2.RIGHT.rotated(a)
		shots.append({"k": "kunai", "pos": pos + Vector2(0, -22) + v * 12.0, "vel": v * 560.0, "dmg": _dmg(8.0) * (1.3 if lv >= 4 else 1.0),
			"life": 1.0, "pierce": 1 + int(lv >= 3), "hit": {}})
	Sfx.play("kunai", -4.0)
	return true


func _orbit(lv: int, delta: float) -> void:
	var n := 2 + int(lv >= 2) + int(lv >= 4) + (2 if lv >= 5 else 0)
	var rad := 78.0 + (22.0 if lv >= 3 else 0.0)
	var spd := 3.2 + (1.4 if lv >= 3 else 0.0)
	var dmg := _dmg(9.0) * (1.4 if lv >= 4 else 1.0)
	for i in range(n):
		var a := orbit_ang * spd + TAU * i / n
		var p := pos + Vector2(0, -18) + Vector2.RIGHT.rotated(a) * rad
		for z in zombies:
			if z.dead:
				continue
			if z.pos.distance_to(p) < z.r + 18.0 and time > z.hitcd.get("fire", 0.0):
				z.hitcd["fire"] = time + 0.4
				_hit(z, dmg, (z.pos - pos).normalized() * 160.0, false)


func _aura(lv: int, delta: float) -> void:
	aura_t -= delta
	if aura_t > 0.0:
		return
	aura_t = 0.25 if lv >= 5 else 0.5
	var rad := 85.0 + 18.0 * (int(lv >= 2) + int(lv >= 4))
	var dmg := _dmg(4.0) * (1.4 if lv >= 3 else 1.0)
	for z in zombies:
		if not z.dead and z.pos.distance_to(pos) < rad + z.r:
			_hit(z, dmg, Vector2.ZERO, false)


func _do_bolt(lv: int) -> bool:
	var t = _nearest(pos, 420.0)
	if t == null:
		return false
	var times := 2 if lv >= 5 else 1
	var hit := {}
	for k in range(times):
		var chain := 3 + (2 if lv >= 2 else 0)
		var dmg := _dmg(20.0) * (1.4 if lv >= 3 else 1.0)
		var from := pos + Vector2(0, -40)
		var cur = t if k == 0 else _nearest(pos, 420.0, hit)
		for i in range(chain):
			if cur == null:
				break
			hit[cur.id] = true
			_bolt_fx(from, cur.pos + Vector2(0, -18))
			_hit(cur, dmg, Vector2.ZERO, false)
			from = cur.pos + Vector2(0, -18)
			cur = _nearest(cur.pos, 230.0, hit)
	Sfx.play("bolt", -3.0)
	return true


func _bolt_fx(a: Vector2, b: Vector2) -> void:
	var pts := PackedVector2Array()
	var perp := (b - a).orthogonal().normalized()
	for i in range(8):
		var p := a.lerp(b, i / 7.0)
		if i > 0 and i < 7:
			p += perp * randf_range(-16, 16)
		pts.append(p)
	fx.append({"k": "bolt", "pts": pts, "t": 0.0, "dur": 0.28})
	fx.append({"k": "spark", "pos": b, "t": 0.0, "dur": 0.3, "c": Color(1.0, 0.95, 0.5)})


func _do_frost(lv: int) -> bool:
	if _nearest(pos, 280.0) == null:
		return false
	var rad := 120.0 + 30.0 * (int(lv >= 2) + int(lv >= 5) * 2)
	var dmg := _dmg(14.0) * (1.4 if lv >= 3 else 1.0)
	var freeze := 2.0 + (1.5 if lv >= 4 else 0.0)
	for z in zombies:
		if z.dead:
			continue
		var d: Vector2 = z.pos - pos
		if d.length() < rad + z.r:
			_hit(z, dmg, d.normalized() * 200.0, false)
			z.slow = freeze
	fx.append({"k": "ring", "tex": "fx_frost", "pos": pos, "r": rad, "t": 0.0, "dur": 0.45})
	fx.append({"k": "glow", "pos": pos, "r": rad, "t": 0.0, "dur": 0.4, "c": Color(0.5, 0.85, 1.0)})
	Sfx.play("frost")
	return true


func _do_meteor(lv: int) -> bool:
	if _nearest(pos, 460.0) == null:
		return false
	var n := 1 + int(lv >= 2) + int(lv >= 4) + (3 if lv >= 5 else 0)
	var rad := 70.0 + (30.0 if lv >= 3 else 0.0)
	for i in range(n):
		var t = _nearest(pos + Vector2(randf_range(-160, 160), randf_range(-160, 160)), 460.0)
		if t == null:
			break
		fx.append({"k": "meteor", "pos": t.pos + Vector2(randf_range(-25, 25), randf_range(-25, 25)), "t": -0.18 * i,
			"dur": 0.65, "dmg": _dmg(40.0) * (1.4 if lv >= 4 else 1.0), "r": rad})
	return true


func _do_boomerang(lv: int) -> bool:
	var t = _nearest(pos, 420.0)
	if t == null:
		return false
	var n := 1 + int(lv >= 2) + int(lv >= 4) + int(lv >= 5)
	var base: float = (t.pos - pos).angle()
	for i in range(n):
		var a := base + TAU * i / n
		shots.append({"k": "boom", "pos": pos, "vel": Vector2.RIGHT.rotated(a) * (420.0 if lv >= 3 else 340.0), "dmg": _dmg(14.0) * (1.4 if lv >= 4 else 1.0),
			"life": 2.2, "t": 0.0, "hit": {}, "size": 1.3 if lv >= 3 else 1.0})
	Sfx.play("kunai", -4.0)
	return true


func _hit(z: Dictionary, dmg: float, knock: Vector2, can_crit := true) -> void:
	if z.dead:
		return
	var is_crit: bool = randf() < crit + 0.07 * skills.get("clover", 0)
	if is_crit:
		dmg *= 2.0
	z.hp -= dmg
	z.flash = 0.6 if z.boss else 1.0
	z.kb += knock * (0.15 if z.boss else 1.0)
	if is_crit:
		_text(z.pos + Vector2(randf_range(-10, 10), -50), str(int(dmg)) + "!", Color("#ffae2a"), 30)
	else:
		_text(z.pos + Vector2(randf_range(-10, 10), -46), str(int(dmg)), Color.WHITE, 22)
	Sfx.play("hit", -8.0)
	if z.hp <= 0.0:
		if z.kind == "bomber":
			_explode_bomber(z)
			return
		z.dead = true
		kills += 1
		fx.append({"k": "puff", "pos": z.pos + Vector2(0, -16), "t": 0.0, "dur": 0.45, "c": Color(0.75, 0.9, 0.7)})
		fx.append({"k": "spark", "pos": z.pos + Vector2(0, -20), "t": 0.0, "dur": 0.25, "c": Color.WHITE})
		_drop(z)
		if z.boss:
			_boss_dead(z)


func _drop(z: Dictionary) -> void:
	var gems := 0
	for p in pickups:
		if p.k == "gem":
			gems += 1
	if gems >= MAX_GEMS:
		for p in pickups:
			if p.k == "gem" and p.pos.distance_to(z.pos) < 400.0:
				p.val += z.xp
				return
	pickups.append({"k": "gem", "pos": z.pos, "val": z.xp, "vac": false})
	var r := randf()
	if r < 0.05 or z.kind == "brute":
		pickups.append({"k": "coin", "pos": z.pos + Vector2(14, 6), "val": randi_range(1, 3) + (3 if z.kind == "brute" else 0), "vac": false})
	elif r < 0.058:
		pickups.append({"k": "meat", "pos": z.pos, "val": 0, "vac": false})
	elif r < 0.061:
		pickups.append({"k": "magnet", "pos": z.pos, "val": 0, "vac": false})


func _boss_dead(z: Dictionary) -> void:
	boss = null
	boss_panel.visible = false
	shake = 20.0
	Sfx.play("boom")
	for i in range(10):
		fx.append({"k": "puff", "pos": z.pos + Vector2(randf_range(-60, 60), randf_range(-80, 10)), "t": -i * 0.05, "dur": 0.6, "c": Color(1, 0.9, 0.7)})
	pickups.append({"k": "chest", "pos": z.pos, "val": 0, "vac": false})
	for i in range(12):
		pickups.append({"k": "coin", "pos": z.pos + Vector2.RIGHT.rotated(TAU * i / 12.0) * 50.0, "val": 4, "vac": false})
	_banner("¡JEFE DERROTADO!", Color("#4ade6a"))


# ================================================================== PROYECTILES

func _update_shots(delta: float) -> void:
	for s in shots:
		s.life -= delta
		if s.k == "boom":
			s.t += delta
			var back: float = clampf((s.t - 0.55) / 0.5, 0.0, 1.0)
			var out_v: Vector2 = s.vel * (1.0 - s.t / 0.6)
			var home: Vector2 = (pos - s.pos).normalized() * s.vel.length() * 1.3
			s.pos += out_v.lerp(home, back) * delta if s.t > 0.3 else s.vel * delta
			if s.t > 0.8 and s.pos.distance_to(pos) < 26.0:
				s.life = 0.0
			for z in zombies:
				if not z.dead and z.pos.distance_to(s.pos) < z.r + 22.0 * s.size and time > s.hit.get(z.id, 0.0):
					s.hit[z.id] = time + 0.4
					_hit(z, s.dmg, s.vel.normalized() * 120.0, false)
			continue
		s.pos += s.vel * delta
		for z in zombies:
			if z.dead or s.hit.has(z.id):
				continue
			if (z.pos + Vector2(0, -18)).distance_to(s.pos) < z.r + 8.0:
				s.hit[z.id] = true
				_hit(z, s.dmg, s.vel.normalized() * 100.0, true)
				s.pierce -= 1
				if s.pierce <= 0:
					s.life = 0.0
					break
	shots = shots.filter(func(s): return s.life > 0.0)


func _update_eshots(delta: float) -> void:
	for s in eshots:
		s.pos += s.vel * delta
		s.life -= delta
		if s.pos.distance_to(pos + Vector2(0, -20)) < 22.0:
			_hurt(s.dmg)
			s.life = 0.0
			fx.append({"k": "puff", "pos": s.pos, "t": 0.0, "dur": 0.3, "c": Color(0.6, 1.0, 0.4)})
	eshots = eshots.filter(func(s): return s.life > 0.0)


func _update_pickups(delta: float) -> void:
	var mr := 95.0 * magnet
	for p in pickups:
		var d: float = p.pos.distance_to(pos)
		if p.k == "chest":
			if d < 40.0:
				p["got"] = true
				_open_chest()
			continue
		if d < mr or p.vac:
			p.vac = true
			p.pos = p.pos.move_toward(pos + Vector2(0, -16), (380.0 + maxf(0.0, mr - d) * 5.0) * delta)
		if d < 22.0:
			p["got"] = true
			match p.k:
				"gem":
					xp += p.val
					Sfx.play("gem", -10.0, 0.2)
				"coin":
					run_gold += p.val
					Sfx.play("coin", -6.0)
				"meat":
					hp = minf(max_hp, hp + max_hp * 0.3)
					_text(pos + Vector2(0, -70), "+%d" % int(max_hp * 0.3), Color("#4ade6a"), 26)
					Sfx.play("upgrade", -4.0)
				"magnet":
					for q in pickups:
						if q.k == "gem" or q.k == "coin":
							q.vac = true
					Sfx.play("upgrade", -4.0)
	pickups = pickups.filter(func(p): return not p.has("got"))


func _open_chest() -> void:
	var it := Data.random_item(0.06 + 0.03 * boss_idx)
	run_loot.append(it)
	run_gold += 40
	hp = max_hp
	Sfx.play("chest")
	var name: String = Data.ITEMS[it.type].name + " " + Data.RARITY[it.r].name
	_banner("¡BOTÍN: %s!" % name.to_upper(), Data.RARITY[it.r].color)
	fx.append({"k": "glow", "pos": pos, "r": 140.0, "t": 0.0, "dur": 0.6, "c": Color(1, 0.9, 0.4)})


# ================================================================== EFECTOS

func _update_fx(delta: float) -> void:
	for e in fx:
		e.t += delta
		if e.k == "meteor" and e.t >= e.dur and not e.has("done"):
			e["done"] = true
			for z in zombies:
				if z.dead:
					continue
				var d: Vector2 = z.pos - e.pos
				if d.length() < e.r + z.r:
					_hit(z, e.dmg, d.normalized() * 260.0, true)
			fx.append({"k": "glow", "pos": e.pos, "r": e.r * 1.2, "t": 0.0, "dur": 0.4, "c": Color(1.0, 0.55, 0.15)})
			fx.append({"k": "ring", "tex": "fx_shock", "pos": e.pos, "r": e.r, "t": 0.0, "dur": 0.35})
			for i in range(5):
				fx.append({"k": "puff", "pos": e.pos + Vector2.RIGHT.rotated(TAU * i / 5.0) * e.r * 0.5, "t": 0.0, "dur": 0.5, "c": Color(0.5, 0.45, 0.45)})
			Sfx.play("boom", -4.0)
			shake = maxf(shake, 5.0)
	fx = fx.filter(func(e): return e.t < e.dur or (e.k == "meteor" and not e.has("done")))
	for t in texts:
		t.t += delta
	texts = texts.filter(func(t): return t.t < 0.7)


func _text(p: Vector2, s: String, c: Color, size: int) -> void:
	if texts.size() < 36 or (size >= 26 and texts.size() < 50):
		texts.append({"pos": p, "s": s, "c": c, "size": size, "t": 0.0, "vx": randf_range(-20, 20)})


# ================================================================== NIVELES

func _check_level() -> void:
	if xp >= xp_next and state == "play":
		xp -= xp_next
		level += 1
		xp_next = int(5 + level * 3.2 + pow(level, 1.55))
		Sfx.play("levelup")
		_build_choices()
		_show_levelup()


func _build_choices() -> void:
	var pool: Array = []
	var wcount := 0
	for id in skills.keys():
		if Data.SKILLS[id].type == "weapon":
			wcount += 1
	for id in Data.SKILLS.keys():
		var s: Dictionary = Data.SKILLS[id]
		var lv: int = skills.get(id, 0)
		if lv >= Data.MAX_SKILL:
			continue
		if lv == 0 and s.type == "weapon" and wcount >= 6:
			continue
		var weight := 3 if lv > 0 else 2
		for w in range(weight):
			pool.append(id)
	pool.shuffle()
	choices = []
	for id in pool:
		if not choices.has(id):
			choices.append(id)
		if choices.size() == 3:
			break
	if choices.is_empty():
		choices = ["_heal", "_gold"]


func _pick(id: String) -> void:
	Sfx.play("upgrade")
	if id == "_heal":
		hp = max_hp
	elif id == "_gold":
		run_gold += 25
	else:
		skills[id] = skills.get(id, 0) + 1
		timers[id] = 0.2
		match id:
			"heart":
				max_hp *= 1.2
				hp = minf(max_hp, hp + max_hp * 0.3)
			"boots": speed *= 1.1
			"magnet": magnet *= 1.4
			"fury": dmg_mult *= 1.12
			"shield": defense += 3.0
	_close_overlay()
	state = "play"
	_refresh_skills()
	_check_level()


func _end(win: bool) -> void:
	state = "end"
	joy_on = false
	var minutes := int(time / 60.0)
	var gold := run_gold + kills / 4 + minutes * 15 + (150 if win else 0)
	Save.gold += gold
	Save.games += 1
	Save.best_time = maxf(Save.best_time, time)
	Save.best_kills = maxi(Save.best_kills, kills)
	for it in run_loot:
		Save.add_item(it)
	Save.last_loot = run_loot.duplicate()
	Save.save_game()
	Sfx.play("levelup" if win else "gameover")
	_show_results(win, gold)


# ================================================================== DIBUJO

func _spr(t: Texture2D, p: Vector2, sc: float, flip := 1.0, rot := 0.0, mod := Color.WHITE, ay := 1.0, sy := 1.0) -> void:
	var s := t.get_size()
	draw_set_transform(p, rot, Vector2(sc * flip / sy, sc * sy))
	draw_texture(t, Vector2(-s.x / 2.0, -s.y * ay), mod)


func _hash(x: int, y: int) -> int:
	var h := (x * 374761393 + y * 668265263) & 0x7fffffff
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff


func _draw() -> void:
	var vs := get_viewport_rect().size
	var view := Rect2(pos - vs / 2.0 - Vector2(64, 64), vs + Vector2(128, 128))
	# suelo
	var g := T("grass")
	var gs := g.get_size()
	var o := Vector2(floor(view.position.x / gs.x) * gs.x, floor(view.position.y / gs.y) * gs.y)
	draw_texture_rect(g, Rect2(o, view.size + gs * 2.0), true)
	# decoraciones
	var tall: Array = []
	var cx0 := int(floor((view.position.x - 60) / DECO_CELL))
	var cy0 := int(floor((view.position.y - 60) / DECO_CELL))
	var cx1 := int(ceil((view.end.x + 60) / DECO_CELL))
	var cy1 := int(ceil((view.end.y + 120) / DECO_CELL))
	for cy in range(cy0, cy1):
		for cx in range(cx0, cx1):
			var h := _hash(cx, cy)
			if h % 100 > 38 or (absi(cx) <= 1 and absi(cy) <= 1):
				continue
			var p := Vector2(cx * DECO_CELL + float(h % 97) / 97.0 * DECO_CELL, cy * DECO_CELL + float((h >> 8) % 89) / 89.0 * DECO_CELL)
			if h % 100 < 16:
				tall.append([p, TALL_DECO[(h >> 4) % TALL_DECO.size()], (h >> 3) % 2 == 0])
			else:
				_spr(T(FLAT_DECO[(h >> 5) % FLAT_DECO.size()]), p, 0.5, 1.0 if h % 2 == 0 else -1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# avisos de jefes en el suelo
	for e in fx:
		if e.k == "warn":
			var pr: float = e.t / e.dur
			_spr(T("fx_warn"), e.pos, e.r * 2.0 / 256.0, 1.0, 0.0, Color(1, 1, 1, 0.5 + 0.5 * pr), 0.5, 0.5)
			_spr(T("fx_glow"), e.pos, e.r * 2.0 * pr / 64.0, 1.0, 0.0, Color(1, 0.2, 0.2, 0.35), 0.5, 0.5)
		elif e.k == "line":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var a: Vector2 = e.pos
			var b: Vector2 = e.pos + e.dir * e.len
			draw_line(a, b, Color(1, 0.2, 0.2, 0.25 + 0.3 * e.t / e.dur), 60.0)
			draw_line(a, b, Color(1, 0.3, 0.3, 0.6), 4.0)
		elif e.k == "meteor" and e.t > 0.0:
			var pr2: float = clampf(e.t / e.dur, 0.0, 1.0)
			_spr(T("fx_warn"), e.pos, e.r * 2.0 / 256.0, 1.0, 0.0, Color(1, 0.6, 0.2, 0.8), 0.5, 0.5)
			_spr(T("fx_shadow"), e.pos, e.r * 1.6 * pr2 / 128.0, 1.0, 0.0, Color(0, 0, 0, 0.35), 0.5)
	# aura
	if skills.has("aura"):
		var lv: int = skills.aura
		var rad := 85.0 + 18.0 * (int(lv >= 2) + int(lv >= 4))
		var pul := 1.0 + sin(time * 4.0) * 0.03
		_spr(T("fx_aura"), pos, rad * 2.0 * pul / 256.0, 1.0, 0.0, Color(1, 1, 1, 0.75), 0.5, 0.55)
	# objetos
	for p in pickups:
		var bob := sin(time * 5.0 + p.pos.x * 0.05) * 3.0
		_spr(T("fx_shadow"), p.pos, 0.22, 1.0, 0.0, Color(0, 0, 0, 0.2), 0.5)
		match p.k:
			"gem":
				var gt := "gem_blue" if p.val < 3 else ("gem_green" if p.val < 10 else "gem_red")
				_spr(T(gt), p.pos + Vector2(0, bob), 0.5)
			"coin": _spr(T("coin"), p.pos + Vector2(0, bob), 0.55)
			"meat": _spr(T("meat"), p.pos + Vector2(0, bob), 0.6)
			"magnet": _spr(T("s_magnet"), p.pos + Vector2(0, bob), 0.35)
			"chest":
				_spr(T("fx_glow"), p.pos + Vector2(0, -20), 2.2, 1.0, 0.0, Color(1, 0.85, 0.3, 0.5 + 0.2 * sin(time * 6.0)), 0.5)
				_spr(T("chest"), p.pos + Vector2(0, bob), 0.8)
	# sombras
	_spr(T("fx_shadow"), pos, 0.6, 1.0, 0.0, Color(0, 0, 0, 0.28), 0.5)
	for z in zombies:
		_spr(T("fx_shadow"), z.pos, z.r / 26.0, 1.0, 0.0, Color(0, 0, 0, 0.28), 0.5)
	# todo lo que tiene altura, ordenado por Y
	var items: Array = []
	for d in tall:
		items.append([d[0].y, 0, d])
	for z in zombies:
		items.append([z.pos.y, 1, z])
	items.append([pos.y, 2, null])
	items.sort_custom(func(a, b): return a[0] < b[0])
	for it in items:
		match it[1]:
			0:
				var d: Array = it[2]
				_spr(T(d[1]), d[0], 0.5 if d[1] != "e_tree" and d[1] != "e_pine" else 0.75, 1.0 if d[2] else -1.0)
			1:
				_draw_zombie(it[2])
			2:
				_draw_hero()
	# proyectiles
	for s in shots:
		if s.k == "kunai":
			_spr(T("fx_kunai"), s.pos, 0.6, 1.0, s.vel.angle(), Color.WHITE, 0.5)
		else:
			_spr(T("fx_boomerang"), s.pos + Vector2(0, -16), 0.6 * s.size, 1.0, time * 18.0, Color.WHITE, 0.5)
	for s in eshots:
		var tint: Color = s.get("tint", Color.WHITE)
		_spr(T(s.k), s.pos, 0.7 if s.k == "fx_acid" else 0.55, 1.0, 0.0, tint, 0.5)
	# espadas de fuego
	if skills.has("fire"):
		var lv: int = skills.fire
		var n := 2 + int(lv >= 2) + int(lv >= 4) + (2 if lv >= 5 else 0)
		var rad := 78.0 + (22.0 if lv >= 3 else 0.0)
		var spd := 3.2 + (1.4 if lv >= 3 else 0.0)
		for i in range(n):
			var a := orbit_ang * spd + TAU * i / n
			var p := pos + Vector2(0, -18) + Vector2.RIGHT.rotated(a) * rad
			_spr(T("fx_glow"), p, 1.0, 1.0, 0.0, Color(1, 0.5, 0.1, 0.45), 0.5)
			_spr(T("fx_firesword"), p, 0.8, 1.0, a + PI / 2.0, Color.WHITE, 0.5)
	# efectos
	for e in fx:
		_draw_fx(e)
	# barra de vida del heroe (como en las referencias)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var bp := pos + Vector2(-26, -92)
	draw_rect(Rect2(bp - Vector2(3, 3), Vector2(58, 14)), UI.OUTLINE)
	draw_rect(Rect2(bp, Vector2(52, 8)), Color("#3a2a3a"))
	draw_rect(Rect2(bp, Vector2(52 * clampf(hp / max_hp, 0.0, 1.0), 8)), Color("#4ade4a") if hp > max_hp * 0.3 else Color("#ff4a4a"))
	# numeros de dano
	for t in texts:
		var pr3: float = t.t / 0.7
		var p: Vector2 = t.pos + Vector2(t.vx * pr3, -40.0 * pr3 + 30.0 * pr3 * pr3)
		var sc := 1.0 + (0.4 * (1.0 - pr3 * 5.0) if pr3 < 0.2 else 0.0)
		var col: Color = t.c
		col.a = 1.0 - maxf(0.0, pr3 - 0.6) / 0.4
		var fs := int(t.size * sc)
		draw_string_outline(font, p - Vector2(40, 0), t.s, HORIZONTAL_ALIGNMENT_CENTER, 80, fs, 7, Color(UI.OUTLINE, col.a))
		draw_string(font, p - Vector2(40, 0), t.s, HORIZONTAL_ALIGNMENT_CENTER, 80, fs, col)


func _draw_hero() -> void:
	if hurt_cd > 0.0 and int(time * 24.0) % 2 == 0:
		pass
	var bob := -absf(sin(time * 11.0)) * 4.0 if moving else sin(time * 3.0) * 1.0
	var rot := sin(time * 11.0) * 0.06 if moving else 0.0
	var sq := 1.0 + (sin(time * 22.0) * 0.03 if moving else sin(time * 3.0) * 0.02)
	var p := pos + Vector2(0, bob)
	# arma detras si mira hacia arriba
	var swinging := swing_t < swing_dur
	var wang := -0.9 if face > 0 else PI + 0.9
	if swinging:
		var pr := swing_t / swing_dur
		var e := 1.0 - pow(1.0 - pr, 3.0)
		if style.arc >= 360.0:
			wang = swing_ang + e * TAU
		elif style.arc < 60.0:
			wang = swing_ang
		else:
			var half := deg_to_rad(style.arc) / 2.0
			wang = swing_ang - half + e * half * 2.0
	var hand := p + Vector2(face * 12.0, -22.0)
	var thrust := 0.0
	if swinging and style.arc < 60.0:
		thrust = sin(swing_t / swing_dur * PI) * 26.0
	var draw_weapon := func():
		var flipw := -1.0 if cos(wang) < 0.0 else 1.0
		var ws := held_tex.get_size()
		draw_set_transform(hand + Vector2.RIGHT.rotated(wang) * thrust, wang, Vector2(0.5, 0.5 * flipw))
		draw_texture(held_tex, Vector2(-ws.x * 0.1, -ws.y / 2.0))
	var behind := sin(wang) < -0.3
	if behind:
		draw_weapon.call()
	_spr(hero_tex, p, 0.5, face, rot, Color.WHITE, 1.0, sq)
	if hurt_cd > 0.0:
		_spr(hero_w, p, 0.5, face, rot, Color(1, 0.3, 0.3, hurt_cd * 1.2), 1.0, sq)
	if not behind:
		draw_weapon.call()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_zombie(z: Dictionary) -> void:
	var w: float = z.wob
	var ph: float = z.ph
	var tt := time * 9.0 * w + ph
	var bob := -absf(sin(tt)) * 3.0
	var rot := sin(tt) * 0.09
	var sq := 1.0 + sin(tt * 2.0) * 0.04
	var mod := Color(0.65, 0.85, 1.0) if z.slow > 0.0 else Color.WHITE
	var sc: float = z.scale
	if z.boss:
		bob = -absf(sin(time * 5.0)) * 4.0
		rot = sin(time * 5.0) * 0.04
		if z.get("phase", "") == "tele":
			sq = 0.88 + 0.08 * sin(time * 40.0)
			rot = 0.0
		elif z.get("phase", "") == "charge":
			rot = z.face * 0.25
	if z.kind == "bomber":
		var pulse := 1.0 + sin(time * 12.0 + ph) * 0.05
		sc *= pulse
	var p: Vector2 = z.pos + Vector2(0, bob)
	_spr(z.tex, p, sc, z.face, rot, mod, 1.0, sq)
	if z.flash > 0.0:
		_spr(z.wtex, p, sc, z.face, rot, Color(1, 1, 1, z.flash * (0.35 if z.boss else 0.75)), 1.0, sq)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not z.boss and z.hp < z.maxhp:
		var h: float = z.tex.get_size().y * sc
		var bw: float = 34.0 * sc / 0.5
		var bp: Vector2 = z.pos + Vector2(-bw / 2.0, -h - 10.0)
		draw_rect(Rect2(bp - Vector2(2, 2), Vector2(bw + 4, 8)), UI.OUTLINE)
		draw_rect(Rect2(bp, Vector2(bw * clampf(z.hp / z.maxhp, 0.0, 1.0), 4)), Color("#ff4a4a"))


func _draw_fx(e: Dictionary) -> void:
	var pr: float = clampf(e.t / e.dur, 0.0, 1.0)
	if e.t < 0.0:
		return
	match e.k:
		"slash":
			var st := T("fx_slash")
			var sc: float = e.r / 208.0 * (0.85 + 0.25 * pr)
			var a: float = 1.0 - pr * pr
			if e.full:
				for i in range(3):
					draw_set_transform(e.pos, e.ang + TAU * i / 3.0 + pr * 2.0, Vector2(sc, sc))
					draw_texture(st, Vector2(-32, -128), Color(1, 1, 1, a))
			elif e.narrow:
				draw_set_transform(e.pos, e.ang, Vector2(sc * 1.15, sc * 0.38))
				draw_texture(st, Vector2(-32, -128), Color(1, 1, 1, a))
			else:
				draw_set_transform(e.pos, e.ang + (pr - 0.5) * 0.5, Vector2(sc, sc))
				draw_texture(st, Vector2(-32, -128), Color(1, 1, 1, a))
		"ring":
			var r: float = e.r * (0.3 + 0.7 * (1.0 - pow(1.0 - pr, 2.0)))
			_spr(T(e.tex), e.pos, r * 2.0 / 256.0, 1.0, 0.0, Color(1, 1, 1, 1.0 - pr), 0.5, 0.6)
		"glow":
			_spr(T("fx_glow"), e.pos, e.r * 2.0 / 64.0 * (0.6 + 0.4 * pr), 1.0, 0.0, Color(e.c, 0.8 * (1.0 - pr)), 0.5)
		"bolt":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_polyline(e.pts, Color(0.4, 0.85, 1.0, 0.45 * (1.0 - pr)), 14.0)
			draw_polyline(e.pts, Color(1.0, 0.97, 0.6, 1.0 - pr), 5.0)
			draw_polyline(e.pts, Color(1, 1, 1, 1.0 - pr), 2.0)
		"spark":
			_spr(T("fx_spark"), e.pos, 0.8 + pr, 1.0, pr * 2.0, Color(e.c, 1.0 - pr), 0.5)
		"puff":
			_spr(T("fx_puff"), e.pos, 0.45 + 0.5 * pr, 1.0, pr, Color(e.c, 0.9 * (1.0 - pr)), 0.5)
		"meteor":
			var fp: Vector2 = e.pos + Vector2(140.0, -520.0) * (1.0 - pr)
			_spr(T("fx_glow"), fp, 2.4, 1.0, 0.0, Color(1, 0.5, 0.1, 0.6), 0.5)
			for i in range(4):
				var tp := fp + Vector2(140.0, -520.0).normalized() * 18.0 * (i + 1)
				_spr(T("fx_fireball"), tp, 0.9 - i * 0.18, 1.0, 0.0, Color(1, 1, 1, 0.5 - i * 0.1), 0.5)
			_spr(T("fx_fireball"), fp, 1.1, 1.0, 0.0, Color.WHITE, 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ================================================================== HUD

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)

	joy_draw = Control.new()
	joy_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	joy_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_draw.draw.connect(func():
		if joy_on and state == "play":
			var b := T("u_joy_base")
			var k := T("u_joy_knob")
			joy_draw.draw_texture(b, joy_origin - b.get_size() / 2.0)
			joy_draw.draw_texture(k, joy_origin + joy_vec * 55.0 - k.get_size() / 2.0))
	hud.add_child(joy_draw)

	# arriba a la izquierda: retrato, nivel y experiencia
	var top := UI.hbox(8)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 12
	top.offset_top = 12
	top.offset_right = -12
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top)
	var port := PanelContainer.new()
	var ps := UI.box(Color("#f3c98a"), UI.OUTLINE, 14, 4, 4)
	ps.set_content_margin_all(2)
	port.add_theme_stylebox_override("panel", ps)
	port.add_child(UI.icon("hero_head", 56))
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(port)
	var lv := UI.vbox(2)
	lv.custom_minimum_size = Vector2(150, 0)
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(lv)
	var np := PanelContainer.new()
	var nps := UI.box(Color("#3a7a4a"), UI.OUTLINE, 8, 3, 0)
	nps.set_content_margin_all(2)
	nps.content_margin_left = 10
	np.add_theme_stylebox_override("panel", nps)
	np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	np.add_child(UI.label("Leyenda", 18))
	lv.add_child(np)
	lbl_level = UI.label("Nv 1", 16)
	lv.add_child(lbl_level)
	xp_bar = UI.bar(Color("#4ab8ff"), Color("#2a1f33"), 14)
	lv.add_child(xp_bar)
	# centro: tiempo
	var mid := UI.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(mid)
	lbl_time = UI.label("00:00", 34)
	lbl_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(lbl_time)
	var kr := UI.hbox(4)
	kr.alignment = BoxContainer.ALIGNMENT_CENTER
	kr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kr.add_child(UI.icon("u_skull", 24))
	lbl_kills = UI.label("0", 20)
	kr.add_child(lbl_kills)
	kr.add_child(UI.icon("coin", 24))
	lbl_gold = UI.label("0", 20, Color("#ffd84a"))
	kr.add_child(lbl_gold)
	mid.add_child(kr)
	# pausa
	var pb := UI.button("", Color("#5a8fe0"), 20, Vector2(60, 60))
	pb.icon = T("u_pause")
	pb.expand_icon = true
	pb.add_theme_constant_override("icon_max_width", 32)
	pb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pb.pressed.connect(_show_pause)
	top.add_child(pb)

	# barra del jefe
	boss_panel = UI.vbox(2)
	boss_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_panel.offset_top = 104
	boss_panel.offset_left = 50
	boss_panel.offset_right = -50
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_panel.visible = false
	hud.add_child(boss_panel)
	boss_name = UI.label("", 22, Color("#ff8a8a"))
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_panel.add_child(boss_name)
	boss_bar = UI.bar(Color("#e03a4a"), Color("#2a1f33"), 22)
	boss_panel.add_child(boss_bar)

	# abajo: habilidades
	skill_row = HFlowContainer.new()
	skill_row.add_theme_constant_override("h_separation", 6)
	skill_row.add_theme_constant_override("v_separation", 6)
	skill_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	skill_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skill_row.offset_left = 10
	skill_row.offset_top = -60
	skill_row.offset_bottom = -12
	skill_row.offset_right = -10
	skill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(skill_row)


func _refresh_skills() -> void:
	for c in skill_row.get_children():
		c.queue_free()
	for id in skills.keys():
		var s: Dictionary = Data.SKILLS[id]
		var p := PanelContainer.new()
		var sb := UI.box(Color(0.1, 0.07, 0.15, 0.7), s.color.darkened(0.2), 10, 3, 0)
		sb.set_content_margin_all(2)
		p.add_theme_stylebox_override("panel", sb)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := UI.icon(s.icon, 40)
		p.add_child(ic)
		var l := UI.label(str(skills[id]), 14)
		l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		l.position = Vector2(30, 26)
		ic.add_child(l)
		skill_row.add_child(p)


func _update_hud() -> void:
	lbl_time.text = UI.fmt_time(time)
	lbl_kills.text = str(kills)
	lbl_gold.text = str(run_gold)
	lbl_level.text = "Nv %d" % level
	xp_bar.max_value = xp_next
	xp_bar.value = xp
	if boss != null:
		boss_bar.max_value = boss.maxhp
		boss_bar.value = maxf(0.0, boss.hp)


func _banner(text: String, color: Color) -> void:
	var l := UI.label(text, 40, color, 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.offset_left = 20
	l.offset_right = -20
	l.offset_top = 250
	hud.add_child(l)
	l.pivot_offset = Vector2(250, 25)
	l.scale = Vector2(0.3, 0.3)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


# ------------------------------------------------------------------ VENTANAS

func _open_overlay(dim_color := Color(0.05, 0.02, 0.12, 0.78)) -> VBoxContainer:
	_close_overlay()
	joy_on = false
	joy_vec = Vector2.ZERO
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(overlay)
	var dim := ColorRect.new()
	dim.color = dim_color
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(cc)
	var v := UI.vbox(14)
	v.custom_minimum_size = Vector2(480, 0)
	cc.add_child(v)
	return v


func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null


func _show_levelup() -> void:
	state = "levelup"
	var v := _open_overlay()
	var t := UI.label("¡SUBISTE DE NIVEL!", 44, Color("#ffcf3a"), 10)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	UI.pop.call_deferred(t)
	var st := UI.label("Elige una mejora", 22)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	var i := 0
	for id in choices:
		var card := _skill_card(id)
		v.add_child(card)
		UI.pop.call_deferred(card, 0.08 + i * 0.08)
		i += 1


func _skill_card(id: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(480, 128)
	var name := ""
	var desc := ""
	var icon := ""
	var col := Color("#ffcf3a")
	var lv := 0
	var is_new := false
	var kind := ""
	if id == "_heal":
		name = "Curación total"
		desc = "Recuperas toda la vida"
		icon = "meat"
	elif id == "_gold":
		name = "Bolsa de oro"
		desc = "+25 de oro"
		icon = "coin"
	else:
		var s: Dictionary = Data.SKILLS[id]
		lv = skills.get(id, 0)
		is_new = lv == 0
		name = s.name
		var ds: Array = s.desc
		desc = ds[mini(lv, ds.size() - 1)]
		icon = s.icon
		col = s.color
		kind = "ARMA" if s.type == "weapon" else "PASIVA"
	var sb := UI.box(Color("#f3e3c3"), UI.OUTLINE, 22, 4, 6)
	sb.border_width_bottom = 9
	var sbh := sb.duplicate()
	sbh.bg_color = Color("#fff3d8")
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	var h := UI.hbox(14)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 14
	h.offset_right = -14
	h.offset_top = 10
	h.offset_bottom = -14
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var fr := PanelContainer.new()
	var fs := UI.box(col.darkened(0.35), UI.OUTLINE, 18, 4, 0)
	fs.set_content_margin_all(6)
	fr.add_theme_stylebox_override("panel", fs)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(UI.icon(icon, 80))
	h.add_child(fr)
	var vv := UI.vbox(2)
	vv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(vv)
	var top := UI.hbox(8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vv.add_child(top)
	top.add_child(UI.label(name, 26, Color("#3a2a3a"), 0))
	if is_new:
		var nl := UI.label("¡NUEVO!", 18, Color("#ffcf3a"), 6)
		top.add_child(nl)
	if kind != "":
		var stars := ""
		var max_lv := Data.MAX_SKILL
		for k in range(max_lv):
			stars += "★" if k < lv + 1 else "☆"
		var sl := UI.label(stars, 20, Color("#f0a818"), 0)
		vv.add_child(sl)
	var dl := UI.label(desc, 18, Color("#6a4a3a"), 0)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD
	vv.add_child(dl)
	b.pressed.connect(func(): _pick(id))
	return b


func _show_pause() -> void:
	if state != "play":
		return
	state = "pause"
	var v := _open_overlay()
	var t := UI.label("PAUSA", 56, Color.WHITE, 10)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for id in skills.keys():
		var ic := UI.icon(Data.SKILLS[id].icon, 56)
		var l := UI.label(str(skills[id]), 18)
		l.position = Vector2(40, 34)
		ic.add_child(l)
		g.add_child(ic)
	var cc := CenterContainer.new()
	cc.add_child(g)
	v.add_child(cc)
	var c := UI.button("CONTINUAR", Color("#4ac25a"), 32, Vector2(0, 80))
	c.pressed.connect(func():
		_close_overlay()
		state = "play")
	v.add_child(c)
	var q := UI.button("RENDIRSE", Color("#e05a4a"), 26, Vector2(0, 64))
	q.pressed.connect(func():
		_close_overlay()
		_end(false))
	v.add_child(q)


func _show_results(win: bool, gold: int) -> void:
	var v := _open_overlay(Color(0.25, 0.02, 0.05, 0.75) if not win else Color(0.02, 0.15, 0.05, 0.75))
	var t := UI.label("¡VICTORIA!" if win else "¡TE ATRAPARON!", 52, Color("#ffcf3a") if win else Color("#ff6a6a"), 12)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	UI.pop.call_deferred(t)
	var p := UI.panel(Color("#f3e3c3"), UI.OUTLINE, 24)
	v.add_child(p)
	var pv := UI.vbox(10)
	p.add_child(UI.margin(pv, 16, 10, 16, 10))
	for row in [["fx_spark", "Tiempo", UI.fmt_time(time)], ["u_skull", "Zombis", str(kills)], ["s_fury", "Nivel", str(level)], ["coin", "Oro ganado", "+%d" % gold]]:
		var h := UI.hbox(10)
		h.add_child(UI.icon(row[0], 36))
		var l := UI.label(row[1], 24, Color("#5a3a2a"), 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UI.label(row[2], 28, Color("#3a2a3a"), 0))
		pv.add_child(h)
	if run_loot.size() > 0:
		pv.add_child(UI.label("Botín:", 22, Color("#5a3a2a"), 0))
		var lh := UI.hbox(8)
		for it in run_loot:
			var fr := PanelContainer.new()
			fr.add_theme_stylebox_override("panel", UI.box(Data.RARITY[it.r].color, UI.OUTLINE, 12, 3, 3))
			fr.add_child(UI.icon(Data.ITEMS[it.type].icon, 52))
			lh.add_child(fr)
		pv.add_child(lh)
	var b := UI.button("CONTINUAR", Color("#ff7a2a"), 32, Vector2(0, 80))
	b.pressed.connect(func():
		Save.last_loot = []
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	v.add_child(b)
