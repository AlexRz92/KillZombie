extends Node3D
## Partida 3D: sobrevive a las hordas, sube de nivel, vence jefes.
## La logica trabaja en el plano XZ con Vector2 (x, z). 1 unidad ~ 40 cm (el heroe mide 2.5).

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const WorldScript = preload("res://scripts/world.gd")
const FxScript = preload("res://scripts/fx.gd")

const MAX_ENEMIES := 90
const MAX_GEMS := 160
const CELL := 2.0
const CAM_OFFSET := Vector3(0, 13.5, 12.0)

var state := "play"   # play, levelup, pause, end
var time := 0.0
var kills := 0
var run_gold := 0
var run_loot: Array = []
var next_id := 1

# heroe
var hero_id := "knight"
var hdef: Dictionary
var style: Dictionary
var pos := Vector2.ZERO
var facing := 0.0
var moving := false
var hp := 100.0
var max_hp := 100.0
var base_atk := 10.0
var defense := 0.0
var crit := 0.05
var speed := 5.4
var cdr := 0.0
var dmg_mult := 1.0
var magnet := 1.0
var hurt_cd := 0.0
var level := 1
var xp := 0
var xp_next := 6
var hero: Dictionary
var htree: AnimationTree
var hblend := 0.0
var aim_lock := 0.0

var skills := {"slash": 1}
var timers := {}
var orbit_ang := 0.0
var aura_t := 0.0
var orbit_nodes: Array = []
var aura_node: MeshInstance3D

var enemies: Array = []
var pool := {}           # modelo -> [personajes libres]
var dying: Array = []
var shots: Array = []
var eshots: Array = []
var pickups: Array = []
var timed: Array = []    # meteoros y golpes con retraso
var sweeps: Array = []   # cortes en curso
var swing_rev := false
var hitstop_cd := 0.0
var aura_em: CPUParticles3D
var spawn_acc := 0.0
var boss_idx := 0
var boss = null
var horde_t := 60.0
var shake := 0.0
var choices: Array = []

# nodos
var world: WorldScript
var fx: FxScript
var cam: Camera3D
var hud: Control
var lbl_time: Label
var lbl_kills: Label
var lbl_gold: Label
var lbl_level: Label
var xp_bar: ProgressBar
var hp_bar: ProgressBar
var boss_panel: Control
var boss_bar: ProgressBar
var boss_name: Label
var skill_row: HFlowContainer
var joy_draw: Control
var overlay: Control
var portrait_vp: SubViewport

var joy_on := false
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO

var _mesh_cache := {}


# ================================================================== INICIO

func _ready() -> void:
	randomize()
	world = WorldScript.new()
	add_child(world)
	fx = FxScript.new()
	add_child(fx)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 40.0
	cam.near = 1.0
	cam.far = 90.0
	add_child(cam)
	cam.position = Vector3(pos.x, 0, pos.y) + CAM_OFFSET
	cam.look_at(Vector3(pos.x, 0.8, pos.y))

	hero_id = Save.hero
	hdef = Data.HEROES[hero_id]
	style = hdef.style
	var st := Save.hero_stats()
	max_hp = st.hp
	hp = max_hp
	base_atk = st.atk
	defense = st.def
	crit = st.crit
	speed = 5.4 * (1.0 + st.spd)
	cdr = st.cdr
	for k in Data.SKILLS.keys():
		timers[k] = 0.5
	_make_hero()
	_build_hud()
	_refresh_skills()
	world.update(pos)
	# precarga de enemigos para evitar tirones
	for i in range(14):
		for m in ["zA", "zB", "zC", "zD"]:
			if i < 4:
				_release(_new_enemy_model(m), m)
	Sfx.start_music()
	_banner("¡SOBREVIVE!", Color("#ffcf3a"))


func _make_hero() -> void:
	var def := {"model": hdef.model, "weapon_r": hdef.get("weapon_r", ""), "weapon_l": hdef.get("weapon_l", "")}
	hero = Models.character(def, true)
	add_child(hero.root)
	var ap: AnimationPlayer = hero.anim
	htree = AnimationTree.new()
	hero.model.add_child(htree)
	htree.anim_player = htree.get_path_to(ap)
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace1D.new()
	var a_idle := AnimationNodeAnimation.new()
	a_idle.animation = "Idle_A" if style.type == "melee" else "Idle_B"
	var a_run := AnimationNodeAnimation.new()
	a_run.animation = "Running_A"
	loco.add_blend_point(a_idle, 0.0)
	loco.add_blend_point(a_run, 1.0)
	var atk := AnimationNodeAnimation.new()
	atk.animation = style.anim
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.06
	shot.fadeout_time = 0.15
	shot.filter_enabled = true
	for b in ["spine", "chest", "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l", "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r", "head"]:
		shot.set_filter_path(NodePath("Rig_Medium/Skeleton3D:" + b), true)
	var hit := AnimationNodeAnimation.new()
	hit.animation = "Hit_A"
	var hshot := AnimationNodeOneShot.new()
	hshot.fadein_time = 0.05
	hshot.fadeout_time = 0.1
	var ts := AnimationNodeTimeScale.new()
	bt.add_node("loco", loco)
	bt.add_node("atk", atk)
	bt.add_node("shot", shot)
	bt.add_node("hit", hit)
	bt.add_node("hshot", hshot)
	bt.add_node("ts", ts)
	bt.connect_node("ts", 0, "atk")
	bt.connect_node("shot", 0, "loco")
	bt.connect_node("shot", 1, "ts")
	bt.connect_node("hshot", 0, "shot")
	bt.connect_node("hshot", 1, "hit")
	bt.connect_node("output", 0, "hshot")
	htree.tree_root = bt
	htree.active = true
	var atk_len: float = ap.get_animation(style.anim).length
	htree.set("parameters/ts/scale", clampf(atk_len / maxf(0.35, style.cd * 0.9), 1.0, 2.6))
	# anillo bajo el heroe
	var ring := fx.flat("fx_aura", Vector3.ZERO, 2.0, Color(hdef.color, 0.6), true)
	ring.reparent(hero.root, false)
	ring.position = Vector3(0, 0.04, 0)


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
		_update_enemies(delta)
		_update_skills(delta)
		_update_sweeps(delta)
		hitstop_cd = maxf(0.0, hitstop_cd - delta)
		_update_shots(delta)
		_update_eshots(delta)
		_update_pickups(delta)
		_update_timed(delta)
		enemies = enemies.filter(func(z): return not z.dead)
		_check_level()
		if time >= Data.WIN_TIME and state == "play":
			_end(true)
		_update_hud()
	_update_dying(delta)
	world.update(pos, delta)
	shake = maxf(0.0, shake - delta * 2.2)
	var target := Vector3(pos.x, 0, pos.y) + CAM_OFFSET
	cam.position = cam.position.lerp(target, minf(1.0, delta * 8.0))
	cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1) * 0.5, randf_range(-1, 1)) * shake * 0.12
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
	pos = world.push_out(pos, 0.6)
	aim_lock = maxf(0.0, aim_lock - delta)
	if moving and aim_lock <= 0.0:
		facing = lerp_angle(facing, atan2(v.x, v.y), minf(1.0, delta * 14.0))
	hblend = move_toward(hblend, v.length() if moving else 0.0, delta * 6.0)
	htree.set("parameters/loco/blend_position", hblend)
	hero.root.position = Vector3(pos.x, 0, pos.y)
	hero.root.rotation.y = facing
	hurt_cd = maxf(0.0, hurt_cd - delta)
	if hurt_cd <= 0.0 and hero.meshes[0].material_overlay != null:
		Models.set_overlay(hero.meshes, null)
	orbit_ang += delta


