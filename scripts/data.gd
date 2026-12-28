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
	"espada": {"slot": "arma", "name": "Espada", "icon": "i_sword", "stats": {"atk": 10.0, "crit": 0.02}},
	"martillo": {"slot": "arma", "name": "Martillo", "icon": "i_hammer", "stats": {"atk": 13.0}},
	"lanza": {"slot": "arma", "name": "Lanza", "icon": "i_spear", "stats": {"atk": 9.0, "spd": 0.04}},
	"casco": {"slot": "casco", "name": "Casco", "icon": "i_helmet", "stats": {"hp": 30.0, "def": 1.0}},
	"armadura": {"slot": "armadura", "name": "Armadura", "icon": "i_armor", "stats": {"hp": 55.0, "def": 2.0}},
	"guantes": {"slot": "guantes", "name": "Guantes", "icon": "i_gloves", "stats": {"atk": 4.0, "crit": 0.03}},
	"botas": {"slot": "botas", "name": "Botas", "icon": "i_boots", "stats": {"hp": 15.0, "spd": 0.05}},
	"anillo": {"slot": "anillo", "name": "Anillo", "icon": "i_ring", "stats": {"atkp": 0.05, "cdr": 0.03}},
}

const STAT_NAMES := {"atk": "Ataque", "hp": "Vida", "def": "Defensa", "crit": "Crítico", "spd": "Velocidad", "cdr": "Enfriamiento", "atkp": "Ataque %"}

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

# ------------------------------------------------------------------ HEROE Y RAMAS DE ASCENSO (3D)
# Hay un solo heroe: empieza como "novato" y asciende a una de las ramas de CLASS_ORDER.
# bonus = estadisticas al ascender (rango 1). growth = lo que suma cada rango extra.
# style.type: melee (arco de corte) o ranged (proyectil). Unidades del mundo: el heroe mide ~2.5
const BASE_STATS := {"atk": 10.0, "hp": 100.0, "def": 0.0, "crit": 0.05, "spd": 0.0, "cdr": 0.0, "atkp": 0.0}
const NOVICE := "novato"
const ASCEND_COST := 500     # primer ascenso
const CHANGE_COST := 1000    # cambiar de rama (cada rama conserva su rango)
const MAX_RANK := 5
const RANK_COST := 400       # se multiplica por el rango actual

const HEROES := {
	"novato": {"name": "Aventurero", "model": "Knight", "color": Color("#9aa6b8"),
		"hide": ["Helmet", "HelmetVisor", "Cape"], "weapon_r": "items/sword_1handed.gltf",
		"bonus": {"hp": 15.0}, "growth": {}, "desc": "Sin rama todavía. ¡Asciende!",
		"style": {"type": "melee", "arc": 130.0, "range": 3.2, "cd": 0.85, "kb": 6.0, "mult": 0.95, "anim": "Melee_1H_Attack_Slice_Horizontal", "fx": Color(1, 1, 1)}},
	"knight": {"name": "Guerrero", "model": "Knight", "color": Color("#4a8fe0"),
		"weapon_r": "items/sword_1handed.gltf", "weapon_l": "items/shield_badge_color.gltf",
		"bonus": {"hp": 60.0, "def": 5.0, "atk": 2.0}, "growth": {"hp": 20.0, "def": 1.5, "atk": 1.0},
		"desc": "Espada y escudo. El más resistente en defensa.",
		"style": {"type": "melee", "arc": 150.0, "range": 3.4, "cd": 0.8, "kb": 7.0, "mult": 1.0, "anim": "Melee_1H_Attack_Slice_Horizontal", "fx": Color(1, 1, 1)}},
	"barbarian": {"name": "Bárbaro", "model": "Barbarian", "color": Color("#e0703a"),
		"weapon_r": "items/axe_2handed.gltf",
		"bonus": {"hp": 100.0, "atkp": 0.12}, "growth": {"hp": 30.0, "atkp": 0.04},
		"desc": "Hacha gigante, golpe giratorio. Mucha vida.",
		"style": {"type": "melee", "arc": 360.0, "range": 3.3, "cd": 1.15, "kb": 10.0, "mult": 1.4, "anim": "Melee_2H_Attack_Spin", "fx": Color(1.0, 0.7, 0.4)}},
	"rogue": {"name": "Dagas", "model": "Rogue", "color": Color("#4ac25a"),
		"weapon_r": "items/dagger.gltf", "weapon_l": "items/dagger.gltf",
		"bonus": {"spd": 0.15, "crit": 0.12, "atk": 1.0}, "growth": {"spd": 0.02, "crit": 0.03, "atk": 1.0},
		"desc": "Dos dagas. Velocidad y críticos.",
		"style": {"type": "melee", "arc": 110.0, "range": 2.9, "cd": 0.42, "kb": 4.0, "mult": 0.72, "anim": "Melee_Dualwield_Attack_Slice", "fx": Color(0.7, 1.0, 0.7)}},
	"mage": {"name": "Mago", "model": "Mage", "color": Color("#b05ae0"),
		"weapon_r": "items/staff.gltf",
		"bonus": {"atkp": 0.30, "cdr": 0.10}, "growth": {"atkp": 0.08, "cdr": 0.02},
		"desc": "Orbes mágicos a distancia. Gran daño.",
		"style": {"type": "ranged", "proj": "orb", "range": 11.0, "cd": 0.7, "speed": 13.0, "pierce": 1, "mult": 1.15, "anim": "Ranged_Magic_Shoot", "fx": Color(0.8, 0.5, 1.0)}},
	"ranger": {"name": "Arquero", "model": "Ranger", "color": Color("#e0c03a"),
		"weapon_l": "items/bow_withString.gltf",
		"bonus": {"crit": 0.18, "atk": 2.0, "spd": 0.05}, "growth": {"crit": 0.03, "atk": 2.0},
		"desc": "Flechas a distancia que atraviesan zombis.",
		"style": {"type": "ranged", "proj": "arrow", "range": 13.0, "cd": 0.6, "speed": 22.0, "pierce": 3, "mult": 0.9, "anim": "Ranged_Bow_Release", "fx": Color(1.0, 0.95, 0.6)}},
}
const CLASS_ORDER := ["knight", "barbarian", "rogue", "mage", "ranger"]

