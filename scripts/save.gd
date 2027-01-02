extends Node
## Progreso permanente. Hay SLOTS espacios de personaje y cada uno guarda lo suyo: oro, inventario,
## equipo, nivel, puntos, rama (definitiva) y dificultad. Las variables de abajo son las del espacio activo.
## Se guarda en user://save.json

const Data = preload("res://scripts/data.gd")
const Goals = preload("res://scripts/goals.gd")
const PATH := "user://save.json"
const SLOTS := 6

var slot := 0                # espacio activo
var slots: Array = []        # datos guardados de cada espacio (null = vacio)

var gold := 0
var items: Array = []        # [{type, r, lvl}]
var equipped := {}           # slot -> indice en items (o -1)
var best_time := 0.0
var best_kills := 0
var best_wave := 0
var games := 0
var hero := "novato"         # rama actual del heroe (ver Data.HEROES)
var ranks := {}              # {rama: rango}; una sola rama por personaje
var trial := ""              # prueba de ascenso en curso (no se guarda)
var progress := {}           # {lvl, xp, free, pts{stat: puntos}} del heroe
# precios de los heroes de la version anterior, para devolver el oro
const OLD_HERO_COSTS := {"barbarian": 500, "rogue": 800, "mage": 1100, "ranger": 1400}
var pity := {}               # id de cofre -> aperturas sin premio mayor
var difficulty := 0
var chapter := 0             # mapa elegido
var cleared: Array = [0, 0, 0, 0, 0, 0]   # por mapa, cuantas dificultades seguidas se han ganado (0..3)
var endless: Array = [0, 0, 0, 0, 0, 0]   # por mapa, mejor oleada en Sin Fin
var missions: Array = [0, 0, 0, 0, 0, 0]  # por mapa, misiones cumplidas (un bit por cada una)
var challenge := {}          # reto que se va a jugar (no se guarda)
var endless_run := false     # la proxima partida es Sin Fin (no se guarda)
var goals := {}              # misiones, logros y premio diario (ver goals.gd)
var goal: Goals              # la logica de lo anterior
var eggs := 0                # huevos de mascota sin abrir
var pets := {}               # {id: {lvl, dup}}
var pet := ""                # mascota que acompaña al heroe
var egg_pity := 0
var skin := ""               # traje puesto ("" = los colores del equipo)
var music_on := true
var sfx_on := true
var vib_on := true
var gfx := 0                 # graficos: 0 automatico, 1 bajo, 2 medio, 3 alto
var gfx_auto := 3            # lo que ha decidido el automatico en este telefono

# Resultado de la ultima partida (para mostrar en el menu)
var last_loot: Array = []
var last_run := {}
var tips := {}               # lecciones ya vistas (de todos los personajes)
var new_map := -1            # isla recien abierta, para celebrarla en el mapa


func _ready() -> void:
	goal = Goals.new(self)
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
	hero = Data.NOVICE
	ranks = {}
	difficulty = 0
	chapter = 0
	cleared = [0, 0, 0, 0, 0, 0]
	endless = [0, 0, 0, 0, 0, 0]
	missions = [0, 0, 0, 0, 0, 0]
	goals = Goals.blank()
	eggs = 0
	pets = {}
	pet = ""
	egg_pity = 0
	skin = ""
	progress = _new_hero_entry()
	pity = {}
	best_time = 0.0
	best_kills = 0
	best_wave = 0
	games = 0


## Nivel y puntos del heroe: son unicos y se conservan al cambiar de rama.
func hdata(_id := "") -> Dictionary:
	return progress


func _read_entry(src: Dictionary) -> Dictionary:
	var e := _new_hero_entry()
	e.lvl = clampi(int(src.get("lvl", 1)), 1, Data.HERO_MAX_LEVEL)
	e.xp = maxi(0, int(src.get("xp", 0)))
	e.free = maxi(0, int(src.get("free", 0)))
	var pp = src.get("pts", {})
	if typeof(pp) == TYPE_DICTIONARY:
		for k in Data.POINT_ORDER:
			e.pts[k] = clampi(int(pp.get(k, 0)), 0, Data.POINT_MAX)
		# Ataque, Velocidad y Enfriamiento ya no existen: esos puntos se devuelven para repartirlos otra vez
		for k in ["atk", "spd", "cdr"]:
			e.free += clampi(int(pp.get(k, 0)), 0, Data.POINT_MAX)
	return e


