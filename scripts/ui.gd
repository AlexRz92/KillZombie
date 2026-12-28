extends RefCounted
## Utilidades para construir la interfaz por codigo con estilo caricatura.

const FONT_PATH := "res://assets/fonts/LilitaOne-Regular.ttf"
const OUTLINE := Color("#28181f")

static var _font: Font
static var _tex := {}


static func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH)
	return _font


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://assets/sprites/%s.png" % name)
	return _tex[name]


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


static func button(text: String, color := Color("#ffb02a"), size := 28, min_size := Vector2(0, 64)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.6))
	b.add_theme_color_override("font_outline_color", OUTLINE)
	b.add_theme_constant_override("outline_size", 7)
	b.add_theme_stylebox_override("normal", _btn_box(color, 6))
	b.add_theme_stylebox_override("hover", _btn_box(color.lightened(0.08), 6))
	b.add_theme_stylebox_override("pressed", _btn_box(color.darkened(0.1), 2))
	b.add_theme_stylebox_override("disabled", _btn_box(Color("#8a8a8a"), 4))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func(): Sfx.play("click"))
	return b


static func _btn_box(c: Color, depth: int) -> StyleBoxFlat:
	var s := box(c, OUTLINE, 18, 4, 0)
	s.border_width_bottom = 4 + depth
	s.expand_margin_bottom = 0
	return s


static func icon(name: String, size := 48) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(name)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func panel(bg := Color("#3b2d5c"), border := OUTLINE, radius := 22) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, radius))
	return p


static func bar(fill: Color, bg := Color("#2a1f33"), h := 18) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, h)
	var sb := box(bg, OUTLINE, 9, 3, 0)
	sb.set_content_margin_all(0)
	var sf := box(fill, Color(0, 0, 0, 0), 7, 0, 0)
	sf.set_content_margin_all(0)
	sf.expand_margin_left = -3
	sf.expand_margin_right = -3
	sf.expand_margin_top = -3
	sf.expand_margin_bottom = -3
	b.add_theme_stylebox_override("background", sb)
	b.add_theme_stylebox_override("fill", sf)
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
