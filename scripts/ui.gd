extends RefCounted
## Utilidades de interfaz: botones, paneles, barras y marcos con texturas tipo juego movil actual.

const FONT_PATH := "res://assets/fonts/LilitaOne-Regular.ttf"
const OUTLINE := Color("#14101f")
const RARITY_COL := [Color("#b8c2cc"), Color("#4ab8ff"), Color("#c05aff"), Color("#ffb02a")]
const RARITY_NAME := ["Común", "Raro", "Épico", "Legendario"]
const BTN_COLORS := {
	"orange": Color("#ff8a2a"), "green": Color("#4cc441"), "blue": Color("#3d8ee8"), "red": Color("#e84a4a"),
	"purple": Color("#9a5ae0"), "gray": Color("#8d8aa0"), "gold": Color("#f2b21c"), "dark": Color("#3a2d5c"),
}
const BAR_COLORS := {
	"green": Color("#52d84a"), "red": Color("#f0453a"), "blue": Color("#3fa4ff"), "gold": Color("#ffc928"), "purple": Color("#b050f0"),
}

static var _font: Font
static var _tex := {}
static var _ui := {}
static var _shine: Shader


static func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH)
	return _font


## Textura de icono: primero el icono 3D generado, si no el dibujo 2D de respaldo.
static func tex(name: String) -> Texture2D:
	var t = Icons.get_icon(name)
	if t != null:
		return t
	if not _tex.has(name):
		var p := "res://assets/sprites/%s.png" % name
		_tex[name] = load(p) if ResourceLoader.exists(p) else load("res://assets/sprites/s_fury.png")
	return _tex[name]


static func ui(name: String) -> Texture2D:
	if not _ui.has(name):
		_ui[name] = load("res://assets/ui/%s.png" % name)
	return _ui[name]


static func sbt(name: String, ml: int, mt: int, mr: int, mb: int, content := 12) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = ui(name)
	s.texture_margin_left = ml
	s.texture_margin_top = mt
	s.texture_margin_right = mr
	s.texture_margin_bottom = mb
	s.content_margin_left = content
	s.content_margin_right = content
	s.content_margin_top = content
	s.content_margin_bottom = content
	return s


# ------------------------------------------------------------------ CUADROS PLANOS (respaldo)
static func box(bg: Color, border := OUTLINE, radius := 18, bw := 4, shadow := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 0
	s.shadow_offset = Vector2(0, shadow)
	if shadow > 0:
		s.shadow_size = 1
	s.set_content_margin_all(10)
	s.anti_aliasing = true
	return s


# ------------------------------------------------------------------ TEXTO
static func label(text: String, size := 24, color := Color.WHITE, outline := 6) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = font()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = OUTLINE
	ls.shadow_color = Color(0, 0, 0, 0.35)
	ls.shadow_offset = Vector2(0, 3)
	ls.shadow_size = 1 if outline > 0 else 0
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func set_text(l: Label, text: String) -> void:
	l.text = text


# ------------------------------------------------------------------ BOTONES
static func _btn_key(c: Variant) -> String:
	if c is String:
		return c
	var best := "orange"
	var bd := 9.0
	for k in BTN_COLORS.keys():
		var col: Color = BTN_COLORS[k]
		var d := absf(col.r - c.r) + absf(col.g - c.g) + absf(col.b - c.b)
		if d < bd:
			bd = d
			best = k
	return best


static func _btn_sb(key: String, pressed: bool) -> StyleBoxTexture:
	var s := sbt("ui_btn_%s%s" % [key, "_p" if pressed else ""], 24, 24, 24, 28, 12)
	s.content_margin_top = 11 if pressed else 8
	s.content_margin_bottom = 9 if pressed else 12
	return s


static func button(text: String, color: Variant = "orange", size := 28, min_size := Vector2(0, 64)) -> Button:
	var key := _btn_key(color)
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.55))
	b.add_theme_color_override("font_outline_color", OUTLINE)
	b.add_theme_constant_override("outline_size", 5)
	b.add_theme_constant_override("icon_max_width", 30)
	b.add_theme_constant_override("h_separation", 8)
	b.add_theme_stylebox_override("normal", _btn_sb(key, false))
	b.add_theme_stylebox_override("hover", _btn_sb(key, false))
	b.add_theme_stylebox_override("pressed", _btn_sb(key, true))
	b.add_theme_stylebox_override("hover_pressed", _btn_sb(key, true))
	b.add_theme_stylebox_override("disabled", _btn_sb("gray", false))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func(): Sfx.play("click"))
	return b


## Boton invisible que envuelve contenido (para tarjetas y casillas tocables).
static func tap_area() -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	return b


## Margen superior que ocupa la camara o el notch del telefono, en unidades del juego.
static func safe_top(n: Node) -> float:
	var win := DisplayServer.window_get_size()
	if win.y <= 0 or not OS.has_feature("mobile"):
		return 0.0
	var safe := DisplayServer.get_display_safe_area()
	return maxf(0.0, safe.position.y) * n.get_viewport().get_visible_rect().size.y / win.y


