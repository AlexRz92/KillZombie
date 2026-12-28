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
	for i in range(70):
		var kinds := ["normal", "normal", "runner", "brute", "spitter", "bomber"]
		_spawn(kinds[i % kinds.size()], pos + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(140, 420))
	for i in range(30):
		pickups.append({"k": "gem", "pos": pos + Vector2(randf_range(-250, 250), randf_range(-400, 400)), "val": [1, 4, 12][i % 3], "vac": false})
	pickups.append({"k": "coin", "pos": pos + Vector2(80, 120), "val": 2, "vac": false})
	pickups.append({"k": "meat", "pos": pos + Vector2(-120, 160), "val": 0, "vac": false})


func _process(delta: float) -> void:
	joy_vec = Vector2(cos(time * 0.7), sin(time * 0.5)) * 0.7
	if state == "levelup" and not hold_levelup:
		_pick(choices[0])
	if hp < 1000.0:
		hp = 99999.0
	super._process(delta)
