extends "res://scripts/game.gd"
## Prueba de jefes: fuerza cada ataque de cada jefe contra un heroe inmortal.

func _ready() -> void:
	sim_mode = true
	Save.hero = "knight"
	Save.ranks = {"knight": 1}
	Save.ensure_weapon()
	super._ready()
	_run.call_deferred()


var hits := 0


func _hurt(dmg: float) -> void:
	if hurt_cd <= 0.0 and state == "play":
		hits += 1
	super._hurt(dmg)


func _run() -> void:
	var shots := OS.get_environment("OUT")
	wave_state = "break"
	# sin subidas de nivel: taparian las capturas y la regeneracion falsearia el daño
	xp_next = 1 << 30
	break_t = 1.0e9
	var only := OS.get_environment("ONLY")
	for i in Data.BOSSES.size():
		if only != "" and int(only) != i:
			continue
		var b: Dictionary = Data.BOSSES[i]
		_spawn_boss(0, i)
		boss.hp = 1.0e9
		boss.maxhp = 1.0e9
		boss.atk = 1.0e9
		skills = {}
		var all: Array = b.moves + b.rage
		for m in all:
			for z in enemies:
				if not z.boss:
					z.dead = true
					z.c.root.queue_free()
			max_hp = 1.0e9
			hp = max_hp
			boss.pos = pos + Vector2(0, -5.5)
			boss.busy = bosses._start(boss, m)
			var before := hits
			var t := 0.0
			var n := 0
			while t < 3.4:
				state = "play"
				await get_tree().process_frame
				t += get_process_delta_time()
				if shots != "" and n == 0 and t > float(OS.get_environment("AT") if OS.has_environment("AT") else "1.0"):
					n = 1
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [shots, b.id, m])
			print("%s %s daño=%s minions=%d" % [b.id, m, "si" if hits > before else "no", enemies.size() - 1])
		_kill(boss)
		enemies = enemies.filter(func(z): return not z.dead)
		boss = null
		for k in 90:
			state = "play"
			await get_tree().process_frame
	# enemigos nuevos en accion
	for kind in ["bat", "slime", "spider", "rat", "frog", "snake", "ghost", "slimelet"]:
		for k in 3:
			_spawn(kind, pos + Vector2.RIGHT.rotated(TAU * randf()) * 6.0)
	hp = max_hp
	var t2 := 0.0
	var snap := false
	while t2 < 3.0:
		state = "play"
		await get_tree().process_frame
		t2 += get_process_delta_time()
		if shots != "" and not snap and t2 > 0.9:
			snap = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots + "/enemigos.png")
	for z in enemies:
		if not z.dead:
			_kill(z)
	print("BOSSES FIN")
	get_tree().quit()
