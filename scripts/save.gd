extends Node
## Progreso permanente: oro, inventario, equipo, personajes con nivel y puntos. Se guarda en user://save.json

const Data = preload("res://scripts/data.gd")
const PATH := "user://save.json"

var gold := 0
var items: Array = []        # [{type, r, lvl}]
var equipped := {}           # slot -> indice en items (o -1)
var best_time := 0.0
var best_kills := 0
var best_wave := 0
var games := 0
var hero := "knight"
var heroes: Array = ["knight"]
var hero_data := {}          # id -> {lvl, xp, free, pts{stat: puntos}}
var pity := {}               # id de cofre -> aperturas sin premio mayor
var difficulty := 0
var diff_unlocked := 0
var music_on := true
var sfx_on := true

# Resultado de la ultima partida (para mostrar en el menu)
var last_loot: Array = []
var last_run := {}


func _ready() -> void:
	load_game()


func _new_hero_entry() -> Dictionary:
	var pts := {}
	for k in Data.POINT_ORDER:
		pts[k] = 0
	return {"lvl": 1, "xp": 0, "free": 0, "pts": pts}


func reset_defaults() -> void:
	gold = 250
	items = [{"type": "espada", "r": 0, "lvl": 1}, {"type": "botas", "r": 0, "lvl": 1}]
	equipped = {}
	for s in Data.SLOTS:
		equipped[s] = -1
	equipped["arma"] = 0
	equipped["botas"] = 1
	hero = "knight"
	heroes = ["knight"]
	difficulty = 0
	diff_unlocked = 0
	hero_data = {}
	pity = {}
	best_time = 0.0
	best_kills = 0
	best_wave = 0
	games = 0
	for id in Data.HEROES.keys():
		hero_data[id] = _new_hero_entry()


func hdata(id := "") -> Dictionary:
	if id == "":
		id = hero
	if not hero_data.has(id):
		hero_data[id] = _new_hero_entry()
	return hero_data[id]


func load_game() -> void:
	reset_defaults()
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	gold = int(d.get("gold", gold))
	var hs = d.get("heroes", ["knight"])
	if typeof(hs) == TYPE_ARRAY:
		heroes = []
		for h in hs:
			if Data.HEROES.has(str(h)) and not heroes.has(str(h)):
				heroes.append(str(h))
	if not heroes.has("knight"):
		heroes.append("knight")
	hero = str(d.get("hero", "knight"))
	if not heroes.has(hero):
		hero = "knight"
	best_time = float(d.get("best_time", 0.0))
	best_kills = int(d.get("best_kills", 0))
	best_wave = int(d.get("best_wave", 0))
	games = int(d.get("games", 0))
	difficulty = clampi(int(d.get("difficulty", 0)), 0, 2)
	diff_unlocked = clampi(int(d.get("diff_unlocked", 0)), 0, 2)
	difficulty = mini(difficulty, diff_unlocked)
	music_on = bool(d.get("music_on", true))
	sfx_on = bool(d.get("sfx_on", true))
	var pt = d.get("pity", {})
	if typeof(pt) == TYPE_DICTIONARY:
		for k in pt.keys():
			pity[str(k)] = int(pt[k])
	var hd = d.get("hero_data", {})
	if typeof(hd) == TYPE_DICTIONARY:
		for id in hd.keys():
			if not Data.HEROES.has(str(id)) or typeof(hd[id]) != TYPE_DICTIONARY:
				continue
			var e := _new_hero_entry()
			e.lvl = clampi(int(hd[id].get("lvl", 1)), 1, Data.HERO_MAX_LEVEL)
			e.xp = maxi(0, int(hd[id].get("xp", 0)))
			e.free = maxi(0, int(hd[id].get("free", 0)))
			var pp = hd[id].get("pts", {})
			if typeof(pp) == TYPE_DICTIONARY:
				for k in Data.POINT_ORDER:
					e.pts[k] = clampi(int(pp.get(k, 0)), 0, Data.POINT_STATS[k].max)
			hero_data[str(id)] = e
	var its = d.get("items", [])
	if typeof(its) == TYPE_ARRAY and its.size() > 0:
		items = []
		for it in its:
			if typeof(it) == TYPE_DICTIONARY and Data.ITEMS.has(str(it.get("type", ""))):
				items.append({"type": str(it.type), "r": clampi(int(it.get("r", 0)), 0, 3), "lvl": maxi(1, int(it.get("lvl", 1)))})
	var eq = d.get("equipped", {})
	if typeof(eq) == TYPE_DICTIONARY:
		for s in Data.SLOTS:
			var idx := int(eq.get(s, -1))
			equipped[s] = idx if idx >= 0 and idx < items.size() and Data.ITEMS[items[idx].type].slot == s else -1
	if equipped["arma"] == -1:
		for i in range(items.size()):
			if Data.ITEMS[items[i].type].slot == "arma":
				equipped["arma"] = i
				break
		if equipped["arma"] == -1:
			items.append({"type": "espada", "r": 0, "lvl": 1})
			equipped["arma"] = items.size() - 1


func save_game() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"gold": gold, "items": items, "equipped": equipped, "best_time": best_time,
		"best_kills": best_kills, "best_wave": best_wave, "games": games, "hero": hero, "heroes": heroes,
		"hero_data": hero_data, "pity": pity, "difficulty": difficulty, "diff_unlocked": diff_unlocked, "music_on": music_on, "sfx_on": sfx_on}))


func reset_progress() -> void:
	reset_defaults()
	save_game()


# ------------------------------------------------------------------ EQUIPO