func load_game() -> void:
	reset_defaults()
	slot = 0
	slots = _empty_slots()
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	music_on = bool(d.get("music_on", true))
	sfx_on = bool(d.get("sfx_on", true))
	vib_on = bool(d.get("vib_on", true))
	gfx = clampi(int(d.get("gfx", 0)), 0, 3)
	gfx_auto = clampi(int(d.get("gfx_auto", 3)), 1, 3)
	tips = d.tips if typeof(d.get("tips")) == TYPE_DICTIONARY else {}
	var sl = d.get("slots", null)
	if typeof(sl) == TYPE_ARRAY:
		for i in range(mini(SLOTS, sl.size())):
			if typeof(sl[i]) == TYPE_DICTIONARY:
				slots[i] = sl[i]
		slot = clampi(int(d.get("slot", 0)), 0, SLOTS - 1)
		if slots[slot] != null:
			_read_slot(slots[slot])
	else:
		_read_slot(d)
		_split_branches()


func _empty_slots() -> Array:
	var a: Array = []
	a.resize(SLOTS)
	return a


## Partida anterior a los espacios: la rama puesta se queda en el espacio 1 con todo lo suyo, y cada
## rama extra que se habia ganado pasa a su propio espacio con su rango, el mismo nivel y equipo basico.
func _split_branches() -> void:
	var others: Array = []
	for c in Data.CLASS_ORDER:
		if ranks.has(c) and c != hero:
			others.append([c, ranks[c]])
	for o in others:
		ranks.erase(o[0])
	slots[0] = _dump()
	if others.is_empty():
		return
	var prog: Dictionary = progress.duplicate(true)
	var done: Array = cleared.duplicate()
	for i in range(others.size()):
		if i + 1 >= SLOTS:
			break
		reset_defaults()
		hero = others[i][0]
		ranks = {hero: others[i][1]}
		progress = prog.duplicate(true)
		cleared = done.duplicate()
		ensure_weapon()
		slots[i + 1] = _dump()
	_read_slot(slots[0])
	save_game()


