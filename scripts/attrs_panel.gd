extends PanelContainer
## Reparto de atributos: hexagono con los seis, ficha del elegido con lo que cambia, y nada se gasta hasta confirmar.

signal changed

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const R := 94.0             # radio del hexagono
const RM := 124.0            # radio donde van los medallones
const MED := 72.0

var web: Control
var meds := {}               # atributo -> boton del medallon
var vals := {}               # atributo -> valor animado (0-1)
var ghost := {}
var add := {}                # puntos puestos sin confirmar
var sel := ""
var t := 0.0
var free_l: Label
var free_s: Label
var card: VBoxContainer
var stats: GridContainer
var ok: Button
var tip: Button
var burst := 0.0             # destello al confirmar


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.sbt("ui_panel_deep", 46, 46, 46, 46, 14))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(6)
	add_child(v)
	var head := UI.hbox(8)
	v.add_child(head)
	var ti := UI.label("ATRIBUTOS", 24, Color("#e9c46a"), 6)
	ti.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ti)
	var rb := UI.button("REINICIAR  %d" % Data.RESET_POINTS_COST, "gray", 14, Vector2(0, 42))
	rb.icon = UI.tex("coin")
	rb.add_theme_constant_override("icon_max_width", 20)
	rb.pressed.connect(_reset)
	head.add_child(rb)
	web = Control.new()
	web.custom_minimum_size = Vector2(0, 344)
	web.draw.connect(_draw_web)
	web.resized.connect(_place)
	v.add_child(web)
	for k in Data.POINT_ORDER:
		vals[k] = 0.0
		ghost[k] = 0.0
		var b := UI.tap_area()
		b.size = Vector2(MED + 20, MED + 40)
		b.pressed.connect(func():
			Sfx.play("tab")
			sel = k
			_refresh())
		var ic := UI.icon(Data.ATTRS[k].icon, int(MED * 0.72))
		ic.position = Vector2(10 + MED * 0.14, 4 + MED * 0.14)
		ic.size = Vector2.ONE * MED * 0.72
		ic.pivot_offset = ic.size / 2.0
		ic.name = "Ic"
		b.add_child(ic)
		var nm := UI.label(Data.ATTRS[k].name, 14, Color.WHITE, 5)
		nm.name = "Nm"
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.position = Vector2(-10, MED + 4)
		nm.size = Vector2(MED + 40, 20)
		b.add_child(nm)
		web.add_child(b)
		meds[k] = b
	free_l = UI.label("", 38, Color("#ffe27a"), 9)
	free_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	web.add_child(free_l)
	free_s = UI.label("", 11, Color("#ffe27a"), 4)
	free_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	web.add_child(free_s)
	var fr := UI.panel("dark")
	v.add_child(fr)
	card = UI.vbox(4)
	card.custom_minimum_size = Vector2(0, 150)
	fr.add_child(card)
	stats = GridContainer.new()
	stats.columns = 6
	stats.add_theme_constant_override("h_separation", 5)
	stats.add_theme_constant_override("v_separation", 6)
	v.add_child(stats)
	var row := UI.hbox(8)
	v.add_child(row)
	tip = UI.button("RECOMENDADO", "blue", 18, Vector2(0, 62))
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip.pressed.connect(_advise)
	row.add_child(tip)
	ok = UI.button("CONFIRMAR", "green", 20, Vector2(0, 62))
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(_confirm)
	row.add_child(ok)
	sel = Data.main_attr(Save.hero, Save.hdata().pts)
	_refresh()
	_place()


func _process(delta: float) -> void:
	t += delta
	burst = maxf(0.0, burst - delta * 1.6)
	var e := Save.hdata()
	var k2 := 1.0 - exp(-9.0 * delta)
	for k in vals:
		vals[k] = lerpf(vals[k], float(e.pts[k]) / Data.POINT_MAX, k2)
		ghost[k] = lerpf(ghost[k], float(e.pts[k] + int(add.get(k, 0))) / Data.POINT_MAX, k2)
		var ic: Control = meds[k].get_node("Ic")
		var goal := 1.0 + (0.07 * sin(t * 4.0) + 0.06 if k == sel else 0.0)
		ic.scale = ic.scale.lerp(Vector2.ONE * goal, k2)
	web.queue_redraw()


func _mid() -> Vector2:
	return Vector2(web.size.x / 2.0, 162.0)


func _dir(i: int) -> Vector2:
	return Vector2.UP.rotated(TAU * i / 6.0)


func _place() -> void:
	if meds.size() < 6 or free_s == null:
		return
	var c := _mid()
	for i in range(6):
		meds[Data.POINT_ORDER[i]].position = c + _dir(i) * RM * Vector2(1.16, 1.0) - Vector2(10 + MED / 2.0, 4 + MED / 2.0)
	free_l.size = Vector2(120, 56)
	free_l.position = c - Vector2(60, 34)
	free_s.size = Vector2(120, 20)
	free_s.position = c + Vector2(-60, 8)


