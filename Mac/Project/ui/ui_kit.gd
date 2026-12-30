class_name UiKit
extends RefCounted
## Shared look for every screen: cold off-white type, one amber accent, thin rules, no boxes.

const INK := Color(0.90, 0.91, 0.89)
const DIM := Color(0.62, 0.66, 0.69)
const AMBER := Color(1.0, 0.66, 0.26)
const DANGER := Color(1.0, 0.32, 0.2)
const PANEL := Color(0.022, 0.028, 0.036, 0.86)
static var _fonts: Dictionary = {}


static func font(weight := 0.0, spacing := 0) -> Font:
	var key := "%s/%d" % [weight, spacing]
	if not _fonts.has(key):
		var v := FontVariation.new()
		v.base_font = ThemeDB.fallback_font
		v.variation_embolden = weight
		v.spacing_glyph = spacing
		_fonts[key] = v
	return _fonts[key]


static func text(s: String, size := 22, color := INK, weight := 0.0, spacing := 0) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", font(weight, spacing))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func shadowed(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 6)
	return l


static func wrap(l: Label, width: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func button(s: String, action: Callable, size := 26) -> Button:
	var b := Button.new()
	b.text = s
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, size * 2.0)
	b.add_theme_font_override("font", font(0.15, 1))
	b.add_theme_font_size_override("font_size", size)
	for c in ["font_color", "font_pressed_color"]:
		b.add_theme_color_override(c, INK)
	for c in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, AMBER)
	b.add_theme_color_override("font_disabled_color", Color(DIM, 0.45))
	var plain := StyleBoxFlat.new()
	plain.bg_color = Color(0, 0, 0, 0)
	plain.content_margin_left = 0
	plain.content_margin_right = 18
	var hot := StyleBoxFlat.new()
	hot.bg_color = Color(AMBER, 0.07)
	hot.border_color = AMBER
	hot.border_width_left = 3
	hot.content_margin_left = 0
	hot.expand_margin_left = 16
	hot.content_margin_right = 18
	b.add_theme_stylebox_override("normal", plain)
	b.add_theme_stylebox_override("disabled", plain)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("pressed", hot)
	b.add_theme_stylebox_override("focus", hot)
	b.mouse_entered.connect(func():
		if not b.disabled:
			b.grab_focus())
	b.focus_entered.connect(func(): Audio.play("ui_hover"))
	b.pressed.connect(func():
		Audio.play("ui_click")
		action.call())
	return b


static func rule(color := Color(0.9, 0.91, 0.89, 0.22), height := 1.0) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


## Safe-area insets in canvas units: left, top, right, bottom.
static func insets(node: Node) -> Vector4:
	var base := float(Settings.platform_profile.get("ui", {}).get("margin", 48.0))
	var out := Vector4(base, base * 0.75, base, base * 0.75)
	if not OS.has_feature("mobile"):
		return out
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var win := Vector2(DisplayServer.window_get_size())
	if win.x < 1.0 or safe.size.x < 1.0:
		return out
	var k: float = node.get_viewport().get_visible_rect().size.x / win.x
	return Vector4(maxf(out.x, safe.position.x * k + 12.0), maxf(out.y, safe.position.y * k + 8.0), maxf(out.z, (win.x - safe.end.x) * k + 12.0), maxf(out.w, (win.y - safe.end.y) * k + 8.0))


static func margins(node: Node) -> MarginContainer:
	var m := MarginContainer.new()
	full(m)
	var i := insets(node)
	m.add_theme_constant_override("margin_left", int(i.x))
	m.add_theme_constant_override("margin_top", int(i.y))
	m.add_theme_constant_override("margin_right", int(i.z))
	m.add_theme_constant_override("margin_bottom", int(i.w))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


static func column(sep := 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


## Dark gradient that keeps text readable over the 3D scene.
static func shade(from_left := true, strength := 0.92) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.012, 0.016, 0.022, strength), Color(0.012, 0.016, 0.022, strength * 0.55), Color(0.012, 0.016, 0.022, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_to = Vector2(0.72, 0) if from_left else Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = t
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full(r)
	return r