## Carga en las variables un personaje guardado.
func _read_slot(d: Dictionary) -> void:
	reset_defaults()
	gold = int(d.get("gold", gold))
	hero = str(d.get("hero", d.get("cls", Data.NOVICE)))
	var old = d.get("heroes", [])
	if typeof(old) == TYPE_ARRAY and not old.is_empty():
		# partida con varios heroes: se devuelve el oro y se empieza sin rama
		hero = Data.NOVICE
		for h in old:
			gold += int(OLD_HERO_COSTS.get(str(h), 0))
	if not Data.HEROES.has(hero):
		hero = Data.NOVICE
	var rk = d.get("ranks", {})
	if typeof(rk) == TYPE_DICTIONARY:
		for k in rk.keys():
			if Data.CLASS_ORDER.has(str(k)):
				ranks[str(k)] = clampi(int(rk[k]), 1, Data.MAX_RANK)
	if hero != Data.NOVICE and not ranks.has(hero):
		ranks[hero] = 1
	best_time = float(d.get("best_time", 0.0))
	best_kills = int(d.get("best_kills", 0))
	best_wave = int(d.get("best_wave", 0))
	games = int(d.get("games", 0))
	difficulty = clampi(int(d.get("difficulty", 0)), 0, 2)
	var cl = d.get("cleared", null)
	if typeof(cl) == TYPE_ARRAY:
		for i in range(mini(cleared.size(), cl.size())):
			cleared[i] = clampi(int(cl[i]), 0, 3)
	else:
		# partida anterior a los mapas: lo ganado cuenta para la pradera
		cleared[0] = clampi(int(d.get("diff_unlocked", 0)), 0, 2)
	chapter = clampi(int(d.get("chapter", 0)), 0, Data.CHAPTERS.size() - 1)
	if not map_open(chapter):
		chapter = 0
	difficulty = mini(difficulty, top_diff(chapter))
	var ms = d.get("missions", [])
	if typeof(ms) == TYPE_ARRAY:
		for i in range(mini(missions.size(), ms.size())):
			missions[i] = clampi(int(ms[i]), 0, 7)
	var en = d.get("endless", [])
	if typeof(en) == TYPE_ARRAY:
		for i in range(mini(endless.size(), en.size())):
			endless[i] = maxi(0, int(en[i]))
	goals = Goals.read(d.get("goals"))
	eggs = maxi(0, int(d.get("eggs", 0)))
	egg_pity = maxi(0, int(d.get("egg_pity", 0)))
	var ps = d.get("pets", {})
	if typeof(ps) == TYPE_DICTIONARY:
		for k in ps:
			var id: String = Data.PET_OLD.get(str(k), str(k))
			if Data.PETS.has(id) and typeof(ps[k]) == TYPE_DICTIONARY:
				# si dos antiguas pasan a ser la misma, se queda el mejor nivel y la otra cuenta como repetida
				var had: Dictionary = pets.get(id, {"dup": -1, "lvl": 1})
				pets[id] = {"dup": clampi(int(had.dup) + 1 + maxi(0, int(ps[k].get("dup", 0))), 0, Data.PET_MAX_DUP), "lvl": 1}
				pets[id].lvl = clampi(maxi(int(had.lvl), int(ps[k].get("lvl", 1))), 1, pet_cap(id))
	pet = str(d.get("pet", ""))
	pet = Data.PET_OLD.get(pet, pet)
	if not pets.has(pet):
		pet = ""
	skin = str(d.get("skin", ""))
	if not Data.SKINS.has(skin):
		skin = ""
	var pt = d.get("pity", {})
	if typeof(pt) == TYPE_DICTIONARY:
		for k in pt.keys():
			pity[str(k)] = int(pt[k])
	var saved = d.get("progress", null)
	if typeof(saved) == TYPE_DICTIONARY:
		progress = _read_entry(saved)
	else:
		# partida anterior: se conserva el heroe con mas nivel
		var hd = d.get("hero_data", {})
		if typeof(hd) == TYPE_DICTIONARY:
			for id in hd.keys():
				if typeof(hd[id]) != TYPE_DICTIONARY:
					continue
				var e := _read_entry(hd[id])
				if e.lvl > progress.lvl or (e.lvl == progress.lvl and e.xp > progress.xp):
					progress = e
	var its = d.get("items", [])
	if typeof(its) == TYPE_ARRAY and its.size() > 0:
		items = []
		for it in its:
			if typeof(it) == TYPE_DICTIONARY and Data.ITEMS.has(str(it.get("type", ""))):
				items.append({"type": str(it.type), "r": clampi(int(it.get("r", 0)), 0, 3), "lvl": maxi(1, int(it.get("lvl", 1)))})
				if items[-1].r == 3 and int(it.get("s", 0)) > 0:
					items[-1]["s"] = mini(int(it.s), Data.MAX_STARS)
				if Data.SETS.has(str(it.get("set", ""))):
					items[-1]["set"] = str(it.set)
				elif items[-1].r >= 1:
					# pieza anterior a los conjuntos: se le asigna uno fijo
					items[-1]["set"] = Data.SETS.keys()[(items.size() * 7 + str(it.type).length()) % Data.SETS.size()]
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
	ensure_weapon()


func _dump() -> Dictionary:
	return {"gold": gold, "items": items.duplicate(true), "equipped": equipped.duplicate(), "best_time": best_time,
		"best_kills": best_kills, "best_wave": best_wave, "games": games, "hero": hero, "ranks": ranks.duplicate(),
		"progress": progress.duplicate(true), "pity": pity.duplicate(), "difficulty": difficulty,
		"chapter": chapter, "cleared": cleared.duplicate(), "endless": endless.duplicate(), "missions": missions.duplicate(),
		"goals": goals.duplicate(true), "eggs": eggs, "egg_pity": egg_pity, "pets": pets.duplicate(true), "pet": pet, "skin": skin, "power": power()}


