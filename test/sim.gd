extends "res://scripts/game.gd"
## Simulador de balance: un jugador virtual esquiva y elige mejoras al azar.
## Variables: SIM_HERO, SIM_GEAR (0 basico, 1 medio, 2 alto, 3 maximo), SIM_LVL (nivel del personaje), SIM_SEED

var steps := 0
var evolved := 0
var max_steps := 36000
var last_wave := 0
var boss_t0 := 0.0
var verbose := OS.get_environment("SIM_VERBOSE") != ""
var wave_stats := {}


func _ready() -> void:
	sim_mode = true
	if OS.get_environment("SIM_MAX_STEPS") != "":
		max_steps = int(OS.get_environment("SIM_MAX_STEPS"))
	var h := OS.get_environment("SIM_HERO")
	if h != "" and Data.HEROES.has(h):
		Save.hero = h
		if h != "novato":
			Save.ranks = {h: maxi(1, int(OS.get_environment("SIM_RANK")))}
	if OS.get_environment("SIM_DIFF") != "":
		Save.difficulty = int(OS.get_environment("SIM_DIFF"))
	Save.tips = {"intro": true, "evolve": true}
	Save.chapter = int(OS.get_environment("SIM_MAP"))
	Save.endless_run = OS.get_environment("SIM_ENDLESS") != ""
	var sp := OS.get_environment("SIM_PET")
	if sp != "":
		Save.pets = {sp: {"lvl": 5, "dup": 0}}
		Save.pet = sp
	var g := int(OS.get_environment("SIM_GEAR"))
	if g > 0:
		var cfg: Dictionary = [{}, {"r": 1, "lvl": 8}, {"r": 2, "lvl": 18}, {"r": 3, "lvl": 32}, {"r": 0, "lvl": 10}][g]
		Save.items = []
		# SIM_R y SIM_IL: rareza y nivel de las piezas a medida
		if OS.get_environment("SIM_R") != "":
			cfg = {"r": int(OS.get_environment("SIM_R")), "lvl": int(OS.get_environment("SIM_IL"))}
		for t in [Data.weapons_for(Save.hero)[0], "casco", "armadura", "guantes", "botas", "anillo"]:
			Save.items.append({"type": t, "r": cfg.r, "lvl": cfg.lvl})
		Save.equipped = {"arma": 0, "casco": 1, "armadura": 2, "guantes": 3, "botas": 4, "anillo": 5}
	var lv := int(OS.get_environment("SIM_LVL"))
	if lv > 1:
		var e := Save.hdata()
		e.lvl = lv
		e.free = 0
		for k in Data.POINT_ORDER:
			e.pts[k] = 0
		var left := lv - 1
		var i := 0
		while left > 0:
			var k := Data.advise(Save.hero, e.pts)
			if k != "":
				e.pts[k] += 1
				left -= 1
			i += 1
			if i > 500:
				break
	var tc := OS.get_environment("SIM_TRIAL")
	if tc != "":
		# jugador que apenas cumple los requisitos de la prueba
		Save.hero = "novato"
		Save.ranks = {}
		Save.trial = tc
		var pe := Save.hdata()
		var target := maxi(1, int(OS.get_environment("SIM_RANK")))
		if target > 1:
			Save.hero = tc
			Save.ranks = {tc: target - 1}
		var info := Data.trial_info(tc, target)
		pe.lvl = 8
		for k in Data.POINT_ORDER:
			pe.pts[k] = 0 if OS.has_environment("SIM_SHORT") else info.req.get(k, 0)
	# SIM_MODS: reto a medida, p. ej. "vidrio,jefes" (SIM_LAST = oleada final)
	var md := OS.get_environment("SIM_MODS")
	if md != "":
		Save.challenge = {"kind": "dia", "mods": Array(md.split(",")), "map": Save.chapter, "wave": int(OS.get_environment("SIM_LAST"))}
	Save.ensure_weapon()
	super._ready()


