class_name UIStyle
extends RefCounted

const BG_DARK := Color("#07111f")
const PANEL_BG := Color("#0c1a2e")
const PANEL_BORDER := Color("#1f3b5c")
const GRID_LINE := Color("#13263f")
const ACCENT := Color("#3fa9ff")
const ACCENT_SOFT := Color("#2a6fb0")
const TEXT := Color("#e6f0ff")
const TEXT_DIM := Color("#8fa6c4")
const SUCCESS := Color("#3ccf6e")
const DANGER := Color("#ff5a5a")
const WARNING := Color("#ffc94a")
const PACKET := Color("#7df9ff")
const OBSTACLE := Color("#3b4250")
## Cor do cabo de fibra óptica (o Ethernet usa ACCENT).
const FIBER := Color("#ff9f43")
const OBSTACLE_LINE := Color("#6b7486")


static func panel_style(bg: Color = PANEL_BG, border: Color = PANEL_BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func apply_panel(panel: PanelContainer, bg: Color = PANEL_BG, border: Color = PANEL_BORDER) -> void:
	panel.add_theme_stylebox_override("panel", panel_style(bg, border))


static func apply_button(button: Button, color: Color, font_size: int = 16) -> void:
	var normal := panel_style(color.darkened(0.15), color)
	var hover := panel_style(color, color.lightened(0.3))
	var pressed := panel_style(color.darkened(0.35), color)
	var disabled := panel_style(PANEL_BG, PANEL_BORDER)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", TEXT_DIM)
	button.add_theme_font_size_override("font_size", font_size)


static func make_label(text: String, font_size: int = 14, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
