extends "res://scripts/game.gd"
## Escena de demostracion para capturas: enemigos alrededor, heroe invulnerable.

var allow_level := false


func _check_level() -> void:
	if allow_level:
		super._check_level()


func fire_reset() -> void:
	for n in orbit_nodes:
		if is_instance_valid(n):
			n.queue_free()
	orbit_nodes.clear()


func _ready() -> void:
	super._ready()
	max_hp = 99999.0
	hp = 99999.0
	break_t = 0.2
	var kinds := ["normal", "normal", "runner", "skeleton", "brute", "spitter", "bomber", "normal"]
	wave = 6
	for i in range(34):
		var z := _spawn(kinds[i % kinds.size()], pos + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(3.5, 11.0))
		z.speed = 0.5
	wave = 0
	for i in range(18):
		_pickup("gem", pos + Vector2(randf_range(-6, 6), randf_range(-9, 8)), [1, 4, 12][i % 3])
	_pickup("coin", pos + Vector2(2, 3), 2)
	_pickup("meat", pos + Vector2(-3, 4), 0)


func _process(delta: float) -> void:
	if hp < 1000.0:
		hp = 99999.0
	super._process(delta)