func save_game() -> void:
	if slots.size() != SLOTS:
		slots = _empty_slots()
	slots[slot] = _dump()
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"v": 2, "slot": slot, "slots": slots, "music_on": music_on, "sfx_on": sfx_on, "vib_on": vib_on, "gfx": gfx, "gfx_auto": gfx_auto, "tips": tips}))


## Toda la partida en un texto para llevarla a otro telefono: cabecera, suma de control y datos comprimidos.
func export_code() -> String:
	save_game()
	var raw := JSON.stringify({"v": 2, "slot": slot, "slots": slots, "tips": tips}).to_utf8_buffer()
	var z := raw.compress(FileAccess.COMPRESSION_GZIP)
	return "KZ1.%d.%s.%s" % [raw.size(), Marshalls.raw_to_base64(z).md5_text().left(8), Marshalls.raw_to_base64(z)]


## Lee el texto de export_code. Si esta incompleto o tocado no cambia nada y devuelve false.
func import_code(text: String) -> bool:
	var p := text.replace("\n", "").replace("\r", "").replace(" ", "").split(".")
	if p.size() != 4 or p[0] != "KZ1" or p[3].md5_text().left(8) != p[2]:
		return false
	var size := int(p[1])
	if size <= 0 or size > 4000000:
		return false
	var raw := Marshalls.base64_to_raw(p[3]).decompress(size, FileAccess.COMPRESSION_GZIP)
	var d = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("slots")) != TYPE_ARRAY:
		return false
	for k in [["music_on", music_on], ["sfx_on", sfx_on], ["vib_on", vib_on], ["gfx", gfx], ["gfx_auto", gfx_auto]]:
		d[k[0]] = k[1]
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	load_game()
	return true


## Vuelve a empezar SOLO el espacio activo.
func reset_progress() -> void:
	reset_defaults()
	save_game()


# ------------------------------------------------------------------ MAPAS

## Un mapa se abre al ganar el anterior en cualquier dificultad.
func map_open(i: int) -> bool:
	return i <= 0 or int(cleared[i - 1]) >= 1


## Dificultad mas alta que se puede jugar en ese mapa.
func top_diff(i: int) -> int:
	return mini(int(cleared[i]), 2)


## Anota una victoria. Devuelve el texto de lo que se desbloqueo ("" si nada).
func clear_map(i: int, d: int) -> String:
	if d + 1 <= int(cleared[i]):
		return ""
	var first := int(cleared[i]) == 0
	cleared[i] = d + 1
	var out: Array = []
	if first and i + 1 < Data.CHAPTERS.size():
		out.append("¡Nuevo mapa: %s!" % Data.CHAPTERS[i + 1].name)
	if d < 2:
		out.append("¡Desbloqueaste %s en %s!" % [Data.DIFFICULTY[d + 1].name, Data.CHAPTERS[i].name])
	return "\n".join(out)


# ------------------------------------------------------------------ ESPACIOS DE PERSONAJE

## Resumen para la pantalla de personajes. {} si esta vacio.
func slot_info(i: int) -> Dictionary:
	if i == slot:
		slots[i] = _dump()
	var d = slots[i]
	if d == null:
		return {}
	var h: String = str(d.get("hero", Data.NOVICE))
	if not Data.HEROES.has(h):
		h = Data.NOVICE
	var its: Array = d.items if typeof(d.get("items")) == TYPE_ARRAY else []
	var eq: Dictionary = d.equipped if typeof(d.get("equipped")) == TYPE_DICTIONARY else {}
	var worn := {}
	for s in Data.SLOTS:
		var idx := int(eq.get(s, -1))
		worn[s] = its[idx] if idx >= 0 and idx < its.size() else null
	return {"hero": h, "rank": int(d.get("ranks", {}).get(h, 1)), "lvl": int(d.get("progress", {}).get("lvl", 1)),
		"gold": int(d.get("gold", 0)), "power": int(d.get("power", 0)), "best_wave": int(d.get("best_wave", 0)), "worn": worn}


func slots_used() -> int:
	var n := 0
	for i in range(SLOTS):
		if i == slot or slots[i] != null:
			n += 1
	return n


