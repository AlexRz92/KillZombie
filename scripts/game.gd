extends Node3D
## Partida 3D: sobrevive a las hordas, sube de nivel, vence jefes.
## La logica trabaja en el plano XZ con Vector2 (x, z). 1 unidad ~ 40 cm (el heroe mide 2.5).

const Data = preload("res://scripts/data.gd")
const Bosses = preload("res://scripts/bosses.gd")
const Guns = preload("res://scripts/guns.gd")
const Muzzle = preload("res://scripts/muzzle.gd")
const HeroAnim = preload("res://scripts/hero_anim.gd")
const Minis = preload("res://scripts/minis.gd")
const Creatures = preload("res://scripts/creatures.gd")
const UI = preload("res://scripts/ui.gd")
const WorldScript = preload("res://scripts/world.gd")
const FxScript = preload("res://scripts/fx.gd")
const Abilities = preload("res://scripts/abilities.gd")

const Gfx := preload("res://scripts/gfx.gd")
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
var hero_id := "novato"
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
var moves                     # animacion del heroe (hero_anim.gd)
var hblend := 0.0
var aim_lock := 0.0

var skills := {"slash": 1}
var timers := {}
var orbit_ang := 0.0
var orbit_nodes: Array = []

var enemies: Array = []
var pool := {}           # modelo -> [personajes libres]
var dying: Array = []
var shots: Array = []
var eshots: Array = []
var bosses = Bosses.new()
var boss_order: Array = []     # que jefes salen en esta partida y en que orden
var wave_mix: Array = [["normal", 1.0]]   # enemigos sorteados para la oleada actual
static var last_first_boss := -1          # para no abrir dos partidas seguidas con el mismo jefe
var player_slow := 0.0         # telaraña y similares
var pickups: Array = []
var timed: Array = []    # meteoros y golpes con retraso
var sweeps: Array = []   # cortes en curso
var swing_rev := false
var hitstop_cd := 0.0
var spawn_acc := 0.0
var boss_serial := 0      # cuantos jefes han salido
var boss = null
var wave := 0
var wave_state := "break"  # break, active
var wave_left := 0
var wave_total := 0
var wave_alive := 0
var wave_t := 0.0
var break_t := 2.2
var boss_reinf_t := 0.0
var regen := 0.0
var gold_mult := 1.0
var sim_mode := false
var warm := false            # ensayo escondido durante la carga (warmup.gd)
var frames_run := 0
static var _sh := {}         # efectos de pantalla compartidos entre partidas
var diff: Dictionary
var chapter: Dictionary
var gfx := Gfx.new()
var phase := preload("res://scripts/phase.gd").new()
var falls := preload("res://scripts/falls.gd").new()
var legend := preload("res://scripts/legend.gd").new()
var weather := preload("res://scripts/weather.gd").new()
var events := preload("res://scripts/events.gd").new()
var rules := preload("res://scripts/mutators.gd").new()
var missions := preload("res://scripts/missions.gd").new()
var missions_n := 0
var diff_i := 0                    # dificultad de esta partida
var goal_wave := Data.FINAL_WAVE   # oleada en que se gana
var hazards := preload("res://scripts/hazards.gd").new()
var prewarm: Array = []        # modelos de enemigos que se crean de a poco, para que no tironeen al salir
var vortices: Array = []
var pools: Array = []
var dragon_t := 0.0
var dragon_dir := Vector2.RIGHT
var dragon_len := 6.0
var dragon_half := 0.45
var dragon_dmg := 5.0
var dragon_node: Node3D
var dragon_tick := 0.0
var dragon_lv := 1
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
var banner_node: Control
var boss_bar: ProgressBar
var boss_pip: ProgressBar          # la segunda barra del jefe, mientras no se use
var boss_name: Label
var skill_row: HFlowContainer
var joy_draw: Control
var overlay: Control
var portrait_vp: SubViewport

var joy_on := false
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO

var _mesh_cache := {}

var ability := Abilities.new()
var trial := ""               # rama que se intenta ganar ("" = partida normal)
var trial_spawned := false
var trial_rank := 1
var joy_finger := -1
var info: Control = null       # ficha de poder abierta
var pause_grid: Control = null
var tap_slot: Control = null
var tap_finger := -1
var tap_at := Vector2.ZERO
var tap_ms := 0
var guns := Guns.new()
var powers := preload("res://scripts/powers.gd").new()
var gadgets := preload("res://scripts/gadgets.gd").new()
var pet := preload("res://scripts/pets.gd").new()
var endless := false          # modo Sin Fin: las oleadas no se acaban
var sets := {}                # piezas puestas de cada conjunto
var revived := false          # el Fenix solo revive una vez
var storm_cd := 0.0
var stomp_cd := 0.0
var leech := 0.0              # vida que el Vampiro puede devolver este segundo
var boss_kills := 0
var evolved_n := 0
var intro := {}               # presentacion del jefe en curso
var xp_mult := 1.0
var xp_frac := 0.0
var magnet_t := 0.0
var dust_t := 0.0
var motes: CPUParticles3D
var hurt_vig: ColorRect


# ================================================================== INICIO

func _ready() -> void:
	bosses.setup(self)
	guns.setup(self)
	Gfx.apply(get_viewport())
	falls.setup(self)
	legend.setup(self)
	randomize()
	rules.setup(self)
	if rules.kind != "":
		goal_wave = Save.challenge.wave
	chapter = Data.CHAPTERS[0 if Save.trial != "" else (int(Save.challenge.map) if rules.kind != "" else Save.chapter)]
	world = WorldScript.new()
	world.theme = chapter.id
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
	trial = Save.trial
	Save.trial = ""
	endless = Save.endless_run and trial == ""
	Save.endless_run = false
	sets = Save.set_counts()
	if trial != "":
		trial_rank = maxi(1, Save.trial_rank(trial))
	# los retos se juegan en la primera dificultad que aun no se ha ganado en ese mapa
	if trial != "":
		diff_i = 0
	elif rules.kind != "":
		diff_i = clampi(int(Save.cleared[int(Save.challenge.map)]), 0, 2)
	else:
		diff_i = Save.difficulty
	diff = Data.DIFFICULTY[diff_i]
	hdef = Data.HEROES[hero_id]
	style = hdef.style.duplicate()
	if Data.RANKS.has(hero_id):
		style.fx = Data.rank_info(hero_id, Save.rank_of(hero_id)).fx
		style.range = float(style.range) * (1.0 + 0.04 * (Save.rank_of(hero_id) - 1))
	var st := Save.hero_stats()
	max_hp = st.hp
	hp = max_hp
	base_atk = st.atk
	defense = st.def
	crit = st.crit
	speed = 5.7 * float(hdef.get("run", 1.0))
	style.cd = float(style.cd) / (1.0 + minf(st.spd, 1.0))
	cdr = st.cdr
	for k in Data.SKILLS.keys():
		timers[k] = 0.5
	_make_hero()
	Models.apply_gear_fx(hero, Save.weapon_item(), Save.body_tier(), Save.body_rarity(), Save.full_stars())
	if trial != "":
		skills = {"slash": 3}
	rules.start()
	_build_hud()
	ability.setup(self)
	powers.setup(self)
	gadgets.setup(self)
	pet.setup(self)
	_build_atmosphere()
	_refresh_skills()
	if trial == "" and not warm:
		# la camara secreta cambia de sitio en cada partida
		for i in range(40):
			var sk := Vector2i(roundi(cos(i * 2.4 + randf()) * 3.4), roundi(sin(i * 2.4 + randf()) * 3.4))
			if maxi(absi(sk.x), absi(sk.y)) >= 3 and not WorldScript.Scenery.is_river(world, sk.y):
				world.secret = sk
				break
	world.update(pos)
	# precarga de enemigos para evitar tirones
	for m in chapter.normal:
		for i in range(4):
			_release(_new_enemy_model(m), m)
	for k in chapter.special:
		for i in range(2):
			prewarm.append(Data.ENEMIES[k].models[0])
	hazards.setup(self)
	phase.setup(self)
	weather.setup(self)
	events.setup(self)
	missions.setup(self)
	if warm:
		return
	Sfx.start_music(chapter.id)
	var opening := "¡SOBREVIVE!"
	if trial != "":
		opening = "PRUEBA DE ASCENSO"
	elif endless:
		opening = "SIN FIN"
	elif rules.kind != "":
		opening = rules.KINDS[rules.kind].name
	else:
		opening = chapter.name.to_upper()
	_banner(opening, Color("#ffcf3a"))


func _make_hero() -> void:
	hero = Models.character(Save.hero_look(), true)
	add_child(hero.root)
	moves = HeroAnim.new()
	add_child(moves)
	moves.setup(self, hero, hero_id, style)
	# anillo bajo el heroe
	var ring := fx.flat("fx_aura", Vector3.ZERO, 2.0, Color(hdef.color, 0.6), true)
	ring.reparent(hero.root, false)
	ring.position = Vector3(0, 0.04, 0)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if state == "play":
			_show_pause()


# ================================================================== ENTRADA

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_watch_skill_tap.call_deferred(event)
		# al levantar el dedo del joystick se suelta aunque haya una ventana abierta
		if not event.pressed and event.index == joy_finger:
			_release_joy()
		# cualquier dedo puede usar la habilidad mientras otro mueve el joystick
		elif event.pressed and state == "play" and ability.hit_test(event.position):
			ability.use()
			get_viewport().set_input_as_handled()


## Un toque corto sobre un poder abre su ficha. Si el dedo se arrastra o se queda, es el joystick.
func _watch_skill_tap(event: InputEventScreenTouch) -> void:
	if event.pressed:
		tap_slot = null
		if info == null and (state == "play" or state == "levelup" or state == "pause"):
			for row in [pause_grid, skill_row]:
				if not is_instance_valid(row) or tap_slot != null:
					continue
				for s in row.get_children():
					if s.get_global_rect().grow(4.0).has_point(event.position):
						tap_slot = s
						tap_finger = event.index
						tap_at = event.position
						tap_ms = Time.get_ticks_msec()
						break
	elif event.index == tap_finger and is_instance_valid(tap_slot):
		if Time.get_ticks_msec() - tap_ms < 300 and event.position.distance_to(tap_at) < 18.0:
			_show_skill_info(tap_slot.get_meta("skill"), tap_slot.get_global_rect())
		tap_slot = null


func _skill_descs(id: String) -> Array:
	return Data.ATTACK_DESC[hero_id] if id == "slash" and Data.ATTACK_DESC.has(hero_id) else Data.SKILLS[id].desc


func _show_skill_info(id: String, from: Rect2) -> void:
	if info != null or not skills.has(id):
		return
	Sfx.play("click")
	var back := state
	if state == "play":
		_release_joy()
		state = "info"
	info = preload("res://scripts/skill_info.gd").new()
	info.id = id
	info.skills = skills
	info.pool = Data.SKILL_POOL.get(hero_id, [])
	info.descs = _skill_descs(id)
	info.title = "Ataque de " + hdef.name if id == "slash" else Data.SKILLS[id].name
	info.from = from
	info.slot_maker = _skill_slot
	info.closed.connect(func():
		if info == null:
			return
		info.queue_free()
		info = null
		if state == "info":
			state = back)
	hud.add_child(info)


func _unhandled_input(event: InputEvent) -> void:
	if state != "play":
		return
	if event is InputEventScreenTouch and event.pressed and joy_finger == -1:
		joy_finger = event.index
		joy_on = true
		joy_origin = event.position
		joy_vec = Vector2.ZERO
	elif event is InputEventScreenDrag and joy_on and event.index == joy_finger:
		var d: Vector2 = event.position - joy_origin
		if d.length() > 70.0:
			joy_origin = event.position - d.normalized() * 70.0
			d = event.position - joy_origin
		joy_vec = (d / 55.0).limit_length(1.0)


func _release_joy() -> void:
	joy_finger = -1
	joy_on = false
	joy_vec = Vector2.ZERO


# ================================================================== BUCLE

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	frames_run += 1
	if state == "play":
		time += delta
		storm_cd = maxf(0.0, storm_cd - delta)
		stomp_cd = maxf(0.0, stomp_cd - delta)
		leech = minf(0.05, leech + 0.05 * delta)
		_update_player(delta)
		_update_waves(delta)
		_update_enemies(delta)
		bosses.tick(delta)
		_update_skills(delta)
		_update_sweeps(delta)
		hitstop_cd = maxf(0.0, hitstop_cd - delta)
		_update_shots(delta)
		_update_eshots(delta)
		_update_pickups(delta)
		_update_timed(delta)
		_update_pools(delta)
		_update_dragon(delta)
		_update_vortices(delta)
		ability.update(delta)
		powers.update(delta)
		gadgets.update(delta)
		pet.update(delta)
		hazards.update(delta)
		legend.update(delta)
		events.update(delta)
		missions.update(delta)
		rules.update(delta)
		_smash_props()
		if not prewarm.is_empty() and frames_run % 12 == 0:
			var pm: String = prewarm.pop_front()
			_release(_new_enemy_model(pm), pm)
		_update_atmosphere(delta)
		enemies = enemies.filter(func(z): return not z.dead)
		if falls.finale.is_empty() or falls.finale.done:
			_check_level()
		_update_hud()
	elif state == "intro":
		_update_intro(delta)
	phase.update(delta)
	gfx.watch(self, delta)
	_update_dying(delta)
	falls.update(delta)
	weather.update(delta)
	world.update(pos, delta)
	shake = maxf(0.0, shake - delta * 2.2)
	var target := Vector3(pos.x, 0, pos.y) + CAM_OFFSET
	if state == "intro":
		target = intro.cam
	elif phase.active():
		target = phase.cam()
	elif not falls.finale.is_empty() and not falls.finale.done:
		target = Vector3(falls.finale.z.pos.x, 0, falls.finale.z.pos.y) + CAM_OFFSET * 0.6 + Vector3(0, 0.8, 0)
	var fin: bool = not falls.finale.is_empty() and not falls.finale.done
	cam.position = cam.position.lerp(target, minf(1.0, delta * (16.0 if fin else 5.0 if fin or state == "intro" or intro_back > 0.0 else 8.0)))
	intro_back = maxf(0.0, intro_back - delta)
	cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1) * 0.5, randf_range(-1, 1)) * shake * 0.12
	joy_draw.queue_redraw()


var intro_back := 0.0


