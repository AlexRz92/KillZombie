extends Node
## Saca capturas del menu y de la partida (se usa en GitHub Actions con pantalla virtual).

var dir := OS.get_environment("SHOT_DIR")
var step := 0
var wait := 0
var cur: Node


func _ready() -> void:
	if dir == "":
		dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	Save.gold = 1234
	Save.heroes = ["knight", "barbarian", "mage"]
	Save.hero = OS.get_environment("SHOT_HERO") if OS.get_environment("SHOT_HERO") != "" else "knight"
	Save.items = [{"type": "espada", "r": 2, "lvl": 7}, {"type": "casco", "r": 1, "lvl": 3}, {"type": "armadura", "r": 3, "lvl": 5},
		{"type": "guantes", "r": 0, "lvl": 2}, {"type": "botas", "r": 1, "lvl": 4}, {"type": "anillo", "r": 2, "lvl": 1},
		{"type": "martillo", "r": 3, "lvl": 1}, {"type": "lanza", "r": 1, "lvl": 2}, {"type": "casco", "r": 0, "lvl": 1}]
	Save.equipped = {"arma": 0, "casco": 1, "armadura": 2, "guantes": 3, "botas": 4, "anillo": 5}
	_load("res://scenes/menu.tscn")


func _load(path: String) -> void:
	if cur:
		cur.queue_free()
	cur = load(path).instantiate()
	add_child(cur)
	wait = 0


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	img.save_png(dir.path_join(name + ".png"))
	print("captura: ", name)


func _process(_d: float) -> void:
	wait += 1
	match step:
		0:
			if wait == 40:
				_shot("1_menu")
				cur._show_item(6)
			if wait == 70:
				_shot("2_objeto")
				step = 1
				_load("res://test/shot_game.tscn")
		1:
			if wait == 200:
				_shot("3_partida")
			if wait == 260:
				_shot("4_partida")
				cur.hold_levelup = true
				cur.xp = cur.xp_next
			if wait == 300:
				_shot("5_nivel")
				cur.hold_levelup = false
				cur._pick(cur.choices[0])
				cur.time = 119.9
			if wait == 312 and cur.boss != null:
				cur.boss.pos = cur.pos + Vector2(2, -6)
			if wait == 420:
				_shot("6_jefe")
				if cur.boss != null: cur._hit(cur.boss, 1e9, Vector2.ZERO, false)
			if wait == 425:
				cur.time = 239.9
			if wait == 432 and cur.boss != null:
				cur.boss.pos = cur.pos + Vector2(-1.5, -7)
			if wait == 560:
				_shot("7_jefe2")
				if cur.boss != null: cur._hit(cur.boss, 1e9, Vector2.ZERO, false)
			if wait == 565:
				cur.time = 359.9
			if wait == 572 and cur.boss != null:
				cur.boss.pos = cur.pos + Vector2(1.5, -7)
			if wait == 700:
				_shot("8_jefe3")
				cur._end(false)
			if wait == 740:
				_shot("9_resultado")
				get_tree().quit()
