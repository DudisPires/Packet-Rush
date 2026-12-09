class_name DevicePalette
extends Card
## Loja: equipamentos do catálogo que o jogador compra e arrasta para a rede.

signal message(text: String, kind: ControlPanelLog.Kind)
## O jogador escolheu o tipo de cabo dos próximos fios (Catalog.CABLE_ETHERNET ou CABLE_FIBER).
signal cable_type_selected(cable_type: String)

var _entries: Array[PaletteEntry] = []
## Opções de cabo: { tipo: PaletteEntry }. Clicar escolhe o cabo dos próximos fios.
var _cable_entries := {}
var _selected_cable := Catalog.CABLE_ETHERNET
var _fiber_for_sale := true


func _ready() -> void:
	super._ready()
	get_content().add_theme_constant_override("separation", 10)
	for item in Catalog.items():
		var price := int(item.preco)
		_add_entry(_make_icon_holder(Device.type_from_name(item.tipo)), item.nome, item.detalhe,
			Catalog.money(price), item.id, item.tipo, price)
	_add_cable_entry(Catalog.CABLE_ETHERNET, "Cabo Ethernet", "barato, normal", Catalog.cable_price_per_meter())
	_add_cable_entry(Catalog.CABLE_FIBER, "Fibra óptica", "mais rápida", Catalog.fiber_price_per_meter())
	_refresh_cable_selection()
	var help := add_line("Arraste para comprar.\nClique num cabo para usá-lo.\nClique direito devolve.", UIStyle.TEXT_DIM, 11)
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
	for type in _cable_entries:
		var per_meter := level.cable_price(type)
		_cable_entries[type].set_price(per_meter, "%s/m" % Catalog.money(per_meter))
	# A fibra tem custo inicial por cabo: aparece no detalhe ("R$ 120 por cabo + metro").
	var initial := level.cable_initial(Catalog.CABLE_FIBER)
	_fiber_for_sale = level.sells_fiber()
	var fiber: PaletteEntry = _cable_entries[Catalog.CABLE_FIBER]
	fiber.modulate = Color.WHITE if _fiber_for_sale else Color(0.55, 0.55, 0.6)
	fiber.set_detail(("%s por cabo, mais rápida" % Catalog.money(initial)) if _fiber_for_sale else "fora de estoque")
	if not _fiber_for_sale and _selected_cable == Catalog.CABLE_FIBER:
		select_cable(Catalog.CABLE_ETHERNET)
	_refresh_cable_selection()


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


func _make_cable_holder(color: Color) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(44, 20)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.draw.connect(func():
		holder.draw_line(Vector2(2, 10), Vector2(42, 10), color, 4.0))
	return holder


func _add_cable_entry(type: String, text: String, detail: String, per_meter: int) -> void:
	var color := UIStyle.FIBER if type == Catalog.CABLE_FIBER else UIStyle.ACCENT
	var entry := _add_entry(_make_cable_holder(color), text, detail, "%s/m" % Catalog.money(per_meter))
	entry.tooltip_text = "Clique para usar este cabo nos próximos fios."
	entry.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	entry.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			select_cable(type))
	_cable_entries[type] = entry


## Escolhe o cabo dos próximos fios (se estiver à venda nesta fase).
func select_cable(type: String) -> void:
	if type == Catalog.CABLE_FIBER and not _fiber_for_sale:
		message.emit("A fibra óptica não está à venda nesta fase.", ControlPanelLog.Kind.WARNING)
		return
	if type == _selected_cable:
		return
	_selected_cable = type
	_refresh_cable_selection()
	cable_type_selected.emit(type)


func get_selected_cable() -> String:
	return _selected_cable


## Destaca o cabo escolhido com uma borda.
func _refresh_cable_selection() -> void:
	for type in _cable_entries:
		var entry: PaletteEntry = _cable_entries[type]
		if type == _selected_cable:
			var color := UIStyle.FIBER if type == Catalog.CABLE_FIBER else UIStyle.ACCENT
			entry.add_theme_stylebox_override("panel", UIStyle.panel_style(Color(color, 0.12), color))
		else:
			entry.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
