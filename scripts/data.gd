extends RefCounted
## Datos fijos del juego: rarezas, equipo, habilidades, enemigos y jefes.

const SPR := "res://assets/sprites/"

const RARITY := [
	{"name": "Común", "color": Color("#b8c2cc"), "mult": 1.0},
	{"name": "Raro", "color": Color("#4ab8ff"), "mult": 1.7},
	{"name": "Épico", "color": Color("#c05aff"), "mult": 2.8},
	{"name": "Legendario", "color": Color("#ffb02a"), "mult": 4.5},
]

const SLOTS := ["arma", "casco", "armadura", "guantes", "botas", "anillo"]
const SLOT_NAMES := {"arma": "Arma", "casco": "Casco", "armadura": "Armadura", "guantes": "Guantes", "botas": "Botas", "anillo": "Anillo"}

# stats: atk, hp, def, crit (prob.), spd (multiplicador extra), cdr (reduccion enfriamiento), atkp (% ataque)
const ITEMS := {
	"espada": {"slot": "arma", "name": "Espada", "icon": "i_sword", "held": "w_sword", "stats": {"atk": 10.0},
		"desc": "Corte en arco equilibrado"},
	"martillo": {"slot": "arma", "name": "Martillo", "icon": "i_hammer", "held": "w_hammer", "stats": {"atk": 14.0},
		"desc": "Golpe circular lento que empuja"},
	"lanza": {"slot": "arma", "name": "Lanza", "icon": "i_spear", "held": "w_spear", "stats": {"atk": 9.0},
		"desc": "Estocada rápida de largo alcance"},
	"casco": {"slot": "casco", "name": "Casco", "icon": "i_helmet", "stats": {"hp": 30.0, "def": 1.0}},
	"armadura": {"slot": "armadura", "name": "Armadura", "icon": "i_armor", "stats": {"hp": 55.0, "def": 2.0}},
	"guantes": {"slot": "guantes", "name": "Guantes", "icon": "i_gloves", "stats": {"atk": 4.0, "crit": 0.03}},
	"botas": {"slot": "botas", "name": "Botas", "icon": "i_boots", "stats": {"hp": 15.0, "spd": 0.05}},
	"anillo": {"slot": "anillo", "name": "Anillo", "icon": "i_ring", "stats": {"atkp": 0.05, "cdr": 0.03}},
}

const STAT_NAMES := {"atk": "Ataque", "hp": "Vida", "def": "Defensa", "crit": "Crítico", "spd": "Velocidad", "cdr": "Enfriamiento", "atkp": "Ataque %"}

# Estilos del arma principal: angulo del arco (grados), alcance, enfriamiento, empuje
const WEAPON_STYLE := {
	"espada": {"arc": 130.0, "range": 92.0, "cd": 0.85, "kb": 220.0, "mult": 1.0},
	"martillo": {"arc": 360.0, "range": 82.0, "cd": 1.25, "kb": 380.0, "mult": 1.35},
	"lanza": {"arc": 45.0, "range": 140.0, "cd": 0.6, "kb": 150.0, "mult": 0.9},
}

const MAX_SKILL := 5