func _left() -> int:
	var n: int = Save.hdata().free
	for k in add:
		n -= int(add[k])
	return n


# ------------------------------------------------------------------ DIBUJO

func _draw_web() -> void:
	var c := _mid()
	var col: Color = Data.HEROES[Save.hero].color
	# fondo del hexagono, oscuro al centro
	for k in [[1.06, Color(0.5, 0.46, 0.85, 0.22)], [1.0, Color("#191331")], [0.72, Color("#1f183c")], [0.42, Color("#272048")]]:
		var bg := PackedVector2Array()
		for i in range(6):
			bg.append(c + _dir(i) * R * float(k[0]))
		web.draw_colored_polygon(bg, k[1])
	for s in [0.25, 0.5, 0.75, 1.0]:
		var ring := PackedVector2Array()
		for i in range(7):
			ring.append(c + _dir(i) * R * float(s))
		web.draw_polyline(ring, Color(0.66, 0.68, 1.0, 0.5 if s == 1.0 else 0.16), 2.0 if s == 1.0 else 1.5, true)
	for i in range(6):
		web.draw_line(c, c + _dir(i) * RM * Vector2(1.16, 1.0) * 0.8, Color(0.66, 0.68, 1.0, 0.2), 1.5, true)
	# lo que quedaria (verde) y lo que ya se tiene (color de la clase)
	_shape(c, ghost, Color(0.45, 1.0, 0.55, 0.32), Color("#8dff8d"), 2.5)
	_shape(c, vals, Color(col.lightened(0.1), 0.62), col.lightened(0.55), 3.5)
	if burst > 0.0:
		var bl := PackedVector2Array()
		for i in range(7):
			bl.append(c + _dir(i) * R * (1.0 + 0.5 * (1.0 - burst)))
		web.draw_polyline(bl, Color(1.0, 0.95, 0.6, burst), 6.0 * burst + 1.0, true)
	web.draw_circle(c, 31.0, Color(0.06, 0.04, 0.13, 0.82))
	web.draw_arc(c, 31.0, 0, TAU, 40, Color("#ffe27a") if _left() > 0 else Color(0.5, 0.5, 0.75), 2.5, true)
	# medallones
	var e := Save.hdata()
	var mine := Data.main_attr(Save.hero, _after())
	for i in range(6):
		var k: String = Data.POINT_ORDER[i]
		var ac: Color = Data.ATTRS[k].color
		var p := c + _dir(i) * RM * Vector2(1.16, 1.0)
		var r := MED / 2.0
		if k == sel:
			web.draw_circle(p, r + 9.0 + 2.0 * sin(t * 4.0), Color(ac, 0.3))
		web.draw_circle(p, r + 3.0, UI.OUTLINE)
		web.draw_circle(p, r, ac.darkened(0.55))
		web.draw_circle(p - Vector2(0, 3), r - 8.0, ac.darkened(0.72))
		web.draw_arc(p, r - 3.5, 0, TAU, 48, Color(0.05, 0.03, 0.12, 0.85), 6.5, true)
		var a0 := -PI / 2.0
		var have := TAU * float(e.pts[k]) / Data.POINT_MAX
		var more := TAU * float(int(add.get(k, 0))) / Data.POINT_MAX
		if have > 0.0:
			web.draw_arc(p, r - 3.5, a0, a0 + have, 48, ac.lightened(0.15), 6.0, true)
		if more > 0.0:
			web.draw_arc(p, r - 3.5, a0 + have, a0 + have + more, 48, Color("#8dff8d"), 6.0, true)
		if k == mine:
			_star(p + Vector2(r * 0.72, -r * 0.72), 14.0)


func _shape(c: Vector2, v: Dictionary, fill: Color, line: Color, w: float) -> void:
	var p := PackedVector2Array()
	for i in range(6):
		# un minimo para que el hexagono se lea aunque este vacio
		p.append(c + _dir(i) * R * (0.4 + 0.6 * pow(float(v[Data.POINT_ORDER[i]]), 0.8)))
	web.draw_colored_polygon(p, fill)
	p.append(p[0])
	web.draw_polyline(p, line, w, true)
	for i in range(6):
		web.draw_circle(p[i], w + 1.2, line)


func _star(c: Vector2, r: float) -> void:
	for q in [[1.3, UI.OUTLINE], [1.0, Color("#ffd84a")]]:
		var p := PackedVector2Array()
		for i in range(10):
			p.append(c + Vector2.UP.rotated(TAU * i / 10.0) * r * float(q[0]) * (1.0 if i % 2 == 0 else 0.5))
		web.draw_colored_polygon(p, q[1])


# ------------------------------------------------------------------ DATOS

func _after() -> Dictionary:
	var out: Dictionary = Save.hdata().pts.duplicate()
	for k in add:
		out[k] += int(add[k])
	return out


static func stat_text(k: String, v: float) -> String:
	return "%.1f%%" % (v * 100.0) if k in ["crit", "spd", "cdr"] else ("%.1f" % v if v < 100.0 else str(int(round(v))))


