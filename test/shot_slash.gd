extends "res://scripts/game.gd"
## Prueba de alcance: zombis justo dentro y justo fuera del alcance; se dibuja el radio real.

var f := 0

func _ready() -> void:
	super._ready()
	max_hp = 99999.0
	hp = 99999.0
	horde_t = 9999.0
	fx.fixed_delta = 0.016


func _update_spawns(_d: float) -> void:
	pass


func setup() -> void:
	for z in enemies:
		z.dead = true
		_release(z.c, z.m)
	enemies.clear()
	var rng: float = style.range
	for i in range(10):
		var a := -1.6 + i * 0.32
		var d := rng * (0.92 if i % 2 == 0 else 1.35)
		var z := _spawn("normal", pos + Vector2.RIGHT.rotated(a) * d)
		z.speed = 0.0
		z.hp = 99999.0
		z.maxhp = 99999.0
	# radio real del golpe (linea blanca fina)
	fx.ring(pos, rng, Color(1, 1, 1), 99.0, 0.012, 0.0)
	fx.items[-1].kind = "none"
	(fx.items[-1].node.material_override as ShaderMaterial).set_shader_parameter("radius", 1.0 - 0.012)
	timers["slash"] = 0.0


func _process(delta: float) -> void:
	joy_vec = Vector2.ZERO
	super._process(0.016)
