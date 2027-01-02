extends RefCounted
## Vestuario del heroe: cada pieza equipada (casco, armadura, guantes, botas) cambia su zona del
## cuerpo segun rama y rareza. Se combinan partes de los modelos (todos comparten esqueleto),
## se recolorean por material (tela, cuero, metal) y se anaden placas, capas, cuernos, alas...
## Las piezas extra se modelan en la pose T del modelo y se cuelgan del hueso que toca.

const CAPES := "res://assets/sprites/capes/%s_%d.png"

# ------------------------------------------------------------------ MATERIAL

const CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D pal : source_color, filter_linear, repeat_disable;
uniform sampler2D matcap : filter_linear, repeat_disable;
uniform bool use_pal = true;
uniform bool uv2_mode = false;
uniform float shine = 1.0;
void fragment() {
	vec4 p = COLOR;
	// los colores por vertice vienen en sRGB: el renderizador de movil trabaja en lineal
	if (!OUTPUT_IS_SRGB) {
		p.rgb = mix(pow((p.rgb + 0.055) / 1.055, vec3(2.4)), p.rgb / 12.92, lessThan(p.rgb, vec3(0.04045)));
	}
	if (use_pal) {
		p = texture(pal, uv2_mode ? UV2 : UV);
	}
	// alfa = clase de material: 0 tela o cuero, 0.5 gema que brilla, 1 metal
	float metal = smoothstep(0.62, 0.95, p.a);
	float gem = (uv2_mode) ? 0.0 : smoothstep(0.3, 0.45, p.a) * (1.0 - smoothstep(0.55, 0.7, p.a));
	if (uv2_mode) metal = p.a;
	vec3 n = normalize(NORMAL);
	float mc = texture(matcap, vec2(n.x, -n.y) * 0.48 + 0.5).r;
	vec3 c = p.rgb;
	ALBEDO = mix(c, c * (0.38 + 0.95 * mc), metal);
	float hot = smoothstep(0.62, 1.0, mc);
	float pulse = 0.85 + 0.15 * sin(TIME * 2.6);
	EMISSION = metal * shine * (c * mc * 0.22 + mix(c, vec3(1.0), 0.45) * hot * 0.55)
		+ gem * c * (0.75 + 0.9 * mc) * pulse;
	ROUGHNESS = mix(0.88, 0.38, metal);
	SPECULAR = mix(0.25, 0.6, metal);
	RIM = mix(0.16, 0.3, metal);
	RIM_TINT = 0.5;
}
"""

static var _shader: Shader
static var _cache := {}


static func material(pal: Texture2D, uv2 := false) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("matcap", load("res://assets/sprites/matcap_metal.png"))
	m.set_shader_parameter("use_pal", pal != null)
	m.set_shader_parameter("uv2_mode", uv2)
	if pal != null:
		m.set_shader_parameter("pal", pal)
	return m


# ------------------------------------------------------------------ COLORES

const CLOTH := 0.0
const GEM := 0.5
const METAL := 1.0

## Metal, metal oscuro, ribete y gema de cada rareza (-1 = sin pieza).
const TIER := {
	-1: {"metal": "8a8780", "metal2": "5d5a55", "trim": "8a8780", "leather": "8a5a3c", "gem": "9aa0a8"},
	0: {"metal": "8f969c", "metal2": "565c63", "trim": "a9845a", "leather": "7b4a2e", "gem": "b9c2c9"},
	1: {"metal": "9dbbdc", "metal2": "3f5f8c", "trim": "e4eef8", "leather": "4e3a34", "gem": "38c8ff"},
	2: {"metal": "7d63b8", "metal2": "3b2a66", "trim": "f0c8ff", "leather": "35223f", "gem": "f04aff"},
	3: {"metal": "ffc23a", "metal2": "b8701a", "trim": "fff0b8", "leather": "4a2416", "gem": "58f0ff"},
}
## Tela principal y secundaria por rama: sin pieza, comun, raro, epico, legendario.
const CLOTHS := {
	"novato": [["c9b48c", "7d6a50"], ["8c7a52", "4f4638"], ["2f6fb0", "24344f"], ["6a35b0", "2a1c48"], ["a81f30", "3a1420"]],
	"knight": [["d2c4a4", "6d6252"], ["8a6b45", "474038"], ["2560b8", "20304e"], ["5b2aa8", "281a48"], ["b8182a", "3a1018"]],
	"barbarian": [["8b6a4a", "6b6058"], ["7a5a3e", "5f544a"], ["456a86", "3a4650"], ["6b3a98", "33244a"], ["8c2418", "3c1a14"]],
	"rogue": [["8a8f78", "57503f"], ["4c6b4a", "3f3a30"], ["17706f", "1f3a44"], ["4a2590", "241838"], ["2a2632", "17151d"]],
	"mage": [["9a90a8", "56506a"], ["6a5f86", "3a3556"], ["2a58b8", "1c2c5c"], ["7426b8", "30144e"], ["24308c", "141a46"]],
	"necro": [["8f8a96", "4e4a56"], ["565a66", "35343e"], ["34506a", "1e2c3c"], ["4a1e78", "1e0f36"], ["1a2026", "0f1216"]],
	"ranger": [["e0d2b8", "6e5a48"], ["9a6c42", "4c3a2c"], ["3a6a86", "28343e"], ["6a3488", "2c2040"], ["3a2620", "1b1413"]],
}
const GLOW := {"necro": "4affa0", "novato": "58f0ff", "knight": "ff5a3a", "barbarian": "ff7a1a", "rogue": "b44aff", "mage": "58e8ff", "ranger": "ffb43a"}
const FUR := ["8a7a6c", "6f6358", "5b6a78", "e8dcf4", "f2e6d0"]


static func hx(s: String) -> Color:
	return Color.html(s)


## Colores de una pieza: papel -> [color, clase de material]
static func colors(cls: String, r: int) -> Dictionary:
	var t: Dictionary = TIER[r]
	var cl: Array = CLOTHS[cls][r + 1]
	var gem := hx(GLOW[cls]) if r == 3 else hx(t.gem)
	return {
		"cloth": [hx(cl[0]), CLOTH], "cloth2": [hx(cl[1]), CLOTH], "leather": [hx(t.leather), CLOTH],
		"metal": [hx(t.metal), METAL], "metal2": [hx(t.metal2), METAL], "trim": [hx(t.trim), METAL],
		"gem": [gem, GEM if r >= 1 else CLOTH], "fur": [hx(FUR[r + 1]), CLOTH],
		"white": [hx("f3efe6"), CLOTH], "bone": [hx("efe3cb"), CLOTH], "ivory": [hx("fff6e0"), METAL if r == 3 else CLOTH],
		"red": [hx("c8202c"), CLOTH],
	}


## Que es cada casilla (columna, fila) de la paleta de cada modelo. Lo que no esta se deja igual (piel, pelo, ojos).
const CELLS := {
	"Knight": {"30": "metal", "70": "trim", "40": "metal2", "60": "leather", "71": "cloth2", "21": "trim", "01": "cloth", "11": "white"},
	"Barbarian": {"60": "leather", "61": "leather", "51": "leather", "72": "metal2", "21": "fur", "70": "fur", "71": "cloth2", "32": "leather", "30": "metal", "31": "metal", "01": "metal2", "13": "bone"},
	"Rogue": {"01": "cloth", "11": "cloth2", "72": "leather", "50": "leather", "60": "leather", "71": "cloth2", "32": "leather", "30": "metal"},
	"Mage": {"01": "cloth", "71": "cloth2", "50": "leather", "40": "trim", "30": "trim", "11": "cloth", "32": "leather", "22": "cloth2", "02": "white"},
	"Necromancer": {"22": "cloth", "52": "cloth2", "51": "leather", "30": "trim", "31": "metal2", "62": "cloth2", "11": "bone", "21": "leather"},
	"Ranger": {"60": "cloth", "50": "cloth", "70": "leather", "72": "leather", "11": "cloth2", "30": "metal", "01": "cloth2", "71": "leather", "32": "leather", "61": "leather", "51": "leather"},
	"Engineer": {"71": "cloth2", "70": "cloth", "01": "cloth", "12": "leather", "40": "leather", "31": "metal", "50": "leather", "30": "metal", "72": "leather", "02": "white", "51": "leather"},
	"Druid": {"12": "cloth2", "01": "cloth", "11": "cloth2", "71": "leather", "50": "leather", "60": "leather", "30": "metal", "21": "bone", "10": "leather"},
	"Skeleton_Warrior": {"30": "metal", "40": "metal2", "62": "leather", "11": "bone", "22": "trim", "60": "leather", "70": "leather"},
	"Skeleton_Rogue": {"22": "cloth", "30": "metal", "60": "leather", "70": "leather"},
}


## Copia de la paleta del modelo con los colores de las piezas. over = papeles que cambian solo aqui.
static func palette(model: String, cols: Dictionary, over := {}) -> ImageTexture:
	var src: Image = _src_image(model)
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var cells: Dictionary = CELLS[model]
	for cy in range(4):
		for cx in range(8):
			var key := "%d%d" % [cx, cy]
			var role: String = over.get(key, cells.get(key, ""))
			for y in range(32):
				var v := y / 31.0
				var col: Color
				if role == "" or not cols.has(role):
					col = src.get_pixel(int((cx + 0.5) / 8.0 * src.get_width()), int((cy + (y + 0.5) / 32.0) / 4.0 * src.get_height()))
					col.a = 0.0
				else:
					var b: Color = cols[role][0]
					var a: float = cols[role][1]
					# degradado del estilo original: claro arriba y sombra fria abajo
					col = b.lightened(0.2 * (1.0 - v / 0.4)) if v < 0.4 else b.lerp(b.darkened(0.55).lerp(Color("#1a1030"), 0.12), (v - 0.4) / 0.6)
					col.a = a
				img.fill_rect(Rect2i(cx * 16, cy * 32 + y, 16, 1), col)
	return ImageTexture.create_from_image(img)


static func _src_image(model: String) -> Image:
	var key := "src_" + model
	if not _cache.has(key):
		var n: Node = Models.scene("chars/%s.glb" % model).instantiate()
		var mi: MeshInstance3D = Models.meshes(n)[0]
		var img: Image = (mi.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture.get_image()
		if img.is_compressed():
			img.decompress()
		n.free()
		_cache[key] = img
	return _cache[key]


# ------------------------------------------------------------------ QUE LLEVA CADA RAMA

const HEAD := {"novato": "Knight", "knight": "Knight", "barbarian": "Barbarian", "rogue": "Rogue", "mage": "Mage", "ranger": "Ranger", "necro": "Necromancer"}
## Modelo del torso, brazos y piernas por rareza: [sin pieza, comun, raro, epico, legendario]
const BODY := {
	"novato": ["Ranger", "Engineer", "Knight", "Knight", "Knight"],
	"knight": ["Ranger", "Engineer", "Knight", "Knight", "Knight"],
	"barbarian": ["Barbarian", "Barbarian", "Barbarian", "Barbarian", "Barbarian"],
	"rogue": ["Ranger", "Rogue", "Rogue", "Rogue", "Rogue"],
	"mage": ["Ranger", "Mage", "Mage", "Mage", "Mage"],
	"necro": ["Necromancer", "Necromancer", "Necromancer", "Necromancer", "Necromancer"],
	"ranger": ["Ranger", "Engineer", "Ranger", "Ranger", "Ranger"],
}
const ARMS := {
	"novato": ["Mage", "Rogue", "Knight", "Knight", "Knight"],
	"knight": ["Mage", "Rogue", "Knight", "Knight", "Knight"],
	"barbarian": ["Barbarian", "Barbarian", "Barbarian", "Barbarian", "Barbarian"],
	"rogue": ["Mage", "Rogue", "Rogue", "Rogue", "Rogue"],
	"mage": ["Mage", "Mage", "Mage", "Mage", "Mage"],
	"necro": ["Necromancer", "Necromancer", "Necromancer", "Necromancer", "Necromancer"],
	"ranger": ["Mage", "Ranger", "Ranger", "Ranger", "Ranger"],
}
const LEGS := {
	"novato": ["Druid", "Rogue", "Knight", "Knight", "Knight"],
	"knight": ["Druid", "Rogue", "Knight", "Knight", "Knight"],
	"barbarian": ["Druid", "Barbarian", "Barbarian", "Knight", "Knight"],
	"rogue": ["Druid", "Rogue", "Rogue", "Rogue", "Rogue"],
	"mage": ["Druid", "Mage", "Mage", "Mage", "Mage"],
	"necro": ["Necromancer", "Necromancer", "Necromancer", "Necromancer", "Necromancer"],
	"ranger": ["Druid", "Ranger", "Ranger", "Ranger", "Ranger"],
}


var cls := ""
var skin := {}               # traje elegido (Data.SKINS): manda sobre los colores del equipo
var tier := {}               # casco, armadura, guantes, botas -> rareza (-1 si no hay)
var skel: Skeleton3D
var shadow := true
var out: Array = []          # MeshInstance3D creados
var pal_cache := {}
var acc := {}                # hueso -> Mesher
var c_head: Dictionary
var c_body: Dictionary
var c_arm: Dictionary
var c_leg: Dictionary


## Viste el esqueleto. Devuelve los MeshInstance3D del cuerpo.
func dress(skeleton: Skeleton3D, hero: String, gear: Dictionary, with_shadow := true, only := "") -> Array:
	skel = skeleton
	cls = hero
	tier = gear
	shadow = with_shadow
	var tb: int = tier.armadura
	var ta: int = tier.guantes
	var tl: int = tier.botas
	c_head = _suit(colors(cls, tier.casco))
	c_body = _suit(colors(cls, tb))
	c_arm = _suit(colors(cls, ta))
	c_leg = _suit(colors(cls, tl))
	if only == "" or only == "armadura":
		_part(BODY[cls][tb + 1], "Body", c_body, _body_over(tb))
		if tb >= 1:
			_cape(tb)
		if cls == "ranger" and only == "":
			_bandolier(tb)
		_armor_extras(tb)
	if only == "" or only == "guantes":
		# las mangas siguen a la armadura; manos y brazales, a los guantes
		var ac := c_arm.duplicate()
		var am: String = ARMS[cls][ta + 1]
		ac["cloth"] = c_body.cloth
		ac["cloth2"] = c_body.cloth2
		for s in ["ArmLeft", "ArmRight"]:
			_part(am, s, ac, _arm_over(am, ta))
		_glove_extras(ta)
	if only == "" or only == "botas":
		var lc := c_leg.duplicate()
		lc["cloth"] = c_body.cloth2
		lc["cloth2"] = c_body.cloth2
		var lm: String = LEGS[cls][tl + 1]
		for s in ["LegLeft", "LegRight"]:
			_part(lm, s, lc, {"71": "cloth2"})
		_boot_extras(tl)
	if only == "" or only == "casco":
		_helmet(tier.casco, only == "")
	_flush()
	return out


## Colores del traje encima de los del equipo; la forma sigue siendo la de cada pieza.
func _suit(c: Dictionary) -> Dictionary:
	if skin.is_empty():
		return c
	for k in skin.col:
		if c.has(k):
			c[k] = [hx(skin.col[k]), c[k][1] if k != "gem" else GEM]
	return c


## La capa bordada se tiñe: la tela toma el color del traje y el bordado, el del ribete.
func _cape_tex(r: int) -> Texture2D:
	var src: Texture2D = load(CAPES % [cls, r])
	if skin.is_empty():
		return src
	var key := "cape_%s_%d_%s" % [cls, r, skin.name]
	if not _cache.has(key):
		var img: Image = src.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(128, 128, Image.INTERPOLATE_BILINEAR)
		var cloth := hx(skin.col.cloth)
		var trim := hx(skin.col.trim)
		for y in range(128):
			for x in range(128):
				var p := img.get_pixel(x, y)
				var base := cloth if p.a < 0.25 else trim
				var v := clampf(p.v / (0.66 if p.a < 0.25 else 0.9), 0.55, 1.15)
				img.set_pixel(x, y, Color(base.r * v, base.g * v, base.b * v, p.a))
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


func _body_over(r: int) -> Dictionary:
	match cls:
		"necro":
			if r == 3:
				return {"52": "metal2", "11": "ivory"}
		"knight", "novato":
			if r >= 1:
				# peto claro y faldar de tela
				return {"71": "cloth", "70": "trim", "01": "metal", "11": "metal"}
		"barbarian":
			return {"30": "trim"}
		"ranger":
			if r >= 1:
				return {"00": "leather"}
	return {}


func _arm_over(model: String, r: int) -> Dictionary:
	if model == "Mage":
		return {"40": "trim"} if r >= 0 else {"40": "cloth2"}
	if model == "Knight":
		return {"60": "cloth"}
	if model == "Barbarian" and r >= 1:
		return {"51": "metal2", "60": "leather", "72": "metal"}
	if r >= 1 and model == "Rogue":
		return {"72": "leather", "50": "metal2"}
	if r >= 1 and model == "Ranger":
		return {"70": "metal2"}
	return {}


# ------------------------------------------------------------------ PARTES DE LOS MODELOS

func _find(model: String, suffix: String) -> MeshInstance3D:
	var key := "scene_" + model
	if not _cache.has(key):
		_cache[key] = Models.scene("chars/%s.glb" % model).instantiate()
	for mi in Models.meshes(_cache[key]):
		if String(mi.name).ends_with("_" + suffix):
			return mi
	return null


func _pal(model: String, cols: Dictionary, over: Dictionary) -> ImageTexture:
	var key := model + str(over) + str(cols.hash())
	if not pal_cache.has(key):
		pal_cache[key] = palette(model, cols, over)
	return pal_cache[key]


func _part(model: String, suffix: String, cols: Dictionary, over := {}, mesh: Mesh = null) -> MeshInstance3D:
	var src := _find(model, suffix)
	var mi := MeshInstance3D.new()
	mi.name = "%s_%s" % [model, suffix]
	mi.mesh = mesh if mesh != null else src.mesh
	mi.skin = src.skin
	var m := material(_pal(model, cols, over))
	if src.skin == null:
		# casco o capucha suelta: cuelga de la cabeza
		var ba := _bone("head")
		ba.add_child(mi)
	else:
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
	_finish(mi, m)
	return mi


func _finish(mi: MeshInstance3D, m: Material) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(mi.mesh.get_surface_count()):
		mi.set_surface_override_material(i, m)
	out.append(mi)


func _bone(bone: String) -> BoneAttachment3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skel.add_child(ba)
	return ba


## Solo los triangulos cuya casilla de paleta pasa el filtro (para sacar la capucha o las astas de una cabeza).
static func submesh(mesh: Mesh, key: String, keep: Callable) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var am := ArrayMesh.new()
	for s in range(mesh.get_surface_count()):
		var arr := mesh.surface_get_arrays(s)
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var ps: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var keep_ix := PackedInt32Array()
		for i in range(0, ix.size(), 3):
			var u := (uv[ix[i]] + uv[ix[i + 1]] + uv[ix[i + 2]]) / 3.0
			var p := (ps[ix[i]] + ps[ix[i + 1]] + ps[ix[i + 2]]) / 3.0
			if keep.call("%d%d" % [int(fposmod(u.x, 1.0) * 8), int(fposmod(u.y, 1.0) * 4)], p):
				keep_ix.append_array(PackedInt32Array([ix[i], ix[i + 1], ix[i + 2]]))
		if keep_ix.is_empty():
			continue
		arr[Mesh.ARRAY_INDEX] = keep_ix
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cache[key] = am
	return am


## Capa bordada: a la malla se le da una UV2 plana segun su forma en reposo.
func _cape(r: int) -> void:
	var src := _find("Knight", "Cape")
	if not _cache.has("cape_mesh"):
		var arr := src.mesh.surface_get_arrays(0)
		var ps: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv := PackedVector2Array()
		for p in ps:
			uv.append(Vector2((0.49 - p.x) / 0.98, (1.24 - p.y) / 1.15))
		arr[Mesh.ARRAY_TEX_UV2] = uv
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_cache["cape_mesh"] = am
	var mi := MeshInstance3D.new()
	mi.name = "Cape"
	mi.mesh = _cache["cape_mesh"]
	mi.skin = src.skin
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	_finish(mi, material(_cape_tex(r), true))


# ------------------------------------------------------------------ GEOMETRIA EXTRA

class Mesher:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()

	func tri(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ca: Color, cb: Color, cd: Color) -> void:
		var g := (b - a).cross(d - a)
		if g.length_squared() < 1e-12:
			return
		if g.dot(na + nb + nd) > 0.0:
			var t := b; b = d; d = t
			var tn := nb; nb = nd; nd = tn
			var tc := cb; cb = cd; cd = tc
		v.append_array(PackedVector3Array([a, b, d]))
		n.append_array(PackedVector3Array([na, nb, nd]))
		c.append_array(PackedColorArray([ca, cb, cd]))


func _m(bone: String) -> Mesher:
	if not acc.has(bone):
		acc[bone] = Mesher.new()
	return acc[bone]


func _flush() -> void:
	if acc.is_empty():
		return
	var mat := material(null)
	for bone in acc.keys():
		var me: Mesher = acc[bone]
		if me.v.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = me.v
		arr[Mesh.ARRAY_NORMAL] = me.n
		arr[Mesh.ARRAY_COLOR] = me.c
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = "extra_" + String(bone).replace(".", "_")
		mi.mesh = am
		var ba := _bone(bone)
		ba.add_child(mi)
		mi.transform = skel.get_bone_global_rest(skel.find_bone(bone)).affine_inverse()
		_finish(mi, mat)
	acc.clear()


static func _shade(col: Array, k: float) -> Color:
	var c: Color = col[0]
	c = c.darkened((1.0 - k) * 0.5) if k < 1.0 else c.lightened(minf(k - 1.0, 0.5))
	c.a = col[1]
	return c


## Superficie de revolucion. prof = [(radio, altura)...]; xf la coloca; sq aplasta x/z; a0..a1 permite arcos.
func _lathe(bone: String, xf: Transform3D, prof: Array, col: Array, seg := 20, sq := Vector2.ONE, a0 := 0.0, a1 := TAU) -> void:
	var me := _m(bone)
	var ymin := 1e9
	var ymax := -1e9
	for p in prof:
		ymin = minf(ymin, p.y)
		ymax = maxf(ymax, p.y)
	var nb := xf.basis.inverse().transposed()
	for i in range(prof.size() - 1):
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		var d := p1 - p0
		if d.length() < 1e-5:
			continue
		var nn := Vector2(d.y, -d.x).normalized()
		# perfil curvo: se suaviza la union con el tramo vecino; en los cantos queda arista
		var n0 := nn
		var n1 := nn
		if i > 0:
			var dp: Vector2 = p0 - prof[i - 1]
			var np := Vector2(dp.y, -dp.x).normalized()
			if np.dot(nn) > 0.75:
				n0 = (np + nn).normalized()
		if i < prof.size() - 2:
			var dq: Vector2 = prof[i + 2] - p1
			var nq := Vector2(dq.y, -dq.x).normalized()
			if nq.dot(nn) > 0.75:
				n1 = (nq + nn).normalized()
		var c0 := _shade(col, lerpf(0.55, 1.12, (p0.y - ymin) / maxf(ymax - ymin, 1e-4)))
		var c1 := _shade(col, lerpf(0.55, 1.12, (p1.y - ymin) / maxf(ymax - ymin, 1e-4)))
		for k in range(seg):
			var t0 := lerpf(a0, a1, float(k) / seg)
			var t1 := lerpf(a0, a1, float(k + 1) / seg)
			var q: Array = []
			var ns: Array = []
			for e in [[p0, t0, n0], [p1, t0, n1], [p1, t1, n1], [p0, t1, n0]]:
				q.append(xf * Vector3(e[0].x * cos(e[1]) * sq.x, e[0].y, e[0].x * sin(e[1]) * sq.y))
				ns.append((nb * Vector3(e[2].x * cos(e[1]) / sq.x, e[2].y, e[2].x * sin(e[1]) / sq.y)).normalized())
			me.tri(q[0], q[1], q[2], ns[0], ns[1], ns[2], c0, c1, c1)
			me.tri(q[0], q[2], q[3], ns[0], ns[2], ns[3], c0, c1, c0)


## Anillo (ribete) siguiendo una lista de puntos.
func _tube(bone: String, pts: Array, radii: Array, col: Array, seg := 8, closed := false, flat := 1.0) -> void:
	var me := _m(bone)
	var n := pts.size()
	var rings: Array = []
	var ref := Vector3.UP
	for i in range(n):
		var a: Vector3 = pts[(i - 1 + n) % n] if closed or i > 0 else pts[i]
		var b: Vector3 = pts[(i + 1) % n] if closed or i < n - 1 else pts[i]
		var dir := (b - a).normalized()
		if absf(dir.dot(ref)) > 0.97:
			ref = Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD
		var u := (ref - dir * ref.dot(dir)).normalized()
		ref = u
		var w := dir.cross(u)
		var ring: Array = []
		for k in range(seg):
			var t := TAU * k / seg
			var o := u * cos(t) * flat + w * sin(t)
			ring.append([pts[i] + o * float(radii[i]), (u * cos(t) / flat + w * sin(t)).normalized()])
		rings.append(ring)
	for i in range(n if closed else n - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[(i + 1) % n]
		for k in range(seg):
			var k2 := (k + 1) % seg
			var q := [r0[k], r1[k], r1[k2], r0[k2]]
			var cs: Array = []
			for e in q:
				cs.append(_shade(col, 0.85 + 0.27 * e[1].y))
			me.tri(q[0][0], q[1][0], q[2][0], q[0][1], q[1][1], q[2][1], cs[0], cs[1], cs[2])
			me.tri(q[0][0], q[2][0], q[3][0], q[0][1], q[2][1], q[3][1], cs[0], cs[2], cs[3])


func _circle(xf: Transform3D, r: float, n: int, sq := Vector2.ONE, a0 := 0.0, a1 := TAU, full := true) -> Array:
	var o: Array = []
	for i in range(n if full else n + 1):
		var t := lerpf(a0, a1, float(i) / n)
		o.append(xf * Vector3(cos(t) * r * sq.x, 0, sin(t) * r * sq.y))
	return o


func _same(v: float, n: int) -> Array:
	var a: Array = []
	a.resize(n)
	a.fill(v)
	return a


## Placa con bisel: contorno 2D en el plano XY de xf, abombada hacia +Z.
func _plate(bone: String, xf: Transform3D, poly: Array, col: Array, thick := 0.04, bevel := 0.03, bulge := 0.0) -> void:
	var me := _m(bone)
	var n := poly.size()
	var c := Vector2.ZERO
	var ymin := 1e9
	var ymax := -1e9
	for p in poly:
		c += p / n
		ymin = minf(ymin, p.y)
		ymax = maxf(ymax, p.y)
	var inner: Array = []
	for p in poly:
		var d: Vector2 = c - p
		inner.append(p + d.normalized() * minf(bevel, d.length() * 0.6))
	var lit := func(y: float) -> Color: return _shade(col, lerpf(0.65, 1.12, (y - ymin) / maxf(ymax - ymin, 1e-4)))
	var top := xf * Vector3(c.x, c.y, thick + bulge)
	for i in range(n):
		var j := (i + 1) % n
		var o0 := xf * Vector3(poly[i].x, poly[i].y, 0)
		var o1 := xf * Vector3(poly[j].x, poly[j].y, 0)
		var i0 := xf * Vector3(inner[i].x, inner[i].y, thick)
		var i1 := xf * Vector3(inner[j].x, inner[j].y, thick)
		var out_dir := xf.basis * Vector3(poly[i].x + poly[j].x - 2.0 * c.x, poly[i].y + poly[j].y - 2.0 * c.y, 0.1)
		var fn := (i0 - o0).cross(o1 - o0).normalized()
		if fn.dot(out_dir) < 0.0:
			fn = -fn
		var ca: Color = lit.call(poly[i].y)
		var cb: Color = lit.call(poly[j].y)
		me.tri(o0, i0, i1, fn, fn, fn, ca, ca, cb)
		me.tri(o0, i1, o1, fn, fn, fn, ca, cb, cb)
		var tn := (i1 - i0).cross(top - i0).normalized()
		if tn.dot(xf.basis.z) < 0.0:
			tn = -tn
		var cc: Color = lit.call(c.y)
		me.tri(i0, i1, top, tn, tn, tn, ca, cb, cc)


## Hoja facetada (pluma, pua, cristal): de base a punta, con canto en el centro.
func _blade(bone: String, base: Vector3, tip: Vector3, side: Vector3, w: float, th: float, col: Array, belly := 0.35) -> void:
	var me := _m(bone)
	var ax := tip - base
	side = (side - ax * side.dot(ax) / ax.length_squared()).normalized()
	var up := ax.normalized().cross(side)
	var mid := base + ax * belly
	var ring := [mid + side * w, mid + up * th, mid - side * w, mid - up * th]
	var rb := [base + side * w * 0.55, base + up * th * 0.7, base - side * w * 0.55, base - up * th * 0.7]
	for i in range(4):
		var j := (i + 1) % 4
		var od: Vector3 = ring[i] + ring[j] - mid * 2.0
		for t in [[ring[i], ring[j], tip], [rb[i], ring[i], ring[j]], [rb[i], ring[j], rb[j]]]:
			var fn: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
			if fn.dot(od) < 0.0:
				fn = -fn
			var ks: Array = []
			for p in t:
				ks.append(_shade(col, lerpf(0.68, 1.15, clampf((p - base).dot(ax) / ax.length_squared(), 0.0, 1.0))))
			me.tri(t[0], t[1], t[2], fn, fn, fn, ks[0], ks[1], ks[2])


## Gema tallada en su engaste, mirando hacia dir.
func _gem(bone: String, p: Vector3, dir: Vector3, r: float, gem: Array, ring: Array) -> void:
	var xf := _aim(p, dir)
	_lathe(bone, xf, [Vector2(r * 1.5, 0), Vector2(r * 1.4, r * 0.5), Vector2(r, r * 0.6), Vector2(r * 0.95, r * 0.3)], ring, 12)
	_lathe(bone, xf, [Vector2(r, r * 0.3), Vector2(r * 0.85, r * 0.8), Vector2(r * 0.35, r * 1.15), Vector2(0.0, r * 1.2)], gem, 6)


## Base cuyo eje Y apunta a dir.
static func _aim(p: Vector3, dir: Vector3) -> Transform3D:
	var y := dir.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.UP).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), p)


## Base para placas: Z hacia fuera, Y hacia arriba.
static func _face(p: Vector3, dir: Vector3, up := Vector3.UP) -> Transform3D:
	var z := dir.normalized()
	var x := up.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), p)


## Cuerno curvo: arranca en p hacia d0 y termina hacia d1.
func _horn(bone: String, p: Vector3, d0: Vector3, d1: Vector3, length: float, r: float, col: Array, ring = null, seg := 9) -> void:
	var pts: Array = []
	var rad: Array = []
	var q := p
	for i in range(seg + 1):
		var t := float(i) / seg
		pts.append(q)
		rad.append(maxf(r * pow(1.0 - t, 0.75), 0.004))
		q += d0.lerp(d1, t).normalized() * length / seg
	_tube(bone, pts, rad, col, 8)
	if ring != null:
		_tube(bone, _circle(_aim(p + d0.normalized() * length * 0.04, d0), r * 1.02, 14), _same(r * 0.2, 14), ring, 6, true)
		_tube(bone, _circle(_aim(pts[3], pts[4] - pts[3]), rad[3], 14), _same(r * 0.12, 14), ring, 6, true)


## Ala de plumas de metal: abanico de hojas desde p.
func _wing(bone: String, p: Vector3, up: Vector3, back: Vector3, size: float, count: int, col: Array, col2: Array, face: Vector3) -> void:
	for i in range(count):
		var t := float(i) / maxf(count - 1, 1)
		var d := up.lerp(back, t).normalized()
		var l := size * (1.0 - 0.42 * t)
		_blade(bone, p + back.normalized() * 0.03 * i, p + back.normalized() * 0.03 * i + d * l, d.cross(face), size * 0.13, size * 0.04, col if i % 2 == 0 else col2, 0.55)


# ------------------------------------------------------------------ ARMADURA

func _armor_extras(r: int) -> void:
	if r < 1:
		if r == 0 and cls in ["knight", "novato", "barbarian"]:
			_pauldrons(0)
		return
	_pauldrons(r)
	var front := _surf_z("body", 0.0, 1.0)
	if r >= 2:
		_chest(r, front)
		_tassets(r)
	if cls in ["mage", "rogue", "necro"]:
		_collar(r)


## Profundidad de la superficie del torso en (x, y), para apoyar adornos encima.
func _surf_z(_what: String, x: float, y: float) -> float:
	var mi := _find(BODY[cls][int(tier.armadura) + 1], "Body")
	var key := "z_%s_%.2f_%.2f" % [mi.name, x, y]
	if _cache.has(key):
		return _cache[key]
	var best := 0.25
	for s in range(mi.mesh.get_surface_count()):
		var arr := mi.mesh.surface_get_arrays(s)
		var ps: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var hit = Geometry3D.ray_intersects_triangle(Vector3(x, y, 2.0), Vector3(0, 0, -1), ps[ix[i]], ps[ix[i + 1]], ps[ix[i + 2]])
			if hit != null:
				best = maxf(best, hit.z)
	_cache[key] = best
	return best


func _pauldrons(r: int) -> void:
	var main: Array = c_body.metal
	var edge: Array = c_body.trim
	var plates := 1
	match cls:
		"mage":
			main = c_body.cloth
		"rogue", "ranger", "necro":
			main = c_body.leather if r < 2 else c_body.metal2
		"barbarian":
			main = c_body.leather if r < 1 else c_body.metal2
	if r >= 2:
		plates = 2
	if r == 3 and cls != "mage":
		plates = 3
	var k := 1.0 + 0.1 * r
	for s in [-1.0, 1.0]:
		var bone := "upperarm.l" if s > 0.0 else "upperarm.r"
		# de abajo hacia arriba: la hombrera de encima monta sobre las otras
		for i in range(plates - 1, -1, -1):
			var rad := (0.185 - 0.014 * i) * k
			var ctr := Vector3(s * (0.31 + 0.085 * i), 1.115, 0.0)
			var ang := deg_to_rad(12.0 - 16.0 * i)
			var xf := Transform3D(Basis(Vector3.FORWARD, -s * ang), ctr)
			var pr: Array = []
			for q in range(6):
				var a := PI * 0.5 * q / 5.0
				pr.append(Vector2(cos(a) * rad, sin(a) * rad * 0.82))
			var col: Array = main if i % 2 == 0 or cls == "mage" else (c_body.metal if r == 3 else main)
			_lathe(bone, xf, pr, col, 18, Vector2(0.86, 1.12))
			_tube(bone, _circle(xf, rad * 1.0, 22, Vector2(0.86, 1.12)), _same(0.017 + 0.004 * r, 22), edge, 6, true)
		var top := Vector3(s * 0.30, 1.115 + 0.15 * k, 0.0)
		match cls:
			"knight", "novato":
				if r == 2:
					_gem(bone, top + Vector3(s * 0.0, 0.0, 0.0), Vector3(-s * 0.2, 1, 0), 0.05, c_body.gem, edge)
				if r == 3:
					_wing(bone, top + Vector3(-s * 0.04, -0.03, -0.02), Vector3(-s * 0.35, 1.0, -0.15), Vector3(-s * 0.1, 0.55, -1.0), 0.36, 4, c_body.metal, c_body.trim, Vector3(1, 0, 0))
					_gem(bone, top + Vector3(0.0, 0.0, 0.07), Vector3(-s * 0.1, 1, 0.6), 0.045, c_body.gem, edge)
			"barbarian":
				# pieles bajo la hombrera y puas encima
				for q in range(11):
					var a := TAU * q / 11.0
					var b := top + Vector3(cos(a) * 0.13, -0.13, sin(a) * 0.17) * k
					_blade(bone, b, b + Vector3(cos(a) * 0.09, -0.05, sin(a) * 0.1) * k, Vector3.UP.cross(Vector3(cos(a), 0, sin(a))), 0.05, 0.025, c_body.fur)
				if r >= 1:
					for q in range(1 + r / 2 * 2 if r > 1 else 1):
						var z := 0.0 if q == 0 else (0.1 if q == 1 else -0.1)
						_horn(bone, top + Vector3(0, -0.03, z), Vector3(-s * 0.1, 1, z * 2.0), Vector3(-s * 0.9, 0.7, z * 2.0), (0.2 + 0.05 * r) * (1.0 if q == 0 else 0.75), 0.045, c_body.bone if r < 3 else c_body.ivory, edge)
			"mage":
				if r >= 2:
					for q in range(r):
						var o := Vector3(-s * 0.03 * q, 0.0, (q - (r - 1) * 0.5) * 0.12)
						_blade(bone, top + o - Vector3(0, 0.03, 0), top + o + Vector3(-s * 0.1, 0.24 - 0.04 * absf(q - (r - 1) * 0.5), o.z * 0.6), Vector3(0, 0, 1), 0.04, 0.035, c_body.gem, 0.4)
				else:
					_gem(bone, top - Vector3(0, 0.02, 0), Vector3(0, 1, 0), 0.04, c_body.gem, edge)
			"necro":
				# hombrera de costillas: puas de hueso que se curvan hacia arriba
				for q in range(1 + r):
					var z3 := (q - r * 0.5) * 0.1
					var l3 := (0.2 + 0.05 * r) * (1.0 - 0.22 * absf(q - r * 0.5))
					_horn(bone, top + Vector3(s * 0.02, -0.05, z3), Vector3(s * 0.55, 1, z3 * 2.0), Vector3(-s * 0.85, 1.0, z3), l3, 0.036, c_body.bone if r < 3 else c_body.ivory, edge if r >= 2 else null)
				if r >= 2:
					_gem(bone, top + Vector3(s * 0.05, -0.06, 0.13), Vector3(s * 0.5, 0.6, 1), 0.04, c_body.gem, edge)
			"rogue":
				if r >= 2:
					for q in range(r):
						var z2 := (q - (r - 1) * 0.5) * 0.12
						_blade(bone, top + Vector3(0, -0.04, z2), top + Vector3(-s * 0.16, 0.2, z2 - 0.08), Vector3(0, 0, 1), 0.035, 0.018, c_body.metal if r == 3 else c_body.trim, 0.3)
			"ranger":
				# remaches y, desde epico, una bala de adorno a cada lado
				for q in range(5):
					var t := (q - 2) * 0.36
					_gem(bone, top + Vector3(s * 0.045, -0.055 - absf(t) * 0.05, t * 0.24), Vector3(s * 0.5, 1, t), 0.017, c_body.trim, c_body.trim)
				if r >= 2:
					_slug(bone, top + Vector3(0, 0.0, 0.03), Vector3(-s * 0.15, 0.5, 1.0), 0.032 + 0.006 * r, 0.16 + 0.02 * r)


func _chest(r: int, z: float) -> void:
	var c := Vector3(0, 0.985, _surf_z("body", 0.0, 0.985) + 0.005)
	var xf := _face(c, Vector3(0, 0.12, 1))
	var g: Array = c_body.gem
	var e: Array = c_body.trim
	match cls:
		"knight", "novato":
			var w := 0.15 + 0.02 * r
			_plate("chest", xf, [Vector2(-w, 0.09), Vector2(-w * 0.45, 0.075), Vector2(0, 0.12), Vector2(w * 0.45, 0.075), Vector2(w, 0.09), Vector2(w * 0.7, -0.05), Vector2(0, -0.17), Vector2(-w * 0.7, -0.05)], e, 0.035, 0.025, 0.01)
			if r == 3:
				for s in [-1.0, 1.0]:
					for i in range(3):
						_blade("chest", c + Vector3(s * 0.1, 0.02 - 0.035 * i, 0.015), c + Vector3(s * (0.3 - 0.05 * i), 0.13 - 0.07 * i, -0.05), Vector3(0, 1, 0), 0.03, 0.02, c_body.metal if i % 2 else e, 0.5)
		"barbarian":
			# craneo de bestia al cinto: colgante con colmillos
			for s in [-1.0, 1.0]:
				_horn("chest", c + Vector3(s * 0.05, 0.02, 0.02), Vector3(s, 0.4, 0.2), Vector3(s * 0.2, 1, 0.1), 0.16, 0.03, c_body.bone if r < 3 else c_body.metal, e)
		"rogue":
			for s in [-1.0, 1.0]:
				_blade("chest", c + Vector3(s * 0.03, -0.02, 0.01), c + Vector3(s * 0.2, 0.12, -0.03), Vector3(0, 1, 0), 0.035, 0.02, e, 0.4)
				_blade("chest", c + Vector3(s * 0.03, -0.03, 0.01), c + Vector3(s * 0.12, -0.14, 0.0), Vector3(1, 0, 0), 0.025, 0.02, c_body.metal, 0.4)
		"mage":
			_tube("chest", _circle(Transform3D(xf.basis * Basis(Vector3.RIGHT, PI / 2.0), c + Vector3(0, 0, 0.012)), 0.1, 20), _same(0.014, 20), e, 6, true)
			for i in range(8):
				var a := TAU * i / 8.0
				var d := xf.basis * Vector3(cos(a), sin(a), 0)
				_blade("chest", c + d * 0.07, c + d * (0.17 if i % 2 == 0 else 0.13), d.cross(xf.basis.z), 0.016, 0.012, e, 0.3)
		"necro":
			# costillar por fuera de la tunica, con el alma atrapada en el centro
			for s in [-1.0, 1.0]:
				for i in range(3):
					var y := 0.075 - 0.075 * i
					_horn("chest", c + Vector3(s * 0.03, y, 0.0), Vector3(s, 0.25, 0.35), Vector3(s * 0.35, -1.0, -0.6), 0.25 - 0.035 * i, 0.024, c_body.bone if r < 3 else c_body.ivory)
			_tube("chest", [c + Vector3(0, 0.12, 0.0), c + Vector3(0, 0.0, 0.01), c + Vector3(0, -0.14, 0.0)], [0.026, 0.03, 0.012], c_body.bone if r < 3 else c_body.ivory, 6)
		"ranger":
			# placa de estrella
			var star: Array = []
			for i in range(10):
				var a := PI / 2.0 + TAU * i / 10.0
				var rr := (0.135 + 0.015 * r) * (1.0 if i % 2 == 0 else 0.46)
				star.append(Vector2(cos(a), sin(a)) * rr)
			star.reverse()
			_plate("chest", xf, star, e, 0.035, 0.02, 0.01)
	_gem("chest", c + Vector3(0, 0.0, 0.03), Vector3(0, 0.12, 1), 0.042 + 0.008 * (r - 2), g, e)


func _tassets(r: int) -> void:
	# faldones a los costados y, en legendario, tambien delante
	var col: Array = c_body.metal
	if cls in ["mage", "ranger", "necro"]:
		col = c_body.cloth
	elif cls == "rogue":
		col = c_body.metal2
	for s in [-1.0, 1.0]:
		for i in range(2 if cls not in ["mage", "necro"] else 1):
			var d := Vector3(s, 0.0, 0.62 - 1.15 * i).normalized()
			var p := Vector3(d.x * 0.37, 0.46, d.z * 0.34)
			var xf := _face(p, d + Vector3(0, 0.28, 0))
			_plate("hips", xf, [Vector2(-0.1, 0.1), Vector2(0.1, 0.1), Vector2(0.115, -0.03), Vector2(0.0, -0.15), Vector2(-0.115, -0.03)], c_body.trim, 0.025, 0.015)
			_plate("hips", Transform3D(xf.basis, xf * Vector3(0, 0, 0.012)), [Vector2(-0.08, 0.085), Vector2(0.08, 0.085), Vector2(0.09, -0.025), Vector2(0.0, -0.12), Vector2(-0.09, -0.025)], col, 0.028, 0.02, 0.012)
	if r == 3:
		var z := _surf_z("body", 0.0, 0.52) + 0.015
		var f := _face(Vector3(0, 0.42, z), Vector3(0, 0.1, 1))
		_plate("hips", f, [Vector2(-0.085, 0.13), Vector2(0.085, 0.13), Vector2(0.1, -0.12), Vector2(0.0, -0.2), Vector2(-0.1, -0.12)], c_body.trim, 0.016, 0.01)
		_plate("hips", Transform3D(f.basis, f * Vector3(0, 0, 0.008)), [Vector2(-0.068, 0.12), Vector2(0.068, 0.12), Vector2(0.08, -0.11), Vector2(0.0, -0.175), Vector2(-0.08, -0.11)], c_body.cloth, 0.016, 0.008)
		_gem("hips", Vector3(0, 0.57, _surf_z("body", 0.0, 0.57) + 0.01), Vector3(0, 0, 1), 0.04, c_body.gem, c_body.trim)


## Cuello alto abierto por delante.
func _collar(r: int) -> void:
	var col: Array = c_body.cloth2 if cls == "rogue" else c_body.cloth
	var h := 0.1 + 0.035 * r
	var xf := Transform3D(Basis(), Vector3(0, 1.17, -0.02))
	var a0 := PI * 0.75
	var a1 := PI * 2.25
	_lathe("chest", xf, [Vector2(0.27, 0), Vector2(0.33, h * 0.5), Vector2(0.43, h)], col, 18, Vector2(1.05, 0.95), a0, a1)
	_tube("chest", _circle(Transform3D(Basis(), xf.origin + Vector3(0, h, 0)), 0.43, 18, Vector2(1.05, 0.95), a0, a1, false), _same(0.016, 19), c_body.trim, 6)


# ------------------------------------------------------------------ GUANTES Y BOTAS

func _glove_extras(r: int) -> void:
	if r < 1:
		return
	var main: Array = c_arm.metal if cls in ["knight", "novato", "barbarian"] else c_arm.metal2
	if cls == "mage":
		main = c_arm.trim if r == 1 else c_arm.metal
	for s in [-1.0, 1.0]:
		var bone := "lowerarm.l" if s > 0.0 else "lowerarm.r"
		# manopla acampanada hacia el codo
		var xf := Transform3D(Basis(Vector3(0, 0, 1), Vector3(-s, 0, 0), Vector3(0, -s, 0)).orthonormalized(), Vector3(s * 0.72, 1.105, 0.0))
		var flare := 0.012 * r
		# la manga del mago es mas ancha
		var wd := 0.03 if cls == "mage" else 0.0
		flare += wd
		_lathe(bone, xf, [Vector2(0.115 + wd, 0.0), Vector2(0.135 + wd, 0.03), Vector2(0.14 + wd, 0.1), Vector2(0.165 + flare, 0.17 + 0.02 * r)], main, 18)
		_tube(bone, _circle(Transform3D(xf.basis, xf * Vector3(0, 0.17 + 0.02 * r, 0)), 0.165 + flare, 20), _same(0.016 + 0.002 * r, 20), c_arm.trim, 6, true)
		_tube(bone, _circle(Transform3D(xf.basis, xf * Vector3(0, 0.02, 0)), 0.13 + wd, 18), _same(0.014, 18), c_arm.trim, 6, true)
		if r >= 2:
			_gem(bone, Vector3(s * 0.655, 1.105 + 0.135 + wd, 0.0), Vector3(0, 1, 0), 0.035, c_arm.gem, c_arm.trim)
		if r == 3:
			for i in range(3):
				var b := Vector3(s * (0.62 - 0.05 * i), 1.105 + 0.12, 0.0)
				for z in [-1.0, 1.0]:
					var d := Vector3(0, 0.75, z).normalized()
					_blade(bone, Vector3(b.x, 1.105, 0) + d * 0.13, Vector3(b.x - s * 0.13, 1.105, 0) + d * (0.25 - 0.03 * i), Vector3(1, 0, 0), 0.03, 0.014, c_arm.metal if i % 2 else c_arm.trim, 0.35)


func _boot_extras(r: int) -> void:
	if r < 1:
		return
	var main: Array = c_leg.metal if cls in ["knight", "novato", "barbarian"] else c_leg.metal2
	if cls == "mage":
		main = c_leg.trim if r == 1 else c_leg.metal
	for s in [-1.0, 1.0]:
		var side := "l" if s > 0.0 else "r"
		var bone := "lowerleg." + side
		var c := Vector3(s * 0.17, 0.0, -0.005)
		# caña con borde
		_lathe(bone, Transform3D(Basis(), c + Vector3(0, 0.2, 0)), [Vector2(0.118, 0.0), Vector2(0.126, 0.06), Vector2(0.148, 0.13)], main, 18)
		_tube(bone, _circle(Transform3D(Basis(), c + Vector3(0, 0.33, 0)), 0.148, 20), _same(0.015 + 0.002 * r, 20), c_leg.trim, 6, true)
		# rodillera
		var kx := _face(c + Vector3(0, 0.33, 0.135), Vector3(0, 0.15, 1))
		var kw := 0.075 + 0.008 * r
		_plate(bone, kx, [Vector2(-kw, 0.03), Vector2(0, 0.1 + 0.015 * r), Vector2(kw, 0.03), Vector2(kw * 0.6, -0.07), Vector2(0, -0.12), Vector2(-kw * 0.6, -0.07)], c_leg.trim if r == 1 else c_leg.metal, 0.03, 0.022, 0.02)
		if r >= 2:
			_gem(bone, kx * Vector3(0, 0, 0.04), kx.basis.z, 0.026, c_leg.gem, c_leg.trim)
			# puntera
			_blade("toes." + side, Vector3(s * 0.17, 0.085, 0.12), Vector3(s * 0.17, 0.06, 0.33), Vector3(1, 0, 0), 0.085, 0.05, main, 0.35)
		if r == 3:
			_wing(bone, c + Vector3(s * 0.12, 0.2, -0.05), Vector3(s * 0.55, 0.9, -0.55), Vector3(s * 0.25, 0.15, -1.0), 0.24, 3, c_leg.trim, c_leg.metal, Vector3(s, 0.3, 0))


# ------------------------------------------------------------------ CASCOS

func _helmet(r: int, with_head: bool) -> void:
	var head: String = HEAD[cls]
	var hood := (cls == "rogue" and r >= 1)
	if with_head:
		var mesh: Mesh = null
		if hood:
			# la capucha tapa el pelo: solo queda el flequillo
			mesh = submesh(_find(head, "Head").mesh, "hoodhead_" + head, func(k: String, p: Vector3) -> bool: return p.y < 1.88 and absf(p.x) < 0.47 and (k != "10" or (p.z > 0.3 and p.y < 1.8 and absf(p.x) < 0.36)))
		var src := _find(head, "Head")
		var mi := MeshInstance3D.new()
		mi.name = head + "_Head"
		mi.mesh = mesh if mesh != null else src.mesh
		mi.skin = src.skin
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
		_finish(mi, material(_pal(head, {"gem": [hx(GLOW.necro), GEM], "hair": [hx("a9b6c8"), CLOTH]}, {"20": "gem", "10": "hair"}) if cls == "necro" else _pal(head, {}, {})))
	if r < 0:
		return
	var m: Array = c_head.metal
	var m2: Array = c_head.metal2
	var e: Array = c_head.trim
	var g: Array = c_head.gem
	match cls:
		"knight", "novato":
			if r == 0:
				_cap(c_head.metal, c_head.leather, true)
				return
			_part("Knight", "Helmet", c_head, {"70": "trim"})
			if r >= 2:
				_part("Knight", "HelmetVisor", c_head, {"30": "metal" if r == 2 else "trim"})
			_brow(1.62, 0.6, e if r < 3 else m, r)
			_crest(r)
			if r == 3:
				for s in [-1.0, 1.0]:
					_wing("head", Vector3(s * 0.6, 1.8, -0.02), Vector3(s * 0.55, 1.0, -0.25), Vector3(s * 0.5, 0.25, -1.0), 0.62, 5, e, m, Vector3(s, 0.1, 0.35))
					_gem("head", Vector3(s * 0.6, 1.8, 0.05), Vector3(s, 0, 0.15), 0.06, g, e)
		"barbarian":
			if r == 0:
				_cap(c_head.leather, c_head.metal, false)
				return
			if r == 2:
				# cabeza de oso blanco con cuernos
				_part("Barbarian", "BearHat", c_head, {"21": "fur"})
			else:
				_part("Skeleton_Warrior", "Helmet", c_head, {"62": "metal" if r == 3 else "metal2", "11": "bone" if r == 1 else "ivory", "40": "metal2", "30": "metal" if r == 1 else "trim"})
			if r >= 2:
				for s in [-1.0, 1.0]:
					_horn("head", Vector3(s * 0.42, 2.02 if r == 2 else 1.72, -0.12), Vector3(s, 0.25, -0.3), Vector3(s * 0.35, 0.9 if r == 2 else -0.5, 1.0), 0.75 if r == 2 else 0.95, 0.13, c_head.bone if r == 2 else c_head.ivory, e, 12)
				_gem("head", Vector3(0, 2.2 if r == 2 else 2.0, 0.5 if r == 2 else 0.62), Vector3(0, 0.6 if r == 2 else 0.35, 1), 0.07, g, e)
			if r == 3:
				_crest(3)
		"rogue":
			if r == 0:
				_bandana()
				return
			var h := _part("Skeleton_Rogue", "Hood", c_head)
			h.scale = Vector3.ONE * 1.06
			h.position = Vector3(0, -0.02, 0)
			_mask(r)
			if r >= 2:
				_circlet(r, 1.93)
		"mage":
			_part("Mage", "Hat", c_head, {"50": "leather" if r == 0 else "trim", "30": "metal"})
			if r >= 1:
				_gem("head", Vector3(0, 2.2, 0.47), Vector3(0, 0.2, 1), 0.06 + 0.012 * r, g, e)
			if r >= 2:
				# luna o sol sobre la cinta
				for s in [-1.0, 1.0]:
					for i in range(1 + r):
						var a: float = s * (0.45 + 0.42 * i)
						var d := Vector3(sin(a), 0, cos(a))
						_blade("head", Vector3(0, 2.08, 0) + d * 0.42, Vector3(0, 2.3 - 0.02 * i, 0) + d * (0.46 + 0.05 * r), d.cross(Vector3.UP), 0.045, 0.02, e, 0.4)
			if r == 3:
				_halo()
		"necro":
			if r == 0:
				_lathe("head", Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, 1.86, 0.0)), [Vector2(0.55, -0.05), Vector2(0.575, -0.03), Vector2(0.575, 0.03), Vector2(0.55, 0.05)], c_head.leather, 26, Vector2(1.0, 0.98))
				for i in range(5):
					var a := PI / 2.0 + (i - 2) * 0.3
					var d := Vector3(cos(a), 0, sin(a))
					_blade("head", Vector3(0, 1.84, 0) + d * 0.57, Vector3(0, 2.02 + 0.05 * (2 - absi(i - 2)), 0) + d * 0.6, d.cross(Vector3.UP), 0.045, 0.03, c_head.bone, 0.35)
				return
			_part("Necromancer", "Crown", c_head, {"11": "bone" if r < 3 else "ivory", "21": "leather" if r == 1 else "trim"})
			if r >= 2:
				# astas que nacen de la corona
				for s in [-1.0, 1.0]:
					_horn("head", Vector3(s * 0.5, 1.95, 0.0), Vector3(s, 0.35, -0.1), Vector3(-s * 0.15, 1.0, 0.25), 0.62 + 0.16 * (r - 2), 0.1, c_head.bone if r == 2 else c_head.ivory, e, 12)
					_horn("head", Vector3(s * 0.72, 2.1, 0.0), Vector3(s, 0.3, 0.2), Vector3(s * 0.3, 1.0, 0.3), 0.3, 0.055, c_head.bone if r == 2 else c_head.ivory)
					_gem("head", Vector3(s * 0.55, 1.95, 0.16), Vector3(s, 0.1, 0.5), 0.06, g, e)
			if r == 3:
				_soul_ring()
		"ranger":
			_gunhat(r)


## Casquete sencillo de hierro o cuero.
func _cap(main: Array, band: Array, nose: bool) -> void:
	var pr: Array = []
	for q in range(7):
		var a := PI * 0.5 * q / 6.0
		pr.append(Vector2(cos(a) * 0.585, sin(a) * 0.55))
	var xf := Transform3D(Basis(Vector3.RIGHT, -0.08), Vector3(0, 1.86, 0.0))
	_lathe("head", xf, pr, main, 24, Vector2(1.0, 0.95))
	_tube("head", _circle(xf, 0.59, 26, Vector2(1.0, 0.95)), _same(0.045, 26), band, 8, true)
	# nervio central y remache
	var pts: Array = []
	for q in range(11):
		var a := lerpf(-0.05, PI + 0.05, q / 10.0)
		pts.append(xf * Vector3(0, sin(a) * 0.565, cos(a) * 0.575))
	_tube("head", pts, _same(0.035, 11), band, 6)
	if nose:
		_plate("head", _face(Vector3(0, 1.8, 0.57), Vector3(0, 0.02, 1)), [Vector2(-0.06, 0.14), Vector2(0.06, 0.14), Vector2(0.045, -0.14), Vector2(0, -0.18), Vector2(-0.045, -0.14)], band, 0.035, 0.02)
	for i in range(8):
		var a := TAU * (i + 0.5) / 8.0
		var p := xf * Vector3(cos(a) * 0.6, 0.0, sin(a) * 0.57)
		_gem("head", p, Vector3(cos(a), 0, sin(a)), 0.016, main, main)


## Banda sobre la frente del yelmo, con gema.
func _brow(y: float, _rad: float, col: Array, r: int) -> void:
	if r >= 2:
		_gem("head", Vector3(0, y + 0.52, 0.72), Vector3(0, 0.6, 1), 0.055, c_head.gem, col)


## Cimera: penacho de plumas de tela de la frente a la nuca.
func _crest(r: int) -> void:
	var n := 11 + 2 * r
	var col: Array = c_head.cloth
	for i in range(n):
		var t := float(i) / (n - 1)
		var a := lerpf(0.95, PI + 0.35, t)
		var d := Vector3(0, sin(a), cos(a))
		var p := Vector3(0, 1.86, -0.03) + d * 0.5
		var l := (0.2 + 0.07 * r) * (0.75 + 0.5 * sin(t * PI)) + 0.06
		var tip := p + (d + Vector3(0, 0.1, -0.55)).normalized() * l
		_blade("head", p, tip, Vector3(0, -d.z, d.y), 0.085, 0.045, col if i % 2 == 0 else [col[0].lightened(0.14), CLOTH], 0.5)
	if r >= 2:
		var pts: Array = []
		for i in range(13):
			var a := lerpf(0.9, PI + 0.4, i / 12.0)
			pts.append(Vector3(0, 1.86, -0.03) + Vector3(0, sin(a), cos(a)) * 0.55)
		_tube("head", pts, _same(0.035, 13), c_head.trim, 6)


func _bandana() -> void:
	var c: Array = c_head.cloth
	var xf := Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 1.9, -0.01))
	_lathe("head", xf, [Vector2(0.55, -0.12), Vector2(0.585, -0.08), Vector2(0.59, 0.03), Vector2(0.55, 0.13)], c, 26, Vector2(1.0, 0.98))
	var k := Vector3(0.12, 1.96, -0.6)
	_gem("head", k, Vector3(0.1, 0, -1), 0.06, c, c)
	for i in range(2):
		_blade("head", k, k + Vector3(0.06 + 0.16 * i, -0.42 + 0.08 * i, -0.16), Vector3(1, 0, 0), 0.085, 0.015, c, 0.6)


## Embozo que cubre la boca.
func _mask(r: int) -> void:
	var c: Array = c_head.cloth2
	var xf := Transform3D(Basis(), Vector3(0, 1.33, 0.0))
	_lathe("head", xf, [Vector2(0.38, -0.1), Vector2(0.5, 0.0), Vector2(0.545, 0.12), Vector2(0.53, 0.2)], c, 18, Vector2(0.98, 1.0), 0.12, PI - 0.12)
	_tube("head", _circle(Transform3D(Basis(), xf.origin + Vector3(0, 0.2, 0)), 0.535, 18, Vector2(0.98, 1.0), 0.12, PI - 0.12, false), _same(0.014 + 0.003 * r, 19), c_head.trim if r >= 2 else c_head.leather, 6)


func _circlet(r: int, y: float) -> void:
	var e: Array = c_head.trim if r == 2 else c_head.metal
	var xf := Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, y, 0.02))
	_tube("head", _circle(xf, 0.615, 20, Vector2(1.0, 1.0), 0.85, PI - 0.85, false), _same(0.024, 21), e, 6)
	for s in [-1.0, 0.0, 1.0]:
		var a: float = PI / 2.0 - s * 0.42
		var p := xf * Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62)
		var d := Vector3(cos(a), 0, sin(a))
		_blade("head", p - Vector3(0, 0.03, 0), p + Vector3(0, 0.24 if s == 0.0 else 0.17, -0.02) + d * 0.03, d.cross(Vector3.UP), 0.05, 0.025, e, 0.35)
		if r == 3 and s != 0.0:
			_blade("head", p, p + Vector3(s * 0.2, 0.34, -0.12), d.cross(Vector3.UP), 0.04, 0.02, c_head.trim, 0.4)
	_gem("head", xf * Vector3(0, 0.0, 0.625), Vector3(0, 0.1, 1), 0.05 + 0.008 * r, c_head.gem, e)


## Halo arcano que flota tras el sombrero legendario.
func _halo() -> void:
	var c := Vector3(0, 2.1, -0.6)
	var xf := Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.12), c)
	_tube("head", _circle(xf, 0.72, 36), _same(0.026, 36), c_head.metal, 6, true)
	_tube("head", _circle(xf, 0.62, 36), _same(0.01, 36), c_head.gem, 5, true)
	for i in range(12):
		var a := TAU * i / 12.0
		var d := xf.basis * Vector3(cos(a), 0, sin(a))
		_blade("head", c + d * 0.74, c + d * (1.0 if i % 3 == 0 else 0.88), d.cross(xf.basis.y), 0.04, 0.02, c_head.metal if i % 3 else c_head.gem, 0.3)



## Corona de llamas de alma que arde tras la cabeza del Nigromante legendario.
func _soul_ring() -> void:
	var c := Vector3(0, 2.0, -0.55)
	var xf := Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.1), c)
	_tube("head", _circle(xf, 0.66, 30, Vector2.ONE, -PI - 0.35, 0.35, false), _same(0.03, 31), c_head.metal2, 6)
	for i in range(11):
		var a := lerpf(-0.3, PI + 0.3, i / 10.0)
		var d := xf.basis * Vector3(cos(a), 0, -sin(a))
		if d.y < 0.0:
			d = xf.basis * Vector3(cos(a), 0, sin(a))
		var l := 0.34 if i % 2 == 0 else 0.2
		_blade("head", c + d * 0.64, c + d * (0.68 + l) + Vector3(0, 0.05, 0), d.cross(xf.basis.y), 0.06, 0.03, c_head.gem, 0.3)


## Sombrero de ala ancha: copa hundida, ala curvada a los lados, cinta y adornos segun la rareza.
func _gunhat(r: int) -> void:
	var main: Array = c_head.leather if r == 0 else (c_head.cloth if r < 3 else c_head.cloth2)
	var band: Array = c_head.cloth2 if r == 0 else (c_head.red if r == 1 else c_head.trim)
	var xf := Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(0, 1.93, -0.02))
	var sq := Vector2(0.95, 1.08)
	_lathe("head", xf, [Vector2(0.6, 0.0), Vector2(0.575, 0.12), Vector2(0.53, 0.3), Vector2(0.47, 0.43), Vector2(0.38, 0.475), Vector2(0.2, 0.43), Vector2(0.0, 0.41)], main, 28, sq)
	_lathe("head", xf, [Vector2(0.612, 0.015), Vector2(0.612, 0.05), Vector2(0.602, 0.125), Vector2(0.585, 0.13)], band, 28, sq)
	# ala: dos caras, levantada a los costados y baja delante y detras
	var me := _m("head")
	var n := 40
	var wide := 0.25 + 0.015 * r
	var rings: Array = []
	for j in range(4):
		var t := j / 3.0
		var ring: Array = []
		for k in range(n):
			var a := TAU * k / n
			var side := pow(absf(cos(a)), 2.0)
			var rad := 0.59 + wide * t * (1.0 - 0.14 * side)
			var y := 0.005 + t * t * (0.27 * side - 0.07 * (1.0 - side))
			ring.append(xf * Vector3(cos(a) * rad * sq.x, y, sin(a) * rad * sq.y))
		rings.append(ring)
	var nor: Array = []
	for j in range(4):
		var row: Array = []
		for k in range(n):
			var nn: Vector3 = (rings[j][(k + 1) % n] - rings[j][(k - 1 + n) % n]).cross(rings[mini(j + 1, 3)][k] - rings[maxi(j - 1, 0)][k]).normalized()
			row.append(nn if nn.y > 0.0 else -nn)
		nor.append(row)
	for j in range(3):
		var hi := _shade(main, 0.82 + 0.1 * j)
		var lo := _shade(main, 0.45)
		for k in range(n):
			var k2 := (k + 1) % n
			for f in [[[j, k], [j + 1, k], [j + 1, k2]], [[j, k], [j + 1, k2], [j, k2]]]:
				var v: Array = f.map(func(e): return rings[e[0]][e[1]])
				var m: Array = f.map(func(e): return nor[e[0]][e[1]])
				me.tri(v[0], v[1], v[2], m[0], m[1], m[2], hi, hi, hi)
				me.tri(v[0] - m[0] * 0.03, v[1] - m[1] * 0.03, v[2] - m[2] * 0.03, -m[0], -m[1], -m[2], lo, lo, lo)
	var edge: Array = []
	for p in rings[3]:
		edge.append(p - Vector3(0, 0.014, 0))
	_tube("head", edge, _same(0.026 + 0.004 * r, n), main if r < 2 else c_head.trim, 7, true)
	if r == 1:
		_feather(Vector3(0.5, 2.0, 0.02), c_head.white, c_head.red)
	if r >= 2:
		# balas en la cinta y gema al frente
		for s in [-1.0, 1.0]:
			for i in range(1 + r):
				var a2: float = s * (0.5 + 0.24 * i)
				var d := Vector3(sin(a2) * sq.x, 0, cos(a2) * sq.y)
				_slug("head", xf * (d * 0.625 + Vector3(0, 0.0, 0)), xf.basis.y, 0.034, 0.17)
		_gem("head", xf * Vector3(0, 0.09, 0.67), Vector3(0, 0.1, 1), 0.06 + 0.01 * r, c_head.gem, c_head.trim)
	if r == 3:
		for s in [-1.0, 1.0]:
			_horn("head", xf * Vector3(s * 0.1, 0.13, 0.64), Vector3(s, 0.5, 0.25), Vector3(s * 0.5, 1.0, 0.1), 0.3, 0.05, c_head.ivory, c_head.trim)


## Bala: casquillo de laton y punta.
func _slug(bone: String, p: Vector3, dir: Vector3, r: float, l: float) -> void:
	var xf := _aim(p, dir)
	_lathe(bone, xf, [Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r, l * 0.66), Vector2(r * 0.84, l * 0.7)], [hx("d9a441"), METAL], 8)
	_lathe(bone, xf, [Vector2(r * 0.84, l * 0.68), Vector2(r * 0.66, l * 0.88), Vector2(0.0, l)], [hx("b9672f"), METAL], 8)


## Cartuchera cruzada con balas.
func _bandolier(r: int) -> void:
	var pts: Array = []
	var n := 15
	for i in range(n):
		var t := float(i) / (n - 1)
		var x := lerpf(0.235, -0.27, t)
		var y := lerpf(1.13, 0.6, t)
		pts.append(Vector3(x, y, _surf_z("body", x, y) + 0.012))
	_tube("chest", pts, _same(0.034, n), c_body.leather, 6, false, 0.45)
	if r < 0:
		return
	for i in range(2, n - 2):
		if r == 0 and i % 2 == 1:
			continue
		var p: Vector3 = pts[i]
		var along: Vector3 = (pts[i + 1] - pts[i - 1]).normalized()
		var side := along.cross(Vector3(0, 0, 1)).normalized()
		_slug("chest", p - side * 0.055 + Vector3(0, 0, 0.022), side, 0.0145, 0.105)


func _feather(p: Vector3, a: Array, b: Array) -> void:
	_blade("head", p, p + Vector3(0.2, 0.5, -0.38), Vector3(1, 0, 0.5), 0.085, 0.018, a, 0.55)
	_blade("head", p + Vector3(0.02, -0.02, -0.03), p + Vector3(0.24, 0.32, -0.42), Vector3(1, 0, 0.5), 0.06, 0.015, b, 0.55)


## Escudo a juego con los guantes.
func shield_material(hero: String, r: int) -> ShaderMaterial:
	return material(palette("Knight", colors(hero, r), {"01": "cloth", "11": "trim", "30": "metal", "70": "metal", "21": "trim"}))
