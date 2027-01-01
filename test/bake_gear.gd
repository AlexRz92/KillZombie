extends Node
## Genera los iconos de ropa (assets/sprites/gear) a partir de los modelos 3D.
## BAKE_DIR = carpeta de salida. Necesita pantalla (xvfb sirve).
const Outfit = preload("res://scripts/outfit.gd")
const SIZE := 192
# centro, radio y direccion de camara por pieza
const VIEW := {
	"casco": [Vector3(0, 1.95, 0.0), 0.92, Vector3(0.35, 0.18, 1.0)],
	"armadura": [Vector3(0, 0.84, 0.0), 0.62, Vector3(0.3, 0.22, 1.0)],
	"guantes": [Vector3(0.72, 1.12, 0.0), 0.3, Vector3(0.1, 0.35, 1.0)],
	"botas": [Vector3(0, 0.2, 0.05), 0.4, Vector3(0.5, 0.35, 1.0)],
}

func _ready() -> void:
	var dir := OS.get_environment("BAKE_DIR")
	for cls in ["novato", "knight", "barbarian", "rogue", "mage", "ranger", "necro"]:
		if OS.has_environment("BAKE_ONLY") and OS.get_environment("BAKE_ONLY") != cls:
			continue
		for slot in VIEW:
			for r in range(4):
				await _bake(cls, slot, r, dir)
	get_tree().quit()


func _bake(cls: String, slot: String, r: int, dir: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.88, 1.0)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -32, 0)
	key.light_energy = 1.25
	vp.add_child(key)
	var m: Node3D = Models.scene("chars/Knight.glb").instantiate()
	for mi in Models.meshes(m):
		mi.visible = false
	vp.add_child(m)
	var gear := {"casco": r, "armadura": r, "guantes": r, "botas": r}
	if slot == "guantes":
		_gauntlet(vp, cls, r)
	else:
		Outfit.new().dress(m.find_child("Skeleton3D", true, false), cls, gear, false, slot)
	var v: Array = VIEW[slot].duplicate()
	if slot == "guantes":
		v = [Vector3(0.02, 0.1, 0), 1.0, Vector3(0.25, 0.12, 1.0)]
	elif slot == "armadura" and r >= 2:
		v[1] = 0.68
	elif slot == "casco":
		var big := cls in ["ranger", "mage", "necro"]
		if big:
			v[0] = Vector3(0, 2.02, 0)
			v[1] = 1.12
		if cls in ["mage", "necro"] and r == 3:
			v[0] = Vector3(0, 2.15, 0)
			v[1] = 1.2
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(v[1]) * 2.0
	vp.add_child(cam)
	cam.transform = Transform3D(Basis(), v[0] + (v[2] as Vector3).normalized() * 6.0).looking_at(v[0])
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("%s/%s_%s_%d.png" % [dir, cls, slot, r])
	vp.queue_free()


## Guantelete abierto: a escala del cuerpo el puño no se reconoce, asi que el icono lleva su propio modelo.
func _gauntlet(vp: Node, cls: String, r: int) -> void:
	var o := Outfit.new()
	o.cls = cls
	var c := Outfit.colors(cls, r)
	var plate := cls in ["knight", "novato", "barbarian"]
	var hand: Array = c.metal if plate and r >= 1 else c.leather
	var cuff: Array = c.leather if r == 0 else (c.metal if plate or cls == "mage" else c.metal2)
	var dark: Array = c.metal2 if plate and r >= 1 else c.leather
	if cls in ["mage", "necro"] and r >= 1:
		hand = c.cloth
		dark = c.cloth2
	# palma
	var palm: Array = []
	for i in range(9):
		var a := PI * i / 8.0
		palm.append(Vector2(sin(a) * 0.42, -cos(a) * 0.42))
	o._lathe("x", Transform3D(Basis(), Vector3(0, 0.12, 0)), palm, hand, 20, Vector2(1.0, 0.55))
	# dedos en dos falanges con nudillera
	for i in range(4):
		var x := -0.31 + 0.205 * i
		var h: float = [0.4, 0.5, 0.48, 0.36][i]
		var lean := (i - 1.5) * 0.07
		var p0 := Vector3(x, 0.36, 0.02)
		var p1 := p0 + Vector3(lean, h * 0.55, 0.04)
		var p2 := p1 + Vector3(lean * 0.8, h * 0.6, 0.0)
		o._tube("x", [p0, p1], [0.112, 0.105], hand, 10)
		o._tube("x", [p1 - (p1 - p0) * 0.1, p2, p2 + Vector3(0, 0.05, 0), p2 + Vector3(0, 0.08, 0)], [0.1, 0.09, 0.06, 0.005], dark if r >= 1 else hand, 10)
		if r >= 1:
			o._tube("x", o._circle(Outfit._aim(p1, p1 - p0), 0.105, 14), o._same(0.02, 14), c.trim, 6, true)
	# pulgar
	o._tube("x", [Vector3(0.3, 0.0, 0.05), Vector3(0.5, 0.2, 0.1), Vector3(0.56, 0.4, 0.1), Vector3(0.57, 0.46, 0.1)], [0.13, 0.12, 0.09, 0.005], hand, 10)
	# placa del dorso
	if r >= 1:
		o._plate("x", Outfit._face(Vector3(0, 0.16, 0.2), Vector3(0, 0, 1)), [Vector2(-0.3, 0.2), Vector2(0.0, 0.26), Vector2(0.3, 0.2), Vector2(0.24, -0.16), Vector2(0, -0.27), Vector2(-0.24, -0.16)], c.trim, 0.05, 0.03)
		o._plate("x", Outfit._face(Vector3(0, 0.16, 0.225), Vector3(0, 0, 1)), [Vector2(-0.24, 0.155), Vector2(0.0, 0.205), Vector2(0.24, 0.155), Vector2(0.19, -0.13), Vector2(0, -0.21), Vector2(-0.19, -0.13)], cuff, 0.06, 0.04, 0.03)
	# puño acampanado
	o._lathe("x", Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, -0.2, 0)), [Vector2(0.33, 0), Vector2(0.36, 0.08), Vector2(0.38, 0.3), Vector2(0.52, 0.58)], cuff, 24, Vector2(1.0, 0.72))
	for q in [[-0.24, 0.355, 0.03], [-0.78, 0.52, 0.04]]:
		o._tube("x", o._circle(Transform3D(Basis(), Vector3(0, q[0], 0)), q[1], 28, Vector2(1.0, 0.72)), o._same(q[2], 28), c.trim, 8, true)
	if r >= 2:
		o._gem("x", Vector3(0, 0.17, 0.3), Vector3(0, 0, 1), 0.09, c.gem, c.trim)
		o._gem("x", Vector3(0, -0.5, 0.31), Vector3(0, -0.2, 1), 0.075, c.gem, c.trim)
	if r == 3:
		for s in [-1.0, 1.0]:
			for i in range(3):
				var b := Vector3(s * (0.4 + 0.03 * i), -0.42 - 0.12 * i, 0)
				o._blade("x", b, b + Vector3(s * (0.4 - 0.06 * i), 0.3 - 0.05 * i, 0), Vector3(0, 0, 1).cross(Vector3(s, 0.7, 0)), 0.07, 0.035, c.metal if i % 2 else c.trim, 0.4)
	var me = o.acc["x"]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = me.v
	arr[Mesh.ARRAY_NORMAL] = me.n
	arr[Mesh.ARRAY_COLOR] = me.c
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = Outfit.material(null)
	mi.rotation.z = -0.12
	vp.add_child(mi)
