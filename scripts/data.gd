extends RefCounted
## Datos fijos del juego: rarezas, equipo, habilidades, enemigos, oleadas, cofres y progresion.

const SPR := "res://assets/sprites/"

const RARITY := [
	{"name": "Común", "color": Color("#b8c2cc"), "mult": 1.0},
	{"name": "Raro", "color": Color("#4ab8ff"), "mult": 1.6},
	{"name": "Épico", "color": Color("#c05aff"), "mult": 2.4},
	{"name": "Legendario", "color": Color("#ffb02a"), "mult": 3.6},
]
const LEVEL_GROWTH := 0.12

const SLOTS := ["arma", "casco", "armadura", "guantes", "botas", "anillo"]
const SLOT_NAMES := {"arma": "Arma", "casco": "Casco", "armadura": "Armadura", "guantes": "Guantes", "botas": "Botas", "anillo": "Anillo"}

# stats: atk, hp, def, crit (prob.), spd (velocidad de ataque), cdr (los poderes recargan antes), atkp (% daño)
# "for" = ramas que pueden usar el arma. Las piezas de armadura sirven para todas.
const ITEMS := {
	"espada": {"slot": "arma", "name": "Espada", "icon": "i_sword", "for": ["novato", "knight"], "stats": {"atk": 10.0, "crit": 0.02}},
	"lanza": {"slot": "arma", "name": "Lanza", "icon": "i_spear", "for": ["knight"], "stats": {"atk": 9.0, "hp": 20.0, "def": 1.0}},
	"hacha": {"slot": "arma", "name": "Hacha de guerra", "icon": "i_axe", "for": ["barbarian"], "stats": {"atk": 11.0, "hp": 25.0}},
	"martillo": {"slot": "arma", "name": "Martillo", "icon": "i_hammer", "for": ["barbarian"], "stats": {"atk": 13.0}},
	"dagas": {"slot": "arma", "name": "Dagas gemelas", "icon": "i_daggers", "for": ["rogue"], "stats": {"atk": 8.0, "crit": 0.04, "spd": 0.02}},
	"baston": {"slot": "arma", "name": "Bastón arcano", "icon": "i_staff", "for": ["mage"], "stats": {"atk": 9.0, "atkp": 0.04, "cdr": 0.02}},
	# "arco" es la clave antigua de las partidas guardadas: hoy es el arma de fuego del Pistolero
	"arco": {"slot": "arma", "name": "Pistola", "icon": "i_bow", "for": ["ranger"], "stats": {"atk": 10.0, "crit": 0.04}},
	"mandoble": {"slot": "arma", "name": "Mandoble", "icon": "i_sword", "for": ["knight"], "stats": {"atk": 13.0, "crit": 0.02}},
	"maza": {"slot": "arma", "name": "Maza", "icon": "i_hammer", "for": ["barbarian"], "stats": {"atk": 11.0, "crit": 0.03, "def": 1.0}},
	"katana": {"slot": "arma", "name": "Katana", "icon": "i_sword", "for": ["rogue"], "stats": {"atk": 10.0, "crit": 0.05}},
	"garras": {"slot": "arma", "name": "Garras", "icon": "i_gloves", "for": ["rogue"], "stats": {"atk": 7.0, "crit": 0.02, "spd": 0.05}},
	"cetro": {"slot": "arma", "name": "Cetro", "icon": "i_staff", "for": ["mage"], "stats": {"atk": 8.0, "spd": 0.04, "cdr": 0.03}},
	"ballesta": {"slot": "arma", "name": "Ballesta", "icon": "i_bow", "for": ["ranger"], "stats": {"atk": 11.0, "crit": 0.05}},
	"baculo": {"slot": "arma", "name": "Báculo de calavera", "icon": "i_staff", "for": ["necro"], "stats": {"atk": 9.0, "atkp": 0.03, "hp": 15.0}},
	"guadana": {"slot": "arma", "name": "Guadaña", "icon": "i_axe", "for": ["necro"], "stats": {"atk": 11.0, "crit": 0.04}},
	"casco": {"slot": "casco", "name": "Casco", "icon": "i_helmet", "stats": {"hp": 30.0, "def": 1.0}},
	"armadura": {"slot": "armadura", "name": "Armadura", "icon": "i_armor", "stats": {"hp": 55.0, "def": 2.0}},
	"guantes": {"slot": "guantes", "name": "Guantes", "icon": "i_gloves", "stats": {"atk": 4.0, "crit": 0.03}},
	"botas": {"slot": "botas", "name": "Botas", "icon": "i_boots", "stats": {"hp": 15.0, "spd": 0.05}},
	"anillo": {"slot": "anillo", "name": "Anillo", "icon": "i_ring", "stats": {"atkp": 0.05, "cdr": 0.03}},
}

# Cada arma cambia de forma con la rareza: [modelo, nombre] de Comun a Legendario.
const WEAPON_LOOK := {
	"espada": [["items/sword_1handed.gltf", "Espada mellada"], ["weapons/sword_B.gltf", "Espada de acero"], ["weapons/sword_G.gltf", "Filo glacial"], ["weapons/sword_F.gltf", "Hoja solar"]],
	"lanza": [["bosses/Monstrosity_Pitchfork.gltf", "Horca"], ["weapons/spear_A.gltf", "Lanza de guerra"], ["weapons/halberd.gltf", "Alabarda"], ["weapons/spear_B.gltf", "Tridente dorado"]],
	"hacha": [["items/axe_1handed.gltf", "Hacha de leñador"], ["weapons/axe_B.gltf", "Hacha de guerra"], ["weapons/axe_D.gltf", "Decapitadora"], ["bosses/FrostGolem_Axe.gltf", "Hacha de escarcha"]],
	"martillo": [["weapons/hammer_C.gltf", "Garrote de púas"], ["weapons/hammer_A.gltf", "Martillo de guerra"], ["items/paladin_hammer.gltf", "Martillo del juez"], ["weapons/hammer_D.gltf", "Maza del titán"]],
	"dagas": [["items/dagger.gltf", "Cuchillos"], ["weapons/dagger_A.gltf", "Dagas gemelas"], ["weapons/dagger_B.gltf", "Sais"], ["weapons/dagger_C.gltf", "Colmillos de jade"]],
	"baston": [["bosses/Lorekeeper_Staff.gltf", "Cayado"], ["items/staff.gltf", "Bastón arcano"], ["weapons/staff_B.gltf", "Bastón de zafiro"], ["weapons/staff_D.gltf", "Bastón del sol"]],
	"arco": [["guns/Gun_Pistol.gltf", "Pistola"], ["guns/Gun_Pistol.gltf", "Dos pistolas"], ["items/shotgun.gltf", "Escopeta"], ["guns/Gun_Sniper.gltf", "Rifle de asalto"]],
	"mandoble": [["items/sword_2handed.gltf", "Mandoble"], ["weapons/sword_E.gltf", "Espadón"], ["items/sword_2handed_color.gltf", "Mandoble real"], ["bosses/BlackKnight_Sword.gltf", "Hoja del Caballero Negro"]],
	"maza": [["skel/Skeleton_Mace.gltf", "Maza oxidada"], ["bosses/Cleric_Mace.gltf", "Maza bendita"], ["weapons/hammer_B.gltf", "Lucero del alba"], ["bosses/Orc_Axe.gltf", "Hacha del Orco Brutal"]],
	"katana": [["weapons/sword_C.gltf", "Katana"], ["bosses/Ninja_Katana.gltf", "Katana ninja"], ["weapons/sword_D.gltf", "Estoque"], ["bosses/Vampire_Sword.gltf", "Colmillo del Vampiro"]],
	"garras": [["weapons/fistweapon_A.gltf", "Nudilleras"], ["weapons/fistweapon_B.gltf", "Garras de acero"], ["weapons/fistweapon_C_right.gltf", "Puños de hierro"], ["weapons/fistweapon_B.gltf", "Garras infernales", Color(1.0, 0.45, 0.25)]],
	"cetro": [["items/wand.gltf", "Varita"], ["weapons/wand_A.gltf", "Varita de zafiro"], ["items/druid_staff.gltf", "Cuerno del bosque"], ["weapons/wand_B.gltf", "Cetro supremo"]],
	"baculo": [["skel/Skeleton_Staff.gltf", "Báculo de hueso"], ["reaper/baculo_1.gltf", "Cráneo astado"], ["reaper/baculo_2.gltf", "Jaula de almas"], ["reaper/baculo_3.gltf", "Cetro del Rey Exánime"]],
	"guadana": [["skel/Skeleton_Scythe.gltf", "Guadaña mellada"], ["reaper/guadana_1.gltf", "Segadora de acero"], ["reaper/guadana_2.gltf", "Espinazo"], ["reaper/guadana_3.gltf", "Parca"]],
	"ballesta": [["items/crossbow_1handed.gltf", "Ballesta"], ["skel/Skeleton_Crossbow.gltf", "Ballesta de hueso"], ["items/crossbow_2handed.gltf", "Ballesta pesada"], ["items/crossbow_2handed.gltf", "Ballesta dorada", Color(1.0, 0.8, 0.35)]],
}


static func item_name(it: Dictionary) -> String:
	if WEAPON_LOOK.has(it.type):
		return WEAPON_LOOK[it.type][clampi(int(it.r), 0, 3)][1]
	return ITEMS[it.type].name


# Afinidad de raza: estas estadisticas rinden un 25% mas (puntos y equipo) en esa rama.
const AFFINITY := {
	"knight": ["hp", "def"],
	"barbarian": ["hp", "atk"],
	"rogue": ["spd", "crit"],
	"mage": ["atkp", "cdr"],
	"ranger": ["atk", "crit"],
	"necro": ["atkp", "hp"],
}
const AFFINITY_BONUS := 1.25

# Poderes que pueden salir al subir de nivel en la partida, segun la rama (las mejoras pasivas salen a todos).
const SKILL_POOL := {
	"novato": ["slash", "kunai", "saw", "barrier", "mines"],
	"knight": ["slash", "fire", "barrier", "saw", "bolt", "vortex"],
	"barbarian": ["slash", "meteor", "mines", "dragon", "saw", "vortex"],
	"rogue": ["slash", "fire", "mines", "saw", "vortex", "barrier"],
	"mage": ["slash", "frost", "meteor", "mines", "barrier", "saw"],
	"ranger": ["slash", "arrows", "poison", "frost", "barrier", "saw"],
	"necro": ["slash", "poison", "bolt", "vortex", "saw", "barrier"],
}

# Texto del ataque basico en la subida de nivel.
const ATTACK_DESC := {
	"knight": ["Golpeas con tu arma", "+30% daño del golpe", "Golpeas también hacia atrás", "+30% daño y alcance", "Golpe doble devastador"],
	"barbarian": ["Giras con tu arma", "+30% daño del giro", "Segundo giro", "+30% daño y alcance", "Giro doble devastador"],
	"rogue": ["Cortas con tus dagas", "+30% daño del corte", "Cortas también hacia atrás", "+30% daño y alcance", "Corte doble devastador"],
	"mage": ["Lanzas un rayo", "+30% daño del rayo", "+30% daño del rayo", "+30% daño del rayo", "+30% daño del rayo"],
	"ranger": ["Disparas tu arma", "+30% daño de bala", "+1 bala por disparo", "+30% daño y atraviesa más", "+1 bala por disparo"],
	"necro": ["Lanzas almas que persiguen", "+30% daño", "+1 alma por ataque", "+30% daño y atraviesa más", "+1 alma por ataque"],
}


