extends Control
## Menu principal: Inicio (heroe 3D), Equipo, Heroe (nivel y puntos) y Tienda (cofres).

const Data = preload("res://scripts/data.gd")
const ClassTree = preload("res://scripts/class_tree.gd")
const HeroSelect = preload("res://scripts/hero_select.gd")
const UI = preload("res://scripts/ui.gd")
const WorldMap = preload("res://scripts/world_map.gd")
const Guide = preload("res://scripts/guide.gd")
const AttrsPanel = preload("res://scripts/attrs_panel.gd")
const GoalsPage = preload("res://scripts/goals_page.gd")
const Legend = preload("res://scripts/legend.gd")
const PetsPage = preload("res://scripts/pets_page.gd")
const SkinsPage = preload("res://scripts/skins_page.gd")
const Rules = preload("res://scripts/mutators.gd")
const PageKit = preload("res://scripts/page_kit.gd")

var page_area: Control
var pages := {}
var nav := {}
var cur := "home"
var overlay: Control
var tree_scroll: ScrollContainer
var sell_mode := false       # mochila en modo "marcar para vender"
var sell_sel := {}           # indice de objeto -> true
var bag_filter := -1         # -1 todo, o rareza
var bag_scroll_box: ScrollContainer
var gold_label: Label
var top_name: Label
var top_xp: ProgressBar
var top_xp_label: Label
var top_badge_box: Control
var hero_view: SubViewportContainer
var stage: SubViewport
var stage_hero: Dictionary = {}
var stage_key := ""           # aspecto que se esta mostrando, para no rehacerlo si no cambio
var stage_cam: Camera3D
var slot_sel := 0
var stage_root: Node3D
var drag_rot := 0.0
var dragging := false
var sel_item := -1
var t := 0.0
var confirm_sell := -1
var confirm_reset := false
var hero_dot: Label
var play_glow: Control
var chest_tw: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	preload("res://scripts/gfx.gd").apply(get_viewport())
	Save.challenge = {}
	_build()
	_goto("home", true)
	Sfx.start_music("menu")
	if Save.last_run.get("points", 0) > 0:
		var pts: int = Save.last_run.points
		var lv: int = Save.last_run.lv_to
		Save.last_run = {}
		_popup_levelup(lv, pts)
	else:
		Save.last_run = {}
		# premio del dia: se abre solo, pero no a quien todavia no ha jugado
		if Save.goal.login_ready() and Save.games > 0:
			_open_goals("login")


func _process(delta: float) -> void:
	t += delta
	if stage_root and not dragging:
		drag_rot = lerp_angle(drag_rot, 0.3 + sin(t * 0.5) * 0.22, delta * 1.5)
	if stage_root:
		stage_root.rotation.y = drag_rot
	if not stage_hero.is_empty() and stage_hero.has("ring") and is_instance_valid(stage_hero.ring):
		stage_hero.ring.rotation.y = t * 0.8
	if play_glow and is_instance_valid(play_glow):
		play_glow.modulate.a = 0.35 + 0.35 * (0.5 + 0.5 * sin(t * 3.0))


func _exit_tree() -> void:
	# el escenario puede estar fuera del arbol si se sale en mitad de un cambio de pagina
	if hero_view != null and is_instance_valid(hero_view) and hero_view.get_parent() == null:
		hero_view.free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if overlay:
			if overlay is PageKit and overlay.back():
				return
			_close_page()
		elif cur != "home":
			_goto("home")


# ================================================================== ESTRUCTURA

func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = UI.ui("bg_menu")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# brasas flotantes
	var em := CPUParticles2D.new()
	em.amount = 26
	em.lifetime = 7.0
	em.preprocess = 7.0
	em.texture = load("res://assets/sprites/fx_glow.png")
	em.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	em.emission_rect_extents = Vector2(300, 10)
	em.position = Vector2(270, 980)
	em.direction = Vector2(0, -1)
	em.spread = 12.0
	em.gravity = Vector2.ZERO
	em.initial_velocity_min = 40.0
	em.initial_velocity_max = 95.0
	em.scale_amount_min = 0.1
	em.scale_amount_max = 0.35
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.7, 0.3, 0.0))
	gr.add_point(0.3, Color(1.0, 0.75, 0.35, 0.7))
	gr.set_color(gr.get_point_count() - 1, Color(0.8, 0.4, 1.0, 0.0))
	em.color_ramp = gr
	add_child(em)

	var root := UI.vbox(0)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(_build_top())
	page_area = Control.new()
	page_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_area.clip_contents = false
	root.add_child(page_area)
	root.add_child(_build_nav())
	for k in ["shop", "gear", "home", "hero"]:
		var p := Control.new()
		p.set_anchors_preset(Control.PRESET_FULL_RECT)
		p.visible = false
		page_area.add_child(p)
		pages[k] = p


func _build_top() -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 12 + int(UI.safe_top(self)))
	m.add_theme_constant_override("margin_bottom", 4)
	var h := UI.hbox(10)
	m.add_child(h)
	top_badge_box = Control.new()
	top_badge_box.custom_minimum_size = Vector2(66, 66)
	h.add_child(top_badge_box)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	top_name = UI.label("", 24)
	v.add_child(top_name)
	var xr := Control.new()
	xr.custom_minimum_size = Vector2(0, 22)
	top_xp = UI.bar("blue", 22)
	top_xp.set_anchors_preset(Control.PRESET_FULL_RECT)
	xr.add_child(top_xp)
	top_xp_label = UI.label("", 14, Color.WHITE, 4)
	top_xp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_xp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	xr.add_child(top_xp_label)
	v.add_child(xr)
	var gp := UI.panel("glass")
	var gs := UI.sbt("ui_panel_glass", 40, 40, 40, 40, 10)
	gs.content_margin_left = 16
	gs.content_margin_right = 20
	gs.content_margin_top = 8
	gs.content_margin_bottom = 8
	gp.add_theme_stylebox_override("panel", gs)
	var gh := UI.hbox(8)
	gh.add_child(UI.icon("coin", 34))
	gold_label = UI.label("0", 26, Color("#ffd84a"))
	gh.add_child(gold_label)
	gp.add_child(gh)
	h.add_child(gp)
	var gear := tap_icon("ui_gear", 58)
	gear.pressed.connect(func():
		Sfx.play("click")
		_popup_settings())
	h.add_child(gear)
	return m


func tap_icon(ui_name: String, size: int) -> Button:
	var b := UI.tap_area()
	b.custom_minimum_size = Vector2(size, size)
	var img := UI.ui_image(ui_name, Vector2(size, size))
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(img)
	return b


