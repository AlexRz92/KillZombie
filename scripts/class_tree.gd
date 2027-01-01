extends Control
## Arbol de clases: el Aventurero arriba y una rama de cinco rangos por clase.
## Solo dibuja y avisa que nodo se toco; el detalle lo arma menu.gd.

signal picked(id: String, rank: int)

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")

const NODE := 62.0
const ROOT_Y := 36.0
const BUS_Y := 78.0
const FIRST_Y := 136.0
const GOLD := Color("#e9c46a")
const DIM := Color("#3b3f62")
## Icono del poder de cada rango (el rango I muestra el retrato de la clase).
const ICONS := {
	"knight": ["h_knight", "s_slash", "s_shield", "s_barrier", "i_sword"],
	"barbarian": ["h_barbarian", "s_fury", "i_axe", "s_fire", "s_dragon"],
	"rogue": ["h_rogue", "s_kunai", "s_poison", "s_guardian", "s_slash"],
	"mage": ["h_mage", "s_bolt", "s_dragon", "s_frost", "s_meteor"],
	"necro": ["h_necro", "p_legion", "p_bones", "p_drain", "p_reaper"],
	"ranger": ["h_ranger", "s_arrows", "i_grenade", "i_turret", "e_arrows"],
}

var row := 104.0         # separacion entre rangos; se estira en pantallas altas
var sel_id := ""
var sel_rank := 1
var _t := 0.0


func height() -> float:
	return FIRST_Y + row * (Data.MAX_RANK - 1) + 62.0


func setup(id: String, rank: int, width: float, avail: float) -> void:
	row = clampf((avail - FIRST_Y - 62.0) / (Data.MAX_RANK - 1), 94.0, 134.0)
	sel_id = id
	sel_rank = rank
	custom_minimum_size = Vector2(width, height())
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	_add_node(Data.NOVICE, 0, Vector2(width / 2.0, ROOT_Y), "h_novato")
	for i in range(Data.CLASS_ORDER.size()):
		var cid: String = Data.CLASS_ORDER[i]
		var x := _col_x(i, width)
		var head := UI.label(Data.HEROES[cid].name.to_upper(), 12, Data.HEROES[cid].color.lightened(0.45), 5)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.position = Vector2(x - 52, BUS_Y + 8)
		head.size = Vector2(104, 20)
		add_child(head)
		for r in range(1, Data.MAX_RANK + 1):
			_add_node(cid, r, Vector2(x, _row_y(r)), ICONS[cid][r - 1])


func _col_x(i: int, width: float) -> float:
	return width / Data.CLASS_ORDER.size() * (i + 0.5)


func _row_y(r: int) -> float:
	return FIRST_Y + row * (r - 1)


func _owned(id: String, r: int) -> bool:
	return id == Data.NOVICE or (Save.ranks.has(id) and r <= Save.rank_of(id))


func _current(id: String, r: int) -> bool:
	if Save.hero == Data.NOVICE:
		return id == Data.NOVICE
	return id == Save.hero and r == Save.rank_of(id)


