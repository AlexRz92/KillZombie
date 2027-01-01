extends Node
## Misiones, premio diario, logros, mascotas, conjuntos y Sin Fin guardado.
const Data = preload("res://scripts/data.gd")
var bad := 0
func ok(c: bool, n: String) -> void:
	if not c:
		bad += 1
		print("MAL ", n)
func _ready() -> void:
	Save.reset_defaults()
	var g = Save.goal
	g.test_day = 100
	ok(g.sync() and Save.goals.daily.size() == 4 and Save.goals.daily[0].id == "play", "reparte 4")
	ok(not Save.goals.daily.any(func(q): return q.id == "win"), "sin ganar no pide ganar")
	var ids: Array = Save.goals.daily.map(func(q): return q.id)
	ok(not g.sync(), "mismo dia no cambia")
	var gold0: int = Save.gold
	ok(g.claim_daily(0).is_empty() and Save.gold == gold0, "no cobra sin cumplir")
	for id in ids:
		g.track(g.DAILY[id].key, g.DAILY[id].n)
	ok(g.daily_ready() == 4, "las cuatro listas")
	ok(not g.bonus_ready(), "extra espera a cobrar todas")
	for i in range(4):
		ok(g.claim_daily(i).gold == 250 and g.claim_daily(i).is_empty(), "cobra una vez")
	var n0: int = Save.items.size()
	var b: Dictionary = g.claim_bonus()
	ok(b.eggs == 1 and Save.eggs == 1 and Save.items.size() == n0 + 1 and g.claim_bonus().is_empty(), "extra")
	# premio diario
	ok(g.login_ready() and g.claim_login().gold == 400 and not g.login_ready() and g.claim_login().is_empty(), "entrada dia 1")
	g.test_day = 99
	ok(not g.sync() and not g.login_ready(), "atrasar el reloj no regala")
	for d in range(6):
		g.test_day = 103 + d * 2
		ok(g.sync() and g.login_ready() and not g.claim_login().is_empty(), "dia nuevo")
	ok(int(Save.goals.login) == 7 and Save.eggs == 2, "semana completa")
	# logros
	Save.goals.stats["kills"] = 5200
	ok(g.ach_ready("kills") and g.claim_ach("kills").gold == 400 and g.claim_ach("kills").eggs == 1 and not g.ach_ready("kills"), "logro por escalones")
	# mascotas
	Save.eggs = 900
	for i in range(900):
		ok(not Save.hatch().is_empty(), "abre")
	ok(Save.hatch().is_empty() and Save.pets.size() == Data.PETS.size() and Save.pet != "", "todas las mascotas")
	ok(Save.pets.values().all(func(p): return p.dup <= Data.PET_MAX_DUP), "tope de repetidas")
	Save.gold = 99999999
	while Save.pet_up("hueso"): pass
	ok(Save.pets.hueso.lvl == 30, "nivel maximo 30")
	# conjuntos
	Save.pet = ""
	Save.items = []
	for t in ["espada", "casco", "armadura", "guantes", "botas", "anillo"]:
		Save.items.append({"type": t, "r": 1, "lvl": 1})
	Save.equipped = {"arma": 0, "casco": 1, "armadura": 2, "guantes": 3, "botas": 4, "anillo": 5}
	var st0 := Save.hero_stats()
	for i in range(4):
		Save.items[i]["set"] = "coloso"
	var st1 := Save.hero_stats()
	ok(is_equal_approx(st1.def, st0.def + 5.0) and is_equal_approx(st1.hp, st0.hp * 1.18), "bonos de 2 y 4")
	ok(Save.set_counts().coloso == 4, "cuenta piezas")
	for i in range(200):
		var it := Data.random_item([0.5, 0.5, 0.0, 0.0])
		ok(it.has("set") == (it.r >= 1), "solo raras o mejores")
	Save.items.append({"type": "casco", "r": 0, "lvl": 1}); Save.items.append({"type": "casco", "r": 0, "lvl": 1}); Save.items.append({"type": "casco", "r": 0, "lvl": 1})
	ok(Save.fuse_all()[0].has("set"), "la fusion da conjunto")
	# guardar y leer
	Save.endless[1] = 33
	Save.pet = "toro"
	Save.save_game()
	var goals0: Dictionary = Save.goals.duplicate(true)
	Save.load_game()
	ok(Save.goals == goals0 and Save.endless == [0, 33, 0, 0, 0, 0] and Save.pet == "toro" and Save.pets.hueso.lvl == 30 and Save.items[0].set == "coloso", "se relee igual")
	# partida vieja: tres mapas y piezas sin conjunto
	var d: Dictionary = Save._dump()
	for k in ["goals", "eggs", "pets", "pet", "endless"]: d.erase(k)
	d.cleared = [3, 1, 0]
	for it in d["items"]: it.erase("set")
	Save._read_slot(d)
	ok(Save.cleared == [3, 1, 0, 0, 0, 0] and Save.pets.is_empty() and Save.items.filter(func(i): return i.r >= 1).all(func(i): return i.has("set")), "partida vieja")
	Save._read_slot({"pets": {"dino": {"lvl": 8, "dup": 1}, "hongo": {"lvl": 2, "dup": 0}}, "pet": "dino"})
	ok(Save.pet == "toro" and Save.pets.toro.lvl == 8 and Save.pets.size() == 2, "mascotas de la version anterior")
	Save._read_slot({"pets": {"sable": {"lvl": 12, "dup": 2}, "raptor": {"lvl": 4, "dup": 1}, "corcel": {"lvl": 5, "dup": 0}}, "pet": "corcel"})
	ok(Save.pet == "rex" and Save.pets.rex.lvl == 5 and Save.pets.raptor == {"dup": 4, "lvl": 12} and Save.pets.size() == 2, "las realistas pasan a las nuevas")
	Save._read_slot({"goals": 5, "pets": [1], "endless": "x", "pet": 3})
	ok(Save.pets.is_empty(), "datos rotos")
	print("GOALS bad=", bad)
	get_tree().quit()
