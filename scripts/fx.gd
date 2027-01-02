extends Node3D
## Efectos visuales 3D con shaders propios: cortes con barrido, estelas, fuego, rayos,
## anillos de energia, avisos de ataque, chispas de impacto, luces y particulas.

const Gfx = preload("res://scripts/gfx.gd")
const SPR := "res://assets/sprites/"

# ------------------------------------------------------------------ SHADERS
const SH_SLASH := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float progress = 0.0;
uniform float trail_len = 0.65;
uniform float fade = 1.0;
uniform float energy = 2.0;
uniform float reverse = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() {
	float t = mix(UV.x, 1.0 - UV.x, reverse);
	float r = UV.y;
	float behind = progress - t;
	float trail = step(0.0, behind) * (1.0 - smoothstep(0.0, trail_len, behind));
	float lead = smoothstep(-0.01, 0.03, behind);
	float n = texture(noise, vec2(t * 2.5 - TIME * 2.0, r * 0.5 + t)).r;
	float band = smoothstep(0.45, 0.85, r) * (1.0 - smoothstep(0.94, 1.0, r));
	float edge = pow(smoothstep(0.5, 0.97, r), 3.0);
	float streak = smoothstep(0.3, 0.8, n + r * 0.45);
	float a = trail * lead * band * (0.35 + 0.65 * streak) * fade;
	vec3 c = mix(color.rgb, core.rgb, clamp(edge * (1.2 - behind * 2.0), 0.0, 1.0));
	ALBEDO = c * energy;
	ALPHA = clamp(a * (0.55 + edge * 1.2), 0.0, 1.0);
}
"""

const SH_GROUND := """
shader_type spatial;
render_mode unshaded, %s, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float radius = 1.0;
uniform float width = 0.06;
uniform float fill = 0.2;
uniform float fade = 1.0;
uniform float energy = 1.5;
uniform int mode = 0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ang = atan(p.y, p.x);
	float a = 0.0;
	vec3 c = color.rgb;
	if (mode == 0) {
		// onda expansiva
		float n = texture(noise, vec2(ang * 0.48 + TIME * 0.2, d * 1.5 - TIME)).r;
		float ring = 1.0 - smoothstep(0.0, width * (0.6 + 0.8 * n), abs(d - radius));
		float inner = step(d, radius) * smoothstep(radius - 0.45, radius, d) * fill;
		a = ring + inner * (0.5 + 0.5 * n);
		c = mix(c, vec3(1.0), ring * ring * 0.65);
	} else if (mode == 1) {
		// aviso circular: borde fijo + relleno que crece hacia el borde
		float edge = 1.0 - smoothstep(0.0, 0.03, abs(d - 0.965));
		float base = step(d, 0.97) * 0.18;
		float front = (1.0 - smoothstep(0.0, 0.05, abs(d - radius))) * 0.6;
		float grow = step(d, radius) * 0.32;
		a = (edge + base + grow + front) * step(d, 1.0);
	} else if (mode == 2) {
		// circulo de runas giratorio
		float b1 = 1.0 - smoothstep(0.0, 0.022, abs(d - 0.95));
		float b2 = (1.0 - smoothstep(0.0, 0.018, abs(d - 0.78))) * 0.8;
		float b3 = (1.0 - smoothstep(0.0, 0.015, abs(d - 0.35))) * 0.6;
		float rot = ang + TIME * 0.6;
		float ticks = step(0.8, d) * step(d, 0.93) * smoothstep(0.75, 0.95, abs(sin(rot * 10.0)));
		float star = 0.0;
		for (int i = 0; i < 6; i++) {
			float aa = float(i) * 1.0472 - TIME * 0.4;
			vec2 dir = vec2(cos(aa), sin(aa));
			float l = abs(dot(p, vec2(-dir.y, dir.x)));
			star += (1.0 - smoothstep(0.0, 0.012, l)) * step(d, 0.78) * step(0.35, d) * 0.5;
		}
		float pulse = 0.75 + 0.25 * sin(TIME * 3.0);
		a = (b1 + b2 + b3 + ticks * 0.8 + star + step(d, 0.95) * 0.06) * pulse;
	} else {
		// aviso en linea (rectangulo): borde + relleno que avanza
		vec2 q = UV;
		float edge = 1.0 - smoothstep(0.0, 0.04, min(min(q.x, 1.0 - q.x) * 6.0, min(q.y, 1.0 - q.y)));
		float grow = step(q.x, radius) * 0.32;
		a = edge * 0.9 + 0.16 + grow;
	}
	ALBEDO = c * energy;
	ALPHA = clamp(a * fade * color.a, 0.0, 1.0);
}
"""

const SH_FIRE := """
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.65, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform float energy = 2.2;
uniform float fade = 1.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.4);
	float n = texture(noise, UV * vec2(3.0, 1.5) + vec2(TIME * 0.35, -TIME * 1.4)).r;
	float n2 = texture(noise, UV * vec2(5.0, 2.5) - vec2(TIME * 0.6, TIME * 0.9)).r;
	vec3 c = mix(hot.rgb, mid.rgb, clamp(fres * 1.4 + (n - 0.5) * 0.9, 0.0, 1.0));
	ALBEDO = c * energy * (0.8 + 0.4 * n2);
	ALPHA = clamp((1.0 - fres * 0.75) + (n - 0.5) * 0.8, 0.0, 1.0) * fade * 0.6;
}
"""

const SH_RIBBON := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 head : source_color = vec4(1.0, 0.9, 0.5, 1.0);
uniform vec4 tail : source_color = vec4(1.0, 0.3, 0.05, 1.0);
uniform float energy = 2.0;
uniform float fade = 1.0;
uniform float flicker = 0.0;
uniform float noisy = 1.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() {
	float t = UV.x;
	float w = abs(UV.y * 2.0 - 1.0);
	float n = texture(noise, vec2(t * 2.0 - TIME * 2.5, UV.y * 0.7)).r;
	float soft = mix(0.85, 0.25 + 0.6 * n, noisy);
	float a = (1.0 - t) * (1.0 - smoothstep(soft * (1.0 - t * 0.5), 1.0, w));
	float core = (1.0 - smoothstep(0.0, 0.35, w)) * (1.0 - t);
	vec3 c = mix(head.rgb, tail.rgb, t);
	c = mix(c, vec3(1.0), core * 0.7);
	float fl = mix(1.0, 0.55 + 0.45 * sin(TIME * 70.0 + t * 20.0), flicker);
	ALBEDO = c * energy;
	ALPHA = clamp((a + core * 0.5) * fade * fl, 0.0, 1.0);
}
"""