func equipped_item(slot: String) -> Variant:
	var i: int = equipped.get(slot, -1)
	return items[i] if i >= 0 and i < items.size() else null


func is_equipped(index: int) -> bool:
	return equipped.values().has(index)


func equip(index: int) -> void:
	var slot: String = Data.ITEMS[items[index].type].slot
	equipped[slot] = index
	save_game()


func unequip(slot: String) -> void:
	if slot == "arma":
		return
	equipped[slot] = -1
	save_game()


func add_item(it: Dictionary) -> void:
	items.append(it)
	var slot: String = Data.ITEMS[it.type].slot
	# equipa automaticamente si el espacio esta vacio o el nuevo es mejor
	var cur = equipped_item(slot)
	if cur == null or it.r > cur.r:
		equipped[slot] = items.size() - 1


func remove_item(index: int) -> void:
	if is_equipped(index):
		return
	items.remove_at(index)
	for s in equipped.keys():
		if equipped[s] > index:
			equipped[s] -= 1
	save_game()


func upgrade(index: int) -> bool:
	var it: Dictionary = items[index]
	var cost := Data.upgrade_cost(it)
	if gold < cost or it.lvl >= Data.max_level(it):
		return false
	gold -= cost
	it.lvl += 1
	save_game()
	return true


# ------------------------------------------------------------------ COFRES

## Compra y abre un cofre. Devuelve {} si falta oro.
func buy_chest(id: String) -> Dictionary:
	var ch: Dictionary = {}
	for c in Data.CHESTS:
		if c.id == id:
			ch = c
	if ch.is_empty() or gold < ch.cost:
		return {}
	gold -= ch.cost
	var cnt: int = int(pity.get(id, 0)) + 1
	var forced: bool = ch.pity > 0 and cnt >= ch.pity
	var it := Data.random_item(ch.odds, ch.pity_min if forced else 0)
	if ch.pity > 0:
		pity[id] = 0 if it.r >= ch.pity_min else cnt
	add_item(it)
	save_game()
	return {"item": it, "forced": forced and it.r == ch.pity_min}


# ------------------------------------------------------------------ PERSONAJE

## Suma experiencia a un personaje. Devuelve {from, to, points}.
func add_hero_xp(id: String, xp: int) -> Dictionary:
	var e := hdata(id)
	var from: int = e.lvl
	e.xp += xp
	while e.lvl < Data.HERO_MAX_LEVEL and e.xp >= Data.hero_xp_need(e.lvl):
		e.xp -= Data.hero_xp_need(e.lvl)
		e.lvl += 1
		e.free += 1
	if e.lvl >= Data.HERO_MAX_LEVEL:
		e.xp = 0
	return {"from": from, "to": e.lvl, "points": e.lvl - from}


func spend_point(stat: String, id := "") -> bool:
	var e := hdata(id)
	if e.free <= 0 or e.pts[stat] >= Data.POINT_STATS[stat].max:
		return false
	e.free -= 1
	e.pts[stat] += 1
	save_game()
	return true


func reset_points(id := "") -> bool:
	var e := hdata(id)
	var spent := 0
	for k in Data.POINT_ORDER:
		spent += e.pts[k]
	if spent == 0 or gold < Data.RESET_POINTS_COST:
		return false
	gold -= Data.RESET_POINTS_COST
	for k in Data.POINT_ORDER:
		e.pts[k] = 0
	e.free += spent
	save_game()
	return true


func unlock_hero(id: String) -> bool:
	var cost: int = Data.HEROES[id].cost
	if heroes.has(id) or gold < cost:
		return false
	gold -= cost
	heroes.append(id)
	hero = id
	save_game()
	return true


## Estadisticas del heroe: base + bono del personaje + puntos + equipo.
func hero_stats(id := "") -> Dictionary:
	if id == "":
		id = hero
	var st := {"atk": 10.0, "hp": 100.0, "def": 0.0, "crit": 0.05, "spd": 0.0, "cdr": 0.0, "atkp": 0.0}
	var hb: Dictionary = Data.HEROES[id].bonus
	for k in hb.keys():
		st[k] += hb[k]
	var e := hdata(id)
	for k in Data.POINT_ORDER:
		st[k] += Data.POINT_STATS[k].per * e.pts[k]
	for s in Data.SLOTS:
		var it = equipped_item(s)
		if it == null:
			continue
		var ist := Data.item_stats(it)
		for k in ist.keys():
			st[k] += ist[k]
	st["atk"] *= 1.0 + st["atkp"]
	st["cdr"] = minf(st["cdr"], 0.5)
	return st


func power(id := "") -> int:
	var st := hero_stats(id)
	return int(st.atk * 8.0 + st.hp * 1.5 + st.def * 20.0 + st.crit * 400.0 + st.cdr * 300.0 + st.spd * 200.0)


# ------------------------------------------------------------------ EFECTOS VISUALES DEL EQUIPO

func weapon_item() -> Variant:
	return equipped_item("arma")


## Nivel (0-4) de los efectos del cuerpo: suma de los niveles de las 5 piezas no-arma.
func body_tier() -> int:
	var sum := 0
	for s in Data.SLOTS:
		if s == "arma":
			continue
		var it = equipped_item(s)
		if it != null:
			sum += Data.gear_tier(it)
	return clampi(sum / 4, 0, 4)


func body_rarity() -> int:
	var r := 0
	for s in Data.SLOTS:
		if s == "arma":
			continue
		var it = equipped_item(s)
		if it != null:
			r = maxi(r, it.r)
	return r
