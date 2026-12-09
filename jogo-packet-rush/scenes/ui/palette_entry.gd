class_name PaletteEntry
extends PanelContainer
## Item da loja: um equipamento do catálogo que pode ser arrastado para a rede.

signal blocked_used(entry: PaletteEntry)

## Id do item no catálogo ("" = item só informativo, como o cabo).
var model_id := ""
## Tipo do dispositivo (computador, switch...), usado para liberar após a apresentação.
var type_name := ""
var label_text := ""
var detail_text := ""
var price_text := ""
var price := 0
var locked := false
var for_sale := true
var affordable := true

var _icon_holder: Control
var _name_label: Label
var _detail_label: Label
var _price_label: Label
var _shadow: ColorRect


func setup(icon: Control, text: String, detail: String, price_label: String, item_id := "", device_type := "", item_price := 0) -> void:
	_icon_holder = icon
	label_text = text
	detail_text = detail
	price_text = price_label
	model_id = item_id
	type_name = device_type
	price = item_price


func _ready() -> void:
	if not has_theme_stylebox_override("panel"):
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	mouse_filter = Control.MOUSE_FILTER_STOP

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon_holder)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	_name_label = UIStyle.make_label(label_text, 13)
	texts.add_child(_name_label)
	_detail_label = UIStyle.make_label(detail_text, 10, UIStyle.TEXT_DIM)
	texts.add_child(_detail_label)
	row.add_child(texts)

	_price_label = UIStyle.make_label(price_text, 13, UIStyle.WARNING)
	_price_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_price_label)
	add_child(row)

	_shadow = ColorRect.new()
	_shadow.color = Color(UIStyle.BG_DARK, 0.65)
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shadow)
	_refresh()


func set_locked(value: bool) -> void:
	locked = value
	_refresh()


func set_for_sale(value: bool) -> void:
	for_sale = value
	_refresh()


func set_detail(text: String) -> void:
	detail_text = text
	_refresh()


func set_price(value: int, text: String) -> void:
	price = value
	price_text = text
	if is_node_ready():
		_price_label.text = text


func set_affordable(value: bool) -> void:
	if affordable != value:
		affordable = value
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
	return model_id != "" and not locked and for_sale and affordable


func _refresh() -> void:
	if not is_node_ready():
		return
	_shadow.visible = locked
	_shadow.color.a = 0.65
	modulate = _target_modulate()
	_refresh_texts()
	mouse_default_cursor_shape = Control.CURSOR_DRAG if is_usable() else Control.CURSOR_ARROW


func _refresh_texts() -> void:
	_price_label.visible = not locked
	_price_label.add_theme_color_override("font_color", UIStyle.WARNING if affordable or model_id == "" else UIStyle.DANGER)
	if locked:
		_detail_label.text = "Em breve"
	elif model_id != "" and not for_sale:
		_detail_label.text = "Fora de estoque"
	else:
		_detail_label.text = detail_text


func _target_modulate() -> Color:
	if model_id == "":
		return Color.WHITE
	if locked:
		return Color(0.45, 0.45, 0.5)
	if not for_sale:
		return Color(0.55, 0.55, 0.6)
	return Color.WHITE


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not is_usable():
		return null
	var preview := Control.new()
	var icon := DeviceIcon.new()
	icon.shape = Device.type_from_name(type_name)
	icon.modulate = Color(1, 1, 1, 0.8)
	preview.add_child(icon)
	set_drag_preview(preview)
	return { "model_id": model_id }


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if model_id != "" and not is_usable():
			blocked_used.emit(self)
