extends Control
## Ficha de un poder: que hace, que mejoras lleva y con que se combina.
## Sale al tocar el poder en la barra (o en la pausa). Cualquier toque la cierra.

signal closed

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const W := 500.0

var id := ""
var skills := {}
var pool: Array = []
var descs: Array = []            # texto de cada nivel (el ataque basico cambia con la clase)
var title := ""
var from := Rect2()              # casilla tocada: la ficha sale encima y la señala
var slot_maker: Callable         # game._skill_slot
var panel: Control
var born := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	born = Time.get_ticks_msec()
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.01, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	panel = UI.panel("dark")
	panel.custom_minimum_size = Vector2(W, 0)
	add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)
	_head(v)
	_levels(v)
	_combos(v)
	var tip := UI.label("Toca para cerrar", 14, Color("#8f89b8"), 3)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tip)
	var tap := UI.tap_area()
	tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func():
		if Time.get_ticks_msec() - born > 150:
			closed.emit())
	add_child(tap)
	_place.call_deferred()


func _place() -> void:
	panel.reset_size()
	var x := (size.x - panel.size.x) / 2.0
	var above := from.position.y - panel.size.y - 20.0
	if from.position.y > size.y * 0.7 and above > 8.0:
		panel.position = Vector2(x, above)
		# la casilla tocada queda iluminada y la ficha apunta hacia ella
		var mark := Control.new()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cx := clampf(from.get_center().x, x + 34.0, x + panel.size.x - 34.0)
		var y := panel.position.y + panel.size.y
		mark.draw.connect(func():
			mark.draw_colored_polygon(PackedVector2Array([Vector2(cx - 17, y - 3), Vector2(cx + 17, y - 3), Vector2(cx, y + 17)]), Color("#ffd35a")))
		add_child(mark)
		var s: Control = slot_maker.call(id, skills[id], from.size.x)
		s.position = from.position
		add_child(s)
		var ring := Panel.new()
		var sb := UI.box(Color(0, 0, 0, 0), Color("#ffd35a"), 13, 4, 0)
		ring.add_theme_stylebox_override("panel", sb)
		ring.position = from.position - Vector2(3, 3)
		ring.size = from.size + Vector2(6, 6)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ring)
		move_child(get_child(1 + 1), -1)     # el area de toque siempre arriba
	else:
		panel.position = Vector2(x, (size.y - panel.size.y) / 2.0)
	panel.pivot_offset = Vector2(panel.size.x / 2.0, panel.size.y)
	panel.scale = Vector2.ONE * 0.9
	modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.1)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _wrap(text: String, size: int, col: Color, w: float) -> Label:
	var l := UI.label(text, size, col, 4)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	return l


func _head(v: Control) -> void:
	var s: Dictionary = Data.SKILLS[id]
	var lv: int = skills[id]
	var evo := lv >= Data.EVOLVED
	var h := UI.hbox(14)
	v.add_child(h)
	h.add_child(slot_maker.call(id, lv, 92.0))
	var c := UI.vbox(2)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(c)
	c.add_child(UI.label(Data.EVOLVE[id].name if evo else title, 26, Color("#ffd84a") if evo else Color.WHITE, 7))
	var kind := "ATAQUE" if s.type == "weapon" else "PASIVA"
	var lt := "EVOLUCIONADO" if evo else "NIVEL %d DE %d" % [lv, Data.skill_max(id)]
	c.add_child(UI.label(kind + "  ·  " + lt, 14, Color("#ffa066") if s.type == "weapon" else Color("#7ac8ff"), 3))
	var text: String = Data.EVOLVE[id].desc if evo else descs[0]
	if not evo and descs.size() == 1:
		text += " por cada nivel"
	c.add_child(_wrap(text, 18, Color("#ece6ff"), 340.0))