# ------------------------------------------------------------------ COFRES
const CHEST_COST := 300
const CHEST_PACK := 5
const CHEST_LUCK := 0.04
const CHEST_PACK_LUCK := 0.08   # comprando x5: algo mas de epicos y legendarios


## Definicion del modelo 3D del heroe para Models.character().
static func hero_model(id: String) -> Dictionary:
	var h: Dictionary = HEROES[id]
	return {"model": h.model, "hide": h.get("hide", []), "weapon_r": h.get("weapon_r", ""), "weapon_l": h.get("weapon_l", "")}


# modelos de enemigos
const MODELS := {
	"zA": {"model": "Barbarian", "tex": "zombie_barbarian", "hide": ["BearHat"]},
	"zB": {"model": "Engineer", "tex": "zombie_engineer", "hide": ["Backpack"]},
	"zC": {"model": "Druid", "tex": "zombie_druid", "hide": ["Backpack"]},
	"zD": {"model": "Knight", "tex": "zombie_knight", "hide": ["HelmetVisor", "Cape"]},
	"zRun": {"model": "Rogue", "tex": "zombie_rogue", "hide": []},
	"skel": {"model": "Skeleton_Minion", "weapon_r": "skel/Skeleton_Blade.gltf"},
	"warrior": {"model": "Skeleton_Warrior", "scale": 1.35, "weapon_r": "skel/Skeleton_Axe.gltf", "weapon_l": "skel/Skeleton_Shield_Small_A.gltf"},
	"smage": {"model": "Skeleton_Mage", "weapon_r": "skel/Skeleton_Staff.gltf"},
	"bomber": {"model": "Engineer", "tex": "zombie_bomber", "scale": 1.2, "hide": []},
	"king": {"model": "Barbarian_Large", "rig": "L", "tex": "zombie_king", "scale": 1.05, "weapon_r": "skel/Skeleton_Mace_Large.gltf"},
	"necro": {"model": "Necromancer", "scale": 1.9, "weapon_r": "weapons/staff_B.gltf"},
	"golem": {"model": "Skeleton_Golem", "rig": "L", "scale": 1.05, "weapon_r": "skel/Skeleton_Golem_Axe.gltf"},
}

const ENEMIES := {
	"normal": {"models": ["zA", "zB", "zC", "zD"], "hp": 20.0, "speed": 1.7, "r": 0.7, "dmg": 8.0, "xp": 1,
		"walk": "Skeletons_Walking", "wspeed": 1.0, "attack": "Melee_Unarmed_Attack_Punch_A"},
	"runner": {"models": ["zRun"], "hp": 12.0, "speed": 3.4, "r": 0.6, "dmg": 6.0, "xp": 1,
		"walk": "Running_A", "wspeed": 1.0, "attack": "Melee_Unarmed_Attack_Punch_A"},
	"skeleton": {"models": ["skel"], "hp": 16.0, "speed": 2.5, "r": 0.65, "dmg": 7.0, "xp": 2,
		"walk": "Running_B", "wspeed": 0.9, "attack": "Melee_1H_Attack_Chop"},
	"brute": {"models": ["warrior"], "hp": 110.0, "speed": 1.25, "r": 1.0, "dmg": 16.0, "xp": 5,
		"walk": "Walking_A", "wspeed": 0.8, "attack": "Melee_1H_Attack_Chop"},
	"spitter": {"models": ["smage"], "hp": 26.0, "speed": 1.5, "r": 0.7, "dmg": 7.0, "xp": 3,
		"walk": "Walking_B", "wspeed": 1.0, "attack": "Ranged_Magic_Shoot"},
	"bomber": {"models": ["bomber"], "hp": 30.0, "speed": 2.2, "r": 0.8, "dmg": 22.0, "xp": 3,
		"walk": "Running_A", "wspeed": 0.8, "attack": "Melee_Unarmed_Attack_Punch_A"},
}

const BOSSES := [
	{"id": "king", "name": "Rey Zombi", "model": "king", "hp": 2600.0, "speed": 1.6, "r": 1.7, "dmg": 22.0,
		"walk": "Walking_A", "attack": "Melee_2H_Slam"},
	{"id": "necro", "name": "Nigromante", "model": "necro", "hp": 3600.0, "speed": 1.5, "r": 1.3, "dmg": 20.0,
		"walk": "Walking_B", "attack": "Ranged_Magic_Summon"},
	{"id": "golem", "name": "Gólem de Huesos", "model": "golem", "hp": 5200.0, "speed": 1.5, "r": 1.8, "dmg": 28.0,
		"walk": "Walking_A", "attack": "Melee_2H_Attack"},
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