func _add_node(id: String, r: int, c: Vector2, icon_name: String) -> void:
	var b := UI.tap_area()
	b.position = c - Vector2(NODE, NODE) / 2.0
	b.size = Vector2(NODE, NODE)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var owned := _owned(id, r)
	var next := r > 0 and r == Save.trial_rank(id)
	var cur := _current(id, r)
	var sel := id == sel_id and (r == sel_rank or id == Data.NOVICE)
	var accent: Color = GOLD if id == Data.NOVICE else Data.HEROES[id].color
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func():
		var m := Vector2(NODE, NODE) / 2.0
		var rad := NODE / 2.0
		face.draw_circle(m + Vector2(0, 4), rad, Color(0, 0, 0, 0.4))
		if sel:
			face.draw_circle(m, rad + 7.0, Color(1, 1, 1, 0.95))
			face.draw_circle(m, rad + 4.0, Color("#14162c"))
		var ring: Color = GOLD if owned else (accent.lightened(0.25) if next else DIM)
		face.draw_circle(m, rad, Color("#0c0d1c"))
		face.draw_circle(m, rad - 2.0, ring)
		face.draw_circle(m, rad - 6.0, Color("#0c0d1c"))
		var fill: Color = accent.darkened(0.45) if owned or next else Color("#1c1e36")
		face.draw_circle(m, rad - 8.0, fill)
		face.draw_circle(m - Vector2(0, 5), rad - 15.0, Color(1, 1, 1, 0.07)))
	b.add_child(face)
	var ic := UI.icon(icon_name, int(NODE))
	# primero el minimo a cero: si no, el tamaño se queda en NODE y el icono sale corrido
	ic.custom_minimum_size = Vector2.ZERO
	# los retratos vienen apoyados abajo del encuadre: se suben un poco para quedar al centro
	var inset := 6.0 if icon_name.begins_with("h_") else 11.0
	var lift := 3.0 if icon_name.begins_with("h_") else 0.0
	ic.position = Vector2(inset, inset - lift)
	ic.size = Vector2.ONE * (NODE - inset * 2.0)
	if not owned:
		ic.modulate = Color(0.85, 0.85, 0.9) if next else Color(0.52, 0.52, 0.68)
	b.add_child(ic)
	if not owned and not next:
		var lk := UI.ui_image("ui_lock", Vector2.ZERO)
		lk.position = Vector2(NODE - 25, NODE - 25)
		lk.size = Vector2(24, 24)
		b.add_child(lk)
	elif cur:
		var ck := UI.ui_image("ui_check", Vector2.ZERO)
		ck.position = Vector2(NODE - 26, NODE - 27)
		ck.size = Vector2(28, 28)
		b.add_child(ck)
	var nid := id
	var nr := r
	b.pressed.connect(func():
		Sfx.play("click")
		picked.emit(nid, nr))
	add_child(b)
	if next:
		# el siguiente rango late para que se vea a donde toca ir
		b.pivot_offset = Vector2(NODE, NODE) / 2.0
		var tw := b.create_tween().set_loops()
		tw.tween_property(b, "scale", Vector2.ONE * 1.07, 0.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(b, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	var txt := "Aventurero" if id == Data.NOVICE else Data.title(id, r)
	var col := Color.WHITE if owned else (GOLD.lightened(0.3) if next else Color("#8b8fb4"))
	var l := UI.label(txt, 12, col, 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.label_settings.line_spacing = -2
	if id == Data.NOVICE:
		l.position = Vector2(c.x + NODE / 2.0 + 10, c.y - 10)
		l.size = Vector2(130, 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.label_settings.font_size = 16
	else:
		l.position = Vector2(c.x - 51, c.y + NODE / 2.0 + 3)
		l.size = Vector2(102, 30)
	add_child(l)


func _line(a: Vector2, b: Vector2, on: bool) -> void:
	if on:
		draw_line(a, b, Color(GOLD, 0.22), 14.0, true)
		draw_line(a, b, GOLD, 5.0, true)
	else:
		draw_line(a, b, Color("#0c0d1c"), 8.0, true)
		draw_line(a, b, DIM, 4.0, true)


func _draw() -> void:
	var w := custom_minimum_size.x
	var n := Data.CLASS_ORDER.size()
	var root := Vector2(w / 2.0, ROOT_Y)
	# primero las apagadas, para que la rama ganada quede encima
	for pass_on in [false, true]:
		for i in range(n):
			var cid: String = Data.CLASS_ORDER[i]
			var x := _col_x(i, w)
			var on := Save.ranks.has(cid)
			if on == pass_on:
				_line(root, Vector2(root.x, BUS_Y), on)
				_line(Vector2(root.x, BUS_Y), Vector2(x, BUS_Y), on)
				_line(Vector2(x, BUS_Y), Vector2(x, _row_y(1)), on)
			for r in range(2, Data.MAX_RANK + 1):
				var lit := _owned(cid, r)
				if lit == pass_on:
					_line(Vector2(x, _row_y(r - 1)), Vector2(x, _row_y(r)), lit)