const SKILLS := {
	"slash": {"name": "Golpe del arma", "icon": "s_slash", "type": "weapon", "color": Color("#ffffff"),
		"desc": ["Golpeas con tu arma", "+30% daño del golpe", "Golpeas también hacia atrás", "+30% daño y alcance", "Golpe doble devastador"]},
	"kunai": {"name": "Kunais", "icon": "s_kunai", "type": "weapon", "color": Color("#cfd8e6"),
		"desc": ["Lanza un kunai al zombi más cercano", "+1 kunai", "Atraviesan 1 zombi más", "+1 kunai y más daño", "+2 kunais"]},
	"fire": {"name": "Espadas de fuego", "icon": "s_fire", "type": "weapon", "color": Color("#ff8a2a"),
		"desc": ["2 espadas giran a tu alrededor", "+1 espada", "Giran más rápido y lejos", "+1 espada y más daño", "+2 espadas"]},
	"bolt": {"name": "Rayo", "icon": "s_bolt", "type": "weapon", "color": Color("#fff36a"),
		"desc": ["Un rayo salta entre 3 zombis", "Salta a 2 zombis más", "+40% daño", "Cae más seguido", "Doble rayo"]},
	"frost": {"name": "Nova de hielo", "icon": "s_frost", "type": "weapon", "color": Color("#7ad8ff"),
		"desc": ["Onda que daña y congela", "Onda más grande", "+40% daño", "Congela más tiempo", "Onda gigante"]},
	"meteor": {"name": "Meteoros", "icon": "s_meteor", "type": "weapon", "color": Color("#ff5a1a"),
		"desc": ["Cae un meteoro sobre los zombis", "+1 meteoro", "Explosión más grande", "+1 meteoro y más daño", "Lluvia de meteoros"]},
	"boomerang": {"name": "Bumerán", "icon": "s_boomerang", "type": "weapon", "color": Color("#e8a23a"),
		"desc": ["Lanza un bumerán que vuelve", "+1 bumerán", "Más grande y rápido", "+1 bumerán y más daño", "+1 bumerán"]},
	"aura": {"name": "Aura sagrada", "icon": "s_aura", "type": "weapon", "color": Color("#ffe57a"),
		"desc": ["Daña a los zombis cercanos", "Aura más grande", "+40% daño", "Aura más grande", "Daña el doble de rápido"]},
	"heart": {"name": "Corazón", "icon": "s_heart", "type": "passive", "color": Color("#ff4a5a"),
		"desc": ["+20% vida máxima y curación"]},
	"boots": {"name": "Botas aladas", "icon": "i_boots", "type": "passive", "color": Color("#c27a3a"),
		"desc": ["+10% velocidad"]},
	"magnet": {"name": "Imán", "icon": "s_magnet", "type": "passive", "color": Color("#e04a4a"),
		"desc": ["+40% alcance para recoger gemas"]},
	"fury": {"name": "Furia", "icon": "s_fury", "type": "passive", "color": Color("#ff5a2a"),
		"desc": ["+12% daño de todo"]},
	"shield": {"name": "Escudo", "icon": "s_shield", "type": "passive", "color": Color("#3a8fe0"),
		"desc": ["+3 defensa"]},
	"clock": {"name": "Reloj", "icon": "s_clock", "type": "passive", "color": Color("#f5c542"),
		"desc": ["-8% enfriamiento de todo"]},
	"clover": {"name": "Trébol", "icon": "s_clover", "type": "passive", "color": Color("#4ad06a"),
		"desc": ["+7% probabilidad de crítico"]},
}

const ENEMIES := {
	"normal": {"tex": "z_normal", "hp": 20.0, "speed": 58.0, "r": 16.0, "dmg": 8.0, "xp": 1, "scale": 0.5},
	"runner": {"tex": "z_runner", "hp": 12.0, "speed": 105.0, "r": 14.0, "dmg": 6.0, "xp": 1, "scale": 0.48},
	"brute": {"tex": "z_brute", "hp": 110.0, "speed": 40.0, "r": 26.0, "dmg": 16.0, "xp": 5, "scale": 0.6},
	"spitter": {"tex": "z_spitter", "hp": 26.0, "speed": 50.0, "r": 16.0, "dmg": 7.0, "xp": 3, "scale": 0.5},
	"bomber": {"tex": "z_bomber", "hp": 30.0, "speed": 72.0, "r": 18.0, "dmg": 22.0, "xp": 3, "scale": 0.5},
}

const BOSSES := [
	{"id": "king", "name": "Rey Zombi", "tex": "boss_king", "hp": 2600.0, "speed": 52.0, "r": 46.0, "dmg": 22.0, "scale": 0.62},
	{"id": "necro", "name": "Nigromante", "tex": "boss_necro", "hp": 3600.0, "speed": 46.0, "r": 40.0, "dmg": 20.0, "scale": 0.62},
	{"id": "abom", "name": "Abominación", "tex": "boss_abom", "hp": 5200.0, "speed": 48.0, "r": 52.0, "dmg": 28.0, "scale": 0.64},
]

const BOSS_TIMES := [120.0, 240.0, 360.0, 480.0]
const WIN_TIME := 600.0


static func item_stats(item: Dictionary) -> Dictionary:
	var base: Dictionary = ITEMS[item.type].stats
	var m: float = RARITY[item.r].mult * (1.0 + 0.15 * (item.lvl - 1))
	var out := {}
	for k in base.keys():
		out[k] = base[k] * m
	return out


static func upgrade_cost(item: Dictionary) -> int:
	return int(25.0 * pow(item.lvl, 1.35) * (1 + item.r))


static func max_level(item: Dictionary) -> int:
	return 10 + 10 * item.r


static func sell_value(item: Dictionary) -> int:
	return int(15 * (1 + item.r * 2) * item.lvl)


static func fmt_stat(k: String, v: float) -> String:
	if k in ["crit", "spd", "cdr", "atkp"]:
		return "+%d%% %s" % [int(round(v * 100.0)), STAT_NAMES[k]]
	return "+%d %s" % [int(round(v)), STAT_NAMES[k]]


static func roll_rarity(luck: float = 0.0) -> int:
	var x := randf()
	if x < 0.03 + luck * 0.5:
		return 3
	if x < 0.13 + luck:
		return 2
	if x < 0.43 + luck:
		return 1
	return 0


static func random_item(luck: float = 0.0) -> Dictionary:
	var types := ITEMS.keys()
	return {"type": types[randi() % types.size()], "r": roll_rarity(luck), "lvl": 1}
