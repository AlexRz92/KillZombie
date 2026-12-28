extends "res://scripts/game.gd"

var hold_levelup := false

func _ready() -> void:
	super._ready()
	for id in ["kunai", "fire", "bolt", "aura", "meteor"]:
		skills[id] = 3
	_refresh_skills()
	max_hp = 99999.0
	hp = 99999.0
	time = 70.0
	var kinds := ["normal", "normal", "runner", "skeleton", "brute", "spitter", "bomber"]
	for i in range(45):
		_spawn(kinds[i % kinds.size()], pos + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(4.0, 12.0))
	for i in range(25):
		_pickup("gem", pos + Vector2(randf_range(-7, 7), randf_range(-12, 10)), [1, 4, 12][i % 3])
	_pickup("coin", pos + Vector2(2, 3), 2)
	_pickup("meat", pos + Vector2(-3, 4), 0)


func _process(delta: float) -> void:
	joy_vec = Vector2(cos(time * 0.7), sin(time * 0.5)) * 0.7
	if state == "levelup" and not hold_levelup:
		_pick(choices[0])
	if hp < 1000.0:
		hp = 99999.0
	super._process(delta)
