extends Control
## Menu principal: heroe, equipo, inventario, cofres y boton de jugar.

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")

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
var change_btn: Button
var def_label: Label
var crit_label: Label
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
	stats.add_child(UI.icon("s_shield", 28))
	def_label = UI.label("", 20)
	stats.add_child(def_label)
	stats.add_child(UI.icon("s_clover", 28))
	crit_label = UI.label("", 20)
	stats.add_child(crit_label)
	hero_name = UI.label("", 26, Color("#3a2a3a"), 0)
	hero_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(hero_name)
	hero_desc = UI.label("", 15, Color("#7a5a4a"), 0)
	hero_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(hero_desc)
	var acts := UI.hbox(8)
	hv.add_child(acts)
	hero_btn = UI.button("", Color("#ffb02a"), 22, Vector2(0, 52))
	hero_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_btn.pressed.connect(_hero_action)
	acts.add_child(hero_btn)
	change_btn = UI.button("RAMAS", Color("#8a6ae0"), 20, Vector2(130, 52))
	change_btn.pressed.connect(func(): _show_ascension(Save.cls))
	acts.add_child(change_btn)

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
	ih.add_child(_chest_button("Cofre  %d" % Data.CHEST_COST, Color("#c27a3a"), 1))
	ih.add_child(_chest_button("x%d  %d" % [Data.CHEST_PACK, Data.CHEST_COST * Data.CHEST_PACK], Color("#b05ae0"), Data.CHEST_PACK))
	var hint := UI.label("Comprando x%d sube un poco la suerte de épico y legendario" % Data.CHEST_PACK, 14, Color(1, 1, 1, 0.75), 4)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	iv.add_child(hint)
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


func _chest_button(text: String, color: Color, amount: int) -> Button:
	var b := UI.button(text, color, 20, Vector2(145, 48))
	b.icon = UI.tex("coin")
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 26)
	b.pressed.connect(func(): _buy_chest(amount))
	return b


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
	def_label.text = str(int(st.def))
	crit_label.text = "%d%%" % int(round(st.crit * 100.0))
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
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.0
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
	dm.albedo_color = Color("#4e9a38")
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
	_show_stage_hero()


func _show_stage_hero() -> void:
	if not stage_hero.is_empty():
		stage_hero.root.queue_free()
	stage_hero = Models.character(Data.hero_model(Save.cls), true)
	stage_root.add_child(stage_hero.root)
	stage_hero.anim.play("Idle_A")


func _refresh_hero_ui() -> void:
	var h: Dictionary = Data.HEROES[Save.cls]
	hero_desc.text = h.desc
	change_btn.visible = Save.cls != Data.NOVICE
	if Save.cls == Data.NOVICE:
		hero_name.text = h.name
		hero_btn.text = "ASCENDER"
		hero_btn.disabled = false
		return
	var rank := Save.rank_of(Save.cls)
	hero_name.text = "%s  ·  Rango %d/%d" % [h.name, rank, Data.MAX_RANK]
	if rank >= Data.MAX_RANK:
		hero_btn.text = "RANGO MÁXIMO"
		hero_btn.disabled = true
	else:
		hero_btn.text = "MEJORAR RANGO  %d" % Save.rank_cost()
		hero_btn.disabled = Save.gold < Save.rank_cost()


func _hero_action() -> void:
	if Save.cls == Data.NOVICE:
		_show_ascension(Data.CLASS_ORDER[0])
	else:
		_show_rank_up()


func _stat_text(k: String, v: float) -> String:
	if k in ["crit", "spd", "cdr"]:
		return "%d%%" % int(round(v * 100.0))
	return str(int(round(v)))


## Tabla "antes -> despues": verde si sube, rojo si baja.
func _stat_table(before: Dictionary, after: Dictionary) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 2)
	for k in ["hp", "atk", "def", "crit", "spd", "cdr"]:
		var diff: float = after[k] - before[k]
		var col := Color("#5a3a2a")
		if diff > 0.001:
			col = Color("#2a7a2a")
		elif diff < -0.001:
			col = Color("#b03a2a")
		var name := UI.label(Data.STAT_NAMES[k], 20, Color("#5a3a2a"), 0)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(name)
		g.add_child(UI.label(_stat_text(k, before[k]), 20, Color("#8a6a4a"), 0))
		g.add_child(UI.label("→", 20, Color("#8a6a4a"), 0))
		g.add_child(UI.label(_stat_text(k, after[k]), 22, col, 0))
	return g