## Mejoras del poder: encendidas las que ya tiene.
func _levels(v: Control) -> void:
	if descs.size() < 2 or skills[id] >= Data.EVOLVED:
		return
	var box := _box(v, Color(0.07, 0.05, 0.16, 0.75), Color(1, 1, 1, 0.08))
	for i in range(1, descs.size()):
		var has: bool = i < skills[id]
		var next: bool = i == skills[id]
		var r := UI.hbox(9)
		box.add_child(r)
		var dot := Control.new()
		dot.custom_minimum_size = Vector2(22, 22)
		dot.draw.connect(func():
			dot.draw_circle(Vector2(11, 11), 10.0, UI.OUTLINE)
			dot.draw_circle(Vector2(11, 11), 7.6, Color("#ffd35a") if has else (Color("#3f7a55") if next else Color("#3a3360")))
			if has:
				dot.draw_polyline(PackedVector2Array([Vector2(7, 11), Vector2(10, 14.5), Vector2(15.5, 7.5)]), Color("#4a2a08"), 2.6, true))
		r.add_child(dot)
		var l := UI.label(descs[i], 16, Color.WHITE if has else (Color("#8dff8d") if next else Color("#918bb8")), 4)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		if next:
			r.add_child(UI.label("SIGUIENTE", 12, Color("#8dff8d"), 3))


func _box(v: Control, bg: Color, edge: Color) -> VBoxContainer:
	var p := PanelContainer.new()
	var sb := UI.box(bg, edge, 14, 2, 0)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	v.add_child(p)
	var c := UI.vbox(6)
	p.add_child(c)
	return c


func _combos(v: Control) -> void:
	if skills[id] >= Data.EVOLVED:
		return
	var list: Array = []
	for k in Data.EVOLVE:
		if k == id or (Data.EVOLVE[k].with == id and (skills.has(k) or pool.has(k))):
			list.append(k)
	if list.is_empty():
		var n := UI.label("No tiene combinación con tu clase" if id != "slash" else "Tu ataque básico no se combina", 15, Color("#a79fd0"), 3)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		return
	var box := _box(v, Color(0.3, 0.17, 0.03, 0.6), Color("#c98a2a"))
	var t := UI.label("COMBINACIÓN" if list.size() == 1 else "COMBINACIONES", 16, Color("#ffd35a"), 4)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	for k in list:
		_combo(box, k)


func _combo(box: Control, k: String) -> void:
	var e: Dictionary = Data.EVOLVE[k]
	var wl: int = skills.get(k, 0)
	var has_w: bool = wl >= Data.MAX_SKILL
	var has_p: bool = skills.has(e.with)
	var r := UI.hbox(6)
	box.add_child(r)
	r.add_child(_piece(k, Data.MAX_SKILL, wl > 0))
	r.add_child(_sign("+"))
	r.add_child(_piece(e.with, 1, has_p))
	r.add_child(_sign("="))
	r.add_child(_piece(k, Data.EVOLVED, true))
	var c := UI.vbox(0)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(c)
	c.add_child(UI.label(e.name, 17, Color("#ffe27a"), 5))
	var wn: String = Data.SKILLS[k].name
	var pn: String = Data.SKILLS[e.with].name
	var st := ""
	var col := Color("#ffd0a0")
	if wl >= Data.EVOLVED:
		st = "¡Ya la tienes!"
		col = Color("#8dff8d")
	elif has_w and has_p:
		st = "¡Lista! Sale en tu próximo nivel"
		col = Color("#8dff8d")
	elif has_w:
		st = "Solo te falta " + pn
	elif has_p and wl > 0:
		st = "Sube %s al nivel 5" % wn
	elif has_p:
		st = "Consigue %s y súbelo al 5" % wn
	elif wl > 0:
		st = "Nivel 5 y conseguir " + pn
	else:
		st = "%s nivel 5 + %s" % [wn, pn]
	c.add_child(_wrap(st, 14, col, 190.0))


func _sign(s: String) -> Label:
	var l := UI.label(s, 22, Color("#ffd35a"), 4)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## Pieza de la receta; apagada si todavia no la tienes.
func _piece(k: String, lv: int, have: bool) -> Control:
	var h := Control.new()
	h.custom_minimum_size = Vector2(54, 54)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fr := UI.ui_image("ui_slot_%d" % (3 if lv >= Data.EVOLVED else (2 if Data.EVOLVE.has(k) else 1)), Vector2(54, 54))
	fr.set_anchors_preset(Control.PRESET_FULL_RECT)
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	h.add_child(fr)
	var ic := UI.icon(Data.skill_icon(k, lv), 0)
	ic.position = Vector2(4, 4)
	ic.size = Vector2(46, 46)
	h.add_child(ic)
	if not have:
		h.modulate = Color(0.5, 0.5, 0.62)
	return h
