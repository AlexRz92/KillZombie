extends Node
const Data = preload("res://scripts/data.gd")
var bad := 0

func wait(n := 8) -> void:
	for i in n:
		await get_tree().process_frame

func tap(c: Control) -> void:
	var p: Vector2 = get_viewport().get_final_transform() * c.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = p
		e.pressed = down
		Input.parse_input_event(e)
		await wait()

func check(n: String, ok: bool) -> void:
	print(("OK   " if ok else "FAIL ") + n)
	if not ok:
		bad += 1

func button(root: Node, prefix: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		if n.text.begins_with(prefix) and n.is_visible_in_tree():
			return n
	return null

func _ready() -> void:
	Save.reset_defaults()
	Save.hero = "knight"
	Save.ranks = {"knight": 2}
	Save.gold = 100
	Save.items = [{"type": "espada", "r": 1, "lvl": 1}, {"type": "casco", "r": 0, "lvl": 1}, {"type": "botas", "r": 3, "lvl": 2},
		{"type": "anillo", "r": 0, "lvl": 3}, {"type": "armadura", "r": 0, "lvl": 1}]
	Save.equipped = {"arma": 0, "casco": -1, "armadura": -1, "guantes": -1, "botas": -1, "anillo": -1}
	var m = load("res://scenes/menu.tscn").instantiate()
	add_child(m)
	await wait(30)
	m._goto("gear")
	await wait(20)
	await tap(button(m, "VENDER"))
	check("entra en modo vender", m.sell_mode)
	await tap(button(m, "Común"))
	check("filtro comun", m.bag_filter == 0 and m._bag_order().size() == 3)
	await tap(button(m, "MARCAR: COM"))
	check("marca los 3 comunes", m.sell_sel.size() == 3)
	var expect: int = m._sell_total()
	await tap(button(m, "VENDER (3)"))
	await tap(button(m.overlay, "VENDER  +"))
	check("vende y suma oro", Save.gold == 100 + expect and Save.items.size() == 2)
	check("conserva lo equipado y lo legendario", Save.equipped_item("arma").type == "espada" and Save.items.any(func(i): return i.r == 3))
	Save.gold = 5000
	for i in range(3): Save.items.append({"type": "casco", "r": 0, "lvl": 1})
	m._goto("gear")
	await wait(20)
	await tap(button(m, "FUSIONAR TODO"))
	await wait(30)
	await tap(button(m.overlay, "FUSIONAR  "))
	await wait(40)
	check("fusiona con el dedo", Save.gold == 4700 and Save.items.any(func(i): return i.type == "casco" and i.r == 1) and Save.items.size() == 3)
	await tap(button(m.overlay, "¡GENIAL!"))
	check("cierra la celebracion", m.overlay == null)
	Save.tips["attrs"] = true
	Save.tips["ascend"] = true      # la leccion de la primera vez taparia el arbol
	m._popup_ascension("knight")
	await wait(20)
	var tree = m.tree_scroll.get_child(0)
	var target: Button = null
	var want := Vector2(tree._col_x(3, tree.size.x), tree._row_y(2)) - Vector2(31, 31)
	for n in tree.get_children():
		if n is Button and n.position.distance_to(want) < 2.0:
			target = n
	await tap(target)
	await wait(20)
	var labels := ""
	for l in m.overlay.find_children("*", "Label", true, false):
		labels += l.text + "|"
	check("tocar un nodo muestra su detalle", labels.contains("Hechicero II") and labels.contains("Mago"))
	print("UI bad=", bad)
	get_tree().quit()
