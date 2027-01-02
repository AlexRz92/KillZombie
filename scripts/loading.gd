extends Control
## Pantalla de carga: barra de progreso y precarga de modelos e iconos.

const UI = preload("res://scripts/ui.gd")
const Warmup = preload("res://scripts/warmup.gd")

signal finished
const TIPS := [
	"Cada 4 oleadas aparece un jefe con ataques especiales.",
	"Sube de nivel a tu héroe para ganar puntos de estadísticas.",
	"Mejora tu equipo: a nivel 5, 10, 20 y 30 gana efectos nuevos.",
	"Los cofres de plata y oro garantizan premios mayores.",
	"Puedes llevar hasta 6 poderes de ataque y 6 pasivas.",
	"Los rojos en el suelo avisan dónde golpeará el jefe.",
	"Junta 5 piezas iguales y fusiónalas en una de mejor rareza.",
	"Una legendaria repetida le da una estrella a la que usas.",
	"Vence las 20 oleadas para desbloquear mayor dificultad.",
]

var bar: ProgressBar
var status: Label
var shown := 0.0
var target := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = UI.ui("bg_menu")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var em := CPUParticles2D.new()
	em.amount = 30
	em.lifetime = 6.0
	em.preprocess = 6.0
	em.texture = load("res://assets/sprites/fx_glow.png")
	em.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	em.emission_rect_extents = Vector2(300, 10)
	em.position = Vector2(270, 980)
	em.direction = Vector2(0, -1)
	em.spread = 14.0
	em.gravity = Vector2.ZERO
	em.initial_velocity_min = 50.0
	em.initial_velocity_max = 110.0
	em.scale_amount_min = 0.1
	em.scale_amount_max = 0.4
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.7, 0.3, 0.0))
	gr.add_point(0.3, Color(1.0, 0.75, 0.35, 0.8))
	gr.set_color(gr.get_point_count() - 1, Color(0.8, 0.4, 1.0, 0.0))
	em.color_ramp = gr
	add_child(em)
	# heroes y nombre del juego: la misma imagen del arranque, para que no se note el salto
	var hero := UI.ui_image("heroes", Vector2.ZERO)
	hero.set_anchors_preset(Control.PRESET_FULL_RECT)
	hero.anchor_top = 0.2
	hero.anchor_bottom = 0.52
	hero.offset_left = 24
	hero.offset_right = -24
	add_child(hero)
	var logo := UI.ui_image("logo", Vector2.ZERO)
	logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo.anchor_top = 0.46
	logo.anchor_bottom = 0.72
	logo.offset_left = 60
	logo.offset_right = -60
	add_child(logo)
	var bottom := UI.vbox(10)
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 50
	bottom.offset_right = -50
	bottom.offset_top = -210
	bottom.offset_bottom = -60
	add_child(bottom)
	var tip := UI.label(TIPS[randi() % TIPS.size()], 18, Color("#e8dcff"), 4)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD
	bottom.add_child(tip)
	bar = UI.bar("gold", 34)
	bottom.add_child(bar)
	status = UI.label("Cargando...", 20, Color.WHITE, 5)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(status)
	_run()


func _process(delta: float) -> void:
	shown = move_toward(shown, target, delta * 0.9)
	if bar:
		bar.value = shown * 100.0


func _model_paths() -> Array:
	var out: Array = []
	for sub in DirAccess.get_directories_at("res://assets/models"):
		for f in DirAccess.get_files_at("res://assets/models/" + sub):
			var n: String = f.trim_suffix(".import").trim_suffix(".remap")
			if n.ends_with(".glb") or n.ends_with(".gltf"):
				var p := "res://assets/models/%s/%s" % [sub, n]
				if not out.has(p):
					out.append(p)
	return out


var keep: Array = []          # los modelos no se sueltan hasta acabar la carga


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	status.text = "Cargando personajes y escenarios..."
	var paths := _model_paths()
	var total := maxi(1, paths.size())
	if Engine.get_version_info().hex >= 0x040400:
		# desde Godot 4.4, pedir tantos modelos a la vez en hilos deja la carga bloqueada con Vulkan: se cargan
		# uno a uno, dejando pasar un cuadro cada pocos milisegundos para que la barra siga viva
		var t := Time.get_ticks_msec()
		for i in range(paths.size()):
			keep.append(load(paths[i]))
			if Time.get_ticks_msec() - t > 24:
				target = float(i) / total * 0.55
				await get_tree().process_frame
				t = Time.get_ticks_msec()
	else:
		for p in paths:
			ResourceLoader.load_threaded_request(p)
		while true:
			var n := 0
			for p in paths:
				var st := ResourceLoader.load_threaded_get_status(p)
				if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					n += 1
			target = float(n) / total * 0.55
			if n >= paths.size():
				break
			await get_tree().process_frame
		for p in paths:
			keep.append(ResourceLoader.load_threaded_get(p))
	status.text = "Preparando animaciones..."
	target = 0.6
	await get_tree().process_frame
	Models.library("M")
	await get_tree().process_frame
	Models.library("L")
	target = 0.68
	status.text = "Creando iconos..."
	await get_tree().process_frame
	Icons.build_all()
	while not Icons.done:
		target = 0.68 + 0.14 * Icons.progress
		await get_tree().process_frame
	status.text = "Preparando poderes..."
	var w := Warmup.new()
	add_child(w)
	var busy := [true]
	(func():
		await w.run()
		busy[0] = false).call()
	while busy[0]:
		target = 0.82 + 0.17 * w.progress
		await get_tree().process_frame
	w.queue_free()
	target = 1.0
	status.text = "¡Listo!"
	while shown < 0.999 or Time.get_ticks_msec() - t0 < 1700:
		await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	await tw.finished
	finished.emit()
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
	else:
		queue_free()
