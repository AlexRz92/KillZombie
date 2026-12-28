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
	_make_icon()
	_load("res://scenes/menu.tscn")


var icon_vp: SubViewport

## Icono de la app: caballero atacando a un zombi, render 3D.
func _make_icon() -> void:
	icon_vp = SubViewport.new()
	icon_vp.size = Vector2i(512, 512)
	icon_vp.own_world_3d = true
	icon_vp.msaa_3d = Viewport.MSAA_4X
	icon_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(icon_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#ff8a2a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffe0c0")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	icon_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 40, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	icon_vp.add_child(sun)
	var h := Models.character({"model": "Knight", "weapon_r": "items/sword_1handed.gltf", "weapon_l": "items/shield_badge_color.gltf"}, true)
	icon_vp.add_child(h.root)
	h.root.position = Vector3(-0.7, 0, 0.3)
	h.root.rotation.y = 0.9
	h.anim.play("Melee_1H_Attack_Slice_Horizontal")
	h.anim.seek(0.35, true)
	h.anim.pause()
	var z := Models.character({"model": "Barbarian", "tex": "zombie_barbarian", "hide": ["BearHat"]}, true)
	icon_vp.add_child(z.root)
	z.root.position = Vector3(1.3, 0, -0.9)
	z.root.rotation.y = -0.9
	z.anim.play("Skeletons_Walking")
	z.anim.seek(0.4, true)
	z.anim.pause()
	var cam := Camera3D.new()
	cam.fov = 38
	cam.transform = Transform3D(Basis(), Vector3(0.3, 2.4, 5.8)).looking_at(Vector3(0.3, 1.15, 0))
	icon_vp.add_child(cam)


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
			if wait == 30 and icon_vp:
				var img := icon_vp.get_texture().get_image()
				if img:
					img.save_png(dir.path_join("icon.png"))
				icon_vp.queue_free()
				icon_vp = null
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
				step = 2
				Engine.time_scale = 1.0
				_load("res://test/shot_slash.tscn")
		2:
			if wait == 40:
				cur.setup()
			for k in [44, 46, 48, 52]:
				if wait == k:
					_shot("10_alcance_%d" % k)
			if wait == 60:
				var n := 0
				for z in cur.enemies:
					if z.hp < 99999.0:
						n += 1
				print("golpeados: ", n, " de ", cur.enemies.size())
				get_tree().quit()
