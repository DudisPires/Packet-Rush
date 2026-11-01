class_name DevicePalette
extends Card
## Painel "Dispositivos" (à esquerda): legenda com o ícone e o nome de cada
## tipo de dispositivo e do cabo de rede. Nesta versão os dispositivos já vêm
## posicionados pela fase, então o painel é só informativo.

const ENTRIES := [
	[Device.Type.COMPUTER, "Computador"],
	[Device.Type.SERVER, "Servidor"],
	[Device.Type.SWITCH, "Switch"],
	[Device.Type.ROUTER, "Roteador"],
]


func _ready() -> void:
	super._ready()
	get_content().add_theme_constant_override("separation", 14)
	for entry in ENTRIES:
		_add_entry(_make_icon_holder(entry[0]), entry[1])
	_add_entry(_make_cable_holder(), "Cabo de Rede")


func _add_entry(holder: Control, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(holder)
	var label := UIStyle.make_label(text, 13)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	get_content().add_child(row)


## Um Control de tamanho fixo com um DeviceIcon (Node2D) centralizado dentro.
func _make_icon_holder(type: Device.Type) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(48, 40)
	var icon := DeviceIcon.new()
	icon.shape = type
	icon.scale = Vector2(0.65, 0.65)
	icon.position = holder.custom_minimum_size / 2.0
	holder.add_child(icon)
	return holder


func _make_cable_holder() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(48, 20)
	holder.draw.connect(func():
		holder.draw_line(Vector2(2, 10), Vector2(46, 10), UIStyle.ACCENT, 4.0))
	return holder