static func can_use(type: String, hero_id: String) -> bool:
	var it: Dictionary = ITEMS[type]
	return not it.has("for") or it.for.has(hero_id)


static func weapons_for(hero_id: String) -> Array:
	var out: Array = []
	for t in ITEMS.keys():
		if ITEMS[t].slot == "arma" and can_use(t, hero_id):
			out.append(t)
	return out


static func affinity(hero_id: String, stat: String) -> float:
	return AFFINITY_BONUS if AFFINITY.get(hero_id, []).has(stat) else 1.0


static func affinity_text(hero_id: String) -> String:
	if not AFFINITY.has(hero_id):
		return ""
	var names: Array = []
	for k in AFFINITY[hero_id]:
		names.append(STAT_NAMES[k])
	return "Afinidad %s: +25%% en %s de equipo y atributos" % [HEROES[hero_id].name, " y ".join(names)]


const STAT_NAMES := {"atk": "Daño", "hp": "Vida", "def": "Defensa", "crit": "Crítico", "spd": "Vel. ataque", "cdr": "Recarga", "atkp": "Daño %"}
const STAT_ORDER := ["atk", "hp", "def", "crit", "spd", "cdr"]

const MAX_SKILL := 5
const EVOLVED := 6       # nivel de un poder evolucionado
const PICKUP_RANGE := 5.0   # alcance base para recoger gemas y oro


static func skill_max(id: String) -> int:
	return int(SKILLS[id].get("max", MAX_SKILL))

## Evoluciones: el poder al nivel 5 + tener la pasiva indicada = una carta dorada al subir de nivel.
const EVOLVE := {
	"kunai": {"with": "clock", "name": "Tormenta de acero", "desc": "Diez kunais en todas direcciones que lo atraviesan todo"},
	"fire": {"with": "boots", "name": "Carrusel solar", "desc": "Dos anillos de espadas ardientes giran en sentidos contrarios"},
	"bolt": {"with": "clover", "name": "Juicio del trueno", "desc": "Tres rayos encadenados que estallan al caer"},
	"frost": {"with": "clock", "name": "Cero absoluto", "desc": "Una nova enorme que congela por completo a los enemigos"},
	"meteor": {"with": "fury", "name": "Lluvia apocalíptica", "desc": "Ocho meteoros que dejan el suelo en llamas"},
	"saw": {"with": "heart", "name": "Sierra infernal", "desc": "Cuatro discos al rojo vivo que no paran y te curan al cortar"},
	"barrier": {"with": "shield", "name": "Égida divina", "desc": "Bloquea 4 golpes y cada bloqueo estalla en luz"},
	"mines": {"with": "greed", "name": "Campo minado dorado", "desc": "Las minas atraen, estallan en cadena y sueltan oro"},
	"poison": {"with": "regen", "name": "Pantano vampírico", "desc": "Charcos gigantes que te devuelven vida"},
	"vortex": {"with": "magnet", "name": "Singularidad", "desc": "Agujeros negros inmensos con un colapso devastador"},
	"arrows": {"with": "clover", "name": "Tormenta de fuego", "desc": "Balas incendiarias sobre cuatro zonas a la vez"},
	"dragon": {"with": "fury", "name": "Aliento ancestral", "desc": "Fuego azul que gira y barre todo a tu alrededor"},
}


static func can_evolve(id: String, skills: Dictionary) -> bool:
	return EVOLVE.has(id) and skills.get(id, 0) == MAX_SKILL and skills.has(EVOLVE[id].with)


## Icono del poder; los evolucionados tienen el suyo.
static func skill_icon(id: String, lv: int) -> String:
	return "e_" + id if lv >= EVOLVED and EVOLVE.has(id) else SKILLS[id].icon


static func skill_name(id: String, lv: int) -> String:
	return EVOLVE[id].name if lv >= EVOLVED and EVOLVE.has(id) else SKILLS[id].name


const SKILLS := {
	"slash": {"name": "Golpe del arma", "icon": "s_slash", "type": "weapon", "color": Color("#ffffff"),
		"desc": ["Golpeas con tu arma", "+30% daño del golpe", "Golpeas también hacia atrás", "+30% daño y alcance", "Golpe doble devastador"]},
	"kunai": {"name": "Kunais", "icon": "s_kunai", "type": "weapon", "color": Color("#cfd8e6"),
		"desc": ["Lanza un kunai al enemigo más cercano", "+1 kunai", "Atraviesan 1 enemigo más", "+1 kunai y más daño", "+2 kunais"]},
	"fire": {"name": "Espadas de fuego", "icon": "s_fire", "type": "weapon", "color": Color("#ff8a2a"),
		"desc": ["2 espadas giran a tu alrededor", "+1 espada", "Giran más rápido y lejos", "+1 espada y más daño", "+2 espadas"]},
	"bolt": {"name": "Rayo", "icon": "s_bolt", "type": "weapon", "color": Color("#fff36a"),
		"desc": ["Un rayo salta entre 3 enemigos", "Salta a 2 enemigos más", "+40% daño", "Cae más seguido", "Doble rayo"]},
	"frost": {"name": "Nova de hielo", "icon": "s_frost", "type": "weapon", "color": Color("#7ad8ff"),
		"desc": ["Onda que daña y congela", "Onda más grande", "+40% daño", "Congela más tiempo", "Onda gigante"]},
	"meteor": {"name": "Meteoros", "icon": "s_meteor", "type": "weapon", "color": Color("#ff5a1a"),
		"desc": ["Cae un meteoro sobre los enemigos", "+1 meteoro", "Explosión más grande", "+1 meteoro y más daño", "Lluvia de meteoros"]},
	"saw": {"name": "Disco de sierra", "icon": "s_saw", "type": "weapon", "color": Color("#ffb04a"),
		"desc": ["Un disco rueda y rebota en los bordes de la pantalla", "+40% daño del disco", "+1 disco", "Más grande y dura más", "+1 disco y más veloz"]},
	"barrier": {"name": "Barrera sagrada", "icon": "s_barrier", "type": "weapon", "color": Color("#ffd35a"),
		"desc": ["Una cúpula bloquea 1 golpe y se recarga", "Se recarga más rápido", "Bloquea 2 golpes", "Se recarga más rápido", "Bloquea 3 golpes"]},
	"mines": {"name": "Minas rúnicas", "icon": "s_mines", "type": "weapon", "color": Color("#ff6a3a"),
		"desc": ["Dejas minas que explotan al pisarlas", "Hasta 2 minas más", "Explosión más grande", "+40% daño", "Sueltas 2 minas a la vez"]},
	"poison": {"name": "Charco tóxico", "icon": "s_poison", "type": "weapon", "color": Color("#7ae03a"),
		"desc": ["Lanza un frasco que deja un charco venenoso", "+1 frasco", "Charco más grande", "+40% daño y ralentiza más", "+1 frasco y dura el doble"]},
	"vortex": {"name": "Agujero negro", "icon": "s_vortex", "type": "weapon", "color": Color("#b06aff"),
		"desc": ["Atrapa a unos pocos enemigos, los tritura y explota", "Alcanza más lejos", "+40% daño", "Dura más y explota más grande", "El colapso pega mucho más fuerte"]},
	"arrows": {"name": "Lluvia de plomo", "icon": "s_arrows", "type": "weapon", "color": Color("#ffe08a"),
		"desc": ["Marca una zona y llueven balas", "+1 zona", "Más balas", "+40% daño", "+1 zona y lluvia doble"]},
	"dragon": {"name": "Aliento de dragón", "icon": "s_dragon", "type": "weapon", "color": Color("#ff7a2a"),
		"desc": ["Un cono de fuego quema a los enemigos", "Cono más largo", "+40% daño", "Dura más tiempo", "Cono doble de ancho"]},
	"heart": {"name": "Corazón", "icon": "s_heart", "type": "passive", "color": Color("#ff4a5a"),
		"desc": ["+20% vida máxima y curación"]},
	"boots": {"name": "Botas aladas", "icon": "s_boots", "type": "passive", "color": Color("#c27a3a"),
		"desc": ["+10% al correr"]},
	"magnet": {"name": "Imán", "icon": "s_magnet", "type": "passive", "color": Color("#e04a4a"),
		"max": 3, "desc": ["+40% alcance y +8% experiencia", "+40% alcance y +8% experiencia", "Cada 12 s atraes todo el botín del mapa"]},
	"fury": {"name": "Furia", "icon": "s_fury", "type": "passive", "color": Color("#ff5a2a"),
		"desc": ["+12% daño de todo"]},
	"shield": {"name": "Escudo", "icon": "s_shield", "type": "passive", "color": Color("#3a8fe0"),
		"desc": ["+3 defensa"]},
	"clock": {"name": "Reloj", "icon": "s_clock", "type": "passive", "color": Color("#f5c542"),
		"desc": ["Todo recarga un 8% antes"]},
	"clover": {"name": "Trébol", "icon": "s_clover", "type": "passive", "color": Color("#4ad06a"),
		"desc": ["+7% probabilidad de crítico"]},
	"regen": {"name": "Regeneración", "icon": "s_regen", "type": "passive", "color": Color("#5ae08a"),
		"desc": ["Recuperas 1% de tu vida por segundo"]},
	"greed": {"name": "Codicia", "icon": "s_greed", "type": "passive", "color": Color("#ffd84a"),
		"desc": ["+25% de oro y más monedas al caer enemigos"]},
}

const MAX_WEAPONS := 6
const MAX_PASSIVES := 6

# ------------------------------------------------------------------ HEROES (3D)
# Hay un solo heroe: empieza como "novato" y asciende a una de las ramas de CLASS_ORDER.
# bonus = estadisticas de la rama (rango 1). growth = lo que suma cada rango extra.
# style.type: melee (arco de corte) o ranged (proyectil). Unidades del mundo: el heroe mide ~2.5
const BASE_STATS := {"atk": 10.0, "hp": 100.0, "def": 0.0, "crit": 0.05, "spd": 0.0, "cdr": 0.0, "atkp": 0.0}
const NOVICE := "novato"
const ASCEND_COST := 500     # primer ascenso
const MAX_RANK := 5

