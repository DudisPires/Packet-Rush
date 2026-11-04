class_name DevicePalette
extends Card

signal message(text: String, kind: ControlPanelLog.Kind)

const ENTRIES := [
	["computador", "Computador"],
	["servidor", "Servidor"],
	["switch", "Switch"],
	["roteador", "Roteador"],
]

var _entries := {}


func _ready() -> void:
	super._ready()
	get_content().add_theme_constant_override("separation", 10)
	for e in ENTRIES:
		_add_entry(_make_icon_holder(Device.type_from_name(e[0])), e[1], e[0])
	_add_entry(_make_cable_holder(), "Cabo de Rede", "")
	var help := add_line("Arraste para a rede.\nClique direito devolve.", UIStyle.TEXT_DIM, 11)
	help.size_flags_vertical = Control.SIZE_EXPAND_FILL
	help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


func set_introduced(types: Array) -> void:
	for type in _entries:
		_entries[type].set_locked(type not in types)


func set_count(type: String, count: int, required_left: bool) -> void:
	_entries[type].set_count(count, required_left)


func unlock(type: String) -> void:
	await _entries[type].unlock_animated()


func _add_entry(holder: Control, text: String, type: String) -> void:
	var entry := PaletteEntry.new()
	entry.setup(holder, text, type)
	entry.blocked_used.connect(_on_blocked_used)
	get_content().add_child(entry)
	if type != "":
		_entries[type] = entry


func _on_blocked_used(entry: PaletteEntry) -> void:
	if entry.locked:
		message.emit("%s ainda não foi apresentado. Ele será liberado em uma próxima fase." % entry.label_text, ControlPanelLog.Kind.WARNING)
	else:
		message.emit("Não há %s disponível para colocar nesta fase." % entry.label_text.to_lower(), ControlPanelLog.Kind.WARNING)


func _make_icon_holder(type: Device.Type) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(48, 40)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := DeviceIcon.new()
	icon.shape = type
	icon.scale = Vector2(0.65, 0.65)
	icon.position = holder.custom_minimum_size / 2.0
	holder.add_child(icon)
	return holder


func _make_cable_holder() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(48, 20)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.draw.connect(func():
		holder.draw_line(Vector2(2, 10), Vector2(46, 10), UIStyle.ACCENT, 4.0))
	return holder
