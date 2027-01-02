extends Node
## Mide la pantalla de carga paso a paso para probar el juego con otra version de Godot.

func _ready() -> void:
	var ld: Node = load("res://scenes/loading.tscn").instantiate()
	add_child(ld)
	var end := [false]
	ld.finished.connect(func(): end[0] = true)
	var last := ""
	var n := 0
	while not end[0]:
		await get_tree().process_frame
		n += 1
		if is_instance_valid(ld) and (ld.status.text != last or n % 200 == 0):
			last = ld.status.text
			printerr("captura: ", Time.get_ticks_msec(), " ms cuadro ", n, " ", last, " ", snappedf(ld.target, 0.001))
	printerr("captura: carga terminada ", Time.get_ticks_msec())
	get_tree().quit()