## Presentacion del jefe: la accion se detiene, la camara va hacia el, ruge y vuelve. Un toque la salta.
func _start_intro(z: Dictionary, b: Dictionary) -> void:
	if sim_mode or warm or state != "play":
		return
	state = "intro"
	_release_joy()
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.gui_input.connect(func(e):
		if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed and intro.get("t", 0.0) > 0.35:
			intro.t = maxf(intro.t, 2.35))
	hud.add_child(ui)
	var bars: Array = []
	for top in [true, false]:
		var r := ColorRect.new()
		r.color = Color(0.02, 0.0, 0.05)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		ui.add_child(r)
		bars.append(r)
	# placa: franja inclinada del color del jefe, titulo y nombre
	var plate := Control.new()
	plate.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	plate.offset_top = -330
	plate.offset_bottom = -170
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = b.color
	plate.draw.connect(func():
		var w := plate.size.x
		plate.draw_colored_polygon(PackedVector2Array([Vector2(-20, 34), Vector2(w + 20, 6), Vector2(w + 20, 122), Vector2(-20, 150)]), Color(0.03, 0.01, 0.07, 0.82))
		plate.draw_colored_polygon(PackedVector2Array([Vector2(-20, 28), Vector2(w + 20, 0), Vector2(w + 20, 7), Vector2(-20, 35)]), col)
		plate.draw_colored_polygon(PackedVector2Array([Vector2(-20, 149), Vector2(w + 20, 121), Vector2(w + 20, 128), Vector2(-20, 156)]), col))
	ui.add_child(plate)
	var last: bool = trial == "" and z.def == chapter.final
	var a := UI.label("GUARDIÁN DEL ASCENSO" if trial != "" else ("SEÑOR DE LA ISLA" if last else "¡JEFE A LA VISTA!"), 19, col.lightened(0.45), 5)
	var n := UI.label(String(z.name).to_upper(), 46, Color.WHITE, 12)
	for q in [[a, 36.0, 28.0], [n, 60.0, 64.0]]:
		q[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q[0].set_anchors_preset(Control.PRESET_TOP_WIDE)
		q[0].offset_top = q[1]
		q[0].offset_bottom = q[1] + q[2]
		q[0].rotation = -0.05
		q[0].pivot_offset = Vector2(270, q[2] / 2.0)
		plate.add_child(q[0])
	plate.visible = false
	intro = {"t": 0.0, "z": z, "b": b, "ui": ui, "bars": bars, "plate": plate, "roar": false,
		"cam": Vector3(z.pos.x, 0, z.pos.y) + CAM_OFFSET * (0.62 if z.r < 1.6 else 0.7) + Vector3(0, 0.6, 0)}


func _update_intro(delta: float) -> void:
	intro.t += delta
	var t: float = intro.t
	var z: Dictionary = intro.z
	var k := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(2.35, 2.6, t))
	for i in range(2):
		var r: ColorRect = intro.bars[i]
		if i == 0:
			r.offset_bottom = 110.0 * k
		else:
			r.offset_top = -110.0 * k
	# se presenta de cara a la camara y al final se vuelve hacia el heroe
	var to: Vector2 = pos - z.pos if t > 2.1 else Vector2(0.25, 1.0)
	z.face = lerp_angle(z.face, atan2(to.x, to.y), minf(1.0, delta * 14.0))
	if t < 0.3:
		z.face = atan2(to.x, to.y)
		z.c.root.rotation.y = z.face
	_place_enemy(z)
	# entrada: unos caen del cielo, otros salen de la tierra y otros cruzan un portal
	var kind: String = falls.element(intro.b.id)
	var u := clampf(t / 0.55, 0.0, 1.0)
	if not intro.roar and t > 0.55 and kind in ["earth", "machine", "ice"]:
		fx.debris(Vector3(z.pos.x, 0.3, z.pos.y), Color(0.42, 0.34, 0.26), 16, 11.0)
		fx.scorch(z.pos, z.r * 2.0)
		Sfx.play("boom", -2.0)
	z.c.root.scale = Vector3.ONE
	if u < 1.0:
		match kind:
			"earth", "machine", "ice": z.c.root.position.y = 15.0 * (1.0 - u * u)
			"soul":
				z.c.root.position.y = -4.5 * (1.0 - ease(u, 0.5))
				if randf() < 0.3:
					fx.burst(Vector3(z.pos.x, 0.3, z.pos.y), Color(0.3, 0.25, 0.22, 0.8), 5, 4.0, 1.0, 0.6, 0.5)
			"fire":
				z.c.root.scale = Vector3.ONE * maxf(0.05, ease(u, 0.4))
				if randf() < 0.4:
					fx.burst(Vector3(z.pos.x, 0.5, z.pos.y), Color(1.0, 0.42, 0.08), 6, 5.0, 0.8, 0.5, 3.0, "fx_puff", true)
	if not intro.roar and t > 0.55:
		intro.roar = true
		bosses._anim(z, "attack", 0.75)
		Sfx.buzz(260)
		shake = 1.8
		fx.ring(z.pos, 5.5, intro.b.color, 0.7, 0.1, 0.35)
		fx.pillar(z.pos, 1.3, intro.b.color, 11.0, 1.0)
		var pl: Control = intro.plate
		pl.visible = true
		pl.position.x = 620.0
		pl.create_tween().tween_property(pl, "position:x", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if t > 2.35 and intro.plate.visible and not intro.has("out"):
		intro["out"] = true
		intro.plate.create_tween().tween_property(intro.plate, "position:x", -640.0, 0.22).set_ease(Tween.EASE_IN)
	if t >= 2.6:
		intro.ui.queue_free()
		intro_back = 0.7
		z.atk = 1.6
		hurt_cd = maxf(hurt_cd, 0.6)
		state = "play"


func _update_player(delta: float) -> void:
	var v := joy_vec
	moving = v.length() > 0.1
	player_slow = maxf(0.0, player_slow - delta)
	var soaked := world.wet(pos)
	_wade(soaked, delta)
	pos += v * speed * ((0.7 if chapter.id != "cumbres" else 1.18) if soaked else 1.0) * (1.3 if ability.buff_t > 0.0 else 1.0) * (0.55 if player_slow > 0.0 else 1.0) * delta
	pos = world.push_out(pos, 0.6)
	aim_lock = maxf(0.0, aim_lock - delta)
	if moving and aim_lock <= 0.0:
		facing = lerp_angle(facing, atan2(v.x, v.y), minf(1.0, delta * 14.0))
	hblend = move_toward(hblend, v.length() if moving else 0.0, delta * 6.0)
	hero.root.position = Vector3(pos.x, 0, pos.y)
	moves.tick(delta)
	hurt_cd = maxf(0.0, hurt_cd - delta)
	if regen > 0.0:
		hp = minf(max_hp, hp + max_hp * regen * delta)
	if hurt_cd <= 0.0 and hero.meshes[0].material_overlay != null:
		Models.set_overlay(hero.meshes, null)
	orbit_ang += delta


var wade_t := 0.0
var prints: Array = []          # huellas: [malla, tiempo]
var step_i := 0
var step_at := Vector2.ZERO


## Chapotear en los rios (la lava quema) y dejar huellas donde el suelo es blando.
func _wade(soaked: bool, delta: float) -> void:
	wade_t -= delta
	if soaked and wade_t <= 0.0:
		wade_t = 0.2
		var at := Vector3(pos.x, 0.15, pos.y)
		match chapter.id:
			"volcan":
				wade_t = 0.45
				fx.burst(at, Color(1.0, 0.45, 0.08), 8, 3.4, 0.5, 0.5, 4.0, "fx_puff", true)
				_hurt(9.0 * Data.wave_dmg(maxi(wave, 1)) * diff.dmg * chapter.dmg * 0.6)
				Sfx.play("fire", -10.0)
			"cumbres":
				if moving:
					fx.burst(at, Color(0.92, 0.98, 1.0, 0.8), 3, 1.8, 0.35, 0.35, 0.5)
			_:
				var c: Color = WorldScript.Scenery.WATER[chapter.id][2]
				fx.ring(pos, 1.1, c, 0.45, 0.08, 0.05)
				if moving:
					fx.burst(at, Color(c, 0.8), 6, 3.6, 0.22, 0.4, -12.0, "fx_spark")
					Sfx.play("splash", -10.0)
	if sim_mode or warm or not (chapter.id in ["cumbres", "desierto"]):
		return
	for q in prints:
		if q[1] > 0.0:
			q[1] -= delta
			(q[0].material_override as StandardMaterial3D).albedo_color.a = 0.6 * clampf(q[1] / 2.5, 0.0, 1.0)
			q[0].visible = q[1] > 0.0
	if soaked or pos.distance_to(step_at) < 0.95:
		return
	var d := (pos - step_at).normalized()
	step_at = pos
	step_i += 1
	if prints.size() < 34:
		var mi := MeshInstance3D.new()
		mi.mesh = _step_mesh()
		mi.material_override = mi.mesh.material.duplicate()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(mi)
		prints.append([mi, 0.0])
	var s: Array = prints[(step_i - 1) % prints.size()]
	var o := d.orthogonal() * (0.2 if step_i % 2 == 0 else -0.2)
	s[0].position = Vector3(pos.x + o.x, 0.03, pos.y + o.y)
	s[0].rotation.y = atan2(d.x, d.y)
	s[1] = 7.0


func _step_mesh() -> Mesh:
	if not _mesh_cache.has("step"):
		var q := QuadMesh.new()
		q.size = Vector2(0.44, 0.7)
		q.orientation = PlaneMesh.FACE_Y
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# suela y tacon, con el borde suave
		var img := Image.create(32, 48, false, Image.FORMAT_RGBA8)
		for y in range(48):
			for x in range(32):
				var sole := Vector2((x - 15.5) / 11.0, (y - 30.0) / 15.0).length()
				var heel := Vector2((x - 15.5) / 8.5, (y - 8.0) / 7.0).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - minf(sole, heel)) * 3.5, 0.0, 1.0)))
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.albedo_color = Color(0.3, 0.44, 0.72, 0.6) if chapter.id == "cumbres" else Color(0.42, 0.22, 0.08, 0.6)
		q.material = m
		_mesh_cache["step"] = q
	return _mesh_cache["step"]


func _hp_scale() -> float:
	return Data.wave_hp(maxi(wave, 1))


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


func _update_waves(delta: float) -> void:
	if trial != "":
		if not trial_spawned and time > 2.0:
			_spawn_trial_boss()
		return
	if not falls.finale.is_empty():
		return
	if wave_state == "break":
		break_t -= delta
		if break_t <= 0.0:
			_start_wave(wave + 1)
		return
	wave_t += delta
	if wave_left > 0:
		spawn_acc += delta * (3.5 + wave * 0.25)
		while spawn_acc >= 1.0 and wave_left > 0:
			spawn_acc -= 1.0
			if enemies.size() >= Gfx.max_alive():
				spawn_acc = 0.0
				break
			_spawn(Data.pick_kind(wave_mix), _spawn_point())
			wave_left -= 1
	var alive := 0
	for z in enemies:
		if not z.dead and not z.boss and z.wave == wave:
			alive += 1
	wave_alive = alive
	if boss != null:
		boss_reinf_t -= delta
		if boss_reinf_t <= 0.0 and wave_left == 0:
			boss_reinf_t = 14.0
			wave_left = 6
	if wave_left == 0 and boss == null and missions.idle() and wave_t >= Data.wave_min_time(wave) * (0.6 if endless else 1.0) and (alive <= maxi(2, int(wave_total * 0.15)) or wave_t > Data.WAVE_MAX_TIME):
		_finish_wave()


func _start_wave(w: int) -> void:
	wave = w
	wave_state = "active"
	wave_t = 0.0
	spawn_acc = 0.0
	wave_total = int(round(Data.wave_count(w) * diff.count * rules.count()))
	wave_mix = Data.wave_mix(w, wave_mix.map(func(k): return k[0]), chapter.special)
	var bi: int = (w / 4 - 1 if w % 4 == 0 else -1) if endless else Data.BOSS_WAVES.get(w, -1)
	if rules.kind != "":
		bi = -1
		if rules.on.has("jefes") and w % 3 == 0:
			bi = w / 3 - 1
		elif w == goal_wave:
			bi = 2 if goal_wave < 12 else 3
	if bi >= 0:
		wave_total = int(wave_total * 0.5)
		boss_reinf_t = 12.0
	wave_left = wave_total
	if bi >= 0:
		_spawn_boss(bi)
	else:
		_banner("OLEADA %d" % w, Color("#ffcf3a"))
		if w > 1:
			Sfx.play("horn", -6.0)


func _finish_wave() -> void:
	if wave >= goal_wave and not endless:
		_end(true)
		return
	var bonus := int(round((8 + wave * 2) * gold_mult))
	run_gold += bonus
	fx.number(Vector3(pos.x, 3.6, pos.y), "+%d" % bonus, Color("#ffd84a"), 1.3)
	var heal := max_hp * 0.10 if not rules.on.has("sequia") else 0.0
	hp = minf(max_hp, hp + heal)
	Sfx.play("coin")
	wave_state = "break"
	break_t = 3.2
	_banner("¡OLEADA %d SUPERADA!" % wave, Color("#4ade6a"))


func _new_enemy_model(m: String) -> Dictionary:
	var def: Dictionary = Data.MODELS[m]
	var c: Dictionary
	c = Creatures.build(def) if def.has("file") else Models.character(def, false)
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
		if c.has("lift"):
			c.lift.scale = Vector3.ONE
		return c
	return _new_enemy_model(m)


func _release(c: Dictionary, m: String) -> void:
	c.root.visible = false
	c.model.rotation = Vector3.ZERO
	c.anim.stop()
	Models.set_overlay(c.meshes, null)
	if not pool.has(m):
		pool[m] = []
	pool[m].append(c)