## Listas con desplazamiento en pantalla tactil: el dedo puede arrastrar tambien sobre los botones
## y un toque con un poco de temblor sigue contando como toque.
static func touch_scroll(sc: ScrollContainer) -> void:
	sc.scroll_deadzone = 18
	var stack: Array = [sc]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is BaseButton or n is PanelContainer:
			(n as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		for ch in n.get_children():
			stack.append(ch)


static func icon(name: String, size := 48) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(name)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func ui_image(name: String, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = ui(name)
	t.custom_minimum_size = size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# ------------------------------------------------------------------ PANELES
static func panel(kind: Variant = "dark", _b = null, _c = null) -> PanelContainer:
	var key := "dark"
	if kind is String:
		key = kind
	elif kind is Color:
		key = "cream" if kind.get_luminance() > 0.6 else "dark"
	var p := PanelContainer.new()
	var s := sbt("ui_panel_%s" % key, 46, 46, 46, 46, 18)
	p.add_theme_stylebox_override("panel", s)
	return p


static func bar(kind: Variant = "green", h := 20, _x = null) -> ProgressBar:
	var k := "green"
	if kind is String:
		k = kind
	elif kind is Color:
		var bd := 9.0
		for key in BAR_COLORS.keys():
			var col: Color = BAR_COLORS[key]
			var d := absf(col.r - kind.r) + absf(col.g - kind.g) + absf(col.b - kind.b)
			if d < bd:
				bd = d
				k = key
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, h)
	var bg: StyleBoxTexture
	var fill: StyleBoxTexture
	if h >= 28:
		bg = sbt("ui_bar_bg", 18, 14, 18, 14, 0)
		fill = sbt("ui_bar_fill_%s" % k, 14, 12, 14, 12, 0)
	else:
		b.custom_minimum_size = Vector2(0, maxi(h, 16))
		bg = sbt("ui_bars_bg", 8, 8, 8, 8, 0)
		fill = sbt("ui_bars_fill_%s" % k, 6, 6, 6, 6, 0)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fill)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func margin(c: Control, l := 0, t := 0, r := 0, b := 0) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	m.add_child(c)
	return m


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


## Puntos de nivel (sin depender de simbolos del tipo de letra).
static func pips(n: int, total: int, color: Color, size := 12) -> HBoxContainer:
	var h := hbox(4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(total):
		var p := Panel.new()
		p.custom_minimum_size = Vector2(size, size)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(size)
		sb.bg_color = color if i < n else Color(0.1, 0.07, 0.18, 0.85)
		sb.border_color = OUTLINE
		sb.set_border_width_all(2)
		sb.anti_aliasing = true
		p.add_theme_stylebox_override("panel", sb)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(p)
	return h


## Estrellas de fusion (dibujadas, no dependen del tipo de letra).
static func star_row(n: int, total: int, size := 14.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(total * size * 1.05, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		for i in range(total):
			for pass_i in range(2):
				var p := PackedVector2Array()
				var rad := size * (0.56 if pass_i == 0 else 0.42)
				for k in range(10):
					var a := TAU * k / 10.0 - PI / 2.0
					p.append(Vector2((i + 0.5) * size * 1.05, size * 0.52) + Vector2(cos(a), sin(a)) * rad * (1.0 if k % 2 == 0 else 0.5))
				c.draw_colored_polygon(p, OUTLINE if pass_i == 0 else (Color("#fff27a") if i < n else Color("#4a4470"))))
	return c


## Punto verde con flecha: hay repetidas suficientes para fusionar.
static func fuse_dot(size := 24.0) -> Control:
	var c := Control.new()
	c.size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var m := Vector2(size, size) / 2.0
		c.draw_circle(m, size * 0.5, OUTLINE)
		c.draw_circle(m, size * 0.41, Color("#3fcf5e"))
		var s := size * 0.24
		c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -s), m + Vector2(s, s * 0.15), m + Vector2(s * 0.4, s * 0.15), m + Vector2(s * 0.4, s), m + Vector2(-s * 0.4, s), m + Vector2(-s * 0.4, s * 0.15), m + Vector2(-s, s * 0.15)]), Color.WHITE))
	return c


# ------------------------------------------------------------------ OBJETOS
static func shine(root: Control, tex_name: String, strength := 0.45, speed := 0.45) -> void:
	if _shine == null:
		_shine = Shader.new()
		_shine.code = "shader_type canvas_item;\nrender_mode blend_add;\nuniform float speed = 0.45;\nuniform float strength = 0.45;\nuniform float phase = 0.0;\nvoid fragment() {\n\tvec4 t = texture(TEXTURE, UV);\n\tfloat s = fract(TIME * speed + phase);\n\tfloat d = UV.x + UV.y * 0.55 - s * 2.4 + 0.5;\n\tfloat band = smoothstep(0.0, 0.07, d) * (1.0 - smoothstep(0.07, 0.17, d));\n\tCOLOR = vec4(vec3(1.0, 0.97, 0.85) * band * strength * t.a, t.a * band * strength);\n}\n"
	var tr := TextureRect.new()
	tr.texture = ui(tex_name)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = _shine
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("phase", randf())
	tr.material = m
	root.add_child(tr)


