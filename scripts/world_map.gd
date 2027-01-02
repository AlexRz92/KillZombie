extends Control
## Mapa de aventura: islas flotantes unidas por un camino. Se abre al tocar JUGAR.
## Tocar una isla lleva alli al heroe y abajo muestra jefe, peligro y dificultad.

signal closed
signal play

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const ISLE := Vector2(500, 470)          # tamaño de las imagenes
const PANEL_H := 264.0
const Missions = preload("res://scripts/missions.gd")
const SIDE := [0.29, 0.71, 0.29, 0.72, 0.3, 0.7]   # zigzag: posicion horizontal de cada isla

var t := 0.0
var sel := 0
var isles: Array = []                    # {root, img, pos, fog}
var layer: Control
var path_layer: Control
var token: Control
var panel_box: Control
var clouds: Array = []                   # [nodo, velocidad]
var isle_w := 250.0
var scroll := 0.0                        # cuanto se ha subido por el mapa
var scroll_max := 0.0
var drag := false
var fling := 0.0
var moved := 0.0
var walking := false
var glow_tex: Texture2D = preload("res://assets/sprites/fx_glow.png")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sel = Save.chapter
	_build.call_deferred()


func _build() -> void:
	_sky()
	for i in range(5):
		_cloud(i, 0.30, 0.35 + 0.1 * (i % 3), 7.0 + 3.0 * i)
	layer = Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	path_layer = Control.new()
	path_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	path_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	path_layer.draw.connect(_draw_path)
	layer.add_child(path_layer)
	var n := Data.CHAPTERS.size()
	var top := 92.0 + UI.safe_top(self)
	var bottom := size.y - PANEL_H + 6.0
	isle_w = clampf((bottom - top) * 0.42, 215.0, 282.0)
	var ih := isle_w * ISLE.y / ISLE.x
	# caben cuatro islas en pantalla; el resto se alcanza arrastrando
	var gap := (bottom - ih * 0.56 - top - ih * 0.5) / 3.0
	scroll_max = maxf(0.0, gap * (n - 4))
	scroll = clampf(gap * (sel - 1.5), 0.0, scroll_max)
	for i in range(n):
		var y := bottom - ih * 0.56 - gap * i
		isles.append({"pos": Vector2(size.x * SIDE[i], y)})
	# las de arriba quedan detras de las de abajo
	for i in range(n - 1, -1, -1):
		_isle(i, ih)
	_token()
	for i in range(3):
		_cloud(i + 5, 0.4, 0.55 + 0.12 * i, 15.0 + 5.0 * i)
	_header()
	panel_box = Control.new()
	panel_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel_box.offset_top = -PANEL_H
	add_child(panel_box)
	_fill_panel()
	_intro()


func _sky() -> void:
	var g := Gradient.new()
	g.set_color(0, Color("#2a1440"))
	g.set_color(1, Color("#7fd0f2"))
	g.add_point(0.22, Color("#5a2f7a"))
	g.add_point(0.45, Color("#4a5cc0"))
	g.add_point(0.72, Color("#4f9fe4"))
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.fill_from = Vector2(0, 0)
	tx.fill_to = Vector2(0, 1)
	tx.width = 8
	tx.height = 256
	var r := TextureRect.new()
	r.texture = tx
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	# estrellas en lo alto, donde el cielo se oscurece
	var st := Control.new()
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var pts: Array = []
	for i in range(46):
		pts.append([Vector2(rng.randf() * size.x, pow(rng.randf(), 1.6) * size.y * 0.42), rng.randf_range(1.0, 2.4)])
	st.draw.connect(func():
		for q in pts:
			st.draw_circle(q[0], q[1], Color(1, 1, 1, 0.75 * (1.0 - q[0].y / (size.y * 0.45)))))
	add_child(st)


func _cloud(i: int, alpha: float, sc: float, speed: float) -> void:
	var c := TextureRect.new()
	c.texture = UI.ui("cloud_a" if i % 2 == 0 else "cloud_b")
	c.scale = Vector2.ONE * sc * (1.5 if alpha > 0.5 else 1.0)
	c.modulate = Color(1, 1, 1, alpha)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(fmod(i * 197.0, size.x + 200.0) - 150.0, lerpf(110.0, size.y - PANEL_H - 40.0, fmod(i * 0.37 + 0.12, 1.0)))
	add_child(c)
	clouds.append([c, speed])