## Guarda el personaje activo y pasa a otro. Si el espacio esta vacio empieza de cero como Aventurero.
func use_slot(i: int) -> void:
	if i == slot or i < 0 or i >= SLOTS:
		return
	save_game()
	slot = i
	last_run = {}
	last_loot = []
	trial = ""
	if slots[i] == null:
		reset_defaults()
	else:
		_read_slot(slots[i])
	save_game()


## Borra un personaje que no sea el activo.
func delete_slot(i: int) -> void:
	if i == slot or i < 0 or i >= SLOTS:
		return
	slots[i] = null
	save_game()


# ------------------------------------------------------------------ EQUIPO

func equipped_item(slot: String) -> Variant:
	var i: int = equipped.get(slot, -1)
	return items[i] if i >= 0 and i < items.size() else null


func is_equipped(index: int) -> bool:
	return equipped.values().has(index)


## El arma equipada tiene que ser de la rama actual. Si no lo es, se pone la mejor que
## tengas; si no tienes ninguna, la que llevabas se reforja (misma rareza y nivel).
func ensure_weapon() -> void:
	var cur = equipped_item("arma")
	if cur != null and Data.can_use(cur.type, hero):
		return
	var best := -1
	for i in range(items.size()):
		var it: Dictionary = items[i]
		if Data.ITEMS[it.type].slot != "arma" or not Data.can_use(it.type, hero):
			continue
		if best == -1 or it.r > items[best].r or (it.r == items[best].r and it.lvl > items[best].lvl):
			best = i
	if best >= 0:
		equipped["arma"] = best
	elif cur != null:
		cur.type = Data.weapons_for(hero)[0]
	else:
		items.append({"type": Data.weapons_for(hero)[0], "r": 0, "lvl": 1})
		equipped["arma"] = items.size() - 1


## Modelo del heroe vestido con lo que lleva. swap = pieza que se esta probando sin equiparla.
func hero_look(swap = null) -> Dictionary:
	var worn := {}
	for s in Data.SLOTS:
		worn[s] = equipped_item(s)
	if swap != null and Data.can_use(swap.type, hero):
		worn[Data.ITEMS[swap.type].slot] = swap
	return look_for(hero, worn)


func look_for(id: String, worn: Dictionary) -> Dictionary:
	var w = worn.get("arma")
	var out := Data.hero_model(id, str(w.type) if w != null else "", int(w.r) if w != null else 0)
	var g := {}
	for s in ["casco", "armadura", "guantes", "botas"]:
		var it = worn.get(s)
		g[s] = clampi(int(it.r), 0, 3) if it != null else -1
	out["outfit"] = {"cls": id, "gear": g, "skin": skin if id == hero else ""}
	return out


## Cuanto lleva hecho de lo que pide un traje: [hecho, total].
func skin_progress(id: String) -> Array:
	var n: Array = Data.SKINS[id].need
	match n[0]:
		"map": return [mini(int(cleared[n[1]]), n[2]), n[2]]
		_: return [mini(goal.value(n[0]), n[1]), n[1]]


func skin_open(id: String) -> bool:
	var q := skin_progress(id)
	return q[0] >= q[1]


func equip(index: int) -> void:
	if not Data.can_use(items[index].type, hero):
		return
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
	if Data.can_use(it.type, hero) and (cur == null or it.r > cur.r):
		equipped[slot] = items.size() - 1


func remove_item(index: int) -> void:
	if is_equipped(index):
		return
	items.remove_at(index)
	for s in equipped.keys():
		if equipped[s] > index:
			equipped[s] -= 1
	save_game()


## Vende varias piezas de una vez (las equipadas se ignoran). Devuelve el oro recibido.
func sell_items(indices: Array) -> int:
	var order: Array = indices.duplicate()
	order.sort()
	order.reverse()
	var got := 0
	var last := -1
	for i in order:
		if i == last or i < 0 or i >= items.size() or is_equipped(i):
			continue
		last = i
		got += Data.sell_value(items[i])
		remove_item(i)
	gold += got
	save_game()
	return got


func upgrade(index: int) -> bool:
	var it: Dictionary = items[index]
	var cost := Data.upgrade_cost(it)
	if gold < cost or it.lvl >= Data.max_level(it):
		return false
	gold -= cost
	it.lvl += 1
	goal.track("upgrade")
	save_game()
	return true