## Arbol de ascenso: el heroe arriba y una rama por clase.
func _show_ascension(selected: String) -> void:
	if selected == Data.NOVICE:
		selected = Data.CLASS_ORDER[0]
	var v := _open_overlay()
	var title := UI.label("ASCENSO", 32, Color("#ffcf3a"), 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var from := UI.label("%s  ▼  elige una rama" % Data.HEROES[Save.cls].name, 18, Color("#5a3a2a"), 0)
	from.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(from)
	var branches := HFlowContainer.new()
	branches.alignment = FlowContainer.ALIGNMENT_CENTER
	branches.add_theme_constant_override("h_separation", 8)
	branches.add_theme_constant_override("v_separation", 8)
	v.add_child(branches)
	for id in Data.CLASS_ORDER:
		var h: Dictionary = Data.HEROES[id]
		var b := UI.button(h.name, h.color if id == selected else Color("#8a7a9a"), 20, Vector2(126, 48))
		var cid: String = id
		b.pressed.connect(func(): _show_ascension(cid))
		branches.add_child(b)
	var sh: Dictionary = Data.HEROES[selected]
	var desc := UI.label(sh.desc, 17, Color("#5a3a2a"), 0)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(400, 0)
	v.add_child(desc)
	v.add_child(_stat_table(Save.hero_stats(), Save.hero_stats(selected)))
	var go := UI.button("ASCENDER  %d" % Save.ascend_cost(), Color("#4ac25a"), 24)
	go.icon = UI.tex("coin")
	go.add_theme_constant_override("icon_max_width", 26)
	go.disabled = Save.gold < Save.ascend_cost()
	if selected == Save.cls:
		go.text = "TU RAMA ACTUAL"
		go.icon = null
		go.disabled = true
	go.pressed.connect(func():
		if Save.ascend(selected):
			_close_overlay()
			_celebrate())
	v.add_child(go)
	var close := UI.button("CERRAR", Color("#8a7a9a"), 20, Vector2(0, 54))
	close.pressed.connect(_close_overlay)
	v.add_child(close)


func _show_rank_up() -> void:
	var rank := Save.rank_of(Save.cls)
	if rank >= Data.MAX_RANK:
		return
	var v := _open_overlay()
	var title := UI.label("%s  ·  Rango %d → %d" % [Data.HEROES[Save.cls].name, rank, rank + 1], 26, Color("#ffcf3a"), 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(_stat_table(Save.hero_stats(), Save.hero_stats(Save.cls, rank + 1)))
	var go := UI.button("MEJORAR  %d" % Save.rank_cost(), Color("#4ac25a"), 24)
	go.icon = UI.tex("coin")
	go.add_theme_constant_override("icon_max_width", 26)
	go.disabled = Save.gold < Save.rank_cost()
	go.pressed.connect(func():
		if Save.rank_up():
			_close_overlay()
			_celebrate())
	v.add_child(go)
	var close := UI.button("CERRAR", Color("#8a7a9a"), 20, Vector2(0, 54))
	close.pressed.connect(_close_overlay)
	v.add_child(close)


func _celebrate() -> void:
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


func _buy_chest(amount: int) -> void:
	var cost := Data.CHEST_COST * amount
	if Save.gold < cost:
		var v := _open_overlay()
		var l := UI.label("Te falta oro.\nJuega partidas y recoge monedas.", 24, Color("#5a3a2a"), 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		var ok := UI.button("OK", Color("#3a8fe0"))
		ok.pressed.connect(_close_overlay)
		v.add_child(ok)
		return
	Save.gold -= cost
	var luck := Data.CHEST_PACK_LUCK if amount >= Data.CHEST_PACK else Data.CHEST_LUCK
	var loot: Array = []
	for i in range(amount):
		var it := Data.random_item(luck)
		Save.add_item(it)
		loot.append(it)
	Save.save_game()
	Sfx.play("chest")
	_refresh()
	_show_loot(loot, "¡COFRE ABIERTO!" if amount == 1 else "¡%d COFRES ABIERTOS!" % amount)


func _show_loot(loot: Array, title: String) -> void:
	var v := _open_overlay()
	var l := UI.label(title, 32, Color("#ffcf3a"), 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(UI.icon("chest", 96))
	var grid := GridContainer.new()
	grid.columns = 3 if loot.size() == 5 else 4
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