func _bot_move() -> void:
	var near_cnt := 0
	var centroid := Vector2.ZERO
	var nearest = null
	var nd := 1e9
	for z in enemies:
		if z.dead:
			continue
		var d: float = z.pos.distance_to(pos)
		if d < 4.0 + float(z.r):
			near_cnt += 1
			centroid += z.pos
		if z.boss and d < 9.0 and trial == "":
			near_cnt += 3
			centroid += z.pos * 3.0
		if d < nd:
			nd = d
			nearest = z
	var attract := Vector2.ZERO
	var bd := 120.0
	for p in pickups:
		var d2: float = p.pos.distance_squared_to(pos)
		if d2 < bd:
			bd = d2
			attract = (p.pos - pos).normalized()
	var dir := Vector2.ZERO
	var want: float = float(style.range) * 0.85 if style.type == "melee" else 7.0
	var hp_frac := hp / max_hp
	if near_cnt >= (5 if hp_frac > 0.5 else 3):
		centroid /= float(near_cnt)
		dir = (pos - centroid).normalized() + attract * 0.25
	elif nearest != null:
		var to: Vector2 = (nearest.pos - pos)
		var dist := to.length()
		if dist > want + 1.0:
			dir = to.normalized() * 0.8 + attract * 0.4
		elif dist < want * 0.6:
			dir = -to.normalized()
		else:
			dir = to.normalized().orthogonal() * (1.0 if sin(time * 0.4) > 0.0 else -1.0) * 0.6 + attract * 0.3
	else:
		dir = attract
	joy_vec = dir.limit_length(1.0)


func _process(_d: float) -> void:
	for i in range(8):
		_bot_move()
		super._process(0.05)
		steps += 1
		if state == "levelup":
			# como un jugador que busca evoluciones: la toma si sale y prefiere las recetas a medias
			var want: String = choices[randi() % choices.size()]
			for c in choices:
				if Data.can_evolve(c, skills):
					want = c
					evolved += 1
					break
				if randf() < 0.6 and (Data.EVOLVE.has(c) and skills.has(c)):
					want = c
			_pick(want)
		if wave != last_wave:
			if verbose and last_wave > 0:
				print("  wave %2d done t=%4.0f lv=%2d hp=%3d%% alive=%2d kills=%3d gold=%3d skills=%s" % [last_wave, time, level, int(hp / max_hp * 100.0), enemies.size(), kills, run_gold, _skills_str()])
			last_wave = wave
		if state == "end":
			_finish()
			return
	if steps >= max_steps:
		print("TIMEOUT wave=%d t=%.0f" % [wave, time])
		_finish()


## SIM_DODGE=0.6 imita a un jugador que esquiva el 60 % de los golpes (el bot no ve los avisos).
func _hurt(dmg: float) -> void:
	if hurt_cd <= 0.0 and state == "play" and randf() < float(OS.get_environment("SIM_DODGE")):
		hurt_cd = 0.55
		return
	super._hurt(dmg)


func _skills_str() -> String:
	var out := ""
	for id in skills.keys():
		out += "%s%d " % [id, skills[id]]
	return out


func _spawn_boss(bi: int, forced := -1) -> void:
	boss_t0 = time
	super._spawn_boss(bi, forced)


func _boss_dead(z: Dictionary) -> void:
	if verbose:
		print("  BOSS %s muerto en %.0fs (hp %.0f) hero hp=%d%%" % [z.name, time - boss_t0, z.maxhp, int(hp / max_hp * 100.0)])
	super._boss_dead(z)


func _finish() -> void:
	if trial != "":
		print("TRIAL %s win=%s time=%.0f hp=%d%% boss=%d%%" % [trial, str(Save.last_run.get("win", false)), time, int(hp / max_hp * 100.0),
			int(boss.hp / boss.maxhp * 100.0) if boss != null else 0])
		get_tree().quit()
		return
	print("RESULT evo=%d map=%d hero=%s gear=%s lvl=%s win=%s wave=%d time=%.0f kills=%d level=%d gold=%d runxp=%d skills=%s" % [
		evolved, Save.chapter, hero_id, OS.get_environment("SIM_GEAR"), OS.get_environment("SIM_LVL"), str(Save.last_run.get("win", false)), Save.last_run.get("wave", wave),
		time, kills, level, Save.last_run.get("gold", 0), Save.last_run.get("xp", 0), _skills_str()])
	get_tree().quit()
