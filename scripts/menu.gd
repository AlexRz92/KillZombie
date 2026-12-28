extends Control
## Menu principal: heroe, equipo, inventario, cofres y boton de jugar.

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const CHEST_COST := 300

var gold_label: Label
var power_label: Label
var hp_label: Label
var atk_label: Label
var hero_view: SubViewportContainer
var stage: SubViewport
var stage_hero: Dictionary = {}
var stage_root: Node3D
var hero_name: Label
var hero_desc: Label
var hero_btn: Button
var hero_idx := 0
var drag_rot := 0.0
var dragging := false
var slot_box := {}
var inv_grid: GridContainer
var overlay: Control
var t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh()
	Sfx.start_music()
	if Save.last_loot.size() > 0:
		var loot := Save.last_loot.duplicate()
		Save.last_loot = []
		_show_loot(loot, "¡BOTÍN DE LA PARTIDA!")


func _process(delta: float) -> void:
	t += delta
	if stage_root and not dragging:
		drag_rot = lerp_angle(drag_rot, 0.35 + sin(t * 0.5) * 0.25, delta * 1.5)
	if stage_root:
		stage_root.rotation.y = drag_rot


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and overlay:
		_close_overlay()


# ------------------------------------------------------------------ CONSTRUCCION

func _build() -> void:
	var bg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color("#3a2a6a"))
	gr.set_color(1, Color("#1a1030"))
	gt.gradient = gr
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.05, 0.2, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var root := UI.vbox(10)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := UI.margin(root, 16, 14, 16, 16)
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(m)

	# barra superior
	var top := UI.hbox(8)
	root.add_child(top)
	var gp := UI.panel(Color("#2a1f40"), UI.OUTLINE, 20)
	var gh := UI.hbox(6)
	gh.add_child(UI.icon("coin", 32))
	gold_label = UI.label("0", 24, Color("#ffd84a"))
	gh.add_child(gold_label)
	gp.add_child(gh)
	top.add_child(gp)
	var best := UI.label("Récord " + UI.fmt_time(Save.best_time), 18, Color("#e8dcff"))
	best.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(best)
	var mus := UI.button("♪" if Save.music_on else "✕♪", Color("#5a8fe0"), 22, Vector2(56, 52))
	mus.pressed.connect(func():
		Save.music_on = not Save.music_on
		mus.text = "♪" if Save.music_on else "✕♪"
		if Save.music_on:
			Sfx.start_music()
		else:
			Sfx.stop_music()
		Save.save_game())
	top.add_child(mus)
	var snd := UI.button("🔊" if Save.sfx_on else "🔇", Color("#5a8fe0"), 20, Vector2(56, 52))
	snd.text = "SFX" if Save.sfx_on else "OFF"
	snd.pressed.connect(func():
		Save.sfx_on = not Save.sfx_on
		snd.text = "SFX" if Save.sfx_on else "OFF"
		Save.save_game())
	top.add_child(snd)

	# titulo
	var title := UI.label("KILL ZOMBIE", 58, Color("#ffcf3a"), 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.label_settings.shadow_offset = Vector2(0, 6)
	root.add_child(title)

	# panel del heroe con el equipo
	var hp := UI.panel(Color("#f3e3c3"), UI.OUTLINE, 26)
	root.add_child(hp)
	var hv := UI.vbox(6)
	hp.add_child(hv)
	var row := UI.hbox(4)
	hv.add_child(row)
	var left := UI.vbox(10)
	var right := UI.vbox(10)
	row.add_child(left)
	hero_view = SubViewportContainer.new()
	hero_view.custom_minimum_size = Vector2(220, 280)
	hero_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_view.stretch = true
	hero_view.gui_input.connect(_on_stage_input)
	_build_stage()
	row.add_child(hero_view)
	row.add_child(right)
	for i in range(6):
		var s: String = Data.SLOTS[i]
		var b := _slot_button(s)
		(left if i < 3 else right).add_child(b)
	# estadisticas
	var stats := UI.hbox(10)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_child(stats)
	stats.add_child(UI.icon("s_heart", 28))
	hp_label = UI.label("", 20)
	stats.add_child(hp_label)
	stats.add_child(UI.icon("i_sword", 28))
	atk_label = UI.label("", 20)
	stats.add_child(atk_label)
	stats.add_child(UI.icon("s_fury", 28))
	power_label = UI.label("", 20, Color("#ffd84a"))
	stats.add_child(power_label)
	var sel := UI.hbox(8)
	sel.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_child(sel)
	var prev := UI.button("◀", Color("#8a6ae0"), 26, Vector2(56, 52))
	prev.pressed.connect(func(): _change_hero(-1))
	sel.add_child(prev)
	var nv := UI.vbox(0)
	nv.custom_minimum_size = Vector2(240, 0)
	hero_name = UI.label("", 26, Color("#3a2a3a"), 0)
	hero_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nv.add_child(hero_name)
	hero_desc = UI.label("", 15, Color("#7a5a4a"), 0)
	hero_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nv.add_child(hero_desc)
	sel.add_child(nv)
	var nxt := UI.button("▶", Color("#8a6ae0"), 26, Vector2(56, 52))
	nxt.pressed.connect(func(): _change_hero(1))
	sel.add_child(nxt)
	hero_btn = UI.button("", Color("#ffb02a"), 22, Vector2(0, 52))
	hero_btn.pressed.connect(_hero_action)
	hv.add_child(hero_btn)

	# inventario
	var invp := UI.panel(Color("#3b2d5c"), UI.OUTLINE, 22)
	invp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(invp)
	var iv := UI.vbox(6)
	invp.add_child(iv)
	var ih := UI.hbox(8)
	iv.add_child(ih)
	var it := UI.label("INVENTARIO", 22)
	it.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ih.add_child(it)
	var chest := UI.button("Cofre  %d" % CHEST_COST, Color("#c27a3a"), 20, Vector2(150, 48))
	chest.icon = UI.tex("coin")
	chest.expand_icon = false
	chest.add_theme_constant_override("icon_max_width", 26)
	chest.pressed.connect(_buy_chest)
	ih.add_child(chest)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	iv.add_child(sc)
	inv_grid = GridContainer.new()
	inv_grid.columns = 5
	inv_grid.add_theme_constant_override("h_separation", 8)
	inv_grid.add_theme_constant_override("v_separation", 8)
	inv_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(inv_grid)

	# jugar
	var play := UI.button("¡JUGAR!", Color("#ff7a2a"), 40, Vector2(0, 86))
	play.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/game.tscn"))
	root.add_child(play)


func _slot_button(slot: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(76, 76)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		Sfx.play("click")
		var idx: int = Save.equipped[slot]
		if idx >= 0:
			_show_item(idx))
	var ic := UI.icon("i_sword", 56)
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 8
	ic.offset_top = 6
	ic.offset_right = -8
	ic.offset_bottom = -12
	b.add_child(ic)
	var lv := UI.label("", 14)
	lv.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.offset_top = -22
	lv.offset_bottom = -2
	b.add_child(lv)
	slot_box[slot] = {"btn": b, "icon": ic, "lvl": lv}
	return b


func _item_style(r: int, empty := false) -> StyleBoxFlat:
	var c: Color = Data.RARITY[r].color
	var s := UI.box(Color("#d9c9a8") if empty else c.darkened(0.15), UI.OUTLINE, 14, 4, 4)
	if not empty:
		s.bg_color = c
		s.border_width_bottom = 7
	return s


func _style_item_button(b: Button, r: int, empty := false) -> void:
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, _item_style(r, empty))


