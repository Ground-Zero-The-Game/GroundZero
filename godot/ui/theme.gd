extends RefCounted
# Shared UI theme for every thread (HUD, menus, RTS bar). One Theme built from the data below, cached.
# Use: `const UITheme := preload("res://ui/theme.gd")`, then `control.theme = UITheme.get_theme()` on the root Control of a screen (children inherit it).
# Change the look of the whole game by changing the constants here (colours, spacing, fonts).

const FONT_REGULAR := "res://ui/fonts/Oxanium-Medium.ttf"     # Synty Military HUD pack font (OFL); Inter is the fallback
const FONT_BOLD := "res://ui/fonts/Oxanium-Bold.ttf"
const FONT_FALLBACK := "res://ui/fonts/Inter-Regular.otf"
const FONT_FALLBACK_BOLD := "res://ui/fonts/Inter-SemiBold.otf"
const BTN_ART := "res://ui/art/frames/btn.png"               # Synty Military HUD chamfered shape (white mask), tinted per state; the bevelled Modern Menus slab smears when stretched wide
# Palette: dusty, warm golden-hour. Alpha keeps the world visible behind panels.
const C_BG := Color(0.09, 0.08, 0.07, 0.88)
const C_PANEL := Color(0.14, 0.12, 0.10, 0.92)
const C_RAISED := Color(0.21, 0.18, 0.15, 0.95)
const C_HOVER := Color(0.30, 0.24, 0.17, 0.98)
const C_PRESSED := Color(0.45, 0.31, 0.15, 1.0)
const C_BORDER := Color(0.36, 0.30, 0.22, 1.0)
const C_ACCENT := Color(0.95, 0.66, 0.26, 1.0)    # warm amber
const C_TEXT := Color(0.90, 0.86, 0.78, 1.0)
const C_MUTED := Color(0.60, 0.56, 0.49, 1.0)
const C_GOOD := Color(0.55, 0.75, 0.40, 1.0)
const C_WARN := Color(0.95, 0.66, 0.26, 1.0)
const C_BAD := Color(0.85, 0.30, 0.25, 1.0)
# Spacing / sizes
const PAD := 12            # padding inside panels
const GAP := 8             # gap between siblings
const RADIUS := 3
const FS := 16             # base font size
const FS_SMALL := 13
const FS_TITLE := 28
const BTN_H := 38

const ART_PANELS := true                   # Synty torn-edge grunge tile for big panels (pause, inventory, menu); false = flat code-drawn boxes
const FRAME_PANEL := "res://ui/art/frames/grunge_panel.png"
static var _theme: Theme = null
static var colorblind: bool = false        # Settings > Gameplay: swaps red/green for orange/blue everywhere markers use these

# Status colours that stay readable for red-green colour blindness when `colorblind` is on.
static func good() -> Color: return Color(0.35, 0.65, 0.95) if colorblind else C_GOOD
static func bad() -> Color: return Color(0.95, 0.6, 0.15) if colorblind else C_BAD
static func friend() -> Color: return Color(0.35, 0.65, 0.95) if colorblind else Color(0.45, 0.85, 0.45)
static func enemy() -> Color: return Color(0.95, 0.6, 0.15) if colorblind else Color(0.9, 0.25, 0.2)

static func get_theme() -> Theme:
	if _theme == null: _theme = _build()
	return _theme

static func box(bg: Color, border: Color = C_BORDER, bw: int = 1, pad: int = PAD) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border
	s.set_border_width_all(bw); s.set_corner_radius_all(RADIUS)
	s.content_margin_left = pad; s.content_margin_right = pad; s.content_margin_top = pad * 0.6; s.content_margin_bottom = pad * 0.6
	return s

# Big-panel look: the Synty grunge tile (white mask) tinted dark, nine-sliced so the torn edge stays at the border.
static func art_panel() -> StyleBox:
	if not ART_PANELS or not ResourceLoader.exists(FRAME_PANEL): return box(C_PANEL, C_BORDER, 1, PAD * 2)
	var sb := StyleBoxTexture.new(); sb.texture = load(FRAME_PANEL) as Texture2D
	sb.texture_margin_left = 40; sb.texture_margin_right = 40; sb.texture_margin_top = 40; sb.texture_margin_bottom = 40
	sb.content_margin_left = 36; sb.content_margin_right = 36; sb.content_margin_top = 30; sb.content_margin_bottom = 30
	sb.modulate_color = Color(0.12, 0.10, 0.085, 0.95)
	return sb

# HUD box from a Synty frame shape (ui/art/frames/<name>.png, white mask): tinted dark, nine-sliced so the cut corners stay crisp.
static func frame_box(name: String, tint: Color = Color(0.09, 0.08, 0.07, 0.8), margin: int = 64, pad: int = 14) -> StyleBox:
	var path := "res://ui/art/frames/%s.png" % name
	if not ResourceLoader.exists(path): return box(Color(tint.r, tint.g, tint.b, 0.8), C_BORDER, 1, pad)
	var sb := StyleBoxTexture.new(); sb.texture = load(path) as Texture2D
	sb.texture_margin_left = margin; sb.texture_margin_right = margin; sb.texture_margin_top = margin; sb.texture_margin_bottom = margin
	sb.content_margin_left = pad + 8; sb.content_margin_right = pad + 8; sb.content_margin_top = pad; sb.content_margin_bottom = pad
	sb.modulate_color = tint
	return sb

# Imported font resource (works in exported builds); falls back to Inter when the file is not in this build (an older base build under a newer patch).
static func _font(path: String, fallback: String) -> Font:
	if ResourceLoader.exists(path): return load(path) as Font
	return load(fallback) as Font