const HEROES := {
	"novato": {"name": "Aventurero", "model": "Knight", "color": Color("#9aa6b8"),
		"hide": ["Helmet", "HelmetVisor", "Cape"], "weapon_r": "items/sword_1handed.gltf",
		"bonus": {"hp": 30.0, "def": 2.0}, "growth": {}, "desc": "Sin rama todavía. ¡Asciende!",
		"style": {"type": "melee", "arc": 150.0, "range": 3.4, "cd": 0.8, "kb": 7.0, "mult": 1.0, "anim": "Melee_1H_Attack_Slice_Horizontal", "fx": Color(1, 1, 1)}},
	"knight": {"name": "Guerrero", "model": "Knight", "color": Color("#4a8fe0"),
		"weapon_r": "items/sword_1handed.gltf", "weapon_l": "items/shield_badge_color.gltf",
		"bonus": {"hp": 60.0, "def": 5.0, "atk": 2.0}, "growth": {"hp": 20.0, "def": 1.5, "atk": 1.0},
		"desc": "Espada y escudo. El de más defensa.",
		"style": {"type": "melee", "arc": 150.0, "range": 3.4, "cd": 0.8, "kb": 7.0, "mult": 1.0, "anim": "Melee_1H_Attack_Slice_Horizontal", "fx": Color(1, 1, 1)}},
	"barbarian": {"name": "Bárbaro", "model": "Barbarian", "color": Color("#e0703a"),
		"weapon_r": "items/axe_2handed.gltf",
		"bonus": {"hp": 100.0, "atkp": 0.12}, "growth": {"hp": 30.0, "atkp": 0.04},
		"desc": "Hacha gigante, golpe giratorio. Mucha vida.",
		"style": {"type": "melee", "arc": 360.0, "range": 3.3, "cd": 1.15, "kb": 10.0, "mult": 1.4, "anim": "Melee_2H_Attack_Spin", "fx": Color(1.0, 0.7, 0.4)}},
	"rogue": {"name": "Dagas", "model": "Rogue", "color": Color("#4ac25a"),
		"weapon_r": "items/dagger.gltf", "weapon_l": "items/dagger.gltf",
		"bonus": {"spd": 0.15, "crit": 0.12, "atk": 1.0}, "growth": {"spd": 0.02, "crit": 0.03, "atk": 1.0},
		"run": 1.12,
		"desc": "Dos dagas. Muy rápido y crítico.",
		"style": {"type": "melee", "arc": 110.0, "range": 2.9, "cd": 0.42, "kb": 4.0, "mult": 0.72, "anim": "Melee_Dualwield_Attack_Slice", "fx": Color(0.7, 1.0, 0.7)}},
	"mage": {"name": "Mago", "model": "Mage", "color": Color("#b05ae0"),
		"weapon_r": "items/staff.gltf",
		"bonus": {"atkp": 0.30, "cdr": 0.10}, "growth": {"atkp": 0.08, "cdr": 0.02},
		"desc": "Rayos y elementos a distancia. Gran daño.",
		"style": {"type": "ranged", "proj": "bolt", "range": 11.0, "cd": 0.75, "speed": 13.0, "pierce": 1, "mult": 1.15, "anim": "Ranged_Magic_Shoot", "fx": Color(0.8, 0.5, 1.0)}},
	"ranger": {"name": "Pistolero", "model": "Ranger", "color": Color("#e0a03a"),
		"weapon_r": "guns/Gun_Pistol.gltf",
		"bonus": {"crit": 0.18, "atk": 2.0, "spd": 0.05}, "growth": {"crit": 0.03, "atk": 2.0},
		"run": 1.05,
		"desc": "Armas de fuego: pistola, dos pistolas, escopeta y rifle.",
		"style": {"type": "ranged", "proj": "bullet", "range": 13.0, "cd": 0.6, "speed": 30.0, "pierce": 2, "mult": 0.85, "anim": "Ranged_1H_Shoot", "fx": Color(1.0, 0.8, 0.35)}},
	"necro": {"name": "Nigromante", "model": "Necromancer", "color": Color("#2fd08a"),
		"weapon_r": "skel/Skeleton_Staff.gltf",
		"bonus": {"atkp": 0.18, "hp": 35.0, "cdr": 0.05}, "growth": {"atkp": 0.06, "hp": 14.0},
		"desc": "Levanta a los muertos para que peleen por él. Roba vida.",
		"style": {"type": "ranged", "proj": "soul", "range": 11.0, "cd": 0.85, "speed": 12.0, "pierce": 0, "mult": 1.0, "anim": "Ranged_Magic_Shoot", "fx": Color(0.35, 1.0, 0.65)}},
}
const CLASS_ORDER := ["knight", "barbarian", "rogue", "mage", "necro", "ranger"]

# Habilidad unica de cada rama (boton en la partida). El dano crece con el rango.
const ABILITIES := {
	"knight": {"name": "Bastión", "icon": "s_shield", "cd": 14.0, "desc": "Invulnerable 3,5 s y onda que aturde y empuja."},
	"barbarian": {"name": "Furia", "icon": "s_fury", "cd": 20.0, "desc": "7 s con más daño, rapidez y robo de vida."},
	"rogue": {"name": "Sombras", "icon": "s_kunai", "cd": 12.0, "desc": "Salta entre enemigos con una cadena de golpes."},
	"mage": {"name": "Cataclismo", "icon": "s_meteor", "cd": 15.0, "desc": "Nova de hielo y lluvia de meteoros arcanos."},
	"ranger": {"name": "Plomo", "icon": "s_arrows", "cd": 11.0, "desc": "Giras disparando en todas direcciones; las balas atraviesan."},
	"necro": {"name": "Legión", "icon": "p_legion", "cd": 17.0, "desc": "Revienta a los caídos y levanta una legión de esqueletos."},
}

# Prueba de ascenso: basta con tener el oro y vencer al guardian. req son los atributos que convendria traer;
# no se muestran ni impiden entrar, pero cada punto que falte hace mas fuerte al guardian.
const TRIALS := {
	"knight": {"boss": 0, "name": "Guardián del Acero", "req": {"hp": 3, "def": 2}, "base_hp": 0.82},
	"barbarian": {"boss": 3, "name": "Guardián de la Furia", "req": {"hp": 3, "str": 2}},
	"rogue": {"boss": 4, "name": "Guardián de las Sombras", "req": {"agi": 3, "crit": 2}},
	"mage": {"boss": 1, "name": "Guardián Arcano", "req": {"int": 3, "hp": 2}, "hard": 1.3},
	"ranger": {"boss": 5, "name": "Guardián de la Pólvora", "req": {"agi": 3, "crit": 2}, "hard": 1.5},
	"necro": {"boss": 10, "name": "Guardián de los Muertos", "req": {"int": 3, "hp": 2}, "hard": 1.7},
}
const TRIAL_BOSS_HP := 6000.0      # vida minima del guardian
const TRIAL_BOSS_DMG := 30.0       # golpe minimo del guardian
const TRIAL_HP_PER_ATK := 120.0    # vida del guardian por punto de ataque del jugador
const TRIAL_SHORT_HP := 0.7          # vida extra del guardian si falta todo lo recomendado
const TRIAL_SHORT_DMG := 0.5
const TRIAL_HIT := 0.115           # parte de la vida del jugador que quita cada golpe (rango 1)


# Cinco rangos por rama. El rango 1 define el ataque; cada rango siguiente suma un poder nuevo
# que se lanza solo (se conservan los anteriores). fx = color del arma y de los efectos.
const RANKS := {
	"knight": [
		{"name": "Escudero", "fx": Color(1, 1, 1), "power": "Tajo firme", "desc": "Corte de espada frente a ti."},
		{"name": "Soldado", "fx": Color(0.75, 0.9, 1.0), "power": "Onda cortante", "desc": "Lanza una media luna de acero que atraviesa la horda."},
		{"name": "Caballero", "fx": Color(0.55, 0.8, 1.0), "power": "Escudo vengador", "desc": "Tu escudo rebota de enemigo en enemigo."},
		{"name": "Paladín", "fx": Color(1.0, 0.9, 0.55), "power": "Luz sagrada", "desc": "Columnas de luz queman enemigos y te curan."},
		{"name": "Señor de la Guerra", "fx": Color(1.0, 0.78, 0.25), "power": "Espadas del juicio", "desc": "Espadas gigantes caen del cielo sobre toda la zona."},
	],
	"barbarian": [
		{"name": "Bruto", "fx": Color(1.0, 0.7, 0.4), "power": "Hachazo giratorio", "desc": "Golpe circular con el hacha."},
		{"name": "Saqueador", "fx": Color(1.0, 0.6, 0.3), "power": "Grito de guerra", "desc": "Un rugido aturde a los enemigos cercanos y los deja vulnerables."},
		{"name": "Berserker", "fx": Color(1.0, 0.45, 0.2), "power": "Torbellino de hachas", "desc": "Un remolino de hachas gigantes se abre a tu alrededor y arrasa la horda."},
		{"name": "Caudillo", "fx": Color(1.0, 0.35, 0.1), "power": "Géiseres de lava", "desc": "La tierra estalla en lava bajo los enemigos."},
		{"name": "Titán Primordial", "fx": Color(1.0, 0.25, 0.08), "power": "Ira del titán", "desc": "Cataclismo de fuego y roca que arrasa a tu alrededor."},
	],
	"rogue": [
		{"name": "Ratero", "fx": Color(0.75, 1.0, 0.75), "power": "Doble daga", "desc": "Cortes muy rápidos."},
		{"name": "Acechador", "fx": Color(0.55, 1.0, 0.6), "power": "Abanico de cuchillas", "desc": "Dagas en abanico hacia el enemigo."},
		{"name": "Asesino", "fx": Color(0.45, 1.0, 0.35), "power": "Bomba tóxica", "desc": "Nube venenosa que frena y consume."},
		{"name": "Sombra", "fx": Color(0.6, 0.45, 1.0), "power": "Clones de sombra", "desc": "Dobles oscuros saltan a degollar a varios enemigos."},
		{"name": "Segador Nocturno", "fx": Color(0.85, 0.25, 1.0), "power": "Danza de la muerte", "desc": "Tormenta de cortes sobre todo lo que te rodea."},
	],
	"mage": [
		{"name": "Hechicero I", "fx": Color(0.55, 0.8, 1.0), "power": "Rayo", "desc": "Un solo rayo sobre el enemigo más cercano."},
		{"name": "Hechicero II", "fx": Color(0.45, 0.7, 1.0), "power": "Cadena y orbe de trueno", "desc": "El rayo salta a 2 más y un orbe eléctrico recorre la horda."},
		{"name": "Elementalista", "fx": Color(1.0, 0.55, 0.2), "power": "Nova y aliento de dragón", "desc": "Explosión de fuego a tu alrededor y un aliento de dragón que calcina el frente."},
		{"name": "Archimago", "fx": Color(0.7, 0.9, 1.0), "power": "Ventisca", "desc": "Lluvia de estacas de hielo que congela."},
		{"name": "Archimago Supremo", "fx": Color(0.85, 0.65, 1.0), "power": "Tempestad divina", "desc": "Rayos dobles y una tormenta que fulmina a todos."},
	],
	"ranger": [
		{"name": "Forajido", "fx": Color(1.0, 0.8, 0.35), "power": "Disparo", "desc": "Cambia con la rareza del arma: pistola, dos pistolas, escopeta o rifle."},
		{"name": "Pistolero", "fx": Color(1.0, 0.72, 0.3), "power": "Ráfaga en abanico", "desc": "Barre a la horda de lado a lado sin soltar el gatillo."},
		{"name": "Granadero", "fx": Color(1.0, 0.55, 0.2), "power": "Granada", "desc": "Rebota y revienta donde hay más enemigos."},
		{"name": "Maestro Artillero", "fx": Color(1.0, 0.62, 0.35), "power": "Torreta", "desc": "Una torreta te sigue por el mapa, apunta sola y no deja de disparar."},
		{"name": "Señor de la Pólvora", "fx": Color(1.0, 0.72, 0.25), "power": "Juicio final", "desc": "Un cañonazo atraviesa la pantalla y después llueve un bombardeo."},
	],
	"necro": [
		{"name": "Aprendiz Oscuro", "fx": Color(0.5, 1.0, 0.75), "power": "Almas errantes", "desc": "Calaveras que persiguen al enemigo. Con guadaña, un tajo de almas que atraviesa."},
		{"name": "Invocador", "fx": Color(0.4, 1.0, 0.65), "power": "Levantar muertos", "desc": "Esqueletos salen de la tierra y pelean por ti. Uno más en cada rango."},
		{"name": "Nigromante", "fx": Color(0.75, 1.0, 0.7), "power": "Garras de hueso", "desc": "Una hilera de huesos brota del suelo y clava a la horda."},
		{"name": "Señor de los Muertos", "fx": Color(0.35, 1.0, 0.8), "power": "Cosecha de almas", "desc": "Arranca el alma a varios enemigos a la vez y te cura."},
		{"name": "Rey Exánime", "fx": Color(0.3, 1.0, 0.6), "power": "La Parca", "desc": "La Muerte en persona siega todo lo que te rodea."},
	],
}

