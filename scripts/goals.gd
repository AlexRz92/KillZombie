extends RefCounted
## Misiones del dia, logros y premio por entrar. Todo es del personaje activo y se guarda con el.
## El dia cambia a medianoche segun el reloj del telefono; atrasar el reloj no regala nada.

const Data = preload("res://scripts/data.gd")

const DAILY_N := 4
## key = contador que la hace avanzar (ver track)
const DAILY := {
	"play": {"text": "Juega 2 partidas", "key": "games", "n": 2, "icon": "i_sword"},
	"kill": {"text": "Elimina 600 enemigos", "key": "kills", "n": 600, "icon": "u_skull"},
	"wave": {"text": "Supera 20 oleadas", "key": "waves", "n": 20, "icon": "s_barrier"},
	"boss": {"text": "Derrota a 4 jefes", "key": "bosses", "n": 4, "icon": "u_crown"},
	"evolve": {"text": "Evoluciona 1 poder", "key": "evolve", "n": 1, "icon": "e_meteor"},
	"chest": {"text": "Abre 2 cofres", "key": "chest", "n": 2, "icon": "chest_2"},
	"upgrade": {"text": "Mejora tu equipo 4 veces", "key": "upgrade", "n": 4, "icon": "i_hammer"},
	"fuse": {"text": "Fusiona 1 pieza", "key": "fuse", "n": 1, "icon": "u_fuse"},
	"mission": {"text": "Cumple 2 misiones en los mapas", "key": "missions", "n": 2, "icon": "u_quest"},
	"run": {"text": "Completa 1 reto", "key": "challenges", "n": 1, "icon": "u_danger"},
	"win": {"text": "Gana 1 partida", "key": "wins", "n": 1, "icon": "u_trophy"},
}
const DAILY_GOLD := 250
const BONUS := {"chest": "silver", "eggs": 1}

const LOGIN := [
	{"gold": 400}, {"chest": "wood"}, {"gold": 800}, {"chest": "silver"}, {"gold": 1500}, {"eggs": 1}, {"chest": "gold", "gold": 1500},
]

## Logros con cuatro escalones. key = contador; los que empiezan por "=" se leen de la partida guardada.
const ACH := {
	"kills": {"name": "Exterminador", "text": "Elimina %s enemigos", "key": "kills", "n": [1000, 5000, 20000, 100000], "icon": "u_skull"},
	"bosses": {"name": "Cazajefes", "text": "Derrota a %s jefes", "key": "bosses", "n": [5, 25, 100, 400], "icon": "u_crown"},
	"wins": {"name": "Invicto", "text": "Gana %s partidas", "one": "Gana 1 partida", "key": "wins", "n": [1, 5, 20, 75], "icon": "u_trophy"},
	"stars": {"name": "Conquistador", "text": "Consigue %s estrellas en el mapa", "key": "=stars", "n": [2, 5, 9, 12], "icon": "u_star"},
	"endless": {"name": "Sin límites", "text": "Llega a la oleada %s en Sin Fin", "key": "=endless", "n": [15, 25, 35, 50], "icon": "u_endless"},
	"evolve": {"name": "Maestro de poderes", "text": "Evoluciona %s poderes", "one": "Evoluciona 1 poder", "key": "evolve", "n": [1, 15, 60, 200], "icon": "e_meteor"},
	"fuse": {"name": "Herrero", "text": "Fusiona %s piezas", "key": "fuse", "n": [3, 20, 80, 250], "icon": "u_fuse"},
	"chest": {"name": "Buscatesoros", "text": "Abre %s cofres", "key": "chest", "n": [10, 50, 200, 600], "icon": "chest_3"},
	"pets": {"name": "Amigo fiel", "text": "Consigue %s mascotas distintas", "one": "Consigue 1 mascota", "key": "=pets", "n": [1, 3, 5, 6], "icon": "u_paw"},
	"missions": {"name": "Héroe del pueblo", "text": "Cumple %s misiones en los mapas", "one": "Cumple 1 misión en un mapa", "key": "missions", "n": [1, 9, 30, 100], "icon": "u_quest"},
	"challenges": {"name": "Retador", "text": "Completa %s retos", "one": "Completa 1 reto", "key": "challenges", "n": [1, 5, 20, 60], "icon": "u_danger"},
	"secrets": {"name": "Explorador", "text": "Encuentra %s cámaras secretas", "one": "Encuentra 1 cámara secreta", "key": "secrets", "n": [1, 5, 20, 60], "icon": "chest_3"},
	"level": {"name": "Leyenda", "text": "Lleva a tu héroe al nivel %s", "key": "=level", "n": [10, 20, 35, 50], "icon": "u_star"},
}
const ACH_REWARD := [{"gold": 400}, {"gold": 1000, "eggs": 1}, {"gold": 3000, "chest": "gold"}, {"gold": 8000, "eggs": 3}]

var s                        # Save
var test_day := -1           # solo para pruebas


func _init(save) -> void:
	s = save


static func blank() -> Dictionary:
	return {"day": 0, "login": 0, "login_day": 0, "daily": [], "bonus": false, "stats": {}, "ach": {}, "runs": {}}