func _spawn(kind: String, p: Vector2) -> Dictionary:
	var e: Dictionary = Data.ENEMIES[kind]
	var models: Array = chapter.normal if kind == "normal" else e.models
	var m: String = models[randi() % models.size()]
	var c := _get_model(m)
	var w := maxi(wave, 1)
	var hpv: float = e.hp * Data.wave_hp(w) * diff.hp * chapter.hp
	var z := {"id": next_id, "kind": kind, "m": m, "c": c, "pos": p, "hp": hpv, "maxhp": hpv, "wave": wave,
		"speed": e.speed * Data.wave_speed(w) * diff.spd * randf_range(0.9, 1.1), "r": e.r, "dmg": e.dmg * Data.wave_dmg(w) * diff.dmg * chapter.dmg,
		"xp": maxi(1, int(round(e.xp * (1.0 + 0.04 * (w - 1))))),
		"flash": 0.0, "kb": Vector2.ZERO, "slow": 0.0, "hitcd": {}, "dead": false, "boss": false,
		"atk": randf_range(1.0, 2.5), "act": 0.0, "walk": e.walk, "attack": e.attack, "face": 0.0}
	c.shadow.scale = Vector3.ONE * e.r * 2.6
	c.anim.play(e.walk, 0.0, e.wspeed * randf_range(0.9, 1.1))
	c.anim.seek(randf() * 0.8, true)
	if kind == "bomber":
		Models.set_overlay(c.meshes, Models.glow_mat)
	next_id += 1
	enemies.append(z)
	rules.spawned(z)
	_place_enemy(z)
	return z


func _spawn_boss(bi: int, forced := -1) -> void:
	if boss_order.is_empty():
		boss_order = chapter.bosses.duplicate()
		boss_order.shuffle()
		if boss_order[0] == last_first_boss:
			boss_order.push_back(boss_order.pop_front())
		last_first_boss = boss_order[0]
		# la ultima oleada es siempre el señor del mapa
		boss_order = boss_order.slice(0, 4) + [chapter.final]
	var idx: int = forced if forced >= 0 else boss_order[bi % boss_order.size()]
	var b: Dictionary = Data.BOSSES[idx]
	var slot := mini(bi, Data.BOSS_SLOT_HP.size() - 1)
	var p := pos + Vector2.RIGHT.rotated(randf() * TAU) * 11.0
	var c := _new_enemy_model(b.model)
	c.shadow.scale = Vector3.ONE * b.r * 2.6
	var hpv: float = Data.BOSS_SLOT_HP[slot] * float(b.hp) * Data.wave_hp(wave) * diff.hp * chapter.hp
	var z := {"id": next_id, "kind": b.id, "def": idx, "m": b.model, "c": c, "pos": p, "hp": hpv, "wave": wave,
		"speed": b.speed, "r": b.r, "dmg": Data.BOSS_SLOT_DMG[slot] * float(b.dmg) * Data.wave_dmg(wave) * diff.dmg * chapter.dmg, "xp": 40, "flash": 0.0, "kb": Vector2.ZERO, "slow": 0.0,
		"hitcd": {}, "dead": false, "boss": true, "name": b.name, "atk": 1.8, "act": 0.0, "busy": 0.0, "drive": 0.0, "last": [],
		"dir": Vector2.ZERO, "walk": b.walk, "attack": b.attack, "face": 0.0}
	z["maxhp"] = z.hp
	c.anim.play(b.walk)
	next_id += 1
	enemies.append(z)
	boss = z
	boss_serial = bi + 1
	boss_name.text = b.name
	boss_panel.visible = true
	shake = 1.6
	fx.ring(p, 4.5, Color(1, 0.35, 0.25), 0.6)
	fx.pillar(p, 1.3, b.color, 10.0, 0.9)
	fx.flash_light(Vector3(p.x, 2, p.y), Color(1, 0.3, 0.2), 6.0, 9.0, 0.5)
	if sim_mode or warm:
		return
	Sfx.start_music("jefe")
	Sfx.play("boss_in", 3.0)
	if trial == "":
		_start_intro(z, b)


func _spawn_trial_boss() -> void:
	trial_spawned = true
	wave = 1
	var t := Data.trial_info(trial, trial_rank)
	_spawn_boss(0, t.boss)
	boss.name = t.name
	var short := Data.trial_short(t, Save.hdata().pts)
	# la vida sigue al ataque del jugador y el golpe a su vida y defensa, para que el
	# combate sea exigente con equipo flojo o muy fuerte
	boss.maxhp = maxf(Data.TRIAL_BOSS_HP, base_atk * Data.TRIAL_HP_PER_ATK) * pow(float(t.hp), 0.7) * (1.0 + Data.TRIAL_SHORT_HP * short)
	boss.hp = boss.maxhp
	boss.dmg = maxf(Data.TRIAL_BOSS_DMG, max_hp * Data.TRIAL_HIT * (30.0 + defense) / 30.0) * float(t.dmg) * (1.0 + Data.TRIAL_SHORT_DMG * short)
	boss.speed *= 1.15
	boss["rest"] = 1.2
	boss_name.text = t.name
	_start_intro(boss, Data.BOSSES[t.boss])


func _place_enemy(z: Dictionary) -> void:
	var c: Dictionary = z.c
	c.root.position = Vector3(z.pos.x, 0, z.pos.y)
	# giran con peso: los jefes mas despacio que los pequeños
	c.root.rotation.y = lerp_angle(c.root.rotation.y, z.face, 1.0 - exp(-(z.get("turn", 8.0) if z.boss else 15.0) * get_process_delta_time()))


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
				Models.set_overlay(c.meshes, Models.glow_mat if z.kind == "bomber" else (z.get("tint", Models.freeze_mat) if z.slow > 0.0 else null))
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
		var sp: float = z.speed * (0.35 if z.slow > 0.0 else 1.0) * (0.72 if world.wet(z.pos) else 1.0) * (0.0 if z.has("flee") else 1.0)
		var vel := dir * sp
		if z.get("vuln", 0.0) > 0.0:
			z["vuln"] = z.vuln - delta
		if z.get("shoot", 0.0) > 0.0:
			# el disparo sale cuando la animacion llega al golpe, y del sitio que toca
			z["shoot"] = z.shoot - delta
			if z.shoot <= 0.0:
				var mz: Vector3 = Muzzle.point(c) if z.kind != "archer" else Guns.muzzle(c)
				match z.kind:
					"imp":
						_enemy_shot(z.pos, dir, z.dmg, "ember", 7.5, Color.WHITE, mz)
						Sfx.play("fire", -12.0)
					"fiend":
						for q in range(-1, 2):
							_enemy_shot(z.pos, dir.rotated(q * 0.3), z.dmg, "ember", 7.0, Color.WHITE, mz)
						Sfx.play("fire", -12.0)
					"archer":
						_enemy_shot(z.pos, dir, z.dmg, "bullet", 12.0, Color.WHITE, mz)
						guns.flash(mz, dir, 1.0, false)
						Sfx.play("gun", -12.0)
					_:
						_enemy_shot(z.pos, dir, z.dmg, "acid", 7.0, Color.WHITE, mz)
						Sfx.play("spit", -8.0)
		if z.get("stun", 0.0) > 0.0:
			# aturdido: ni camina ni ataca
			z["stun"] = z.stun - delta
			vel = Vector2.ZERO
			z.act = maxf(z.act, 0.1)
			z.atk = maxf(z.atk, 0.3)
		elif z.boss:
			vel = bosses.update(z, dir, dist, delta)
		elif z.kind == "spitter" or z.kind == "snake":
			z.atk -= delta
			if dist < 9.0:
				vel = Vector2.ZERO if dist > 6.0 else -dir * sp * 0.6
				if z.atk <= 0.0:
					z.atk = 2.6
					z.act = 0.6
					c.anim.play(z.attack, 0.1)
					z["shoot"] = 0.22
		elif z.kind == "archer" or z.kind == "imp":
			z.atk -= delta
			if dist < 11.0:
				vel = Vector2.ZERO if dist > 7.0 else -dir * sp * 0.7
				z.face = atan2(dir.x, dir.y)
				if z.atk <= 0.0:
					z.atk = 3.0
					z.act = 0.7
					c.anim.play(z.attack, 0.1)
					if z.kind == "imp":
						z["shoot"] = 0.22
					else:
						# levanta el arma y una linea fina avisa por donde va la bala
						z["shoot"] = 0.3
						fx.line_warn(z.pos, dir, 9.0, 0.3, 0.7)
		elif z.kind == "shaman":
			z.atk -= delta
			if dist < 7.0:
				vel = -dir * sp
			elif dist < 10.0:
				vel = Vector2.ZERO
			if z.atk <= 0.0:
				z.atk = 4.5
				z.act = 0.9
				c.anim.play(z.attack, 0.1)
				_shaman_heal(z)
		elif z.kind == "cactling":
			# se planta, avisa y suelta espinas en todas direcciones
			z.atk -= delta
			if z.atk <= 0.0 and dist < 8.0:
				z.atk = 4.2
				z["spike"] = 0.7
				z.act = 0.9
				c.anim.play(z.attack, 0.1)
				fx.telegraph(z.pos, 1.6, 0.7, Color(1.0, 0.55, 0.15, 0.9))
			var sk: float = z.get("spike", 0.0)
			if sk > 0.0:
				vel = Vector2.ZERO
				z["spike"] = sk - delta
				if sk - delta <= 0.0:
					for q in range(6):
						_enemy_shot(z.pos, Vector2.RIGHT.rotated(TAU * q / 6.0), z.dmg, "spike", 7.5)
					Sfx.play("kunai", -6.0)
		elif z.kind == "bat":
			vel = (dir + dir.orthogonal() * sin(time * 4.0 + z.id) * 0.9).normalized() * sp
		elif z.kind == "bear":
			# el animatronico se descompone a media vida: ojos rojos y a correr
			if not z.has("mad") and z.hp < z.maxhp * 0.5:
				z["mad"] = true
				z.speed *= 2.1
				z.walk = "Running_A"
				z.dmg *= 1.25
				fx.ring(z.pos, 2.4, Color(1.0, 0.2, 0.15), 0.4, 0.12, 0.35)
				fx.burst(Vector3(z.pos.x, 2.2, z.pos.y), Color(1.0, 0.85, 0.3), 10, 4.0, 0.35, 0.5, -4.0, "fx_spark", true)
				Sfx.play("roar", -12.0)
		elif z.kind == "orc":
			z.atk -= delta
			if z.atk <= 0.0 and dist < 3.0:
				# hachazo al suelo, avisado
				z.atk = 3.0
				z.act = 1.15
				c.anim.play(z.attack, 0.12, 0.75)
				var hit: Vector2 = z.pos + dir * 1.6
				fx.telegraph(hit, 2.0, 0.8, Color(1.0, 0.18, 0.12, 0.95))
				bosses._later(z, 0.8, func():
					fx.ring(hit, 2.0, Color(1.0, 0.6, 0.3), 0.3, 0.12, 0.35)
					fx.debris(Vector3(hit.x, 0.3, hit.y), Color(0.42, 0.34, 0.26), 6, 6.0)
					Sfx.play("hit", -4.0)
					if hit.distance_to(pos) < 2.3:
						_hurt(z.dmg * 1.3))
		elif z.kind == "ninja":
			z.atk -= delta
			if z.atk <= 0.0 and dist < 10.0:
				z.atk = 3.6
				z.act = 1.0
				_ninja_jump(z)
		elif z.kind == "templar":
			# avanza cubierto; baja el escudo para pegar y ahi es cuando hay que darle
			z.atk -= delta
			if z.atk <= 0.0:
				if z.has("guard"):
					z.erase("guard")
					z.atk = 2.4
				else:
					z["guard"] = true
					z.atk = 2.8
				c.anim.play("Melee_Blocking" if z.has("guard") else z.walk, 0.2)
			if z.has("guard"):
				z.act = 0.15
				z.face = atan2(dir.x, dir.y)
				vel = dir * sp * 3.0
		elif z.kind == "fiend" or z.kind == "witch":
			z.atk -= delta
			if dist < 9.5:
				vel = Vector2.ZERO if dist > 6.0 else -dir * sp * 0.7
				z.face = atan2(dir.x, dir.y)
				if z.atk <= 0.0:
					z.atk = 3.4
					z.act = 0.8
					c.anim.play(z.attack, 0.1)
					if z.kind == "fiend":
						z["shoot"] = 0.14
					else:
						_witch_brew(z)
		elif z.kind == "spider" or z.kind == "frog" or z.kind == "wolf":
			z.atk -= delta
			var leap: float = z.get("leap", 0.0)
			if leap > 0.0:
				z["leap"] = leap - delta
				# 0.45 s encogida (aviso) y despues el salto
				vel = Vector2.ZERO if leap > 0.35 else z.dir * 13.0
				c.model.position.y = sin(clampf((0.35 - leap) / 0.35, 0.0, 1.0) * PI) * 1.4
				if leap - delta <= 0.0:
					c.model.position.y = 0.0
			elif z.atk <= 0.0 and dist < 7.0 and dist > 2.0:
				z.atk = 3.2
				z["leap"] = 0.8
				z["dir"] = dir
				z.act = 0.8
				c.anim.play(z.attack, 0.05)
				fx.line_warn(z.pos, dir, 4.6, 0.45, 1.3)
		if z.act > 0.0 and not z.boss and z.get("leap", 0.0) <= 0.0:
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
		# murcielagos y fantasmas pasan por encima de los obstaculos
		if not z.boss and z.kind != "bat" and z.kind != "ghost":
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
			elif hurt_cd <= 0.0 and z.get("stun", 0.0) <= 0.0:
				if z.act <= 0.0 and not z.boss:
					z.act = 0.5
					c.anim.play(z.attack, 0.08, 1.4)
				# rozar a un guardian quita menos que sus ataques: el guerrero tiene que pegarse
				_hurt(z.dmg * (0.4 if z.boss and trial != "" else 1.0))


## Bomba de humo: desaparece y reaparece a tu espalda, con un aviso antes del tajo.
func _ninja_jump(z: Dictionary) -> void:
	var smoke := func(p: Vector2):
		fx.burst(Vector3(p.x, 0.9, p.y), Color(0.35, 0.33, 0.42, 0.85), 12, 2.4, 1.0, 0.55, 0.6)
	smoke.call(z.pos)
	Sfx.play("whoosh", -12.0)
	z.c.root.visible = false
	var back := Vector2(-sin(facing), -cos(facing))
	var to: Vector2 = world.push_out(pos + back.rotated(randf_range(-0.7, 0.7)) * 2.3, z.r)
	bosses._later(z, 0.35, func():
		z.pos = to
		z.c.root.visible = true
		smoke.call(to)
		var d: Vector2 = (pos - to).normalized()
		z.face = atan2(d.x, d.y)
		z.c.anim.play(z.attack, 0.05, 0.8)
		fx.telegraph(to + d * 1.5, 1.7, 0.5, Color(1.0, 0.18, 0.12, 0.95))
		bosses._later(z, 0.5, func():
			fx.slash(Vector3(to.x, 0, to.y), d.angle(), 3.0, 0.9, Color(0.8, 0.9, 1.0), 0.18, false, randf() < 0.5)
			Sfx.play("slash", -8.0)
			if (to + d * 1.5).distance_to(pos) < 2.0:
				_hurt(z.dmg * 1.2)))


