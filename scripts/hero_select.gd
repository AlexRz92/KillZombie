extends Control
## Pantalla de personajes: seis espacios. Cada tarjeta muestra al heroe con la ropa que lleva puesta.
## Solo dibuja y avisa; menu.gd cambia de personaje.

signal chosen(i: int)

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")

var cards: Array = []


func setup(selected: int, width: float, card_h: float) -> void:
	var gap := 10.0
	var w := (width - gap) / 2.0
	custom_minimum_size = Vector2(width, card_h * 3 + gap * 2)
	mouse_filter = Control.MOUSE_FILTER_PASS
	for i in range(Save.SLOTS):
		var c := _card(i, Vector2(w, card_h))
		c.position = Vector2((i % 2) * (w + gap), (i / 2) * (card_h + gap))
		add_child(c)
		cards.append(c)
	select(selected)


func select(sel: int) -> void:
	for i in range(cards.size()):
		cards[i].get_node("sel").visible = i == sel


func _card(i: int, sz: Vector2) -> Button:
	var info: Dictionary = Save.slot_info(i)
	var b := UI.tap_area()
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.size = sz
	b.custom_minimum_size = sz
	var empty := info.is_empty()
	var accent: Color = Color("#5a5f8c") if empty else Data.HEROES[info.hero].color
	var bg := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#171a33") if empty else accent.darkened(0.72)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = Color("#3b3f62") if empty else accent.darkened(0.15)
	bg.add_theme_stylebox_override("panel", sb)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bg)
	if empty:
		var plus := UI.label("+", 72, Color("#7d83b8"), 6)
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.position = Vector2(0, sz.y * 0.5 - 66)
		plus.size = Vector2(sz.x, 80)
		b.add_child(plus)
		_text(b, "ESPACIO VACÍO", 17, Color("#a9addb"), sz.y * 0.5 + 22, sz.x)
		_text(b, "Empieza de 0", 14, Color("#7d83b8"), sz.y * 0.5 + 44, sz.x)
	else:
		# foco de luz detras del heroe
		var gl := TextureRect.new()
		gl.texture = load("res://assets/sprites/fx_glow.png")
		gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gl.modulate = Color(accent.lightened(0.2), 0.4)
		gl.position = Vector2(sz.x * 0.5 - 120, -10)
		gl.size = Vector2(240, sz.y - 40)
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(gl)
		b.add_child(_portrait(info, Vector2(sz.x - 8, sz.y - 54)))
		var title: String = "Aventurero" if info.hero == Data.NOVICE else Data.title(info.hero, info.rank)
		_text(b, title, 19, accent.lightened(0.55), sz.y - 54, sz.x)
		_text(b, "Nivel %d  ·  Poder %s" % [info.lvl, UI.fmt_num(info.power)], 14, Color.WHITE, sz.y - 29, sz.x)
		if i == Save.slot:
			var tag := UI.label(" JUGANDO ", 13, Color.WHITE, 3)
			var ts := StyleBoxFlat.new()
			ts.bg_color = Color("#2f9e55")
			ts.set_corner_radius_all(9)
			ts.set_content_margin_all(3)
			tag.add_theme_stylebox_override("normal", ts)
			tag.position = Vector2(12, 12)
			b.add_child(tag)
	var sel := Panel.new()
	sel.name = "sel"
	var ss := StyleBoxFlat.new()
	ss.draw_center = false
	ss.set_corner_radius_all(18)
	ss.set_border_width_all(5)
	ss.border_color = Color("#ffd35a")
	sel.add_theme_stylebox_override("panel", ss)
	sel.set_anchors_preset(Control.PRESET_FULL_RECT)
	sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sel)
	b.pressed.connect(func():
		Sfx.play("click")
		chosen.emit(i))
	return b


func _text(p: Control, s: String, size: int, col: Color, y: float, w: float) -> void:
	var l := UI.label(s, size, col, 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size = Vector2(w, 24)
	l.clip_text = true
	p.add_child(l)


func _portrait(info: Dictionary, sz: Vector2) -> Control:
	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.position = Vector2(4, 4)
	vc.size = sz
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vc.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c8d0ff")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 38, 0)
	sun.light_energy = 1.25
	vp.add_child(sun)
	var c := Models.character(Save.look_for(info.hero, info.worn), false)
	vp.add_child(c.root)
	c.root.rotation.y = 0.35
	c.anim.play(Data.idle_pose(info.hero, int(info.worn.arma.r) if info.worn.get("arma") != null else 0))
	var cam := Camera3D.new()
	cam.fov = 30
	cam.transform = Transform3D(Basis(), Vector3(0, 1.75, 6.0)).looking_at(Vector3(0, 1.32, 0))
	vp.add_child(cam)
	return vc
