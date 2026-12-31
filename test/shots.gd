extends Node
## Capturas de todo el juego (se usa en GitHub Actions con pantalla virtual).
## Variables: SHOT_DIR, SHOT_HERO, SHOT_ONLY ("menu", "game", "slash")

var dir := OS.get_environment("SHOT_DIR")
var cur: Node


func _ready() -> void:
	if dir == "":
		dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	Save.reset_defaults()
	Save.gold = 5400
	var hid := OS.get_environment("SHOT_HERO") if OS.get_environment("SHOT_HERO") != "" else "knight"
	Save.hero = hid
	Save.ranks = {hid: 2}
	Save.hdata().lvl = 12
	Save.hdata().free = 3
	Save.hdata().xp = 300
	Save.hdata().pts = {"hp": 6, "atk": 4, "def": 2, "crit": 3, "spd": 1, "cdr": 0}
	Save.best_wave = 14
	Save.cleared = [1, 0, 0]
	Save.items = [{"type": "espada", "r": 3, "lvl": 32}, {"type": "casco", "r": 2, "lvl": 22}, {"type": "armadura", "r": 3, "lvl": 31},
		{"type": "guantes", "r": 1, "lvl": 11}, {"type": "botas", "r": 2, "lvl": 21}, {"type": "anillo", "r": 2, "lvl": 12},
		{"type": "martillo", "r": 3, "lvl": 5}, {"type": "lanza", "r": 1, "lvl": 9}, {"type": "casco", "r": 0, "lvl": 4},
		{"type": "botas", "r": 1, "lvl": 14}, {"type": "anillo", "r": 3, "lvl": 20}, {"type": "armadura", "r": 0, "lvl": 3}]
	Save.equipped = {"arma": 0, "casco": 1, "armadura": 2, "guantes": 3, "botas": 4, "anillo": 5}
	Save.ensure_weapon()
	await _run()
	get_tree().quit()


func frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	img.save_png(dir.path_join(name + ".png"))
	print("captura: ", name)


func load_scene(path: String) -> Node:
	if cur and is_instance_valid(cur):
		cur.queue_free()
		await get_tree().process_frame
	cur = load(path).instantiate()
	add_child(cur)
	return cur


func _run() -> void:
	var only := OS.get_environment("SHOT_ONLY")
	if only == "" or only == "menu":
		await _menu_phase()
	if only == "" or only == "game":
		await _game_phase()
	if only == "" or only == "slash":
		await _slash_phase()
	if only == "powers":
		await _powers_phase()


func _menu_phase() -> void:
	# carga con iconos 3D
	var ld: Node = load("res://scenes/loading.tscn").instantiate()
	add_child(ld)
	await frames(18)
	await shot("01_loading_a")
	await frames(40)
	await shot("01_loading_b")
	if is_instance_valid(ld):
		await ld.finished
	await frames(3)
	print("iconos listos: ", Icons.tex.size())
	await _icon_sheet()
	var m: Node = await load_scene("res://scenes/menu.tscn")
	await frames(40)
	await shot("02_home")
	m._popup_ascension("mage")
	await frames(30)
	await shot("02b_ascenso")
	m._popup_ascension("ranger")
	await frames(20)
	await shot("02c_prueba_requisitos")
	m._close_overlay()
	m.sel_item = 0
	m._goto("gear")
	await frames(25)
	await shot("03_equipo")
	m.sel_item = 6
	m._fill_gear()
	await frames(10)
	await shot("03b_equipo_arma")
	m._goto("gear")
	m.sell_mode = true
	m.bag_filter = 0
	for i in m._bag_order():
		m.sell_sel[i] = true
	m.bag_filter = -1
	m._fill_gear()
	await frames(10)
	await shot("03c_vender")
	m._popup_confirm_sell()
	await frames(10)
	await shot("03d_confirmar")
	m._close_overlay()
	m._popup_ascension(hid_now())
	await frames(20)
	await shot("02d_arbol_actual")
	m._popup_ascension("mage", 4)
	await frames(20)
	await shot("02e_arbol_bloqueado")
	m._close_overlay()
	m._goto("hero")
	await frames(25)
	await shot("04_heroe")
	m._goto("shop")
	await frames(25)
	await shot("05_tienda")
	m._buy_chest("gold")
	await frames(25)
	await shot("06_cofre_a")
	await frames(60)
	await shot("06_cofre_b")
	m._close_overlay()
	Save.gold = 9000
	m._buy_pack("silver")
	await frames(70)
	await shot("06_cofres_x5")
	m._close_overlay()
	m._popup_levelup(13, 2)
	await frames(15)
	await shot("07_nivel_personaje")
	m._close_overlay()
	m._popup_settings()
	await frames(10)
	await shot("08_ajustes")