## Frasco de la bruja: vuela hasta donde estabas y revienta en verde.
func _witch_brew(z: Dictionary) -> void:
	var to := pos
	fx.telegraph(to, 1.9, 0.95, Color(0.55, 1.0, 0.25, 0.95))
	bosses._later(z, 0.3, func():
		bosses._lob(z, Muzzle.point(z.c), Vector3(to.x, 0.2, to.y), 3.2, 0.65, Color(0.5, 0.95, 0.2), 0.3))
	bosses._later(z, 0.95, func():
		fx.blast(to, 1.9, Color(0.85, 1.0, 0.4), Color(0.3, 0.75, 0.1))
		fx.poison_pool(to, 1.7, 1.6)
		Sfx.play("spit", -6.0)
		if to.distance_to(pos) < 2.1:
			player_slow = maxf(player_slow, 0.8)
			_hurt(z.dmg * 1.1))


func _enemy_shot(from: Vector2, dir: Vector2, dmg: float, kind: String, spd := 7.0, col := Color.WHITE, start := Vector3.INF) -> void:
	var n: Node3D
	match kind:
		"acid":
			n = _enemy_orb(Color(0.45, 0.85, 0.1), 0.32)
		"bullet":
			n = guns.bullet(Color(1.0, 0.3, 0.15), 1.25)
		"boss":
			n = _enemy_orb(col, 0.42)
		"ember":
			n = _enemy_orb(Color(1.0, 0.42, 0.06), 0.36)
		"spike":
			n = Node3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.0
			sm.bottom_radius = 0.13
			sm.height = 0.75
			sm.radial_segments = 6
			var sp := MeshInstance3D.new()
			sp.mesh = sm
			sp.material_override = fx._flat_mat(Color(1.0, 0.93, 0.62))
			sp.rotation.x = PI / 2.0
			n.add_child(sp)
		_:
			n = _enemy_orb(Color(0.65, 0.25, 0.95), 0.38)
	if kind != "bullet":
		add_child(n)
	# sale de la boca, la mano o el arma y baja hasta la altura del heroe
	if start != Vector3.INF:
		from = Vector2(start.x, start.z)
	var h := start.y if start != Vector3.INF else 1.2
	n.position = Vector3(from.x, h, from.y)
	if kind == "bullet":
		n.rotation = Vector3(PI / 2.0, atan2(dir.x, dir.y), 0)
	elif kind == "spike":
		n.rotation.y = atan2(dir.x, dir.y)
		fx.trail(n, Vector3.ZERO, 8, 0.14, Color(1.0, 0.9, 0.8), Color(1.0, 0.25, 0.15), 2.0, 0.0)
	eshots.append({"h": h, "node": n, "pos": from, "vel": dir * spd, "dmg": dmg, "life": 4.0})


func _shaman_heal(z: Dictionary) -> void:
	var green := Color(0.35, 1.0, 0.55)
	fx.ring(z.pos, 6.0, green, 0.6, 0.08, 0.25)
	fx.pillar(z.pos, 0.6, green, 5.0, 0.5)
	for o in enemies:
		if not o.dead and not o.boss and o != z and o.pos.distance_to(z.pos) < 6.0 and o.hp < o.maxhp:
			o.hp = minf(o.maxhp, o.hp + o.maxhp * 0.35)
			fx.burst(Vector3(o.pos.x, 1.2, o.pos.y), green, 6, 1.5, 0.45, 0.7, 2.5, "fx_glow", true)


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
			_hit(o, 40.0 * Data.wave_hp(maxi(wave, 1)), (o.pos - z.pos).normalized() * 10.0, false)


func _hurt(dmg: float) -> void:
	if hurt_cd > 0.0 or state != "play":
		return
	if gadgets.absorb():
		return
	if sets.get("viento", 0) >= 6 and randf() < 0.2:
		hurt_cd = 0.4
		fx.number(Vector3(pos.x, 3.0, pos.y), "¡ESQUIVA!", Color("#8dffc8"), 1.1)
		fx.ring(pos, 1.6, Color(0.5, 1.0, 0.75), 0.25, 0.08, 0.15)
		return
	var d := dmg * 30.0 / (30.0 + defense) * rules.taken()
	hp -= d
	hurt_cd = 0.55
	shake = maxf(shake, 0.6)
	Sfx.play("hurt")
	Sfx.buzz(35)
	if sets.get("coloso", 0) >= 6 and stomp_cd <= 0.0:
		stomp_cd = 3.0
		_stomp()
	Models.set_overlay(hero.meshes, Models.hurt_mat)
	moves.hurt()
	fx.number(Vector3(pos.x, 3.0, pos.y), str(int(ceil(d))), Color("#ff4a4a"), 1.2)
	if hp <= 0.0:
		if sets.get("fenix", 0) >= 6 and not revived:
			_rebirth()
			return
		hp = 0.0
		_end(false)


## Coloso (6 piezas): onda que aplasta a los que rodean al heroe.
func _stomp() -> void:
	fx.ring(pos, 4.6, Color(1.0, 0.8, 0.5), 0.4, 0.12, 0.35)
	fx.debris(Vector3(pos.x, 0.3, pos.y), Color(0.5, 0.4, 0.3), 12, 8.0)
	fx.scorch(pos, 2.4)
	Sfx.play("rumble", -4.0)
	for z in enemies:
		if not z.dead and z.pos.distance_to(pos) < 4.6 + z.r:
			if not z.boss:
				z["stun"] = maxf(z.get("stun", 0.0), 0.7)
			_hit(z, _dmg(38.0), (z.pos - pos).normalized() * 14.0, false)


## Fenix (6 piezas): una vez por partida, el heroe renace entre llamas.
func _rebirth() -> void:
	revived = true
	hp = max_hp * 0.5
	hurt_cd = 2.5
	_banner("¡EL FÉNIX RENACE!", Color("#ff9a3a"))
	fx.explosion(pos, 5.0)
	fx.pillar(pos, 1.8, Color(1.0, 0.5, 0.1), 13.0, 1.2)
	fx.runes_burst(pos, 5.0, Color(1.0, 0.6, 0.2))
	Sfx.play("legend")
	Sfx.buzz(200)
	shake = 1.6
	for z in enemies:
		if not z.dead and z.pos.distance_to(pos) < 5.0 + z.r:
			_hit(z, _dmg(80.0), (z.pos - pos).normalized() * 16.0, false)


# ================================================================== HABILIDADES

func _cd(base: float) -> float:
	return base * (1.0 - cdr) * pow(0.92, skills.get("clock", 0))


func _dmg(base: float) -> float:
	return base * base_atk / 10.0 * dmg_mult * (1.6 if ability.buff_t > 0.0 else 1.0)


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
		if id == "saw" or id == "barrier" or id == "mines":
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
			"poison": ok = _do_poison(lv)
			"vortex": ok = _do_vortex(lv)
			"arrows": ok = _do_arrows(lv)
			"dragon": ok = _do_dragon(lv)
		timers[id] = _cd(_base_cd(id, lv)) * (0.65 if id == "slash" and ability.buff_t > 0.0 else 1.0) if ok else 0.1


func _base_cd(id: String, lv: int) -> float:
	match id:
		"slash": return style.cd
		"kunai": return 1.1 - 0.06 * lv
		"bolt": return 2.4 - (0.6 if lv >= 4 else 0.0)
		"frost": return 4.0 - 0.3 * lv
		"meteor": return 3.4 - 0.25 * lv
		"poison": return 3.8
		"vortex": return 9.0 - 0.3 * lv
		"arrows": return 4.4
		"dragon": return 3.8 - (0.8 if lv >= 4 else 0.0)
	return 1.0


func _do_main(lv: int) -> bool:
	var mult := 1.0 + 0.3 * (int(lv >= 2) + int(lv >= 4))
	if style.get("proj", "") == "bolt":
		return powers.mage_attack(lv)
	if style.get("proj", "") == "soul":
		return powers.necro.attack(lv)
	if style.get("proj", "") == "bullet":
		return guns.attack(lv, mult)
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
	moves.strike()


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
				legend.proc(z)
				if s.hit.size() == 1:
					_hitstop(0.045)
					shake = maxf(shake, 0.35)
		if s.t < s.dur + 0.02:
			keep.append(s)
	sweeps = keep


## Camara lenta: dura hasta que el final del jefe la quita.
func _slow(k: float) -> void:
	hitstop_cd = 9.0
	Engine.time_scale = k


## Barriles, cajas y vasijas: se rompen al pasar, al golpear cerca o con un disparo.
func _smash_props() -> void:
	if not world.chest.is_empty() and is_instance_valid(world.chest.node) and pos.distance_to(world.chest.pos) < 1.9:
		world.smashed[world.chest.key] = true
		world.chest.node.queue_free()
		var cp: Vector2 = world.chest.pos
		world.chest = {}
		world.secret = Vector2i(9999, 9999)
		Save.goal.track("secrets", 1)
		fx.explosion(cp, 2.6, Color(1.0, 0.9, 0.5), Color(1.0, 0.7, 0.2))
		for i in range(14):
			_pickup("coin", cp + Vector2.RIGHT.rotated(TAU * i / 14.0) * randf_range(1.0, 2.6), 3 + wave / 5)
		_open_chest(cp, 1)
	for q in world.props:
		if q.gone:
			continue
		var d: float = q.pos.distance_to(pos)
		if d > 14.0:
			continue
		var hit: bool = d < q.get("reach", 1.35) or (d < float(style.get("range", 3.0)) * 0.9 and not sweeps.is_empty() and style.type == "melee")
		if not hit:
			for s in shots:
				if s.pos.distance_to(q.pos) < 1.0:
					hit = true
					break
		if not hit and boss != null and boss.pos.distance_to(q.pos) < boss.r + 1.0:
			hit = true
		if hit:
			_smash(q)


func _smash(q: Dictionary) -> void:
	q.gone = true
	world.smashed[q.key] = true
	if q.has("cols"):
		# la pared agrietada se viene abajo y deja el paso libre
		for p in q.cols:
			var ck := Vector2i(int(floor(p.x / 4.0)), int(floor(p.y / 4.0)))
			if world.colliders.has(ck):
				world.colliders[ck] = world.colliders[ck].filter(func(c): return (c[0] as Vector2).distance_to(p) > 0.05)
			fx.debris(Vector3(p.x, 1.4, p.y), q.col, 9, 9.0)
		_banner("¡CÁMARA SECRETA!", Color("#ffd84a"))
		Sfx.play("boom")
		shake = 1.2
	if is_instance_valid(q.node):
		q.node.queue_free()
	var at := Vector3(q.pos.x, 0.7, q.pos.y)
	fx.debris(at, q.col, 11, 8.0)
	fx.burst(at, Color(q.col.lightened(0.35), 0.6), 7, 2.6, 0.8, 0.5, 0.3)
	Sfx.play("hit", -4.0)
	shake = maxf(shake, 0.25)
	var r := randf()
	if r < 0.45:
		for i in range(randi_range(1, 3)):
			_pickup("coin", q.pos + Vector2(randf_range(-0.7, 0.7), randf_range(-0.7, 0.7)), 1)
	elif r < 0.75:
		_pickup("gem", q.pos, 2 + wave / 4)
	elif r < 0.81:
		_pickup("meat", q.pos, 0)
	elif r < 0.83:
		_pickup("magnet", q.pos, 0)


func _hitstop(dur: float) -> void:
	if hitstop_cd > 0.0 or state != "play" or sim_mode or warm:
		return
	hitstop_cd = 0.22
	Engine.time_scale = 0.06
	get_tree().create_timer(dur, true, false, true).timeout.connect(func():
		if falls.finale.is_empty() or falls.finale.done:
			Engine.time_scale = 1.0)


func _do_kunai(lv: int) -> bool:
	var t = _nearest(pos, 13.0)
	if t == null:
		return false
	var n := 1 + int(lv >= 2) + int(lv >= 4) + (2 if lv >= 5 else 0)
	var base: float = (t.pos - pos).angle()
	var evo := lv >= Data.EVOLVED
	if evo:
		n = 10
		fx.ring(pos, 2.2, Color(0.75, 0.88, 1.0), 0.25, 0.08, 0.1)
	for i in range(n):
		var a := base + ((i - (n - 1) / 2.0) * 0.16 if not evo else TAU * i / n)
		var v := Vector2.RIGHT.rotated(a)
		var node := Models.prop("weapons/dagger_A.gltf", false)
		node.scale = Vector3.ONE * 1.8
		add_child(node)
		fx.trail(node, Vector3.ZERO, 7, 0.16, Color(0.85, 0.93, 1.0), Color(0.25, 0.4, 0.75), 1.2, 0.0)
		var palm: Vector3 = Muzzle.bone(hero, "handslot.l" if i % 2 == 0 else "handslot.r")
		shots.append({"k": "kunai", "node": node, "pos": Vector2(palm.x, palm.z) + v * 0.3, "vel": v * 16.0, "dmg": _dmg(8.0) * (1.3 if lv >= 4 else 1.0),
			"life": 0.9, "pierce": 5 if evo else 1 + int(lv >= 3), "hit": {}, "y": 1.3})
	Sfx.play("kunai", -4.0)
	return true


