extends "res://scripts/game.gd"
## La leccion de evoluciones aparece una sola vez y devuelve la partida al cerrarla.
func _ready() -> void:
	Save.tips = {}
	super._ready()
	skills = {"slash": 1, "fire": 4, "bolt": 4}
	_pick("fire")
	var ok1: bool = state == "lesson" and overlay != null and Save.tips.has("evolve")
	overlay.get_child(overlay.get_child_count() - 1).next.pressed.emit()
	var ok2: bool = state == "play" and overlay == null
	_pick("bolt")
	print("LECCION bad=", int(not ok1) + int(not ok2) + int(state != "play"))
	get_tree().quit()