func _hp_scale() -> float:
	return 1.0 + time / 70.0 + pow(time / 260.0, 2.0)


## Punto de aparicion fuera de la pantalla.
func _spawn_point(extra := 3.0) -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	var corners: Array = []
	for c in [Vector2(0, 0), Vector2(vs.x, 0), Vector2(vs.x, vs.y), Vector2(0, vs.y)]:
		var o := cam.project_ray_origin(c)
		var d := cam.project_ray_normal(c)
		var t := -o.y / d.y if absf(d.y) > 0.01 else 30.0
		var p := o + d * minf(t, 60.0)
		corners.append(Vector2(p.x, p.z))
	var i := randi() % 4
	var a: Vector2 = corners[i]
	var b: Vector2 = corners[(i + 1) % 4]
	var p := a.lerp(b, randf())
	var center: Vector2 = (corners[0] + corners[2]) / 2.0
	return p + (p - center).normalized() * extra


func _update_spawns(delta: float) -> void:
	if boss == null:
		var bt: float = Data.BOSS_TIMES[boss_idx] if boss_idx < Data.BOSS_TIMES.size() else 480.0 + 60.0 * (boss_idx - 3)
		if time >= bt:
			_spawn_boss()
	var rate := 1.0 + time / 18.0
	if boss != null:
		rate *= 0.45
	spawn_acc += rate * delta
	while spawn_acc >= 1.0:
		spawn_acc -= 1.0
		if enemies.size() < MAX_ENEMIES:
			_spawn(_pick_kind(), _spawn_point())
	horde_t -= delta
	if horde_t <= 0.0:
		horde_t = 60.0
		_banner("¡HORDA!", Color("#ff6a4a"))
		Sfx.play("roar", -6.0)
		var n := 14 + int(time / 30.0)
		for i in range(n):
			if enemies.size() >= MAX_ENEMIES:
				break
			_spawn("runner" if i % 3 == 0 else "normal", pos + Vector2.RIGHT.rotated(TAU * i / n) * 16.0)


func _pick_kind() -> String:
	var r := randf()
	if time > 150.0 and r < 0.08: return "bomber"
	if time > 100.0 and r < 0.17: return "brute"
	if time > 75.0 and r < 0.28: return "spitter"
	if time > 20.0 and r < 0.42: return "skeleton"
	if time > 40.0 and r < 0.58: return "runner"
	return "normal"


func _new_enemy_model(m: String) -> Dictionary:
	var c := Models.character(Data.MODELS[m], false)
	var sh := fx.flat("fx_shadow", Vector3.ZERO, 1.0, Color(0, 0, 0, 0.4), false)
	sh.reparent(c.root, false)
	sh.position = Vector3(0, 0.03, 0)
	c["shadow"] = sh
	add_child(c.root)
	return c


func _get_model(m: String) -> Dictionary:
	var lst: Array = pool.get(m, [])
	if lst.size() > 0:
		var c: Dictionary = lst.pop_back()
		c.root.visible = true
		c.model.position = Vector3.ZERO
		c.model.scale = Vector3.ONE * float(Data.MODELS[m].get("scale", 1.0))
		return c
	return _new_enemy_model(m)


func _release(c: Dictionary, m: String) -> void:
	c.root.visible = false
	c.anim.stop()
	Models.set_overlay(c.meshes, null)
	if not pool.has(m):
		pool[m] = []
	pool[m].append(c)


func _spawn(kind: String, p: Vector2) -> Dictionary:
	var e: Dictionary = Data.ENEMIES[kind]
	var models: Array = e.models
	var m: String = models[randi() % models.size()]
	var c := _get_model(m)
	var hs := _hp_scale()
	var z := {"id": next_id, "kind": kind, "m": m, "c": c, "pos": p, "hp": e.hp * hs, "maxhp": e.hp * hs,
		"speed": e.speed * randf_range(0.9, 1.1), "r": e.r, "dmg": e.dmg * (1.0 + time / 240.0), "xp": e.xp,
		"flash": 0.0, "kb": Vector2.ZERO, "slow": 0.0, "hitcd": {}, "dead": false, "boss": false,
		"atk": randf_range(1.0, 2.5), "act": 0.0, "walk": e.walk, "attack": e.attack, "face": 0.0}
	c.shadow.scale = Vector3.ONE * e.r * 2.6
	c.anim.play(e.walk, 0.0, e.wspeed * randf_range(0.9, 1.1))
	c.anim.seek(randf() * 0.8, true)
	if kind == "bomber":
		Models.set_overlay(c.meshes, Models.glow_mat)
	next_id += 1
	enemies.append(z)
	_place_enemy(z)
	return z


func _spawn_boss() -> void:
	var b: Dictionary = Data.BOSSES[boss_idx % 3]
	var loop := 1.0 + float(boss_idx / 3) * 1.5
	var p := pos + Vector2.RIGHT.rotated(randf() * TAU) * 11.0
	var c := _new_enemy_model(b.model)
	c.shadow.scale = Vector3.ONE * b.r * 2.6
	var z := {"id": next_id, "kind": b.id, "m": b.model, "c": c, "pos": p, "hp": b.hp * loop * (1.0 + time / 300.0),
		"speed": b.speed, "r": b.r, "dmg": b.dmg * loop, "xp": 40, "flash": 0.0, "kb": Vector2.ZERO, "slow": 0.0,
		"hitcd": {}, "dead": false, "boss": true, "name": b.name, "atk": 2.5, "act": 0.0, "phase": "walk", "pt": 0.0,
		"dir": Vector2.ZERO, "atk2": 4.0, "walk": b.walk, "attack": b.attack, "face": 0.0}
	z["maxhp"] = z.hp
	c.anim.play(b.walk)
	next_id += 1
	enemies.append(z)
	boss = z
	boss_idx += 1
	boss_name.text = b.name
	boss_panel.visible = true
	Sfx.play("roar")
	shake = 1.6
	fx.ring(p, 4.5, Color(1, 0.35, 0.25), 0.6)
	fx.flash_light(Vector3(p.x, 2, p.y), Color(1, 0.3, 0.2), 6.0, 9.0, 0.5)
	_banner("¡JEFE: %s!" % b.name.to_upper(), Color("#ff4a5a"))


