class_name ControlPanelLog
extends Card

enum Kind { INFO, SUCCESS, WARNING, ERROR }

var _text: RichTextLabel
var _start_msec := 0


func _ready() -> void:
	super._ready()
	_start_msec = Time.get_ticks_msec()
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_following = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", 13)
	_text.add_theme_color_override("default_color", UIStyle.TEXT)
	_text.add_theme_stylebox_override("normal", UIStyle.panel_style(UIStyle.BG_DARK))
	get_content().add_child(_text)


func log_message(message: String, kind: Kind = Kind.INFO) -> void:
	var color: Color = {
		Kind.INFO: UIStyle.TEXT,
		Kind.SUCCESS: UIStyle.SUCCESS,
		Kind.WARNING: UIStyle.WARNING,
		Kind.ERROR: UIStyle.DANGER,
	}[kind]
	_text.append_text("[color=#%s][%s][/color]   [color=#%s]%s[/color]\n" % [
		UIStyle.TEXT_DIM.to_html(false), _timestamp(),
		color.to_html(false), message.replace("[", "[lb]"),
	])


func clear() -> void:
	_text.clear()


func _timestamp() -> String:
	var seconds := (Time.get_ticks_msec() - _start_msec) / 1000
	return "%02d:%02d" % [seconds / 60, seconds % 60]
