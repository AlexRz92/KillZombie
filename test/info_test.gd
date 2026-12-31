extends "res://scripts/game.gd"
## Tocar un poder abre su ficha y pausa; arrastrar desde la barra sigue siendo el joystick.
var bad := 0
func ck(n: String, c: bool) -> void:
	if not c:
		bad += 1
		print("MAL ", n)
func touch(p: Vector2, down: bool, i := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p; e.pressed = down; e.index = i
	get_viewport().push_input(e, true)
func press(p: Vector2, i := 0) -> void:
	touch(p, true, i); await get_tree().process_frame; touch(p, false, i); await get_tree().process_frame; await get_tree().process_frame
func shut() -> void:
	OS.delay_msec(200)
	info.closed.emit()
	await get_tree().process_frame
func _ready() -> void:
	Save.tips = {"intro": true, "evolve": true}
	super._ready()
	skills = {"slash": 2, "guardian": 5, "heart": 1, "boots": 2}
	_refresh_skills()
	for i in range(8): await get_tree().process_frame
	var at: Array = skill_row.get_children().map(func(s): return s.get_global_rect().get_center())
	await press(at[1])
	ck("abre", info != null and state == "info" and info.id == "guardian" and joy_finger == -1)
	var t0 := time
	for i in range(10): await get_tree().process_frame
	ck("pausa", time == t0)
	await shut()
	ck("cierra", info == null and state == "play")
	touch(at[1], true)
	var d := InputEventScreenDrag.new()
	d.position = at[1] + Vector2(60, 0); d.index = 0
	get_viewport().push_input(d, true)
	ck("arrastrar mueve", joy_vec.x > 0.5)
	touch(d.position, false)
	ck("arrastrar no abre", info == null and joy_finger == -1)
	touch(Vector2(270, 500), true, 0)
	await press(at[0], 1)
	ck("con otro dedo", info != null and info.id == "slash" and joy_finger == -1)
	await shut()
	_show_levelup()
	for i in range(4): await get_tree().process_frame
	await press(at[2])
	ck("al subir de nivel", info != null and state == "levelup")
	await shut()
	ck("vuelve a las cartas", state == "levelup" and overlay != null)
	_close_overlay(); state = "play"
	_show_pause()
	for i in range(4): await get_tree().process_frame
	await press(pause_grid.get_child(3).get_global_rect().get_center())
	ck("en pausa", info != null and info.id == "boots" and state == "pause")
	await shut()
	ck("sigue en pausa", state == "pause")
	print("INFO bad=", bad)
	get_tree().quit()