func _isle(i: int, ih: float) -> void:
	var d: Dictionary = isles[i]
	var soon := i >= Data.CHAPTERS.size()
	var open: bool = not soon and Save.map_open(i)
	var root := Control.new()
	root.size = Vector2(isle_w, ih)
	root.pivot_offset = root.size / 2.0
	root.position = d.pos - root.size / 2.0
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var col: Color = Color("#ff7a4a") if soon else Data.CHAPTERS[i].color
	var halo := TextureRect.new()
	halo.texture = glow_tex
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.modulate = Color(col, 0.0)
	halo.position = Vector2(-isle_w * 0.22, -ih * 0.2)
	halo.size = Vector2(isle_w * 1.44, ih * 1.3)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(halo)
	var img := TextureButton.new()
	img.texture_normal = UI.ui("isle_pronto" if soon else "isle_" + Data.CHAPTERS[i].id)
	img.ignore_texture_size = true
	img.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	img.size = root.size
	img.focus_mode = Control.FOCUS_NONE
	if not open:
		img.modulate = Color(0.36, 0.38, 0.6) if not soon else Color(0.5, 0.45, 0.6)
	img.pressed.connect(func(): _tap(i))
	root.add_child(img)
	d["root"] = root
	d["img"] = img
	d["halo"] = halo
	d["fog"] = []
	if not open:
		for k in range(3):
			var f := TextureRect.new()
			f.texture = UI.ui("cloud_a" if k != 1 else "cloud_b")
			f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			f.size = Vector2(isle_w * [0.72, 0.5, 0.66][k], isle_w * [0.38, 0.28, 0.35][k])
			f.position = Vector2(isle_w * [-0.08, 0.55, 0.3][k], ih * [0.5, 0.3, 0.6][k])
			f.modulate = Color(0.86, 0.86, 1.0, 0.92)
			f.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(f)
			d.fog.append(f)
		if not soon:
			var lk := UI.ui_image("ui_lock", Vector2(62, 62))
			lk.position = Vector2(isle_w / 2.0 - 31, ih * 0.32)
			root.add_child(lk)
			d.fog.append(lk)
	# cinta con el nombre y las estrellas ganadas
	var tag := PanelContainer.new()
	var sb := UI.box(Color("#2b1c4e") if not soon else Color("#3a2030"), col.lightened(0.15) if open else Color("#6d6a90"), 15, 3, 4)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 2
	sb.content_margin_bottom = 4
	tag.add_theme_stylebox_override("panel", sb)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tv := UI.vbox(0)
	tag.add_child(tv)
	var nl := UI.label("PRÓXIMAMENTE" if soon else Data.CHAPTERS[i].name, 16, Color.WHITE if open else Color("#c9c4e4"), 5)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(nl)
	if open:
		var sr := UI.star_row(int(Save.cleared[i]), 3, 19.0)
		sr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tv.add_child(sr)
	root.add_child(tag)
	tag.reset_size()
	tag.position = Vector2((isle_w - tag.size.x) / 2.0, ih * 0.83)
	d["tag"] = tag


## Punto donde se para el heroe en cada isla (coordenadas del mapa).
func _stand(i: int) -> Vector2:
	return isles[i].pos + Vector2(isle_w * (0.37 if SIDE[i] < 0.5 else -0.37), -isle_w * 0.1)


func _curve(i: int) -> Array:
	var a: Vector2 = isles[i].pos + Vector2(0, isle_w * 0.05)
	var b: Vector2 = isles[i + 1].pos + Vector2(0, isle_w * 0.05)
	var c := Vector2(b.x, a.y).lerp((a + b) / 2.0, 0.25)
	var out: Array = []
	for k in range(23):
		var u := k / 22.0
		out.append(a.lerp(c, u).lerp(c.lerp(b, u), u))
	return out


func _draw_path() -> void:
	for i in range(isles.size() - 1):
		var on: bool = i + 1 < Data.CHAPTERS.size() and Save.map_open(i + 1)
		var pts := _curve(i)
		for k in range(pts.size()):
			var p: Vector2 = pts[k]
			path_layer.draw_circle(p + Vector2(0, 3), 7.0, Color(0.08, 0.04, 0.18, 0.55))
			path_layer.draw_circle(p, 6.5, Color("#2b1c4e"))
			# un brillo recorre el camino abierto
			var w := maxf(0.0, 1.0 - absf(fmod(t * 9.0, 34.0) - k) / 3.0)
			path_layer.draw_circle(p, 4.6 + w * 1.2, (Color("#ffd35a").lerp(Color.WHITE, w)) if on else Color("#7d7aa6"))