func _build_nav() -> Control:
	var p := PanelContainer.new()
	var sb := UI.sbt("ui_tabbar", 44, 44, 44, 44, 8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 12
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	var h := UI.hbox(6)
	p.add_child(h)
	var defs := [["shop", "chest_2", "Tienda"], ["gear", "i_armor", "Equipo"], ["home", "i_sword", "Inicio"], ["hero", "i_helmet", "Héroe"]]
	for d in defs:
		var b := UI.tap_area()
		b.custom_minimum_size = Vector2(0, 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bgt := UI.ui_image("ui_tab_off", Vector2.ZERO)
		bgt.set_anchors_preset(Control.PRESET_FULL_RECT)
		bgt.stretch_mode = TextureRect.STRETCH_SCALE
		b.add_child(bgt)
		var v := UI.vbox(0)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := UI.icon(d[1], 52)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var l := UI.label(d[2], 16, Color.WHITE, 4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		b.add_child(v)
		var key: String = d[0]
		b.pressed.connect(func():
			Sfx.play("tab")
			_goto(key))
		h.add_child(b)
		nav[key] = {"btn": b, "bg": bgt, "icon": ic, "label": l}
		if key == "hero":
			hero_dot = UI.label("", 14, Color.WHITE, 4)
			hero_dot.position = Vector2(8, 4)
			b.add_child(hero_dot)
	return p


func _goto(key: String, instant := false) -> void:
	cur = key
	confirm_sell = -1
	confirm_reset = false
	sell_mode = false
	sell_sel.clear()
	for k in pages.keys():
		pages[k].visible = k == key
	for k in nav.keys():
		var on: bool = k == key
		nav[k].bg.texture = UI.ui("ui_tab_on" if on else "ui_tab_off")
		nav[k].icon.modulate = Color.WHITE if on else Color(1, 1, 1, 0.65)
		nav[k].label.modulate = Color.WHITE if on else Color(1, 1, 1, 0.65)
	_refresh_top()
	match key:
		"home": _fill_home()
		"gear": _fill_gear()
		"hero": _fill_hero()
		"shop": _fill_shop()
	if not instant:
		var pg: Control = pages[key]
		pg.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(pg, "modulate:a", 1.0, 0.18)


func _clear(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _refresh_top() -> void:
	gold_label.text = UI.fmt_num(Save.gold)
	var e := Save.hdata()
	top_name.text = Data.HEROES[Save.hero].name
	_clear(top_badge_box)
	var bd := UI.badge(e.lvl, 66)
	bd.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_badge_box.add_child(bd)
	var need := Data.hero_xp_need(e.lvl)
	top_xp.max_value = need
	top_xp.value = e.xp if e.lvl < Data.HERO_MAX_LEVEL else need
	top_xp_label.text = "%d / %d" % [e.xp, need] if e.lvl < Data.HERO_MAX_LEVEL else "NIVEL MÁXIMO"
	hero_dot.text = ("  %d  " % e.free) if e.free > 0 else ""
	if e.free > 0:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#e84a4a")
		sb.set_corner_radius_all(14)
		sb.border_color = UI.OUTLINE
		sb.set_border_width_all(3)
		hero_dot.label_settings.font_size = 16
		hero_dot.add_theme_stylebox_override("normal", sb)


# ================================================================== INICIO

func _fill_home() -> void:
	var p: Control = pages.home
	_free_stage_parent()
	_clear(p)
	var v := UI.vbox(8)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -14
	v.offset_top = 4
	v.offset_bottom = -10
	p.add_child(v)
	# logo
	var logo := UI.ui_image("logo", Vector2(0, 100))
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(logo)
	Save.goal.sync()
	logo.mouse_filter = Control.MOUSE_FILTER_PASS
	logo.add_child(_side_button("u_quest", "MISIONES", Save.goal.ready_n(), false, func(): _open_goals()))
	logo.add_child(_side_button("u_paw", "MASCOTAS", Save.eggs, true, _open_pets))
	var who := UI.button("PERSONAJE %d DE %d  ·  CAMBIAR" % [Save.slot + 1, Save.SLOTS], "dark", 15, Vector2(0, 50))
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.pressed.connect(func():
		Sfx.play("click")
		_popup_heroes(Save.slot))
	var wr := UI.hbox(8)
	v.add_child(wr)
	var ch := UI.button("RETOS", "red", 16, Vector2(112, 50))
	ch.icon = UI.tex("u_danger")
	ch.add_theme_constant_override("icon_max_width", 26)
	ch.pressed.connect(func(): _open_goals("runs"))
	var todo := PageKit.dot(int(not Rules.done("dia")) + int(not Rules.done("semana")), 26.0)
	todo.position = Vector2(-6, -8)
	ch.add_child(todo)
	wr.add_child(ch)
	wr.add_child(who)
	var su := UI.button("TRAJES", "purple", 16, Vector2(112, 50))
	su.icon = UI.tex("u_suit")
	su.add_theme_constant_override("icon_max_width", 26)
	su.pressed.connect(func():
		var sp := SkinsPage.new()
		sp.closed.connect(_close_page)
		_open_full(sp))
	wr.add_child(su)
	# escenario 3D
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.custom_minimum_size = Vector2(0, 260)
	v.add_child(holder)
	_place_stage(holder)
	# el pedestal queda por encima del nombre
	hero_view.offset_bottom = -46
	# casillas de equipo a los lados
	var left := UI.vbox(8)
	left.position = Vector2(0, 14)
	var right := UI.vbox(8)
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -64
	right.offset_top = 14
	var empty_icons := {"arma": "i_sword", "casco": "i_helmet", "armadura": "i_armor", "guantes": "i_gloves", "botas": "i_boots", "anillo": "i_ring"}
	for i in range(6):
		var s: String = Data.SLOTS[i]
		var b := UI.slot_button(Save.equipped_item(s), 64.0, false, empty_icons[s])
		b.pressed.connect(func():
			Sfx.play("click")
			sel_item = Save.equipped[s]
			_goto("gear"))
		(left if i < 3 else right).add_child(b)
	holder.add_child(left)
	holder.add_child(right)
	# nombre
	var id := Save.hero
	var hd: Dictionary = Data.HEROES[id]
	var nm := UI.vbox(0)
	nm.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	nm.offset_top = -64
	nm.offset_bottom = -4
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_txt: String = hd.name.to_upper()
	if id != Data.NOVICE:
		title_txt = Data.title(id, Save.rank_of(id)).to_upper() + "  ·  RANGO %d" % Save.rank_of(id)
	var nl := UI.label(title_txt, 30, hd.color.lightened(0.35), 8)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_child(nl)
	var dl := UI.label(hd.desc, 15, Color("#e8dcff"), 4)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_child(dl)
	holder.add_child(nm)
	v.add_child(_ascend_row())
	# informacion
	var ip := UI.panel("glass")
	var ih := UI.hbox(14)
	ih.alignment = BoxContainer.ALIGNMENT_CENTER
	ip.add_child(ih)
	ih.add_child(UI.icon("s_fury", 34))
	var pw := UI.vbox(-4)
	pw.add_child(UI.label("PODER", 13, Color("#bba8ff"), 3))
	pw.add_child(UI.label(UI.fmt_num(Save.power(id)), 26, Color("#ffd84a")))
	ih.add_child(pw)
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.12)
	sep.custom_minimum_size = Vector2(2, 44)
	ih.add_child(sep)
	ih.add_child(UI.icon("u_skull", 34))
	var bw := UI.vbox(-4)
	bw.add_child(UI.label("MEJOR OLEADA", 13, Color("#bba8ff"), 3))
	bw.add_child(UI.label("%d / %d" % [Save.best_wave, Data.FINAL_WAVE], 26))
	ih.add_child(bw)
	v.add_child(ip)
	# jugar
	var pb := UI.button("¡JUGAR!", "orange", 44, Vector2(0, 98))
	pb.pressed.connect(_press_play)
	v.add_child(pb)
	var g := TextureRect.new()
	g.texture = load("res://assets/sprites/fx_glow.png")
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.modulate = Color(1.0, 0.6, 0.2, 0.5)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.offset_left = -40
	g.offset_right = 40
	g.offset_top = -30
	g.offset_bottom = 30
	g.show_behind_parent = true
	pb.add_child(g)
	play_glow = g


# ================================================================== ASCENSO

func _ascend_row() -> Control:
	var row := UI.hbox(8)
	if Save.hero == Data.NOVICE:
		var go := UI.button("ELEGIR CLASE  ·  ÁRBOL", "purple", 24, Vector2(0, 60))
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		go.pressed.connect(func(): _popup_ascension(Data.CLASS_ORDER[0]))
		row.add_child(go)
		return row
	var maxed := Save.rank_of(Save.hero) >= Data.MAX_RANK
	var up := UI.button("RANGO MÁXIMO" if maxed else "ASCENDER A %s" % Data.title(Save.hero, Save.rank_of(Save.hero) + 1).to_upper(), "green", 19, Vector2(0, 60))
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.pressed.connect(_popup_rank_up)
	row.add_child(up)
	var br := UI.button("ÁRBOL", "purple", 22, Vector2(140, 60))
	br.pressed.connect(func(): _popup_ascension(Save.hero))
	row.add_child(br)
	return row


func _stat_text(k: String, v: float) -> String:
	if k in ["crit", "spd", "cdr"]:
		return "%d%%" % int(round(v * 100.0))
	return str(int(round(v)))


## Arbol de clases a pantalla completa: arriba el arbol, abajo el detalle del nodo tocado.
func _popup_ascension(selected: String, rank := 0) -> void:
	var keep := -1
	if tree_scroll != null and is_instance_valid(tree_scroll) and overlay != null and tree_scroll.is_inside_tree():
		keep = tree_scroll.scroll_vertical
	if selected != Data.NOVICE and rank <= 0:
		rank = Save.trial_rank(selected)
		if rank <= 0:
			rank = Save.rank_of(selected)
	_close_overlay()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var bg := TextureRect.new()
	bg.texture = UI.ui("bg_menu")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(bg)
	if not Save.tips.has("ascend"):
		_lesson.call_deferred("ascend")
	var v := UI.vbox(8)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_right = -12
	v.offset_top = 10 + UI.safe_top(self)
	v.offset_bottom = -10
	overlay.add_child(v)
	var head := UI.hbox(8)
	var back := tap_icon("ui_arrow", 52)
	back.get_child(0).flip_h = true
	back.pressed.connect(func():
		Sfx.play("click")
		_close_overlay())
	head.add_child(back)
	var title := UI.label("ÁRBOL DE CLASES", 30, Color("#e9c46a"), 7)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(title)
	var money := UI.hbox(6)
	money.add_child(UI.icon("coin", 28))
	money.add_child(UI.label(UI.fmt_num(Save.gold), 22, Color("#ffd84a"), 5))
	head.add_child(money)
	v.add_child(head)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	v.add_child(sc)
	tree_scroll = sc
	var tree := ClassTree.new()
	# alto libre: pantalla menos cabecera y panel de detalle
	tree.setup(selected, rank, get_viewport_rect().size.x - 24.0, get_viewport_rect().size.y - 380.0)
	tree.picked.connect(func(id: String, r: int): _popup_ascension.call_deferred(id, r))
	sc.add_child(tree)
	UI.touch_scroll.call_deferred(sc)
	var pn := UI.panel("dark")
	v.add_child(pn)
	var c := UI.vbox(7)
	pn.add_child(c)
	_tree_detail(c, selected, rank)
	var focus := int(ClassTree.FIRST_Y + tree.row * (maxi(rank, 1) - 1))
	_restore_scroll(sc, keep, focus)


## Deja el arbol donde estaba y, si el nodo elegido queda fuera, lo acerca.
func _restore_scroll(sc: ScrollContainer, keep: int, focus: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(sc):
		return
	var pos := maxi(keep, 0)
	var h := int(sc.size.y)
	if focus + 60 > pos + h:
		pos = focus + 60 - h
	elif focus - 50 < pos:
		pos = maxi(0, focus - 50)
	sc.scroll_vertical = pos


func _wrapped(text: String, size: int, color: Color) -> Label:
	var l := UI.label(text, size, color, 4)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(440, 0)
	return l


func _tree_detail(c: VBoxContainer, id: String, rank: int) -> void:
	if id == Data.NOVICE:
		c.add_child(UI.label("Aventurero", 26, Color("#e9c46a"), 6))
		c.add_child(_wrapped("El punto de partida. Toca cualquier nodo del árbol para ver sus poderes, lo que pide y cómo cambian tus estadísticas.", 17, Color("#d8daf0")))
		return
	var hd: Dictionary = Data.HEROES[id]
	var info := Data.rank_info(id, rank)
	var owned: bool = Save.ranks.has(id) and rank <= Save.rank_of(id)
	var current: bool = Save.hero == id and rank == Save.rank_of(id)
	var next := Save.trial_rank(id)
	var head := UI.hbox(10)
	head.add_child(UI.icon(ClassTree.ICONS[id][rank - 1], 58))
	var tv := UI.vbox(-2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label(info.name, 26, hd.color.lightened(0.45), 6))
	tv.add_child(UI.label("%s · Rango %s" % [hd.name, Data.ROMAN[rank]], 15, Color("#a9addb"), 3))
	head.add_child(tv)
	var state_txt := "ACTUAL" if current else ("GANADO" if owned else ("SIGUIENTE" if rank == next else "BLOQUEADO"))
	var state_col := Color("#8dff8d") if current or owned else (Color("#ffe27a") if rank == next else Color("#8b8fb4"))
	head.add_child(UI.label(state_txt, 16, state_col, 4))
	c.add_child(head)
	c.add_child(_wrapped("%s: %s" % [info.power, info.desc], 16, Color.WHITE))
	if rank == 1:
		var ab: Dictionary = Data.ABILITIES[id]
		c.add_child(_wrapped("Botón: %s. %s" % [ab.name, ab.desc], 14, Color("#ffe27a")))
	if not current and not owned:
		c.add_child(_stat_compare(Save.hero_stats(), Save.hero_stats(id, rank)))
	if current:
		var cur_l := UI.label("Este es tu rango actual", 16, Color("#8dff8d"), 4)
		cur_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(cur_l)
	elif owned:
		c.add_child(_wrapped("Ya tienes este poder: se conserva al subir de rango.", 15, Color("#a9addb")))
	elif rank == next:
		_trial_block(c, id)
	else:
		if Save.hero != Data.NOVICE and Save.hero != id:
			c.add_child(_wrapped("Este héroe ya eligió ser %s. Para jugar como %s crea otro personaje desde 0." % [Data.HEROES[Save.hero].name, hd.name], 15, Color("#ffb08a")))
			var nw := UI.button("VER PERSONAJES", "purple", 20, Vector2(0, 54))
			nw.pressed.connect(func():
				Sfx.play("click")
				_popup_heroes(-1))
			c.add_child(nw)
		else:
			c.add_child(_wrapped("Primero tienes que ser %s." % Data.title(id, rank - 1), 15, Color("#ff9a9a")))


## Las seis estadisticas en una fila: el valor que tendrias y cuanto cambia.
func _stat_compare(before: Dictionary, after: Dictionary) -> HBoxContainer:
	var h := UI.hbox(2)
	var short := {"spd": "Vel. atq."}
	for k in Data.STAT_ORDER:
		var diff: float = after[k] - before[k]
		var shown: int = int(round(diff * (100.0 if k in ["crit", "spd", "cdr"] else 1.0)))
		var col := Color.WHITE if shown == 0 else (Color("#8dff8d") if shown > 0 else Color("#ff8a8a"))
		var cv := UI.vbox(-4)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lines := [[short.get(k, Data.STAT_NAMES[k]), 12, Color("#a9addb")], [_stat_text(k, after[k]), 18, Color.WHITE],
			["=" if shown == 0 else "%+d%s" % [shown, "%" if k in ["crit", "spd", "cdr"] else ""], 13, col]]
		for line in lines:
			var l := UI.label(line[0], line[1], line[2], 3)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(l)
		h.add_child(cv)
	return h


## La siguiente prueba: solo pide oro, y se cobra si se gana.
func _trial_block(c: Control, id: String) -> void:
	var cost := Save.trial_cost(id)
	var enough := Save.gold >= cost
	c.add_child(_wrapped("Derrota al guardián para conseguirlo. Llega con buen equipo y con los atributos de tu clase bien subidos.", 15, Color("#c9cdf0")))
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UI.label("Cuesta", 17, Color("#a9addb"), 4))
	row.add_child(UI.icon("coin", 28))
	row.add_child(UI.label(UI.fmt_num(cost), 22, Color("#ffd84a") if enough else Color("#ff8a8a"), 5))
	row.add_child(UI.label("solo si ganas" if enough else "te faltan %s" % UI.fmt_num(cost - Save.gold), 17, Color("#8dff8d") if enough else Color("#ff8a8a"), 4))
	c.add_child(row)
	var rank := Save.trial_rank(id)
	var go := UI.button("DESAFIAR AL GUARDIÁN", "orange", 22, Vector2(0, 62))
	go.disabled = not Save.can_trial(id)
	go.pressed.connect(func():
		if not Save.can_trial(id):
			return
		if rank == 1:
			_popup_confirm_class(id)
		else:
			_start_trial(id))
	c.add_child(go)


func _start_trial(id: String) -> void:
	Save.trial = id
	get_tree().change_scene_to_file("res://scenes/game.tscn")


## La primera eleccion no se puede deshacer: se avisa antes de pelear.
func _popup_confirm_class(id: String) -> void:
	var hd: Dictionary = Data.HEROES[id]
	var v := _open_overlay()
	var pn := UI.panel("dark")
	v.add_child(pn)
	var c := UI.vbox(10)
	pn.add_child(c)
	var ic := UI.icon("h_" + id, 110)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.add_child(ic)
	var t := UI.label("¿SER %s PARA SIEMPRE?" % hd.name.to_upper(), 26, hd.color.lightened(0.45), 7)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	var l := _wrapped("Si vences al guardián, este héroe subirá solo por esta rama y no podrá cambiar. Si después quieres otra clase, creas otro personaje desde 0.", 17, Color("#d8daf0"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(400, 0)
	c.add_child(l)
	var ok := UI.button("SÍ, PELEAR", "orange", 24, Vector2(0, 64))
	ok.pressed.connect(func(): _start_trial(id))
	c.add_child(ok)
	var no := UI.button("LO PIENSO MEJOR", "gray", 20, Vector2(0, 54))
	no.pressed.connect(func(): _popup_ascension(id))
	c.add_child(no)


# ================================================================== PERSONAJES

func _popup_heroes(sel: int) -> void:
	if sel < 0:
		# el primer espacio vacio, si queda alguno
		sel = Save.slot
		for i in range(Save.SLOTS):
			if Save.slot_info(i).is_empty():
				sel = i
				break
	slot_sel = sel
	_close_overlay()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var bg := TextureRect.new()
	bg.texture = UI.ui("bg_menu")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(bg)
	var v := UI.vbox(10)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_right = -12
	v.offset_top = 10 + UI.safe_top(self)
	v.offset_bottom = -12
	overlay.add_child(v)
	var head := UI.hbox(8)
	var back := tap_icon("ui_arrow", 52)
	back.get_child(0).flip_h = true
	back.pressed.connect(func():
		Sfx.play("click")
		_close_overlay())
	head.add_child(back)
	var title := UI.label("PERSONAJES", 30, Color("#e9c46a"), 7)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(title)
	var cnt := UI.label("%d/%d" % [Save.slots_used(), Save.SLOTS], 22, Color("#d8ccff"), 5)
	cnt.custom_minimum_size = Vector2(52, 0)
	head.add_child(cnt)
	v.add_child(head)
	var foot_h := 176.0
	var vs := get_viewport_rect().size
	var ch := clampf((vs.y - UI.safe_top(self) - 90.0 - foot_h - 40.0) / 3.0, 190.0, 290.0)
	var grid := HeroSelect.new()
	grid.setup(sel, vs.x - 24.0, ch)
	v.add_child(grid)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	var pn := UI.panel("dark")
	pn.custom_minimum_size = Vector2(0, foot_h - 20.0)
	v.add_child(pn)
	var c := UI.vbox(8)
	pn.add_child(c)
	_slot_detail(c)
	grid.chosen.connect(func(i: int):
		slot_sel = i
		grid.select(i)
		_slot_detail(c))


func _slot_detail(c: VBoxContainer) -> void:
	_clear(c)
	var i := slot_sel
	var info: Dictionary = Save.slot_info(i)
	if info.is_empty():
		c.add_child(_wrapped("Un Aventurero nuevo: nivel 1, con su propio oro, inventario y dificultad. Tu personaje actual queda guardado.", 16, Color("#d8daf0")))
		var nb := UI.button("CREAR PERSONAJE", "green", 24, Vector2(0, 62))
		nb.pressed.connect(func(): _use_slot(i))
		c.add_child(nb)
		return
	var hd: Dictionary = Data.HEROES[info.hero]
	var line := "%s  ·  Oro %s  ·  Mejor oleada %d" % [hd.name, UI.fmt_num(info.gold), info.best_wave]
	var l := UI.label(line, 17, hd.color.lightened(0.45), 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)
	if i == Save.slot:
		var cl := UI.button("SEGUIR CON ESTE", "orange", 22, Vector2(0, 62))
		cl.pressed.connect(func():
			Sfx.play("click")
			_close_overlay())
		c.add_child(cl)
		return
	var row := UI.hbox(8)
	var del := UI.button("BORRAR", "red", 18, Vector2(130, 62))
	del.pressed.connect(func(): _popup_delete_slot(i))
	row.add_child(del)
	var go := UI.button("JUGAR CON ESTE", "green", 22, Vector2(0, 62))
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func(): _use_slot(i))
	row.add_child(go)
	c.add_child(row)


func _use_slot(i: int) -> void:
	Save.use_slot(i)
	Sfx.play("levelup", -4.0)
	sel_item = -1
	bag_filter = -1
	_close_overlay()
	_goto("home")


func _popup_delete_slot(i: int) -> void:
	var info: Dictionary = Save.slot_info(i)
	var v := _open_overlay()
	var pn := UI.panel("dark")
	v.add_child(pn)
	var c := UI.vbox(10)
	pn.add_child(c)
	var t := UI.label("¿BORRAR ESTE PERSONAJE?", 26, Color("#ff9a9a"), 7)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	var who: String = "Aventurero" if info.hero == Data.NOVICE else Data.title(info.hero, info.rank)
	var l := _wrapped("Se pierde %s nivel %d con todo su equipo y %s de oro. No se puede recuperar." % [who, info.lvl, UI.fmt_num(info.gold)], 17, Color("#d8daf0"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(400, 0)
	c.add_child(l)
	var no := UI.button("NO, CONSERVARLO", "green", 22, Vector2(0, 62))
	no.pressed.connect(func(): _popup_heroes(i))
	c.add_child(no)
	var ok := UI.button("BORRAR PARA SIEMPRE", "red", 18, Vector2(0, 54))
	ok.pressed.connect(func():
		Save.delete_slot(i)
		_popup_heroes(i))
	c.add_child(ok)


func _popup_rank_up() -> void:
	if Save.hero != Data.NOVICE:
		_popup_ascension(Save.hero)


func _celebrate() -> void:
	Sfx.play("epic")
	_goto(cur, true)
	if cur == "home" and not stage_hero.is_empty() and stage_hero.anim.has_animation("Cheering"):
		stage_hero.anim.play("Cheering")


## JUGAR abre el mapa; la primera vez pasa antes por el tutorial.
func _press_play() -> void:
	if not Save.tips.has("intro"):
		_open_guide(_open_map)
	else:
		_open_map()


func _open_full(c: Control) -> void:
	_close_overlay()
	overlay = c
	add_child(c)
	c.modulate.a = 0.0
	create_tween().tween_property(c, "modulate:a", 1.0, 0.18)


func _open_map() -> void:
	var m := WorldMap.new()
	m.closed.connect(_close_overlay)
	m.play.connect(func(): get_tree().change_scene_to_file("res://scenes/game.tscn"))
	_open_full(m)


## Boton redondeado a un lado del logo, con globo rojo si hay algo que cobrar.
func _side_button(icon: String, text: String, n: int, right: bool, fn: Callable) -> Button:
	var b := UI.button("", "dark", 14, Vector2(100, 100))
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT if right else Control.PRESET_TOP_LEFT)
	b.offset_left = -100 if right else 0
	b.offset_right = 0 if right else 100
	b.offset_top = 0
	b.offset_bottom = 100
	var ic := UI.icon(icon, 60)
	ic.position = Vector2(20, 6)
	b.add_child(ic)
	var l := UI.label(text, 13, Color.WHITE, 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, 66)
	l.size = Vector2(100, 20)
	b.add_child(l)
	var d := PageKit.dot(n, 30.0)
	d.position = Vector2(-6 if right else 76, -6)
	b.add_child(d)
	b.pressed.connect(fn)
	return b


func _close_page() -> void:
	var refresh := overlay is PageKit
	_close_overlay()
	if refresh:
		_goto(cur, true)


func _open_goals(tab := "") -> void:
	var p := GoalsPage.new()
	p.tab = tab if tab != "" else ("daily" if Save.goal.daily_ready() > 0 or not Save.goal.login_ready() else "login")
	p.closed.connect(_close_page)
	_open_full(p)


func _open_pets() -> void:
	var p := PetsPage.new()
	p.closed.connect(_close_page)
	_open_full(p)


## Conjuntos: que da cada uno y cuantas piezas llevas puestas.
func _popup_sets() -> void:
	var v := _open_overlay()
	var pn := UI.panel("dark")
	v.add_child(pn)
	var c := UI.vbox(8)
	pn.add_child(c)
	var t := UI.label("CONJUNTOS", 32, Color("#e9c46a"), 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	var h := UI.label("Lleva piezas raras o mejores del mismo conjunto para activar sus bonos.", 15, Color("#d8ccff"), 4)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.autowrap_mode = TextServer.AUTOWRAP_WORD
	h.custom_minimum_size = Vector2(460, 0)
	c.add_child(h)
	var n := Save.set_counts()
	for id in Data.SETS:
		var s: Dictionary = Data.SETS[id]
		var have: int = n.get(id, 0)
		var box := PanelContainer.new()
		var sb := UI.box(Color(s.color.darkened(0.72), 0.9) if have >= 2 else Color(0.07, 0.05, 0.16, 0.75), s.color if have >= 2 else Color(1, 1, 1, 0.1), 14, 3 if have >= 2 else 2, 0)
		sb.set_content_margin_all(8)
		box.add_theme_stylebox_override("panel", sb)
		c.add_child(box)
		var r := UI.hbox(10)
		box.add_child(r)
		var ic := UI.icon(s.icon, 74)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(ic)
		var tv := UI.vbox(1)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(tv)
		var hh := UI.hbox(6)
		var nm := UI.label(s.name, 20, s.color.lightened(0.3), 5)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hh.add_child(nm)
		hh.add_child(UI.label("%d / 6" % have, 17, Color("#8dff8d") if have >= 2 else Color("#a79fd0"), 4))
		tv.add_child(hh)
		for i in range(3):
			var on: bool = have >= (i + 1) * 2
			var l := UI.label("%d piezas:  %s" % [(i + 1) * 2, s.t[i]], 14, Color.WHITE if on else Color("#918bb8"), 4)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(330, 0)
			tv.add_child(l)
	var cl := UI.button("CERRAR", "gray", 22, Vector2(0, 60))
	cl.pressed.connect(_close_overlay)
	c.add_child(cl)


func _open_guide(after := Callable()) -> void:
	var g := Guide.new()
	g.closed.connect(func():
		Save.tips["intro"] = true
		Save.save_game()
		_close_overlay()
		if after.is_valid():
			after.call())
	_open_full(g)


func _toast(text: String) -> void:
	var l := UI.label(text, 18, Color.WHITE, 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.offset_left = 30
	l.offset_right = -30
	l.offset_top = 300
	add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


## Hay un solo escenario 3D: se mueve entre Inicio y Equipo.
func _free_stage_parent() -> void:
	if hero_view != null and hero_view.get_parent() != null:
		hero_view.get_parent().remove_child(hero_view)


func _place_stage(holder: Control, swap = null) -> void:
	if hero_view == null:
		hero_view = SubViewportContainer.new()
		hero_view.stretch = true
		hero_view.gui_input.connect(_on_stage_input)
		_build_stage()
	_free_stage_parent()
	holder.add_child(hero_view)
	hero_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_show_stage_hero(swap)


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
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 38, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	stage.add_child(sun)
	var back := OmniLight3D.new()
	back.position = Vector3(-2.2, 3, -2.5)
	back.light_color = Color("#ff9a60")
	back.light_energy = 2.4
	back.omni_range = 9.0
	stage.add_child(back)
	var rim2 := OmniLight3D.new()
	rim2.position = Vector3(2.5, 2.5, -2.0)
	rim2.light_color = Color("#8a7aff")
	rim2.light_energy = 2.0
	rim2.omni_range = 9.0
	stage.add_child(rim2)
	# pedestal
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.9
	cm.bottom_radius = 2.05
	cm.height = 0.3
	cm.radial_segments = 40
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("#3a2a6a")
	bm.metallic = 0.5
	bm.roughness = 0.35
	cm.material = bm
	base.mesh = cm
	base.position = Vector3(0, -0.15, 0)
	stage.add_child(base)
	var ringm := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.86
	tm.outer_radius = 1.96
	tm.rings = 48
	tm.ring_segments = 8
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("#e9c46a")
	rmat.emission_enabled = true
	rmat.emission = Color("#ff9a20")
	rmat.emission_energy_multiplier = 1.6
	tm.material = rmat
	ringm.mesh = tm
	ringm.position = Vector3(0, 0.0, 0)
	stage.add_child(ringm)
	stage_root = Node3D.new()
	stage.add_child(stage_root)
	var cam := Camera3D.new()
	cam.fov = 34
	cam.transform = Transform3D(Basis(), Vector3(0, 2.0, 7.3)).looking_at(Vector3(0, 0.6, 0))
	stage.add_child(cam)
	stage_cam = cam


func _show_stage_hero(swap = null) -> void:
	var look := Save.hero_look(swap)
	var w = swap if swap != null and Data.ITEMS[swap.type].slot == "arma" and Data.can_use(swap.type, Save.hero) else Save.weapon_item()
	var key := str([look, w, Save.body_tier(), Save.body_rarity(), Save.full_stars()])
	if key == stage_key and not stage_hero.is_empty():
		return
	var first := stage_key == ""
	stage_key = key
	if not stage_hero.is_empty():
		stage_hero.root.queue_free()
	stage_hero = Models.character(look, true)
	stage_root.add_child(stage_hero.root)
	stage_hero.anim.play(Data.idle_pose(Save.hero, w))
	stage_hero.anim.seek(randf() * 1.0, true)
	Models.apply_gear_fx(stage_hero, w, Save.body_tier(), Save.body_rarity(), Save.full_stars())
	if not first:
		# al cambiarse de ropa el heroe se asienta con un pequeño rebote
		stage_hero.root.scale = Vector3(1.08, 0.92, 1.08)
		var tw: Tween = stage_hero.root.create_tween()
		tw.tween_property(stage_hero.root, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_stage_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		dragging = e.pressed
	elif e is InputEventScreenDrag and dragging:
		drag_rot += e.relative.x * 0.012


# ================================================================== EQUIPO

func _fill_gear() -> void:
	var p: Control = pages.gear
	var keep_scroll := 0
	if bag_scroll_box != null and is_instance_valid(bag_scroll_box) and bag_scroll_box.is_inside_tree():
		keep_scroll = bag_scroll_box.scroll_vertical
	_free_stage_parent()
	_clear(p)
	var v := UI.vbox(8)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -14
	v.offset_top = 6
	v.offset_bottom = -8
	p.add_child(v)
	if sell_mode:
		var title := UI.label("VENDER", 32, Color("#e9c46a"), 7)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(title)
		v.add_child(_sell_panel())
	else:
		_fill_equipped(v)
		if sel_item >= 0 and sel_item < Save.items.size():
			# con una pieza elegida, el detalle ocupa el lugar de la mochila
			var dp := UI.panel("dark")
			v.add_child(dp)
			var dc := UI.vbox(8)
			dp.add_child(dc)
			_fill_detail(dc)
			var foot := UI.hbox(8)
			v.add_child(foot)
			var bk := UI.button("VOLVER", "gray", 20, Vector2(130, 62))
			bk.pressed.connect(func():
				Sfx.play("click")
				sel_item = -1
				confirm_sell = -1
				_fill_gear())
			foot.add_child(bk)
			foot.add_child(_fuse_button(sel_item))
			return
	# mochila
	var bag_head := UI.hbox(8)
	var total := 0
	for i in range(Save.items.size()):
		if not Save.is_equipped(i):
			total += 1
	var bl := UI.label("MOCHILA  %d" % total, 20, Color("#e8dcff"), 5)
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bag_head.add_child(bl)
	if not sell_mode:
		var sm := UI.button("VENDER", "red", 16, Vector2(112, 48))
		sm.disabled = total == 0
		sm.pressed.connect(func():
			sell_mode = true
			sell_sel.clear()
			confirm_sell = -1
			_fill_gear())
		var plan := Save.fuse_all_plan()
		var fa := UI.button("FUSIONAR TODO", "green", 16, Vector2(170, 48))
		fa.disabled = plan.made.is_empty()
		fa.pressed.connect(_popup_fuse_all)
		bag_head.add_child(fa)
		bag_head.add_child(sm)
	v.add_child(bag_head)
	var chips := UI.hbox(5)
	var names := ["Todos", "Común", "Raro", "Épico", "Legend."]
	for f in range(-1, 4):
		var on := bag_filter == f
		var chip := UI.button(names[f + 1], "gold" if on else "dark", 14, Vector2(0, 46))
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if f >= 0 and not on:
			for st in ["font_color", "font_hover_color", "font_pressed_color"]:
				chip.add_theme_color_override(st, UI.RARITY_COL[f].lightened(0.25))
		var ff: int = f
		chip.pressed.connect(func():
			bag_filter = ff
			sel_item = -1 if not sell_mode else sel_item
			_fill_gear())
		chips.add_child(chip)
	v.add_child(chips)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	bag_scroll_box = sc
	UI.touch_scroll.call_deferred(sc)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(grid)
	var order := _bag_order()
	for i in order:
		var b2 := UI.slot_button(Save.items[i], 92.0, i == sel_item and not sell_mode)
		# las armas de otras ramas se ven apagadas
		if not Data.can_use(Save.items[i].type, Save.hero):
			b2.modulate = Color(0.55, 0.5, 0.65)
		if sell_mode and sell_sel.has(i):
			b2.add_child(_check_mark())
		elif not sell_mode and Save.can_fuse(i):
			var dot := UI.fuse_dot(26.0)
			dot.position = Vector2(66, 0)
			b2.add_child(dot)
		var ii: int = i
		b2.pressed.connect(func():
			Sfx.play("click")
			if sell_mode:
				if sell_sel.has(ii):
					sell_sel.erase(ii)
				else:
					sell_sel[ii] = true
			else:
				sel_item = ii
				confirm_sell = -1
			_fill_gear())
		grid.add_child(b2)
	if order.is_empty():
		var hint := UI.label("Consigue equipo en la tienda o venciendo jefes" if total == 0 else "No tienes piezas de esa rareza", 16, Color(1, 1, 1, 0.6), 4)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		hint.custom_minimum_size = Vector2(440, 0)
		grid.add_child(hint)
	if keep_scroll > 0:
		sc.set_deferred("scroll_vertical", keep_scroll)


## Boton de fusion del detalle: dice cuantas iguales tienes, en que se convierte y cuanto cuesta.
func _fuse_button(i: int) -> Button:
	var it: Dictionary = Save.items[i]
	var have := Save.twins(i).size()
	var txt := ""
	if it.r < 3:
		txt = "FUSIONAR %d/%d  >  %s  %s" % [mini(have + 1, Data.FUSE_N), Data.FUSE_N, Data.RARITY[it.r + 1].name.to_upper(), UI.fmt_num(Data.FUSE_COST[it.r])]
	elif Data.stars(it) >= Data.MAX_STARS:
		txt = "ESTRELLAS AL MÁXIMO"
	else:
		txt = "+1 ESTRELLA  %d/1  %s" % [mini(have, 1), UI.fmt_num(Data.STAR_COST)]
	var b := UI.button(txt, "purple" if it.r < 3 else "gold", 17, Vector2(0, 62))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if it.r < 3 or Data.stars(it) < Data.MAX_STARS:
		b.icon = UI.tex("coin")
	b.disabled = not Save.can_fuse(i)
	b.pressed.connect(func():
		var before := it.duplicate()
		var worn := Save.is_equipped(i)
		var slot_name: String = Data.ITEMS[it.type].slot
		var res := Save.fuse(i)
		if res.is_empty():
			return
		# al gastar repetidas los indices cambian: se vuelve a buscar la misma pieza
		sel_item = -1
		for k in range(Save.items.size()):
			if is_same(Save.items[k], res):
				sel_item = k
		if worn:
			sel_item = Save.equipped[slot_name]
		_refresh_top()
		_fill_gear()
		_popup_fused([res], before))
	return b


func _popup_fuse_all() -> void:
	Sfx.play("click")
	var plan := Save.fuse_all_plan()
	if plan.made.is_empty():
		return
	var v := _open_overlay()
	var pn := UI.panel("dark")
	v.add_child(pn)
	var c := UI.vbox(10)
	pn.add_child(c)
	var t := UI.label("FUSIONAR TODO", 30, Color("#e9c46a"), 7)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	var l := UI.label("%d piezas repetidas se convierten en:" % plan.used, 18, Color("#d8daf0"), 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)
	c.add_child(_fused_grid(plan.items, 84.0))
	var note := UI.label("Lo que llevas puesto no se toca.", 15, Color("#a9addb"), 3)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(note)
	if plan.leveled > 0:
		var w := _wrapped("Ojo: usa %d pieza%s que ya habías mejorado. La nueva conserva el nivel más alto." % [plan.leveled, "" if plan.leveled == 1 else "s"], 16, Color("#ffb08a"))
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w.custom_minimum_size = Vector2(400, 0)
		c.add_child(w)
	var ok := UI.button("FUSIONAR  %s" % UI.fmt_num(plan.cost), "green", 24, Vector2(0, 66))
	ok.icon = UI.tex("coin")
	ok.pressed.connect(func():
		var made := Save.fuse_all()
		sel_item = -1
		_refresh_top()
		_fill_gear()
		_popup_fused(made))
	c.add_child(ok)
	var no := UI.button("CANCELAR", "gray", 20, Vector2(0, 54))
	no.pressed.connect(_close_overlay)
	c.add_child(no)


## Las piezas que salen, de mejor a peor; las iguales se juntan en una casilla con su cantidad.
func _fused_grid(list: Array, size: float) -> Control:
	var kinds := {}
	for it in list:
		var k := "%s_%d_%d_%d" % [it.type, it.r, it.lvl, Data.stars(it)]
		if not kinds.has(k):
			kinds[k] = [it, 0]
		kinds[k][1] += 1
	var arr: Array = kinds.values()
	arr.sort_custom(func(a, b): return a[0].r > b[0].r if a[0].r != b[0].r else a[0].lvl > b[0].lvl)
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for i in range(mini(arr.size(), 15)):
		var card := UI.item_slot(arr[i][0], size)
		if arr[i][1] > 1:
			var n := UI.label("x%d" % arr[i][1], int(size * 0.24), Color("#8dff8d"), 6)
			n.position = Vector2(size * 0.62, -2)
			card.add_child(n)
		grid.add_child(card)
		UI.pop.call_deferred(card, 0.05 + i * 0.05)
	return grid


## Celebracion. Con una sola pieza muestra el antes y el despues de sus estadisticas.
func _popup_fused(made: Array, before := {}) -> void:
	if made.is_empty():
		return
	var best := 0
	for it in made:
		best = maxi(best, it.r)
	var v := _open_overlay(Color(0.03, 0.01, 0.08, 0.92))
	var star: bool = not before.is_empty() and before.r == 3
	var t := UI.label("¡NUEVA ESTRELLA!" if star else "¡FUSIÓN LOGRADA!", 38, Color("#e9c46a"), 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(_fused_grid(made, 150.0 if made.size() == 1 else 92.0))
	if made.size() == 1:
		var it: Dictionary = made[0]
		var n := UI.label("%s  ·  %s" % [Data.item_name(it), Data.RARITY[it.r].name], 26, UI.RARITY_COL[it.r].lightened(0.25), 6)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		if not before.is_empty():
			var a := _race_stats(before)
			var b := _race_stats(it)
			for k in b.keys():
				var sl := UI.label("%s   >   %s" % [Data.fmt_stat(k, a[k]), Data.fmt_stat(k, b[k])], 21, Color("#8dff8d"), 5)
				sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(sl)
	Sfx.play("legend" if best == 3 else "epic")
	var ok := UI.button("¡GENIAL!", "green", 30, Vector2(0, 74))
	ok.pressed.connect(_close_overlay)
	v.add_child(ok)


## Piezas de la mochila (sin las puestas), filtradas y ordenadas de mejor a peor.
func _bag_order() -> Array:
	var order: Array = []
	for i in range(Save.items.size()):
		if not Save.is_equipped(i) and (bag_filter < 0 or Save.items[i].r == bag_filter):
			order.append(i)
	order.sort_custom(func(a, b):
		var ia: Dictionary = Save.items[a]
		var ib: Dictionary = Save.items[b]
		if ia.r != ib.r:
			return ia.r > ib.r
		return ia.lvl > ib.lvl)
	return order


func _check_mark() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.02, 0.08, 0.45)
	veil.position = Vector2(5, 5)
	veil.size = Vector2(82, 82)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(veil)
	var ck := UI.ui_image("ui_check", Vector2.ZERO)
	ck.position = Vector2(22, 22)
	ck.size = Vector2(48, 48)
	root.add_child(ck)
	return root


func _sell_total() -> int:
	var gold := 0
	for i in sell_sel.keys():
		gold += Data.sell_value(Save.items[i])
	return gold


## Resumen y botones del modo vender.
func _sell_panel() -> Control:
	var pn := UI.panel("dark")
	var c := UI.vbox(8)
	pn.add_child(c)
	var n := sell_sel.size()
	var t := UI.label("%d marcadas  ·  +%s oro" % [n, UI.fmt_num(_sell_total())], 24, Color("#ffd84a"), 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	var tip := UI.label("Toca piezas para marcarlas, o filtra una rareza y marca todo. Lo equipado nunca se vende.", 14, Color("#a9addb"), 3)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(440, 0)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(tip)
	var r1 := UI.hbox(8)
	var all := UI.button("MARCAR TODO" if bag_filter < 0 else "MARCAR: %s" % UI.RARITY_NAME[bag_filter].to_upper(), "blue", 17, Vector2(0, 54))
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.pressed.connect(func():
		for i in _bag_order():
			sell_sel[i] = true
		_fill_gear())
	r1.add_child(all)
	var none := UI.button("DESMARCAR", "gray", 17, Vector2(150, 54))
	none.disabled = n == 0
	none.pressed.connect(func():
		sell_sel.clear()
		_fill_gear())
	r1.add_child(none)
	c.add_child(r1)
	var r2 := UI.hbox(8)
	var cancel := UI.button("CANCELAR", "gray", 18, Vector2(150, 60))
	cancel.pressed.connect(func():
		sell_mode = false
		sell_sel.clear()
		_fill_gear())
	r2.add_child(cancel)
	var sell := UI.button("VENDER (%d)" % n, "red", 22, Vector2(0, 60))
	sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell.disabled = n == 0
	sell.pressed.connect(_popup_confirm_sell)
	r2.add_child(sell)
	c.add_child(r2)
	return pn


func _popup_confirm_sell() -> void:
	if sell_sel.is_empty():
		return
	var v := _open_overlay()
	var pn := UI.panel("dark")
	v.add_child(pn)
	var c := UI.vbox(8)
	pn.add_child(c)
	var t := UI.label("¿VENDER %d PIEZAS?" % sell_sel.size(), 28, Color("#e9c46a"), 7)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	var by_r := [0, 0, 0, 0]
	for i in sell_sel.keys():
		by_r[Save.items[i].r] += 1
	for r in range(4):
		if by_r[r] > 0:
			var l := UI.label("%s  x%d" % [UI.RARITY_NAME[r], by_r[r]], 20, UI.RARITY_COL[r].lightened(0.2), 5)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			c.add_child(l)
	if by_r[2] + by_r[3] > 0:
		var w := UI.label("Ojo: incluye piezas épicas o legendarias", 16, Color("#ff8a8a"), 4)
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(w)
	var ok := UI.button("VENDER  +%s" % UI.fmt_num(_sell_total()), "green", 24, Vector2(0, 64))
	ok.icon = UI.tex("coin")
	ok.pressed.connect(func():
		Save.sell_items(sell_sel.keys())
		Sfx.play("coin")
		sell_sel.clear()
		sell_mode = false
		sel_item = -1
		_close_overlay()
		_refresh_top()
		_fill_gear())
	c.add_child(ok)
	var no := UI.button("CANCELAR", "gray", 20, Vector2(0, 54))
	no.pressed.connect(_close_overlay)
	c.add_child(no)


func _fill_equipped(v: VBoxContainer) -> void:
	var trying = null
	if sel_item >= 0 and sel_item < Save.items.size() and not Save.is_equipped(sel_item):
		trying = Save.items[sel_item]
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, clampf(page_area.size.y * 0.42, 300.0, 430.0))
	v.add_child(holder)
	_place_stage(holder, trying)
	var empty_icons := {"arma": Data.ITEMS[Data.weapons_for(Save.hero)[0]].icon, "casco": "i_helmet", "armadura": "i_armor", "guantes": "i_gloves", "botas": "i_boots", "anillo": "i_ring"}
	var left := UI.vbox(4)
	var right := UI.vbox(4)
	left.position = Vector2(0, 0)
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -80
	for i in range(6):
		var s: String = Data.SLOTS[i]
		var col := UI.vbox(-3)
		var idx: int = Save.equipped[s]
		var b := UI.slot_button(Save.equipped_item(s), 80.0, idx >= 0 and idx == sel_item, empty_icons[s])
		b.pressed.connect(func():
			Sfx.play("click")
			var i2: int = Save.equipped[s]
			if i2 >= 0:
				sel_item = i2
				confirm_sell = -1
				_fill_gear())
		col.add_child(b)
		var sl := UI.label(Data.SLOT_NAMES[s], 12, Color("#bba8ff"), 3)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(sl)
		(left if i < 3 else right).add_child(col)
	holder.add_child(left)
	holder.add_child(right)
	var cap := "PROBÁNDOTE: %s" % Data.item_name(trying).to_upper() if trying != null and Data.can_use(trying.type, Save.hero) else "PODER  %s" % UI.fmt_num(Save.power())
	var cl := UI.label(cap, 18, Color("#8dff8d") if trying != null else Color("#ffd84a"), 6)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	cl.offset_top = -26
	cl.offset_bottom = 0
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(cl)
	# conjuntos activos (tocar para ver todos)
	var sets := Save.set_counts(trying)
	var sr := UI.hbox(4)
	var any := false
	for id in sets:
		if sets[id] >= 2:
			any = true
			sr.add_child(UI.icon(Data.SETS[id].icon, 34))
			sr.add_child(UI.label("%d" % sets[id], 17, Data.SETS[id].color.lightened(0.3), 5))
	if not any:
		sr.add_child(UI.label("CONJUNTOS", 14, Color("#d8ccff"), 4))
	var sb2 := UI.button("", "dark", 14, Vector2(0, 0))
	sb2.pressed.connect(_popup_sets)
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	sr.set_anchors_preset(Control.PRESET_FULL_RECT)
	sr.offset_bottom = -6
	sr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb2.add_child(sr)
	sb2.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sb2.offset_left = -66
	sb2.offset_right = 66
	sb2.offset_top = 0
	sb2.offset_bottom = 48
	holder.add_child(sb2)


func _fill_detail(dc: VBoxContainer) -> void:
	if sel_item < 0 or sel_item >= Save.items.size():
		return
	var it: Dictionary = Save.items[sel_item]
	var base: Dictionary = Data.ITEMS[it.type]
	var rcol: Color = Data.RARITY[it.r].color
	var head := UI.hbox(14)
	dc.add_child(head)
	head.add_child(UI.item_slot(it, 100.0, false))
	var info := UI.vbox(0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(info)
	info.add_child(UI.label(Data.item_name(it), 32, rcol.lightened(0.25), 7))
	info.add_child(UI.label("%s · %s" % [Data.RARITY[it.r].name, Data.SLOT_NAMES[base.slot]], 17, rcol.lightened(0.4), 4))
	var maxl := Data.max_level(it)
	info.add_child(UI.label("Nivel %d / %d" % [it.lvl, maxl], 20, Color.WHITE, 5))
	if it.r == 3:
		info.add_child(UI.star_row(Data.stars(it), Data.MAX_STARS, 20.0))
	if it.r == 3 and Legend.INFO.has(it.type):
		var el: Array = Legend.INFO[it.type]
		var ll := UI.label("%s: %s" % [el[1], Legend.DESC[el[0]].to_lower()], 15, Color("#ffc86a"), 4)
		ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(ll)
	if it.has("set"):
		# conjunto: ficha pequeña a la derecha, para no alargar el detalle
		var st: Dictionary = Data.SETS[it.set]
		var n: int = Save.set_counts(it).get(it.set, 0) if Data.can_use(it.type, Save.hero) else 0
		var chip := UI.tap_area()
		chip.custom_minimum_size = Vector2(104, 100)
		var sbg := Panel.new()
		sbg.add_theme_stylebox_override("panel", UI.box(st.color.darkened(0.7), st.color.darkened(0.1), 14, 3, 0))
		sbg.set_anchors_preset(Control.PRESET_FULL_RECT)
		sbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(sbg)
		var cv := UI.vbox(-2)
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(cv)
		var ci := UI.icon(st.icon, 48)
		ci.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(ci)
		for q in [[st.name, 15, st.color.lightened(0.35)], ["%d de 6" % n, 13, Color.WHITE]]:
			var ql := UI.label(q[0], q[1], q[2], 4)
			ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(ql)
		chip.pressed.connect(func():
			Sfx.play("click")
			_popup_sets())
		head.add_child(chip)
	# estadisticas
	var usable := Data.can_use(it.type, Save.hero)
	var stats := _race_stats(it)
	var nxt := it.duplicate()
	nxt.lvl += 1
	var nstats := _race_stats(nxt)
	for k in stats.keys():
		var r := UI.hbox(8)
		var bonus: bool = usable and Data.affinity(Save.hero, k) > 1.0
		var lb := UI.label(Data.fmt_stat(k, stats[k]) + ("  ★" if bonus else ""), 22, Color("#ffe27a") if bonus else (Color("#8dff8d") if k != "def" else Color("#8dc8ff")), 5)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(lb)
		if it.lvl < maxl:
			r.add_child(UI.label("> " + Data.fmt_stat(k, nstats[k]).substr(1), 17, Color("#ffe27a"), 4))
		dc.add_child(r)
	var note := ""
	if not usable:
		var who: Array = []
		for c in Data.ITEMS[it.type]["for"]:
			who.append(Data.HEROES[c].name)
		note = "Solo lo puede usar: %s" % ", ".join(who)
	elif Data.AFFINITY.has(Save.hero):
		note = "★ afinidad de %s (+25%%)" % Data.HEROES[Save.hero].name
	if note != "":
		dc.add_child(UI.label(note, 15, Color("#ff9a9a") if not usable else Color("#ffe27a"), 4))
	# efectos por nivel
	var tier := Data.gear_tier(it)
	var names := Data.gear_fx_names(base.slot)
	var er := HBoxContainer.new()
	er.add_theme_constant_override("separation", 4)
	for i in range(4):
		var on: bool = tier > i
		var cell := UI.vbox(0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nl := UI.label(names[i], 12, Color("#ffe27a") if on else Color(1, 1, 1, 0.45), 3)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(nl)
		var req := UI.label("Nv %d" % Data.GEAR_TIERS[i], 12, Color("#8dff8d") if on else Color("#ff9a9a"), 3)
		req.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(req)
		er.add_child(cell)
	dc.add_child(er)
	# botones
	var br := UI.hbox(8)
	dc.add_child(br)
	var cost := Data.upgrade_cost(it)
	var up := UI.button("MEJORAR  %s" % UI.fmt_num(cost), "green", 21, Vector2(0, 62))
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.icon = UI.tex("coin")
	up.disabled = Save.gold < cost or it.lvl >= maxl
	if it.lvl >= maxl:
		up.text = "NIVEL MÁX"
		up.icon = null
	var idx := sel_item
	up.pressed.connect(func():
		if Save.upgrade(idx):
			Sfx.play("upgrade")
			var nt := Data.gear_tier(Save.items[idx])
			if nt > tier:
				Sfx.play("epic")
				_toast("¡Efecto desbloqueado: %s!" % names[nt - 1])
			_refresh_top()
			_fill_gear())
	br.add_child(up)
	var slot_name: String = base.slot
	if Save.is_equipped(idx):
		if slot_name != "arma":
			var un := UI.button("QUITAR", "gray", 20, Vector2(110, 62))
			un.pressed.connect(func():
				Save.unequip(slot_name)
				_fill_gear())
			br.add_child(un)
	else:
		var eq := UI.button("EQUIPAR", "blue", 21, Vector2(130, 62))
		eq.disabled = not usable
		eq.pressed.connect(func():
			Save.equip(idx)
			Sfx.play("upgrade")
			_fill_gear())
		br.add_child(eq)
		var sell_txt := "VENDER +%s" % UI.fmt_num(Data.sell_value(it)) if confirm_sell != idx else "¿SEGURO? +%s" % UI.fmt_num(Data.sell_value(it))
		var sell := UI.button(sell_txt, "red", 17, Vector2(140, 62))
		sell.pressed.connect(func():
			if confirm_sell != idx:
				confirm_sell = idx
				_fill_gear()
				return
			Save.gold += Data.sell_value(Save.items[idx])
			Save.remove_item(idx)
			Sfx.play("coin")
			sel_item = -1
			confirm_sell = -1
			_refresh_top()
			_fill_gear())
		br.add_child(sell)


# ================================================================== HEROE

func _fill_hero() -> void:
	var p: Control = pages.hero
	_clear(p)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	UI.touch_scroll.call_deferred(sc)
	var v := UI.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mg := UI.margin(v, 14, 6, 14, 12)
	mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(mg)
	var ap := AttrsPanel.new()
	ap.changed.connect(_refresh_top)
	v.add_child(ap)
	v.add_child(_ascend_row())
	var sw := UI.button("CAMBIAR DE PERSONAJE  (%d/%d)" % [Save.slots_used(), Save.SLOTS], "blue", 19, Vector2(0, 56))
	sw.pressed.connect(func():
		Sfx.play("click")
		_popup_heroes(Save.slot))
	v.add_child(sw)
	# la primera vez se explica con dibujos
	if not Save.tips.has("attrs"):
		_lesson.call_deferred("attrs")


## Leccion suelta del tutorial, solo la primera vez que se entra a una pantalla.
func _lesson(id: String) -> void:
	if Save.tips.has(id) or has_node("Lesson"):
		return
	Save.tips[id] = true
	Save.save_game()
	var g := Guide.new()
	g.only = id
	g.name = "Lesson"
	g.closed.connect(g.queue_free)
	add_child(g)


# ================================================================== TIENDA

func _fill_shop() -> void:
	var p: Control = pages.shop
	_clear(p)
	var v := UI.vbox(10)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -14
	v.offset_top = 6
	v.offset_bottom = -8
	p.add_child(v)
	for ch in Data.CHESTS:
		v.add_child(_chest_card(ch))
	var eg := UI.button("HUEVOS DE MASCOTA  ·  %s" % UI.fmt_num(Data.EGG_COST), "purple", 20, Vector2(0, 62))
	eg.icon = UI.tex("u_egg")
	eg.add_theme_constant_override("icon_max_width", 42)
	eg.pressed.connect(_open_pets)
	v.add_child(eg)


func _chest_card(ch: Dictionary) -> Control:
	var pn := UI.panel("dark")
	pn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var h := UI.hbox(12)
	pn.add_child(h)
	var ic := UI.icon(ch.model, 128)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := UI.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(UI.label(ch.name, 26, ch.color.lightened(0.3), 6))
	v.add_child(UI.label(ch.desc, 14, Color("#d8ccff"), 3))
	# probabilidades
	var ob := HBoxContainer.new()
	ob.add_theme_constant_override("separation", 3)
	for i in range(4):
		var pr: float = ch.odds[i]
		if pr <= 0.0:
			continue
		var seg := PanelContainer.new()
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.size_flags_stretch_ratio = maxf(pr, 0.08)
		var sb := StyleBoxFlat.new()
		sb.bg_color = UI.RARITY_COL[i].darkened(0.1)
		sb.set_corner_radius_all(8)
		sb.border_color = UI.OUTLINE
		sb.set_border_width_all(2)
		sb.set_content_margin_all(2)
		seg.add_theme_stylebox_override("panel", sb)
		var l := UI.label("%d%%" % int(round(pr * 100.0)), 13, Color.WHITE, 4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seg.add_child(l)
		ob.add_child(seg)
	v.add_child(ob)
	var po := Data.pack_odds(ch.odds)
	v.add_child(UI.label("x%d: épico %d%% · legendario %d%%" % [Data.PACK_SIZE, int(round(po[2] * 100.0)), int(round(po[3] * 100.0))], 14, Color("#d9a8ff"), 4))
	if ch.pity > 0:
		var cnt: int = int(Save.pity.get(ch.id, 0))
		var pl := UI.label("%s en %d cofres" % [UI.RARITY_NAME[ch.pity_min], maxi(1, ch.pity - cnt)], 14, Color("#ffe27a"), 4)
		v.add_child(pl)
	var buys := UI.hbox(6)
	v.add_child(buys)
	var cid: String = ch.id
	var buy := UI.button("x1  %s" % UI.fmt_num(ch.cost), "orange" if Save.gold >= ch.cost else "gray", 21, Vector2(0, 62))
	buy.icon = UI.tex("coin")
	buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy.pressed.connect(func(): _buy_chest(cid))
	buys.add_child(buy)
	var pack_cost: int = ch.cost * Data.PACK_SIZE
	var many := UI.button("x%d  %s" % [Data.PACK_SIZE, UI.fmt_num(pack_cost)], "purple" if Save.gold >= pack_cost else "gray", 21, Vector2(0, 62))
	many.icon = UI.tex("coin")
	many.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	many.pressed.connect(func(): _buy_pack(cid))
	buys.add_child(many)
	return pn


func _buy_chest(id: String) -> void:
	var res := Save.buy_chest(id)
	if res.is_empty():
		Sfx.play("hurt", -4.0)
		_toast("Te falta oro. Juega partidas para conseguir más.")
		return
	_refresh_top()
	var ch: Dictionary = {}
	for c in Data.CHESTS:
		if c.id == id:
			ch = c
	_chest_opening(ch, res)


func _buy_pack(id: String) -> void:
	var res := Save.buy_chest_pack(id)
	if res.is_empty():
		Sfx.play("hurt", -4.0)
		_toast("Te falta oro. Juega partidas para conseguir más.")
		return
	_refresh_top()
	var v := _open_overlay(Color(0.03, 0.01, 0.08, 0.94))
	var title := UI.label("¡%d COFRES ABIERTOS!" % res.size(), 36, Color("#e9c46a"), 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var ic := UI.icon(Save.chest_def(id).model, 180)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	var best := 0
	for i in range(res.size()):
		var it: Dictionary = res[i].item
		best = maxi(best, it.r)
		var cell := UI.vbox(2)
		var card := UI.item_slot(it, 132.0, false)
		cell.add_child(card)
		var rl := UI.label(UI.RARITY_NAME[it.r], 18, UI.RARITY_COL[it.r], 5)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(rl)
		grid.add_child(cell)
		UI.pop.call_deferred(card, 0.15 + i * 0.15)
	Sfx.play("legend" if best == 3 else ("epic" if best == 2 else "chest"))
	var ok := UI.button("¡GENIAL!", "green", 32, Vector2(0, 76))
	ok.pressed.connect(func():
		_close_overlay()
		_fill_shop())
	v.add_child(ok)


func _chest_opening(ch: Dictionary, res: Dictionary) -> void:
	var v := _open_overlay(Color(0.03, 0.01, 0.08, 0.94))
	var it: Dictionary = res.item
	var rcol: Color = UI.RARITY_COL[it.r]
	var ok_btn := UI.button("¡GENIAL!", "green", 32, Vector2(0, 76))
	ok_btn.disabled = true
	var stage_box := Control.new()
	stage_box.custom_minimum_size = Vector2(440, 440)
	v.add_child(stage_box)
	# resplandor
	var glow := TextureRect.new()
	glow.texture = load("res://assets/sprites/fx_glow.png")
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.modulate = Color(rcol, 0.0)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_box.add_child(glow)
	var chest := UI.icon(ch.model, 220)
	chest.set_anchors_preset(Control.PRESET_CENTER)
	chest.offset_left = -130
	chest.offset_right = 130
	chest.offset_top = -130
	chest.offset_bottom = 130
	chest.pivot_offset = Vector2(130, 130)
	stage_box.add_child(chest)
	Sfx.play("open")
	var tw := create_tween()
	chest_tw = tw
	for i in range(7):
		tw.tween_property(chest, "rotation", deg_to_rad(8.0 if i % 2 == 0 else -8.0), 0.07)
	tw.tween_property(chest, "rotation", 0.0, 0.05)
	tw.tween_property(chest, "scale", Vector2(1.25, 1.25), 0.12)
	tw.tween_callback(func():
		if not is_instance_valid(stage_box) or not is_instance_valid(ok_btn):
			return
		ok_btn.disabled = false
		chest.visible = false
		glow.modulate = Color(rcol, 0.9)
		Sfx.play("legend" if it.r == 3 else ("epic" if it.r == 2 else "chest"))
		var card := UI.item_slot(it, 190.0, false)
		card.set_anchors_preset(Control.PRESET_CENTER)
		card.offset_left = -95
		card.offset_right = 95
		card.offset_top = -120
		card.offset_bottom = 70
		card.pivot_offset = Vector2(95, 95)
		stage_box.add_child(card)
		UI.pop(card)
		var nl := UI.label(Data.item_name(it), 34, rcol.lightened(0.3), 8)
		nl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.anchor_left = 0.0
		nl.anchor_right = 1.0
		nl.offset_top = -90
		stage_box.add_child(nl)
		var rl := UI.label(UI.RARITY_NAME[it.r].to_upper(), 24, rcol, 6)
		rl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.anchor_left = 0.0
		rl.anchor_right = 1.0
		rl.offset_top = -48
		stage_box.add_child(rl)
		var em := CPUParticles2D.new()
		em.position = Vector2(220, 170)
		em.emitting = true
		em.one_shot = true
		em.amount = 40
		em.explosiveness = 0.95
		em.lifetime = 1.2
		em.texture = load("res://assets/sprites/fx_spark.png")
		em.spread = 180.0
		em.initial_velocity_min = 120.0
		em.initial_velocity_max = 300.0
		em.gravity = Vector2(0, 220)
		em.scale_amount_min = 0.3
		em.scale_amount_max = 0.8
		em.color = rcol.lightened(0.3)
		stage_box.add_child(em))
	if res.forced:
		var gl := UI.label("¡Premio garantizado!", 20, Color("#ffe27a"), 5)
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(gl)
	var st := _race_stats(it)
	var sl := UI.vbox(0)
	for k in st.keys():
		var l := UI.label(Data.fmt_stat(k, st[k]), 20, Color("#8dff8d"), 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.add_child(l)
	v.add_child(sl)
	ok_btn.pressed.connect(func():
		_close_overlay()
		sel_item = Save.items.size() - 1
		_fill_shop())
	v.add_child(ok_btn)


## Lo que aporta la pieza a la rama actual (con la afinidad incluida).
func _race_stats(it: Dictionary) -> Dictionary:
	var out := Data.item_stats(it)
	if Data.can_use(it.type, Save.hero):
		for k in out.keys():
			out[k] *= Data.affinity(Save.hero, k)
	return out


# ================================================================== VENTANAS

func _open_overlay(dim := Color(0.03, 0.01, 0.08, 0.8)) -> VBoxContainer:
	_close_overlay()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var d := ColorRect.new()
	d.color = dim
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(d)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(cc)
	var v := UI.vbox(12)
	v.custom_minimum_size = Vector2(460, 0)
	cc.add_child(v)
	return v


func _close_overlay() -> void:
	if chest_tw != null and chest_tw.is_valid():
		chest_tw.kill()
	if overlay:
		overlay.queue_free()
		overlay = null


func _popup_settings() -> void:
	var v := _open_overlay()
	var pn := UI.panel("dark")
	v.add_child(pn)
	var c := UI.vbox(12)
	pn.add_child(c)
	var t := UI.label("AJUSTES", 36, Color("#e9c46a"), 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	var how := UI.button("CÓMO JUGAR", "green", 24, Vector2(0, 66))
	how.pressed.connect(func(): _open_guide())
	c.add_child(how)
	var mus := UI.button("MÚSICA: " + ("SÍ" if Save.music_on else "NO"), "blue" if Save.music_on else "gray", 24, Vector2(0, 66))
	mus.pressed.connect(func():
		Save.music_on = not Save.music_on
		if Save.music_on:
			Sfx.start_music()
		else:
			Sfx.stop_music()
		Save.save_game()
		_popup_settings())
	c.add_child(mus)
	var snd := UI.button("EFECTOS: " + ("SÍ" if Save.sfx_on else "NO"), "blue" if Save.sfx_on else "gray", 24, Vector2(0, 66))
	snd.pressed.connect(func():
		Save.sfx_on = not Save.sfx_on
		Save.save_game()
		_popup_settings())
	c.add_child(snd)
	var vib := UI.button("VIBRACIÓN: " + ("SÍ" if Save.vib_on else "NO"), "blue" if Save.vib_on else "gray", 24, Vector2(0, 66))
	vib.pressed.connect(func():
		Save.vib_on = not Save.vib_on
		Sfx.buzz(60)
		Save.save_game()
		_popup_settings())
	c.add_child(vib)
	var gq := UI.button("GRÁFICOS: " + ["AUTOMÁTICO", "BAJOS", "MEDIOS", "ALTOS"][Save.gfx], "purple", 24, Vector2(0, 66))
	gq.pressed.connect(func():
		Save.gfx = (Save.gfx + 1) % 4
		if Save.gfx == 0:
			Save.gfx_auto = 3
		Save.save_game()
		preload("res://scripts/gfx.gd").apply(get_viewport())
		_popup_settings())
	c.add_child(gq)
	var gt := UI.label(["Se ajusta solo si el juego va lento", "Sin sombras ni brillos. Para teléfonos sencillos", "Sombras simples y menos partículas", "Todo encendido"][Save.gfx], 15, Color("#cfc4f0"), 4)
	gt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(gt)
	var mv := UI.button("PASAR PARTIDA A OTRO TELÉFONO", "green", 20, Vector2(0, 58))
	mv.pressed.connect(_popup_transfer)
	c.add_child(mv)
	var rs := UI.button("REINICIAR ESTE PERSONAJE" if not confirm_reset else "¿SEGURO? TOCA OTRA VEZ", "red", 20, Vector2(0, 58))
	rs.pressed.connect(func():
		if not confirm_reset:
			confirm_reset = true
			_popup_settings()
			return
		confirm_reset = false
		Save.reset_progress()
		_close_overlay()
		_goto("home", true))
	c.add_child(rs)
	var ver := UI.label("KillZone 8.0.1 · Gráficos 3D: KayKit, Quaternius, Kenney y Grab3D (CC0)", 13, Color(1, 1, 1, 0.5), 3)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(ver)
	var cl := UI.button("CERRAR", "orange", 26, Vector2(0, 66))
	cl.pressed.connect(func():
		confirm_reset = false
		_close_overlay())
	c.add_child(cl)


## Copiar la partida como texto y pegarla en otro telefono (o en la version de la tienda).
func _popup_transfer(note := "", sure := false) -> void:
	var v := _open_overlay()
	var pn := UI.panel("dark")
	v.add_child(pn)
	var c := UI.vbox(12)
	pn.add_child(c)
	var t := UI.label("PASAR PARTIDA", 32, Color("#ffd84a"), 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	for s in ["1. Toca COPIAR y guarda el código: mándatelo por WhatsApp o correo.", "2. En el otro teléfono copia ese mensaje, abre KillZone y toca PEGAR."]:
		var l := UI.label(s, 19, Color("#ece6ff"), 4)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(420, 0)
		c.add_child(l)
	var cp := UI.button("COPIAR MI PARTIDA", "green", 24, Vector2(0, 70))
	cp.pressed.connect(func():
		DisplayServer.clipboard_set(Save.export_code())
		Sfx.play("upgrade")
		_popup_transfer("Copiada. Ya puedes pegarla en un mensaje."))
	c.add_child(cp)
	var ps := UI.button("PEGAR UNA PARTIDA" if not sure else "¿SEGURO? REEMPLAZA LA DE AQUÍ", "purple" if not sure else "red", 24 if not sure else 20, Vector2(0, 70))
	ps.pressed.connect(func():
		if not sure:
			_popup_transfer("Se reemplazan los personajes de este teléfono.", true)
		elif Save.import_code(DisplayServer.clipboard_get()):
			Sfx.play("legend")
			get_tree().reload_current_scene()
		else:
			_popup_transfer("Lo copiado no es una partida completa. Cópiala otra vez entera."))
	c.add_child(ps)
	if note != "":
		var n := UI.label(note, 18, Color("#ffe27a"), 4)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.custom_minimum_size = Vector2(420, 0)
		c.add_child(n)
	var cl := UI.button("CERRAR", "orange", 26, Vector2(0, 66))
	cl.pressed.connect(_close_overlay)
	c.add_child(cl)


func _popup_levelup(lv: int, pts: int) -> void:
	var v := _open_overlay()
	var pn := UI.panel("gold")
	v.add_child(pn)
	var c := UI.vbox(10)
	pn.add_child(c)
	var t := UI.label("¡SUBISTE DE NIVEL!", 36, Color.WHITE, 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	var bc := CenterContainer.new()
	bc.add_child(UI.badge(lv, 120))
	c.add_child(bc)
	var l := UI.label("+%d punto%s para mejorar a tu héroe" % [pts, "" if pts == 1 else "s"], 22, Color("#3a2a3a"), 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)
	var go := UI.button("ASIGNAR PUNTOS", "green", 28, Vector2(0, 72))
	go.pressed.connect(func():
		_close_overlay()
		_goto("hero"))
	c.add_child(go)
	var later := UI.button("MÁS TARDE", "gray", 20, Vector2(0, 54))
	later.pressed.connect(_close_overlay)
	c.add_child(later)
	Sfx.play("levelup")
	UI.pop.call_deferred(pn)