func _orbit(lv: int) -> void:
	var evo := lv >= Data.EVOLVED
	var n := 9 if evo else 2 + int(lv >= 2) + int(lv >= 4) + (2 if lv >= 5 else 0)
	while orbit_nodes.size() < n:
		var s: Node3D = fx.sword(Color(1.0, 0.42, 0.05), 0.9)
		add_child(s)
		# hoja envuelta en fuego: estela desde la punta + llamas
		var tip := Node3D.new()
		tip.position = Vector3(0, 1.1, 0)
		s.add_child(tip)
		var em := fx.emitter(Color(1.0, 0.4, 0.05), 14, 0.45, 0.55, 3.0)
		tip.add_child(em)
		var gl := fx.billboard("fx_glow", Vector3.ZERO, 1.5, Color(1.0, 0.4, 0.05, 0.6))
		gl.reparent(tip, false)
		gl.position = Vector3(0, -0.4, 0)
		fx.trail(s, Vector3(0, 1.15, 0), 11, 0.42, Color(1.0, 0.6, 0.1), Color(0.75, 0.1, 0.0), 1.2)
		orbit_nodes.append(s)
	var rad := 2.7 + (0.7 if lv >= 3 else 0.0)
	var spd := 3.0 + (1.3 if lv >= 3 else 0.0)
	var dmg := _dmg(9.0) * (1.4 if lv >= 4 else 1.0)
	for i in range(n):
		var a := orbit_ang * spd + TAU * i / n
		var r_i := rad
		var turn := 1.0
		if evo:
			# 4 dentro, 5 fuera y al reves
			var inner := i < 4
			turn = 1.0 if inner else -1.0
			a = orbit_ang * spd * turn * (1.0 if inner else 0.8) + TAU * (i if inner else i - 4) / (4.0 if inner else 5.0)
			r_i = 2.5 if inner else 4.7
		var p := pos + Vector2.RIGHT.rotated(a) * r_i
		var node: Node3D = orbit_nodes[i]
		node.position = Vector3(p.x, 1.1, p.y)
		# espada tumbada, la punta apunta en la direccion del giro
		var fwd := Vector3(-sin(a), 0, cos(a)) * turn
		node.basis = Basis.looking_at(fwd, Vector3.UP) * Basis(Vector3.RIGHT, -PI / 2.0) * Basis(Vector3.UP, PI / 2.0)
		node.basis = node.basis.scaled(Vector3.ONE * 2.1)
		for z in enemies:
			if z.dead:
				continue
			if z.pos.distance_to(p) < z.r + 0.8 and time > z.hitcd.get("fire", 0.0):
				z.hitcd["fire"] = time + 0.4
				fx.impact(Vector3(p.x, 1.2, p.y), Color(1.0, 0.5, 0.1))
				_hit(z, dmg, (z.pos - pos).normalized() * 5.0, false)


func _do_bolt(lv: int) -> bool:
	var t = _nearest(pos, 12.0)
	if t == null:
		return false
	var evo := lv >= Data.EVOLVED
	var times := 3 if evo else (2 if lv >= 5 else 1)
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
				if evo:
					fx.bolt(to + Vector3(-2.0, 14, 1.0), to)
					fx.blast(cur.pos, 2.8, Color(0.8, 0.93, 1.0), Color(0.2, 0.45, 1.0))
					fx.scorch(cur.pos, 1.8)
					for z in enemies:
						if not z.dead and z != cur and z.pos.distance_to(cur.pos) < 2.8 + z.r:
							_hit(z, dmg * 0.7, (z.pos - cur.pos).normalized() * 6.0, false)
			else:
				fx.bolt(from, to)
			fx.spark(to, 2.6, Color(0.65, 0.85, 1.0), 0.2, 4.0)
			fx.ring(cur.pos, 1.2, Color(0.55, 0.8, 1.0), 0.28, 0.14, 0.45)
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
	var evo := lv >= Data.EVOLVED
	if evo:
		rad = 8.6
		dmg *= 1.5
	for z in enemies:
		if z.dead:
			continue
		var d: Vector2 = z.pos - pos
		if d.length() < rad + z.r:
			_hit(z, dmg, d.normalized() * 7.0, false)
			z.slow = freeze
			if evo and not z.boss:
				z["stun"] = 1.5
			z["tint"] = Models.freeze_mat
			Models.set_overlay(z.c.meshes, Models.freeze_mat)
	fx.frost_nova(pos, rad)
	if evo:
		fx.frost_nova(pos, rad * 0.5)
		fx.ring(pos, rad, Color(0.8, 0.95, 1.0), 0.7, 0.05, 0.3)
	shake = maxf(shake, 0.3)
	Sfx.play("frost")
	return true


func _do_meteor(lv: int) -> bool:
	if _nearest(pos, 13.0) == null:
		return false
	var n := 1 + int(lv >= 2) + int(lv >= 4) + (3 if lv >= 5 else 0) + (2 if lv >= Data.EVOLVED else 0)
	var rad := 2.4 + (1.0 if lv >= 3 else 0.0)
	for i in range(n):
		var t = _nearest(pos + Vector2(randf_range(-5, 5), randf_range(-5, 5)), 13.0)
		if t == null:
			break
		var target: Vector2 = t.pos + Vector2(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8))
		var ball := fx.meteor_rock(0.85)
		add_child(ball)
		ball.position = Vector3(target.x + 6.0, 16.0, target.y - 6.0)
		var em := fx.emitter(Color(1.0, 0.45, 0.05), 26, 0.4, 0.95, 0.5)
		em.local_coords = false
		ball.add_child(em)
		var smoke := fx.emitter(Color(0.2, 0.15, 0.13, 0.6), 14, 0.7, 1.1, 1.0)
		smoke.local_coords = false
		ball.add_child(smoke)
		fx.trail(ball, Vector3.ZERO, 7, 0.5, Color(1.0, 0.8, 0.4), Color(1.0, 0.25, 0.02), 1.6)
		var dur := 0.75 + 0.18 * i
		fx.telegraph(target, rad, dur, Color(1.0, 0.45, 0.1, 0.85))
		timed.append({"t": dur, "dur": dur, "k": "meteor", "pos": target, "r": rad, "node": ball, "burn": lv >= Data.EVOLVED,
			"dmg": _dmg(40.0) * (1.4 if lv >= 4 else 1.0)})
	return true


# ---------------------------------------------------------------- PODERES NUEVOS

func _do_poison(lv: int) -> bool:
	var t = _nearest(pos, 11.0)
	if t == null:
		return false
	var n := 1 + int(lv >= 2) + int(lv >= 5) - int(lv >= Data.EVOLVED)
	for i in range(n):
		var tg = _nearest(pos + Vector2(randf_range(-4, 4), randf_range(-4, 4)), 11.0)
		if tg == null:
			tg = t
		var target: Vector2 = tg.pos + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
		var flask: Node3D = fx.fireball(0.3, Color(0.85, 1.0, 0.55), Color(0.3, 0.8, 0.1), 1.8)
		add_child(flask)
		var dur := 0.55 + 0.12 * i
		timed.append({"t": dur, "dur": dur, "k": "flask", "from": pos, "pos": target, "node": flask, "lv": lv})
	Sfx.play("kunai", -4.0)
	return true


func _make_pool(p: Vector2, lv: int) -> void:
	var r := 2.3 + (0.7 if lv >= 3 else 0.0)
	var life := 4.0 * (2.0 if lv >= 5 else 1.0)
	var evo := lv >= Data.EVOLVED
	if evo:
		r = 4.4
		life = 7.0
		fx.poison_pool(p, r, life, Color(0.42, 0.01, 0.06), Color(0.95, 0.12, 0.18))
	else:
		fx.poison_pool(p, r, life)
	pools.append({"pos": p, "r": r, "life": life, "t": 0.0, "tick": 0.0,
		"dmg": _dmg(5.0) * (1.4 if lv >= 4 else 1.0) * (1.4 if evo else 1.0), "slow": 0.9 if lv >= 4 else 0.6, "drain": evo})


## Suelo en llamas que dejan los meteoros evolucionados.
func _burn_pool(p: Vector2, r: float, dmg: float) -> void:
	fx.poison_pool(p, r, 2.6, Color(1.0, 0.33, 0.03), Color(1.0, 0.85, 0.35))
	pools.append({"pos": p, "r": r, "life": 2.6, "t": 0.0, "tick": 0.3, "dmg": dmg, "slow": 0.0})


func _update_pools(delta: float) -> void:
	for pl in pools:
		pl.t += delta
		pl.tick -= delta
		var now: bool = pl.tick <= 0.0
		if now:
			pl.tick = 0.5
		var fed := 0
		for z in enemies:
			if z.dead:
				continue
			if z.pos.distance_to(pl.pos) < pl.r + z.r * 0.6:
				if pl.slow > 0.0:
					if z.slow <= 0.0:
						z["tint"] = Models.poison_mat
						Models.set_overlay(z.c.meshes, Models.poison_mat)
					z.slow = maxf(z.slow, pl.slow)
				if now:
					fed += 1
					_hit(z, pl.dmg, Vector2.ZERO, false)
		if fed > 0 and pl.get("drain", false) and hp < max_hp:
			var heal := max_hp * minf(0.004 * fed, 0.016)
			hp = minf(max_hp, hp + heal)
			fx.burst(Vector3(pos.x, 1.0, pos.y), Color(1.0, 0.3, 0.35), 4, 1.4, 0.35, 0.6, 2.0, "fx_spark", true)
	pools = pools.filter(func(pl): return pl.t < pl.life)


func _do_vortex(lv: int) -> bool:
	var t = _nearest(pos, 11.0)
	if t == null:
		return false
	_aim(t.pos - pos)
	_add_vortex(t.pos, lv)
	Sfx.play("vortex", -2.0)
	return true


func _add_vortex(p: Vector2, lv: int) -> void:
	var evo := lv >= Data.EVOLVED
	var pull := 3.4 + (0.6 if lv >= 2 else 0.0) + (1.2 if evo else 0.0)
	var node: Node3D = fx.black_hole(pull)
	node.position = Vector3(p.x, 0.0, p.y)
	if evo:
		node.scale = Vector3(1.0, 1.0, 1.0)
		for k in ["core", "ring0", "ring1", "ring2"]:
			node.get_node(k).position.y = 2.1
	add_child(node)
	vortices.append({"node": node, "pos": p, "t": 0.0, "tick": 0.0, "pull": pull, "lv": lv, "held": {}, "cap": 5 + lv + (5 if evo else 0),
		"dur": 1.5 + (0.4 if lv >= 4 else 0.0), "dmg": _dmg(5.0) * (1.4 if lv >= 3 else 1.0) * (1.4 if evo else 1.0)})


func _update_vortices(delta: float) -> void:
	for v in vortices:
		v.t += delta
		v.tick -= delta
		fx.black_hole_step(v.node, v.t, v.dur, delta, 1.35 if v.lv >= Data.EVOLVED else 1.0)
		var tick: bool = v.tick <= 0.0
		if tick:
			v.tick = 0.3
		for z in enemies:
			if z.dead:
				continue
			var dist: float = z.pos.distance_to(v.pos)
			if dist > v.pull + z.r:
				continue
			# arrastra a unos pocos y nunca dos veces seguidas: el resto de la horda sigue viniendo
			if not z.boss and not z.has("elite"):
				if not v.held.has(z.id) and v.held.size() < v.cap and time > z.get("free_t", 0.0):
					v.held[z.id] = true
					z["free_t"] = time + 7.0
				if v.held.has(z.id):
					var heavy := 0.45 if z.r >= 0.85 else 1.0
					z.pos = z.pos.move_toward(v.pos + (z.pos - v.pos).rotated(1.0).limit_length(1.1), 4.2 * heavy * delta)
			if tick:
				_hit(z, v.dmg, Vector2.ZERO, false)
		if v.t >= v.dur:
			var rad := 3.6 + (1.2 if v.lv >= 4 else 0.0) + (2.0 if v.lv >= Data.EVOLVED else 0.0)
			for z in enemies:
				if not z.dead and z.pos.distance_to(v.pos) < rad + z.r:
					_hit(z, v.dmg * (6.0 if v.lv < 5 else 8.0), (z.pos - v.pos).normalized() * 12.0, true)
			fx.blast(v.pos, rad, Color(0.85, 0.6, 1.0), Color(0.45, 0.1, 0.9))
			fx.ring(v.pos, rad * 1.6, Color(0.7, 0.35, 1.0), 0.5, 0.12, 0.35)
			shake = maxf(shake, 0.8)
			Sfx.play("boom", -4.0)
			v.node.queue_free()
	vortices = vortices.filter(func(v): return v.t < v.dur)


func _do_arrows(lv: int) -> bool:
	var t = _nearest(pos, 11.0)
	if t == null:
		return false
	var evo := lv >= Data.EVOLVED
	var zones := 4 if evo else 1 + int(lv >= 2) + int(lv >= 5)
	var count := 9 + (4 if lv >= 3 else 0) + (10 if lv >= 5 else 0)
	var dmg := _dmg(6.0) * (1.4 if lv >= 4 else 1.0) * (1.3 if evo else 1.0)
	for i in range(zones):
		var tg = _nearest(pos + Vector2(randf_range(-5, 5), randf_range(-5, 5)), 11.0)
		if tg == null:
			tg = t
		var center: Vector2 = tg.pos + Vector2(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8))
		var rad := 3.0
		fx.telegraph(center, rad, 0.75, Color(1.0, 0.9, 0.45, 0.9))
		for j in range(count):
			var off: Vector2 = Vector2.RIGHT.rotated(randf() * TAU) * rad * sqrt(randf())
			var node: Node3D = guns.bullet(Color(1.0, 0.5, 0.12) if evo else Color(1.0, 0.78, 0.35), 2.0 if evo else 1.5, 0.2)
			node.position = Vector3(center.x, 16.0, center.y)
			node.visible = false
			timed.append({"t": 0.75 + j * 0.04, "k": "arrow", "pos": center + off, "dmg": dmg, "node": node, "dur": 0.38})
	Sfx.play("kunai", -2.0)
	return true


func _do_dragon(lv: int) -> bool:
	var t = _nearest(pos, 7.5)
	if t == null:
		return false
	dragon_dir = (t.pos - pos).normalized()
	dragon_lv = lv
	dragon_t = 1.0 + (0.5 if lv >= 4 else 0.0)
	dragon_len = 6.0 + (1.8 if lv >= 2 else 0.0)
	dragon_half = deg_to_rad(26.0 * (1.6 if lv >= 5 else 1.0))
	dragon_dmg = _dmg(4.0) * (1.4 if lv >= 3 else 1.0)
	var evo := lv >= Data.EVOLVED
	if evo:
		dragon_t = 2.2
		dragon_len = 8.6
		dragon_half = deg_to_rad(38.0)
		dragon_dmg *= 1.5
	if dragon_node != null:
		dragon_node.queue_free()
	dragon_node = fx.flame_cone(dragon_len, dragon_half, evo)
	add_child(dragon_node)
	_aim(dragon_dir)
	Sfx.play("fire", -2.0)
	return true