func _refresh() -> void:
	var e := Save.hdata()
	var left := _left()
	free_l.text = str(left)
	free_l.label_settings.font_color = Color("#ffe27a") if left > 0 else Color("#8b8fb4")
	free_s.text = "PUNTO" if left == 1 else "PUNTOS"
	for k in meds:
		var nm: Label = meds[k].get_node("Nm")
		nm.text = "%s %d" % [Data.ATTRS[k].name, int(e.pts[k]) + int(add.get(k, 0))]
		nm.label_settings.font_color = Color("#8dff8d") if int(add.get(k, 0)) > 0 else (Data.ATTRS[k].color.lightened(0.45) if k == sel else Color("#d8daf0"))
	ok.disabled = add.is_empty()
	tip.disabled = left <= 0
	_fill_card(left)
	_fill_stats()


func _fill_card(left: int) -> void:
	for c in card.get_children():
		card.remove_child(c)
		c.queue_free()
	var a: Dictionary = Data.ATTRS[sel]
	var e := Save.hdata()
	var now: int = int(e.pts[sel]) + int(add.get(sel, 0))
	var h := UI.hbox(10)
	card.add_child(h)
	h.add_child(UI.icon(a.icon, 50))
	var tv := UI.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	var tr := UI.hbox(8)
	tv.add_child(tr)
	tr.add_child(UI.label(a.name, 23, a.color.lightened(0.35), 6))
	if sel == Data.main_attr(Save.hero, _after()):
		var tag := UI.label("  TU DAÑO  ", 13, Color("#2a1a00"), 0)
		var sb := UI.box(Color("#ffd84a"), UI.OUTLINE, 10, 2, 0)
		sb.set_content_margin_all(3)
		tag.add_theme_stylebox_override("normal", sb)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.add_child(tag)
	tv.add_child(UI.label("%d de %d puntos" % [now, Data.POINT_MAX], 14, Color("#a9addb"), 3))
	var l := UI.label(Data.attr_text(Save.hero, sel), 15, Color("#ece6ff"), 4)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(380, 38)
	card.add_child(l)
	var row := UI.hbox(8)
	card.add_child(row)
	for q in [[-1, "-", "gray"], [1, "+1", "green"], [5, "+5", "green"]]:
		var b := UI.button(q[1], q[2], 24, Vector2(0, 54))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = (int(add.get(sel, 0)) <= 0) if int(q[0]) < 0 else (left <= 0 or now >= Data.POINT_MAX)
		b.pressed.connect(func(): _step(int(q[0])))
		row.add_child(b)


func _step(n: int) -> void:
	var e := Save.hdata()
	var cur := int(add.get(sel, 0))
	if n > 0:
		n = mini(n, mini(_left(), Data.POINT_MAX - int(e.pts[sel]) - cur))
	cur = maxi(0, cur + n)
	if cur > 0:
		add[sel] = cur
	else:
		add.erase(sel)
	Sfx.play("upgrade" if n > 0 else "tab", -8.0)
	_refresh()


## Las seis cifras reales del heroe y cuanto subirian.
func _fill_stats() -> void:
	for c in stats.get_children():
		stats.remove_child(c)
		c.queue_free()
	var before := Save.hero_stats()
	var after := Save.hero_stats("", 0, _after())
	for k in Data.STAT_ORDER:
		var pn := PanelContainer.new()
		pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var up: float = after[k] - before[k]
		var hot := up > 0.00001
		var sb := UI.box(Color("#1d3a34") if hot else Color("#211a3f"), Color("#4fbf6a") if hot else Color("#3d3668"), 12, 2, 0)
		sb.set_content_margin_all(3)
		pn.add_theme_stylebox_override("panel", sb)
		pn.mouse_filter = Control.MOUSE_FILTER_PASS
		var v := UI.vbox(-3)
		pn.add_child(v)
		for q in [["Vel. atq." if k == "spd" else Data.STAT_NAMES[k], 12, Color("#a9addb")], [stat_text(k, after[k]), 17, Color("#8dff8d") if hot else Color.WHITE]]:
			var l := UI.label(q[0], q[1], q[2], 4)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		var d := UI.label("+" + stat_text(k, up) if hot else " ", 12, Color("#8dff8d"), 3)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(d)
		stats.add_child(pn)


func _advise() -> void:
	while _left() > 0:
		var k := Data.advise(Save.hero, _after())
		if k == "":
			break
		add[k] = int(add.get(k, 0)) + 1
		sel = k if add.size() == 1 else sel
	Sfx.play("upgrade", -6.0)
	_refresh()


func _confirm() -> void:
	if not Save.spend_points(add):
		return
	add = {}
	burst = 1.0
	Sfx.play("levelup", -5.0)
	_refresh()
	changed.emit()


func _reset() -> void:
	if not add.is_empty():
		add = {}
	elif Save.reset_points():
		Sfx.play("coin")
	else:
		Sfx.play("tab")
		return
	_refresh()
	changed.emit()
