extends RefCounted
## Bestias (Grab3D y new-3d-game, CC0): las usan las mascotas y los jefes. Mismo diccionario que Models.character().

const Rig = preload("res://scripts/beast_rig.gd")
const DIR := "res://assets/models/beasts/"

## hip = alto de la cadera, hinge = de donde nace el ala, fly = altura de vuelo, embers = brasas
const DEFS := {
	"sable": {"hip": 0.6, "rim": Color("#8f9cff")},
	"grifo": {"hip": 0.42, "hinge": Vector2(0.26, 0.85), "fly": 0.4, "rim": Color("#ffd070")},
	"wendigo": {"hip": 0.85, "stride": 0.6, "embers": 10, "ember_col": Color("#50ff9a"), "rim": Color("#70ffb0")},
	"lobo": {"hip": 0.68, "rim": Color("#90e0ff"), "glow": Color("#40c8ff"), "embers": 8, "ember_col": Color("#a0e8ff")},
	"licantropo": {"bones": true, "s": 0.84, "rim": Color("#c080ff")},
	"corcel": {"hip": 0.8, "stride": 0.65, "rim": Color("#ff9040"), "embers": 20, "ember_col": Color("#ff7a2a")},
	"hidra": {"hip": 0.48, "sway": 0.12, "rim": Color("#d080ff")},
	"dragon": {"hip": 0.65, "stride": 0.55, "hinge": Vector2(0.28, 1.2), "embers": 18, "ember_col": Color("#ff7a2a"), "rim": Color("#ff8a40")},
	"guiverno": {"fly": 0.45, "hinge": Vector2(0.24, 0.95), "rim": Color("#a8ff80")},
	"mamut": {"hip": 0.6, "stride": 0.5, "rim": Color("#9fe0ff")},
	"fenix": {"fly": 0.5, "hinge": Vector2(0.16, 0.95), "embers": 12, "ember_col": Color("#ffa04a"), "rim": Color("#ffb050")},
}


static func build(id: String, scale := 1.0) -> Dictionary:
	var d: Dictionary = DEFS[id]
	var root := Node3D.new()
	var model := Node3D.new()
	model.scale = Vector3.ONE * scale
	root.add_child(model)
	var body := Node3D.new()      # lo mueve el rig; model queda libre para el juego (saltos, aplastamiento)
	model.add_child(body)
	var inst: Node3D = load(DIR + id + ".glb").instantiate()
	body.add_child(inst)
	inst.scale = Vector3.ONE * float(d.get("s", 1.0))
	var ms: Array = Models.meshes(inst)
	var skin: BaseMaterial3D = ms[0].mesh.surface_get_material(0)
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "beast.gdshader")
	if skin.albedo_texture != null:
		m.set_shader_parameter("tex", skin.albedo_texture)
		m.set_shader_parameter("glow", skin.emission_texture)
	else:
		m.set_shader_parameter("painted", true)
		m.set_shader_parameter("glow_col", d.glow)
	m.set_shader_parameter("rim_col", d.rim)
	m.set_shader_parameter("hinge", d.get("hinge", Vector2(0.2, 1.0)))
	m.set_shader_parameter("hip", d.get("hip", 0.5))
	m.set_shader_parameter("stride", d.get("stride", 0.7))
	m.set_shader_parameter("neck_sway", d.get("sway", 0.05))
	m.set_shader_parameter("boned", d.get("bones", false))
	for mi in ms:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = m
		mi.extra_cull_margin = 2.0
	var rig := Rig.new()
	rig.mats = [m]
	rig.model = body
	rig.tempo = clampf(1.6 / sqrt(maxf(scale, 1.4)) * 0.74, 0.55, 1.0)
	rig.fly = d.get("fly", 0.0)
	rig.wings = d.has("hinge")
	if d.get("bones", false):
		rig.use_bones(inst.find_child("AnimationPlayer", true, false), inst.find_child("Skeleton3D", true, false))
	root.add_child(rig)
	if d.has("embers"):
		body.add_child(_embers(d.embers, d.ember_col, 0.9 + rig.fly, scale))
	return {"root": root, "model": model, "anim": rig, "meshes": ms, "skel": null, "weapons": [], "body": ms, "gear": [], "beast": true}


## Brasas que suben del cuerpo.
static func _embers(n: int, col: Color, y: float, k := 1.0) -> CPUParticles3D:
	var em := CPUParticles3D.new()
	em.amount = n
	em.lifetime = 0.9
	em.preprocess = 0.9
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = 0.55
	em.direction = Vector3.UP
	em.spread = 14.0
	em.gravity = Vector3(0, 1.3, 0)
	em.initial_velocity_min = 0.4 * k
	em.initial_velocity_max = 0.9 * k
	em.scale_amount_min = 0.07 * k
	em.scale_amount_max = 0.18 * k
	var gr := Gradient.new()
	gr.set_color(0, Color(col.lightened(0.5), 0.0))
	gr.add_point(0.25, Color(col, 0.85))
	gr.set_color(gr.get_point_count() - 1, Color(col.darkened(0.4), 0.0))
	em.color_ramp = gr
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = load("res://assets/sprites/fx_glow.png")
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	q.material = m
	em.mesh = q
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	em.position = Vector3(0, y, -0.1)
	return em