# Para subir a cada rango: puntos extra sobre los del primer ascenso, oro y fuerza del guardian.
const RANK_UPS := {
	2: {"extra": 2, "gold": 1000, "hp": 3.0, "dmg": 1.1},
	3: {"extra": 4, "gold": 2000, "hp": 6.0, "dmg": 1.25},
	4: {"extra": 6, "gold": 3500, "hp": 10.0, "dmg": 1.4},
	5: {"extra": 8, "gold": 5500, "hp": 15.0, "dmg": 1.6},
}
const ROMAN := ["", "I", "II", "III", "IV", "V"]


static func rank_info(id: String, rank: int) -> Dictionary:
	if not RANKS.has(id):
		return {}
	return RANKS[id][clampi(rank, 1, MAX_RANK) - 1]


static func title(id: String, rank: int) -> String:
	return rank_info(id, rank).get("name", HEROES[id].name)


## Parte (0-1) de los atributos recomendados que le falta a un heroe para esa prueba.
static func trial_short(info: Dictionary, pts: Dictionary) -> float:
	var need := 0.0
	var miss := 0.0
	for k in info.req:
		need += info.req[k]
		miss += maxf(0.0, float(info.req[k]) - float(pts.get(k, 0)))
	return miss / maxf(need, 1.0)


## La prueba para llegar a ese rango de la rama.
static func trial_info(id: String, rank: int) -> Dictionary:
	var t: Dictionary = TRIALS[id]
	# las clases que pelean de lejos reciben menos: su guardian aguanta y pega algo mas
	var hard := float(t.get("hard", 1.0))
	if rank <= 1:
		return {"req": t.req, "gold": 0, "boss": t.boss, "name": t.name, "hp": float(t.get("base_hp", 1.0)) * hard, "dmg": sqrt(hard)}
	var u: Dictionary = RANK_UPS[rank]
	var req := {}
	for k in t.req.keys():
		req[k] = int(t.req[k]) + int(u.extra)
	return {"req": req, "gold": u.gold, "boss": t.boss, "name": "%s %s" % [t.name, ROMAN[rank]], "hp": float(u.hp) * hard, "dmg": float(u.dmg) * sqrt(hard)}


## Definicion del modelo 3D del heroe para Models.character(). r = rareza del arma.
static func hero_model(id: String, weapon := "", r := 0) -> Dictionary:
	var h: Dictionary = HEROES[id]
	var out := {"model": h.model, "hide": h.get("hide", []), "weapon_r": h.get("weapon_r", ""), "weapon_l": h.get("weapon_l", "")}
	if weapon != "" and can_use(weapon, id):
		var look: Array = WEAPON_LOOK[weapon][clampi(r, 0, 3)]
		var path: String = look[0]
		out.weapon_r = path
		if look.size() > 2:
			out["wtint"] = look[2]
		out.weapon_l = ""
		if weapon == "garras":
			out.weapon_l = path.replace("_right", "_left")
		elif weapon == "dagas" or (weapon == "arco" and r == 1):
			out.weapon_l = path
		elif id == "knight" and weapon != "mandoble":
			# el escudo del guerrero se queda en la mano izquierda
			out.weapon_l = h.get("weapon_l", "")
	return out


