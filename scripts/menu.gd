extends Control
## Menu principal: heroe, equipo, inventario, cofres y boton de jugar.

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const CHEST_COST := 300

var gold_label: Label
var power_label: Label
var hp_label: Label
var atk_label: Label
var hero_view: Control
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
	if hero_view:
		hero_view.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and overlay:
		_close_overlay()


# ------------------------------------------------------------------ CONSTRUCCION

func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = UI.tex("grass")
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.05, 0.2, 0.35)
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
	hero_view = Control.new()
	hero_view.custom_minimum_size = Vector2(200, 250)
	hero_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_view.draw.connect(_draw_hero)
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


func _draw_hero() -> void:
	var c := hero_view.size / 2.0 + Vector2(0, 30)
	var bob := sin(t * 3.0) * 4.0
	var sh := UI.tex("fx_shadow")
	hero_view.draw_texture_rect(sh, Rect2(c + Vector2(-70, 88), Vector2(140, 44)), false, Color(0, 0, 0, 0.25))
	var hero := UI.tex("hero_%d" % Save.armor_rarity())
	var sz := hero.get_size() * 1.45
	var sq := 1.0 + sin(t * 3.0) * 0.02
	hero_view.draw_set_transform(c + Vector2(0, 110), 0.0, Vector2(1.0 / sq, sq))
	hero_view.draw_texture_rect(hero, Rect2(Vector2(-sz.x / 2.0, -sz.y + bob), sz), false)
	var wt: String = Data.ITEMS[Save.weapon_type()].held
	var w := UI.tex(wt)
	var ws := w.get_size() * 0.95
	hero_view.draw_set_transform(c + Vector2(42, 110 - sz.y * 0.36 + bob), -0.9 + sin(t * 2.0) * 0.08, Vector2.ONE)
	hero_view.draw_texture_rect(w, Rect2(Vector2(-ws.x * 0.12, -ws.y / 2.0), ws), false)
	hero_view.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
