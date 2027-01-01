extends "res://scripts/game.gd"
## La entrada del jefe detiene la accion, termina sola o con un toque y devuelve el control.
var bad := 0
func ck(n: String, c: bool) -> void:
	if not c:
		bad += 1
		print("MAL ", n)
func _ready() -> void:
	Save.tips = {"intro": true, "evolve": true}
	Save.pets = {"licantropo": {"lvl": 3, "dup": 0}}
	Save.pet = "licantropo"
	super._ready()
	await get_tree().create_timer(0.5).timeout
	break_t = 999.0
	wave = 4
	_spawn_boss(0)
	ck("empieza", state == "intro")
	var t0 := time
	var hp0 := hp
	await get_tree().create_timer(1.2).timeout
	ck("todo quieto", time == t0 and hp == hp0 and state == "intro")
	await get_tree().create_timer(2.0).timeout
	ck("termina sola", state == "play" and boss != null and not boss.dead)
	await get_tree().create_timer(0.3).timeout
	ck("sigue la partida", time > t0)
	var b0 = boss
	_kill(b0)
	_boss_dead(b0)
	ck("cuenta jefes", boss_kills == 1)
	_spawn_boss(1)
	await get_tree().create_timer(0.5).timeout
	intro.t = maxf(intro.t, 2.35)
	await get_tree().create_timer(0.4).timeout
	ck("se salta", state == "play")
	# fenix: revive una sola vez
	sets = {"fenix": 6}
	hurt_cd = 0.0
	_hurt(1e9)
	ck("renace", state == "play" and revived and hp > 0.0)
	hurt_cd = 0.0
	_hurt(1e9)
	ck("solo una vez", state == "end")
	ck("anota misiones", int(Save.goals.stats.get("games", 0)) == 1 and int(Save.goals.stats.get("bosses", 0)) == 1)
	print("INTRO bad=", bad)
	get_tree().quit()
