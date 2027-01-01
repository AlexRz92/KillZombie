extends Control
## Tutorial ilustrado por paginas. Sale la primera vez que se juega y se puede repetir en Ajustes.
## Con only = "evolve" muestra solo la leccion de evoluciones, para el momento en que hace falta.

signal closed

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")

var only := ""
var focus := ""              # poder del jugador que se usa de ejemplo
var pages: Array = []
var at := 0
var t := 0.0
var art: Control
var title: Label
var text: Label
var dots: Control
var next: Button
var anim: Array = []         # funciones que mueven el dibujo de la pagina


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	pages = [
		["MUÉVETE PARA VIVIR", "Desliza el dedo por la pantalla para mover a tu héroe. Él ataca solo: tú encárgate de esquivar.", _art_move],
		["ELIGE TUS PODERES", "Recoge las gemas que sueltan los enemigos. Con cada nivel eliges un poder. Tócalo en la barra de abajo para ver qué hace.", _art_level],
		["HAZLOS EVOLUCIONAR", "Lleva un ataque al nivel 5 y consigue la pasiva que le hace pareja. En tu próximo nivel saldrá la carta dorada.", _art_evolve],
		["TUS COMBINACIONES", "Estas son las parejas de tu clase. Puedes volver a verlas en Ajustes.", _art_recipes],
		["SUBE TUS ATRIBUTOS", "Cada nivel de tu héroe te da un punto. Gástalo en Héroe: Fuerza para Guerrero y Bárbaro, Agilidad para Dagas y Pistolero, Inteligencia para Mago.", _art_attrs],
		["ASCIENDE", "Reúne oro, entra al Árbol y vence al guardián. Ganarás un rango con un poder nuevo. Si pierdes, no gastas nada.", _art_ascend],
		["FORJA TU EQUIPO", "Tres piezas iguales se fusionan en una mejor. Los legendarios de los jefes solo caen en Pesadilla.", _art_fuse],
		["CONQUISTA LAS ISLAS", "Aguanta 20 oleadas y derrota al señor de cada isla para despejar el camino a la siguiente.", _art_isles],
		["VUELVE CADA DÍA", "Hay misiones y un premio diario. De los huevos salen mascotas que pelean a tu lado.", _art_daily],
	]
	if only == "evolve":
		pages = [["¡TU PODER PUEDE EVOLUCIONAR!", "Ya está al máximo. Consigue su pareja y en tu próximo nivel saldrá la carta dorada.", _art_evolve]]
	elif only == "attrs":
		pages = [
			["SUBE TUS ATRIBUTOS", "Cada nivel te da un punto. Toca un atributo para ver qué hace, súbelo y pulsa CONFIRMAR.", _art_attrs],
			["CADA CLASE, SU DAÑO", "Solo el atributo de tu clase sube tu daño. Un Bárbaro con mucha Inteligencia no pega más fuerte.", _art_main]]
	elif only == "ascend":
		pages = [["ASCIENDE", "Solo necesitas el oro y vencer al guardián. Cada rango trae un poder nuevo. Si llegas flojo de atributos, pegará más fuerte.", _art_ascend]]
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.01, 0.08, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var pn := UI.panel("dark")
	cc.add_child(pn)
	var v := UI.vbox(12)
	v.custom_minimum_size = Vector2(440, 0)
	pn.add_child(v)
	title = UI.label("", 29, Color("#ffd84a"), 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(title)
	var fr := PanelContainer.new()
	var sb := UI.box(Color("#1d2f63"), Color("#6f7fd0"), 20, 3, 0)
	sb.set_content_margin_all(0)
	fr.add_theme_stylebox_override("panel", sb)
	fr.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	v.add_child(fr)
	art = Control.new()
	art.custom_minimum_size = Vector2(440, 330)
	art.clip_contents = true
	fr.add_child(art)
	text = UI.label("", 18, Color("#ece6ff"), 4)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(440, 76)
	v.add_child(text)
	dots = Control.new()
	dots.custom_minimum_size = Vector2(440, 14)
	dots.draw.connect(func():
		for i in range(pages.size()):
			dots.draw_circle(Vector2(220 + (i - (pages.size() - 1) / 2.0) * 24.0, 7), 7.0 if i == at else 5.0, Color("#ffd84a") if i == at else Color("#5a5290")))
	dots.visible = pages.size() > 1
	v.add_child(dots)
	next = UI.button("", "green", 27, Vector2(0, 72))
	next.pressed.connect(func():
		at += 1
		if at >= pages.size():
			closed.emit()
		else:
			_show())
	v.add_child(next)
	if pages.size() > 1:
		var skip := UI.tap_area()
		skip.custom_minimum_size = Vector2(0, 38)
		var sl := UI.label("Saltar", 17, Color("#a79fd0"), 4)
		sl.set_anchors_preset(Control.PRESET_FULL_RECT)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		skip.add_child(sl)
		skip.pressed.connect(func(): closed.emit())
		v.add_child(skip)
	_show()


func _process(delta: float) -> void:
	t += delta
	for f in anim:
		f.call()


func _show() -> void:
	t = 0.0
	anim = []
	for c in art.get_children():
		art.remove_child(c)
		c.queue_free()
	title.text = pages[at][0]
	text.text = pages[at][1]
	next.text = "¡ENTENDIDO!" if at == pages.size() - 1 else "SIGUIENTE"
	pages[at][2].call()
	dots.queue_redraw()
	art.modulate.a = 0.0
	create_tween().tween_property(art, "modulate:a", 1.0, 0.2)


# ------------------------------------------------------------------ DIBUJOS

func _img(tex: Texture2D, c: Vector2, s: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = s
	r.pivot_offset = s / 2.0
	r.position = c - s / 2.0
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(r)
	return r


func _glow(c: Vector2, s: float, col: Color) -> TextureRect:
	var g := _img(load("res://assets/sprites/fx_glow.png"), c, Vector2(s, s))
	g.modulate = col
	return g


func _txt(s: String, c: Vector2, size: int, col := Color.WHITE) -> Label:
	var l := UI.label(s, size, col, 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(260, size * 1.5)
	l.position = c - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	art.add_child(l)
	return l


## Casilla con marco y poder dentro.
func _slot(id: String, lv: int, c: Vector2, s: float) -> Control:
	var h := Control.new()
	h.size = Vector2(s, s)
	h.pivot_offset = h.size / 2.0
	h.position = c - h.size / 2.0
	var fr := UI.ui_image("ui_slot_%d" % (3 if lv >= Data.EVOLVED else (2 if Data.EVOLVE.has(id) else 1)), h.size)
	fr.set_anchors_preset(Control.PRESET_FULL_RECT)
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	h.add_child(fr)
	var ic := UI.icon(Data.skill_icon(id, lv), int(s * 0.86))
	ic.position = Vector2.ONE * s * 0.07
	ic.size = Vector2.ONE * s * 0.86
	h.add_child(ic)
	art.add_child(h)
	return h


func _art_move() -> void:
	_glow(Vector2(220, 130), 360, Color(0.4, 0.8, 1.0, 0.45))
	var foes: Array = []
	for i in range(3):
		foes.append(_img(UI.tex("u_skull"), Vector2.ZERO, Vector2(52, 52)))
	var hero := _img(UI.tex("h_" + Save.hero), Vector2(220, 120), Vector2(128, 128))
	var base := _img(UI.tex("u_joy_base"), Vector2(220, 262), Vector2(108, 108))
	base.modulate.a = 0.75
	var knob := _img(UI.tex("u_joy_knob"), Vector2(220, 262), Vector2(54, 54))
	anim.append(func():
		var d := Vector2(cos(t * 1.7), sin(t * 3.4) * 0.6)
		knob.position = Vector2(220, 262) + d * 32.0 - knob.size / 2.0
		hero.position = Vector2(220, 118) + d * Vector2(105, 34) - hero.size / 2.0
		for i in range(3):
			var q := Vector2(cos((t - 0.7 - i * 0.25) * 1.7), sin((t - 0.7 - i * 0.25) * 3.4) * 0.6)
			foes[i].position = Vector2(220, 128) + q * Vector2(150, 60) + Vector2(i * 22 - 22, 14 * (i % 2)) - foes[i].size / 2.0)


func _art_level() -> void:
	_glow(Vector2(220, 170), 420, Color(0.6, 0.5, 1.0, 0.4))
	_txt("¡SUBISTE DE NIVEL!", Vector2(220, 44), 26, Color("#ffd84a"))
	var pool: Array = Data.SKILL_POOL.get(Save.hero, ["fire"]).filter(func(k): return k != "slash")
	var ids: Array = [pool[0], "heart", pool[1]]
	var cards: Array = []
	for i in range(3):
		cards.append(_slot(ids[i], 1, Vector2(86 + 134 * i, 166), 108.0))
		var nm := _txt(Data.SKILLS[ids[i]].name, Vector2(86 + 134 * i, 248), 14)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD
		nm.size = Vector2(124, 50)
		nm.position = Vector2(24 + 134 * i, 228)
	var hand := _pointer()
	anim.append(func():
		var k := int(t / 1.1) % 3
		for i in range(3):
			var s := 1.0 + (0.1 * sin(minf(1.0, fmod(t, 1.1) * 2.5) * PI) if i == k else 0.0)
			cards[i].scale = cards[i].scale.lerp(Vector2.ONE * s, 0.4)
		var to := Vector2(86 + 134 * k + 26, 206)
		hand.position = hand.position.lerp(to, 0.16))


func _pointer() -> Control:
	var c := Control.new()
	c.position = Vector2(112, 206)
	c.draw.connect(func():
		for q in [[17.0, Color(1, 1, 1, 0.25)], [11.0, UI.OUTLINE], [8.0, Color.WHITE]]:
			c.draw_circle(Vector2.ZERO, q[0], q[1]))
	art.add_child(c)
	return c


func _example() -> String:
	if focus != "":
		return focus
	for k in Data.SKILL_POOL.get(Save.hero, []):
		if Data.EVOLVE.has(k):
			return k
	return "meteor"


func _art_evolve() -> void:
	var id := _example()
	var e: Dictionary = Data.EVOLVE[id]
	var c0 := Vector2(220, 212)
	var gl := _glow(c0, 330, Color(1.0, 0.8, 0.3, 0.0))
	var rays := Control.new()
	rays.position = c0
	rays.draw.connect(func():
		for i in range(12):
			var a := TAU * i / 12.0
			rays.draw_colored_polygon(PackedVector2Array([Vector2.RIGHT.rotated(a - 0.09) * 60.0, Vector2.RIGHT.rotated(a) * 150.0, Vector2.RIGHT.rotated(a + 0.09) * 60.0]), Color(1.0, 0.85, 0.4, 0.4)))
	art.add_child(rays)
	var a := _slot(id, 5, Vector2(118, 78), 100.0)
	var b := _slot(e.with, 1, Vector2(322, 78), 100.0)
	var na := _txt("%s  Nv 5" % Data.SKILLS[id].name, Vector2(118, 144), 15)
	var nb := _txt(Data.SKILLS[e.with].name, Vector2(322, 144), 15)
	var plus := _txt("+", Vector2(220, 76), 46, Color("#ffd84a"))
	var r := _slot(id, Data.EVOLVED, c0, 132.0)
	var nr := _txt(e.name, Vector2(220, 304), 23, Color("#ffe27a"))
	anim.append(func():
		var u := fmod(t, 4.2)
		var j := smoothstep(1.1, 1.6, u)
		var out := smoothstep(3.9, 4.2, u)
		a.position = Vector2(118, 78).lerp(c0, j) - a.size / 2.0
		b.position = Vector2(322, 78).lerp(c0, j) - b.size / 2.0
		for n in [a, b]:
			n.scale = Vector2.ONE * (1.0 - 0.5 * j)
			n.modulate.a = (1.0 - smoothstep(1.45, 1.65, u)) + out
		for n in [na, nb, plus]:
			n.modulate.a = 1.0 - j + out
		var s := smoothstep(1.55, 1.8, u)
		r.scale = Vector2.ONE * (s + 0.25 * sin(s * PI))
		for n in [r, nr, rays]:
			n.modulate.a = s * (1.0 - out)
		gl.modulate.a = 0.8 * s * (1.0 - out)
		rays.rotation = t * 0.5
		if out > 0.0:
			a.position = Vector2(118, 78) - a.size / 2.0
			b.position = Vector2(322, 78) - b.size / 2.0
			a.scale = Vector2.ONE
			b.scale = Vector2.ONE)


## El hexagono de atributos se va llenando punto a punto.
func _art_attrs() -> void:
	var c0 := Vector2(220, 166)
	_glow(c0, 420, Color(0.6, 0.5, 1.0, 0.35))
	var web := Control.new()
	web.position = c0
	art.add_child(web)
	var vals := [0.45, 0.35, 0.3, 0.4, 0.25, 0.35]
	var main := Data.POINT_ORDER.find(Data.main_attr(Save.hero))
	var ics: Array = []
	for i in range(6):
		ics.append(_img(UI.tex(Data.ATTRS[Data.POINT_ORDER[i]].icon), c0 + Vector2.UP.rotated(TAU * i / 6.0) * 126.0, Vector2(62, 62)))
	web.draw.connect(func():
		for k in [1.0, 0.66, 0.33]:
			var ring := PackedVector2Array()
			for i in range(7):
				ring.append(Vector2.UP.rotated(TAU * i / 6.0) * 88.0 * k)
			web.draw_polyline(ring, Color(0.7, 0.72, 1.0, 0.35), 2.0, true)
		var p := PackedVector2Array()
		for i in range(6):
			p.append(Vector2.UP.rotated(TAU * i / 6.0) * 88.0 * vals[i])
		web.draw_colored_polygon(p, Color(1.0, 0.8, 0.3, 0.45))
		p.append(p[0])
		web.draw_polyline(p, Color("#ffd84a"), 3.5, true))
	var plus := _txt("+1", Vector2.ZERO, 30, Color("#8dff8d"))
	anim.append(func():
		var u := fmod(t, 1.3) / 1.3
		var n := int(t / 1.3) % 5
		vals[main] = 0.35 + 0.12 * (n + smoothstep(0.35, 0.6, u))
		web.queue_redraw()
		var at_i := c0 + Vector2.UP.rotated(TAU * main / 6.0) * 126.0
		plus.position = at_i + Vector2(0, -20 - 34.0 * u) - plus.size / 2.0
		plus.modulate.a = 1.0 - u
		ics[main].scale = Vector2.ONE * (1.0 + 0.22 * sin(minf(1.0, u * 2.2) * PI)))


## Que atributo da el daño a cada clase.
func _art_main() -> void:
	var rows := [["str", ["h_knight", "h_barbarian"]], ["agi", ["h_rogue", "h_ranger"]], ["int", ["h_mage", "h_necro"]]]
	for i in range(3):
		var y := 60.0 + 105.0 * i
		var a: Dictionary = Data.ATTRS[rows[i][0]]
		_glow(Vector2(72, y), 150, Color(a.color, 0.5))
		_img(UI.tex(a.icon), Vector2(72, y - 8), Vector2(74, 74))
		_txt(a.name, Vector2(72, y + 38), 16, a.color.lightened(0.3))
		_txt("=", Vector2(150, y - 4), 34, Color("#ffd84a"))
		var who: Array = rows[i][1]
		for k in range(who.size()):
			var h := _img(UI.tex(who[k]), Vector2(218 + 108 * k, y - 4), Vector2(92, 92))
			anim.append(func(): h.scale = Vector2.ONE * (1.0 + 0.04 * sin(t * 3.0 + i + k)))


## El heroe desafia al guardian y sube de rango.
func _art_ascend() -> void:
	_glow(Vector2(220, 150), 420, Color(1.0, 0.7, 0.3, 0.35))
	var hero := _img(UI.tex("h_" + Save.hero), Vector2(96, 150), Vector2(124, 124))
	var boss := _img(UI.tex("u_skull"), Vector2(344, 150), Vector2(124, 124))
	var coin := _img(UI.tex("coin"), Vector2(220, 58), Vector2(58, 58))
	var crown := _img(UI.tex("u_crown"), Vector2(96, 60), Vector2(82, 82))
	var vs := _txt("VS", Vector2(220, 150), 40, Color("#ff8a5a"))
	var stars := Control.new()
	art.add_child(stars)
	stars.draw.connect(func():
		for i in range(5):
			var c := Vector2(108 + 56 * i, 276)
			var on: bool = i <= int(t / 3.4) % 5
			stars.draw_circle(c, 21.0, UI.OUTLINE)
			stars.draw_circle(c, 17.0, Color("#ffc93a") if on else Color("#3b3f62")))
	for i in range(5):
		_txt(Data.ROMAN[i + 1], Vector2(108 + 56 * i, 275), 16)
	anim.append(func():
		var u := fmod(t, 3.4)
		var hit := smoothstep(1.0, 1.25, u) * (1.0 - smoothstep(1.3, 1.6, u))
		hero.position.x = 96.0 + 130.0 * hit - 62.0
		boss.rotation = 0.5 * smoothstep(1.2, 1.5, u) * (1.0 - smoothstep(3.1, 3.4, u))
		boss.modulate.a = 1.0 - 0.85 * smoothstep(1.3, 1.7, u) * (1.0 - smoothstep(3.1, 3.4, u))
		vs.modulate.a = 1.0 - smoothstep(0.9, 1.1, u)
		coin.position.y = 29.0 + sin(t * 4.0) * 5.0
		var s := smoothstep(1.7, 2.0, u) * (1.0 - smoothstep(3.1, 3.4, u))
		crown.scale = Vector2.ONE * (s + 0.3 * sin(s * PI))
		crown.visible = s > 0.01
		stars.queue_redraw())


func _art_recipes() -> void:
	var ids: Array = Data.SKILL_POOL.get(Save.hero, []).filter(func(k): return Data.EVOLVE.has(k))
	var step := 318.0 / ids.size()
	var s := minf(54.0, step - 8.0)
	for i in range(ids.size()):
		var e: Dictionary = Data.EVOLVE[ids[i]]
		var y := 6.0 + step * (i + 0.5)
		_slot(ids[i], 5, Vector2(46, y), s)
		_txt("+", Vector2(86, y - 2), 24, Color("#ffd84a"))
		_slot(e.with, 1, Vector2(126, y), s)
		_txt("=", Vector2(166, y - 2), 24, Color("#ffd84a"))
		_slot(ids[i], Data.EVOLVED, Vector2(207, y), s + 3.0)
		var l := UI.label(e.name, 17, Color("#ffe27a"), 5)
		l.position = Vector2(244, y - 23)
		art.add_child(l)
		var l2 := UI.label("con " + Data.SKILLS[e.with].name, 14, Color("#c9d6ff"), 4)
		l2.position = Vector2(244, y)
		art.add_child(l2)


func _art_fuse() -> void:
	var c0 := Vector2(220, 170)
	var gl := _glow(c0, 330, Color(0.4, 0.7, 1.0, 0.0))
	var small: Array = []
	for i in range(3):
		var it := UI.item_slot({"type": "casco", "r": 0, "lvl": 1}, 74.0, false)
		it.pivot_offset = Vector2(37, 37)
		art.add_child(it)
		small.append(it)
	var big := UI.item_slot({"type": "casco", "r": 1, "lvl": 1}, 128.0, false)
	big.pivot_offset = Vector2(64, 64)
	big.position = c0 - Vector2(64, 64)
	art.add_child(big)
	anim.append(func():
		var u := fmod(t, 3.6)
		var j := smoothstep(0.9, 1.5, u)
		var s := smoothstep(1.4, 1.7, u) * (1.0 - smoothstep(3.3, 3.6, u))
		for i in range(3):
			var d := Vector2.UP.rotated(TAU * i / 3.0 + j * 2.2) * 112.0 * (1.0 - j)
			small[i].position = c0 + d - Vector2(37, 37)
			small[i].modulate.a = 1.0 - smoothstep(1.35, 1.5, u)
		big.scale = Vector2.ONE * (s + 0.2 * sin(s * PI))
		big.modulate.a = s
		gl.modulate.a = 0.8 * s)


func _art_isles() -> void:
	var spots := [Vector2(112, 238), Vector2(322, 190), Vector2(128, 82)]
	var isl: Array = []
	var line := Control.new()
	line.draw.connect(func():
		for i in range(2):
			for k in range(1, 10):
				var p: Vector2 = spots[i].lerp(spots[i + 1], k / 10.0)
				line.draw_circle(p, 6.0, UI.OUTLINE)
				line.draw_circle(p, 4.2, Color("#ffd35a")))
	art.add_child(line)
	for i in [2, 1, 0]:
		isl.append([_img(UI.ui("isle_" + Data.CHAPTERS[i].id), spots[i], Vector2(190, 178)), i])
	anim.append(func():
		for q in isl:
			q[0].position.y = spots[q[1]].y - 89.0 + sin(t * 1.4 + q[1] * 1.6) * 5.0)


func _art_daily() -> void:
	_glow(Vector2(220, 165), 420, Color(1.0, 0.7, 0.4, 0.4))
	var tops: Array = []
	for i in range(3):
		tops.append(_img(UI.tex(["u_quest", "u_gift", "u_trophy"][i]), Vector2(90 + 130 * i, 82), Vector2(96, 96)))
	var c0 := Vector2(220, 226)
	var egg := _img(UI.tex("u_egg"), c0, Vector2(150, 150))
	egg.pivot_offset = Vector2(75, 140)
	var pets: Array = []
	for id in ["raptor", "toro", "rex"]:
		pets.append(_img(UI.ui("pet_" + id), c0, Vector2(166, 166)))
	anim.append(func():
		var u := fmod(t, 2.6)
		var k := int(t / 2.6) % 3
		for i in range(3):
			tops[i].position.y = 34.0 + sin(t * 2.0 + i) * 5.0
			var s := smoothstep(1.1, 1.35, u) if i == k else 0.0
			pets[i].scale = Vector2.ONE * (s + 0.2 * sin(s * PI))
			pets[i].visible = s > 0.0
		egg.visible = u < 1.15
		egg.rotation = sin(u * 26.0) * 0.12 * smoothstep(0.3, 1.0, u))