func _place_enemy(z: Dictionary) -> void:
	var c: Dictionary = z.c
	c.root.position = Vector3(z.pos.x, 0, z.pos.y)
	c.root.rotation.y = z.face


# ================================================================== ENEMIGOS

func _update_enemies(delta: float) -> void:
	var grid := {}
	for z in enemies:
		var key := Vector2i(int(floor(z.pos.x / CELL)), int(floor(z.pos.y / CELL)))
		if not grid.has(key):
			grid[key] = []
		grid[key].append(z)
	for z in enemies:
		if z.dead:
			continue
		var c: Dictionary = z.c
		if z.flash > 0.0:
			z.flash -= delta
			if z.flash <= 0.0:
				Models.set_overlay(c.meshes, Models.glow_mat if z.kind == "bomber" else (Models.freeze_mat if z.slow > 0.0 else null))
		if z.slow > 0.0:
			z.slow -= delta
			if z.slow <= 0.0 and z.flash <= 0.0:
				Models.set_overlay(c.meshes, null)
		z.act = maxf(0.0, z.act - delta)
		var to_p: Vector2 = pos - z.pos
		var dist := to_p.length()
		if dist > 40.0 and not z.boss:
			z.pos = _spawn_point()
			continue
		var dir: Vector2 = to_p / maxf(dist, 0.001)
		var sp: float = z.speed * (0.35 if z.slow > 0.0 else 1.0)
		var vel := dir * sp
		if z.boss:
			vel = _boss_ai(z, dir, dist, delta)
		elif z.kind == "spitter":
			z.atk -= delta
			if dist < 9.0:
				vel = Vector2.ZERO if dist > 6.0 else -dir * sp * 0.6
				if z.atk <= 0.0:
					z.atk = 2.6
					z.act = 0.6
					c.anim.play(z.attack, 0.1)
					_enemy_shot(z.pos, dir, z.dmg, "acid")
					Sfx.play("spit", -8.0)
		if z.act > 0.0 and not z.boss:
			vel *= 0.2
		var push := Vector2.ZERO
		var key := Vector2i(int(floor(z.pos.x / CELL)), int(floor(z.pos.y / CELL)))
		for ox in range(-1, 2):
			for oy in range(-1, 2):
				var lst = grid.get(key + Vector2i(ox, oy))
				if lst == null:
					continue
				for o in lst:
					if o == z:
						continue
					var d: Vector2 = z.pos - o.pos
					var rr: float = (z.r + o.r) * 0.85
					var l2 := d.length_squared()
					if l2 < rr * rr and l2 > 0.0001:
						var l := sqrt(l2)
						push += d / l * (rr - l) * (0.25 if z.boss else 1.0)
		z.pos += vel * delta + z.kb * delta + push * minf(1.0, delta * 8.0)
		z.kb = z.kb.move_toward(Vector2.ZERO, 30.0 * delta)
		if not z.boss:
			z.pos = world.push_out(z.pos, z.r * 0.7)
		if vel.length() > 0.05:
			z.face = lerp_angle(z.face, atan2(dir.x, dir.y), minf(1.0, delta * 8.0))
		# animacion: vuelve a caminar despues de atacar
		if z.act <= 0.0 and c.anim.current_animation != z.walk:
			c.anim.play(z.walk, 0.2)
		_place_enemy(z)
		if dist < z.r + 0.6:
			if z.kind == "bomber":
				_explode_bomber(z)
			elif hurt_cd <= 0.0:
				if z.act <= 0.0 and not z.boss:
					z.act = 0.5
					c.anim.play(z.attack, 0.08, 1.4)
				_hurt(z.dmg)


func _boss_ai(z: Dictionary, dir: Vector2, dist: float, delta: float) -> Vector2:
	var sp: float = z.speed * (0.5 if z.slow > 0.0 else 1.0)
	var c: Dictionary = z.c
	z.atk -= delta
	match z.kind:
		"king":
			if z.phase == "tele":
				z.pt -= delta
				if z.pt <= 0.0:
					z.phase = "walk"
					_shockwave(z.pos, 5.0, z.dmg * 1.3)
				return Vector2.ZERO
			if z.atk <= 0.0 and dist < 7.0:
				z.atk = 3.4
				z.phase = "tele"
				z.pt = 1.0
				c.anim.play(z.attack, 0.15, 0.9)
				z.act = 1.4
				fx.telegraph(z.pos, 5.0, 1.0)
				return Vector2.ZERO
			return dir * sp
		"necro":
			z.atk2 -= delta
			if z.atk <= 0.0:
				z.atk = 2.8
				c.anim.play("Ranged_Magic_Shoot", 0.1)
				z.act = 0.8
				for i in range(12):
					var a := TAU * i / 12.0 + time
					_enemy_shot(z.pos, Vector2.RIGHT.rotated(a), z.dmg * 0.7, "orb", 5.5)
				Sfx.play("spit")
			if z.atk2 <= 0.0:
				z.atk2 = 6.0
				c.anim.play("Ranged_Magic_Summon", 0.1)
				z.act = 1.2
				for i in range(6):
					if enemies.size() < MAX_ENEMIES + 20:
						var nz := _spawn("skeleton", z.pos + Vector2.RIGHT.rotated(TAU * i / 6.0) * 2.5)
						nz.c.anim.play("Skeletons_Awaken_Standing", 0.0)
						nz.act = 1.0
						fx.burst(Vector3(nz.pos.x, 0.3, nz.pos.y), Color(0.7, 0.4, 1.0), 8, 2.0, 0.8, 0.6)
			if z.act > 0.0:
				return Vector2.ZERO
			if dist < 6.0:
				return -dir * sp
			if dist > 9.0:
				return dir * sp
			return dir.orthogonal() * sp * 0.6
		"golem":
			if z.phase == "tele":
				z.pt -= delta
				if z.pt <= 0.0:
					z.phase = "charge"
					z.pt = 0.8
					c.anim.play("Running_A", 0.1, 1.6)
					Sfx.play("roar", -6.0)
				return Vector2.ZERO
			if z.phase == "charge":
				z.pt -= delta
				if z.pt <= 0.0:
					z.phase = "walk"
					c.anim.play(z.walk, 0.2)
					shake = 0.8
				z.face = atan2(z.dir.x, z.dir.y)
				return z.dir * 16.0
			if z.atk <= 0.0 and dist < 13.0:
				z.atk = 3.8
				z.phase = "tele"
				z.pt = 0.85
				z.dir = dir
				c.anim.play(z.attack, 0.1, 0.7)
				fx.line_warn(z.pos, dir, 13.0, 0.85)
				return Vector2.ZERO
			return dir * sp
	return dir * sp


func _enemy_shot(from: Vector2, dir: Vector2, dmg: float, kind: String, spd := 7.0) -> void:
	var n: MeshInstance3D
	if kind == "acid":
		n = _orb_mesh(Color(0.6, 1.0, 0.3), 0.32)
	else:
		n = _orb_mesh(Color(0.75, 0.4, 1.0), 0.38)
	add_child(n)
	n.position = Vector3(from.x, 1.2, from.y)
	eshots.append({"node": n, "pos": from, "vel": dir * spd, "dmg": dmg, "life": 4.0})


