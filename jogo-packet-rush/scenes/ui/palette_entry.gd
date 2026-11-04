class_name PaletteEntry
extends PanelContainer

signal blocked_used(entry: PaletteEntry)

var type_name := ""
var label_text := ""
var locked := false
var count := 0
var has_required := false

var _icon_holder: Control
var _name_label: Label
var _required_label: Label
var _count_label: Label
var _shadow: ColorRect


func setup(icon: Control, text: String, draggable_type: String) -> void:
	_icon_holder = icon
	label_text = text
	type_name = draggable_type


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	mouse_filter = Control.MOUSE_FILTER_STOP

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon_holder)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	_name_label = UIStyle.make_label(label_text, 13)
	texts.add_child(_name_label)
	_required_label = UIStyle.make_label("Obrigatório", 10, UIStyle.WARNING)
	_required_label.visible = false
	texts.add_child(_required_label)
	row.add_child(texts)

	_count_label = UIStyle.make_label("", 14, UIStyle.ACCENT)
	_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_count_label)
	add_child(row)

	_shadow = ColorRect.new()
	_shadow.color = Color(UIStyle.BG_DARK, 0.65)
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shadow)
	_refresh()


func set_locked(value: bool) -> void:
	locked = value
	_refresh()


func set_count(value: int, required_left: bool) -> void:
	count = value
	has_required = required_left
	_refresh()


func unlock_animated() -> void:
	locked = false
	_refresh_texts()
	var tween := create_tween()
	tween.tween_property(_shadow, "color:a", 0.0, 0.6)
	tween.parallel().tween_property(self, "modulate", Color(1.6, 1.6, 1.6), 0.3)
	tween.tween_property(self, "modulate", _target_modulate(), 0.4)
	await tween.finished
	_refresh()


func is_usable() -> bool:
	return type_name != "" and not locked and count > 0


func _refresh() -> void:
	if not is_node_ready():
		return
	_shadow.visible = locked
	_shadow.color.a = 0.65
	modulate = _target_modulate()
	_refresh_texts()
	mouse_default_cursor_shape = Control.CURSOR_DRAG if is_usable() else Control.CURSOR_ARROW


func _refresh_texts() -> void:
	_count_label.visible = type_name != "" and not locked
	_count_label.text = "x%d" % count
	if locked:
		_required_label.text = "Em breve"
		_required_label.add_theme_color_override("font_color", UIStyle.TEXT)
		_required_label.visible = true
	else:
		_required_label.text = "Obrigatório"
		_required_label.add_theme_color_override("font_color", UIStyle.WARNING)
		_required_label.visible = has_required and count > 0


func _target_modulate() -> Color:
	if type_name == "":
		return Color.WHITE
	if locked:
		return Color(0.45, 0.45, 0.5)
	if count == 0:
		return Color(0.55, 0.55, 0.6)
	return Color.WHITE


func _get_drag_data(_at_position: Vector2) -> Variant:
	if type_name == "":
		return null
	if not is_usable():
		return null
	var preview := Control.new()
	var icon := DeviceIcon.new()
	icon.shape = Device.type_from_name(type_name)
	icon.modulate = Color(1, 1, 1, 0.8)
	preview.add_child(icon)
	set_drag_preview(preview)
	return { "device_type": type_name }


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if type_name != "" and not is_usable():
			blocked_used.emit(self)
