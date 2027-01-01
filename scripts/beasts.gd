extends RefCounted
## Bestias (Grab3D y new-3d-game, CC0): las usan las mascotas y los jefes. Mismo diccionario que Models.character().

const Rig = preload("res://scripts/beast_rig.gd")
const Biped = preload("res://scripts/biped_rig.gd")
const DIR := "res://assets/models/beasts/"

## fly = altura de vuelo, embers = brasas, alias = movimientos propios, rear = cuanto se empina, hoof = pezuñas
const DEFS := {
	"sable": {"rim": Color("#8f9cff"), "alias": {"cast": ["swipe", 1.7]}, "rear": 0.85, "droop": -0.28},
	"grifo": {"fly": 0.4, "rim": Color("#ffd070"), "rear": 0.5},
	"wendigo": {"hoof": true, "embers": 10, "ember_col": Color("#50ff9a"), "rim": Color("#70ffb0"), "alias": {"cast": ["toss", 1.0], "bite": ["toss", 1.3]}},
	"lobo": {"rim": Color("#90e0ff"), "glow": Color("#40c8ff"), "embers": 8, "ember_col": Color("#a0e8ff"), "alias": {"cast": ["howl", 1.1], "dance": ["howl", 0.9]}},
	"licantropo": {"biped": true, "s": 0.84, "rim": Color("#c080ff")},
	"corcel": {"hoof": true, "embers": 20, "ember_col": Color("#ff7a2a"), "rim": Color("#ff9040"), "alias": {"cast": ["toss", 1.1], "dance": ["attack", 1.0]}},
	"devorador": {"biped": true, "boss": true, "rim": Color("#b05a52"), "embers": 10, "ember_col": Color("#ff3040")},
	"dragon": {"embers": 18, "ember_col": Color("#ff7a2a"), "rim": Color("#ff8a40"), "rear": 0.8},
	"guiverno": {"fly": 0.45, "rim": Color("#a8ff80"), "rear": 0.6, "neck": 0.1},
	"mamut": {"hoof": true, "rim": Color("#9fe0ff"), "rear": 0.6},
	"fenix": {"fly": 0.5, "embers": 12, "ember_col": Color("#ffa04a"), "rim": Color("#ffb050"), "rear": 0.5, "neck": 0.15},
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
	inst.scale *= float(d.get("s", 1.0))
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
	for mi in ms:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = m
		mi.extra_cull_margin = 2.0
	var rig: Node
	if d.get("biped", false):
		rig = Biped.new()
		rig.boss = d.get("boss", false)
		rig.setup(inst.find_child("AnimationPlayer", true, false), inst.find_child("Skeleton3D", true, false))
	else:
		rig = Rig.new()
		rig.hoof = d.get("hoof", false)
		rig.rear_k = d.get("rear", 1.0)
		rig.alias = d.get("alias", {})
		rig.fly = d.get("fly", 0.0)
		rig.neck_k = d.get("neck", 1.0)
		rig.droop = d.get("droop", 0.0)
		rig.setup(inst.find_child("Skeleton3D", true, false))
	rig.mats = [m]
	rig.model = body
	rig.tempo = clampf(1.6 / sqrt(maxf(scale, 1.4)) * 0.74, 0.55, 1.0)
	root.add_child(rig)
	if d.has("embers"):
		body.add_child(_embers(d.embers, d.ember_col, 0.9, scale))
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
