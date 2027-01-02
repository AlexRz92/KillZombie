extends Node
## Hornea los retratos de las bestias (assets/ui/pet_*.png).
const Data = preload("res://scripts/data.gd")
const Minis = preload("res://scripts/minis.gd")
func _ready() -> void:
	for key in (OS.get_environment("IDS").split(",") if OS.has_environment("IDS") else PackedStringArray(Data.PETS.keys())):
		var id: String = key.get_slice("_", 0)
		var form := int(key.get_slice("_", 1)) if key.contains("_") else 1
		var vp := SubViewport.new()
		vp.size = Vector2i(768, 768)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_8X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var env := Environment.new()
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#b8c0ff")
		env.ambient_light_energy = 0.45
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.15
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		for l in [[Vector3(-40, 35, 0), Color("#fff0d8"), 0.8], [Vector3(-10, -150, 0), Color("#8fa8ff"), 0.6]]:
			var li := DirectionalLight3D.new()
			li.rotation_degrees = l[0]
			li.light_color = l[1]
			li.light_energy = l[2]
			vp.add_child(li)
		var c: Dictionary = Minis.build(id, 1.0, form)
		vp.add_child(c.root)
		for q in c.root.get_children():
			if q is MeshInstance3D and q.mesh is QuadMesh:
				q.visible = false
		for em in c.root.find_children("*", "CPUParticles3D", true, false):
			em.visible = false
		c.root.rotation.y = 0.4
		c.anim.play(OS.get_environment("ANIM") if OS.has_environment("ANIM") else "idle")
		c.anim.seek(float(OS.get_environment("SEEK")) if OS.has_environment("SEEK") else 0.12, true)
		await get_tree().process_frame
		# encuadre segun el tamaño real del modelo
		var bb := AABB()
		var first := true
		for m in c.meshes:
			var b: AABB = m.global_transform * m.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		# los modelos con esqueleto se miden por sus huesos
		var sk: Skeleton3D = c.skel if c.skel != null else c.anim.skel
		for i in range(sk.get_bone_count()):
			var q: Vector3 = sk.global_transform * sk.get_bone_global_pose(i).origin
			bb = AABB(q, Vector3.ZERO) if i == 0 else bb.expand(q)
		bb = bb.grow(0.5 if c.skel != null and id in ["hueso", "glacial"] else 0.18)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(bb.size.y, maxf(bb.size.x, bb.size.z)) * 1.6
		vp.add_child(cam)
		var mid := bb.get_center()
		cam.look_at_from_position(mid + Vector3(0, 1.6, 6.0), mid)
		for i in range(20):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.fix_alpha_edges()
		var used := img.get_used_rect()
		var side := maxi(used.size.x, used.size.y) + 24
		var sq := Image.create(side, side, false, img.get_format())
		sq.blit_rect(img, used, (Vector2i(side, side) - used.size) / 2)
		sq.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		sq.save_png(OS.get_environment("BAKE_DIR") + "/pet_%s.png" % key)
		vp.queue_free()
	get_tree().quit()