func _update_dragon(delta: float) -> void:
	if dragon_node == null:
		return
	if dragon_t <= 0.0:
		fx.flame_stop(dragon_node)
		dragon_node = null
		return
	dragon_t -= delta
	var evo := dragon_lv >= Data.EVOLVED
	var tg = _nearest(pos, 9.0)
	if evo:
		dragon_dir = dragon_dir.rotated(delta * 5.8)
	elif tg != null:
		var want: Vector2 = (tg.pos - pos).normalized()
		dragon_dir = Vector2.from_angle(lerp_angle(dragon_dir.angle(), want.angle(), minf(1.0, delta * 5.0)))
	facing = atan2(dragon_dir.x, dragon_dir.y)
	aim_lock = 0.2
	var lips: Vector3 = Muzzle.face(hero)
	dragon_node.position = lips + Vector3(dragon_dir.x, 0, dragon_dir.y) * 0.1
	dragon_node.basis = Basis.looking_at(Vector3(dragon_dir.x, -0.1, dragon_dir.y), Vector3.UP, true)
	dragon_tick -= delta
	if dragon_tick > 0.0:
		return
	dragon_tick = 0.15
	for z in enemies:
		if z.dead:
			continue
		var d: Vector2 = z.pos - pos
		var dist: float = d.length()
		if dist > dragon_len + z.r:
			continue
		if absf(angle_difference(dragon_dir.angle(), d.angle())) > dragon_half + atan2(z.r, maxf(dist, 0.5)):
			continue
		_hit(z, dragon_dmg, d.normalized() * 1.2, false)


func _enemy_orb(color: Color, r: float) -> MeshInstance3D:
	var orb: MeshInstance3D = fx.fireball(r * 0.8, color.lightened(0.55), color.darkened(0.3), 1.2)
	var tip := Node3D.new()
	orb.add_child(tip)
	fx.trail.call_deferred(tip, Vector3.ZERO, 9, r * 0.75, color.lightened(0.3), color.darkened(0.45), 1.1, 1.0)
	return orb


func _orb_mesh(color: Color, r: float) -> MeshInstance3D:
	return fx.fireball(r, color.lightened(0.6), color, 2.4)


func _hit(z: Dictionary, dmg: float, knock: Vector2, can_crit := true) -> void:
	if z.dead or z.has("ash") or z.has("morph"):
		return
	if z.get("vuln", 0.0) > 0.0:
		dmg *= 1.3
	if z.has("guard"):
		# escudo en alto: casi todo rebota
		dmg *= 0.2
		if randf() < 0.3:
			fx.spark(Vector3(z.pos.x, 2.2, z.pos.y) + Vector3(pos.x - z.pos.x, 0, pos.y - z.pos.y).normalized() * z.r, 1.2, Color(0.85, 0.93, 1.0), 0.12, 4.0)
	var is_crit: bool = randf() < crit + 0.07 * skills.get("clover", 0)
	if is_crit:
		dmg *= 2.0
	z.hp -= dmg
	if is_crit and storm_cd <= 0.0 and sets.get("tormenta", 0) >= 6:
		storm_cd = 0.7
		_storm_chain.call_deferred(z.pos, dmg * 0.5, z.id)
	if ability.buff_t > 0.0:
		hp = minf(max_hp, hp + minf(dmg * 0.03, max_hp * 0.01))
	z.kb += knock * (0.12 if z.boss else 1.0)
	if z.flash <= 0.0:
		Models.set_overlay(z.c.meshes, Models.boss_flash_mat if z.boss else Models.flash_mat)
	z.flash = 0.06 if z.boss else 0.09
	if z.c.has("beast"):
		z.c.anim.flinch()
	# aplastamiento al recibir el golpe
	if not z.boss:
		var m: Node3D = z.c.model
		var base_s: float = float(Data.MODELS[z.m].get("scale", 1.0)) * float(z.get("big", 1.0))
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


## Tormenta (6 piezas): el critico salta a tres enemigos cercanos.
func _storm_chain(from: Vector2, dmg: float, first: int) -> void:
	var used := {first: true}
	var at := from
	for i in range(3):
		var z = _nearest(at, 5.5, used)
		if z == null:
			return
		used[z.id] = true
		fx.bolt(Vector3(at.x, 1.5, at.y), Vector3(z.pos.x, 1.2, z.pos.y))
		at = z.pos
		_hit(z, dmg, Vector2.ZERO, false)
	Sfx.play("bolt", -10.0)


func _kill(z: Dictionary) -> void:
	z.dead = true
	kills += 1
	if leech > 0.004 and hp > 0.0 and hp < max_hp and sets.get("vampiro", 0) >= 6:
		leech -= 0.004
		hp = minf(max_hp, hp + max_hp * 0.004)
		fx.burst(Vector3(pos.x, 1.2, pos.y), Color(1.0, 0.2, 0.35), 2, 1.2, 0.35, 0.5, 2.0, "fx_spark", true)
	var c: Dictionary = z.c
	Models.set_overlay(c.meshes, null)
	c.anim.play("Death_A" if z.kind not in ["skeleton", "brute", "spitter"] else "Skeletons_Death", 0.08, 1.3)
	c.model.position.y = 0.0
	c.root.visible = true
	if z.kind == "slime" and state == "play":
		for k in [-1.0, 1.0]:
			var baby := _spawn("slimelet", z.pos + Vector2(0.7 * k, 0.2))
			baby.wave = z.wave
	if z.kind == "magmito" and state == "play":
		hazards.burn(z.pos, 1.5, 2.6)
	fx.death(z.pos, Color(0.85, 0.85, 0.75) if z.kind in ["skeleton", "brute", "spitter"] else Color(0.6, 0.85, 0.5))
	if powers.necro != null:
		powers.necro.died(z.pos)
	var d := {"c": c, "m": z.m, "t": 0.0, "boss": z.boss}
	dying.append(d)
	falls.drop(d, z)
	rules.died(z)
	_drop(z)


func _update_dying(delta: float) -> void:
	var keep: Array = []
	for d in dying:
		d.t += delta
		var c: Dictionary = d.c
		falls.step(d, delta)
		if d.t > 1.1 and not d.boss:
			c.model.position.y = -(d.t - 1.1) * 1.6
		if d.t > (1.8 if not d.boss else 3.0):
			if d.boss:
				c.root.queue_free()
			else:
				falls.clear(d)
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
	var coin_ch := 0.05 + (0.04 if skills.has("greed") else 0.0)
	if r < coin_ch or z.kind == "brute":
		var v := int(round((randi_range(1, 3) + (3 if z.kind == "brute" else 0)) * gold_mult))
		_pickup("coin", z.pos + Vector2(0.5, 0.3), maxi(1, v))
	elif r < coin_ch + 0.008 and not rules.on.has("sequia"):
		_pickup("meat", z.pos, 0)
	elif r < coin_ch + 0.011:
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
	boss_kills += 1
	Sfx.buzz(180)
	boss_panel.visible = false
	phase.stop()
	falls.boss_end(z)


## El premio sale cuando el jefe termina de estallar.
func _boss_reward(z: Dictionary) -> void:
	if trial != "":
		_end(true)
		return
	_pickup("chest", z.pos, 0)
	for i in range(12):
		_pickup("coin", z.pos + Vector2.RIGHT.rotated(TAU * i / 12.0) * 2.0, 4)
	_banner("¡JEFE DERROTADO!", Color("#4ade6a"))
	if not sim_mode:
		Sfx.start_music(chapter.id)


# ================================================================== PROYECTILES

func _update_shots(delta: float) -> void:
	for s in shots:
		s.life -= delta
		s.pos += s.vel * delta
		var a: float = atan2(s.vel.x, s.vel.y)
		if s.k == "kunai":
			s.node.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI / 2.0)
		elif s.k == "bolt":
			s.node.rotation = Vector3(0, a, 0)
		elif s.k == "bullet":
			s.node.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI / 2.0)
		for z in enemies:
			if z.dead or s.hit.has(z.id):
				continue
			if z.pos.distance_to(s.pos) < z.r + 0.35:
				s.hit[z.id] = true
				_hit(z, s.dmg, s.vel.normalized() * float(s.get("kb", 3.0)), true)
				if s.k in ["bullet", "bolt"]:
					legend.proc(z)
				fx.impact(Vector3(s.pos.x, 1.3, s.pos.y), s.get("col", Color(1, 1, 0.85)))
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
		s.h = lerpf(s.h, 1.2, 1.0 - exp(-4.5 * delta))
		s.node.position = Vector3(s.pos.x, s.h, s.pos.y)
		if s.pos.distance_to(pos) < 0.8:
			_hurt(s.dmg)
			s.life = 0.0
			fx.burst(Vector3(s.pos.x, 1.2, s.pos.y), Color(0.6, 1.0, 0.4), 6, 2.0, 0.5, 0.4)
		if s.life <= 0.0:
			s.node.queue_free()
	eshots = eshots.filter(func(s): return s.life > 0.0)


func _update_pickups(delta: float) -> void:
	var mr := Data.PICKUP_RANGE * magnet
	if skills.get("magnet", 0) >= 3:
		magnet_t -= delta
		if magnet_t <= 0.0:
			magnet_t = 12.0
			fx.ring(pos, 9.0, Color(1.0, 0.45, 0.45), 0.6, 0.06, 0.15)
			for q in pickups:
				if q.k == "gem" or q.k == "coin":
					q.vac = true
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
					xp_frac += p.val * xp_mult
					xp += int(xp_frac)
					xp_frac -= int(xp_frac)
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
			t.node.rotation += Vector3(4.0, 6.0, 2.0) * delta
		elif t.k == "flask":
			var pr2: float = 1.0 - maxf(0.0, t.t) / t.dur
			var gp: Vector2 = t.from.lerp(t.pos, pr2)
			t.node.position = Vector3(gp.x, 1.2 + sin(pr2 * PI) * 4.5, gp.y)
		elif t.k == "arrow" and t.t < t.dur:
			t.node.visible = true
			var pr3: float = clampf(t.t / t.dur, 0.0, 1.0)
			t.node.position = Vector3(t.pos.x, 0.3 + 15.0 * pr3, t.pos.y)
		if t.t <= 0.0:
			match t.k:
				"sweep":
					_start_sweep(t.ang, t.rng, t.mult, t.rev)
				"flask":
					t.node.queue_free()
					fx.burst(Vector3(t.pos.x, 0.5, t.pos.y), Color(0.5, 0.9, 0.2, 0.9), 10, 3.0, 0.6, 0.6, 1.0)
					_make_pool(t.pos, t.lv)
				"arrow":
					t.node.queue_free()
					fx.spark(Vector3(t.pos.x, 0.4, t.pos.y), 0.9, Color(1.0, 0.9, 0.5), 0.12)
					fx.burst(Vector3(t.pos.x, 0.2, t.pos.y), Color(0.6, 0.5, 0.35, 0.7), 3, 1.5, 0.35, 0.4, 0.5)
					for z in enemies:
						if not z.dead and z.pos.distance_to(t.pos) < z.r + 0.9:
							_hit(z, t.dmg, (z.pos - t.pos).normalized() * 2.0, true)
				"meteor":
					t.node.queue_free()
					for z in enemies:
						if z.dead:
							continue
						var d: Vector2 = z.pos - t.pos
						if d.length() < t.r + z.r:
							_hit(z, t.dmg, d.normalized() * 9.0, true)
					fx.explosion(t.pos, t.r)
					if t.get("burn", false):
						_burn_pool(t.pos, 2.3, t.dmg * 0.12)
					Sfx.play("boom", -4.0)
					shake = maxf(shake, 0.8)
	timed = timed.filter(func(t): return t.t > 0.0)


func _open_chest(p: Vector2, least := 0) -> void:
	var it := Data.random_item(Data.boss_odds(maxi(0, boss_serial - 1), diff_i), least, hero_id)
	run_loot.append(it)
	run_gold += int(40 * gold_mult)
	hp = max_hp
	Sfx.play("chest")
	var name: String = Data.item_name(it) + " · " + Data.RARITY[it.r].name
	_banner("¡BOTÍN: %s!" % name.to_upper(), Data.RARITY[it.r].color)
	fx.glow(Vector3(p.x, 1.0, p.y), 8.0, Color(1, 0.85, 0.4, 1), 0.6)
	fx.burst(Vector3(p.x, 1.0, p.y), Color(1, 0.85, 0.3), 24, 6.0, 0.5, 0.8, -4.0, "fx_spark", true)


# ================================================================== NIVELES

func _xp_need(l: int) -> int:
	return int(4 + l * 2.4 + pow(l, 1.35))


func _check_level() -> void:
	if xp >= xp_next and state == "play":
		xp -= xp_next
		level += 1
		xp_next = _xp_need(level)
		Sfx.play("levelup")
		Sfx.buzz(25)
		fx.level_up(pos)
		_build_choices()
		_show_levelup()


func _build_choices() -> void:
	var pool_ids: Array = []
	var wcount := 0
	var pcount := 0
	for id in skills.keys():
		if Data.SKILLS[id].type == "weapon":
			wcount += 1
		else:
			pcount += 1
	for id in Data.SKILLS.keys():
		var s: Dictionary = Data.SKILLS[id]
		var lv: int = skills.get(id, 0)
		if s.type == "weapon" and not Data.SKILL_POOL[hero_id].has(id):
			continue
		if lv >= Data.skill_max(id):
			continue
		if lv == 0 and s.type == "weapon" and wcount >= Data.MAX_WEAPONS:
			continue
		if lv == 0 and s.type == "passive" and pcount >= Data.MAX_PASSIVES:
			continue
		var weight := 3 if lv > 0 else 2
		for w in range(weight):
			pool_ids.append(id)
	pool_ids.shuffle()
	choices = []
	# una evolucion lista sale siempre, la primera
	for id in skills.keys():
		if Data.can_evolve(id, skills) and choices.size() < 2:
			choices.append(id)
	for id in pool_ids:
		if not choices.has(id):
			choices.append(id)
		if choices.size() == 3:
			break
	if choices.is_empty():
		choices = ["_power", "_vital", "_gold"] if endless else ["_heal", "_gold"]