# ------------------------------------------------------------------ FUSION

## Repetidas de la misma pieza y rareza que hay en la mochila (sin contar la propia ni las puestas),
## de menor a mayor nivel para gastar primero las menos mejoradas.
func twins(index: int) -> Array:
	var it: Dictionary = items[index]
	var out: Array = []
	for i in range(items.size()):
		if i != index and not is_equipped(i) and items[i].type == it.type and items[i].r == it.r:
			out.append(i)
	out.sort_custom(func(a, b): return [Data.stars(items[a]), items[a].lvl] < [Data.stars(items[b]), items[b].lvl])
	return out


func can_fuse(index: int) -> bool:
	var it: Dictionary = items[index]
	if it.r >= 3:
		return Data.stars(it) < Data.MAX_STARS and not twins(index).is_empty() and gold >= Data.STAR_COST
	return twins(index).size() >= Data.FUSE_N - 1 and gold >= Data.FUSE_COST[it.r]


## Sube esta pieza de rareza (o le da una estrella si es legendaria) gastando repetidas.
## Se queda con el nivel mas alto y, si la llevabas puesta, sigue puesta. Devuelve la pieza o {}.
func fuse(index: int) -> Dictionary:
	if not can_fuse(index):
		return {}
	var it: Dictionary = items[index]
	var spend: Array = twins(index)
	if it.r >= 3:
		gold -= Data.STAR_COST
		spend = spend.slice(0, 1)
		it["s"] = mini(Data.MAX_STARS, Data.stars(it) + 1 + Data.stars(items[spend[0]]))
	else:
		gold -= Data.FUSE_COST[it.r]
		spend = spend.slice(0, Data.FUSE_N - 1)
		it.r += 1
		Data.give_set(it)
	goal.track("fuse")
	var dead := {}
	for i in spend:
		it.lvl = maxi(it.lvl, items[i].lvl)
		dead[i] = true
	_drop_items(dead)
	save_game()
	return it


## Que saldria de "fusionar todo", sin cambiar nada: {made: [piezas], cost, used, leveled}
func fuse_all_plan() -> Dictionary:
	var arr: Array = items.duplicate(true)
	var res := _fuse_pool(arr, gold)
	res["items"] = res.made.map(func(i): return arr[i])
	return res


## Fusiona todas las repetidas de la mochila. Devuelve las piezas nuevas.
func fuse_all() -> Array:
	var res := _fuse_pool(items, gold)
	gold -= res.cost
	var out: Array = res.made.map(func(i): return items[i])
	for it in out:
		Data.give_set(it)
	goal.track("fuse", out.size())
	_drop_items(res.dead)
	save_game()
	return out


## Trabaja sobre arr con indices, asi el plan y la fusion real siguen exactamente los mismos pasos.
func _fuse_pool(arr: Array, budget: int) -> Dictionary:
	var dead := {}
	var made: Array = []
	var cost := 0
	var used := 0
	var leveled := 0
	for r in range(3):
		var groups := {}
		for i in range(arr.size()):
			if arr[i].r == r and not dead.has(i) and not is_equipped(i):
				if not groups.has(arr[i].type):
					groups[arr[i].type] = []
				groups[arr[i].type].append(i)
		for t in groups:
			var g: Array = groups[t]
			g.sort_custom(func(a, b): return arr[a].lvl < arr[b].lvl)
			while g.size() >= Data.FUSE_N and cost + Data.FUSE_COST[r] <= budget:
				cost += Data.FUSE_COST[r]
				var group: Array = g.slice(0, Data.FUSE_N)
				g = g.slice(Data.FUSE_N)
				var keep: int = group.pop_back()
				for i in group + [keep]:
					if made.has(i):
						made.erase(i)
					else:
						used += 1
						leveled += int(arr[i].lvl > 1)
				for i in group:
					dead[i] = true
				arr[keep].r += 1
				made.append(keep)
	return {"dead": dead, "made": made, "cost": cost, "used": used, "leveled": leveled}


