extends RefCounted
## Las armas legendarias llevan un elemento: cada pocos golpes lo sueltan sobre el enemigo.

const INFO := {
	"espada": ["luz", "Luz sagrada"], "lanza": ["rayo", "Rayo"], "mandoble": ["sombra", "Tajo oscuro"], "hacha": ["hielo", "Escarcha"], "martillo": ["tierra", "Temblor"],
	"maza": ["fuego", "Fuego"], "dagas": ["veneno", "Veneno"], "katana": ["sangre", "Robo de vida"], "garras": ["fuego", "Fuego"], "baston": ["fuego", "Sol ardiente"],
	"cetro": ["rayo", "Rayo arcano"], "arco": ["fuego", "Balas de fuego"], "ballesta": ["rayo", "Virote de trueno"], "baculo": ["alma", "Alma errante"], "guadana": ["sangre", "Cosecha"],
}
const DESC := {
	"luz": "Una columna de luz hiere y te cura un poco", "rayo": "Un rayo salta a 3 enemigos", "sombra": "Un segundo tajo oscuro corta alrededor", "hielo": "Congela a los que estén cerca",
	"tierra": "El suelo estalla y los lanza por el aire", "fuego": "Estalla en llamas y deja el suelo ardiendo", "veneno": "Deja un charco que envenena", "sangre": "Te devuelve vida", "alma": "Suelta un alma que persigue a otro",
}
const WAIT := 0.9

var g
var kind := ""
var cd := 0.0


func setup(game) -> void:
	g = game
	var w = Save.weapon_item()
	if w != null and int(w.r) >= 3 and INFO.has(w.type):
		kind = INFO[w.type][0]


func update(delta: float) -> void:
	cd -= delta


## Se llama con cada golpe del ataque basico.
func proc(z: Dictionary) -> void:
	if kind == "" or cd > 0.0:
		return
	cd = WAIT
	_go.call_deferred(z.pos, z.id, Vector3(z.pos.x, 2.4 if z.boss else 1.2, z.pos.y))


func _area(p: Vector2, r: float, dmg: float, kb: float, slow := 0.0) -> void:
	for o in g.enemies:
		if o.dead or o.pos.distance_to(p) > r + o.r:
			continue
		if slow > 0.0 and not o.boss:
			o.slow = maxf(o.slow, slow)
			o["tint"] = Models.freeze_mat
			Models.set_overlay(o.c.meshes, Models.freeze_mat)
		g._hit(o, dmg, (o.pos - p).normalized() * kb, false)


func _go(p: Vector2, id: int, chest: Vector3) -> void:
	if not is_instance_valid(g) or g.state != "play":
		return
	match kind:
		"luz":
			var c := Color(1.0, 0.86, 0.4)
			g.fx.pillar(p, 0.5, c, 9.0, 0.4)
			g.fx.ring(p, 2.0, c, 0.3, 0.08, 0.2)
			_area(p, 2.0, g._dmg(16.0), 3.0)
			g.hp = minf(g.max_hp, g.hp + g.max_hp * 0.006)
		"rayo":
			g._storm_chain(p, g._dmg(13.0), id)
			g.fx.spark(chest, 1.6, Color(0.6, 0.85, 1.0), 0.14, 4.0)
		"sombra":
			g.fx.slash(Vector3(p.x, 0, p.y), randf() * TAU, 2.9, PI, Color(0.5, 0.2, 0.9), 0.22, true, false)
			_area(p, 2.7, g._dmg(15.0), 4.0)
		"hielo":
			g.fx.frost_nova(p, 2.4)
			_area(p, 2.4, g._dmg(10.0), 1.0, 1.4)
			Sfx.play("frost", -14.0)
		"tierra":
			g.fx.ring(p, 2.8, Color(1.0, 0.75, 0.4), 0.3, 0.12, 0.3)
			g.fx.debris(Vector3(p.x, 0.3, p.y), Color(0.45, 0.36, 0.28), 9, 9.0)
			_area(p, 2.8, g._dmg(15.0), 13.0)
			Sfx.play("rumble", -12.0)
		"fuego":
			g.fx.blast(p, 2.1, Color(1.0, 0.78, 0.25), Color(0.95, 0.3, 0.03))
			g._burn_pool(p, 1.5, g._dmg(3.5))
			_area(p, 2.1, g._dmg(12.0), 5.0)
		"veneno":
			g.fx.poison_pool(p, 1.6, 2.6)
			g.pools.append({"pos": p, "r": 1.6, "life": 2.6, "t": 0.0, "tick": 0.1, "dmg": g._dmg(6.0), "slow": 0.5})
		"sangre":
			g.hp = minf(g.max_hp, g.hp + g.max_hp * 0.014)
			for i in range(3):
				g.fx.burst(chest.lerp(Vector3(g.pos.x, 1.2, g.pos.y), i * 0.33), Color(1.0, 0.12, 0.2), 3, 1.2, 0.5, 0.45, 1.0, "fx_glow", true)
			_area(p, 1.6, g._dmg(8.0), 1.0)
		"alma":
			if g.powers.necro != null:
				g.powers.necro._soul(chest, Vector2.RIGHT.rotated(randf() * TAU), null, g._dmg(15.0), 9, 1.2)
