class_name DevicePalette
extends Card
## Loja: equipamentos do catálogo que o jogador compra e arrasta para a rede.

signal message(text: String, kind: ControlPanelLog.Kind)

var _entries: Array[PaletteEntry] = []
var _cable_entry: PaletteEntry


func _ready() -> void:
	super._ready()
	get_content().add_theme_constant_override("separation", 10)
	for item in Catalog.items():
		var price := int(item.preco)
		_add_entry(_make_icon_holder(Device.type_from_name(item.tipo)), item.nome, item.detalhe,
			Catalog.money(price), item.id, item.tipo, price)
	_cable_entry = _add_entry(_make_cable_holder(), "Cabo Ethernet", "cobrado por metro",
		"%s/m" % Catalog.money(Catalog.cable_price_per_meter()))
	var help := add_line("Arraste para comprar.\nClique direito devolve.", UIStyle.TEXT_DIM, 11)
	help.size_flags_vertical = Control.SIZE_EXPAND_FILL
	help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


func set_introduced(types: Array) -> void:
	for entry in _entries:
		entry.set_locked(entry.type_name not in types)


## Itens à venda e preços desta fase (que podem diferir do catálogo).
func apply_level(level: LevelData) -> void:
	for entry in _entries:
		entry.set_for_sale(level.is_for_sale(entry.model_id))
		var price := level.item_price(entry.model_id)
		entry.set_price(price, Catalog.money(price))
	var per_meter := level.cable_price_per_meter()
	_cable_entry.set_price(per_meter, "%s/m" % Catalog.money(per_meter))


## Atualiza quais itens cabem no saldo restante.
func set_balance(balance: int) -> void:
	for entry in _entries:
		entry.set_affordable(entry.price <= balance)


func unlock(type: String) -> void:
	for entry in _entries:
		if entry.type_name == type and entry.locked:
			await entry.unlock_animated()


func _add_entry(holder: Control, text: String, detail: String, price_text: String, model_id := "", type := "", price := 0) -> PaletteEntry:
	var entry := PaletteEntry.new()
	entry.setup(holder, text, detail, price_text, model_id, type, price)
	entry.blocked_used.connect(_on_blocked_used)
	get_content().add_child(entry)
	if model_id != "":
		_entries.append(entry)
	return entry


func _on_blocked_used(entry: PaletteEntry) -> void:
	var item_name := "%s (%s)" % [entry.label_text, entry.detail_text]
	if entry.locked:
		message.emit("%s ainda não foi apresentado. Ele será liberado em uma próxima fase." % entry.label_text, ControlPanelLog.Kind.WARNING)
	elif not entry.for_sale:
		message.emit("%s não está à venda nesta fase." % item_name, ControlPanelLog.Kind.WARNING)
	else:
		message.emit("Saldo insuficiente para comprar %s por %s. Devolva algum equipamento ou cabo (clique direito)." % [item_name, entry.price_text], ControlPanelLog.Kind.WARNING)


func _make_icon_holder(type: Device.Type) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(44, 40)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := DeviceIcon.new()
	icon.shape = type
	icon.scale = Vector2(0.6, 0.6)
	icon.position = holder.custom_minimum_size / 2.0
	holder.add_child(icon)
	return holder


func _make_cable_holder() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(44, 20)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.draw.connect(func():
		holder.draw_line(Vector2(2, 10), Vector2(42, 10), UIStyle.ACCENT, 4.0))
	return holder
