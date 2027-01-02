extends "res://scripts/page_kit.gd"
## Trajes: cambian los colores de toda la ropa. Se ganan jugando y no tocan las estadisticas.

var sel := ""
var content: VBoxContainer
var shown := "?"
var t := 0.0
var keep := 0


func _ready() -> void:
	sel = Save.skin
	page("TRAJES")
	_stage(300.0, Vector3(0, 2.1, 7.6), 1.15)
	content = UI.vbox(10)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(content)
	fill()


func _process(delta: float) -> void:
	t += delta
	spin.rotation.y = 0.3 + sin(t * 0.6) * 0.9


func _show() -> void:
	if shown == sel:
		return
	shown = sel
	clear(spin)
	var look := Save.hero_look()
	look.outfit["skin"] = sel
	# sin armadura no luciria: se enseña al menos con la ropa comun
	for k in look.outfit.gear:
		look.outfit.gear[k] = maxi(1, int(look.outfit.gear[k]))
	var c := Models.character(look, true)
	spin.add_child(c.root)
	c.anim.play(Data.idle_pose(Save.hero, Save.weapon_item()))
	c.root.scale = Vector3.ONE * 0.88
	c.root.create_tween().tween_property(c.root, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func fill() -> void:
	refresh_gold()
	_show()
	for c in content.get_children():
		if c is ScrollContainer:
			keep = c.scroll_vertical
	clear(content)
	var open: bool = sel == "" or Save.skin_open(sel)
	var pn := UI.panel("dark")
	content.add_child(pn)
	var v := UI.vbox(6)
	pn.add_child(v)
	var nm := UI.label("Colores de tu equipo" if sel == "" else Data.SKINS[sel].name, 27, Color("#ffd84a") if open else Color("#c9c4e4"), 7)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	if open:
		var on := Save.skin == sel
		var b := UI.button("PUESTO" if on else "PONER", "gray" if on else "orange", 22, Vector2(0, 62))
		b.disabled = on
		b.pressed.connect(func():
			Save.skin = sel
			Save.save_game()
			Sfx.play("upgrade")
			fill())
		v.add_child(b)
	else:
		var q := Save.skin_progress(sel)
		var l := UI.label(Data.SKINS[sel].how, 18, Color("#ece6ff"), 4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		v.add_child(progress(q[0], q[1], "blue", 30))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(sc)
	var g := GridContainer.new()
	g.columns = 4
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	sc.add_child(g)
	for id in [""] + Data.SKINS.keys():
		g.add_child(_tile(id))
	UI.touch_scroll(sc)
	sc.set_deferred("scroll_vertical", keep)


## Muestra de tela: los colores del traje en una capa doblada, con su gema.
func _tile(id: String) -> Control:
	var open: bool = id == "" or Save.skin_open(id)
	var b := UI.tap_area()
	b.custom_minimum_size = Vector2(0, 118)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var c: Dictionary = Data.SKINS[id].col if id != "" else {"cloth": "5a5290", "cloth2": "3a3468", "trim": "c8c0f0", "metal": "9a92c8", "gem": "ffffff"}
	var d := Control.new()
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.draw.connect(func():
		var w := d.size.x
		var h := d.size.y
		var rim := Color("#ffd35a") if id == sel else (Color("#7a6fb8") if open else Color("#453d70"))
		d.draw_style_box(UI.box(Color("#1c1438"), rim, 16, 5 if id == sel else 3, 0), Rect2(0, 0, w, h))
		var mid := w / 2.0
		var cl := Color.html(c.cloth)
		var c2 := Color.html(c.cloth2)
		var tr := Color.html(c.trim)
		# capa: dos caidas de tela, forro y ribete
		d.draw_colored_polygon(PackedVector2Array([Vector2(mid - 20, 16), Vector2(mid + 20, 16), Vector2(mid + 36, 84), Vector2(mid - 36, 84)]), c2)
		d.draw_colored_polygon(PackedVector2Array([Vector2(mid - 20, 16), Vector2(mid - 1, 18), Vector2(mid - 9, 84), Vector2(mid - 36, 84)]), cl)
		d.draw_colored_polygon(PackedVector2Array([Vector2(mid + 20, 16), Vector2(mid + 1, 18), Vector2(mid + 9, 84), Vector2(mid + 36, 84)]), cl.lightened(0.1))
		d.draw_line(Vector2(mid - 36, 82), Vector2(mid - 9, 82), tr, 5.0, true)
		d.draw_line(Vector2(mid + 9, 82), Vector2(mid + 36, 82), tr, 5.0, true)
		d.draw_arc(Vector2(mid, 18), 20, 0, PI, 20, Color.html(c.metal), 7.0, true)
		d.draw_circle(Vector2(mid, 37), 8.5, Color("#170a2c"))
		d.draw_circle(Vector2(mid, 37), 6.0, Color.html(c.gem)))
	b.add_child(d)
	var l := UI.label("Equipo" if id == "" else Data.SKINS[id].name, 12, Color.WHITE if open else Color("#a8a0cc"), 4)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -30
	l.offset_bottom = -6
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	b.add_child(l)
	if not open:
		d.modulate = Color(0.5, 0.48, 0.66)
		var lk := UI.ui_image("ui_lock", Vector2(30, 30))
		lk.position = Vector2(6, 6)
		b.add_child(lk)
	elif id == Save.skin:
		var ck := Control.new()
		ck.position = Vector2(8, 8)
		ck.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ck.draw.connect(func():
			ck.draw_circle(Vector2(12, 12), 12.0, Color("#170a2c"))
			ck.draw_circle(Vector2(12, 12), 9.5, Color("#3fcf5e"))
			ck.draw_polyline(PackedVector2Array([Vector2(7, 12), Vector2(11, 16), Vector2(17, 8)]), Color.WHITE, 3.0, true))
		b.add_child(ck)
	b.pressed.connect(func():
		Sfx.play("click")
		sel = id
		fill())
	return b