## Pose de espera del heroe en el menu.
static func idle_pose(id: String, w = null) -> String:
	if id != "ranger":
		return "Idle_A" if w == null or w.type != "mandoble" else "Melee_2H_Idle"
	if w != null and w.type == "ballesta":
		return "Gun2_Idle"
	return ["Gun_Idle", "Dual_Idle", "Gun2_Idle", "Gun2_Idle"][clampi(int(w.r), 0, 3) if w != null else 0]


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
	"king": {"model": "Barbarian_Large", "rig": "L", "boss": true, "tex": "zombie_king", "scale": 1.05, "weapon_r": "skel/Skeleton_Mace_Large.gltf"},
	"necro": {"model": "Skeleton_Mage", "boss": true, "tint": Color(0.82, 0.62, 1.0), "scale": 1.95, "weapon_r": "weapons/staff_B.gltf", "embers": Color(0.7, 0.35, 1.0)},
	"golem": {"model": "Skeleton_Golem", "rig": "L", "boss": true, "scale": 1.05, "weapon_r": "skel/Skeleton_Golem_Axe.gltf"},
	# enemigos de KayKit (series 4, 5 y 6)
	"wolf": {"model": "Werewolf_Wolf", "scale": 1.12},
	"bear": {"model": "Animatronic_Creepy", "scale": 1.4},
	"ninja": {"model": "Ninja", "weapon_r": "bosses/Ninja_Katana.gltf"},
	"orc": {"model": "OrcRaider", "scale": 1.25, "weapon_r": "bosses/Orc_Axe.gltf"},
	"fiend": {"model": "Tiefling", "scale": 1.05, "weapon_r": "weapons/wand_A.gltf"},
	"witch": {"model": "Witch", "tint": Color(0.62, 0.86, 0.6), "weapon_r": "items/druid_staff.gltf"},
	"templar": {"model": "Paladin_with_Helmet", "scale": 1.15, "tint": Color(0.5, 0.48, 0.66), "weapon_r": "bosses/Cleric_Mace.gltf", "weapon_l": "bosses/paladin_shield.gltf"},
	"archer": {"model": "Skeleton_Rogue", "scale": 1.05, "weapon_r": "guns/Gun_Pistol.gltf"},
	"shaman": {"model": "Mage", "tint": Color(0.5, 0.95, 0.7), "scale": 0.95, "weapon_r": "items/staff.gltf"},
	"butcher": {"model": "Barbarian_Large", "rig": "L", "boss": true, "tint": Color(1.0, 0.45, 0.4), "scale": 1.12, "weapon_r": "items/axe_2handed.gltf", "hide": ["BearHat"]},
	# monstruos de Quaternius (ver creatures.gd). lift = altura de vuelo, yaw = giro para mirar al frente
	"bat": {"file": "Wasp.glb", "scale": 0.42, "lift": 0.7, "yaw": -PI / 2.0},
	"spider": {"file": "Spider.glb", "scale": 0.36},
	"ghost": {"file": "Ghost.gltf", "scale": 0.45, "lift": 0.3},
	"slime": {"file": "Mushnub.gltf", "scale": 0.62},
	"slimelet": {"file": "Mushnub.gltf", "scale": 0.4},
	"rat": {"file": "Rat.glb", "scale": 0.46},
	"frog": {"file": "Frog.glb", "scale": 0.48, "tint": Color(0.55, 0.8, 0.4)},
	"snake": {"file": "Snake_angry.glb", "scale": 0.6, "tint": Color(0.6, 0.72, 0.55)},
	"spider_queen": {"file": "Spider.glb", "scale": 0.95, "tint": Color(1.0, 0.5, 0.75)},
	"wraith": {"file": "Hywirl.gltf", "scale": 1.05, "lift": 0.4},
	"demon": {"file": "Demon.gltf", "scale": 1.25},
	"mushroom": {"file": "MushroomKing.gltf", "scale": 1.2},
	"dino": {"file": "Dino.gltf", "scale": 1.3},
	# cementerio
	"gA": {"model": "Barbarian", "tex": "zombie_barbarian", "tint": Color(0.68, 0.82, 0.95), "hide": ["BearHat"]},
	"gB": {"model": "Druid", "tex": "zombie_druid", "tint": Color(0.68, 0.82, 0.95), "hide": ["Backpack"]},
	"lich": {"model": "Skeleton_Rogue", "boss": true, "tint": Color(0.56, 1.0, 0.84), "scale": 2.45, "crown": "lich", "weapon_r": "weapons/staff_B.gltf", "embers": Color(0.25, 1.0, 0.65)},
	# desierto
	"mA": {"model": "Engineer", "tex": "zombie_engineer", "tint": Color(1.0, 0.8, 0.5), "hide": ["Backpack"]},
	"mB": {"model": "Knight", "tex": "zombie_knight", "tint": Color(1.0, 0.78, 0.48), "hide": ["HelmetVisor", "Cape"]},
	# volcan
	"hA": {"model": "Barbarian", "tex": "zombie_barbarian", "tint": Color(0.62, 0.84, 1.0)},
	"hB": {"model": "Engineer", "tex": "zombie_engineer", "tint": Color(0.66, 0.86, 1.0), "hide": ["Backpack"]},
	"hC": {"model": "Skeleton_Warrior", "scale": 0.95, "tint": Color(0.66, 0.86, 1.0), "weapon_r": "skel/Skeleton_Axe.gltf"},
	"cA": {"model": "Knight", "tex": "zombie_knight", "tint": Color(0.82, 0.68, 1.0), "weapon_r": "items/sword_1handed.gltf"},
	"cB": {"model": "Skeleton_Warrior", "scale": 0.98, "tint": Color(0.86, 0.76, 1.0), "weapon_r": "skel/Skeleton_Blade.gltf", "weapon_l": "skel/Skeleton_Shield_Small_A.gltf"},
	"cC": {"model": "Rogue", "tex": "zombie_rogue", "tint": Color(0.8, 0.62, 1.0)},
	"vA": {"model": "Barbarian", "tex": "zombie_barbarian", "tint": Color(1.0, 0.5, 0.42), "hide": ["BearHat"]},
	"vB": {"model": "Engineer", "tex": "zombie_engineer", "tint": Color(0.62, 0.42, 0.42), "hide": ["Backpack"]},
	"vC": {"model": "Knight", "tex": "zombie_knight", "tint": Color(1.0, 0.42, 0.3), "hide": ["HelmetVisor", "Cape"]},
	"imp": {"file": "Demon.gltf", "scale": 0.5},
	"magmito": {"file": "Mushnub.gltf", "scale": 0.62, "tint": Color(1.0, 0.42, 0.22)},
	# jefes de KayKit (series 5 y 6): mismo estilo y esqueleto que los primeros
	"engendro": {"model": "Monstrosity", "rig": "L", "boss": true, "scale": 1.12, "tint": Color(0.8, 0.95, 0.76), "weapon_r": "bosses/Monstrosity_Pitchfork_Large.gltf", "weapon_l": "bosses/Monstrosity_BarndoorShield_Large.gltf"},
	"caballero": {"model": "BlackKnight", "rig": "L", "boss": true, "scale": 1.18, "embers": Color(1.0, 0.45, 0.12), "weapon_r": "bosses/BlackKnight_Sword_Large.gltf", "weapon_l": "bosses/BlackKnight_Shield_Large.gltf"},
	"orco": {"model": "OrcBrute", "rig": "L", "boss": true, "scale": 1.12, "weapon_r": "bosses/Orc_Axe_Large.gltf", "wscale": 1.25},
	"hielo": {"model": "FrostGolem", "rig": "L", "boss": true, "scale": 1.15, "tint": Color(0.62, 0.8, 0.98), "embers": Color(0.45, 0.8, 1.0), "weapon_r": "bosses/FrostGolem_Axe_Large.gltf"},
	"vampiro": {"model": "Vampire", "boss": true, "scale": 2.2, "weapon_r": "bosses/Vampire_Sword.gltf"},
	"automata": {"model": "Clanker", "rig": "L", "boss": true, "scale": 1.15, "eyes": true},
	"magma": {"model": "Barbarian_Large", "rig": "L", "boss": true, "tint": Color(0.62, 0.36, 0.34), "scale": 1.2, "lava": true, "crown": "magma", "weapon_r": "skel/Skeleton_Mace_Large.gltf", "hide": ["BearHat"]},
	"cactito": {"file": "Cactoro.gltf", "scale": 0.5},
	"pharaoh": {"model": "Skeleton_Mage", "boss": true, "tint": Color(1.0, 0.76, 0.28), "scale": 2.5, "hide": ["_Hat"], "crown": "nemes", "weapon_r": "items/staff.gltf"},
	"cactus": {"file": "Cactoro.gltf", "scale": 1.05},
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
	"bat": {"models": ["bat"], "hp": 9.0, "speed": 3.2, "r": 0.5, "dmg": 5.0, "xp": 1,
		"walk": "walk", "wspeed": 1.0, "attack": "attack"},
	"slime": {"models": ["slime"], "hp": 48.0, "speed": 1.5, "r": 0.8, "dmg": 9.0, "xp": 2,
		"walk": "walk", "wspeed": 1.0, "attack": "attack"},
	"slimelet": {"models": ["slimelet"], "hp": 12.0, "speed": 2.6, "r": 0.5, "dmg": 5.0, "xp": 1,
		"walk": "walk", "wspeed": 1.3, "attack": "attack"},
	"rat": {"models": ["rat"], "hp": 14.0, "speed": 3.0, "r": 0.55, "dmg": 6.0, "xp": 1,
		"walk": "run", "wspeed": 1.1, "attack": "attack"},
	"frog": {"models": ["frog"], "hp": 32.0, "speed": 1.6, "r": 0.7, "dmg": 10.0, "xp": 2,
		"walk": "walk", "wspeed": 1.0, "attack": "attack"},
	"snake": {"models": ["snake"], "hp": 42.0, "speed": 2.1, "r": 0.65, "dmg": 11.0, "xp": 3,
		"walk": "walk", "wspeed": 1.0, "attack": "attack"},
	"spider": {"models": ["spider"], "hp": 24.0, "speed": 2.3, "r": 0.7, "dmg": 9.0, "xp": 2,
		"walk": "walk", "wspeed": 1.0, "attack": "attack"},
	"archer": {"models": ["archer"], "hp": 24.0, "speed": 1.7, "r": 0.65, "dmg": 8.0, "xp": 3,
		"walk": "Walking_A", "wspeed": 1.0, "attack": "Ranged_1H_Shoot"},
	"wolf": {"models": ["wolf"], "hp": 26.0, "speed": 2.7, "r": 0.7, "dmg": 8.0, "xp": 3,
		"walk": "Running_A", "wspeed": 0.95, "attack": "Melee_Unarmed_Attack_Punch_A"},
	"bear": {"models": ["bear"], "hp": 95.0, "speed": 1.35, "r": 0.95, "dmg": 14.0, "xp": 5,
		"walk": "Walking_B", "wspeed": 0.9, "attack": "Melee_Unarmed_Attack_Punch_A"},
	"ninja": {"models": ["ninja"], "hp": 26.0, "speed": 2.4, "r": 0.65, "dmg": 11.0, "xp": 4,
		"walk": "Running_A", "wspeed": 1.1, "attack": "Melee_1H_Attack_Slice_Diagonal"},
	"orc": {"models": ["orc"], "hp": 72.0, "speed": 1.6, "r": 0.9, "dmg": 12.0, "xp": 5,
		"walk": "Walking_A", "wspeed": 1.1, "attack": "Melee_1H_Attack_Chop"},
	"fiend": {"models": ["fiend"], "hp": 40.0, "speed": 1.7, "r": 0.7, "dmg": 9.0, "xp": 4,
		"walk": "Walking_A", "wspeed": 1.1, "attack": "Ranged_Magic_Shoot"},
	"witch": {"models": ["witch"], "hp": 38.0, "speed": 1.5, "r": 0.7, "dmg": 11.0, "xp": 4,
		"walk": "Walking_A", "wspeed": 1.0, "attack": "Ranged_Magic_Raise"},
	"templar": {"models": ["templar"], "hp": 70.0, "speed": 1.5, "r": 0.85, "dmg": 12.0, "xp": 5,
		"walk": "Walking_A", "wspeed": 1.0, "attack": "Melee_1H_Attack_Chop"},
	"cactling": {"models": ["cactito"], "hp": 40.0, "speed": 1.7, "r": 0.75, "dmg": 9.0, "xp": 3,
		"walk": "walk", "wspeed": 1.1, "attack": "attack"},
	"imp": {"models": ["imp"], "hp": 38.0, "speed": 2.0, "r": 0.7, "dmg": 9.0, "xp": 3,
		"walk": "walk", "wspeed": 1.2, "attack": "attack"},
	"magmito": {"models": ["magmito"], "hp": 50.0, "speed": 1.6, "r": 0.8, "dmg": 10.0, "xp": 3,
		"walk": "walk", "wspeed": 1.0, "attack": "attack"},
	"ghost": {"models": ["ghost"], "hp": 34.0, "speed": 2.0, "r": 0.7, "dmg": 11.0, "xp": 3,
		"walk": "walk", "wspeed": 1.0, "attack": "attack"},
	"shaman": {"models": ["shaman"], "hp": 55.0, "speed": 1.4, "r": 0.75, "dmg": 8.0, "xp": 5,
		"walk": "Walking_B", "wspeed": 1.0, "attack": "Ranged_Magic_Summon"},
}