# Button/tab look: the Synty slab nine-sliced and tinted; falls back to a flat box when the sprite is missing.
static func btn_box(tint: Color, accent: bool = false) -> StyleBox:
	if not ResourceLoader.exists(BTN_ART): return box(tint, C_ACCENT if accent else C_BORDER)
	var sb := StyleBoxTexture.new(); sb.texture = load(BTN_ART) as Texture2D
	sb.texture_margin_left = 14; sb.texture_margin_right = 14; sb.texture_margin_top = 14; sb.texture_margin_bottom = 14
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 4; sb.content_margin_bottom = 4
	sb.modulate_color = tint.lerp(C_ACCENT, 0.35) if accent else tint
	return sb

# The pack's pointer as the mouse cursor wherever the system cursor shows (menus, gear screen, RTS view).
static func apply_cursor() -> void:
	var path := "res://ui/art/frames/cursor_pointer.png"
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path): return
	Input.set_custom_mouse_cursor(load(path) as Texture2D, Input.CURSOR_ARROW, Vector2(2, 1))

static func _build() -> Theme:
	var t := Theme.new()
	var f := _font(FONT_REGULAR, FONT_FALLBACK)
	var fb := _font(FONT_BOLD, FONT_FALLBACK_BOLD)
	t.default_font = f; t.default_font_size = FS
	t.set_font("font", "Label", f)
	for ty: String in ["Button", "CheckButton", "CheckBox", "TabContainer", "TabBar"]: t.set_font("font", ty, fb)
	# Label
	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.9)); t.set_constant("outline_size", "Label", 4)
	# Panels
	t.set_stylebox("panel", "PanelContainer", art_panel())
	t.set_stylebox("panel", "Panel", box(C_PANEL))
	# Buttons
	for ty: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", ty, btn_box(Color(0.42, 0.37, 0.31))); t.set_stylebox("hover", ty, btn_box(Color(0.62, 0.5, 0.34), true))
		t.set_stylebox("pressed", ty, btn_box(Color(0.78, 0.5, 0.22), true)); t.set_stylebox("focus", ty, box(Color(0, 0, 0, 0), C_ACCENT, 2))
		t.set_stylebox("disabled", ty, btn_box(Color(0.2, 0.18, 0.16)))
		t.set_color("font_color", ty, C_TEXT); t.set_color("font_hover_color", ty, Color.WHITE); t.set_color("font_pressed_color", ty, Color.WHITE)
		t.set_color("font_disabled_color", ty, C_MUTED); t.set_color("font_focus_color", ty, C_TEXT)
	# Toggles use the Button look + a text tick
	for ty: String in ["CheckButton", "CheckBox"]:
		t.set_stylebox("normal", ty, box(C_RAISED)); t.set_stylebox("hover", ty, box(C_HOVER, C_ACCENT)); t.set_stylebox("pressed", ty, box(C_PRESSED, C_ACCENT))
		t.set_stylebox("hover_pressed", ty, box(C_PRESSED, C_ACCENT)); t.set_stylebox("disabled", ty, box(C_BG))
		t.set_color("font_color", ty, C_TEXT); t.set_color("font_hover_color", ty, Color.WHITE); t.set_color("font_pressed_color", ty, C_ACCENT)
		t.set_stylebox("focus", ty, box(Color(0, 0, 0, 0), C_ACCENT, 1))
	# Slider
	var track := box(C_BG, C_BORDER, 1, 0); track.content_margin_top = 3; track.content_margin_bottom = 3
	var fill := box(C_ACCENT, C_ACCENT, 0, 0); fill.content_margin_top = 3; fill.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track); t.set_stylebox("grabber_area", "HSlider", fill); t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _dot(C_TEXT)); t.set_icon("grabber_highlight", "HSlider", _dot(C_ACCENT)); t.set_icon("grabber_disabled", "HSlider", _dot(C_MUTED))
	# Progress bar
	t.set_stylebox("background", "ProgressBar", box(C_BG, C_BORDER, 1, 0)); t.set_stylebox("fill", "ProgressBar", box(C_ACCENT, C_ACCENT, 0, 0))
	t.set_color("font_color", "ProgressBar", C_TEXT); t.set_constant("outline_size", "ProgressBar", 3); t.set_color("font_outline_color", "ProgressBar", Color.BLACK)
	# Tabs
	t.set_stylebox("tab_selected", "TabContainer", btn_box(Color(0.78, 0.5, 0.22), true)); t.set_stylebox("tab_unselected", "TabContainer", btn_box(Color(0.3, 0.26, 0.22)))
	t.set_stylebox("tab_hovered", "TabContainer", btn_box(Color(0.55, 0.45, 0.32), true)); t.set_stylebox("tab_focus", "TabContainer", box(Color(0, 0, 0, 0), C_ACCENT, 1))
	t.set_stylebox("panel", "TabContainer", box(C_BG, C_BORDER, 1, PAD))
	t.set_color("font_selected_color", "TabContainer", Color.WHITE); t.set_color("font_unselected_color", "TabContainer", C_MUTED); t.set_color("font_hovered_color", "TabContainer", Color.WHITE)
	# Tooltip
	t.set_stylebox("panel", "TooltipPanel", box(C_BG, C_ACCENT, 1, 8)); t.set_color("font_color", "TooltipLabel", C_TEXT); t.set_font_size("font_size", "TooltipLabel", FS_SMALL)
	# Separators / containers
	t.set_constant("separation", "VBoxContainer", GAP); t.set_constant("separation", "HBoxContainer", GAP)
	t.set_constant("h_separation", "GridContainer", PAD); t.set_constant("v_separation", "GridContainer", GAP)
	return t

static func _dot(c: Color) -> ImageTexture:
	var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	for y in 14:
		for x in 14:
			if Vector2(x - 6.5, y - 6.5).length() <= 6.5: img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)