func _icon_sheet() -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#241a46")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.position = Vector2(8, 8)
	c.add_child(g)
	var names: Array = Icons.tex.keys()
	names.sort()
	var UIs := preload("res://scripts/ui.gd")
	var i := 0
	for n in names:
		var fr := UIs.ui_image("ui_slot_%d" % (i % 4), Vector2(84, 84))
		fr.stretch_mode = TextureRect.STRETCH_SCALE
		var ic := UIs.icon(n, 84)
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		fr.add_child(ic)
		g.add_child(fr)
		i += 1
	add_child(c)
	await frames(6)
	await shot("00_iconos")
	c.queue_free()


func _game_phase() -> void:
	var g: Node = await load_scene("res://test/shot_game.tscn")
	await frames(30)
	await shot("10_inicio_oleada")
	await frames(110)
	await shot("11_combate")
	# subida de nivel
	g.allow_level = true
	g.xp = g.xp_next
	await frames(14)
	await shot("12_nivel")
	g._pick(g.choices[0])
	g.allow_level = false
	# cada poder nuevo por separado
	var plan := {"poison": 30, "vortex": 24, "arrows": 22, "dragon": 10, "bolt": 8, "frost": 8, "meteor": 40, "fire": 20, "guardian": 45, "barrier": 20, "mines": 90}
	for id in plan.keys():
		g.skills = {"slash": 1}
		g.skills[id] = 3
		g.timers[id] = 0.0
		g.gadgets.mines.clear()
		g.fire_reset()
		g._refresh_skills()
		await frames(plan[id])
		await shot("20_poder_" + id)
	# jefe
	g.skills = {"slash": 3, "fire": 3, "bolt": 3, "barrier": 2}
	g._refresh_skills()
	g.wave_state = "break"
	g.wave = 3
	g.break_t = 0.0
	await frames(110)
	await shot("30_jefe")
	g._show_pause()
	await frames(8)
	await shot("31_pausa")
	g._close_overlay()
	g.state = "play"
	g.wave = 19
	g._end(true)
	await frames(15)
	await shot("32_resultados")
	# habilidad de la rama
	var a: Node = await load_scene("res://test/shot_game.tscn")
	await frames(60)
	a.ability.cd_left = 0.0
	await frames(2)
	await shot("33_habilidad_lista")
	a.ability.use()
	await frames(14)
	await shot("34_habilidad")
	Save.trial = Save.hero if Save.hero != "novato" else "knight"
	var tr: Node = await load_scene("res://scenes/game.tscn")
	await frames(130)
	await shot("35_prueba")


## Cada poder de cada rama en su rango, y las ventanas de ascenso.
func _powers_phase() -> void:
	Save.hdata().lvl = 30
	for c in ["mage", "knight", "barbarian", "rogue", "ranger"]:
		Save.hero = c
		Save.ranks = {c: 1}
		Save.ensure_weapon()
		var g: Node = await load_scene("res://test/shot_game.tscn")
		await frames(45)
		g.base_atk = 14.0
		g.skills = {"slash": 1}
		g.timers["slash"] = 0.0
		await frames(2)
		await shot("50_%s_1" % c)
		Save.ranks = {c: 5}
		g = await load_scene("res://test/shot_game.tscn")
		await frames(40)
		g.skills = {}
		g.base_atk = 14.0
		for r in range(2, 6):
			for k in g.powers.cds.keys():
				g.powers.cds[k] = 999.0
			g.powers._cast(r)
			var wait: Array = {"mage": [22, 7, 24, 14], "knight": [6, 8, 13, 17], "barbarian": [13, 6, 20, 11],
				"rogue": [5, 13, 9, 14], "ranger": [5, 9, 7, 16]}[c]
			await frames(wait[r - 2])
			await shot("50_%s_%d" % [c, r])
			await frames(45)
	Save.hero = "mage"
	Save.ranks = {"mage": 2}
	Save.ensure_weapon()
	Save.gold = 9000
	var m: Node = await load_scene("res://scenes/menu.tscn")
	await frames(30)
	await shot("60_menu_mago")
	m._popup_rank_up()
	await frames(15)
	await shot("61_subir_rango")
	m._popup_ascension("knight")
	await frames(15)
	await shot("62_ramas")


func _slash_phase() -> void:
	var g: Node = await load_scene("res://test/shot_slash.tscn")
	await frames(40)
	g.setup()
	await frames(5)
	await shot("40_alcance_a")
	await frames(3)
	await shot("40_alcance_b")
	var n := 0
	for z in g.enemies:
		if z.hp < 99999.0:
			n += 1
	print("golpeados: ", n, " de ", g.enemies.size())


func hid_now() -> String:
	return Save.hero