## Medallon con la cara del heroe.
func _token() -> void:
	token = Control.new()
	token.size = Vector2(66, 78)
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.draw.connect(func():
		var c := Vector2(33, 33)
		token.draw_colored_polygon(PackedVector2Array([Vector2(17, 55), Vector2(49, 55), Vector2(33, 80)]), UI.OUTLINE)
		token.draw_circle(c, 33, UI.OUTLINE)
		token.draw_colored_polygon(PackedVector2Array([Vector2(23, 56), Vector2(43, 56), Vector2(33, 73)]), Color("#ffb52e"))
		token.draw_circle(c, 29, Color("#ffc93a"))
		token.draw_circle(c, 24, Color("#3b2a6e")))
	var face := UI.icon("h_" + Save.hero, 54)
	face.position = Vector2(6, 4)
	face.size = Vector2(54, 54)
	token.add_child(face)
	layer.add_child(token)


func _header() -> void:
	var y := 12.0 + UI.safe_top(self)
	# velo para que las islas pasen por debajo del titulo al desplazar el mapa
	var gr := Gradient.new()
	gr.set_color(0, Color("#1c0d30"))
	gr.add_point(0.62, Color(Color("#26123e"), 0.92))
	gr.set_color(gr.get_point_count() - 1, Color(Color("#2a1440"), 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 64
	var veil := TextureRect.new()
	veil.texture = gt
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.stretch_mode = TextureRect.STRETCH_SCALE
	veil.size = Vector2(size.x, y + 92.0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var back := UI.button("", "dark", 20, Vector2(64, 58))
	var ar := UI.ui_image("ui_arrow", Vector2(30, 30))
	ar.flip_h = true
	ar.position = Vector2(17, 11)
	back.add_child(ar)
	back.position = Vector2(12, y)
	back.pressed.connect(func(): closed.emit())
	add_child(back)
	var tl := UI.label("ELIGE TU AVENTURA", 27, Color("#ffd84a"), 8)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.position = Vector2(80, y + 9)
	tl.size = Vector2(size.x - 172, 40)
	add_child(tl)
	var got := 0
	for c in Save.cleared:
		got += int(c)
	var sr := UI.star_row(1, 1, 26.0)
	sr.position = Vector2(size.x - 90, y + 14)
	add_child(sr)
	var sl := UI.label("%d/%d" % [got, Data.CHAPTERS.size() * 3], 19, Color.WHITE, 5)
	sl.position = Vector2(size.x - 60, y + 14)
	add_child(sl)


func _intro() -> void:
	for i in range(isles.size()):
		var r: Control = isles[i].root
		r.scale = Vector2.ONE * 0.6
		r.modulate.a = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(r, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.06 * i)
		tw.tween_property(r, "modulate:a", 1.0, 0.22).set_delay(0.06 * i)
	panel_box.position.y += PANEL_H
	create_tween().tween_property(panel_box, "position:y", size.y - PANEL_H, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# mapa recien ganado: las nubes se abren y el heroe camina hasta alli
	if Save.new_map >= 0:
		var k: int = Save.new_map
		Save.new_map = -1
		_reveal(k)


func _reveal(i: int) -> void:
	var fog: Array = []
	for k in range(4):
		var f := TextureRect.new()
		f.texture = UI.ui("cloud_a")
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.size = Vector2(isle_w * 0.8, isle_w * 0.42)
		f.position = Vector2(isle_w * [-0.1, 0.3, 0.0, 0.35][k], isle_w * [0.1, 0.2, 0.45, 0.5][k])
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		isles[i].root.add_child(f)
		fog.append(f)
	await get_tree().create_timer(0.9).timeout
	Sfx.play("legend")
	for k in range(4):
		var tw := create_tween().set_parallel()
		tw.tween_property(fog[k], "position:x", fog[k].position.x + (-190.0 if k % 2 == 0 else 190.0), 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(fog[k], "modulate:a", 0.0, 0.9)
	await get_tree().create_timer(0.7).timeout
	_tap(i)


## Arrastrar con el dedo sube y baja por el mapa. Se mira antes que los botones para no abrir una isla al soltar.
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or scroll_max <= 0.0 or panel_box == null:
		return
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		if e.pressed:
			drag = e.position.y < size.y - PANEL_H and e.position.y > 90.0
			moved = 0.0
			fling = 0.0
		else:
			drag = false
	elif drag and (e is InputEventScreenDrag or e is InputEventMouseMotion):
		moved += absf(e.relative.y)
		scroll = clampf(scroll + e.relative.y, 0.0, scroll_max)
		fling = e.relative.y / maxf(get_process_delta_time(), 0.008)


func _focus(i: int) -> void:
	var gap: float = isles[0].pos.y - isles[1].pos.y
	create_tween().tween_property(self, "scroll", clampf(gap * (i - 1.5), 0.0, scroll_max), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	t += delta
	if token == null:
		return
	if not drag and absf(fling) > 20.0:
		scroll = clampf(scroll + fling * delta, 0.0, scroll_max)
		fling = lerpf(fling, 0.0, minf(1.0, delta * 5.0))
	layer.position.y = scroll
	for c in clouds:
		c[0].position.x += c[1] * delta
		if c[0].position.x > size.x + 20.0:
			c[0].position.x = -380.0
	for i in range(isles.size()):
		var d: Dictionary = isles[i]
		d.root.position.y = d.pos.y - d.root.size.y / 2.0 + sin(t * 1.1 + i * 1.7) * 4.0
		d.halo.modulate.a = move_toward(d.halo.modulate.a, (0.5 + 0.12 * sin(t * 3.0)) if i == sel else 0.0, delta * 2.0)
		for k in range(mini(3, d.fog.size())):
			d.fog[k].position.x += sin(t * 0.6 + k * 2.0 + i) * delta * 5.0
	if not walking:
		var p := _stand(sel)
		token.position = p + Vector2(-33, -78 - absf(sin(t * 2.6)) * 9.0 + sin(t * 1.1 + sel * 1.7) * 4.0)
	path_layer.queue_redraw()


func _tap(i: int) -> void:
	if walking or moved > 14.0:
		moved = 0.0
		return
	_focus(i)
	var r: Control = isles[i].root
	if i >= Data.CHAPTERS.size() or not Save.map_open(i):
		Sfx.play("hurt", -8.0)
		var sh := create_tween()
		for k in range(5):
			sh.tween_property(r, "rotation", [0.05, -0.05, 0.03, -0.03, 0.0][k], 0.05)
		_hint("Muy pronto habrá una nueva isla" if i >= Data.CHAPTERS.size() else "Gana %s para despejar las nubes" % Data.CHAPTERS[i - 1].name)
		return
	Sfx.play("click")
	var bo := create_tween()
	bo.tween_property(r, "scale", Vector2.ONE * 1.07, 0.09)
	bo.tween_property(r, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if i == sel:
		return
	var from := sel
	sel = i
	Save.chapter = i
	Save.difficulty = mini(Save.difficulty, Save.top_diff(i))
	Save.save_game()
	_fill_panel()
	# camina por las curvas, isla por isla
	var way: Array = [_stand(from)]
	var step := 1 if i > from else -1
	var k := from
	while k != i:
		var c := _curve(mini(k, k + step))
		if step < 0:
			c.reverse()
		way.append_array(c.slice(3, 20))
		k += step
	way.append(_stand(i))
	walking = true
	var tw := create_tween()
	for p in way:
		tw.tween_property(token, "position", p + Vector2(-33, -74), 0.55 / way.size() * absi(i - from) + 0.008)
	tw.tween_callback(func(): walking = false)


func _hint(text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(Color("#1c1236ee"), Color("#ffd35a"), 16, 3, 4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(UI.label(text, 17, Color.WHITE, 5))
	add_child(p)
	p.reset_size()
	p.position = Vector2((size.x - p.size.x) / 2.0, size.y - PANEL_H - 62.0)
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)


func _fill_panel() -> void:
	for c in panel_box.get_children():
		panel_box.remove_child(c)
		c.queue_free()
	var m: Dictionary = Data.CHAPTERS[sel]
	var pn := UI.panel("dark")
	pn.set_anchors_preset(Control.PRESET_FULL_RECT)
	pn.offset_left = 8
	pn.offset_right = -8
	pn.offset_bottom = 14
	panel_box.add_child(pn)
	var v := UI.vbox(7)
	pn.add_child(v)
	var tl := UI.label(m.name.to_upper(), 23, m.color.lightened(0.35), 7)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(tl)
	# medallas de las tres misiones del mapa
	var md := UI.hbox(5)
	md.position = Vector2(24, 14)
	md.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(3):
		var k: String = Missions.KINDS[i]
		var got: bool = (int(Save.missions[sel]) >> i) & 1 == 1
		var c := Control.new()
		c.custom_minimum_size = Vector2(36, 36)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col: Color = Missions.INFO[k].col
		c.draw.connect(func():
			c.draw_circle(Vector2(18, 18), 18.0, UI.OUTLINE)
			c.draw_circle(Vector2(18, 18), 15.5, Color("#ffc93a") if got else Color("#3a3360"))
			c.draw_circle(Vector2(18, 18), 12.5, col.darkened(0.45) if got else Color("#221b40")))
		var ic := UI.icon(Missions.INFO[k].icon, 24)
		ic.position = Vector2(6, 5)
		ic.size = Vector2(24, 24)
		ic.modulate = Color.WHITE if got else Color(0.5, 0.48, 0.7)
		c.add_child(ic)
		md.add_child(c)
	panel_box.add_child(md)
	var info := UI.hbox(6)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(info)
	for q in [["u_skull", "JEFE FINAL", Data.BOSSES[m.final].name], ["u_danger", "PELIGRO", m.short], ["chest_3" if Data.DIFFICULTY[Save.difficulty].loot == 3 else "chest_2", "ORO x%.1f · BOTÍN" % (m.gold * Data.DIFFICULTY[Save.difficulty].gold), "Hasta " + Data.RARITY[Data.DIFFICULTY[Save.difficulty].loot].name.to_lower()]]:
		info.add_child(_fact(q[0], q[1], q[2], Data.RARITY[Data.DIFFICULTY[Save.difficulty].loot].color.lightened(0.25) if q[0].begins_with("chest") else Color.WHITE))
	var row := UI.hbox(8)
	v.add_child(row)
	for d in range(3):
		row.add_child(_diff_chip(d))
	var gr := UI.hbox(8)
	v.add_child(gr)
	var go := UI.button("¡A LA BATALLA!", "orange", 30, Vector2(0, 76))
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func():
		Sfx.play("levelup", -6.0)
		Save.endless_run = false
		play.emit())
	gr.add_child(go)
	gr.add_child(_endless_button())


## Sin Fin: se abre al ganar la isla una vez. Muestra el record.
func _endless_button() -> Control:
	var open := int(Save.cleared[sel]) > 0
	var b := UI.button("", "purple" if open else "gray", 18, Vector2(158, 76))
	var h := UI.hbox(5)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_bottom = -7
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	h.add_child(UI.icon("u_endless", 48) if open else UI.ui_image("ui_lock", Vector2(34, 34)))
	var v := UI.vbox(-3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(UI.label("SIN FIN", 18, Color.WHITE, 5))
	var best: int = Save.endless[sel]
	v.add_child(UI.label("Récord %d" % best if best > 0 else "Sin récord", 13, Color("#ffe27a"), 4))
	h.add_child(v)
	b.pressed.connect(func():
		if not open:
			_hint("Gana esta isla para abrir Sin Fin")
			return
		Sfx.play("levelup", -6.0)
		Save.endless_run = true
		play.emit())
	return b


func _fact(icon: String, head: String, text: String, col := Color.WHITE) -> Control:
	var p := PanelContainer.new()
	var sb := UI.box(Color(0.07, 0.05, 0.16, 0.75), Color(1, 1, 1, 0.08), 12, 2, 0)
	sb.set_content_margin_all(5)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UI.hbox(5)
	p.add_child(h)
	h.add_child(UI.icon(icon, 34))
	var v := UI.vbox(-3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(UI.label(head, 11, Color("#bba8ff"), 3))
	v.add_child(UI.label(text, 15, col, 4))
	h.add_child(v)
	return p


func _diff_chip(d: int) -> Control:
	var df: Dictionary = Data.DIFFICULTY[d]
	var open := d <= Save.top_diff(sel)
	var on := d == Save.difficulty
	var b := UI.tap_area()
	b.custom_minimum_size = Vector2(0, 54)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := Panel.new()
	var base: Color = df.color
	bg.add_theme_stylebox_override("panel", UI.box(base.darkened(0.45) if on else Color("#241b45"), base.lightened(0.2) if on else Color("#4b4477"), 14, 4 if on else 3, 3))
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bg)
	var h := UI.hbox(5)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	if open:
		var st := UI.star_row(1 if int(Save.cleared[sel]) > d else 0, 1, 19.0)
		st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(st)
	else:
		h.add_child(UI.ui_image("ui_lock", Vector2(24, 24)))
	var l := UI.label(df.name, 19, Color.WHITE if open else Color("#8f89b8"), 5)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	b.pressed.connect(func():
		if not open:
			Sfx.play("hurt", -8.0)
			_hint("Gana en %s para desbloquear" % Data.DIFFICULTY[d - 1].name)
			return
		Sfx.play("click")
		Save.difficulty = d
		Save.save_game()
		_fill_panel()
		_hint(df.tip))
	return b