# columnas, haces y medias lunas: mezcla normal para que el color no se queme sobre el pasto claro
const SH_COLUMN := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float fade = 1.0;
uniform float alpha = 0.8;
uniform float flow = 3.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float n = texture(noise, vec2(UV.x * 4.0, UV.y * 1.3 - TIME * flow)).r;
	float streak = smoothstep(0.35, 0.75, n);
	float core = smoothstep(0.7, 1.0, facing);
	ALBEDO = mix(color.rgb, vec3(1.0), core * 0.55 + streak * 0.2) * 1.15;
	ALPHA = clamp((0.15 + 0.55 * streak + 0.4 * core) * alpha * fade, 0.0, 1.0);
}
"""

const SH_SPARK := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float fade = 1.0;
uniform float rot = 0.0;
uniform float energy = 2.0;
uniform float rays = 2.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ang = atan(p.y, p.x) + rot;
	float r1 = pow(abs(cos(ang * rays)), 40.0) * (1.0 - d);
	float r2 = pow(abs(cos(ang * rays + 0.785)), 80.0) * (1.0 - d) * 0.55;
	float core = 1.0 - smoothstep(0.0, 0.3, d);
	float halo = (1.0 - smoothstep(0.0, 1.0, d)) * 0.35;
	float a = (r1 + r2 + core + halo) * fade;
	ALBEDO = mix(color.rgb, vec3(1.0), core) * energy;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""

const SH_ICE := """
shader_type spatial;
render_mode cull_back, shadows_disabled;
uniform float fade = 1.0;
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(vec3(0.55, 0.85, 1.0), vec3(0.95, 1.0, 1.0), fres);
	EMISSION = vec3(0.25, 0.6, 1.0) * (0.6 + fres * 1.8);
	ROUGHNESS = 0.15;
	SPECULAR = 0.9;
	ALPHA = fade * (0.75 + fres * 0.25);
}
"""

const SH_POOL := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(0.35, 0.85, 0.15, 1.0);
uniform vec4 hi : source_color = vec4(0.8, 1.0, 0.35, 1.0);
uniform float fade = 1.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float n = texture(noise, p * 0.9 + vec2(TIME * 0.05, -TIME * 0.07)).r;
	float n2 = texture(noise, p * 2.2 - vec2(TIME * 0.12, TIME * 0.06)).r;
	float edge = 1.0 - smoothstep(0.78 + 0.1 * n, 1.0, d);
	float rim = smoothstep(0.62, 0.86, d) * edge;
	float bubbles = smoothstep(0.74, 0.84, n2) * edge;
	vec3 c = mix(color.rgb * 0.5, color.rgb, n);
	c = mix(c, hi.rgb, clamp(rim * 0.75 + bubbles * 0.7, 0.0, 1.0));
	ALBEDO = c * 1.15;
	ALPHA = edge * (0.6 + 0.25 * n) * fade;
}
"""

