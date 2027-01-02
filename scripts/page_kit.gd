extends Control
## Base de las pantallas completas del menu (misiones, mascotas): fondo, titulo, flecha para volver,
## avisos rojos y ventana de premio.

signal closed

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")

var body: VBoxContainer
var gold_l: Label
var pop: Control
var view: SubViewportContainer      # pedestal 3D (ver _stage)
var vp: SubViewport
var spin: Node3D


func page(title: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := TextureRect.new()
	bg.texture = UI.ui("bg_menu")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	body = UI.vbox(10)
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 14
	body.offset_right = -14
	body.offset_top = 12 + UI.safe_top(self)
	body.offset_bottom = -14
	add_child(body)
	var h := UI.hbox(8)
	body.add_child(h)
	var back := UI.button("", "dark", 20, Vector2(64, 58))
	var ar := UI.ui_image("ui_arrow", Vector2(30, 30))
	ar.flip_h = true
	ar.position = Vector2(17, 11)
	back.add_child(ar)
	back.pressed.connect(func(): closed.emit())
	h.add_child(back)
	var t := UI.label(title, 30, Color("#ffd84a"), 8)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(t)
	var g := UI.hbox(4)
	g.custom_minimum_size = Vector2(100, 0)
	g.alignment = BoxContainer.ALIGNMENT_END
	g.add_child(UI.icon("coin", 28))
	gold_l = UI.label(UI.fmt_num(Save.gold), 20, Color("#ffd84a"), 5)
	gold_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	g.add_child(gold_l)
	h.add_child(g)


func refresh_gold() -> void:
	gold_l.text = UI.fmt_num(Save.gold)


static func clear(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


## Icono de los juegos de iconos o de los retratos.
static func pic(name: String, size: float) -> TextureRect:
	if name.begins_with("pet_"):
		return UI.ui_image(name, Vector2(size, size))
	return UI.icon(name, int(size))


static func framed(name: String, size: float, frame := 2) -> Control:
	var h := Control.new()
	h.custom_minimum_size = Vector2(size, size)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fr := UI.ui_image("ui_slot_%d" % frame, Vector2(size, size))
	fr.set_anchors_preset(Control.PRESET_FULL_RECT)
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	h.add_child(fr)
	var ic := pic(name, 0)
	ic.position = Vector2.ONE * size * 0.09
	ic.size = Vector2.ONE * size * 0.82
	h.add_child(ic)
	return h


## Globo rojo con un numero, para lo que se puede cobrar.
static func dot(n: int, size := 28.0) -> Control:
	var c := Control.new()
	c.size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = n > 0
	c.draw.connect(func():
		var m := Vector2(size, size) / 2.0
		c.draw_circle(m, size * 0.5, UI.OUTLINE)
		c.draw_circle(m, size * 0.4, Color("#f0364a")))
	var l := UI.label(str(n), int(size * 0.55), Color.WHITE, 4)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c


static func progress(v: int, top: int, kind := "green", h := 22) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := UI.bar(kind, h)
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.max_value = top
	b.value = mini(v, top)
	c.add_child(b)
	var l := UI.label("%s / %s" % [UI.fmt_num(mini(v, top)), UI.fmt_num(top)], int(h * 0.62), Color.WHITE, 4)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c


## Lo que da un premio, en iconos con su cantidad.
static func reward_row(r: Dictionary, size := 30.0) -> HBoxContainer:
	var h := UI.hbox(5)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if int(r.get("gold", 0)) > 0:
		h.add_child(UI.icon("coin", int(size)))
		h.add_child(_amount(UI.fmt_num(int(r.gold)), size, Color("#ffd84a")))
	if r.has("chest"):
		h.add_child(UI.icon({"wood": "chest_1", "silver": "chest_2", "gold": "chest_3"}[r.chest], int(size * 1.15)))
	if int(r.get("eggs", 0)) > 0:
		h.add_child(UI.icon("u_egg", int(size * 1.05)))
		if int(r.eggs) > 1:
			h.add_child(_amount("x%d" % int(r.eggs), size, Color("#bfe8ff")))
	return h


static func _amount(s: String, size: float, col: Color) -> Label:
	var l := UI.label(s, int(size * 0.62), col, 4)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Ventana de premio: resplandor, lo ganado y a seguir.
func show_reward(r: Dictionary, title := "¡PREMIO!") -> void:
	if r.is_empty():
		return
	refresh_gold()
	close_pop()
	pop = Control.new()
	pop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(pop)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.01, 0.08, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pop.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pop.add_child(cc)
	var v := UI.vbox(18)
	v.custom_minimum_size = Vector2(440, 0)
	cc.add_child(v)
	var t := UI.label(title, 42, Color("#ffd84a"), 10)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var row := UI.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var cells: Array = []
	if int(r.get("gold", 0)) > 0:
		cells.append([framed("coin", 124.0, 3), "+" + UI.fmt_num(int(r.gold)), Color("#ffd84a")])
	if int(r.get("eggs", 0)) > 0:
		cells.append([framed("u_egg", 124.0, 1), "Huevo x%d" % int(r.eggs), Color("#bfe8ff")])
	if r.has("item"):
		cells.append([UI.item_slot(r.item, 124.0, false), Data.item_name(r.item), UI.RARITY_COL[r.item.r]])
	for i in range(cells.size()):
		var c := UI.vbox(4)
		c.add_child(cells[i][0])
		var l := UI.label(cells[i][1], 19, cells[i][2], 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(l)
		row.add_child(c)
		UI.pop.call_deferred(cells[i][0], 0.1 + 0.12 * i)
	Sfx.play("legend" if r.has("item") and r.item.r == 3 else "chest")
	var ok := UI.button("¡GENIAL!", "green", 30, Vector2(0, 76))
	ok.pressed.connect(close_pop)
	v.add_child(ok)


func close_pop() -> void:
	if pop != null and is_instance_valid(pop):
		pop.queue_free()
	pop = null


## Boton atras del telefono: cierra la ventana abierta. Devuelve false si no habia ninguna.
func back() -> bool:
	if pop != null and is_instance_valid(pop):
		close_pop()
		return true
	return false


## Pedestal 3D con camara y luces; el modelo se cuelga de spin.
func _stage(tall := 236.0, eye := Vector3(0, 1.75, 5.2), look := 0.62) -> void:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, tall)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_stretch_ratio = 1.4
	body.add_child(holder)
	view = SubViewportContainer.new()
	view.stretch = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(view)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	view.add_child(vp)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c8d0ff")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 34, 0)
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	vp.add_child(sun)
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.25
	cm.bottom_radius = 1.38
	cm.height = 0.24
	cm.radial_segments = 36
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("#2b2142")
	bm.roughness = 0.5
	cm.material = bm
	base.mesh = cm
	base.position.y = -0.12
	vp.add_child(base)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.2
	tm.outer_radius = 1.29
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color("#ffc93a")
	rm.emission_enabled = true
	rm.emission = Color("#ff9a20")
	tm.material = rm
	ring.mesh = tm
	vp.add_child(ring)
	spin = Node3D.new()
	vp.add_child(spin)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.transform = Transform3D(Basis(), eye).looking_at(Vector3(0, look, 0))
	vp.add_child(cam)
