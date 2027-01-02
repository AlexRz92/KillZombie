extends "res://scripts/page_kit.gd"
## Mascotas: la elegida se ve en 3D, abajo la coleccion y los huevos.

const Minis = preload("res://scripts/minis.gd")

var sel := ""
var content: VBoxContainer
var shown := ""
var view_form := 0            # forma que se mira sin tenerla (0 = la actual)
var model: Dictionary = {}
var t := 0.0


func _ready() -> void:
	sel = Save.pet if Save.pet != "" else (Save.pets.keys()[0] if not Save.pets.is_empty() else "raptor")
	page("MASCOTAS")
	_stage(236.0, Vector3(0, 1.85, 6.0), 0.66)
	vp.get_camera_3d().h_offset = 0.28
	content = UI.vbox(10)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(content)
	fill()


func _process(delta: float) -> void:
	t += delta
	spin.rotation.y = 0.35 + sin(t * 0.7) * 0.5


func _show_model() -> void:
	var form := view_form if view_form > 0 else (Data.pet_form(Save.pets[sel].lvl) if Save.pets.has(sel) else 1)
	if shown == "%s%d" % [sel, form]:
		return
	shown = "%s%d" % [sel, form]
	clear(spin)
	model = Minis.build(sel, 1.0, form)
	model.model.scale = Vector3.ONE * Data.PETS[sel].get("view", 1.0)
	spin.add_child(model.root)
	model.anim.play("idle")
	model.root.scale = Vector3.ONE * 0.85
	model.root.create_tween().tween_property(model.root, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func fill() -> void:
	refresh_gold()
	_show_model()
	clear(content)
	var d: Dictionary = Data.PETS[sel]
	var have: bool = Save.pets.has(sel)
	var lv: int = Save.pets[sel].lvl if have else 1
	var rcol: Color = UI.RARITY_COL[d.r]
	# a las que faltan se las ve en sombra
	view.modulate = Color.WHITE if have else Color(0.1, 0.08, 0.22)
	_forms(lv if have else 0)
	var pn := UI.panel("dark")
	content.add_child(pn)
	var v := UI.vbox(5)
	pn.add_child(v)
	var h := UI.hbox(8)
	v.add_child(h)
	var nm := UI.label(d.name if have else "¿¿¿???", 27, rcol.lightened(0.3), 7)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nm)
	var lt := UI.label("%s%s" % [UI.RARITY_NAME[d.r], "  ·  Nv %d / %d" % [lv, Save.pet_cap(sel)] if have else ""], 16, rcol.lightened(0.35), 4)
	lt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(lt)
	v.add_child(UI.label(d.desc, 17, Color("#ece6ff"), 4))
	for k in d.perk:
		var val: float = Data.pet_perk(sel, lv)[k] * 100.0
		var nxt := ""
		if have and lv < Save.pet_cap(sel):
			nxt = "   >  %s" % _amount_text(k, Data.pet_perk(sel, lv + 1)[k] * 100.0)
		v.add_child(UI.label("+%s de %s mientras te acompaña%s" % [_amount_text(k, val), d.perk_name, nxt], 16, Color("#8dff8d"), 4))
	if have:
		var br := UI.hbox(8)
		v.add_child(br)
		var on := Save.pet == sel
		var eq := UI.button("TE ACOMPAÑA" if on else "LLEVAR", "gray" if on else "orange", 19, Vector2(0, 60))
		eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eq.pressed.connect(func():
			Save.pet = "" if on else sel
			Save.save_game()
			Sfx.play("upgrade")
			fill()
			if not on:
				model.anim.play("dance", 0.15))
		br.add_child(eq)
		var maxed := lv >= Save.pet_cap(sel)
		var up := UI.button("NIVEL TOPE" if maxed else "SUBIR  %s" % UI.fmt_num(Save.pet_cost(sel)), "green", 19, Vector2(0, 60))
		up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not maxed:
			up.icon = UI.tex("coin")
		up.disabled = maxed or Save.gold < Save.pet_cost(sel)
		up.pressed.connect(func():
			var before := Data.pet_form(Save.pets[sel].lvl)
			if Save.pet_up(sel):
				view_form = 0
				if Data.pet_form(Save.pets[sel].lvl) > before:
					fill()
					_evolved(Data.pet_form(Save.pets[sel].lvl))
					return
				Sfx.play("levelup", -4.0)
				model.anim.play("dance", 0.15)
				model.root.scale = Vector3(1.15, 0.85, 1.15)
				model.root.create_tween().tween_property(model.root, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				fill())
		br.add_child(up)
		if maxed and Save.pets[sel].dup < Data.PET_MAX_DUP:
			var tip := UI.label("Consigue otra igual en un huevo para subir el tope", 14, Color("#ffd0a0"), 3)
			tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(tip)
	# coleccion
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	content.add_child(g)
	for id in Data.PETS:
		g.add_child(_tile(id))
	# huevos
	var ep := UI.panel("dark")
	content.add_child(ep)
	var eh := UI.hbox(12)
	ep.add_child(eh)
	var ei := UI.icon("u_egg", 92)
	ei.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eh.add_child(ei)
	var ev := UI.vbox(4)
	ev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eh.add_child(ev)
	ev.add_child(UI.label("HUEVOS: %d" % Save.eggs, 23, Color("#bfe8ff"), 6))
	var od := UI.hbox(8)
	for i in range(4):
		od.add_child(UI.label("%d%%" % roundi(Data.EGG_ODDS[i] * 100.0), 15, UI.RARITY_COL[i].lightened(0.15), 4))
	od.add_child(UI.label("·  Épica o mejor en %d" % maxi(1, Data.EGG_PITY - Save.egg_pity), 14, Color("#ffe27a"), 4))
	ev.add_child(od)
	var eb := UI.hbox(8)
	ev.add_child(eb)
	var op := UI.button("ABRIR", "orange", 20, Vector2(0, 58))
	op.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	op.disabled = Save.eggs <= 0
	op.pressed.connect(_hatch)
	eb.add_child(op)
	var bu := UI.button("+1  %s" % UI.fmt_num(Data.EGG_COST), "purple" if Save.gold >= Data.EGG_COST else "gray", 20, Vector2(0, 58))
	bu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bu.icon = UI.tex("coin")
	bu.pressed.connect(func():
		if Save.buy_egg():
			Sfx.play("coin")
			fill()
		else:
			Sfx.play("hurt", -6.0))
	eb.add_child(bu)


## Las tres formas de la mascota, arriba a la derecha: tocar una la enseña en el pedestal.
func _forms(lv: int) -> void:
	var holder: Control = view.get_parent()
	if holder.has_node("forms"):
		var old := holder.get_node("forms")
		holder.remove_child(old)
		old.queue_free()
	var box := UI.vbox(5)
	box.name = "forms"
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.offset_left = -74
	box.offset_top = 6
	holder.add_child(box)
	var now := Data.pet_form(maxi(lv, 1))
	for f in range(1, 4):
		var got := lv > 0 and f <= now
		var b := UI.tap_area()
		b.custom_minimum_size = Vector2(74, 74)
		var fr := UI.ui_image("ui_slot_%d" % ([0, 2, 3][f - 1]) if got else "ui_slot_empty", Vector2.ZERO)
		fr.set_anchors_preset(Control.PRESET_FULL_RECT)
		fr.stretch_mode = TextureRect.STRETCH_SCALE
		b.add_child(fr)
		var ic := UI.ui_image(Data.pet_pic(sel, f), Vector2.ZERO)
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 7
		ic.offset_right = -7
		ic.offset_top = 5
		ic.offset_bottom = -9
		ic.modulate = Color.WHITE if got else Color(0.16, 0.12, 0.32)
		b.add_child(ic)
		if not got:
			var l := UI.label("Nv %d" % Data.PET_FORMS[f - 1], 15, Color("#ffe27a"), 5)
			l.set_anchors_preset(Control.PRESET_FULL_RECT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			l.offset_bottom = -6
			b.add_child(l)
		if (view_form if view_form > 0 else now) == f:
			var s := UI.ui_image("ui_slot_sel", Vector2.ZERO)
			s.set_anchors_preset(Control.PRESET_FULL_RECT)
			s.stretch_mode = TextureRect.STRETCH_SCALE
			b.add_child(s)
		b.disabled = lv <= 0
		b.pressed.connect(func():
			Sfx.play("click")
			view_form = f
			_show_model()
			_forms(lv))
		box.add_child(b)


## Cambio de forma: destello blanco, la silueta nueva y a celebrar.
func _evolved(form: int) -> void:
	close_pop()
	pop = Control.new()
	pop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(pop)
	var d: Dictionary = Data.PETS[sel]
	var col := Color.html(Minis.EVO[sel][form - 2].glow)
	var dim := ColorRect.new()
	dim.color = Color(col.darkened(0.88), 0.95)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pop.add_child(dim)
	var mid := size / 2.0 - Vector2(0, 80)
	var rays := Control.new()
	rays.position = mid
	rays.draw.connect(func():
		for i in range(16):
			var a := TAU * i / 16.0
			rays.draw_polygon(PackedVector2Array([Vector2.RIGHT.rotated(a - 0.02) * 60.0, Vector2.RIGHT.rotated(a - 0.09) * 620.0, Vector2.RIGHT.rotated(a + 0.09) * 620.0, Vector2.RIGHT.rotated(a + 0.02) * 60.0]), PackedColorArray([Color(col, 0.55), Color(col, 0.0), Color(col, 0.0), Color(col, 0.55)])))
	pop.add_child(rays)
	rays.create_tween().set_loops().tween_property(rays, "rotation", TAU, 12.0).from(0.0)
	var pics: Array = []
	for f in [form - 1, form]:
		var im := UI.ui_image(Data.pet_pic(sel, f), Vector2(320, 320))
		im.size = Vector2(320, 320)
		im.position = mid - Vector2(160, 160)
		im.pivot_offset = Vector2(160, 160)
		pop.add_child(im)
		pics.append(im)
	pics[1].modulate.a = 0.0
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.add_child(flash)
	var ok := UI.button("¡GENIAL!", "green", 30, Vector2(400, 78))
	ok.position = Vector2(size.x / 2.0 - 200, size.y - 170)
	ok.visible = false
	ok.pressed.connect(close_pop)
	pop.add_child(ok)
	Sfx.play("open")
	var tw := pop.create_tween()
	# la forma vieja late cada vez mas blanca
	for i in range(6):
		tw.tween_property(pics[0], "scale", Vector2.ONE * (1.06 + 0.03 * i), 0.13)
		tw.parallel().tween_property(pics[0], "modulate", Color(1.5 + i, 1.5 + i, 1.5 + i), 0.13)
		tw.tween_property(pics[0], "scale", Vector2.ONE * 0.95, 0.1)
	tw.tween_property(flash, "color:a", 1.0, 0.12)
	tw.tween_callback(func():
		pics[0].visible = false
		pics[1].modulate.a = 1.0
		UI.pop(pics[1])
		Sfx.play("boss_rage" if form == 3 else "ab_mage", -2.0)
		Sfx.buzz(160)
		for q in [["¡%s HA EVOLUCIONADO!" % d.name.to_upper(), 32, col.lightened(0.5), 190], ["Forma %s  ·  +%d%% de daño" % ["final" if form == 3 else "feroz", roundi((Data.PET_FORM_DMG[form - 1] - 1.0) * 100.0)], 21, Color("#ffe27a"), 240]]:
			var l := UI.label(q[0], q[1], q[2], 8)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.position = Vector2(0, mid.y + q[3])
			l.size = Vector2(size.x, 50)
			pop.add_child(l)
		ok.visible = true)
	tw.tween_property(flash, "color:a", 0.0, 0.5)


func _amount_text(k: String, v: float) -> String:
	return "%.1f" % (v / 100.0) if k == "def" else "%.1f%%" % v


func _tile(id: String) -> Control:
	var d: Dictionary = Data.PETS[id]
	var have: bool = Save.pets.has(id)
	var b := UI.tap_area()
	b.custom_minimum_size = Vector2(76, 76)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fr := UI.ui_image("ui_slot_%d" % d.r if have else "ui_slot_empty", Vector2.ZERO)
	fr.set_anchors_preset(Control.PRESET_FULL_RECT)
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	b.add_child(fr)
	var ic := UI.ui_image(Data.pet_pic(id, Data.pet_form(Save.pets[id].lvl) if have else 1), Vector2.ZERO)
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 7
	ic.offset_right = -7
	ic.offset_top = 6
	ic.offset_bottom = -9
	if not have:
		ic.modulate = Color(0.12, 0.09, 0.25)
	b.add_child(ic)
	if id == sel:
		var s := UI.ui_image("ui_slot_sel", Vector2.ZERO)
		s.set_anchors_preset(Control.PRESET_FULL_RECT)
		s.stretch_mode = TextureRect.STRETCH_SCALE
		b.add_child(s)
	if id == Save.pet:
		var p := UI.icon("u_paw", 26)
		p.position = Vector2(-2, -4)
		b.add_child(p)
	b.pressed.connect(func():
		Sfx.play("click")
		sel = id
		view_form = 0
		fill())
	return b


func _hatch() -> void:
	var r: Dictionary = Save.hatch()
	if r.is_empty():
		return
	close_pop()
	pop = Control.new()
	pop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(pop)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.01, 0.08, 0.93)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pop.add_child(dim)
	var d: Dictionary = Data.PETS[r.id]
	var rcol: Color = UI.RARITY_COL[d.r]
	var mid := size / 2.0 - Vector2(0, 70)
	var gl := TextureRect.new()
	gl.texture = load("res://assets/sprites/fx_glow.png")
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.size = Vector2(640, 640)
	gl.position = mid - gl.size / 2.0
	gl.modulate = Color(rcol, 0.0)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.add_child(gl)
	var rays := Control.new()
	rays.position = mid
	rays.modulate.a = 0.0
	rays.draw.connect(func():
		for i in range(14):
			var a := TAU * i / 14.0
			rays.draw_colored_polygon(PackedVector2Array([Vector2.RIGHT.rotated(a - 0.08) * 90.0, Vector2.RIGHT.rotated(a) * 290.0, Vector2.RIGHT.rotated(a + 0.08) * 90.0]), Color(rcol.lightened(0.4), 0.35)))
	pop.add_child(rays)
	var egg := UI.icon("u_egg", 230)
	egg.size = Vector2(230, 230)
	egg.pivot_offset = Vector2(115, 215)
	egg.position = mid - Vector2(115, 115)
	pop.add_child(egg)
	var ok := UI.button("¡GENIAL!", "green", 30, Vector2(400, 78))
	ok.position = Vector2(size.x / 2.0 - 200, size.y - 170)
	ok.visible = false
	ok.pressed.connect(func():
		close_pop()
		sel = r.id
		fill())
	pop.add_child(ok)
	Sfx.play("open")
	var tw := pop.create_tween()
	for i in range(9):
		tw.tween_property(egg, "rotation", (0.05 + 0.02 * i) * (1.0 if i % 2 == 0 else -1.0), 0.08)
	tw.tween_property(egg, "scale", Vector2(1.25, 0.8), 0.08)
	tw.tween_property(egg, "scale", Vector2(0.8, 1.3), 0.08)
	tw.tween_callback(func():
		egg.visible = false
		gl.modulate.a = 0.85
		rays.modulate.a = 1.0
		rays.create_tween().set_loops().tween_property(rays, "rotation", TAU, 14.0).from(0.0)
		Sfx.play("legend" if d.r == 3 else ("epic" if d.r == 2 else "chest"))
		Sfx.buzz(60 + 40 * d.r)
		var im := UI.ui_image(Data.pet_pic(r.id, Data.pet_form(Save.pets[r.id].lvl)), Vector2(290, 290))
		im.size = Vector2(290, 290)
		im.position = mid - Vector2(145, 145)
		im.pivot_offset = Vector2(145, 145)
		pop.add_child(im)
		UI.pop(im)
		for q in [[d.name, 42, rcol.lightened(0.35), 175], [UI.RARITY_NAME[d.r].to_upper(), 22, rcol, 230],
			["¡NUEVA MASCOTA!" if r.new else ("¡Repetida! Tope de nivel: %d" % Save.pet_cap(r.id) if r.gold == 0 else "¡Repetida! +%s de oro" % UI.fmt_num(r.gold)), 21, Color("#ffe27a"), 264]]:
			var l := UI.label(q[0], q[1], q[2], 8)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.position = Vector2(0, mid.y + q[3])
			l.size = Vector2(size.x, 50)
			pop.add_child(l)
		ok.visible = true)