func _on_evolve(id: String) -> void:
	evolved_n += 1
	Sfx.buzz(90)
	var col: Color = Data.SKILLS[id].color
	_banner("¡%s!" % Data.EVOLVE[id].name.to_upper(), Color("#ffd35a"))
	fx.pillar(pos, 1.6, col, 12.0, 0.9)
	fx.ring(pos, 6.0, Color(1.0, 0.85, 0.4), 0.7, 0.1, 0.3)
	fx.runes_burst(pos, 4.0, col)
	shake = 1.0
	Sfx.play("legend")
	if id == "fire":
		for n in orbit_nodes:
			n.queue_free()
		orbit_nodes = []


func _pick(id: String) -> void:
	Sfx.play("upgrade")
	if id == "_heal":
		hp = max_hp
	elif id == "_gold":
		run_gold += 25
	elif id == "_power":
		dmg_mult *= 1.08
	elif id == "_vital":
		max_hp *= 1.08
		hp = minf(max_hp, hp + max_hp * 0.2)
	else:
		skills[id] = skills.get(id, 0) + 1
		timers[id] = 0.2
		if skills[id] == Data.EVOLVED:
			_on_evolve(id)
		match id:
			"heart":
				max_hp *= 1.2
				hp = minf(max_hp, hp + max_hp * 0.3)
			"boots": speed *= 1.1
			"magnet":
				if skills[id] < 3:
					magnet *= 1.4
				xp_mult += 0.08 if skills[id] < 3 else 0.0
			"fury": dmg_mult *= 1.12
			"shield": defense += 3.0
			"regen": regen += 0.01
			"greed": gold_mult += 0.25
	_close_overlay()
	state = "play"
	_refresh_skills()
	if skills.get(id, 0) == Data.MAX_SKILL and Data.EVOLVE.has(id) and not Data.can_evolve(id, skills) and not warm and not Save.tips.has("evolve"):
		_teach_evolve(id)
		return
	_check_level()


## La primera vez que un poder llega al maximo se explica como evoluciona.
func _teach_evolve(id: String) -> void:
	Save.tips["evolve"] = true
	Save.save_game()
	state = "lesson"
	_open_overlay()
	var g: Control = preload("res://scripts/guide.gd").new()
	g.only = "evolve"
	g.focus = id
	g.closed.connect(func():
		_close_overlay()
		state = "play"
		_check_level())
	overlay.add_child(g)


## Pista al perder, sin decir numeros: el atributo que mas le falta para ese guardian.
func _trial_advice() -> String:
	var info := Data.trial_info(trial, trial_rank)
	var worst := ""
	var gap := 0
	for k in info.req:
		var g: int = int(info.req[k]) - int(Save.hdata().pts[k])
		if g > gap:
			gap = g
			worst = k
	var tip := "Mejora tu equipo y vuelve a intentarlo."
	if worst != "":
		tip = "Tu %s es baja para este guardián: súbela y pegará menos." % Data.ATTRS[worst].name
	return "No perdiste oro.\n" + tip


func _end_trial(win: bool) -> void:
	state = "end"
	Engine.time_scale = 1.0
	joy_on = false
	if win:
		Save.complete_trial(trial)
	Save.goal.track("bosses", boss_kills)
	Save.save_game()
	if sim_mode:
		Save.last_run = {"win": win, "wave": 0, "gold": 0, "xp": 0}
		return
	moves.stop()
	hero.anim.play(("Cheering" if hero.anim.has_animation("Cheering") else "Idle_A") if win else "Death_A", 0.2)
	Sfx.play("levelup" if win else "gameover")
	var v := _open_overlay(Color(0.02, 0.1, 0.08, 0.7) if win else Color(0.2, 0.02, 0.05, 0.7))
	var h: Dictionary = Data.HEROES[trial]
	var t := UI.label("¡AHORA ERES %s!" % Data.title(trial, trial_rank).to_upper() if win else "EL GUARDIÁN TE VENCIÓ", 38, Color("#ffcf3a") if win else Color("#ff6a6a"), 10)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	UI.pop.call_deferred(t)
	var ab: Dictionary = Data.ABILITIES[trial]
	var info := Data.rank_info(trial, trial_rank)
	var news: String = "Poder nuevo: %s\n%s" % [info.power, info.desc]
	if trial_rank == 1:
		news = "Ataque: %s\nHabilidad: %s\n%s" % [info.power, ab.name, ab.desc]
	var l := UI.label(news if win else _trial_advice(), 20, Color.WHITE, 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(l)
	var b := UI.button("CONTINUAR", "orange", 32, Vector2(0, 80))
	b.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	v.add_child(b)


# ================================================================== AMBIENTE

func _build_atmosphere() -> void:
	# sombra de contacto del heroe
	var sh := fx.flat("fx_shadow", Vector3.ZERO, 1.9, Color(0, 0, 0, 0.55), false)
	sh.reparent(hero.root, false)
	sh.position = Vector3(0, 0.025, 0)
	# motas de luz flotando alrededor
	motes = fx.emitter(WorldScript.LOOK[chapter.id].mote, 22, 4.0, 0.14, 0.35)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(11, 2.0, 13)
	motes.local_coords = false
	fx.add_child(motes)
	# borde rojo al recibir dano o con poca vida
	hurt_vig = ColorRect.new()
	hurt_vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var code: Shader = _sh.get("hurt", Shader.new())
	_sh["hurt"] = code
	if code.code == "":
		code.code = "shader_type canvas_item;\nuniform float amount = 0.0;\nvoid fragment() {\n\tfloat v = smoothstep(0.25, 0.75, length((UV - 0.5) * vec2(1.0, 0.8)));\n\tCOLOR = vec4(0.75, 0.02, 0.02, v * amount);\n}\n"
	var m := ShaderMaterial.new()
	m.shader = code
	hurt_vig.material = m
	hud.add_child(hurt_vig)
	hud.move_child(hurt_vig, 1)


func _update_atmosphere(delta: float) -> void:
	motes.position = Vector3(pos.x, 1.8, pos.y)
	dust_t -= delta
	if moving and dust_t <= 0.0:
		dust_t = 0.16
		fx.burst(Vector3(pos.x - sin(facing) * 0.5, 0.15, pos.y - cos(facing) * 0.5), {"pradera": Color(0.72, 0.62, 0.45, 0.55), "cementerio": Color(0.5, 0.52, 0.62, 0.5), "desierto": Color(0.95, 0.78, 0.5, 0.7), "volcan": Color(0.45, 0.36, 0.38, 0.6), "cumbres": Color(0.95, 0.98, 1.0, 0.8), "ciudadela": Color(0.5, 0.45, 0.6, 0.5)}[chapter.id], 3, 0.9, 0.45, 0.5, -0.5)
	var amount := clampf(hurt_cd / 0.55, 0.0, 1.0) * 0.6 if hurt_cd <= 0.55 else 0.0
	if hp < max_hp * 0.3:
		amount = maxf(amount, 0.35 + 0.2 * sin(time * 6.0))
	(hurt_vig.material as ShaderMaterial).set_shader_parameter("amount", amount)


func _end(win: bool) -> void:
	if trial != "":
		_end_trial(win)
		return
	state = "end"
	Engine.time_scale = 1.0
	joy_on = false
	if not sim_mode:
		moves.stop()
		if not win:
			hero.anim.play("Death_A", 0.1)
		else:
			hero.anim.play("Cheering" if hero.anim.has_animation("Cheering") else "Idle_A", 0.2)
	var reached := wave if win else maxi(0, wave - (1 if wave_state == "active" and wave_alive > 0 else 0))
	# en Sin Fin cada oleada vale mas que la anterior
	var deep := reached * maxi(0, reached - 10) if endless else 0
	var gold := int((run_gold + kills / 5 + reached * 10 + deep + (250 if win else 0)) * diff.gold * chapter.gold)
	var hxp := int((kills * 0.5 + reached * 18 + (250 if win else 0)) * diff.xp)
	var opened := ""
	var prize := {}
	if win and rules.kind != "":
		prize = Save.goal.claim_run(rules.kind, rules.stamp(rules.kind), rules.KINDS[rules.kind].reward)
		Save.goals.runs[rules.kind] = rules.stamp(rules.kind)
	elif win:
		if Save.chapter + 1 < Data.CHAPTERS.size() and not Save.map_open(Save.chapter + 1):
			Save.new_map = Save.chapter + 1
		opened = Save.clear_map(Save.chapter, Save.difficulty)
	var lv := Save.add_hero_xp(hero_id, hxp)
	Save.gold += gold
	Save.games += 1
	Save.best_time = maxf(Save.best_time, time)
	Save.best_kills = maxi(Save.best_kills, kills)
	Save.best_wave = maxi(Save.best_wave, reached)
	var record := false
	if endless:
		record = reached > int(Save.endless[Save.chapter])
		Save.endless[Save.chapter] = maxi(int(Save.endless[Save.chapter]), reached)
	for q in [["games", 1], ["kills", kills], ["bosses", boss_kills], ["waves", reached], ["evolve", evolved_n], ["wins", int(win)]]:
		Save.goal.track(q[0], q[1])
	for it in run_loot:
		Save.add_item(it)
	Save.last_run = {"win": win, "wave": reached, "kills": kills, "time": time, "gold": gold, "xp": hxp, "lv_from": lv.from,
		"lv_to": lv.to, "points": lv.points, "level": level, "loot": run_loot.duplicate(), "opened": opened, "endless": endless, "record": record, "challenge": rules.kind, "prize": prize, "missions": missions_n, "last": goal_wave}
	Save.challenge = {}
	Save.save_game()
	if sim_mode:
		return
	Sfx.play("levelup" if win else "gameover")
	_show_results(win, gold)


# ================================================================== HUD

var lbl_wave: Label
var wave_bar: ProgressBar
var hp_label: Label
var _wave_shown := -1


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	if warm:
		layer.layer = -5
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vs: Shader = _sh.get("vig", Shader.new())
	_sh["vig"] = vs
	if vs.code == "":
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
	top.offset_left = 10
	top.offset_top = 10 + UI.safe_top(self)
	top.offset_right = -10
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top)
	# retrato 3D con marco segun la rareza del equipo y nivel
	var pf := Control.new()
	pf.custom_minimum_size = Vector2(84, 84)
	pf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := UI.ui_image("ui_slot_%d" % Save.body_rarity(), Vector2(84, 84))
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	pf.add_child(frame)
	var ptex := TextureRect.new()
	ptex.texture = _portrait()
	ptex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ptex.set_anchors_preset(Control.PRESET_FULL_RECT)
	ptex.offset_left = 7
	ptex.offset_right = -7
	ptex.offset_top = 7
	ptex.offset_bottom = -7
	ptex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pf.add_child(ptex)
	top.add_child(pf)
	var lv := UI.vbox(3)
	lv.custom_minimum_size = Vector2(176, 0)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(lv)
	var nh := UI.hbox(6)
	nh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var who := UI.label(Data.title(hero_id, Save.rank_of(hero_id)) if Data.RANKS.has(hero_id) else str(hdef.name), 16)
	nh.add_child(who)
	lbl_level = UI.label("Nv 1", 18, Color("#ffd84a"))
	nh.add_child(lbl_level)
	lv.add_child(nh)
	var hr := Control.new()
	hr.custom_minimum_size = Vector2(0, 26)
	hr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar = UI.bar("green", 26)
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hr.add_child(hp_bar)
	hp_label = UI.label("", 15, Color.WHITE, 4)
	hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hr.add_child(hp_label)
	lv.add_child(hr)
	xp_bar = UI.bar("blue", 16)
	lv.add_child(xp_bar)
	var mid := UI.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(mid)
	lbl_wave = UI.label("OLEADA 1", 26, Color("#ffcf3a"), 7)
	lbl_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(lbl_wave)
	wave_bar = UI.bar("red", 16)
	mid.add_child(wave_bar)
	var kr := UI.hbox(5)
	kr.alignment = BoxContainer.ALIGNMENT_CENTER
	kr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_time = UI.label("00:00", 18, Color.WHITE, 5)
	kr.add_child(lbl_time)
	kr.add_child(UI.icon("u_skull", 22))
	lbl_kills = UI.label("0", 18)
	kr.add_child(lbl_kills)
	kr.add_child(UI.icon("coin", 22))
	lbl_gold = UI.label("0", 18, Color("#ffd84a"))
	kr.add_child(lbl_gold)
	mid.add_child(kr)
	var pb := UI.tap_area()
	pb.custom_minimum_size = Vector2(62, 62)
	var pimg := UI.ui_image("ui_pause_btn", Vector2.ZERO)
	pimg.set_anchors_preset(Control.PRESET_FULL_RECT)
	pb.add_child(pimg)
	pb.button_down.connect(func(): pimg.modulate = Color(0.7, 0.7, 0.75))
	pb.button_up.connect(func(): pimg.modulate = Color.WHITE)
	pb.pressed.connect(func():
		Sfx.play("click")
		_show_pause())
	pb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(pb)

	boss_panel = UI.vbox(2)
	boss_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_panel.offset_top = 112 + UI.safe_top(self)
	boss_panel.offset_left = 50
	boss_panel.offset_right = -50
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_panel.visible = false
	hud.add_child(boss_panel)
	boss_name = UI.label("", 24, Color("#ff8a8a"), 7)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_panel.add_child(boss_name)
	boss_bar = UI.bar("red", 28)
	boss_panel.add_child(boss_bar)
	boss_pip = UI.bar("gold" if UI.BAR_COLORS.has("gold") else "purple", 12)
	boss_pip.max_value = 1.0
	boss_pip.value = 1.0
	boss_panel.add_child(boss_pip)

	skill_row = HFlowContainer.new()
	skill_row.add_theme_constant_override("h_separation", 6)
	skill_row.add_theme_constant_override("v_separation", 6)
	skill_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	skill_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skill_row.offset_left = 10
	skill_row.offset_top = -70
	skill_row.offset_bottom = -12
	skill_row.offset_right = -10
	skill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(skill_row)


## Retrato del heroe renderizado en vivo con su propio mundo 3D.
func _portrait() -> Texture2D:
	portrait_vp = SubViewport.new()
	portrait_vp.size = Vector2i(160, 160)
	portrait_vp.own_world_3d = true
	portrait_vp.transparent_bg = true
	portrait_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(portrait_vp)
	var c := Models.character({"model": hdef.model, "hide": hdef.get("hide", [])}, false)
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


func _skill_frame(lv: int) -> int:
	return [0, 0, 1, 2, 3, 3, 3][clampi(lv, 0, 6)]