const SH_CRACK := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float progress = 0.0;
uniform float fade = 1.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() {
	float x = UV.x;
	float wob = (texture(noise, vec2(x * 3.0, 0.3)).r - 0.5) * 0.34;
	float y = (UV.y - 0.5) + wob;
	float w = mix(0.13, 0.03, x);
	float core = 1.0 - smoothstep(0.0, w, abs(y));
	float glow = 1.0 - smoothstep(0.0, w * 3.4, abs(y));
	float y2 = (UV.y - 0.5) + (texture(noise, vec2(x * 5.0 + 4.0, 0.6)).r - 0.5) * 0.5 - 0.2;
	float y3 = (UV.y - 0.5) + (texture(noise, vec2(x * 5.0 + 9.0, 0.2)).r - 0.5) * 0.5 + 0.2;
	float side = (1.0 - smoothstep(0.0, 0.025, abs(y2))) * 0.8 + (1.0 - smoothstep(0.0, 0.025, abs(y3))) * 0.8;
	float reveal = step(x, progress);
	float a = clamp(max(glow * 0.85, side) * reveal * fade, 0.0, 1.0);
	vec3 c = mix(vec3(1.0, 0.55, 0.12), vec3(0.07, 0.035, 0.02), clamp(core * 1.2 + side * 0.4, 0.0, 1.0));
	ALBEDO = c;
	ALPHA = a;
}
"""

var items: Array = []
var trails: Array = []
var lights: Array = []
var labels: Array = []
var _tex := {}
var _quad: QuadMesh
# compartidos entre partidas: crearlos de nuevo obligaba a prepararlos otra vez y daba un tiron
static var _shaders := {}
var _sectors := {}
var _sphere: SphereMesh
static var noise_tex: NoiseTexture2D
var font: Font


func _ready() -> void:
	_quad = QuadMesh.new()
	_quad.size = Vector2.ONE
	_sphere = SphereMesh.new()
	_sphere.radius = 0.5
	_sphere.height = 1.0
	_sphere.radial_segments = 20
	_sphere.rings = 10
	font = load("res://assets/fonts/LilitaOne-Regular.ttf")
	if not _shaders.is_empty():
		return
	noise_tex = NoiseTexture2D.new()
	noise_tex.width = 128
	noise_tex.height = 128
	noise_tex.seamless = true
	noise_tex.generate_mipmaps = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.frequency = 0.045
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 3
	noise_tex.noise = fn
	_shaders["slash"] = _mk(SH_SLASH.replace("blend_add", "blend_mix"))
	_shaders["ground_add"] = _mk(SH_GROUND % "blend_mix")
	_shaders["ground_mix"] = _mk(SH_GROUND % "blend_mix")
	_shaders["fire"] = _mk(SH_FIRE.replace("blend_add", "blend_mix").replace("c * energy * (0.8 + 0.4 * n2)", "c * min(energy, 1.3) * (0.8 + 0.4 * n2)").replace("fade * 0.6", "fade * 0.9"))
	# mezcla normal: en aditivo las llamas se lavan a blanco sobre el pasto claro
	_shaders["flame"] = _mk(SH_FIRE.replace("blend_add", "blend_mix"))
	_shaders["ribbon"] = _mk(SH_RIBBON.replace("blend_add", "blend_mix").replace("c * energy", "c * min(energy, 1.35)"))
	_shaders["spark"] = _mk(SH_SPARK.replace("blend_add", "blend_mix").replace("color.rgb, vec3(1.0), core) * energy", "color.rgb, vec3(1.0), core * 0.8) * min(energy, 1.25)").replace("* 0.35;", "* 0.15;"))
	_shaders["column"] = _mk(SH_COLUMN)
	_shaders["ice"] = _mk(SH_ICE.replace("cull_back,", "cull_back, blend_mix,"))
	_shaders["pool"] = _mk(SH_POOL)
	_shaders["crack"] = _mk(SH_CRACK)


func _mk(code: String) -> Shader:
	var s := Shader.new()
	s.code = code
	return s


func smat(name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shaders[name]
	m.set_shader_parameter("noise", noise_tex)
	for k in params.keys():
		m.set_shader_parameter(k, params[k])
	return m


func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load(SPR + n + ".png")
	return _tex[n]


func _cam_pos() -> Vector3:
	var c := get_viewport().get_camera_3d()
	return c.global_position if c else Vector3(0, 20, 10)


# ------------------------------------------------------------------ PRIMITIVAS

func mat(t: String, color: Color, additive := true, billboard_on := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# (additive se ignora a proposito: ver nota en _ready)
	m.albedo_texture = tex(t)
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if billboard_on:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m


func flat(t: String, pos: Vector3, size: float, color: Color, additive := true, rot := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = mat(t, color, additive)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.basis = Basis(Vector3.UP, rot) * Basis(Vector3.RIGHT, -PI / 2.0)
	mi.scale = Vector3(size, size, size)
	add_child(mi)
	return mi


func billboard(t: String, pos: Vector3, size: float, color: Color, additive := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = mat(t, color, additive, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3(size, size, size)
	add_child(mi)
	return mi


func _ground_quad(pos: Vector2, size: float, m: ShaderMaterial, y := 0.06) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, y, pos.y)
	mi.basis = Basis(Vector3.RIGHT, -PI / 2.0)
	mi.scale = Vector3(size, size, size)
	add_child(mi)
	return mi


func add(node: Node3D, dur: float, kind: String, extra := {}) -> Dictionary:
	var e := {"node": node, "t": 0.0, "dur": dur, "kind": kind, "base": node.scale, "col": Color.WHITE}
	if node is MeshInstance3D and node.material_override is StandardMaterial3D:
		e.col = node.material_override.albedo_color
	e.merge(extra)
	items.append(e)
	return e


# ------------------------------------------------------------------ CORTE (barrido)

func _sector_mesh(half: float, inner: float, full: bool) -> ArrayMesh:
	var key := "%0.3f_%0.2f_%s" % [half, inner, full]
	if _sectors.has(key):
		return _sectors[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 48 if full else 30
	var a0 := -PI if full else -half
	var a1 := PI if full else half
	for i in range(seg):
		var u0 := float(i) / seg
		var u1 := float(i + 1) / seg
		var t0 := lerpf(a0, a1, u0)
		var t1 := lerpf(a0, a1, u1)
		var c0 := Vector3(cos(t0), 0, sin(t0))
		var c1 := Vector3(cos(t1), 0, sin(t1))
		for v in [[c0 * inner, Vector2(u0, 0)], [c0, Vector2(u0, 1)], [c1, Vector2(u1, 1)],
				[c0 * inner, Vector2(u0, 0)], [c1, Vector2(u1, 1)], [c1 * inner, Vector2(u1, 0)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var m := st.commit()
	_sectors[key] = m
	return m


## Corte con barrido. El radio exterior del dibujo es EXACTAMENTE el alcance del golpe.
## Devuelve el efecto; el juego mueve e.node para que siga al heroe.
func slash(center: Vector3, ang: float, rng: float, half: float, color: Color, dur: float, full: bool, reverse: bool) -> Dictionary:
	var root := Node3D.new()
	root.position = center
	root.rotation.y = -ang
	add_child(root)
	var layers: Array = []
	# capa 1: barrido principal a la altura de la cintura
	var main := MeshInstance3D.new()
	main.mesh = _sector_mesh(half, 0.3, full)
	main.material_override = smat("slash", {"color": color, "core": Color(1, 1, 1), "energy": 1.7,
		"reverse": 1.0 if reverse else 0.0, "trail_len": 0.55 if full else 0.7})
	main.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.scale = Vector3(rng, 1, rng)
	main.position.y = 0.95
	root.add_child(main)
	layers.append(main)
	# capa 3: marca en el suelo que enseña el alcance real
	var mark := MeshInstance3D.new()
	mark.mesh = main.mesh
	mark.material_override = smat("slash", {"color": color, "core": color, "energy": 0.9,
		"reverse": 1.0 if reverse else 0.0, "trail_len": 0.35})
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.scale = Vector3(rng, 1, rng)
	mark.position.y = 0.05
	root.add_child(mark)
	layers.append(mark)
	return add(root, dur + 0.14, "slash", {"layers": layers, "sweep": dur})


# ------------------------------------------------------------------ SUELO

func ring(pos: Vector2, r: float, color: Color, dur := 0.45, width := 0.07, fill := 0.25) -> void:
	var m := smat("ground_add", {"color": color, "mode": 0, "width": width, "fill": fill, "energy": 1.8, "radius": 0.1})
	var mi := _ground_quad(pos, r * 2.0, m)
	add(mi, dur, "ring")


## Aviso de ataque enemigo (rojo). El relleno llega al borde justo cuando golpea.
func telegraph(pos: Vector2, r: float, dur: float, color := Color(1.0, 0.18, 0.12, 0.95)) -> Dictionary:
	var m := smat("ground_mix", {"color": color, "mode": 1, "energy": 1.0, "radius": 0.0})
	var mi := _ground_quad(pos, r * 2.0, m, 0.05)
	return add(mi, dur, "telegraph")


func line_warn(pos: Vector2, dir: Vector2, length: float, dur: float, width := 2.4) -> void:
	var m := smat("ground_mix", {"color": Color(1.0, 0.18, 0.12, 0.9), "mode": 3, "energy": 1.0, "radius": 0.0})
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := pos + dir * length / 2.0
	mi.position = Vector3(c.x, 0.05, c.y)
	mi.basis = Basis(Vector3.UP, -dir.angle()) * Basis(Vector3.RIGHT, -PI / 2.0)
	mi.scale = Vector3(length, width, 1.0)
	add_child(mi)
	add(mi, dur, "telegraph")


## Circulo de runas persistente (aura). El llamador lo mueve y lo libera.
func runes(color: Color) -> MeshInstance3D:
	var m := smat("ground_add", {"color": color, "mode": 2, "energy": 1.6})
	var mi := _ground_quad(Vector2.ZERO, 1.0, m, 0.07)
	return mi


func scorch(pos: Vector2, r: float) -> void:
	var mi := flat("fx_shadow", Vector3(pos.x, 0.03, pos.y), r * 2.3, Color(0.08, 0.04, 0.02, 0.32), false, randf() * TAU)
	add(mi, 2.0, "fade_late")


## Circulo de runas que aparece y se apaga (invocaciones y conjuros).
func runes_burst(pos: Vector2, r: float, color: Color) -> void:
	ring(pos, r, color, 0.7, 0.08, 0.35)
	pillar(pos, r * 0.25, color, 6.0, 0.6)
	burst(Vector3(pos.x, 0.3, pos.y), color, 18, r * 1.6, 0.55, 0.8, 2.5, "fx_glow", true)


# ------------------------------------------------------------------ LUZ, BRILLO, CHISPA

func glow(pos: Vector3, size: float, color: Color, dur := 0.35) -> void:
	var mi := billboard("fx_glow", pos, size, color)
	add(mi, dur, "glow")


func spark(pos: Vector3, size: float, color: Color, dur := 0.18, rays := 2.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = smat("spark", {"color": color, "rot": randf() * TAU, "rays": rays})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3.ONE * size
	add_child(mi)
	add(mi, dur, "spark", {"size": size})


func flash_light(pos: Vector3, color: Color, energy := 4.0, rng := 6.0, dur := 0.25) -> void:
	if lights.size() >= 4:
		return
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.5
	l.position = pos
	add_child(l)
	lights.append(l)
	add(l, dur, "light", {"energy": energy})


## Impacto de golpe: estrella de luz + chispas.
func impact(pos: Vector3, color: Color, big := false) -> void:
	spark(pos, 3.3 if big else 2.2, color, 0.18 if not big else 0.26)
	burst(pos, color.lightened(0.3), 6 if not big else 12, 7.0, 0.22, 0.25, -6.0, "fx_spark", true)


# ------------------------------------------------------------------ FUEGO Y ORBES

## Esfera de fuego/energia animada (el llamador la mueve y libera).
func fireball(radius: float, hot := Color(1.0, 0.95, 0.65), mid := Color(1.0, 0.42, 0.08), energy := 2.2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere
	mi.material_override = smat("fire", {"hot": hot, "mid": mid, "energy": energy})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * radius * 2.0
	var gl := billboard("fx_glow", Vector3.ZERO, 3.2, Color(mid, 0.85))
	gl.reparent(mi, false)
	return mi


## Proyectil enemigo: nucleo solido con borde oscuro. No usa brillo aditivo porque
## sobre el pasto claro varios juntos se veian como bolas blancas.
var _flat_cache := {}


func _flat_mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _flat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color
		_flat_cache[key] = m
	return _flat_cache[key]


## Roca de meteorito: piedra irregular oscura con grietas al rojo vivo.
func meteor_rock(radius: float) -> Node3D:
	var root := Node3D.new()
	var parts := [[Vector3.ZERO, 1.0, Color(0.24, 0.14, 0.1), 0.0], [Vector3(0.5, 0.25, 0.1), 0.55, Color(0.3, 0.18, 0.12), 0.0],
		[Vector3(-0.4, -0.2, 0.35), 0.6, Color(0.18, 0.11, 0.09), 0.0], [Vector3(0.1, -0.45, -0.3), 0.5, Color(1.0, 0.35, 0.03), 1.6],
		[Vector3(-0.3, 0.45, -0.25), 0.38, Color(1.0, 0.55, 0.08), 1.8]]
	for k in parts:
		var sm := SphereMesh.new()
		sm.radius = radius * float(k[1])
		sm.height = sm.radius * 1.8
		sm.radial_segments = 7
		sm.rings = 4
		var m := StandardMaterial3D.new()
		m.albedo_color = k[2]
		m.roughness = 0.9
		if float(k[3]) > 0.0:
			m.emission_enabled = true
			m.emission = k[2]
			m.emission_energy_multiplier = k[3]
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = m
		mi.position = k[0] * radius
		root.add_child(mi)
	return root


## Espada de verdad: hoja con punta, guarda, empuñadura y pomo. La punta mira a +Y.
func sword(blade: Color, glow := 0.0, trim := Color(0.95, 0.72, 0.22)) -> Node3D:
	var root := Node3D.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = blade
	steel.metallic = 0.55
	steel.roughness = 0.25
	steel.emission_enabled = true
	steel.emission = blade
	steel.emission_energy_multiplier = 0.25 + glow
	var gold := StandardMaterial3D.new()
	gold.albedo_color = trim
	gold.metallic = 0.7
	gold.roughness = 0.3
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.28, 0.14, 0.08)
	var parts: Array = []
	var b := BoxMesh.new()
	b.size = Vector3(0.2, 0.95, 0.055)
	parts.append([b, steel, Vector3(0, 0.62, 0)])
	var tip := PrismMesh.new()
	tip.size = Vector3(0.2, 0.3, 0.055)
	parts.append([tip, steel, Vector3(0, 1.245, 0)])
	var ridge := BoxMesh.new()
	ridge.size = Vector3(0.045, 0.9, 0.075)
	parts.append([ridge, gold, Vector3(0, 0.6, 0)])
	var guard := BoxMesh.new()
	guard.size = Vector3(0.56, 0.11, 0.14)
	parts.append([guard, gold, Vector3(0, 0.1, 0)])
	var grip := CylinderMesh.new()
	grip.top_radius = 0.055
	grip.bottom_radius = 0.055
	grip.height = 0.34
	parts.append([grip, leather, Vector3(0, -0.12, 0)])
	var pommel := SphereMesh.new()
	pommel.radius = 0.09
	pommel.height = 0.18
	parts.append([pommel, gold, Vector3(0, -0.33, 0)])
	for k in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = k[0]
		mi.material_override = k[1]
		mi.position = k[2]
		root.add_child(mi)
	return root


## Emisor continuo de llamas/brillos que deja rastro en el mundo.
func emitter(color: Color, amount := 14, life := 0.4, size := 0.35, up := 2.5) -> CPUParticles3D:
	size = size * 1.25 + 0.15
	amount = maxi(1, int(ceil(amount * 1.3 * Gfx.k())))
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0, up, 0)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(color.lightened(0.35), 0.8))
	grad.add_point(0.4, Color(color, 0.55))
	grad.set_color(grad.get_point_count() - 1, Color(color.darkened(0.5), 0.0))
	p.color_ramp = grad
	var qm := QuadMesh.new()
	var m := mat("fx_glow", Color.WHITE, true, true)
	m.vertex_color_use_as_albedo = true
	# sin esto las particulas ignoran su tamano y se dibujan todas de 1 unidad (manchas blancas)
	m.billboard_keep_scale = true
	qm.material = m
	p.mesh = qm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# ------------------------------------------------------------------ ESTELAS

## Estela que sigue a un nodo. offset: punto local del nodo (p. ej. la punta de la espada).
func trail(target: Node3D, offset := Vector3.ZERO, points := 14, width := 0.35,
		head := Color(1.0, 0.95, 0.6), tail := Color(1.0, 0.35, 0.05), energy := 2.0, noisy := 1.0) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	mi.material_override = smat("ribbon", {"head": head, "tail": tail, "energy": energy, "noisy": noisy})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var tr := {"node": mi, "target": target, "offset": offset, "pts": [], "max": points, "w": width, "dying": 0.0}
	trails.append(tr)
	return tr


func _build_ribbon(mesh: ImmediateMesh, pts: Array, width: float, cam: Vector3) -> void:
	mesh.clear_surfaces()
	if pts.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := pts.size()
	for i in range(n):
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[mini(i + 1, n - 1)] if i < n - 1 else pts[i - 1]
		var dir: Vector3 = (q - p) if i < n - 1 else (p - q)
		var side := dir.cross(cam - p).normalized()
		var u := float(i) / (n - 1)
		var w := width * (1.0 - u * 0.7)
		mesh.surface_set_uv(Vector2(u, 0))
		mesh.surface_add_vertex(p - side * w)
		mesh.surface_set_uv(Vector2(u, 1))
		mesh.surface_add_vertex(p + side * w)
	mesh.surface_end()


# ------------------------------------------------------------------ RAYO

func bolt(a: Vector3, b: Vector3) -> void:
	var pts: Array = _jagged(a, b, 10, 0.55)
	for k in range(3):
		var mi := MeshInstance3D.new()
		var im := ImmediateMesh.new()
		mi.mesh = im
		var main := k == 0
		mi.material_override = smat("ribbon", {"head": Color(0.85, 0.95, 1.0), "tail": Color(0.35, 0.65, 1.0),
			"energy": 1.35 if main else 1.1, "flicker": 1.0, "noisy": 0.0})
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var p: Array = pts
		if not main:
			var i0 := randi_range(2, 6)
			var s: Vector3 = pts[i0]
			var e: Vector3 = s + Vector3(randf_range(-2, 2), randf_range(-1.0, 0.2), randf_range(-2, 2))
			p = _jagged(s, e, 5, 0.35)
		_build_ribbon_even(im, p, 0.17 if main else 0.08, _cam_pos())
		add(mi, 0.32 if main else 0.2, "fade_shader")
		if main:
			# halo azul de mezcla normal: hace que el rayo se lea sobre el suelo claro
			var halo := MeshInstance3D.new()
			var him := ImmediateMesh.new()
			halo.mesh = him
			var hm := smat("column", {"color": Color(0.12, 0.3, 1.0), "alpha": 0.85, "flow": 6.0})
			hm.render_priority = -1
			halo.material_override = hm
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(halo)
			_build_ribbon_even(him, pts, 0.34, _cam_pos())
			add(halo, 0.32, "fade_shader")
	spark(b, 1.7, Color(0.45, 0.75, 1.0), 0.18, 3.0)
	burst(b, Color(0.7, 0.9, 1.0), 8, 6.0, 0.2, 0.3, -4.0, "fx_spark", true)
	var sc := flat("fx_shadow", Vector3(b.x, 0.03, b.z), 1.6, Color(0.05, 0.05, 0.12, 0.5), false)
	add(sc, 1.2, "fade_late")


func _jagged(a: Vector3, b: Vector3, n: int, amp: float) -> Array:
	var pts: Array = []
	var dir := b - a
	var perp := Vector3(-dir.z, 0, dir.x).normalized()
	for i in range(n + 1):
		var p := a.lerp(b, float(i) / n)
		if i > 0 and i < n:
			p += perp * randf_range(-amp, amp) + Vector3(0, randf_range(-amp, amp) * 0.4, 0)
		pts.append(p)
	return pts


func _build_ribbon_even(mesh: ImmediateMesh, pts: Array, width: float, cam: Vector3) -> void:
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := pts.size()
	for i in range(n):
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[mini(i + 1, n - 1)]
		var dir: Vector3 = (q - p) if i < n - 1 else (p - pts[i - 1])
		var side := dir.cross(cam - p).normalized()
		mesh.surface_set_normal(Vector3.UP)
		mesh.surface_set_uv(Vector2(0.15, 0))
		mesh.surface_add_vertex(p - side * width)
		mesh.surface_set_uv(Vector2(0.15, 1))
		mesh.surface_add_vertex(p + side * width)
	mesh.surface_end()


# ------------------------------------------------------------------ COLUMNAS, HACES Y MEDIAS LUNAS

## Columna de luz o fuego que cae sobre un punto.
func pillar(pos: Vector2, r: float, color: Color, height := 10.0, dur := 0.5) -> void:
	for k in range(2):
		var cm := CylinderMesh.new()
		cm.top_radius = r * (0.55 if k == 0 else 0.18)
		cm.bottom_radius = r * (0.85 if k == 0 else 0.3)
		cm.height = height
		cm.radial_segments = 20
		cm.rings = 2
		cm.cap_top = false
		cm.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = smat("column", {"color": color.lightened(0.45 * k), "alpha": 0.55 + 0.3 * k, "flow": 3.0 + 2.0 * k})
		mi.position = Vector3(pos.x, height / 2.0, pos.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		add(mi, dur, "fade_shader")


## Haz horizontal entre dos puntos (nucleo claro y halo de color).
func beam(a: Vector3, b: Vector3, r: float, color: Color, dur := 0.5) -> void:
	var dir := b - a
	for k in range(2):
		var cm := CylinderMesh.new()
		cm.top_radius = r * [0.75, 0.3][k]
		cm.bottom_radius = cm.top_radius * 0.5
		cm.height = dir.length()
		cm.radial_segments = 16
		cm.rings = 2
		cm.cap_top = false
		cm.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = smat("column", {"color": color.lightened(0.5 * k), "alpha": 0.6 + 0.35 * k, "flow": 5.0})
		mi.position = (a + b) / 2.0
		mi.quaternion = Quaternion(Vector3.UP, dir.normalized())
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		add(mi, dur, "fade_shader")


## Explosion compacta: bola pequena, humo de color (sin sumar luz), chispas y marca en el suelo.
## Permite lanzar muchas a la vez sin tapar la pantalla.
func blast(pos: Vector2, r: float, hot: Color, mid: Color) -> void:
	var p3 := Vector3(pos.x, 0.5, pos.y)
	var ball := MeshInstance3D.new()
	ball.mesh = _sphere
	ball.material_override = smat("column", {"color": mid, "alpha": 0.95, "flow": 4.0})
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.position = p3
	add_child(ball)
	add(ball, 0.3, "fireball_grow", {"r": r * 0.3})
	ring(pos, r, mid, 0.35, 0.07, 0.12)
	burst(p3, Color(mid, 0.9), 9, r * 1.8, r * 0.6, 0.45, 2.0)
	burst(p3 + Vector3(0, 0.5, 0), Color(0.16, 0.13, 0.13, 0.65), 5, r * 0.9, r * 0.65, 0.9, 1.6)
	burst(p3, hot, 8, r * 4.0, 0.16, 0.45, -12.0, "fx_spark", true)
	scorch(pos, r * 0.7)


## Media luna de energia que mira hacia +Z (el llamador la anade, mueve y libera).
func crescent(radius: float, color: Color) -> Node3D:
	var root := Node3D.new()
	# tres capas macizas: cuerpo azul, filo claro y borde blanco al frente
	for layer in [[0.0, 0.46, Color(color.darkened(0.25), 0.75), 0.0], [0.0, 0.24, Color(color.lightened(0.45), 0.92), 0.03], [0.0, 0.08, Color(1, 1, 1, 1), 0.06]]:
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := 18
		for i in range(n + 1):
			var u := float(i) / n
			var a := lerpf(-1.25, 1.25, u)
			var thick := radius * float(layer[1]) * sin(u * PI)
			var out := Vector3(sin(a), 0, cos(a))
			im.surface_add_vertex(out * radius - Vector3(0, -float(layer[3]), radius * 0.6))
			im.surface_add_vertex(out * (radius - thick - 0.04) - Vector3(0, -float(layer[3]), radius * 0.6))
		im.surface_end()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = layer[2]
		var mi := MeshInstance3D.new()
		mi.mesh = im
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


# ------------------------------------------------------------------ PARTICULAS

func burst(pos: Vector3, color: Color, amount := 12, speed := 3.0, size := 0.6, life := 0.6, gravity := 0.0, t := "fx_puff", additive := false) -> void:
	# las particulas pequeñas casi no se veian en un celular: se agrandan y se suman mas
	size = size * 1.3 + 0.22
	amount = maxi(1, int(ceil(amount * 1.3 * Gfx.k())))
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.damping_min = speed * 0.8
	p.damping_max = speed * 1.2
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(0.2, 1.0))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color, 0.0))
	p.color_ramp = grad
	var qm := QuadMesh.new()
	var m := mat(t, Color.WHITE, additive, true)
	m.vertex_color_use_as_albedo = true
	# sin esto las particulas ignoran su tamano y se dibujan todas de 1 unidad (manchas blancas)
	m.billboard_keep_scale = true
	qm.material = m
	p.mesh = qm
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.emitting = true
	add(p, life + 0.2, "none")


func debris(pos: Vector3, color: Color, amount := 8, speed := 6.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = maxi(2, int(ceil(amount * Gfx.k())))
	p.lifetime = 0.9
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -22, 0)
	p.angular_velocity_min = -400
	p.angular_velocity_max = 400
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.28
	var bm := SphereMesh.new()
	bm.radius = 0.5
	bm.height = 0.8
	bm.radial_segments = 5
	bm.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	bm.material = m
	p.mesh = bm
	p.position = pos
	add_child(p)
	p.emitting = true
	add(p, 1.1, "none")


# ------------------------------------------------------------------ COMPUESTOS

func death(pos: Vector2, color := Color(0.65, 0.85, 0.55)) -> void:
	burst(Vector3(pos.x, 0.7, pos.y), Color(color, 0.7), 7, 2.5, 0.45, 0.5, 0.5)
	burst(Vector3(pos.x, 1.0, pos.y), Color(1, 0.95, 0.7), 6, 6.0, 0.22, 0.3, -5.0, "fx_spark", true)
	# almas que suben
	burst(Vector3(pos.x, 1.0, pos.y), Color(0.6, 1.0, 0.7, 0.9), 4, 1.0, 0.35, 0.9, 3.0, "fx_glow", true)


func explosion(pos: Vector2, r: float, hot := Color(1.0, 0.85, 0.4), mid := Color(1.0, 0.4, 0.08)) -> void:
	var p3 := Vector3(pos.x, 0.6, pos.y)
	spark(p3 + Vector3(0, 0.6, 0), r * 1.6, hot, 0.14, 4.0)
	var ball := fireball(r * 0.4, hot, mid, 1.3)
	ball.position = p3
	add_child(ball)
	add(ball, 0.34, "fireball_grow", {"r": r * 0.55})
	ring(pos, r * 1.15, mid.lightened(0.2), 0.42, 0.09, 0.35)
	burst(p3, mid, 14, r * 3.0, r * 0.4, 0.5, 3.0)
	burst(p3 + Vector3(0, 0.6, 0), Color(0.3, 0.27, 0.27, 0.8), 10, r * 1.6, r * 0.8, 1.1, 1.8)
	burst(p3, hot, 14, r * 5.0, 0.18, 0.5, -10.0, "fx_spark", true)
	debris(p3, Color(0.35, 0.28, 0.22), 8, r * 3.0)
	flash_light(p3 + Vector3(0, 1.5, 0), mid, 2.5, r * 3.0, 0.25)
	scorch(pos, r)


func frost_nova(pos: Vector2, r: float) -> void:
	ring(pos, r, Color(0.55, 0.85, 1.0), 0.5, 0.06, 0.4)
	spark(Vector3(pos.x, 1.0, pos.y), r * 1.6, Color(0.6, 0.9, 1.0), 0.22, 3.0)
	burst(Vector3(pos.x, 0.5, pos.y), Color(0.8, 0.95, 1.0), 26, r * 2.4, 0.3, 0.6, -2.0, "fx_spark", true)
	burst(Vector3(pos.x, 0.3, pos.y), Color(0.75, 0.9, 1.0, 0.5), 10, r * 1.4, r * 0.5, 0.9, 0.3)
	flash_light(Vector3(pos.x, 1.5, pos.y), Color(0.5, 0.8, 1.0), 4.0, r * 2.5, 0.35)
	# cristales de hielo que brotan del suelo en anillo
	var n := int(clampf(r * 3.0, 10, 22))
	for i in range(n):
		var a := TAU * i / n + randf_range(-0.1, 0.1)
		var d := r * randf_range(0.55, 0.95)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = randf_range(0.15, 0.3)
		cm.height = randf_range(0.8, 1.6)
		cm.radial_segments = 4
		cm.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = smat("ice", {"fade": 1.0})
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(pos.x + cos(a) * d, 0, pos.y + sin(a) * d)
		mi.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))
		add_child(mi)
		add(mi, 0.9, "shard", {"h": cm.height, "delay": d / r * 0.12})


func level_up(pos: Vector2) -> void:
	var p3 := Vector3(pos.x, 0, pos.y)
	ring(pos, 3.2, Color(0.5, 0.8, 1.0), 0.55, 0.06, 0.3)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 1.1
	cm.height = 8.0
	cm.cap_top = false
	cm.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = smat("ribbon", {"head": Color(0.7, 0.9, 1.0), "tail": Color(0.3, 0.6, 1.0), "energy": 1.6, "noisy": 1.0})
	mi.position = p3 + Vector3(0, 4.0, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	add(mi, 0.6, "fade_shader")
	burst(p3 + Vector3(0, 0.5, 0), Color(0.6, 0.85, 1.0), 24, 4.0, 0.3, 0.9, 4.0, "fx_spark", true)
	flash_light(p3 + Vector3(0, 2, 0), Color(0.5, 0.8, 1.0), 4.0, 7.0, 0.5)


func number(pos: Vector3, text: String, color: Color, size := 1.0) -> void:
	if labels.size() > 40:
		return
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 64
	l.outline_size = 18
	l.outline_modulate = Color("#28181f")
	l.modulate = color
	l.pixel_size = 0.008 * size
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 5
	l.outline_render_priority = 4
	l.position = pos
	add_child(l)
	labels.append(l)
	add(l, 0.75, "number", {"vx": randf_range(-0.8, 0.8), "p0": pos, "size": size})



# ------------------------------------------------------------------ PODERES NUEVOS

func poison_pool(pos: Vector2, r: float, life: float, col := Color(0.35, 0.85, 0.15), hi := Color(0.8, 1.0, 0.35)) -> void:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 0.05, pos.y)
	add_child(root)
	var m := smat("pool", {"color": col, "hi": hi})
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.basis = Basis(Vector3.RIGHT, -PI / 2.0)
	mi.scale = Vector3.ONE * r * 2.3
	root.add_child(mi)
	var em := emitter(col.lerp(hi, 0.4), 12, 0.9, 0.5, 1.4)
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	em.emission_ring_axis = Vector3.UP
	em.emission_ring_radius = r * 0.8
	em.emission_ring_inner_radius = 0.0
	em.emission_ring_height = 0.1
	em.position.y = 0.1
	root.add_child(em)
	var li := OmniLight3D.new()
	li.light_color = col.lightened(0.2)
	li.light_energy = 1.2
	li.omni_range = r * 2.2
	li.position.y = 0.8
	root.add_child(li)
	add(root, life, "pool", {"mat": m, "em": em, "light": li})


func crack_line(pos: Vector2, dir: Vector2, length: float, dur: float) -> void:
	var m := smat("crack", {"progress": 0.0})
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := pos + dir * length / 2.0
	mi.position = Vector3(c.x, 0.055, c.y)
	mi.basis = Basis(Vector3.UP, -dir.angle()) * Basis(Vector3.RIGHT, -PI / 2.0)
	mi.scale = Vector3(length, 2.4, 1.0)
	add_child(mi)
	add(mi, dur, "crack")
	flash_light(Vector3(pos.x, 0.8, pos.y) + Vector3(dir.x, 0, dir.y) * length * 0.35, Color(1.0, 0.55, 0.15), 2.5, 7.0, 0.5)


## Agujero negro: nucleo oscuro, anillos morados que giran y polvo que cae hacia dentro.
func black_hole(pull: float) -> Node3D:
	var root := Node3D.new()
	var core := MeshInstance3D.new()
	core.mesh = _sphere
	core.material_override = _flat_mat(Color(0.04, 0.0, 0.09))
	core.scale = Vector3.ONE * 1.7
	core.position.y = 1.3
	core.name = "core"
	root.add_child(core)
	var cols := [Color(0.85, 0.5, 1.0), Color(0.55, 0.15, 0.95), Color(0.35, 0.05, 0.6)]
	for k in range(3):
		var tm := TorusMesh.new()
		tm.inner_radius = 1.0 + 0.45 * k
		tm.outer_radius = tm.inner_radius + 0.2 - 0.04 * k
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = _flat_mat(cols[k])
		mi.position.y = 1.3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "ring%d" % k
		root.add_child(mi)
	var floor_mi := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = pull
	disc.bottom_radius = pull
	disc.height = 0.02
	floor_mi.mesh = disc
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color = Color(0.2, 0.0, 0.35, 0.35 if pull < 7.5 else 0.2)
	floor_mi.material_override = fm
	floor_mi.position.y = 0.06
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(floor_mi)
	var em := emitter(Color(0.75, 0.4, 1.0), 40, 0.7, 0.3, 0.0)
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	em.emission_ring_axis = Vector3.UP
	em.emission_ring_radius = pull
	em.emission_ring_inner_radius = pull * 0.6
	em.emission_ring_height = 0.6
	em.position.y = 1.0
	em.local_coords = true
	em.gravity = Vector3.ZERO
	em.initial_velocity_min = 0.0
	em.initial_velocity_max = 0.0
	em.radial_accel_min = -pull * 5.0
	em.radial_accel_max = -pull * 3.5
	em.tangential_accel_min = 6.0
	em.tangential_accel_max = 9.0
	root.add_child(em)
	return root


func black_hole_step(node: Node3D, t: float, dur: float, delta: float, big := 1.0) -> void:
	var grow := minf(1.0, t / 0.25)
	var shrink := clampf((dur - t) / 0.2, 0.3, 1.0) * big
	node.get_node("core").scale = Vector3.ONE * 1.7 * grow * shrink * (1.0 + 0.08 * sin(t * 18.0))
	for k in range(3):
		var r: Node3D = node.get_node("ring%d" % k)
		r.rotation = Vector3(0.35 * sin(t * 2.0 + k), r.rotation.y + delta * (9.0 - 2.0 * k), 0.3 * cos(t * 2.4 + k))
		r.scale = Vector3.ONE * grow * shrink


func _flame_jet(length: float, half: float, amount: int, size: float, life: float, cols: Array, up: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3(0, 0, 1)
	p.spread = rad_to_deg(half) * 0.75
	p.flatness = 0.75
	p.initial_velocity_min = length / life * 0.75
	p.initial_velocity_max = length / life * 1.15
	p.gravity = Vector3(0, up, 0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = size * 0.7
	p.scale_amount_max = size * 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.45))
	curve.add_point(Vector2(0.6, 1.0))
	curve.add_point(Vector2(1, 0.7))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, cols[0])
	grad.set_color(1, cols[cols.size() - 1])
	for i in range(1, cols.size() - 1):
		grad.add_point(float(i) / (cols.size() - 1), cols[i])
	p.color_ramp = grad
	var qm := QuadMesh.new()
	var m := mat("fx_puff", Color.WHITE, false, true)
	m.vertex_color_use_as_albedo = true
	m.billboard_keep_scale = true
	qm.material = m
	p.mesh = qm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func flame_cone(length: float, half: float, blue := false) -> Node3D:
	var root := Node3D.new()
	var body := [Color(1.0, 0.95, 0.6), Color(1.0, 0.62, 0.08), Color(0.92, 0.25, 0.02), Color(0.45, 0.08, 0.02, 0.0)]
	var core := [Color(1.0, 1.0, 0.85), Color(1.0, 0.8, 0.2), Color(1.0, 0.45, 0.02, 0.0)]
	if blue:
		body = [Color(0.85, 0.97, 1.0), Color(0.25, 0.72, 1.0), Color(0.12, 0.3, 0.95), Color(0.12, 0.05, 0.45, 0.0)]
		core = [Color(1.0, 1.0, 1.0), Color(0.6, 0.92, 1.0), Color(0.2, 0.55, 1.0, 0.0)]
	root.add_child(_flame_jet(length, half, 170 if blue else 130, 1.45, 0.45, body, 1.5))
	root.add_child(_flame_jet(length * 1.1, half, 18, 1.7, 0.8, [Color(0.2, 0.16, 0.14, 0.0), Color(0.2, 0.17, 0.16, 0.45), Color(0.15, 0.14, 0.14, 0.0)], 3.0))
	root.add_child(_flame_jet(length * 0.5, half * 0.5, 30, 0.6, 0.25, core, 0.0))
	if blue:
		# gira con el heroe: el chorro tiene que moverse entero, si no parecen nubes sueltas
		for j in root.get_children():
			j.local_coords = true
	var li := OmniLight3D.new()
	li.light_color = Color(0.35, 0.65, 1.0) if blue else Color(1.0, 0.55, 0.2)
	li.light_energy = 1.3
	li.omni_range = length * 1.1
	li.position = Vector3(0, 0.3, length * 0.4)
	root.add_child(li)
	return root


## Chorro de vapor a presion, recto y estrecho.
func steam_jet(length: float) -> Node3D:
	var root := Node3D.new()
	root.add_child(_flame_jet(length, 0.07, 60, 1.25, 0.42, [Color(1.0, 1.0, 1.0, 0.9), Color(0.93, 0.95, 0.98, 0.75), Color(0.8, 0.84, 0.9, 0.0)], 1.2))
	root.add_child(_flame_jet(length * 0.55, 0.04, 16, 0.6, 0.2, [Color(1.0, 0.85, 0.6), Color(1.0, 0.95, 0.9, 0.0)], 0.0))
	return root


var _light_mat: StandardMaterial3D

## Capa dorada para objetos hechos de luz.
func light_mat() -> StandardMaterial3D:
	if _light_mat == null:
		_light_mat = StandardMaterial3D.new()
		_light_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_light_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_light_mat.albedo_color = Color(1.0, 0.86, 0.4, 0.85)
	return _light_mat


func flame_stop(node: Node3D) -> void:
	for ch in node.get_children():
		if ch is CPUParticles3D:
			ch.emitting = false
		elif ch is MeshInstance3D:
			ch.visible = false
		elif ch is OmniLight3D:
			ch.light_energy = 0.0
	var tw := node.create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(node.queue_free)


# ------------------------------------------------------------------ ACTUALIZACION

var fixed_delta := 0.0

func _process(delta: float) -> void:
	delta = fixed_delta if fixed_delta > 0.0 else minf(delta, 0.05)
	var cam := _cam_pos()
	for e in items:
		e.t += delta
		var pr: float = clampf(e.t / e.dur, 0.0, 1.0)
		var n: Node3D = e.node
		match e.kind:
			"slash":
				var sp: float = clampf(e.t / e.sweep, 0.0, 1.0)
				var prog := 1.0 - pow(1.0 - sp, 2.2)
				var fd := 1.0 - clampf((e.t - e.sweep) / (e.dur - e.sweep), 0.0, 1.0)
				for l in e.layers:
					var m: ShaderMaterial = l.material_override
					m.set_shader_parameter("progress", prog * 1.08)
					m.set_shader_parameter("fade", fd)
			"ring":
				var m2: ShaderMaterial = n.material_override
				m2.set_shader_parameter("radius", 0.12 + 0.8 * (1.0 - pow(1.0 - pr, 2.5)))
				m2.set_shader_parameter("fade", 1.0 - pr * pr)
			"telegraph":
				var m3: ShaderMaterial = n.material_override
				m3.set_shader_parameter("radius", pr)
				m3.set_shader_parameter("fade", 0.75 + 0.25 * absf(sin(e.t * 14.0)))
			"glow":
				n.scale = e.base * (0.6 + 0.5 * pr)
				_alpha(n, e.col, 1.0 - pr)
			"spark":
				var k := 0.5 + 0.8 * (1.0 - pow(1.0 - pr, 3.0))
				n.scale = Vector3.ONE * e.size * k
				(n.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0 - pr)
			"light":
				(n as OmniLight3D).light_energy = e.energy * (1.0 - pr)
			"fireball_grow":
				n.scale = Vector3.ONE * e.r * 2.0 * (0.4 + 0.75 * (1.0 - pow(1.0 - pr, 2.0)))
				(n.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0 - pr * pr)
			"shard":
				var tt: float = e.t - e.delay
				var up := clampf(tt / 0.1, 0.0, 1.0)
				var down := clampf((e.t - 0.6) / 0.3, 0.0, 1.0)
				n.scale = Vector3(1, maxf(0.01, up * (1.0 - down)), 1)
				n.position.y = e.h * 0.5 * n.scale.y
			"fade_shader":
				(n.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0 - pr)
			"pool":
				var left: float = e.dur - e.t
				var f := clampf(left / 0.7, 0.0, 1.0)
				(e.mat as ShaderMaterial).set_shader_parameter("fade", f)
				(e.light as OmniLight3D).light_energy = 1.2 * f
				if left < 0.9:
					(e.em as CPUParticles3D).emitting = false
			"crack":
				var cm2: ShaderMaterial = n.material_override
				cm2.set_shader_parameter("progress", clampf(e.t / 0.35, 0.0, 1.0))
				cm2.set_shader_parameter("fade", 1.0 - clampf((pr - 0.55) / 0.45, 0.0, 1.0))
			"ring_tex", "fade":
				_alpha(n, e.col, 1.0 - pr)
			"fade_late":
				_alpha(n, e.col, 1.0 - clampf((pr - 0.6) / 0.4, 0.0, 1.0))
			"number":
				var lb := n as Label3D
				var pop := 1.0 + (0.5 * (1.0 - pr * 6.0) if pr < 0.16 else 0.0)
				lb.pixel_size = 0.008 * e.size * pop
				lb.position = e.p0 + Vector3(e.vx * pr, 1.4 * pr - 0.6 * pr * pr, 0)
				var c: Color = lb.modulate
				c.a = 1.0 - maxf(0.0, pr - 0.6) / 0.4
				lb.modulate = c
				lb.outline_modulate.a = c.a
	var alive: Array = []
	for e in items:
		if e.t < e.dur:
			alive.append(e)
		else:
			if e.node is Label3D:
				labels.erase(e.node)
			if e.node is OmniLight3D:
				lights.erase(e.node)
			e.node.queue_free()
	items = alive
	# estelas
	var keep: Array = []
	for tr in trails:
		var valid: bool = is_instance_valid(tr.target) and tr.target.is_inside_tree() and tr.target.visible
		if valid:
			var gp: Vector3 = (tr.target as Node3D).global_transform * tr.offset
			tr.pts.push_front(gp)
			if tr.pts.size() > tr.max:
				tr.pts.pop_back()
		else:
			tr.dying += delta
			if tr.pts.size() > 0:
				tr.pts.pop_back()
		_build_ribbon(tr.node.mesh, tr.pts, tr.w, cam)
		if valid or (tr.pts.size() > 1 and tr.dying < 1.0):
			keep.append(tr)
		else:
			tr.node.queue_free()
	trails = keep


func _alpha(n: Node3D, col: Color, a: float) -> void:
	if n is MeshInstance3D and n.material_override is StandardMaterial3D:
		n.material_override.albedo_color = Color(col, col.a * a)
