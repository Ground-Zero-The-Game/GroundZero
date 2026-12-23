extends RefCounted
# Reusable UI components, all styled by UITheme. Preload as `const Widgets := preload("res://ui/widgets.gd")`, then `Widgets.button("Text", callable)`.
const UITheme := preload("res://ui/theme.gd")
const Sfx := preload("res://ui/sfx.gd")
# Every function returns a plain Control; the screen's root needs `theme = UITheme.get_theme()`.

static func panel(min_size: Vector2 = Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new(); p.custom_minimum_size = min_size; return p

static func vbox() -> VBoxContainer: return VBoxContainer.new()

static func label(text: String, size: int = UITheme.FS, color: Color = UITheme.C_TEXT) -> Label:
	var l := Label.new(); l.text = text
	if size != UITheme.FS: l.add_theme_font_size_override("font_size", size)
	if color != UITheme.C_TEXT: l.add_theme_color_override("font_color", color)
	return l

static func button(text: String, on_press: Callable, tip: String = "") -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(0, UITheme.BTN_H); b.tooltip_text = tip
	b.pressed.connect(on_press); b.pressed.connect(func() -> void: Sfx.play("ui_click")); return b

# Square button with a short glyph/text (the art pass later swaps this for an icon texture).
static func icon_button(glyph: String, on_press: Callable, tip: String = "") -> Button:
	var b := button(glyph, on_press, tip); b.custom_minimum_size = Vector2(UITheme.BTN_H, UITheme.BTN_H); return b

static func toggle(text: String, value: bool, on_change: Callable, tip: String = "") -> CheckButton:
	var c := CheckButton.new(); c.text = text; c.button_pressed = value; c.tooltip_text = tip
	c.toggled.connect(on_change); c.toggled.connect(func(_on: bool) -> void: Sfx.play("ui_toggle")); return c

# Label row + slider. `fmt` is applied to the value for the label, e.g. "Volume: %d%%".
# Returns the HSlider; the label is a sibling in a VBox returned via slider.get_parent().
static func slider(text: String, lo: float, hi: float, value: float, on_change: Callable, fmt: String = "%d%%", scale: float = 100.0, tip: String = "") -> VBoxContainer:
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 2)
	var l := label(""); box.add_child(l)
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = 0.01; s.value = value; s.tooltip_text = tip
	s.custom_minimum_size = Vector2(0, 24); box.add_child(s)
	var upd := func(v: float) -> void: l.text = ("%s: " + fmt) % [text, v * scale]
	upd.call(value)
	s.value_changed.connect(func(v: float) -> void: upd.call(v); on_change.call(v))
	return box

static func progress(color: Color = UITheme.C_ACCENT, size: Vector2 = Vector2(200, 14)) -> ProgressBar:
	var p := ProgressBar.new(); p.custom_minimum_size = size; p.show_percentage = false; p.min_value = 0.0; p.max_value = 1.0
	var fill := UITheme.box(color, color, 0, 0); p.add_theme_stylebox_override("fill", fill); return p

static func option(items: Array, selected: int, on_pick: Callable) -> OptionButton:
	var o := OptionButton.new(); o.custom_minimum_size = Vector2(0, UITheme.BTN_H)
	for it in items: o.add_item(str(it))
	o.selected = selected; o.item_selected.connect(on_pick); return o

# --- icons (Synty UI icons imported by ui/art/icons/import_icons.py; ids are file names in ui/art/icons/) -----------
static var _icons: Dictionary = {}

static func icon_tex(id: String) -> Texture2D:
	if not _icons.has(id):
		var path := "res://ui/art/icons/%s.png" % id
		_icons[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	var t := _icons[id] as Texture2D
	if t == null and id != "unknown": return icon_tex("unknown")
	return t

# A square icon. Item icons are coloured renders; glyph icons (stance_*, status_*, cls_*, cmd_*) are white: pass `tint`.
static func icon(id: String, px: int = 32, tint: Color = Color.WHITE, tip: String = "") -> TextureRect:
	var r := TextureRect.new(); r.texture = icon_tex(id); r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.modulate = tint; r.tooltip_text = tip; r.mouse_filter = Control.MOUSE_FILTER_PASS if tip != "" else Control.MOUSE_FILTER_IGNORE
	return r
