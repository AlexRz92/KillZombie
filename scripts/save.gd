extends Node
## Progreso permanente: oro, inventario y equipo. Se guarda en user://save.json

const Data = preload("res://scripts/data.gd")
const PATH := "user://save.json"

var gold := 0
var items: Array = []        # [{type, r, lvl}]
var equipped := {}           # slot -> indice en items (o -1)
var best_time := 0.0
var best_kills := 0
var games := 0
var cls := "novato"       # rama del heroe (ver Data.HEROES)
var ranks := {}           # rama -> rango (1..Data.MAX_RANK)
# precios de los heroes de la version anterior, para devolver el oro
const OLD_HERO_COSTS := {"barbarian": 600, "rogue": 900, "mage": 1200, "ranger": 1500}
var music_on := true
var sfx_on := true

# Resultado de la ultima partida (para mostrar en el menu)
var last_loot: Array = []


func _ready() -> void:
	load_game()


func reset_defaults() -> void:
	gold = 150
	cls = Data.NOVICE
	ranks = {}
	items = [{"type": "espada", "r": 0, "lvl": 1}, {"type": "botas", "r": 0, "lvl": 1}]
	equipped = {}
	for s in Data.SLOTS:
		equipped[s] = -1
	equipped["arma"] = 0
	equipped["botas"] = 1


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
	cls = str(d.get("cls", Data.NOVICE))
	if not Data.HEROES.has(cls):
		cls = Data.NOVICE
	var rk = d.get("ranks", {})
	if typeof(rk) == TYPE_DICTIONARY:
		for k in rk.keys():
			if Data.CLASS_ORDER.has(str(k)):
				ranks[str(k)] = clampi(int(rk[k]), 1, Data.MAX_RANK)
	if cls != Data.NOVICE and not ranks.has(cls):
		ranks[cls] = 1
	# partida de la version con varios heroes: se devuelve el oro de los comprados
	var old = d.get("heroes", [])
	if typeof(old) == TYPE_ARRAY:
		for h in old:
			gold += int(OLD_HERO_COSTS.get(str(h), 0))
	best_time = float(d.get("best_time", 0.0))
	best_kills = int(d.get("best_kills", 0))
	games = int(d.get("games", 0))
	music_on = bool(d.get("music_on", true))
	sfx_on = bool(d.get("sfx_on", true))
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
		"best_kills": best_kills, "games": games, "cls": cls, "ranks": ranks, "music_on": music_on, "sfx_on": sfx_on}))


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


## Estadisticas del heroe: base + rama y rango + equipo.
## Con for_class se calcula como quedaria en otra rama (para compararlas).
func hero_stats(for_class := "", for_rank := 0) -> Dictionary:
	var c := for_class if for_class != "" else cls
	var rank := for_rank if for_rank > 0 else rank_of(c)
	var st: Dictionary = Data.BASE_STATS.duplicate()
	var h: Dictionary = Data.HEROES[c]
	for k in h.bonus.keys():
		st[k] += h.bonus[k]
	for k in h.growth.keys():
		st[k] += h.growth[k] * (rank - 1)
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


func rank_of(c: String) -> int:
	return int(ranks.get(c, 1))


func ascend_cost() -> int:
	return Data.ASCEND_COST if cls == Data.NOVICE else Data.CHANGE_COST


func ascend(id: String) -> bool:
	var cost := ascend_cost()
	if id == cls or not Data.CLASS_ORDER.has(id) or gold < cost:
		return false
	gold -= cost
	cls = id
	if not ranks.has(id):
		ranks[id] = 1
	save_game()
	return true


func rank_cost() -> int:
	return Data.RANK_COST * rank_of(cls)


func rank_up() -> bool:
	var cost := rank_cost()
	if cls == Data.NOVICE or rank_of(cls) >= Data.MAX_RANK or gold < cost:
		return false
	gold -= cost
	ranks[cls] = rank_of(cls) + 1
	save_game()
	return true


func power() -> int:
	var st := hero_stats()
	return int(st.atk * 8.0 + st.hp * 1.5 + st.def * 20.0 + st.crit * 400.0)


func armor_rarity() -> int:
	var it = equipped_item("armadura")
	return it.r if it != null else 0