func _skill_slot(id: String, lv: int, size: float, show_pips := true) -> Control:
	var s: Dictionary = Data.SKILLS[id]
	var root := Control.new()
	root.custom_minimum_size = Vector2(size, size)
	root.set_meta("skill", id)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fr := UI.ui_image("ui_slot_%d" % _skill_frame(lv), Vector2(size, size))
	fr.set_anchors_preset(Control.PRESET_FULL_RECT)
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(fr)
	var ic := UI.icon(Data.skill_icon(id, lv), 0)
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pad := size * 0.1
	ic.offset_left = pad
	ic.offset_right = -pad
	ic.offset_top = pad * 0.6
	ic.offset_bottom = -pad * (1.6 if show_pips else 0.8)
	root.add_child(ic)
	if lv >= Data.EVOLVED:
		UI.shine(root, "ui_slot_3", 0.8, 0.7)
		var st := UI.star_row(1, 1, size * 0.34)
		st.position = Vector2(size * 0.33, size * 0.7)
		root.add_child(st)
	elif show_pips:
		var top := Data.skill_max(id)
		var pp := Control.new()
		pp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pp.draw.connect(func():
			var gap := minf(size * 0.165, size * 0.82 / top)
			for i in range(top):
				var c := Vector2(size * 0.5 + (i - (top - 1) / 2.0) * gap, size * 0.9)
				pp.draw_circle(c, gap * 0.52, UI.OUTLINE)
				pp.draw_circle(c, gap * 0.34, Color("#ffd84a") if i < lv else Color("#544b80")))
		root.add_child(pp)
	return root


func _refresh_skills() -> void:
	for c in skill_row.get_children():
		skill_row.remove_child(c)
		c.queue_free()
	for id in skills.keys():
		skill_row.add_child(_skill_slot(id, skills[id], 56.0))


func _update_hud() -> void:
	lbl_time.text = UI.fmt_time(time)
	lbl_kills.text = str(kills)
	lbl_gold.text = str(run_gold)
	lbl_level.text = "Nv %d" % level
	xp_bar.max_value = xp_next
	xp_bar.value = xp
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	hp_label.text = "%d / %d" % [int(ceil(hp)), int(ceil(max_hp))]
	if trial != "":
		lbl_wave.text = "PRUEBA"
		wave_bar.value = 0.0
	elif wave > 0:
		lbl_wave.text = ("OLEADA %d" % wave if endless else "OLEADA %d/%d" % [wave, goal_wave]) if wave_state == "active" else "¡SUPERADA!"
		var rem := float(wave_alive + wave_left) / maxf(1.0, float(wave_total))
		wave_bar.max_value = 1.0
		wave_bar.value = clampf(rem, 0.0, 1.0) if wave_state == "active" else 0.0
	if boss != null:
		# dos barras: al vaciar la primera llega la segunda fase con otra llena
		boss_bar.max_value = boss.maxhp * 0.5
		boss_bar.value = clampf(boss.hp - (0.0 if boss.has("enraged") else boss.maxhp * 0.5), 0.0, boss.maxhp * 0.5)
		boss_pip.visible = not boss.has("enraged")


func _banner(text: String, color: Color) -> void:
	# uno a la vez: dos avisos encima del otro no se podian leer
	if is_instance_valid(banner_node):
		banner_node.queue_free()
	var holder := Control.new()
	banner_node = holder
	holder.set_anchors_preset(Control.PRESET_CENTER_TOP)
	holder.anchor_left = 0.0
	holder.anchor_right = 1.0
	holder.offset_top = 230
	holder.offset_bottom = 330
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(holder)
	var g := TextureRect.new()
	g.texture = load("res://assets/sprites/fx_glow.png")
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.offset_left = -20
	g.offset_right = 20
	g.offset_top = -30
	g.offset_bottom = 30
	g.modulate = Color(color, 0.45)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(g)
	var l := UI.label(text, 44, color, 11)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 20
	l.offset_right = -20
	holder.add_child(l)
	holder.pivot_offset = Vector2(270, 50)
	holder.scale = Vector2(0.3, 0.3)
	holder.modulate.a = 0.0
	var tw := holder.create_tween()
	tw.tween_property(holder, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.3)
	tw.tween_property(holder, "modulate:a", 0.0, 0.4)
	tw.tween_callback(holder.queue_free)


func _open_overlay(dim_color := Color(0.05, 0.02, 0.12, 0.72)) -> VBoxContainer:
	_close_overlay()
	if is_instance_valid(banner_node):
		banner_node.queue_free()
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
	var v := UI.vbox(12)
	v.custom_minimum_size = Vector2(490, 0)
	cc.add_child(v)
	return v


func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null


func _show_levelup() -> void:
	state = "levelup"
	var v := _open_overlay()
	var t := UI.label("¡SUBISTE DE NIVEL!", 46, Color("#ffcf3a"), 11)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	UI.pop.call_deferred(t)
	var st := UI.label("Nivel %d · elige una mejora" % level, 22, Color.WHITE, 6)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	var i := 0
	for id in choices:
		var card := _skill_card(id)
		v.add_child(card)
		UI.pop.call_deferred(card, 0.08 + i * 0.08)
		i += 1


## Carta de mejora. Alturas fijas para que nada se salga del cuadro:
## icono a la izquierda; nombre y nivel, tipo, descripcion y barra de niveles a la derecha.
func _skill_card(id: String) -> Button:
	var b := UI.tap_area()
	b.custom_minimum_size = Vector2(490, 156)
	var evo := not id.begins_with("_") and Data.can_evolve(id, skills)
	var name := ""
	var desc := ""
	var lv := 0
	var kind := "PREMIO"
	var kcol := Color("#e9c46a")
	var icon_name := ""
	var frame := 3
	if id.begins_with("_"):
		var pz: Array = {"_heal": ["Curación total", "Recuperas toda la vida", "meat"], "_gold": ["Bolsa de oro", "+25 de oro", "coin"],
			"_power": ["Fuerza sin límite", "+8% de daño de todo", "s_fury"], "_vital": ["Corazón de titán", "+8% de vida máxima y curación", "s_heart"]}[id]
		name = pz[0]
		desc = pz[1]
		icon_name = pz[2]
	else:
		var s: Dictionary = Data.SKILLS[id]
		lv = skills.get(id, 0)
		name = s.name
		if id == "slash":
			name = "Ataque de " + hdef.name
		var ds := _skill_descs(id)
		desc = ds[mini(lv, ds.size() - 1)]
		if evo:
			name = Data.EVOLVE[id].name
			desc = Data.EVOLVE[id].desc
		kind = "ATAQUE" if s.type == "weapon" else "PASIVA"
		kcol = Color("#ffa066") if s.type == "weapon" else Color("#7ac8ff")
		icon_name = Data.skill_icon(id, skills.get(id, 0) + 1)
		frame = _skill_frame(lv + 1)
	if evo:
		kind = "¡EVOLUCIÓN!"
		kcol = Color("#ffd35a")
	var pn := UI.panel("dark")
	pn.set_anchors_preset(Control.PRESET_FULL_RECT)
	pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pn)
	if evo:
		# carta dorada, para que no pase desapercibida
		var gp := Panel.new()
		var gs := StyleBoxFlat.new()
		gs.bg_color = Color(0.55, 0.32, 0.04, 0.55)
		gs.set_corner_radius_all(18)
		gs.set_border_width_all(4)
		gs.border_color = Color("#ffd35a")
		gs.shadow_color = Color(1.0, 0.7, 0.2, 0.45)
		gs.shadow_size = 14
		gp.add_theme_stylebox_override("panel", gs)
		gp.set_anchors_preset(Control.PRESET_FULL_RECT)
		gp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(gp)
		UI.shine(gp, "ui_slot_3", 0.35, 0.4)
	# icono centrado en su marco
	var box := Control.new()
	box.position = Vector2(20, 28)
	box.size = Vector2(100, 100)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fr := UI.ui_image("ui_slot_%d" % frame, Vector2.ZERO)
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	fr.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(fr)
	var ic := UI.icon(icon_name, 0)
	ic.position = Vector2(9, 9)
	ic.size = Vector2(82, 82)
	box.add_child(ic)
	b.add_child(box)
	var x := 136.0
	var w := 490.0 - x - 20.0
	var nl := UI.label(name, 23, Color.WHITE, 6)
	nl.position = Vector2(x, 15)
	nl.size = Vector2(w - 80, 30)
	nl.clip_text = true
	b.add_child(nl)
	# etiqueta de nivel a la derecha
	var tag := "" if kind == "PREMIO" or evo else ("NUEVO" if lv == 0 else "Nv %d" % (lv + 1))
	if tag != "":
		var tl := UI.label(tag, 16, Color("#ffe27a") if lv == 0 else Color("#8dff8d"), 5)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tl.position = Vector2(x + w - 80, 19)
		tl.size = Vector2(80, 22)
		b.add_child(tl)
	var kl := UI.label(kind, 13, kcol, 3)
	kl.position = Vector2(x, 46)
	kl.size = Vector2(w, 18)
	b.add_child(kl)
	var dl := UI.label(desc, 16, Color("#d8daf0"), 4)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.label_settings.line_spacing = 0
	dl.position = Vector2(x, 66)
	dl.size = Vector2(w, 52)
	b.add_child(dl)
	if kind != "PREMIO":
		# cinco tramos: los que tienes, el que ganas ahora y los que faltan
		var top := Data.skill_max(id)
		var sw := (w - (top - 1) * 5.0) / top
		for k in range(top):
			var seg := Panel.new()
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(4)
			sb.bg_color = Color("#ffd35a") if evo else Color("#e9c46a") if k < lv else (Color("#8dff8d") if k == lv else Color("#0c0d1c"))
			seg.add_theme_stylebox_override("panel", sb)
			seg.position = Vector2(x + k * (sw + 5.0), 128)
			seg.size = Vector2(sw, 9)
			seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(seg)
	b.pressed.connect(func():
		Sfx.play("click")
		_pick(id))
	return b


func _show_pause() -> void:
	if state != "play":
		return
	state = "pause"
	var v := _open_overlay()
	var pn := UI.panel("dark")
	v.add_child(pn)
	var c := UI.vbox(10)
	pn.add_child(c)
	var t := UI.label("PAUSA", 52, Color.WHITE, 10)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	var wl := UI.label("Sin Fin · Oleada %d · Nivel %d" % [wave, level] if endless else "Oleada %d de %d · Nivel %d" % [wave, goal_wave, level], 20, Color("#ffd84a"), 5)
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(wl)
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for id in skills.keys():
		g.add_child(_skill_slot(id, skills[id], 66.0))
	pause_grid = g
	var cc := CenterContainer.new()
	cc.add_child(g)
	c.add_child(cc)
	if not skills.is_empty():
		var tip := UI.label("Toca un poder para ver qué hace", 15, Color("#a79fd0"), 3)
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(tip)
	var cb := UI.button("CONTINUAR", "green", 32, Vector2(0, 80))
	cb.pressed.connect(func():
		_close_overlay()
		state = "play")
	c.add_child(cb)
	var q := UI.button("RENDIRSE", "red", 24, Vector2(0, 62))
	q.pressed.connect(func():
		_close_overlay()
		_end(false))
	c.add_child(q)


func _show_results(win: bool, gold: int) -> void:
	var r: Dictionary = Save.last_run
	var v := _open_overlay(Color(0.25, 0.02, 0.05, 0.62) if not win else Color(0.02, 0.15, 0.05, 0.62))
	var t := UI.label(("¡RETO SUPERADO!" if r.get("challenge", "") != "" else "¡VICTORIA!") if win else ("¡NUEVO RÉCORD!" if r.get("record", false) else ("OLEADA %d" % r.wave if r.get("endless", false) else "¡TE ATRAPARON!")), 54, Color("#ffcf3a") if win or r.get("record", false) else Color("#ff6a6a"), 12)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	UI.pop.call_deferred(t)
	var p := UI.panel("dark")
	v.add_child(p)
	var pv := UI.vbox(8)
	p.add_child(pv)
	for row in [["u_trophy", "Oleada alcanzada", str(r.wave) if r.get("endless", false) else "%d / %d" % [r.wave, goal_wave]], ["s_clock", "Tiempo", UI.fmt_time(time)], ["u_skull", "Enemigos", str(kills)], ["coin", "Oro ganado", "+%s" % UI.fmt_num(gold)]]:
		var h := UI.hbox(10)
		h.add_child(UI.icon(row[0], 34))
		var l := UI.label(row[1], 22, Color("#e8dcff"), 5)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UI.label(row[2], 26, Color.WHITE, 6))
		pv.add_child(h)
	# experiencia del heroe
	var e := Save.hdata(hero_id)
	var need := Data.hero_xp_need(e.lvl)
	var xr := Control.new()
	xr.custom_minimum_size = Vector2(0, 30)
	var xb := UI.bar("blue", 30)
	xb.set_anchors_preset(Control.PRESET_FULL_RECT)
	xb.max_value = need
	xb.value = e.xp
	xr.add_child(xb)
	var xl := UI.label("%s Nv %d   +%d XP" % [hdef.name, e.lvl, r.xp], 16, Color.WHITE, 5)
	xl.set_anchors_preset(Control.PRESET_FULL_RECT)
	xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	xr.add_child(xl)
	pv.add_child(xr)
	if r.points > 0:
		var ul := UI.label("¡Subiste a nivel %d! +%d punto%s" % [r.lv_to, r.points, "" if r.points == 1 else "s"], 20, Color("#ffe27a"), 6)
		ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pv.add_child(ul)
	if r.get("opened", "") != "":
		var ol := UI.label(r.opened, 20, Color("#8dff8d"), 6)
		ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pv.add_child(ol)
	if r.get("missions", 0) > 0:
		var ml := UI.label("Misiones cumplidas: %d" % r.missions, 19, Color("#8dff8d"), 5)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pv.add_child(ml)
	if not r.get("prize", {}).is_empty():
		var pr: HBoxContainer = preload("res://scripts/page_kit.gd").reward_row(rules.KINDS[r.challenge].reward, 44.0)
		pv.add_child(pr)
	if run_loot.size() > 0:
		pv.add_child(UI.label("Botín:", 20, Color("#e8dcff"), 5))
		var lh := UI.hbox(8)
		for it in run_loot:
			lh.add_child(UI.item_slot(it, 78.0, false))
		pv.add_child(lh)
	var b := UI.button("CONTINUAR", "orange", 34, Vector2(0, 84))
	b.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	v.add_child(b)
