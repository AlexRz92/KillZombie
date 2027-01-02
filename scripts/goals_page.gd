extends "res://scripts/page_kit.gd"
## Misiones del dia, logros y premio por entrar.

var tab := "daily"
var tabs := {}
var area: Control
const Rules = preload("res://scripts/mutators.gd")


func _ready() -> void:
	Save.goal.sync()
	page("MISIONES")
	var row := UI.hbox(6)
	body.add_child(row)
	for d in [["daily", "DIARIAS", "u_quest"], ["runs", "RETOS", "u_danger"], ["ach", "LOGROS", "u_trophy"], ["login", "PREMIO", "u_gift"]]:
		var b := UI.tap_area()
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := UI.ui_image("ui_tab_off", Vector2.ZERO)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		b.add_child(bg)
		var h := UI.hbox(4)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(UI.icon(d[2], 27))
		var l := UI.label(d[1], 14, Color.WHITE, 5)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		b.add_child(h)
		b.pressed.connect(func():
			Sfx.play("tab")
			tab = d[0]
			fill())
		row.add_child(b)
		tabs[d[0]] = {"bg": bg, "btn": b, "dot": null}
	area = Control.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(area)
	fill()


func fill() -> void:
	refresh_gold()
	var counts := {"daily": Save.goal.daily_ready(), "ach": Save.goal.ach_ready_n(), "login": int(Save.goal.login_ready()), "runs": 0}
	for k in tabs:
		tabs[k].bg.texture = UI.ui("ui_tab_on" if k == tab else "ui_tab_off")
		if tabs[k].dot != null:
			tabs[k].dot.queue_free()
		var d := dot(counts[k])
		d.position = Vector2(-4, -8)
		tabs[k].btn.add_child(d)
		tabs[k].dot = d
	var keep := 0
	for c in area.get_children():
		if c is ScrollContainer:
			keep = c.scroll_vertical
	clear(area)
	match tab:
		"daily": _daily()
		"ach": _achs(keep)
		"runs": _runs()
		"login": _login()