func _shockwave(p: Vector2, r: float, dmg: float) -> void:
	fx.ring(p, r, Color(1, 0.7, 0.4), 0.45, 0.1, 0.4)
	fx.burst(Vector3(p.x, 0.3, p.y), Color(0.75, 0.65, 0.5, 0.8), 18, r * 2.0, 1.4, 0.8, 1.0)
	fx.debris(Vector3(p.x, 0.3, p.y), Color(0.45, 0.38, 0.3), 14, 9.0)
	fx.spark(Vector3(p.x, 0.8, p.y), r * 2.0, Color(1.0, 0.7, 0.4), 0.2, 4.0)
	fx.flash_light(Vector3(p.x, 1.5, p.y), Color(1.0, 0.6, 0.3), 5.0, r * 2.5, 0.3)
	fx.scorch(p, r * 0.7)
	Sfx.play("boom")
	shake = 1.8
	if p.distance_to(pos) < r + 0.3:
		_hurt(dmg)


func _explode_bomber(z: Dictionary) -> void:
	if z.dead:
		return
	_kill(z)
	fx.explosion(z.pos, 2.8, Color(1.0, 1.0, 0.5), Color(0.6, 1.0, 0.2))
	Sfx.play("boom", -3.0)
	shake = maxf(shake, 0.9)
	if z.pos.distance_to(pos) < 3.0:
		_hurt(z.dmg)
	for o in enemies:
		if not o.dead and o != z and o.pos.distance_to(z.pos) < 3.0:
			_hit(o, 40.0 * _hp_scale(), (o.pos - z.pos).normalized() * 10.0, false)