## Quita varias piezas y corrige los indices de lo equipado.
func _drop_items(dead: Dictionary) -> void:
	var left: Array = []
	var where := {}
	for i in range(items.size()):
		if not dead.has(i):
			where[i] = left.size()
			left.append(items[i])
	items = left
	for s in equipped.keys():
		equipped[s] = where.get(equipped[s], -1)


# ------------------------------------------------------------------ COFRES

## Compra y abre un cofre. Devuelve {} si falta oro.
func buy_chest(id: String) -> Dictionary:
	var ch := chest_def(id)
	if ch.is_empty() or gold < ch.cost:
		return {}
	gold -= ch.cost
	var res := _open_chest(ch, ch.odds)
	save_game()
	return res


## Compra x5 con probabilidades algo mejores. Devuelve [] si falta oro.
func buy_chest_pack(id: String) -> Array:
	var ch := chest_def(id)
	if ch.is_empty() or gold < ch.cost * Data.PACK_SIZE:
		return []
	gold -= ch.cost * Data.PACK_SIZE
	var out: Array = []
	for i in range(Data.PACK_SIZE):
		out.append(_open_chest(ch, Data.pack_odds(ch.odds)))
	save_game()
	return out


func chest_def(id: String) -> Dictionary:
	for c in Data.CHESTS:
		if c.id == id:
			return c
	return {}


func _open_chest(ch: Dictionary, odds: Array) -> Dictionary:
	var cnt: int = int(pity.get(ch.id, 0)) + 1
	var forced: bool = ch.pity > 0 and cnt >= ch.pity
	var it := Data.random_item(odds, ch.pity_min if forced else 0, hero)
	if ch.pity > 0:
		pity[ch.id] = 0 if it.r >= ch.pity_min else cnt
	add_item(it)
	goal.track("chest")
	return {"item": it, "forced": forced and it.r == ch.pity_min}


## Cofre de regalo (premio diario, logros). Devuelve la pieza.
func open_free_chest(id: String) -> Dictionary:
	var ch := chest_def(id)
	var it := Data.random_item(ch.odds, 0, hero)
	add_item(it)
	goal.track("chest")
	return it


# ------------------------------------------------------------------ MASCOTAS

## Nivel maximo: 5 y 5 mas por cada repetida.
func pet_cap(id: String) -> int:
	return 5 + 5 * int(pets[id].dup)


func pet_cost(id: String) -> int:
	return Data.pet_cost(id, pets[id].lvl)


func buy_egg() -> bool:
	if gold < Data.EGG_COST:
		return false
	gold -= Data.EGG_COST
	eggs += 1
	save_game()
	return true


## Abre un huevo. Devuelve {id, new, gold} o {} si no hay.
func hatch() -> Dictionary:
	if eggs <= 0:
		return {}
	eggs -= 1
	egg_pity += 1
	var r := Data.roll_odds(Data.EGG_ODDS, 2 if egg_pity >= Data.EGG_PITY else 0)
	if r >= 2:
		egg_pity = 0
	var ids: Array = Data.PETS.keys().filter(func(k): return Data.PETS[k].r == r)
	var id: String = ids[randi() % ids.size()]
	var out := {"id": id, "new": not pets.has(id), "gold": 0}
	if out.new:
		pets[id] = {"lvl": 1, "dup": 0}
		if pet == "":
			pet = id
	elif pets[id].dup < Data.PET_MAX_DUP:
		pets[id].dup += 1
	else:
		out.gold = Data.EGG_COST / 2
		gold += out.gold
	save_game()
	return out


func pet_up(id: String) -> bool:
	if not pets.has(id) or pets[id].lvl >= pet_cap(id) or gold < pet_cost(id):
		return false
	gold -= pet_cost(id)
	pets[id].lvl += 1
	save_game()
	return true


# ------------------------------------------------------------------ CONJUNTOS

## Piezas puestas de cada conjunto: {id: cuantas}. swap = pieza que se prueba sin equiparla.
func set_counts(swap = null) -> Dictionary:
	var out := {}
	for s in Data.SLOTS:
		var it = equipped_item(s)
		if swap != null and Data.ITEMS[swap.type].slot == s:
			it = swap
		if it != null and it.has("set"):
			out[it.set] = int(out.get(it.set, 0)) + 1
	return out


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
	if e.free <= 0 or e.pts[stat] >= Data.POINT_MAX:
		return false
	e.free -= 1
	e.pts[stat] += 1
	save_game()
	return true