# moves = ataques normales; rage = se suman a media vida (ver bosses.gd)
const BOSSES := [
	{"id": "king", "name": "Rey Zombi", "model": "king", "hp": 1.0, "speed": 1.7, "r": 1.7, "dmg": 1.0,
		"walk": "Walking_A", "run": "Running_A", "attack": "Melee_2H_Slam", "color": Color(1.0, 0.5, 0.15),
		"moves": ["slam", "charge", "double_slam", "leap", "summon"], "rage": ["rain"], "minion": "normal"},
	{"id": "necro", "name": "Archibrujo de Hueso", "model": "necro", "hp": 1.1, "speed": 1.6, "r": 1.3, "dmg": 0.9,
		"walk": "Walking_B", "run": "Running_A", "attack": "Ranged_Magic_Summon", "cast": "Ranged_Magic_Shoot", "summon": "Ranged_Magic_Summon",
		"color": Color(0.7, 0.35, 1.0), "kite": true,
		"moves": ["volley_ring", "spiral", "summon", "rain", "teleport"], "rage": ["cross"], "minion": "skeleton"},
	{"id": "golem", "name": "Gólem de Huesos", "model": "golem", "hp": 1.2, "speed": 1.5, "r": 1.8, "dmg": 1.15,
		"walk": "Walking_A", "run": "Running_A", "attack": "Melee_2H_Attack", "color": Color(0.45, 0.8, 1.0),
		"moves": ["charge", "slam", "cross", "rain", "leap"], "rage": ["double_slam"], "minion": "skeleton"},
	{"id": "butcher", "name": "El Carnicero", "model": "butcher", "hp": 1.15, "speed": 2.0, "r": 1.7, "dmg": 1.1,
		"walk": "Walking_A", "run": "Running_A", "attack": "Melee_2H_Attack", "color": Color(1.0, 0.22, 0.08),
		"moves": ["hook", "cleave", "triple_charge", "pools", "leap"], "rage": ["slam"], "minion": "runner"},
	{"id": "spider_queen", "name": "Reina Araña", "model": "spider_queen", "hp": 0.95, "speed": 2.4, "r": 1.8, "dmg": 0.95,
		"walk": "walk", "run": "run", "attack": "attack", "cast": "cast", "summon": "summon", "color": Color(0.55, 0.9, 0.25), "web": true,
		"moves": ["leap", "pools", "fan", "summon", "charge"], "rage": ["volley_ring"], "minion": "spider"},
	{"id": "wraith", "name": "Señor Espectral", "model": "wraith", "hp": 1.0, "speed": 2.0, "r": 1.5, "dmg": 1.0,
		"walk": "walk", "run": "run", "attack": "attack", "cast": "cast", "summon": "summon", "color": Color(0.35, 0.85, 1.0), "kite": true,
		"moves": ["teleport", "sweep", "cross", "spiral", "summon"], "rage": ["double_slam"], "minion": "ghost"},
	{"id": "demon", "name": "Archidemonio", "model": "demon", "hp": 1.1, "speed": 2.1, "r": 1.7, "dmg": 1.05,
		"walk": "walk", "run": "run", "attack": "attack", "cast": "cast", "summon": "summon", "color": Color(1.0, 0.2, 0.2),
		"moves": ["triple_charge", "fan", "slam", "teleport", "volley_ring"], "rage": ["spiral"], "minion": "bat"},
	{"id": "mushroom", "name": "Rey Hongo", "model": "mushroom", "hp": 1.2, "speed": 1.5, "r": 1.9, "dmg": 0.95,
		"walk": "walk", "run": "run", "attack": "attack", "cast": "cast", "summon": "summon", "color": Color(0.3, 0.65, 1.0),
		"moves": ["pools", "rain", "leap", "summon", "slam"], "rage": ["volley_ring"], "minion": "slime"},
	{"id": "dino", "name": "Saurio Espinoso", "model": "dino", "hp": 1.05, "speed": 2.2, "r": 1.8, "dmg": 1.05,
		"walk": "walk", "run": "run", "attack": "attack", "cast": "cast", "summon": "summon", "color": Color(1.0, 0.75, 0.2),
		"moves": ["charge", "cleave", "sweep", "leap", "fan"], "rage": ["triple_charge"], "minion": "rat"},
	{"id": "cactus", "name": "Cactus Colosal", "model": "cactus", "hp": 1.2, "speed": 1.4, "r": 1.8, "dmg": 1.0,
		"walk": "walk", "run": "run", "attack": "attack", "cast": "cast", "summon": "summon", "color": Color(0.5, 0.9, 0.25),
		"moves": ["volley_ring", "cross", "spiral", "double_slam", "hook"], "rage": ["rain"], "minion": "frog"},
	{"id": "lich", "name": "Rey Lich", "model": "lich", "hp": 1.25, "speed": 1.7, "r": 1.7, "dmg": 1.1,
		"walk": "Walking_B", "run": "Running_A", "attack": "Ranged_Magic_Summon", "cast": "Ranged_Magic_Shoot", "summon": "Ranged_Magic_Summon",
		"color": Color(0.25, 1.0, 0.65), "kite": true,
		"moves": ["summon", "cross", "teleport", "pools", "sweep"], "rage": ["spiral"], "minion": "ghost"},
	{"id": "pharaoh", "name": "Faraón Maldito", "model": "pharaoh", "hp": 1.25, "speed": 1.8, "r": 1.7, "dmg": 1.1,
		"walk": "Walking_B", "run": "Running_A", "attack": "Ranged_Magic_Summon", "cast": "Ranged_Magic_Shoot", "summon": "Ranged_Magic_Summon",
		"color": Color(1.0, 0.8, 0.25),
		"moves": ["fan", "rain", "triple_charge", "summon", "volley_ring"], "rage": ["double_slam"], "minion": "snake"},
	{"id": "magma", "name": "Señor del Magma", "model": "magma", "hp": 1.3, "speed": 1.8, "r": 1.8, "dmg": 1.12,
		"walk": "Walking_A", "run": "Running_A", "attack": "Melee_2H_Slam", "color": Color(1.0, 0.4, 0.08),
		"moves": ["erupt", "rain", "triple_charge", "slam", "leap"], "rage": ["cross"], "minion": "imp"},
	{"id": "engendro", "name": "El Engendro", "model": "engendro", "hp": 1.15, "speed": 1.8, "r": 1.7, "dmg": 1.05,
		"walk": "Walking_A", "run": "Running_A", "attack": "Melee_2H_Slam", "swipe": "Melee_1H_Slash", "cast": "Melee_2H_Slam", "summon": "Flexing", "windup": "Melee_Blocking", "color": Color(0.35, 0.8, 1.0),
		"combo": [["Melee_1H_Stab", "stab"], ["Melee_Block_Attack", "arc"], ["Melee_1H_Stab", "stab"]],
		"moves": ["storm", "combo", "charge", "leap", "summon"], "rage": ["hook"], "minion": "runner"},
	{"id": "caballero", "name": "Caballero Negro", "model": "caballero", "hp": 1.35, "speed": 1.9, "r": 1.9, "dmg": 1.15,
		"walk": "Walking_A", "run": "Running_A", "attack": "Melee_2H_Slam", "swipe": "Melee_1H_Slash", "cast": "Melee_2H_Slam", "summon": "Flexing", "windup": "Melee_Blocking", "color": Color(1.0, 0.45, 0.14),
		"combo": [["Melee_1H_Slash", "arc"], ["Melee_Block_Attack", "arc"], ["Melee_2H_Slam", "slam"]],
		"moves": ["combo", "bulwark", "cross", "erupt", "leap"], "rage": ["triple_charge"], "minion": "imp"},
	{"id": "orco", "name": "Orco Brutal", "model": "orco", "hp": 1.1, "speed": 2.2, "r": 1.7, "dmg": 1.05,
		"walk": "Walking_A", "run": "Running_A", "attack": "Melee_2H_Slam", "swipe": "Melee_2H_Attack", "cast": "Melee_2H_Attack", "summon": "Flexing", "color": Color(0.55, 0.95, 0.25),
		"combo": [["Melee_1H_Slash", "arc"], ["Melee_2H_Attack", "arc"], ["Melee_2H_Slam", "slam"]],
		"moves": ["combo", "axethrow", "warcry", "charge", "leap"], "rage": ["double_slam"], "minion": "runner"},
	{"id": "hielo", "name": "Gólem de Hielo", "model": "hielo", "hp": 1.3, "speed": 1.6, "r": 1.9, "dmg": 1.12, "ice": true,
		"walk": "Walking_A", "run": "Running_A", "attack": "Melee_2H_Slam", "swipe": "Melee_2H_Attack", "cast": "Melee_2H_Slam", "summon": "Flexing", "color": Color(0.45, 0.85, 1.0),
		"combo": [["Melee_2H_Attack", "arc"], ["Melee_1H_Slash", "arc"], ["Melee_2H_Slam", "slam"]],
		"moves": ["glacier", "rain", "cleave", "combo", "slam"], "rage": ["triple_charge"], "minion": "skeleton"},
	{"id": "vampiro", "name": "Señor Vampiro", "model": "vampiro", "hp": 1.0, "speed": 2.3, "r": 1.5, "dmg": 1.0,
		"walk": "Walking_A", "run": "Running_A", "attack": "Melee_1H_Attack_Chop", "swipe": "Melee_1H_Attack_Slice_Horizontal", "cast": "Ranged_Magic_Raise", "summon": "Ranged_Magic_Spellcasting_Long", "leap": "Melee_1H_Attack_Jump_Chop", "color": Color(1.0, 0.1, 0.22),
		"combo": [["Melee_1H_Attack_Slice_Diagonal", "arc"], ["Melee_1H_Attack_Stab", "stab"], ["Melee_1H_Attack_Jump_Chop", "slam"]],
		"moves": ["bats", "drain", "teleport", "combo", "fan"], "rage": ["spiral"], "minion": "bat"},
	{"id": "automata", "name": "Autómata Oxidado", "model": "automata", "hp": 1.25, "speed": 1.7, "r": 1.8, "dmg": 1.08,
		"walk": "Walking_A", "run": "Running_A", "attack": "Melee_Unarmed_Smash", "swipe": "Melee_Unarmed_Punch", "cast": "Flexing", "summon": "Flexing", "color": Color(1.0, 0.55, 0.2), "rocket": true,
		"combo": [["Melee_Unarmed_Punch", "stab"], ["Melee_Unarmed_Kick", "arc"], ["Melee_Unarmed_Smash", "slam"]],
		"moves": ["steam", "sweep", "rain", "combo", "charge"], "rage": ["double_slam"], "minion": "bomber"},
]
# vida y daño base segun que jefe de la partida es (1.º a 5.º)
const BOSS_SLOT_HP := [600.0, 800.0, 1100.0, 1050.0, 1350.0]
const BOSS_SLOT_DMG := [20.0, 21.0, 26.0, 28.0, 30.0]

# ------------------------------------------------------------------ OLEADAS
## Mapas. special: enemigos que pueden salir; bosses: jefes sorteados; final: el de la oleada 20.
## hp/dmg/gold se multiplican con los de la dificultad.
const CHAPTERS := [
	{"id": "pradera", "name": "Pradera Maldita", "color": Color("#7ad85a"), "hp": 1.0, "dmg": 1.0, "gold": 1.0,
		"desc": "Donde empezó todo. Hordas de zombis entre árboles y flores.", "short": "Ninguno",
		"normal": ["zA", "zB", "zC", "zD"], "special": ["runner", "rat", "bat", "frog", "slime", "spider", "snake", "skeleton", "archer", "brute", "bomber", "shaman", "wolf", "orc", "witch"],
		"bosses": [3, 4, 7, 9, 13, 15], "final": 0},
	{"id": "cementerio", "name": "Cementerio Olvidado", "color": Color("#6ad8d0"), "hp": 1.3, "dmg": 1.12, "gold": 1.2,
		"desc": "De noche los muertos no descansan. Esqueletos, fantasmas y brujos.", "short": "Manos de hueso",
		"normal": ["gA", "gB", "skel", "zD"], "special": ["runner", "bat", "skeleton", "ghost", "spitter", "spider", "archer", "brute", "bomber", "shaman", "rat", "wolf", "bear", "witch", "templar"],
		"bosses": [1, 2, 5, 17, 16, 13], "final": 10},
	{"id": "desierto", "name": "Dunas Ardientes", "color": Color("#ffb648"), "hp": 1.6, "dmg": 1.25, "gold": 1.4,
		"desc": "Momias, serpientes y cactus vivos bajo un sol que quema.", "short": "Tormentas",
		"normal": ["mA", "mB"], "special": ["cactling", "snake", "rat", "bat", "runner", "spider", "spitter", "skeleton", "bomber", "brute", "archer", "ninja", "templar", "orc"],
		"bosses": [9, 8, 6, 3, 18, 15], "final": 11},
	{"id": "volcan", "name": "Corazón del Volcán", "color": Color("#ff6a3a"), "hp": 2.2, "dmg": 1.5, "gold": 1.7,
		"desc": "Tierra partida por la lava. Todo aquí arde y quiere quemarte.", "short": "Erupciones",
		"normal": ["vA", "vB", "vC"], "special": ["imp", "magmito", "runner", "bat", "skeleton", "bomber", "brute", "spitter", "spider", "archer", "shaman", "fiend", "ninja", "bear"],
		"bosses": [12, 6, 8, 17, 18, 15], "final": 14},
	{"id": "cumbres", "name": "Cumbres Heladas", "color": Color("#8fd4ff"), "hp": 4.6, "dmg": 2.3, "gold": 2.0,
		"desc": "Nieve, hielo y ventiscas. El frío también quiere matarte.", "short": "Carámbanos",
		"normal": ["hA", "hB", "hC"], "special": ["wolf", "runner", "skeleton", "archer", "ghost", "bear", "bat", "brute", "orc", "witch", "ninja", "shaman"],
		"bosses": [15, 13, 8, 5, 18, 2], "final": 16},
	{"id": "ciudadela", "name": "Ciudadela Caída", "color": Color("#c080ff"), "hp": 7.0, "dmg": 2.9, "gold": 2.4,
		"desc": "El castillo del Señor Vampiro. Nadie ha salido con vida.", "short": "Trampas de púas",
		"normal": ["cA", "cB", "cC"], "special": ["templar", "ninja", "fiend", "witch", "archer", "ghost", "bat", "brute", "skeleton", "bomber", "spitter", "imp"],
		"bosses": [14, 1, 2, 10, 5, 6], "final": 17},
]

const FINAL_WAVE := 20
const MAX_ALIVE := 52
const BOSS_WAVES := {4: 0, 8: 1, 12: 2, 16: 3, 20: 4}
const WAVE_MAX_TIME := 40.0


static func wave_min_time(w: int) -> float:
	return 16.0 + 0.6 * w


