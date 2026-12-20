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
const C_BG := Color(0.035, 0.05, 0.085, 0.80)
const C_PANEL := Color(0.04, 0.055, 0.09, 0.90)
const C_RAISED := Color(1, 1, 1, 0.06)
const C_HOVER := Color(1, 1, 1, 0.12)
const C_PRESSED := Color(1, 1, 1, 0.2)
const C_BORDER := Color(1, 1, 1, 0.14)
const C_ACCENT := Color(0.95, 0.66, 0.26, 1.0)    # warm amber
const C_TEXT := Color(0.94, 0.95, 0.97, 1.0)
const C_MUTED := Color(0.58, 0.62, 0.70, 1.0)
const C_GOOD := Color(0.55, 0.75, 0.40, 1.0)
const C_WARN := Color(0.95, 0.66, 0.26, 1.0)
const C_BAD := Color(0.85, 0.30, 0.25, 1.0)
# Spacing / sizes
const PAD := 12            # padding inside panels
const GAP := 12            # gap between siblings
const RADIUS := 2
const FS := 18             # base font size
const FS_SMALL := 15
const FS_TITLE := 32
const BTN_H := 44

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

static func box(bg: Color, border: Color = C_BORDER, bw: int = 0, pad: int = PAD) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border
	s.set_border_width_all(bw); s.set_corner_radius_all(RADIUS)
	s.content_margin_left = pad; s.content_margin_right = pad; s.content_margin_top = pad * 0.6; s.content_margin_bottom = pad * 0.6
	return s

# Big-panel look: the Synty grunge tile (white mask) tinted dark, nine-sliced so the torn edge stays at the border.
static func art_panel() -> StyleBox:
	var b := box(C_PANEL, C_BORDER, 0, PAD * 2); b.content_margin_top = 28; b.content_margin_bottom = 28; b.content_margin_left = 32; b.content_margin_right = 32
	return b

# HUD box from a Synty frame shape (ui/art/frames/<name>.png, white mask): tinted dark, nine-sliced so the cut corners stay crisp.
static func frame_box(_name: String, tint: Color = Color(0.035, 0.05, 0.085, 0.55), _margin: int = 64, pad: int = 14) -> StyleBox:
	return box(Color(tint.r, tint.g, tint.b, minf(tint.a, 0.55)), C_BORDER, 0, pad)

# Imported font resource (works in exported builds); falls back to Inter when the file is not in this build (an older base build under a newer patch).
static func _font(path: String, fallback: String) -> Font:
	if ResourceLoader.exists(path): return load(path) as Font
	return load(fallback) as Font

# Button/tab look: the Synty slab nine-sliced and tinted; falls back to a flat box when the sprite is missing.
static func btn_box(tint: Color, accent: bool = false) -> StyleBox:
	var b := box(tint, C_ACCENT, 0, 16)
	if accent: b.border_color = C_ACCENT; b.border_width_bottom = 2
	return b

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
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.9)); t.set_constant("outline_size", "Label", 3)
	# Panels
	t.set_stylebox("panel", "PanelContainer", art_panel())
	t.set_stylebox("panel", "Panel", box(C_PANEL))
	# Buttons
	for ty: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", ty, btn_box(C_RAISED)); t.set_stylebox("hover", ty, btn_box(C_HOVER, true))
		t.set_stylebox("pressed", ty, btn_box(C_PRESSED, true)); t.set_stylebox("focus", ty, box(Color(0, 0, 0, 0), C_ACCENT, 1))
		t.set_stylebox("disabled", ty, btn_box(Color(1, 1, 1, 0.02)))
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
	t.set_stylebox("tab_selected", "TabContainer", btn_box(Color(0, 0, 0, 0), true)); t.set_stylebox("tab_unselected", "TabContainer", btn_box(Color(0, 0, 0, 0)))
	t.set_stylebox("tab_hovered", "TabContainer", btn_box(C_RAISED)); t.set_stylebox("tab_focus", "TabContainer", box(Color(0, 0, 0, 0), C_ACCENT, 1))
	t.set_stylebox("panel", "TabContainer", box(Color(0, 0, 0, 0), C_BORDER, 0, PAD))
	t.set_color("font_selected_color", "TabContainer", C_ACCENT); t.set_color("font_unselected_color", "TabContainer", C_MUTED); t.set_color("font_hovered_color", "TabContainer", Color.WHITE)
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