## Lee lo guardado sin fiarse de su forma.
static func read(d: Variant) -> Dictionary:
	var g := blank()
	if typeof(d) != TYPE_DICTIONARY:
		return g
	for k in ["day", "login", "login_day"]:
		g[k] = maxi(0, int(d.get(k, 0)))
	g.bonus = bool(d.get("bonus", false))
	if typeof(d.get("daily")) == TYPE_ARRAY:
		for q in d.daily:
			if typeof(q) == TYPE_DICTIONARY and DAILY.has(str(q.get("id", ""))):
				g.daily.append({"id": str(q.id), "p": maxi(0, int(q.get("p", 0))), "got": bool(q.get("got", false))})
	for k in ["stats", "ach", "runs"]:
		if typeof(d.get(k)) == TYPE_DICTIONARY:
			for i in d[k]:
				g[k][str(i)] = maxi(0, int(d[k][i]))
	return g


func today() -> int:
	if test_day >= 0:
		return test_day
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0))
	return int((Time.get_unix_time_from_system() + bias * 60) / 86400.0)


## Horas que faltan para el cambio de dia.
func hours_left() -> int:
	var t := Time.get_time_dict_from_system()
	return 24 - int(t.hour)


## Reparte misiones nuevas si cambio el dia. Devuelve true si hubo cambio.
func sync() -> bool:
	var d := today()
	if d <= int(s.goals.day) and not s.goals.daily.is_empty():
		return false
	s.goals.day = maxi(d, int(s.goals.day))
	s.goals.bonus = false
	s.goals.daily = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([d, s.slot])
	var ids: Array = DAILY.keys()
	# ganar una partida solo sale si ya se ha ganado alguna
	if stars() == 0:
		ids.erase("win")
	ids.erase("play")
	var pick: Array = ["play"]
	while pick.size() < DAILY_N:
		var id: String = ids[rng.randi() % ids.size()]
		ids.erase(id)
		pick.append(id)
	for id in pick:
		s.goals.daily.append({"id": id, "p": 0, "got": false})
	return true


func stars() -> int:
	var n := 0
	for c in s.cleared:
		n += int(c)
	return n


func track(key: String, n := 1) -> void:
	if n <= 0:
		return
	sync()
	s.goals.stats[key] = int(s.goals.stats.get(key, 0)) + n
	for q in s.goals.daily:
		if DAILY[q.id].key == key:
			q.p = mini(DAILY[q.id].n, int(q.p) + n)


func value(key: String) -> int:
	match key:
		"=stars": return stars()
		"=endless": return s.endless.max()
		"=pets": return s.pets.size()
		"=level": return s.progress.lvl
	return int(s.goals.stats.get(key, 0))


# ------------------------------------------------------------------ QUE SE PUEDE COBRAR

func login_ready() -> bool:
	return today() > int(s.goals.login_day)


func daily_done(i: int) -> bool:
	var q: Dictionary = s.goals.daily[i]
	return int(q.p) >= int(DAILY[q.id].n)


func bonus_ready() -> bool:
	return not s.goals.bonus and s.goals.daily.size() > 0 and s.goals.daily.all(func(q): return q.got)


func ach_tier(id: String) -> int:
	return clampi(int(s.goals.ach.get(id, 0)), 0, 4)


func ach_ready(id: String) -> bool:
	var tr := ach_tier(id)
	return tr < 4 and value(ACH[id].key) >= ACH[id].n[tr]


func daily_ready() -> int:
	var n := int(bonus_ready())
	for i in range(s.goals.daily.size()):
		n += int(daily_done(i) and not s.goals.daily[i].got)
	return n


func ach_ready_n() -> int:
	var n := 0
	for id in ACH:
		n += int(ach_ready(id))
	return n


func ready_n() -> int:
	return daily_ready() + ach_ready_n() + int(login_ready())


# ------------------------------------------------------------------ COBRAR
# Todas devuelven lo entregado: {gold, eggs, item} o {} si no tocaba.

func daily_gold() -> int:
	return int(DAILY_GOLD * (1.0 + 0.25 * stars()))


func claim_daily(i: int) -> Dictionary:
	if not daily_done(i) or s.goals.daily[i].got:
		return {}
	s.goals.daily[i].got = true
	return _give({"gold": daily_gold()})


func claim_bonus() -> Dictionary:
	if not bonus_ready():
		return {}
	s.goals.bonus = true
	return _give(BONUS)


## Premio del reto superado. {} si ya se habia cobrado en este periodo.
func claim_run(k: String, stamp: int, r: Dictionary) -> Dictionary:
	if int(s.goals.runs.get(k, -1)) == stamp:
		return {}
	s.goals.runs[k] = stamp
	track("challenges", 1)
	return _give(r)


func claim_login() -> Dictionary:
	if not login_ready():
		return {}
	var r: Dictionary = LOGIN[int(s.goals.login) % LOGIN.size()]
	s.goals.login = int(s.goals.login) + 1
	s.goals.login_day = today()
	return _give(r)


func claim_ach(id: String) -> Dictionary:
	if not ach_ready(id):
		return {}
	var tr := ach_tier(id)
	s.goals.ach[id] = tr + 1
	return _give(ACH_REWARD[tr])


func _give(r: Dictionary) -> Dictionary:
	var out := {"gold": int(r.get("gold", 0)), "eggs": int(r.get("eggs", 0))}
	s.gold += out.gold
	s.eggs += out.eggs
	if r.has("chest"):
		out["chest"] = r.chest
		out["item"] = s.open_free_chest(r.chest)
	s.save_game()
	return out