## Icono de una pieza: la ropa se dibuja como la lleva la clase actual y con el aspecto de su rareza.
static func item_icon(item: Dictionary) -> String:
	var def: Dictionary = load("res://scripts/data.gd").ITEMS[item.type]
	if def.slot in ["casco", "armadura", "guantes", "botas"]:
		return "gear/%s_%s_%d" % [Save.hero, def.slot, clampi(int(item.r), 0, 3)]
	if def.slot == "arma":
		return "gear/w_%s_%d" % [item.type, clampi(int(item.r), 0, 3)]
	return def.icon


## Casilla con marco segun rareza. item = {type, r, lvl} o null (vacia).
static func item_slot(item: Variant, size := 84.0, show_level := true, selected := false, empty_icon := "") -> Control:
	var Data = load("res://scripts/data.gd")
	var root := Control.new()
	root.custom_minimum_size = Vector2(size, size)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := "ui_slot_empty" if item == null else "ui_slot_%d" % item.r
	var bg := TextureRect.new()
	bg.texture = ui(frame)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	if item != null:
		var ic := icon(item_icon(item), int(size))
		# sin minimo: si no, el icono no se encoge y sale corrido del marco
		ic.custom_minimum_size = Vector2.ZERO
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		var pad := size * (0.12 if Data.ITEMS[item.type].slot in ["casco", "armadura", "guantes", "botas"] else 0.1)
		ic.offset_left = pad
		ic.offset_right = -pad
		ic.offset_top = pad * 0.7
		ic.offset_bottom = -pad * 1.5
		root.add_child(ic)
		if show_level:
			var l := label("Nv %d" % item.lvl, int(size * 0.2), Color.WHITE, 5)
			l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.offset_top = -size * 0.3
			l.offset_bottom = -size * 0.04
			root.add_child(l)
		if item.has("set") and size >= 60.0:
			var si := icon(Data.SETS[item.set].icon, 0)
			si.position = Vector2(size * 0.66, size * 0.06)
			si.size = Vector2.ONE * size * 0.28
			root.add_child(si)
		var tier: int = Data.gear_tier(item)
		if tier > 0:
			var pp := pips(tier, 4, Color("#ffd84a"), int(size * 0.11))
			pp.position = Vector2(size * 0.12, size * 0.1)
			root.add_child(pp)
		var st: int = Data.stars(item)
		if st > 0:
			var sr := star_row(st, st, size * 0.17)
			sr.position = Vector2(size * 0.5 - st * size * 0.17 * 0.525, size * (0.6 if show_level else 0.76))
			root.add_child(sr)
		if item.r >= 2:
			shine(root, frame, 0.5 if item.r == 3 else 0.38, 0.4)
	elif empty_icon != "":
		var ic2 := icon(empty_icon, int(size))
		ic2.custom_minimum_size = Vector2.ZERO
		ic2.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic2.offset_left = size * 0.18
		ic2.offset_right = -size * 0.18
		ic2.offset_top = size * 0.15
		ic2.offset_bottom = -size * 0.2
		ic2.modulate = Color(0.55, 0.5, 0.75, 0.35)
		root.add_child(ic2)
	if selected:
		var sel := TextureRect.new()
		sel.texture = ui("ui_slot_sel")
		sel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sel.stretch_mode = TextureRect.STRETCH_SCALE
		sel.set_anchors_preset(Control.PRESET_FULL_RECT)
		sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sel.modulate = Color(1, 1, 1, 0.85)
		sel.self_modulate = Color(1, 1, 1, 0.9)
		root.add_child(sel)
	return root


static func slot_button(item: Variant, size := 84.0, selected := false, empty_icon := "") -> Button:
	var b := tap_area()
	b.custom_minimum_size = Vector2(size, size)
	var s := item_slot(item, size, true, selected, empty_icon)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(s)
	return b


static func badge(level: int, size := 64.0) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(size, size)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := ui_image("ui_badge", Vector2(size, size))
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(t)
	var l := label(str(level), int(size * 0.42), Color.WHITE, 5)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(l)
	return root


static func pop(node: Control, delay := 0.0) -> void:
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2(0.6, 0.6)
	node.modulate.a = 0.0
	var tw := node.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(node, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(node, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func fmt_time(t: float) -> String:
	var s := int(t)
	return "%02d:%02d" % [s / 60, s % 60]


static func fmt_num(n: int) -> String:
	var s := str(n)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "." + out
	return out
