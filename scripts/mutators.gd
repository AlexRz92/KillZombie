extends RefCounted
## Retos: partidas con reglas especiales. Uno cambia cada dia y otro cada semana, iguales para todo el mundo.
## El mapa sale de entre los que ya se han abierto.

const Data = preload("res://scripts/data.gd")

const MODS := {
	"vidrio": {"name": "Cristal", "icon": "s_fury", "desc": "Haces el doble de daño y recibes casi el doble"},
	"enjambre": {"name": "Enjambre", "icon": "u_skull", "desc": "Muchos más enemigos, pero más débiles"},
	"gigantes": {"name": "Gigantes", "icon": "s_heart", "desc": "Pocos enemigos, enormes y muy duros"},
	"prisa": {"name": "Frenesí", "icon": "s_boots", "desc": "Todos corren más, tú también"},
	"sequia": {"name": "Sequía", "icon": "meat", "desc": "Sin pociones ni curación entre oleadas"},
	"rayos": {"name": "Tormenta", "icon": "s_bolt", "desc": "Caen rayos donde pisas: no te quedes quieto"},
	"jefes": {"name": "Desfile", "icon": "u_crown", "desc": "Un jefe cada tres oleadas"},
	"bombas": {"name": "Muerte explosiva", "icon": "s_mines", "desc": "Los enemigos revientan al morir. Aléjate"},
	"arsenal": {"name": "Arsenal", "icon": "chest_3", "desc": "Empiezas con tres poderes al nivel 3"},
}
const KINDS := {
	"dia": {"name": "RETO DEL DÍA", "mods": 2, "wave": 10, "reward": {"gold": 900, "eggs": 1}},
	"semana": {"name": "RETO DE LA SEMANA", "mods": 3, "wave": 15, "reward": {"gold": 3000, "eggs": 2, "chest": "gold"}},
}

var g
var on := {}                 # {id: true} de la partida
var kind := ""
var bolt_t := 4.0
var blasts: Array = []


## El periodo actual de ese reto: dia o semana.
static func stamp(k: String) -> int:
	var d: int = Save.goal.today()
	return d if k == "dia" else int((d + 3) / 7.0)


static func plan(k: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([k, stamp(k), "killzone"])
	var ids: Array = MODS.keys()
	var mods: Array = []
	while mods.size() < int(KINDS[k].mods):
		var id: String = ids[rng.randi() % ids.size()]
		ids.erase(id)
		# dos reglas que se anulan no salen juntas
		if id == "enjambre":
			ids.erase("gigantes")
		elif id == "gigantes":
			ids.erase("enjambre")
		mods.append(id)
	var open := 0
	while open + 1 < Data.CHAPTERS.size() and Save.map_open(open + 1):
		open += 1
	return {"kind": k, "mods": mods, "map": rng.randi() % (open + 1), "wave": KINDS[k].wave}


static func done(k: String) -> bool:
	return int(Save.goals.runs.get(k, -1)) == stamp(k)


static func left_text(k: String) -> String:
	var h: int = Save.goal.hours_left()
	if k == "dia":
		return "Cambia en %d h" % h
	var d: int = 6 - (Save.goal.today() + 3) % 7
	return "Cambia en %d día%s" % [d, "" if d == 1 else "s"] if d > 0 else "Cambia en %d h" % h


func setup(game) -> void:
	g = game
	on = {}
	kind = ""
	if Save.challenge.is_empty():
		return
	kind = Save.challenge.kind
	for m in Save.challenge.mods:
		on[m] = true


func start() -> void:
	if on.has("vidrio"):
		g.dmg_mult *= 2.0
	if on.has("prisa"):
		g.speed *= 1.18
	if on.has("arsenal"):
		var pool: Array = Data.SKILL_POOL[g.hero_id].filter(func(s): return s != "slash")
		pool.shuffle()
		for s in pool.slice(0, 3):
			g.skills[s] = 3
			g.timers[s] = 0.5


func count() -> float:
	return 1.75 if on.has("enjambre") else (0.5 if on.has("gigantes") else 1.0)


func spawned(z: Dictionary) -> void:
	if on.has("enjambre"):
		z.maxhp *= 0.55
		z.dmg *= 0.75
	if on.has("gigantes"):
		z.maxhp *= 2.6
		z.dmg *= 1.35
		z.r *= 1.3
		z["big"] = 1.45
		z.c.model.scale *= 1.45
		z.c.shadow.scale *= 1.4
	# mas duros que en la aventura: la partida es mas corta
	if kind != "":
		z.maxhp *= 1.5
		z.dmg *= 1.35
	if on.has("prisa"):
		z.speed *= 1.35
	z.hp = z.maxhp


func taken() -> float:
	return 1.8 if on.has("vidrio") else 1.0


func died(z: Dictionary) -> void:
	if not on.has("bombas") or z.boss or blasts.size() > 14:
		return
	blasts.append([0.75, z.pos, z.dmg])
	g.fx.telegraph(z.pos, 1.7, 0.75, Color(1.0, 0.5, 0.15, 0.9))


func update(delta: float) -> void:
	if on.is_empty():
		return
	for b in blasts:
		b[0] -= delta
		if b[0] <= 0.0:
			g.fx.blast(b[1], 1.7, Color(1.0, 0.8, 0.3), Color(0.95, 0.3, 0.03))
			Sfx.play("boom", -14.0)
			if g.pos.distance_to(b[1]) < 1.9:
				g._hurt(b[2] * 0.8)
			for o in g.enemies:
				if not o.dead and not o.boss and o.pos.distance_to(b[1]) < 1.7 + o.r:
					g._hit(o, o.maxhp * 0.18, (o.pos - b[1]).normalized() * 5.0, false)
	blasts = blasts.filter(func(b): return b[0] > 0.0)
	if on.has("rayos") and g.wave > 0:
		bolt_t -= delta
		if bolt_t <= 0.0:
			bolt_t = randf_range(2.2, 3.4)
			var p: Vector2 = g.pos + g.joy_vec * 1.6
			g.fx.telegraph(p, 1.7, 0.95, Color(0.7, 0.85, 1.0, 0.95))
			g.bosses._later({"dead": false}, 0.95, func():
				var b := Vector3(p.x, 0.2, p.y)
				g.fx.bolt(b + Vector3(1.5, 15.0, -2.0), b)
				g.fx.ring(p, 1.9, Color(0.7, 0.88, 1.0), 0.3, 0.1, 0.3)
				g.fx.scorch(p, 1.2)
				Sfx.play("bolt", -4.0)
				if g.pos.distance_to(p) < 1.8:
					g._hurt(12.0 * Data.wave_dmg(maxi(g.wave, 1)) * g.diff.dmg * g.chapter.dmg)
				for o in g.enemies:
					if not o.dead and not o.boss and o.pos.distance_to(p) < 1.7 + o.r:
						g._hit(o, o.maxhp * 0.5, Vector2.ZERO, false))