# hp/dmg/spd/count multiplican a los enemigos. tip = equipo con el que se puede jugar.
const DIFFICULTY := [
	{"name": "Normal", "hp": 2.1, "dmg": 1.55, "spd": 1.0, "count": 1.0, "gold": 1.0, "xp": 1.0, "color": Color("#4ade6a"),
		"loot": 2, "tip": "Para equipo blanco y azul"},
	{"name": "Difícil", "hp": 8.0, "dmg": 3.5, "spd": 1.08, "count": 1.15, "gold": 2.0, "xp": 1.8, "color": Color("#ffb02a"),
		"loot": 2, "tip": "Azul al máximo o morado · rango 3"},
	{"name": "Pesadilla", "hp": 28.0, "dmg": 8.5, "spd": 1.16, "count": 1.3, "gold": 4.0, "xp": 3.0, "color": Color("#ff4a4a"),
		"loot": 3, "tip": "Los jefes pueden soltar legendarios"},
]


static func wave_count(w: int) -> int:
	return mini(12 + w * 4, 52)


## Multiplicador de vida de los enemigos en la oleada w.
static func wave_hp(w: int) -> float:
	return (1.0 + 0.30 * (w - 1) + 0.04 * pow(w - 1, 2)) * pow(1.16, maxi(0, w - FINAL_WAVE))


static func wave_dmg(w: int) -> float:
	return (1.0 + 0.09 * (w - 1)) * pow(1.18, maxi(0, w - FINAL_WAVE))


static func wave_speed(w: int) -> float:
	return minf(1.0 + 0.012 * (w - 1), 1.22)


## Enemigos especiales: [desde que oleada puede salir, peso]. Cada oleada sortea unos cuantos.
const SPECIALS := {
	"cactling": [1, 2.2], "imp": [1, 1.8], "magmito": [2, 1.8], "runner": [1, 3.0], "rat": [1, 2.4], "bat": [1, 2.2], "frog": [1, 1.6],
	"skeleton": [2, 3.0], "slime": [2, 1.6], "spider": [2, 2.0], "snake": [3, 1.3],
	"spitter": [3, 1.6], "archer": [4, 1.4], "ghost": [4, 1.8], "brute": [5, 1.4],
	"bomber": [5, 1.4], "shaman": [7, 0.7],
	"wolf": [5, 1.6], "orc": [9, 1.2], "witch": [7, 1.1], "bear": [9, 1.1], "templar": [7, 1.1], "ninja": [6, 1.2], "fiend": [5, 1.4],
}


## Mezcla de una oleada: enemigos normales mas algunos especiales elegidos al azar.
## prev = especiales de la oleada anterior, que entran solo si no alcanzan los otros.
static func wave_mix(w: int, prev: Array = [], allowed: Array = []) -> Array:
	var fresh: Array = []
	var used: Array = []
	for k in SPECIALS:
		if w >= SPECIALS[k][0] and (allowed.is_empty() or allowed.has(k)):
			(used if prev.has(k) else fresh).append(k)
	fresh.shuffle()
	used.shuffle()
	var n := mini(2 + w / 3, 6)
	var mix: Array = [["normal", 7.0]]
	for k in (fresh + used).slice(0, n):
		mix.append([k, SPECIALS[k][1]])
	return mix


static func pick_kind(mix: Array) -> String:
	var total := 0.0
	for k in mix:
		total += k[1]
	var r := randf() * total
	for k in mix:
		r -= k[1]
		if r <= 0.0:
			return k[0]
	return "normal"


# ------------------------------------------------------------------ COFRES
# odds = probabilidad de [Común, Raro, Épico, Legendario]
const CHESTS := [
	{"id": "wood", "name": "Cofre de madera", "cost": 200, "odds": [0.62, 0.30, 0.07, 0.01], "model": "chest_1",
		"color": Color("#c2873a"), "pity": 0, "pity_min": 0, "desc": "Equipo básico"},
	{"id": "silver", "name": "Cofre de plata", "cost": 650, "odds": [0.20, 0.52, 0.24, 0.04], "model": "chest_2",
		"color": Color("#b8c8e0"), "pity": 8, "pity_min": 2, "desc": "Equipo de calidad"},
	{"id": "gold", "name": "Cofre dorado", "cost": 1600, "odds": [0.0, 0.40, 0.48, 0.12], "model": "chest_3",
		"color": Color("#ffb02a"), "pity": 6, "pity_min": 3, "desc": "Los mejores premios"},
]


const PACK_SIZE := 5


## Probabilidades al comprar x5: un poco mas de epicos (+3%) y legendarios (+1%).
static func pack_odds(odds: Array) -> Array:
	var out := odds.duplicate()
	var low := 0
	while out[low] <= 0.0:
		low += 1
	out[low] -= 0.04
	out[2] += 0.03
	out[3] += 0.01
	return out


## Botin del jefe numero b (0 el primero). Los legendarios solo caen en Pesadilla;
## en Normal ese hueco es de raros y en Dificil de epicos.
static func boss_odds(b: int, d := 0) -> Array:
	var common := maxf(0.10, 0.45 - 0.07 * b)
	var epic := 0.12 + 0.04 * b
	var legend := 0.03 + 0.015 * b
	if d == 0:
		return [common, 1.0 - common - epic, epic, 0.0]
	if d == 1:
		return [common, 1.0 - common - epic - legend, epic + legend, 0.0]
	return [common * 0.5, 1.0 - common * 0.5 - epic - legend * 2.0, epic, legend * 2.0]


static func roll_odds(odds: Array, min_rarity := 0) -> int:
	var r := randf()
	var acc := 0.0
	for i in range(odds.size()):
		acc += odds[i]
		if r <= acc:
			return maxi(i, min_rarity)
	return maxi(odds.size() - 1, min_rarity)


## El arma que sale siempre es de la rama indicada.
static func random_item(odds: Array, min_rarity := 0, hero_id := NOVICE) -> Dictionary:
	var types: Array = []
	for t in ITEMS.keys():
		if ITEMS[t].slot != "arma":
			types.append(t)
	var mine := weapons_for(hero_id)
	# las armas salen 3 de cada 8 veces
	for i in range(3):
		types.append(mine[i % mine.size()])
	return give_set({"type": types[randi() % types.size()], "r": roll_odds(odds, min_rarity), "lvl": 1})


# ------------------------------------------------------------------ CONJUNTOS
## Las piezas raras o mejores pertenecen a un conjunto. Llevar 2, 4 o 6 del mismo da bonos.
const SETS := {
	"fenix": {"name": "Fénix", "color": Color("#ff7a3a"), "icon": "set_fenix", "b2": {"hpp": 0.10}, "b4": {"atkp": 0.10},
		"t": ["+10% de vida", "+10% de daño", "Revives una vez por partida con la mitad de la vida"]},
	"tormenta": {"name": "Tormenta", "color": Color("#6ac8ff"), "icon": "set_tormenta", "b2": {"crit": 0.06}, "b4": {"atkp": 0.12},
		"t": ["+6% de crítico", "+12% de daño", "Tus críticos lanzan rayos a los enemigos cercanos"]},
	"coloso": {"name": "Coloso", "color": Color("#c8a06a"), "icon": "set_coloso", "b2": {"def": 5.0}, "b4": {"hpp": 0.18},
		"t": ["+5 de defensa", "+18% de vida", "Al recibir un golpe sueltas una onda que aplasta"]},
	"viento": {"name": "Viento", "color": Color("#7ae8b0"), "icon": "set_viento", "b2": {"spd": 0.07}, "b4": {"cdr": 0.08},
		"t": ["+7% de velocidad de ataque", "Los poderes recargan un 8% antes", "Esquivas 1 de cada 5 golpes"]},
	"vampiro": {"name": "Vampiro", "color": Color("#e8406a"), "icon": "set_vampiro", "b2": {"atkp": 0.07}, "b4": {"crit": 0.08},
		"t": ["+7% de daño", "+8% de crítico", "Cada enemigo eliminado te devuelve vida"]},
}


static func give_set(it: Dictionary) -> Dictionary:
	if it.r >= 1 and not it.has("set"):
		it["set"] = SETS.keys()[randi() % SETS.size()]
	return it


# ------------------------------------------------------------------ TRAJES
## Cambian los colores de toda la ropa sin tocar las estadisticas. need = lo que hay que hacer para ganarlos:
## ["map", mapa, dificultades ganadas] o [contador de goals.gd, cantidad].
const SKINS := {
	"bosque": {"name": "Guardabosques", "need": ["map", 0, 1], "how": "Gana en la Pradera Maldita", "col": {"cloth": "3f7a34", "cloth2": "2c3a20", "leather": "6a4526", "metal": "a8b48a", "metal2": "4e5c3a", "trim": "e0c878", "gem": "9aff5a", "fur": "8a7a50"}},
	"tumba": {"name": "Sepulturero", "need": ["map", 1, 1], "how": "Gana en el Cementerio Olvidado", "col": {"cloth": "3c4a5c", "cloth2": "20262e", "leather": "3a3038", "metal": "b8c8c4", "metal2": "4a5a62", "trim": "7affd0", "gem": "3affb0", "fur": "6a7478"}},
	"arena": {"name": "Faraón", "need": ["map", 2, 1], "how": "Gana en las Dunas Ardientes", "col": {"cloth": "f0e4c4", "cloth2": "1c6a8a", "leather": "a8743a", "metal": "ffc83a", "metal2": "b8801c", "trim": "2ab0d0", "gem": "ff5a3a", "fur": "e8d8a8"}},
	"brasa": {"name": "Hijo del Volcán", "need": ["map", 3, 1], "how": "Gana en el Corazón del Volcán", "ember": "ff6a1a", "col": {"cloth": "8a1c10", "cloth2": "1c0e10", "leather": "2a1614", "metal": "3a2c30", "metal2": "1e1418", "trim": "ff7a1a", "gem": "ffb03a", "fur": "4a2018"}},
	"glaciar": {"name": "Señor del Hielo", "need": ["map", 4, 1], "how": "Gana en las Cumbres Heladas", "ember": "9ae0ff", "col": {"cloth": "d8ecff", "cloth2": "4a7ab0", "leather": "5a7088", "metal": "a8dcff", "metal2": "4a8ac8", "trim": "ffffff", "gem": "3ac8ff", "fur": "ffffff"}},
	"sangre": {"name": "Cazador de Vampiros", "need": ["map", 5, 1], "how": "Gana en la Ciudadela Caída", "ember": "ff2a4a", "col": {"cloth": "16121a", "cloth2": "5a0a18", "leather": "1e1618", "metal": "5a5664", "metal2": "28242e", "trim": "e01a34", "gem": "ff1a3a", "fur": "3a0a14"}},
	"sombra": {"name": "Sombra", "need": ["kills", 10000], "how": "Elimina 10.000 enemigos", "ember": "a84aff", "col": {"cloth": "1a1428", "cloth2": "0e0a18", "leather": "1c1626", "metal": "3a2c5a", "metal2": "1c1430", "trim": "b05aff", "gem": "d08aff", "fur": "2a1e40"}},
	"jade": {"name": "Dragón de Jade", "need": ["bosses", 40], "how": "Derrota a 40 jefes", "ember": "5affb0", "col": {"cloth": "0e5a48", "cloth2": "0a2a28", "leather": "3a2a1a", "metal": "3ac88a", "metal2": "147a58", "trim": "ffd86a", "gem": "ff4a5a", "fur": "c8f0d8"}},
	"reto": {"name": "Retador", "need": ["challenges", 5], "how": "Completa 5 retos", "ember": "ffd23a", "col": {"cloth": "1a2a7a", "cloth2": "101638", "leather": "2a2238", "metal": "f0f4ff", "metal2": "8a98c8", "trim": "ffd23a", "gem": "3a9aff", "fur": "e8ecff"}},
	"rey": {"name": "Rey Dorado", "need": ["=stars", 18], "how": "Consigue las 18 estrellas del mapa", "ember": "ffe27a", "col": {"cloth": "fff0c8", "cloth2": "c8901c", "leather": "8a5a1c", "metal": "ffd24a", "metal2": "d0901c", "trim": "ffffff", "gem": "ff3a8a", "fur": "fff6dc"}},
}


