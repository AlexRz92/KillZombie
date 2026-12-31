extends Node
## Espacios de personaje: migracion de la partida anterior, separacion de datos y rama definitiva.
const Data = preload("res://scripts/data.gd")
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FALLO: ", what)


func _write(d: Dictionary) -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _ready() -> void:
	# partida de la version anterior con tres ramas ganadas
	var items := [{"type": "arco", "r": 2, "lvl": 15}, {"type": "casco", "r": 3, "lvl": 4}, {"type": "botas", "r": 0, "lvl": 1}]
	_write({"gold": 7777, "items": items, "equipped": {"arma": 0, "casco": 1, "botas": 2}, "hero": "ranger", "best_wave": 20,
		"ranks": {"ranger": 4, "mage": 2, "knight": 1}, "progress": {"lvl": 31, "xp": 5, "free": 2, "pts": {"hp": 3, "atk": 7}},
		"pity": {"gold": 3}, "difficulty": 2, "diff_unlocked": 2, "music_on": false, "sfx_on": true})
	Save.load_game()
	ok(Save.slot == 0 and Save.hero == "ranger" and Save.rank_of("ranger") == 4, "rama activa en el espacio 1")
	ok(Save.gold == 7777 and Save.items.size() == 3 and Save.items[1].r == 3 and Save.hdata().lvl == 31, "oro, equipo y nivel intactos")
	ok(Save.ranks.size() == 1 and Save.difficulty == 2 and not Save.music_on, "una sola rama, dificultad y ajustes")
	ok(Save.slots_used() == 3, "las otras dos ramas tienen su espacio")
	var got := {}
	for i in [1, 2]:
		var inf := Save.slot_info(i)
		got[inf.hero] = inf.rank
		ok(inf.lvl == 31, "mismo nivel en la rama extra")
	ok(got == {"knight": 1, "mage": 2}, "rangos de las ramas extra: %s" % str(got))
	# releer del disco
	Save.load_game()
	ok(Save.gold == 7777 and Save.slots_used() == 3 and Save.hdata().pts.atk == 7, "se relee igual")
	# personaje nuevo desde cero
	Save.use_slot(4)
	ok(Save.hero == Data.NOVICE and Save.gold == 250 and Save.hdata().lvl == 1 and Save.diff_unlocked == 0, "personaje nuevo desde 0")
	ok(Save.trial_rank("mage") == 1 and Save.trial_rank("rogue") == 1, "novato puede elegir cualquiera")
	Save.gold = 5000
	Save.complete_trial("rogue")
	ok(Save.hero == "rogue" and Save.trial_rank("mage") == 0 and Save.trial_rank("rogue") == 2, "la rama es definitiva")
	Save.complete_trial("mage")
	ok(Save.hero == "rogue", "no se puede cambiar de rama")
	ok(Save.gold == 5000 - Data.ASCEND_COST, "cobra el ascenso una vez")
	Save.use_slot(0)
	ok(Save.gold == 7777 and Save.hero == "ranger" and Save.items.size() == 3, "el espacio 1 no se mezcla")
	Save.delete_slot(4)
	Save.delete_slot(0)
	ok(Save.slot_info(4).is_empty() and not Save.slot_info(0).is_empty(), "borrar solo afecta a otros espacios")
	Save.load_game()
	ok(Save.slots_used() == 3 and Save.hero == "ranger", "todo guardado en disco")
	# archivo corrupto
	_write({"v": 2, "slot": 9, "slots": [null, 5, {"hero": "nadie", "items": "x"}]})
	Save.load_game()
	Save.save_game()
	ok(Save.hero == Data.NOVICE and Save.weapon_item() != null, "archivo raro no rompe el juego")
	print("SAVE bad=", bad)
	get_tree().quit()