func _hurt(dmg: float) -> void:
	if hurt_cd > 0.0 or state != "play":
		return
	var d := dmg * 30.0 / (30.0 + defense)
	hp -= d
	hurt_cd = 0.55
	shake = maxf(shake, 0.6)
	Sfx.play("hurt")
	Models.set_overlay(hero.meshes, Models.flash_mat)
	htree.set("parameters/hshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	fx.number(Vector3(pos.x, 3.0, pos.y), str(int(ceil(d))), Color("#ff4a4a"), 1.2)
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
	for z in enemies:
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
			_orbit(lv)
			continue
		if id == "aura":
			_aura(lv, delta)
			continue
		timers[id] -= delta
		if timers[id] > 0.0:
			continue
		var ok := false
		match id:
			"slash": ok = _do_main(lv)
			"kunai": ok = _do_kunai(lv)
			"bolt": ok = _do_bolt(lv)
			"frost": ok = _do_frost(lv)
			"meteor": ok = _do_meteor(lv)
			"boomerang": ok = _do_boomerang(lv)
		timers[id] = _cd(_base_cd(id, lv)) if ok else 0.1


func _base_cd(id: String, lv: int) -> float:
	match id:
		"slash": return style.cd
		"kunai": return 1.1 - 0.06 * lv
		"bolt": return 2.4 - (0.6 if lv >= 4 else 0.0)
		"frost": return 4.0 - 0.3 * lv
		"meteor": return 3.4 - 0.25 * lv
		"boomerang": return 2.3
	return 1.0


func _do_main(lv: int) -> bool:
	var mult := 1.0 + 0.3 * (int(lv >= 2) + int(lv >= 4))
	if style.type == "ranged":
		var t = _nearest(pos, style.range)
		if t == null:
			return false
		var d: Vector2 = (t.pos - pos).normalized()
		_aim(d)
		var n := 1 + int(lv >= 3) + int(lv >= 5)
		for i in range(n):
			var a := d.angle() + (i - (n - 1) / 2.0) * 0.18
			var v := Vector2.RIGHT.rotated(a)
			var node: Node3D
			if style.proj == "orb":
				node = fx.fireball(0.32, Color(0.95, 0.85, 1.0), style.fx, 2.6)
				add_child(node)
				fx.trail(node, Vector3.ZERO, 12, 0.32, Color(0.95, 0.85, 1.0), style.fx, 2.2)
			else:
				node = Models.prop("items/arrow_bow.gltf", false)
				node.scale = Vector3.ONE * 1.3
				add_child(node)
				fx.trail(node, Vector3.ZERO, 10, 0.12, Color(1, 1, 0.9), style.fx, 2.0, 0.0)
			shots.append({"k": style.proj, "node": node, "pos": pos + v * 0.8, "vel": v * style.speed, "life": 1.2,
				"dmg": _dmg(13.0) * style.mult * mult, "pierce": style.pierce + int(lv >= 4), "hit": {}, "y": 1.5})
		fx.spark(Vector3(pos.x, 1.5, pos.y) + Vector3(d.x, 0, d.y) * 0.9, 1.4, style.fx, 0.12)
		Sfx.play("kunai" if style.proj == "arrow" else "frost", -5.0)
		return true
	var rng: float = style.range * (1.2 if lv >= 4 else 1.0)
	var t = _nearest(pos, rng + 1.2)
	if t == null:
		return false
	var ang: float = (t.pos - pos).angle()
	_aim(t.pos - pos)
	swing_rev = not swing_rev
	_start_sweep(ang, rng, mult, swing_rev)
	if lv >= 3 and style.arc < 360.0:
		_start_sweep(ang + PI, rng, mult * 0.7, not swing_rev)
	if lv >= 5:
		timed.append({"t": 0.2, "k": "sweep", "ang": ang, "rng": rng, "mult": mult * 0.8, "rev": not swing_rev})
	Sfx.play("slash")
	return true


func _aim(d: Vector2) -> void:
	facing = atan2(d.x, d.y)
	aim_lock = 0.3
	htree.set("parameters/shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Corte con barrido: el dibujo y el daño usan el MISMO radio y angulo; cada enemigo
## recibe el golpe en el instante en que la hoja pasa por encima de él.
func _start_sweep(ang: float, rng: float, mult: float, rev: bool) -> void:
	var full: bool = style.arc >= 360.0
	var half := PI if full else deg_to_rad(style.arc) / 2.0
	var dur := 0.26 if full else 0.15
	var e: Dictionary = fx.slash(Vector3(pos.x, 0, pos.y), ang, rng, half, style.fx, dur, full, rev)
	sweeps.append({"ang": ang, "half": half, "rng": rng, "mult": mult, "t": 0.0, "dur": dur, "hit": {}, "full": full,
		"rev": rev, "fx": e})


func _update_sweeps(delta: float) -> void:
	var keep: Array = []
	for s in sweeps:
		s.t += delta
		var e: Dictionary = s.fx
		if is_instance_valid(e.node):
			e.node.position = Vector3(pos.x, 0, pos.y)
		var sp: float = clampf(s.t / s.dur, 0.0, 1.0)
		var prog := 1.0 - pow(1.0 - sp, 2.2)
		var dmg: float = _dmg(12.0) * float(style.mult) * float(s.mult)
		for z in enemies:
			if z.dead or s.hit.has(z.id):
				continue
			var d: Vector2 = z.pos - pos
			var dist := d.length()
			if dist - z.r * 0.8 > s.rng:
				continue
			var tol: float = atan2(z.r, maxf(dist, 0.3)) / (2.0 * s.half)
			var f: float
			if s.full:
				f = fposmod(d.angle() - (s.ang - PI), TAU) / TAU
			else:
				f = (angle_difference(s.ang, d.angle()) + s.half) / (2.0 * s.half)
			if s.rev:
				f = 1.0 - f
			if f < -tol or f > 1.0 + tol:
				continue
			if f - tol <= prog * 1.05:
				s.hit[z.id] = true
				var chest := Vector3(z.pos.x, 1.2 if not z.boss else 2.4, z.pos.y)
				fx.impact(chest - Vector3(d.x, 0, d.y).normalized() * z.r * 0.5, style.fx, s.hit.size() == 1)
				_hit(z, dmg, d.normalized() * style.kb, true)
				if s.hit.size() == 1:
					_hitstop(0.045)
					shake = maxf(shake, 0.35)
		if s.t < s.dur + 0.02:
			keep.append(s)
	sweeps = keep


func _hitstop(dur: float) -> void:
	if hitstop_cd > 0.0 or state != "play":
		return
	hitstop_cd = 0.22
	Engine.time_scale = 0.06
	get_tree().create_timer(dur, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


func _do_kunai(lv: int) -> bool:
	var t = _nearest(pos, 13.0)
	if t == null:
		return false
	var n := 1 + int(lv >= 2) + int(lv >= 4) + (2 if lv >= 5 else 0)
	var base: float = (t.pos - pos).angle()
	for i in range(n):
		var a := base + (i - (n - 1) / 2.0) * 0.16
		var v := Vector2.RIGHT.rotated(a)
		var node := Models.prop("weapons/dagger_A.gltf", false)
		node.scale = Vector3.ONE * 0.9
		add_child(node)
		fx.trail(node, Vector3.ZERO, 8, 0.1, Color(1, 1, 1), Color(0.6, 0.8, 1.0), 1.8, 0.0)
		shots.append({"k": "kunai", "node": node, "pos": pos + v * 0.5, "vel": v * 16.0, "dmg": _dmg(8.0) * (1.3 if lv >= 4 else 1.0),
			"life": 0.9, "pierce": 1 + int(lv >= 3), "hit": {}, "y": 1.3})
	Sfx.play("kunai", -4.0)
	return true


func _orbit(lv: int) -> void:
	var n := 2 + int(lv >= 2) + int(lv >= 4) + (2 if lv >= 5 else 0)
	while orbit_nodes.size() < n:
		var s := Models.prop("weapons/sword_A.gltf", false)
		Models.set_overlay(Models.meshes(s), Models.glow_mat)
		add_child(s)
		# hoja envuelta en fuego: estela desde la punta + llamas
		var tip := Node3D.new()
		tip.position = Vector3(0, 1.1, 0)
		s.add_child(tip)
		var em := fx.emitter(Color(1.0, 0.45, 0.08), 18, 0.35, 0.55, 3.0)
		tip.add_child(em)
		var em2 := fx.emitter(Color(1.0, 0.6, 0.1), 10, 0.3, 0.4, 2.0)
		em2.position = Vector3(0, -0.6, 0)
		tip.add_child(em2)
		var gl := fx.billboard("fx_glow", Vector3.ZERO, 2.4, Color(1.0, 0.45, 0.08, 0.9))
		gl.reparent(tip, false)
		gl.position = Vector3(0, -0.4, 0)
		fx.trail(s, Vector3(0, 1.15, 0), 16, 0.55, Color(1.0, 0.95, 0.6), Color(1.0, 0.3, 0.03), 2.4)
		orbit_nodes.append(s)
	var rad := 2.7 + (0.7 if lv >= 3 else 0.0)
	var spd := 3.0 + (1.3 if lv >= 3 else 0.0)
	var dmg := _dmg(9.0) * (1.4 if lv >= 4 else 1.0)
	for i in range(n):
		var a := orbit_ang * spd + TAU * i / n
		var p := pos + Vector2.RIGHT.rotated(a) * rad
		var node: Node3D = orbit_nodes[i]
		node.position = Vector3(p.x, 1.1, p.y)
		# espada tumbada, la punta apunta en la direccion del giro
		var fwd := Vector3(-sin(a), 0, cos(a))
		node.basis = Basis.looking_at(fwd, Vector3.UP) * Basis(Vector3.RIGHT, -PI / 2.0) * Basis(Vector3.UP, PI / 2.0)
		node.basis = node.basis.scaled(Vector3.ONE * 1.6)
		for z in enemies:
			if z.dead:
				continue
			if z.pos.distance_to(p) < z.r + 0.8 and time > z.hitcd.get("fire", 0.0):
				z.hitcd["fire"] = time + 0.4
				fx.impact(Vector3(p.x, 1.2, p.y), Color(1.0, 0.5, 0.1))
				_hit(z, dmg, (z.pos - pos).normalized() * 5.0, false)


func _aura(lv: int, delta: float) -> void:
	var rad := 2.8 + 0.6 * (int(lv >= 2) + int(lv >= 4))
	if aura_node == null:
		aura_node = fx.runes(Color(1.0, 0.85, 0.35))
		aura_em = fx.emitter(Color(1.0, 0.85, 0.35), 16, 1.0, 0.3, 2.0)
		aura_em.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		aura_em.emission_ring_axis = Vector3.UP
		aura_em.emission_ring_height = 0.05
		aura_em.emission_ring_inner_radius = 0.0
		fx.add_child(aura_em)
	aura_node.position = Vector3(pos.x, 0.07, pos.y)
	aura_node.scale = Vector3.ONE * rad * 2.0
	aura_em.position = Vector3(pos.x, 0.1, pos.y)
	aura_em.emission_ring_radius = rad * 0.9
	aura_t -= delta
	if aura_t > 0.0:
		return
	aura_t = 0.25 if lv >= 5 else 0.5
	var dmg := _dmg(4.0) * (1.4 if lv >= 3 else 1.0)
	for z in enemies:
		if not z.dead and z.pos.distance_to(pos) < rad + z.r:
			fx.spark(Vector3(z.pos.x, 1.0, z.pos.y), 1.0, Color(1.0, 0.85, 0.35), 0.14)
			_hit(z, dmg, Vector2.ZERO, false)


func _do_bolt(lv: int) -> bool:
	var t = _nearest(pos, 12.0)
	if t == null:
		return false
	var times := 2 if lv >= 5 else 1
	var hit := {}
	for k in range(times):
		var chain := 3 + (2 if lv >= 2 else 0)
		var dmg := _dmg(20.0) * (1.4 if lv >= 3 else 1.0)
		var cur = t if k == 0 else _nearest(pos, 12.0, hit)
		var from := Vector3.ZERO
		for i in range(chain):
			if cur == null:
				break
			hit[cur.id] = true
			var to := Vector3(cur.pos.x, 1.2, cur.pos.y)
			if i == 0:
				fx.bolt(to + Vector3(1.5, 14, -1.5), to)
				fx.ring(cur.pos, 1.6, Color(0.55, 0.8, 1.0), 0.3, 0.1, 0.4)
				fx.flash_light(to + Vector3(0, 1.5, 0), Color(0.5, 0.75, 1.0), 5.0, 6.0, 0.2)
			else:
				fx.bolt(from, to)
			_hit(cur, dmg, Vector2.ZERO, false)
			from = to
			cur = _nearest(cur.pos, 7.0, hit)
	shake = maxf(shake, 0.3)
	Sfx.play("bolt", -3.0)
	return true


func _do_frost(lv: int) -> bool:
	if _nearest(pos, 8.0) == null:
		return false
	var rad := 4.2 + 1.0 * (int(lv >= 2) + int(lv >= 5) * 2)
	var dmg := _dmg(14.0) * (1.4 if lv >= 3 else 1.0)
	var freeze := 2.0 + (1.5 if lv >= 4 else 0.0)
	for z in enemies:
		if z.dead:
			continue
		var d: Vector2 = z.pos - pos
		if d.length() < rad + z.r:
			_hit(z, dmg, d.normalized() * 7.0, false)
			z.slow = freeze
			Models.set_overlay(z.c.meshes, Models.freeze_mat)
	fx.frost_nova(pos, rad)
	shake = maxf(shake, 0.3)
	Sfx.play("frost")
	return true


func _do_meteor(lv: int) -> bool:
	if _nearest(pos, 13.0) == null:
		return false
	var n := 1 + int(lv >= 2) + int(lv >= 4) + (3 if lv >= 5 else 0)
	var rad := 2.4 + (1.0 if lv >= 3 else 0.0)
	for i in range(n):
		var t = _nearest(pos + Vector2(randf_range(-5, 5), randf_range(-5, 5)), 13.0)
		if t == null:
			break
		var target: Vector2 = t.pos + Vector2(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8))
		var ball := fx.fireball(0.6)
		add_child(ball)
		ball.position = Vector3(target.x + 6.0, 16.0, target.y - 6.0)
		var em := fx.emitter(Color(1.0, 0.4, 0.05), 24, 0.5, 0.9, 1.0)
		ball.add_child(em)
		fx.trail(ball, Vector3.ZERO, 18, 0.7, Color(1.0, 0.9, 0.5), Color(1.0, 0.25, 0.02), 2.4)
		var dur := 0.75 + 0.18 * i
		fx.telegraph(target, rad, dur, Color(1.0, 0.45, 0.1, 0.85))
		timed.append({"t": dur, "dur": dur, "k": "meteor", "pos": target, "r": rad, "node": ball,
			"dmg": _dmg(40.0) * (1.4 if lv >= 4 else 1.0)})
	return true


func _do_boomerang(lv: int) -> bool:
	var t = _nearest(pos, 12.0)
	if t == null:
		return false
	var n := 1 + int(lv >= 2) + int(lv >= 4) + int(lv >= 5)
	var base: float = (t.pos - pos).angle()
	for i in range(n):
		var a := base + TAU * i / n
		var node := Models.prop("weapons/axe_A.gltf", false)
		node.scale = Vector3.ONE * (1.3 if lv >= 3 else 1.0)
		add_child(node)
		var tip := Node3D.new()
		tip.position = Vector3(0, 0.8, 0)
		node.add_child(tip)
		fx.trail(tip, Vector3.ZERO, 12, 0.35, Color(1.0, 0.95, 0.8), Color(1.0, 0.7, 0.3), 1.6, 0.0)
		shots.append({"k": "boom", "node": node, "pos": pos, "vel": Vector2.RIGHT.rotated(a) * (13.0 if lv >= 3 else 10.5),
			"dmg": _dmg(14.0) * (1.4 if lv >= 4 else 1.0), "life": 2.2, "t": 0.0, "hit": {}, "size": 1.3 if lv >= 3 else 1.0, "y": 1.1})
	Sfx.play("kunai", -4.0)
	return true


func _orb_mesh(color: Color, r: float) -> MeshInstance3D:
	return fx.fireball(r, color.lightened(0.6), color, 2.4)


func _hit(z: Dictionary, dmg: float, knock: Vector2, can_crit := true) -> void:
	if z.dead:
		return
	var is_crit: bool = randf() < crit + 0.07 * skills.get("clover", 0)
	if is_crit:
		dmg *= 2.0
	z.hp -= dmg
	z.kb += knock * (0.12 if z.boss else 1.0)
	if z.flash <= 0.0:
		Models.set_overlay(z.c.meshes, Models.boss_flash_mat if z.boss else Models.flash_mat)
	z.flash = 0.06 if z.boss else 0.09
	# aplastamiento al recibir el golpe
	if not z.boss:
		var m: Node3D = z.c.model
		var base_s: float = float(Data.MODELS[z.m].get("scale", 1.0))
		m.scale = Vector3(1.18, 0.82, 1.18) * base_s
		var tw := m.create_tween()
		tw.tween_property(m, "scale", Vector3.ONE * base_s, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var hpos := Vector3(z.pos.x + randf_range(-0.3, 0.3), 2.6 if not z.boss else 5.0, z.pos.y)
	if is_crit:
		fx.number(hpos, str(int(dmg)) + "!", Color("#ffae2a"), 1.35)
	else:
		fx.number(hpos, str(int(dmg)), Color.WHITE, 1.0)
	Sfx.play("hit", -8.0)
	if z.hp <= 0.0:
		if z.kind == "bomber":
			_explode_bomber(z)
			return
		_kill(z)
		if z.boss:
			_boss_dead(z)


func _kill(z: Dictionary) -> void:
	z.dead = true
	kills += 1
	var c: Dictionary = z.c
	Models.set_overlay(c.meshes, null)
	c.anim.play("Death_A" if z.kind not in ["skeleton", "brute", "spitter"] else "Skeletons_Death", 0.08, 1.3)
	fx.death(z.pos, Color(0.85, 0.85, 0.75) if z.kind in ["skeleton", "brute", "spitter"] else Color(0.6, 0.85, 0.5))
	dying.append({"c": c, "m": z.m, "t": 0.0, "boss": z.boss})
	_drop(z)


func _update_dying(delta: float) -> void:
	var keep: Array = []
	for d in dying:
		d.t += delta
		var c: Dictionary = d.c
		if d.t > 1.1:
			c.model.position.y = -(d.t - 1.1) * 1.6
		if d.t > 1.8:
			if d.boss:
				c.root.queue_free()
			else:
				_release(c, d.m)
		else:
			keep.append(d)
	dying = keep


func _drop(z: Dictionary) -> void:
	var gems := 0
	for p in pickups:
		if p.k == "gem":
			gems += 1
	if gems >= MAX_GEMS:
		for p in pickups:
			if p.k == "gem" and p.pos.distance_to(z.pos) < 12.0:
				p.val += z.xp
				return
	_pickup("gem", z.pos, z.xp)
	var r := randf()
	if r < 0.05 or z.kind == "brute":
		_pickup("coin", z.pos + Vector2(0.5, 0.3), randi_range(1, 3) + (3 if z.kind == "brute" else 0))
	elif r < 0.058:
		_pickup("meat", z.pos, 0)
	elif r < 0.061:
		_pickup("magnet", z.pos, 0)


func _gem_mesh(val: int) -> Mesh:
	var tier := 0 if val < 3 else (1 if val < 10 else 2)
	var key := "gem%d" % tier
	if not _mesh_cache.has(key):
		var col: Color = [Color("#3ab0ff"), Color("#3ae06a"), Color("#ff3a8a")][tier]
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.7
		sm.radial_segments = 4
		sm.rings = 1
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.45
		m.roughness = 0.3
		m.rim_enabled = true
		m.rim = 0.6
		sm.material = m
		_mesh_cache[key] = sm
	return _mesh_cache[key]


func _pickup(k: String, p: Vector2, val: int) -> void:
	var node: Node3D
	match k:
		"gem":
			var mi := MeshInstance3D.new()
			mi.mesh = _gem_mesh(val)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node = mi
		"coin":
			node = Models.prop("dungeon/coin.gltf", false)
			node.scale = Vector3.ONE * 2.0
		"meat":
			node = Models.prop("items/potion_large_red.gltf", false)
			node.scale = Vector3.ONE * 1.4
		"magnet":
			node = _orb_mesh(Color(0.3, 0.6, 1.0), 0.35)
			var sp := Sprite3D.new()
			sp.texture = fx.tex("s_magnet")
			sp.pixel_size = 0.012
			sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sp.no_depth_test = true
			sp.position = Vector3(0, 0.9, 0)
			node.add_child(sp)
		"chest":
			node = Models.prop("dungeon/chest_gold.gltf", true)
			node.scale = Vector3.ONE * 1.3
			var gl := fx.billboard("fx_glow", Vector3.ZERO, 5.0, Color(1.0, 0.8, 0.3, 0.6))
			gl.reparent(node, false)
			gl.position = Vector3(0, 1.0, 0)
	add_child(node)
	node.position = Vector3(p.x, 0.6, p.y)
	pickups.append({"k": k, "pos": p, "val": val, "vac": false, "node": node, "ph": randf() * TAU})


func _boss_dead(z: Dictionary) -> void:
	boss = null
	boss_panel.visible = false
	shake = 2.0
	Sfx.play("boom")
	fx.explosion(z.pos, 4.0)
	_pickup("chest", z.pos, 0)
	for i in range(12):
		_pickup("coin", z.pos + Vector2.RIGHT.rotated(TAU * i / 12.0) * 2.0, 4)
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
			if s.t > 0.8 and s.pos.distance_to(pos) < 1.0:
				s.life = 0.0
			s.node.rotation = Vector3(0, s.t * 18.0, PI / 2.0)
			for z in enemies:
				if not z.dead and z.pos.distance_to(s.pos) < z.r + 0.8 * s.size and time > s.hit.get(z.id, 0.0):
					s.hit[z.id] = time + 0.4
					_hit(z, s.dmg, s.vel.normalized() * 4.0, false)
		else:
			s.pos += s.vel * delta
			var a: float = atan2(s.vel.x, s.vel.y)
			if s.k == "kunai":
				s.node.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI / 2.0)
			elif s.k == "arrow":
				s.node.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI / 2.0)
			for z in enemies:
				if z.dead or s.hit.has(z.id):
					continue
				if z.pos.distance_to(s.pos) < z.r + 0.35:
					s.hit[z.id] = true
					_hit(z, s.dmg, s.vel.normalized() * 3.0, true)
					if s.k == "orb":
						fx.impact(Vector3(s.pos.x, 1.4, s.pos.y), style.fx, true)
						fx.ring(s.pos, 1.2, style.fx, 0.25, 0.12, 0.3)
					else:
						fx.impact(Vector3(s.pos.x, 1.3, s.pos.y), Color(1, 1, 0.85))
					s.pierce -= 1
					if s.pierce <= 0:
						s.life = 0.0
						break
		s.node.position = Vector3(s.pos.x, s.y, s.pos.y)
		if s.life <= 0.0:
			s.node.queue_free()
	shots = shots.filter(func(s): return s.life > 0.0)


func _update_eshots(delta: float) -> void:
	for s in eshots:
		s.pos += s.vel * delta
		s.life -= delta
		s.node.position = Vector3(s.pos.x, 1.2, s.pos.y)
		if s.pos.distance_to(pos) < 0.8:
			_hurt(s.dmg)
			s.life = 0.0
			fx.burst(Vector3(s.pos.x, 1.2, s.pos.y), Color(0.6, 1.0, 0.4), 6, 2.0, 0.5, 0.4)
		if s.life <= 0.0:
			s.node.queue_free()
	eshots = eshots.filter(func(s): return s.life > 0.0)


func _update_pickups(delta: float) -> void:
	var mr := 2.6 * magnet
	for p in pickups:
		var d: float = p.pos.distance_to(pos)
		var bob := sin(time * 4.0 + p.ph) * 0.15
		if p.k == "chest":
			p.node.position = Vector3(p.pos.x, 0.0, p.pos.y)
			if d < 1.6:
				p["got"] = true
				_open_chest(p.pos)
			continue
		if d < mr or p.vac:
			p.vac = true
			p.pos = p.pos.move_toward(pos, (10.0 + maxf(0.0, mr - d) * 6.0) * delta)
		p.node.position = Vector3(p.pos.x, 0.7 + bob, p.pos.y)
		p.node.rotation = Vector3(0.45 if p.k == "gem" else 0.0, time * 2.5 + p.ph, 0.0)
		if d < 0.8:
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
					fx.number(Vector3(pos.x, 3.0, pos.y), "+%d" % int(max_hp * 0.3), Color("#4ade6a"), 1.2)
					fx.burst(Vector3(pos.x, 1.0, pos.y), Color(0.4, 1.0, 0.4), 10, 2.0, 0.4, 0.6, 2.0, "fx_spark", true)
					Sfx.play("upgrade", -4.0)
				"magnet":
					for q in pickups:
						if q.k == "gem" or q.k == "coin":
							q.vac = true
					Sfx.play("upgrade", -4.0)
	for p in pickups:
		if p.has("got"):
			p.node.queue_free()
	pickups = pickups.filter(func(p): return not p.has("got"))


func _update_timed(delta: float) -> void:
	for t in timed:
		t.t -= delta
		if t.k == "meteor":
			var pr: float = 1.0 - maxf(0.0, t.t) / t.dur
			var start := Vector3(t.pos.x + 6.0, 16.0, t.pos.y - 6.0)
			t.node.position = start.lerp(Vector3(t.pos.x, 0.5, t.pos.y), pr * pr)
		if t.t <= 0.0:
			match t.k:
				"sweep":
					_start_sweep(t.ang, t.rng, t.mult, t.rev)
				"meteor":
					t.node.queue_free()
					for z in enemies:
						if z.dead:
							continue
						var d: Vector2 = z.pos - t.pos
						if d.length() < t.r + z.r:
							_hit(z, t.dmg, d.normalized() * 9.0, true)
					fx.explosion(t.pos, t.r)
					Sfx.play("boom", -4.0)
					shake = maxf(shake, 0.8)
	timed = timed.filter(func(t): return t.t > 0.0)


func _open_chest(p: Vector2) -> void:
	var it := Data.random_item(0.06 + 0.03 * boss_idx)
	run_loot.append(it)
	run_gold += 40
	hp = max_hp
	Sfx.play("chest")
	var name: String = Data.ITEMS[it.type].name + " " + Data.RARITY[it.r].name
	_banner("¡BOTÍN: %s!" % name.to_upper(), Data.RARITY[it.r].color)
	fx.glow(Vector3(p.x, 1.0, p.y), 8.0, Color(1, 0.85, 0.4, 1), 0.6)
	fx.burst(Vector3(p.x, 1.0, p.y), Color(1, 0.85, 0.3), 24, 6.0, 0.5, 0.8, -4.0, "fx_spark", true)


# ================================================================== NIVELES

func _check_level() -> void:
	if xp >= xp_next and state == "play":
		xp -= xp_next
		level += 1
		xp_next = int(5 + level * 3.2 + pow(level, 1.55))
		Sfx.play("levelup")
		fx.level_up(pos)
		_build_choices()
		_show_levelup()


func _build_choices() -> void:
	var pool_ids: Array = []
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
			pool_ids.append(id)
	pool_ids.shuffle()
	choices = []
	for id in pool_ids:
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
	Engine.time_scale = 1.0
	joy_on = false
	if not win:
		htree.active = false
		hero.anim.play("Death_A", 0.1)
	else:
		htree.active = false
		hero.anim.play("Cheering" if hero.anim.has_animation("Cheering") else "Idle_A", 0.2)
	var minutes := int(time / 60.0)
	var gold := run_gold + kills / 4 + minutes * 15 + (150 if win else 0)
	Save.gold += gold
	Save.games += 1
	Save.best_time = maxf(Save.best_time, time)
	Save.best_kills = maxi(Save.best_kills, kills)
	for it in run_loot:
		Save.add_item(it)
	Save.save_game()
	Sfx.play("levelup" if win else "gameover")
	_show_results(win, gold)


# ================================================================== HUD

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vs := Shader.new()
	vs.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec2 p = UV - 0.5;\n\tfloat v = smoothstep(0.35, 0.85, length(p * vec2(1.0, 0.75)));\n\tCOLOR = vec4(0.05, 0.02, 0.1, v * 0.55);\n}\n"
	var vm := ShaderMaterial.new()
	vm.shader = vs
	vig.material = vm
	hud.add_child(vig)

	joy_draw = Control.new()
	joy_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	joy_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_draw.draw.connect(func():
		if joy_on and state == "play":
			var b := fx.tex("u_joy_base")
			var k := fx.tex("u_joy_knob")
			joy_draw.draw_texture(b, joy_origin - b.get_size() / 2.0)
			joy_draw.draw_texture(k, joy_origin + joy_vec * 55.0 - k.get_size() / 2.0))
	hud.add_child(joy_draw)

	var top := UI.hbox(8)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 12
	top.offset_top = 12
	top.offset_right = -12
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top)
	# retrato 3D del heroe
	var port := PanelContainer.new()
	var ps := UI.box(hdef.color.lightened(0.3), UI.OUTLINE, 14, 4, 4)
	ps.set_content_margin_all(2)
	port.add_theme_stylebox_override("panel", ps)
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ptex := TextureRect.new()
	ptex.custom_minimum_size = Vector2(64, 64)
	ptex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ptex.texture = _portrait()
	port.add_child(ptex)
	top.add_child(port)
	var lv := UI.vbox(3)
	lv.custom_minimum_size = Vector2(160, 0)
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(lv)
	var nh := UI.hbox(6)
	nh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nh.add_child(UI.label(hdef.name, 20))
	lbl_level = UI.label("Nv 1", 18, Color("#ffd84a"))
	nh.add_child(lbl_level)
	lv.add_child(nh)
	hp_bar = UI.bar(Color("#4ade4a"), Color("#2a1f33"), 16)
	lv.add_child(hp_bar)
	xp_bar = UI.bar(Color("#4ab8ff"), Color("#2a1f33"), 12)
	lv.add_child(xp_bar)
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
	var pb := UI.button("", Color("#5a8fe0"), 20, Vector2(60, 60))
	pb.icon = fx.tex("u_pause")
	pb.expand_icon = true
	pb.add_theme_constant_override("icon_max_width", 32)
	pb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pb.pressed.connect(_show_pause)
	top.add_child(pb)

	boss_panel = UI.vbox(2)
	boss_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_panel.offset_top = 110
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


