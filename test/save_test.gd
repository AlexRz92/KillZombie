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
	ok(Save.hdata().free == 9 and Save.hdata().pts.hp == 3 and Save.hdata().pts.str == 0, "devuelve los puntos de ataque viejos")
	ok(Save.ranks.size() == 1 and Save.difficulty == 2 and not Save.music_on, "una sola rama, dificultad y ajustes")
	ok(Save.slots_used() == 3, "las otras dos ramas tienen su espacio")
	var got := {}
	for i in [1, 2]:
		var inf := Save.slot_info(i)
		got[inf.hero] = inf.rank
		ok(inf.lvl == 31, "mismo nivel en la rama extra")
	ok(got == {"knight": 1, "mage": 2}, "rangos de las ramas extra: %s" % str(got))
	ok(Save.cleared == [2, 0, 0, 0, 0, 0] and Save.chapter == 0 and Save.map_open(1) and not Save.map_open(2), "lo ganado abre el segundo mapa")
	ok(Save.clear_map(0, 0) == "", "repetir una victoria no desbloquea nada")
	ok(Save.clear_map(1, 0).contains("Dunas") and Save.map_open(2) and Save.top_diff(1) == 1 and Save.top_diff(2) == 0, "ganar el cementerio abre el desierto")
	Save.chapter = 2
	Save.difficulty = 0
	Save.save_game()
	# releer del disco
	Save.load_game()
	ok(Save.gold == 7777 and Save.slots_used() == 3 and Save.hdata().free == 9 and Save.chapter == 2 and Save.cleared == [2, 1, 0, 0, 0, 0], "se relee igual")
	# personaje nuevo desde cero
	Save.use_slot(4)
	ok(Save.hero == Data.NOVICE and Save.gold == 250 and Save.hdata().lvl == 1 and Save.top_diff(0) == 0 and not Save.map_open(1), "personaje nuevo desde 0")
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
	# fusion
	Save.gold = 10000
	Save.items = []
	for l in [1, 1, 7, 1]:
		Save.items.append({"type": "casco", "r": 0, "lvl": l})
	Save.items.append({"type": "arco", "r": 0, "lvl": 1})
	Save.equipped = {"arma": 4, "casco": 0, "armadura": -1, "guantes": -1, "botas": -1, "anillo": -1}
	ok(Save.twins(1).size() == 2 and Save.can_fuse(1), "cuenta repetidas sin las puestas")
	var plan := Save.fuse_all_plan()
	ok(plan.made.size() == 1 and plan.items[0].lvl == 7 and plan.leveled == 1 and Save.items.size() == 5 and Save.items[2].r == 0, "el plan no cambia nada")
	var made := Save.fuse_all()
	ok(made.size() == 1 and made[0].r == 1 and made[0].lvl == 7 and Save.gold == 9700, "fusiona 3 y conserva el nivel")
	ok(Save.items.size() == 3 and Save.equipped_item("casco").r == 0 and Save.equipped_item("arma").type == "arco", "lo puesto no se toca")
	for i in range(2):
		Save.items.append({"type": "casco", "r": 0, "lvl": 1})
	var up := Save.fuse(Save.equipped.casco)
	ok(up.r == 1 and is_same(Save.equipped_item("casco"), up) and Save.items.size() == 3, "la puesta sube y sigue puesta")
	ok(Save.fuse(Save.equipped.casco).is_empty(), "sin repetidas no fusiona")
	# en cadena: 9 comunes = 1 epica, si alcanza el oro
	Save.items = [{"type": "arco", "r": 0, "lvl": 1}]
	Save.equipped = {"arma": 0, "casco": -1, "armadura": -1, "guantes": -1, "botas": -1, "anillo": -1}
	for i in range(11):
		Save.items.append({"type": "botas", "r": 0, "lvl": 1})
	Save.gold = 2100
	plan = Save.fuse_all_plan()
	ok(plan.cost == 2100 and plan.used == 9 and plan.items.size() == 1 and plan.items[0].r == 2, "cadena")
	Save.fuse_all()
	ok(Save.gold == 0 and Save.items.size() == 4, "cadena aplicada")
	Save.items = [{"type": "arco", "r": 3, "lvl": 5}, {"type": "arco", "r": 3, "lvl": 9}, {"type": "arco", "r": 3, "lvl": 1, "s": 5}]
	Save.gold = 9000
	var base: float = Data.item_stats({"type": "arco", "r": 3, "lvl": 9}).atk
	Save.fuse(0)
	ok(Data.stars(Save.items[0]) == 1 and Save.items[0].lvl == 9 and Save.items.size() == 2, "estrella y nivel mas alto")
	ok(is_equal_approx(Data.item_stats(Save.items[0]).atk, base * 1.06), "la estrella suma 6 %")
	Save.fuse(0)
	ok(Data.stars(Save.items[0]) == 5 and not Save.can_fuse(0), "tope de estrellas")
	Save.save_game()
	Save.load_game()
	ok(Data.stars(Save.items[0]) == 5, "las estrellas se guardan")
	# legendarios: solo en Pesadilla
	for b in range(5):
		for d in range(3):
			var o: Array = Data.boss_odds(b, d)
			ok(is_equal_approx(o[0] + o[1] + o[2] + o[3], 1.0) and o.min() >= 0.0 and (o[3] > 0.0) == (d == 2), "botin jefe %d dif %d" % [b, d])
	for i in range(3000):
		ok(Data.random_item(Data.boss_odds(4, i % 2)).r < 3, "sin legendarios fuera de Pesadilla")
	# archivo corrupto
	_write({"v": 2, "slot": 9, "slots": [null, 5, {"hero": "nadie", "items": "x"}]})
	Save.load_game()
	Save.save_game()
	ok(Save.hero == Data.NOVICE and Save.weapon_item() != null, "archivo raro no rompe el juego")
	# llevar la partida a otro telefono
	Save.gold = 4321
	var code := Save.export_code()
	Save.gold = 1
	ok(not Save.import_code(code.left(code.length() - 6)) and Save.gold == 1, "un codigo cortado no toca nada")
	ok(not Save.import_code("hola") and Save.gold == 1, "un texto cualquiera no toca nada")
	ok(Save.import_code(" " + code + "\n") and Save.gold == 4321, "el codigo devuelve la partida")
	print("SAVE bad=", bad)
	get_tree().quit()