# ------------------------------------------------------------------ MASCOTAS
## perk = bono fijo para el heroe a nivel 1 (crece 6 % por nivel). dmg = golpe base; ver pets.gd
const PETS := {
	"raptor": {"view": 0.92, "name": "Garra", "r": 0, "color": Color("#3ad0c0"), "perk": {"spd": 0.03}, "dmg": 9.0,
		"desc": "Velociraptor. Salta de presa en presa a dentelladas y te trae las gemas", "perk_name": "velocidad de ataque"},
	"hueso": {"view": 1.1, "name": "Sepulcro", "r": 0, "color": Color("#c8d4e8"), "perk": {"def": 2.0}, "dmg": 10.0,
		"desc": "Guerrero de hueso. Gira con su hacha y corta a todos los que tenga cerca", "perk_name": "defensa"},
	"tricera": {"view": 0.9, "name": "Ariete", "r": 1, "color": Color("#8a8ae8"), "perk": {"hpp": 0.06}, "dmg": 14.0,
		"desc": "Triceratops. Embiste en línea recta y aparta a la horda", "perk_name": "vida"},
	"toro": {"view": 0.95, "name": "Infierno", "r": 2, "color": Color("#ff8a3a"), "perk": {"atkp": 0.07}, "dmg": 15.0,
		"desc": "Toro de brasas. Patea el suelo y aturde a los que lo rodean", "perk_name": "daño"},
	"glacial": {"view": 1.1, "name": "Escarcha", "r": 2, "color": Color("#8adcff"), "perk": {"def": 6.0}, "dmg": 15.0,
		"desc": "Gólem de hielo. Golpea el suelo y brota una hilera de púas heladas", "perk_name": "defensa"},
	"rex": {"view": 0.88, "name": "Tirano", "r": 3, "color": Color("#ff5a3a"), "perk": {"atkp": 0.12}, "dmg": 30.0,
		"desc": "T-Rex. Mordiscos brutales y un rugido que deja débil a la horda", "perk_name": "daño"},
}
# mascotas de versiones anteriores -> su equivalente de ahora (para no perder lo conseguido)
const PET_OLD := {
	"huesitos": "raptor", "pinchin": "hueso", "hongo": "tricera", "fantasma": "glacial", "dino": "toro", "diablillo": "rex",
	"perro": "raptor", "abeja": "hueso", "panda": "tricera", "pinguino": "glacial", "tigre": "toro", "leon": "rex",
	"guiverno": "hueso", "fenix": "tricera", "mamut": "glacial", "hidra": "toro", "dragon": "rex", "sable": "raptor",
	"grifo": "hueso", "wendigo": "tricera", "lobo": "glacial", "licantropo": "toro", "corcel": "rex",
}
const EGG_COST := 1500
const EGG_ODDS := [0.50, 0.33, 0.14, 0.03]
const EGG_PITY := 8           # epica o mejor asegurada
const PET_MAX_DUP := 5        # repetidas que suben el tope de nivel (5 -> 30)


static func pet_cost(id: String, lvl: int) -> int:
	return int((90 + 45 * PETS[id].r) * pow(lvl, 1.2))


static func pet_mult(lvl: int) -> float:
	return 1.0 + 0.06 * (lvl - 1)


## Nivel en que la mascota pasa a su segunda y tercera forma.
const PET_FORMS := [1, 10, 20]
const PET_FORM_DMG := [1.0, 1.3, 1.7]


static func pet_form(lvl: int) -> int:
	return 1 + int(lvl >= PET_FORMS[1]) + int(lvl >= PET_FORMS[2])


static func pet_pic(id: String, form: int) -> String:
	return "pet_" + id + ("" if form <= 1 else "_%d" % form)


static func pet_perk(id: String, lvl: int) -> Dictionary:
	var out := {}
	for k in PETS[id].perk:
		out[k] = PETS[id].perk[k] * pet_mult(lvl)
	return out


# ------------------------------------------------------------------ PROGRESION DEL PERSONAJE
const HERO_MAX_LEVEL := 50
const RESET_POINTS_COST := 250
const POINT_ORDER := ["hp", "str", "agi", "crit", "int", "def"]     # en el orden del hexagono, desde arriba
const POINT_MAX := 30
const ATTRS := {
	"hp": {"name": "Vitalidad", "short": "VIT", "icon": "a_hp", "color": Color("#ff6a7a")},
	"str": {"name": "Fuerza", "short": "FUE", "icon": "a_str", "color": Color("#ff9a4a")},
	"agi": {"name": "Agilidad", "short": "AGI", "icon": "a_agi", "color": Color("#6ae88a")},
	"crit": {"name": "Precisión", "short": "PRE", "icon": "a_crit", "color": Color("#ffd84a")},
	"int": {"name": "Inteligencia", "short": "INT", "icon": "a_int", "color": Color("#b48aff")},
	"def": {"name": "Defensa", "short": "DEF", "icon": "a_def", "color": Color("#6ac0ff")},
}
## De donde saca el daño cada clase. El aventurero usa el mas alto de los tres que tenga.
const MAIN_ATTR := {"knight": "str", "barbarian": "str", "rogue": "agi", "mage": "int", "ranger": "agi", "necro": "int"}
const MAIN_DMG := {"str": 0.85, "agi": 0.65, "int": 0.85}     # la agilidad da menos porque ademas acelera los golpes


static func main_attr(cls: String, pts := {}) -> String:
	if MAIN_ATTR.has(cls):
		return MAIN_ATTR[cls]
	var best := "str"
	for k in ["agi", "int"]:
		if int(pts.get(k, 0)) > int(pts.get(best, 0)):
			best = k
	return best


## Lo que suman los atributos de un heroe a sus estadisticas.
static func attr_stats(cls: String, pts: Dictionary) -> Dictionary:
	var m := main_attr(cls, pts)
	return {
		"hp": 6.0 * int(pts.get("hp", 0)),
		"atk": float(MAIN_DMG[m]) * int(pts.get(m, 0)),
		"spd": 0.005 * int(pts.get("agi", 0)),
		"crit": 0.003 * int(pts.get("crit", 0)),
		"cdr": 0.002 * int(pts.get("int", 0)),
		"def": 0.5 * int(pts.get("def", 0)),
	}


static func attr_text(cls: String, k: String) -> String:
	var mine: bool = MAIN_ATTR.get(cls, "") == k
	match k:
		"hp": return "Más vida para aguantar los golpes."
		"def": return "Cada golpe que recibes te quita menos."
		"crit": return "Más probabilidad de golpes críticos, que hacen el doble de daño."
	if cls == NOVICE:
		return {"str": "El daño de Guerreros y Bárbaros.", "agi": "Atacas más rápido. Da daño a Dagas y Pistoleros.",
			"int": "El daño de Magos y Nigromantes. Recarga antes los poderes."}[k] + " Sin clase, tu daño sale del más alto de los tres."
	match k:
		"str": return "Es tu daño: suben tus golpes y todos tus poderes." if mine else "No sube tu daño: el tuyo sale de la %s." % ATTRS[MAIN_ATTR[cls]].name
		"agi": return "Es tu daño, y además atacas más rápido." if mine else "Atacas más rápido. No sube el daño de cada golpe."
	return "Es tu daño: toda tu magia pega más y recarga antes." if mine else "Tus poderes recargan antes. No sube tu daño."


## Siguiente punto de un reparto equilibrado para esa clase.
static func advise(cls: String, pts: Dictionary) -> String:
	var w := {"hp": 2.0, "def": 1.0, "crit": 1.0, "agi": 0.6, "str": 0.0, "int": 0.3}
	w[main_attr(cls, pts)] = 3.0
	if cls in ["rogue", "ranger"]:
		w["crit"] = 2.0
	if cls == "knight":
		w["def"] = 2.0
	var best := ""
	var low := 1e9
	for k in POINT_ORDER:
		if w[k] <= 0.0 or int(pts.get(k, 0)) >= POINT_MAX:
			continue
		var v: float = (int(pts.get(k, 0)) + 1) / w[k]
		if v < low:
			low = v
			best = k
	return best


static func hero_xp_need(l: int) -> int:
	return int(90 + 38 * pow(l, 1.45))


# ------------------------------------------------------------------ EFECTOS DEL EQUIPO POR NIVEL
const GEAR_TIERS := [5, 10, 20, 30]
const WEAPON_FX_NAMES := ["Filo brillante", "Chispas de energía", "Aura del arma", "Llama eterna"]
const BODY_FX_NAMES := ["Resplandor", "Círculo rúnico", "Chispas orbitales", "Aura legendaria"]


static func gear_tier(item: Dictionary) -> int:
	var t := 0
	for th in GEAR_TIERS:
		if item.lvl >= th:
			t += 1
	return t


static func gear_fx_names(slot: String) -> Array:
	return WEAPON_FX_NAMES if slot == "arma" else BODY_FX_NAMES


# ------------------------------------------------------------------ FUSION
const FUSE_N := 3                        # piezas iguales que hacen una de la rareza siguiente
const FUSE_COST := [300, 1200, 5000]      # oro segun la rareza que se fusiona
const MAX_STARS := 5                     # solo legendarias: una repetida = una estrella
const STAR_COST := 3000
const STAR_BONUS := 0.06


static func stars(item: Dictionary) -> int:
	return int(item.get("s", 0))


static func item_stats(item: Dictionary) -> Dictionary:
	var base: Dictionary = ITEMS[item.type].stats
	var m: float = RARITY[item.r].mult * (1.0 + LEVEL_GROWTH * (item.lvl - 1)) * (1.0 + STAR_BONUS * stars(item))
	var out := {}
	for k in base.keys():
		out[k] = base[k] * m
	return out


static func upgrade_cost(item: Dictionary) -> int:
	return int((18 + 12 * pow(item.lvl, 1.25)) * (1.0 + 0.6 * item.r))


static func max_level(item: Dictionary) -> int:
	return 10 + 10 * item.r


static func sell_value(item: Dictionary) -> int:
	return int(12 * (1 + item.r * 2.2) * (1 + 0.6 * (item.lvl - 1)) * (1 + stars(item)))


static func fmt_stat(k: String, v: float) -> String:
	if k in ["crit", "spd", "cdr", "atkp"]:
		return "+%d%% %s" % [int(round(v * 100.0)), STAT_NAMES[k]]
	return "+%d %s" % [int(round(v)), STAT_NAMES[k]]