# ------------------------------------------------------------------ REFRESCO

func _refresh() -> void:
	gold_label.text = str(Save.gold)
	var st := Save.hero_stats()
	hp_label.text = str(int(st.hp))
	atk_label.text = str(int(st.atk))
	power_label.text = str(Save.power())
	if hero_name:
		_refresh_hero_ui()
	for s in Data.SLOTS:
		var it = Save.equipped_item(s)
		var sb: Dictionary = slot_box[s]
		if it == null:
			_style_item_button(sb.btn, 0, true)
			var def_icon := {"arma": "i_sword", "casco": "i_helmet", "armadura": "i_armor", "guantes": "i_gloves", "botas": "i_boots", "anillo": "i_ring"}
			sb.icon.texture = UI.tex(def_icon[s])
			sb.icon.modulate = Color(0, 0, 0, 0.25)
			sb.lvl.text = Data.SLOT_NAMES[s]
		else:
			_style_item_button(sb.btn, it.r)
			sb.icon.texture = UI.tex(Data.ITEMS[it.type].icon)
			sb.icon.modulate = Color.WHITE
			sb.lvl.text = "Nv %d" % it.lvl
	for c in inv_grid.get_children():
		c.queue_free()
	var order: Array = range(Save.items.size())
	order.sort_custom(func(a, b):
		var ia: Dictionary = Save.items[a]
		var ib: Dictionary = Save.items[b]
		if ia.r != ib.r:
			return ia.r > ib.r
		return ia.lvl > ib.lvl)
	for i in order:
		if Save.is_equipped(i):
			continue
		var it: Dictionary = Save.items[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(84, 84)
		b.focus_mode = Control.FOCUS_NONE
		_style_item_button(b, it.r)
		var ic := UI.icon(Data.ITEMS[it.type].icon, 56)
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 8
		ic.offset_top = 6
		ic.offset_right = -8
		ic.offset_bottom = -14
		b.add_child(ic)
		var lv := UI.label("Nv %d" % it.lvl, 14)
		lv.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.offset_top = -22
		lv.offset_bottom = -2
		b.add_child(lv)
		var idx: int = i
		b.pressed.connect(func():
			Sfx.play("click")
			_show_item(idx))
		inv_grid.add_child(b)
	if inv_grid.get_child_count() == 0:
		var l := UI.label("Abre cofres o vence jefes para conseguir equipo", 16, Color(1, 1, 1, 0.7), 4)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(420, 0)
		inv_grid.add_child(l)


func _build_stage() -> void:
	stage = SubViewport.new()
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_2X
	hero_view.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c8d0ff")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	stage.add_child(sun)
	var back := OmniLight3D.new()
	back.position = Vector3(-2, 3, -2.5)
	back.light_color = Color("#ffb070")
	back.light_energy = 2.0
	back.omni_range = 8.0
	stage.add_child(back)
	# pedestal de pasto
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.9
	cm.bottom_radius = 2.1
	cm.height = 0.35
	cm.radial_segments = 32
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("#6cc24a")
	dm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	dm.rim_enabled = true
	cm.material = dm
	disc.mesh = cm
	disc.position = Vector3(0, -0.18, 0)
	stage.add_child(disc)
	for g in [["nature/Grass_1_A_Color1.gltf", Vector3(1.3, 0, 0.6)], ["nature/Grass_2_A_Color1.gltf", Vector3(-1.2, 0, 0.9)],
			["halloween/pumpkin_orange_jackolantern.gltf", Vector3(-1.4, 0, -0.5)], ["nature/Rock_1_A_Color1.gltf", Vector3(1.4, 0, -0.7)]]:
		var pr := Models.prop(g[0], true)
		pr.position = g[1]
		var sz := Models.size_of(g[0])
		pr.scale = Vector3.ONE * ((0.7 if g[0].contains("Grass") else 0.9) / maxf(sz.x, maxf(sz.y, sz.z)))
		stage.add_child(pr)
	stage_root = Node3D.new()
	stage.add_child(stage_root)
	var cam := Camera3D.new()
	cam.fov = 34
	cam.transform = Transform3D(Basis(), Vector3(0, 2.2, 6.4)).looking_at(Vector3(0, 1.15, 0))
	stage.add_child(cam)
	hero_idx = maxi(0, Data.HERO_ORDER.find(Save.hero))
	_show_stage_hero()


func _show_stage_hero() -> void:
	if not stage_hero.is_empty():
		stage_hero.root.queue_free()
	var id: String = Data.HERO_ORDER[hero_idx]
	var h: Dictionary = Data.HEROES[id]
	stage_hero = Models.character({"model": h.model, "weapon_r": h.get("weapon_r", ""), "weapon_l": h.get("weapon_l", "")}, true)
	stage_root.add_child(stage_hero.root)
	stage_hero.anim.play("Idle_A")
	var locked := not Save.heroes.has(id)
	for mi in stage_hero.meshes:
		mi.material_overlay = _locked_mat() if locked else null
	if hero_name:
		_refresh_hero_ui()


var _lock_mat: StandardMaterial3D
func _locked_mat() -> StandardMaterial3D:
	if _lock_mat == null:
		_lock_mat = StandardMaterial3D.new()
		_lock_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lock_mat.albedo_color = Color(0.1, 0.05, 0.2, 0.75)
		_lock_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _lock_mat


func _refresh_hero_ui() -> void:
	var id: String = Data.HERO_ORDER[hero_idx]
	var h: Dictionary = Data.HEROES[id]
	hero_name.text = h.name
	hero_desc.text = h.desc
	if Save.heroes.has(id):
		if Save.hero == id:
			hero_btn.text = "✔ ELEGIDO"
			hero_btn.disabled = true
		else:
			hero_btn.text = "ELEGIR"
			hero_btn.disabled = false
	else:
		hero_btn.text = "DESBLOQUEAR  %d" % h.cost
		hero_btn.disabled = Save.gold < h.cost


func _change_hero(d: int) -> void:
	hero_idx = posmod(hero_idx + d, Data.HERO_ORDER.size())
	_show_stage_hero()


func _hero_action() -> void:
	var id: String = Data.HERO_ORDER[hero_idx]
	if Save.heroes.has(id):
		Save.hero = id
		Save.save_game()
		Sfx.play("upgrade")
	elif Save.unlock_hero(id):
		Sfx.play("chest")
		_show_stage_hero()
		if stage_hero.anim.has_animation("Cheering"):
			stage_hero.anim.play("Cheering")
	_refresh()


func _on_stage_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
	elif e is InputEventMouseMotion and dragging:
		drag_rot += e.relative.x * 0.012


# ------------------------------------------------------------------ VENTANAS

func _open_overlay() -> VBoxContainer:
	_close_overlay()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.1, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_close_overlay())
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var p := UI.panel(Color("#f3e3c3"), UI.OUTLINE, 26)
	p.custom_minimum_size = Vector2(440, 0)
	center.add_child(p)
	var v := UI.vbox(12)
	p.add_child(UI.margin(v, 10, 10, 10, 10))
	UI.pop.call_deferred(p)
	return v


