extends Node
## Genera los iconos de armas (assets/sprites/gear/w_<arma>_<rareza>.png) a partir de los modelos.
## BAKE_DIR = carpeta de salida. Necesita pantalla (xvfb sirve).
const Data = preload("res://scripts/data.gd")

func _ready() -> void:
	for w in Data.WEAPON_LOOK:
		for r in range(4):
			await _bake(w, r, Data.WEAPON_LOOK[w][r])
	get_tree().quit()


func _bake(w: String, r: int, look: Array) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(192, 192)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.88, 1.0)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -32, 0)
	key.light_energy = 1.3
	vp.add_child(key)
	var root := Node3D.new()
	vp.add_child(root)
	var path: String = look[0]
	var pair := w in ["dagas", "garras"] or (w == "arco" and r == 1)
	for s in ([-1.0, 1.0] if pair else [1.0]):
		var n: Node3D = Models.prop(path if s > 0.0 else path.replace("_right", "_left"), false, look[2] if look.size() > 2 else Color.WHITE)
		var h := Node3D.new()
		root.add_child(h)
		h.add_child(n)
		if w == "garras":
			# cada modelo se agarra distinto: nudilleras de canto, garras en aspa y puños de frente
			if path.contains("_A"):
				n.rotation_degrees = Vector3(0, 0, 90)
				h.rotation_degrees = Vector3(0, 90, 0)
				h.position = Vector3(0, 0.13 * s, 0)
			elif path.contains("_B"):
				h.scale = Vector3(-s, 1, 1)
				h.rotation_degrees = Vector3(90, 0, 0)
				n.rotation_degrees = Vector3(0, 52, 0)
				h.position = Vector3(0.02 * s, 0.1, 0)
			else:
				h.position = Vector3(0.3 * s, 0, 0)
		elif w in ["arco", "ballesta"]:
			n.rotation.y = PI / 2.0
			if pair:
				h.scale = Vector3(s, 1, 1)
				h.rotation_degrees = Vector3(0, 0, 30.0 * s)
				h.position = Vector3(0.16 * s, 0, 0.2 * s)
			else:
				h.rotation_degrees = Vector3(0, -14, 26)
		else:
			# el filo de las hachas de una hoja mira hacia arriba a la izquierda
			h.rotation_degrees = Vector3(0, 0, -38.0 if not pair else 34.0 * s)
			if pair:
				h.position = Vector3(-0.18 * s, 0, 0.12 * s)
	await get_tree().process_frame
	# encuadre por los vertices: la caja de un arma en diagonal deja demasiado aire
	var lo := Vector2(1e9, 1e9)
	var hi := -lo
	for mi in Models.meshes(root):
		for i in range(mi.mesh.get_surface_count()):
			for v in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var q: Vector3 = mi.global_transform * v
				lo = lo.min(Vector2(q.x, q.y))
				hi = hi.max(Vector2(q.x, q.y))
	var mid := (lo + hi) * 0.5
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(hi.x - lo.x, hi.y - lo.y) * 1.05
	cam.position = Vector3(mid.x, mid.y, 8)
	vp.add_child(cam)
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("%s/w_%s_%d.png" % [OS.get_environment("BAKE_DIR"), w, r])
	vp.queue_free()