## Reparte varios puntos de una vez: {atributo: cuantos}.
func spend_points(add: Dictionary) -> bool:
	var e := hdata()
	var n := 0
	for k in add:
		n += int(add[k])
		if e.pts[k] + int(add[k]) > Data.POINT_MAX:
			return false
	if n <= 0 or n > e.free:
		return false
	e.free -= n
	for k in add:
		e.pts[k] += int(add[k])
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


func rank_of(c: String) -> int:
	return int(ranks.get(c, 1))


## Rango al que aspira la prueba de esa rama: 1 si aun no elegiste, el siguiente si es la tuya.
## Devuelve 0 si no hay prueba: rango maximo u otra rama (la eleccion es definitiva).
func trial_rank(id: String) -> int:
	if not Data.TRIALS.has(id):
		return 0
	if hero == Data.NOVICE:
		return 1
	if id != hero or rank_of(id) >= Data.MAX_RANK:
		return 0
	return rank_of(id) + 1


## Oro que se cobra al ganar la prueba.
func trial_cost(id: String) -> int:
	var r := trial_rank(id)
	if r <= 1:
		return Data.ASCEND_COST
	return Data.trial_info(id, r).gold


## Puede entrar a la prueba: solo hace falta el oro.
func can_trial(id: String) -> bool:
	var r := trial_rank(id)
	if r == 0 or gold < trial_cost(id):
		return false
	return true


## Guardian vencido: se paga el oro y se gana la rama o el rango.
func complete_trial(id: String) -> void:
	var r := trial_rank(id)
	if r == 0:
		return
	gold = maxi(0, gold - trial_cost(id))
	hero = id
	ranks = {id: r}
	ensure_weapon()
	save_game()


## Estadisticas del heroe: base + rama y rango + puntos + equipo.
## Con otra rama, rango o reparto de atributos se calcula como quedaria (para comparar).
func hero_stats(id := "", rank := 0, pts = null) -> Dictionary:
	if id == "":
		id = hero
	if rank <= 0:
		rank = rank_of(id)
	var st: Dictionary = Data.BASE_STATS.duplicate()
	var h: Dictionary = Data.HEROES[id]
	for k in h.bonus.keys():
		st[k] += h.bonus[k]
	for k in h.growth.keys():
		st[k] += h.growth[k] * (rank - 1)
	var e := hdata(id)
	var at := Data.attr_stats(id, e.pts if pts == null else pts)
	for k in at:
		st[k] += at[k] * Data.affinity(id, k)
	for s in Data.SLOTS:
		var it = equipped_item(s)
		if it == null:
			continue
		var ist := Data.item_stats(it)
		for k in ist.keys():
			# el arma de otra rama no cuenta al comparar ramas: se usaria la propia equivalente
			st[k] += ist[k] * Data.affinity(id, k)
	# conjuntos y mascota
	var hpp := 0.0
	var extra: Array = []
	var sets := set_counts()
	for k in sets:
		if sets[k] >= 2:
			extra.append(Data.SETS[k].b2)
		if sets[k] >= 4:
			extra.append(Data.SETS[k].b4)
	if pets.has(pet):
		extra.append(Data.pet_perk(pet, pets[pet].lvl))
	for b in extra:
		for k in b:
			if k == "hpp":
				hpp += b[k]
			elif st.has(k):
				st[k] += b[k]
	st["hp"] *= 1.0 + hpp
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


## Cuantas piezas puestas tienen las 5 estrellas.
func full_stars() -> int:
	var n := 0
	for s in Data.SLOTS:
		var it = equipped_item(s)
		if it != null and Data.stars(it) >= Data.MAX_STARS:
			n += 1
	return n


func body_rarity() -> int:
	var r := 0
	for s in Data.SLOTS:
		if s == "arma":
			continue
		var it = equipped_item(s)
		if it != null:
			r = maxi(r, it.r)
	return r