func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null


func _show_item(index: int) -> void:
	var it: Dictionary = Save.items[index]
	var base: Dictionary = Data.ITEMS[it.type]
	var rar: Dictionary = Data.RARITY[it.r]
	var v := _open_overlay()
	var head := UI.hbox(14)
	v.add_child(head)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _item_style(it.r))
	frame.add_child(UI.icon(base.icon, 96))
	head.add_child(frame)
	var info := UI.vbox(2)
	head.add_child(info)
	info.add_child(UI.label(base.name, 32, rar.color.lightened(0.2)))
	info.add_child(UI.label("%s  ·  Nv %d/%d" % [rar.name, it.lvl, Data.max_level(it)], 18, Color("#5a3a2a"), 0))
	info.add_child(UI.label(Data.SLOT_NAMES[base.slot], 16, Color("#8a6a4a"), 0))
	if base.has("desc"):
		var dl := UI.label(base.desc, 18, Color("#5a3a2a"), 0)
		v.add_child(dl)
	var stats := Data.item_stats(it)
	var nxt := it.duplicate()
	nxt.lvl += 1
	var nstats := Data.item_stats(nxt)
	for k in stats.keys():
		var row := UI.hbox(8)
		var l := UI.label(Data.fmt_stat(k, stats[k]), 22, Color("#3a8a3a") if k != "def" else Color("#3a6ab5"), 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if it.lvl < Data.max_level(it):
			row.add_child(UI.label("→ " + Data.fmt_stat(k, nstats[k]).substr(1), 18, Color("#8a6a4a"), 0))
		v.add_child(row)
	var btns := UI.hbox(10)
	v.add_child(btns)
	var cost := Data.upgrade_cost(it)
	var up := UI.button("MEJORAR  %d" % cost, Color("#4ac25a"), 22)
	up.icon = UI.tex("coin")
	up.add_theme_constant_override("icon_max_width", 26)
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.disabled = Save.gold < cost or it.lvl >= Data.max_level(it)
	if it.lvl >= Data.max_level(it):
		up.text = "NIVEL MÁX"
		up.icon = null
	up.pressed.connect(func():
		if Save.upgrade(index):
			Sfx.play("upgrade")
			_refresh()
			_show_item(index))
	btns.add_child(up)
	var slot: String = base.slot
	if Save.is_equipped(index):
		if slot != "arma":
			var un := UI.button("QUITAR", Color("#8a7a9a"), 22)
			un.pressed.connect(func():
				Save.unequip(slot)
				_close_overlay()
				_refresh())
			btns.add_child(un)
	else:
		var eq := UI.button("EQUIPAR", Color("#3a8fe0"), 22)
		eq.pressed.connect(func():
			Save.equip(index)
			Sfx.play("upgrade")
			_close_overlay()
			_refresh())
		btns.add_child(eq)
		var sell := UI.button("VENDER +%d" % Data.sell_value(it), Color("#e05a4a"), 18)
		sell.pressed.connect(func():
			Save.gold += Data.sell_value(it)
			Save.remove_item(index)
			Sfx.play("coin")
			_close_overlay()
			_refresh())
		v.add_child(sell)
	var close := UI.button("CERRAR", Color("#8a7a9a"), 20, Vector2(0, 54))
	close.pressed.connect(_close_overlay)
	v.add_child(close)


func _buy_chest() -> void:
	if Save.gold < CHEST_COST:
		var v := _open_overlay()
		var l := UI.label("Te falta oro.\nJuega partidas y recoge monedas.", 24, Color("#5a3a2a"), 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		var ok := UI.button("OK", Color("#3a8fe0"))
		ok.pressed.connect(_close_overlay)
		v.add_child(ok)
		return
	Save.gold -= CHEST_COST
	var it := Data.random_item(0.04)
	Save.add_item(it)
	Save.save_game()
	Sfx.play("chest")
	_refresh()
	_show_loot([it], "¡COFRE ABIERTO!")


func _show_loot(loot: Array, title: String) -> void:
	var v := _open_overlay()
	var l := UI.label(title, 32, Color("#ffcf3a"), 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(UI.icon("chest", 96))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var cc := CenterContainer.new()
	cc.add_child(grid)
	v.add_child(cc)
	var i := 0
	for it in loot:
		var vb := UI.vbox(2)
		var fr := PanelContainer.new()
		fr.add_theme_stylebox_override("panel", _item_style(it.r))
		fr.add_child(UI.icon(Data.ITEMS[it.type].icon, 72))
		vb.add_child(fr)
		var nl := UI.label(Data.RARITY[it.r].name, 14, Data.RARITY[it.r].color.lightened(0.3), 4)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(nl)
		grid.add_child(vb)
		UI.pop.call_deferred(fr, 0.15 + i * 0.12)
		i += 1
	var ok := UI.button("¡GENIAL!", Color("#4ac25a"))
	ok.pressed.connect(_close_overlay)
	v.add_child(ok)