func _claim_btn(r: Dictionary, ready: bool, done: bool, fn: Callable) -> Control:
	if done:
		var v := UI.vbox(0)
		v.custom_minimum_size = Vector2(128, 0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var ck := Control.new()
		ck.custom_minimum_size = Vector2(40, 40)
		ck.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ck.draw.connect(func():
			ck.draw_circle(Vector2(20, 20), 19.0, UI.OUTLINE)
			ck.draw_circle(Vector2(20, 20), 15.5, Color("#3fcf5e"))
			ck.draw_polyline(PackedVector2Array([Vector2(12, 20), Vector2(18, 26), Vector2(28, 13)]), Color.WHITE, 4.5, true))
		v.add_child(ck)
		return v
	var b := UI.button("", "green" if ready else "gray", 18, Vector2(128, 66))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not ready
	var v2 := UI.vbox(-3)
	v2.set_anchors_preset(Control.PRESET_FULL_RECT)
	v2.offset_bottom = -6
	v2.alignment = BoxContainer.ALIGNMENT_CENTER
	v2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ready:
		var l := UI.label("COBRAR", 16, Color.WHITE, 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v2.add_child(l)
	v2.add_child(reward_row(r, 26.0 if ready else 30.0))
	b.add_child(v2)
	b.pressed.connect(func():
		var got: Dictionary = fn.call()
		fill()
		# solo oro: basta con el sonido y el numero; lo demas se celebra
		if got.has("item") or int(got.get("eggs", 0)) > 0:
			show_reward(got)
		else:
			Sfx.play("coin"))
	return b


func _daily() -> void:
	var v := UI.vbox(10)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	area.add_child(v)
	var got := 0
	for i in range(Save.goals.daily.size()):
		var q: Dictionary = Save.goals.daily[i]
		var def: Dictionary = Save.goal.DAILY[q.id]
		var done: bool = Save.goal.daily_done(i)
		got += int(q.got)
		var pn := UI.panel("dark")
		if q.got:
			pn.modulate = Color(1, 1, 1, 0.6)
		v.add_child(pn)
		var h := UI.hbox(12)
		pn.add_child(h)
		h.add_child(framed(def.icon, 72.0, 3 if done else 1))
		var c := UI.vbox(6)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(c)
		c.add_child(UI.label(def.text, 18, Color.WHITE, 5))
		c.add_child(progress(int(q.p), int(def.n), "green" if done else "blue"))
		h.add_child(_claim_btn({"gold": Save.goal.daily_gold()}, done, q.got, Save.goal.claim_daily.bind(i)))
	# premio por completarlas todas
	var gp := UI.panel("dark")
	v.add_child(gp)
	var gh := UI.hbox(12)
	gp.add_child(gh)
	gh.add_child(framed("chest_2", 72.0, 3))
	var gc := UI.vbox(6)
	gc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gc.alignment = BoxContainer.ALIGNMENT_CENTER
	gh.add_child(gc)
	gc.add_child(UI.label("Cobra las %d misiones" % Save.goals.daily.size(), 18, Color("#ffd84a"), 5))
	gc.add_child(progress(got, Save.goals.daily.size(), "gold" if UI.BAR_COLORS.has("gold") else "green"))
	gh.add_child(_claim_btn(Save.goal.BONUS, Save.goal.bonus_ready(), Save.goals.bonus, Save.goal.claim_bonus))
	var hl: int = Save.goal.hours_left()
	var n := UI.label("Misiones nuevas en %d hora%s" % [hl, "" if hl == 1 else "s"], 15, Color("#bba8ff"), 4)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)


func _achs(keep: int) -> void:
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.add_child(sc)
	var v := UI.vbox(9)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	# primero lo que se puede cobrar, al final lo terminado
	var ids: Array = Save.goal.ACH.keys()
	var rank := func(id): return 0 if Save.goal.ach_ready(id) else (2 if Save.goal.ach_tier(id) >= 4 else 1)
	var sorted: Array = []
	for r in range(3):
		for id in ids:
			if rank.call(id) == r:
				sorted.append(id)
	for id in sorted:
		var a: Dictionary = Save.goal.ACH[id]
		var tr: int = Save.goal.ach_tier(id)
		var full := tr >= 4
		var top: int = a.n[mini(tr, 3)]
		var pn := UI.panel("dark")
		v.add_child(pn)
		var h := UI.hbox(12)
		pn.add_child(h)
		h.add_child(framed(a.icon, 76.0, mini(tr, 3)))
		var c := UI.vbox(4)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(c)
		var hh := UI.hbox(8)
		var nm := UI.label(a.name, 19, Color("#ffd84a"), 5)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hh.add_child(nm)
		var st := UI.star_row(tr, 4, 17.0)
		st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hh.add_child(st)
		c.add_child(hh)
		c.add_child(UI.label(a.one if top == 1 else a.text % UI.fmt_num(top), 14, Color("#e8dcff"), 4))
		c.add_child(progress(Save.goal.value(a.key), top, "green" if Save.goal.ach_ready(id) or full else "blue", 20))
		h.add_child(_claim_btn(Save.goal.ACH_REWARD[mini(tr, 3)], Save.goal.ach_ready(id), full, Save.goal.claim_ach.bind(id)))
	UI.touch_scroll(sc)
	sc.set_deferred("scroll_vertical", keep)


## Reto del dia y de la semana: mapa, reglas especiales y premio.
func _runs() -> void:
	var v := UI.vbox(12)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	area.add_child(v)
	for k in ["dia", "semana"]:
		var pl: Dictionary = Rules.plan(k)
		var inf: Dictionary = Rules.KINDS[k]
		var map: Dictionary = Data.CHAPTERS[pl.map]
		var done: bool = Rules.done(k)
		var pn := UI.panel("dark")
		v.add_child(pn)
		var c := UI.vbox(7)
		pn.add_child(c)
		var h := UI.hbox(8)
		c.add_child(h)
		var t := UI.label(inf.name, 24, Color("#ff8a6a") if k == "dia" else Color("#d08aff"), 7)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		var lf := UI.label(Rules.left_text(k), 14, Color("#bba8ff"), 4)
		lf.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(lf)
		var mid := UI.hbox(10)
		c.add_child(mid)
		var im := UI.ui_image("isle_" + map.id, Vector2(150, 140))
		im.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mid.add_child(im)
		var mv := UI.vbox(5)
		mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.add_child(mv)
		mv.add_child(UI.label("%s · hasta la oleada %d" % [map.name, pl.wave], 15, map.color.lightened(0.4), 4))
		for m in pl.mods:
			var d: Dictionary = Rules.MODS[m]
			var r := UI.hbox(7)
			var ic := UI.icon(d.icon, 36)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(ic)
			var tv := UI.vbox(-2)
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tv.add_child(UI.label(d.name, 16, Color("#ffd84a"), 4))
			var dl := UI.label(d.desc, 13, Color("#ece6ff"), 3)
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dl.custom_minimum_size = Vector2(240, 0)
			tv.add_child(dl)
			r.add_child(tv)
			mv.add_child(r)
		var b := UI.hbox(10)
		c.add_child(b)
		var rw := reward_row(inf.reward, 38.0)
		rw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if done:
			rw.modulate = Color(1, 1, 1, 0.35)
		b.add_child(rw)
		var go := UI.button("REPETIR" if done else "¡ACEPTAR!", "gray" if done else "orange", 22, Vector2(190, 64))
		go.pressed.connect(func():
			Sfx.play("horn")
			Save.challenge = pl
			Save.endless_run = false
			get_tree().change_scene_to_file("res://scenes/game.tscn"))
		b.add_child(go)


func _login() -> void:
	var v := UI.vbox(12)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	area.add_child(v)
	var t := UI.label("Entra cada día y llévate un premio.\nSi faltas un día, sigues donde quedaste.", 17, Color("#e8dcff"), 4)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var ready: bool = Save.goal.login_ready()
	var n: int = Save.goals.login
	# posicion dentro de la semana; ya cobrado hoy = la casilla anterior sigue marcada
	var at := n % 7 if ready or n == 0 or n % 7 != 0 else 7
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	for i in range(6):
		g.add_child(_day(i, at, ready))
	v.add_child(_day(6, at, ready))
	var b := UI.button("COBRAR PREMIO" if ready else "VUELVE MAÑANA", "orange" if ready else "gray", 30, Vector2(0, 84))
	b.disabled = not ready
	b.pressed.connect(func():
		var got: Dictionary = Save.goal.claim_login()
		fill()
		show_reward(got, "DÍA %d" % (((int(Save.goals.login) - 1) % 7) + 1)))
	v.add_child(b)


func _day(i: int, at: int, ready: bool) -> Control:
	var taken := i < at
	var now := i == at and ready
	var r: Dictionary = Save.goal.LOGIN[i]
	var p := PanelContainer.new()
	var sb := UI.box(Color("#4a2f0a") if now else (Color("#1d2f4a") if taken else Color("#231a44")), Color("#ffd35a") if now else (Color("#3f9a6a") if taken else Color("#574a8c")), 18, 4 if now else 3, 4)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(164, 152 if i < 6 else 128)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var l := UI.label("DÍA %d" % (i + 1), 16, Color("#ffe27a") if now else Color("#cfc4f0"), 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var big: String = "u_egg" if r.has("eggs") else ({"wood": "chest_1", "silver": "chest_2", "gold": "chest_3"}[r.chest] if r.has("chest") else "coin")
	var ic := UI.icon(big, 66)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var tx: String = "Huevo" if r.has("eggs") else (Save.chest_def(r.chest).name if r.has("chest") else "")
	if r.has("gold"):
		tx += ("  +  " if tx != "" else "") + UI.fmt_num(r.gold) + " de oro"
	var tl := UI.label(tx, 14, Color.WHITE, 4)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	if taken:
		v.modulate = Color(1, 1, 1, 0.4)
		var ck := Control.new()
		ck.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ck.draw.connect(func():
			var c: Vector2 = ck.size / 2.0
			ck.draw_circle(c, 25.0, UI.OUTLINE)
			ck.draw_circle(c, 21.0, Color("#3fcf5e"))
			ck.draw_polyline(PackedVector2Array([c + Vector2(-10, 0), c + Vector2(-2, 8), c + Vector2(11, -9)]), Color.WHITE, 6.0, true))
		p.add_child(ck)
	elif now:
		UI.shine(p, "ui_slot_3", 0.35, 0.5)
	return p