## Retrato del heroe renderizado en vivo con su propio mundo 3D.
func _portrait() -> Texture2D:
	portrait_vp = SubViewport.new()
	portrait_vp.size = Vector2i(128, 128)
	portrait_vp.own_world_3d = true
	portrait_vp.transparent_bg = true
	portrait_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(portrait_vp)
	var c := Models.character({"model": hdef.model}, false)
	portrait_vp.add_child(c.root)
	c.anim.play("Idle_A")
	var pc := Camera3D.new()
	pc.fov = 30
	pc.position = Vector3(0.0, 2.0, 2.6)
	portrait_vp.add_child(pc)
	pc.look_at(Vector3(0, 1.75, 0))
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-35, 30, 0)
	portrait_vp.add_child(l)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.9)
	var we := WorldEnvironment.new()
	we.environment = env
	portrait_vp.add_child(we)
	return portrait_vp.get_texture()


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
	hp_bar.max_value = max_hp
	hp_bar.value = hp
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


func _open_overlay(dim_color := Color(0.05, 0.02, 0.12, 0.72)) -> VBoxContainer:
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
		if id == "slash":
			name = "Ataque de " + hdef.name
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
		top.add_child(UI.label("¡NUEVO!", 18, Color("#ffcf3a"), 6))
	if kind != "":
		var stars := ""
		for k in range(Data.MAX_SKILL):
			stars += "★" if k < lv + 1 else "☆"
		vv.add_child(UI.label(stars, 20, Color("#f0a818"), 0))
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
	var v := _open_overlay(Color(0.25, 0.02, 0.05, 0.6) if not win else Color(0.02, 0.15, 0.05, 0.6))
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
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	v.add_child(b)
