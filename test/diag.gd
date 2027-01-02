extends Node
## Diagnostico de dibujo para probar el juego con otra version de Godot.

func _ready() -> void:
	RenderingServer.frame_post_draw.connect(func(): drawn += 1)
	for i in range(3):
		await get_tree().process_frame
	print("captura: ventana visible=", DisplayServer.window_can_draw(), " dibujados=", drawn)
	var g: Node = load("res://scenes/menu.tscn").instantiate()
	add_child(g)
	print("captura: menu creado ", Time.get_ticks_msec())
	for i in range(5):
		await get_tree().process_frame
		print("captura: cuadro ", i, " ms=", Time.get_ticks_msec(), " dibujados=", drawn)
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/diag.png")
	get_tree().quit()

var drawn := 0
