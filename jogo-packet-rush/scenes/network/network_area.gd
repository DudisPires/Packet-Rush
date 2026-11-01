class_name NetworkArea
extends Control
## Área central da fase: desenha o grid e contém os dispositivos, cabos e pacotes.
## Todos ficam dentro de "Board" (um Node2D) com origem no canto do grid.
## Toda a entrada de mouse da rede é tratada aqui em _gui_input, e os
## dispositivos chegam por arrastar-e-soltar do painel Dispositivos
## (_can_drop_data / _drop_data).
##
## Controles do jogador:
## - arrastar do painel para o grid: coloca um dispositivo
## - arrastar um dispositivo: move
## - clicar em um dispositivo e depois em outro: cria um cabo
## - clique direito no cabo: remove o cabo
## - clique direito no dispositivo: devolve ao painel (e remove os cabos dele)

## Tamanho de uma célula do grid, em pixels. As posições do JSON são em células.
const GRID_SIZE := 40
## Distância mínima (em células) entre dois dispositivos, para nomes/IPs não
## ficarem um em cima do outro.
const MIN_CELL_DISTANCE := 3
## Quanto o mouse precisa andar (px) para um clique virar "arrastar".
const DRAG_THRESHOLD := 8.0

## Cena de cada tipo de dispositivo (chave = "tipo" do JSON).
const DEVICE_SCENES := {
	"computador": preload("res://scenes/devices/computer.tscn"),
	"switch": preload("res://scenes/devices/switch.tscn"),
	"roteador": preload("res://scenes/devices/router.tscn"),
	"servidor": preload("res://scenes/devices/server.tscn"),
}

const CABLE_SCENE := preload("res://scenes/network/cable.tscn")

## Emitido quando algo acontece que deve aparecer no log da fase.
signal message(text: String, kind: ControlPanelLog.Kind)
## Emitido sempre que um cabo é criado ou removido.
signal cables_changed(count: int)
## Emitido quando um dispositivo é colocado na rede ou devolvido ao painel.
signal devices_changed

## Quando false (ex.: durante a transmissão), o jogador não pode mexer na rede.
var editing_enabled := true:
	set(value):
		editing_enabled = value
		if not editing_enabled:
			_cancel_selection()
			_cancel_drag()

var _level: LevelData
var _board: Node2D
var _cables_layer: Node2D
var _devices_layer: Node2D
var _packets_layer: Node2D
var _hovered_device: Device = null
var _hovered_cable: Cable = null
## Primeiro dispositivo clicado, esperando o segundo clique para criar o cabo.
var _pending_device: Device = null
## Linha "fantasma" do dispositivo selecionado até o mouse.
var _preview_line: Line2D

## Dispositivo em que o botão esquerdo foi pressionado (pode virar clique ou arrasto).
var _pressed_device: Device = null
var _press_position := Vector2.ZERO
var _dragging := false
## Célula onde o dispositivo estava antes de começar a ser arrastado.
var _drag_origin_cell := Vector2i.ZERO
## Célula destacada no grid enquanto algo é arrastado por cima (null = nenhuma).
var _highlight_cell = null
var _highlight_valid := true


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Camadas: cabos embaixo, dispositivos no meio, pacotes por cima.
	_board = Node2D.new()
	_board.name = "Board"
	add_child(_board)
	_cables_layer = _add_layer("Cables")
	_devices_layer = _add_layer("Devices")
	_packets_layer = _add_layer("Packets")
	_preview_line = Line2D.new()
	_preview_line.width = 2.0
	_preview_line.default_color = Color(UIStyle.ACCENT, 0.5)
	_preview_line.visible = false
	_cables_layer.add_child(_preview_line)
	mouse_exited.connect(_clear_highlight)


func _add_layer(layer_name: String) -> Node2D:
	var layer := Node2D.new()
	layer.name = layer_name
	_board.add_child(layer)
	return layer


## Guarda o estoque da fase e já coloca os dispositivos fixos (com "posicao").
func load_level(level: LevelData) -> void:
	_level = level
	for data in level.devices:
		if data.fixed:
			_spawn_device(data, data.cell)
	devices_changed.emit()


# --- Consultas -----------------------------------------------------------------

func get_devices() -> Array[Device]:
	var list: Array[Device] = []
	for child in _devices_layer.get_children():
		if not child.is_queued_for_deletion():
			list.append(child)
	return list


func get_device_by_id(id: String) -> Device:
	for device in get_devices():
		if device.device_id == id:
			return device
	return null


func get_cables() -> Array[Cable]:
	var list: Array[Cable] = []
	for child in _cables_layer.get_children():
		if child is Cable and not child.is_queued_for_deletion():
			list.append(child)
	return list


## Camada onde os pacotes animados devem ser adicionados.
func get_packets_layer() -> Node2D:
	return _packets_layer


## Dispositivos do estoque de um tipo que ainda não foram colocados na rede.
func get_unplaced(type: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if _level == null:
		return list
	for data in _level.devices:
		if data.type == type and get_device_by_id(data.id) == null:
			list.append(data)
	return list


## Dispositivos obrigatórios que ainda estão no painel (não foram colocados).
func get_missing_required() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for type in DEVICE_SCENES:
		for data in get_unplaced(type):
			if data.required:
				list.append(data)
	return list


# --- Dispositivos ------------------------------------------------------------

## Coloca na célula o próximo dispositivo do estoque daquele tipo.
func place_device(type: String, cell: Vector2i) -> Device:
	var available := get_unplaced(type)
	if available.is_empty():
		message.emit("Não há mais %s disponível nesta fase." % type, ControlPanelLog.Kind.WARNING)
		return null
	var problem := _cell_problem(cell, null)
	if problem != "":
		message.emit(problem, ControlPanelLog.Kind.ERROR)
		return null
	var device := _spawn_device(available[0], cell)
	message.emit("%s (%s) colocado na rede." % [device.display_name, device.ip_address], ControlPanelLog.Kind.INFO)
	devices_changed.emit()
	return device


## Devolve o dispositivo ao painel, removendo os cabos ligados a ele.
func remove_device(device: Device) -> void:
	if device.fixed:
		message.emit("%s faz parte do cenário desta fase e não pode ser removido." % device.display_name, ControlPanelLog.Kind.WARNING)
		return
	for cable in device.cables.duplicate():
		remove_cable(cable)
	if device == _hovered_device:
		_hovered_device = null
	_devices_layer.remove_child(device)
	device.queue_free()
	message.emit("%s voltou para o painel de dispositivos." % device.display_name, ControlPanelLog.Kind.INFO)
	devices_changed.emit()


func _spawn_device(data: Dictionary, cell: Vector2i) -> Device:
	var device: Device = DEVICE_SCENES[data.type].instantiate()
	device.setup(data)
	device.position = Vector2(cell) * GRID_SIZE
	_devices_layer.add_child(device)
	return device


## Diz o que impede um dispositivo de ficar nessa célula ("" = pode).
## "ignore" é o próprio dispositivo sendo movido (não conta como vizinho).
func _cell_problem(cell: Vector2i, ignore: Device) -> String:
	var max_cell := _max_cell()
	if cell.x < 1 or cell.y < 1 or cell.x > max_cell.x or cell.y > max_cell.y:
		return "Posição fora da área da rede: coloque o dispositivo mais para dentro do grid."
	for other in get_devices():
		if other == ignore:
			continue
		var diff: Vector2i = (other.get_cell(GRID_SIZE) - cell).abs()
		if diff.x < MIN_CELL_DISTANCE and diff.y < MIN_CELL_DISTANCE:
			return "Muito perto de %s: deixe um espaço entre os dispositivos para os cabos e os nomes ficarem visíveis." % other.display_name
	return ""


## Maior célula utilizável (deixa margem para os textos embaixo dos ícones).
func _max_cell() -> Vector2i:
	return Vector2i(int(size.x / GRID_SIZE) - 1, int(size.y / GRID_SIZE) - 2)


func _cell_at(local_point: Vector2) -> Vector2i:
	return Vector2i((local_point / GRID_SIZE).round())


# --- Cabos ---------------------------------------------------------------------

## Tenta ligar dois dispositivos. Se não for possível, explica o motivo no log.
func try_connect(a: Device, b: Device) -> bool:
	for cable in get_cables():
		if cable.connects(a, b):
			message.emit("%s e %s já estão ligados por um cabo." % [a.display_name, b.display_name], ControlPanelLog.Kind.WARNING)
			return false
	for device in [a, b]:
		if not device.has_free_port():
			message.emit(_ports_full_message(device), ControlPanelLog.Kind.ERROR)
			return false

	var cable: Cable = CABLE_SCENE.instantiate()
	_cables_layer.add_child(cable)
	cable.connect_devices(a, b)
	message.emit("Cabo ligado: %s <-> %s." % [a.display_name, b.display_name], ControlPanelLog.Kind.INFO)
	cables_changed.emit(get_cables().size())
	return true


func remove_cable(cable: Cable) -> void:
	message.emit("Cabo removido: %s <-> %s." % [cable.device_a.display_name, cable.device_b.display_name], ControlPanelLog.Kind.INFO)
	if cable == _hovered_cable:
		_hovered_cable = null
	cable.disconnect_devices()
	_cables_layer.remove_child(cable)
	cable.queue_free()
	cables_changed.emit(get_cables().size())


## Mensagem didática para quando um dispositivo não tem mais portas livres.
func _ports_full_message(device: Device) -> String:
	if device.max_ports == 1:
		return "%s tem só 1 porta de rede e ela já está em uso. Para ligar vários dispositivos entre si, use um switch." % device.display_name
	return "%s já está com todas as suas %d portas ocupadas. Remova um cabo (clique direito) para liberar uma porta." % [device.display_name, device.max_ports]


# --- Arrastar do painel (drag and drop do Godot) -------------------------------

## O painel Dispositivos manda { "device_type": "computador" } ao arrastar.
func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary and data.has("device_type")) or not editing_enabled:
		return false
	_set_highlight(_cell_at(at_position), _cell_problem(_cell_at(at_position), null) == "")
	return true


func _drop_data(at_position: Vector2, data: Variant) -> void:
	_clear_highlight()
	place_device(data.device_type, _cell_at(at_position))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_clear_highlight()


func _set_highlight(cell: Vector2i, valid: bool) -> void:
	if _highlight_cell != null and _highlight_cell == cell and _highlight_valid == valid:
		return
	_highlight_cell = cell
	_highlight_valid = valid
	queue_redraw()


func _clear_highlight() -> void:
	if _highlight_cell != null:
		_highlight_cell = null
		queue_redraw()


func _draw() -> void:
	# Grid de fundo.
	var x := 0.0
	while x <= size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), UIStyle.GRID_LINE)
		x += GRID_SIZE
	var y := 0.0
	while y <= size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), UIStyle.GRID_LINE)
		y += GRID_SIZE
	# Onde o dispositivo arrastado vai cair (verde = pode, vermelho = não pode).
	if _highlight_cell != null:
		var color := UIStyle.SUCCESS if _highlight_valid else UIStyle.DANGER
		var rect := Rect2(Vector2(_highlight_cell) * GRID_SIZE - Vector2(GRID_SIZE, GRID_SIZE), Vector2(GRID_SIZE, GRID_SIZE) * 2)
		draw_rect(rect, Color(color, 0.15))
		draw_rect(rect, color, false, 2.0)


# --- Entrada de mouse ---------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_on_mouse_motion(event)
	elif event is InputEventMouseButton:
		if event.pressed and not editing_enabled:
			message.emit("Aguarde: a rede não pode ser alterada agora.", ControlPanelLog.Kind.WARNING)
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_on_left_press(event)
			else:
				_on_left_release()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_on_right_click(event.global_position)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_cancel_selection()
		_cancel_drag()


func _on_mouse_motion(event: InputEventMouseMotion) -> void:
	_update_hover(event.global_position)
	if _pending_device:
		_preview_line.points = PackedVector2Array([_pending_device.position, _board.get_local_mouse_position()])

	# Botão esquerdo segurado sobre um dispositivo: vira arrasto.
	if _pressed_device == null or not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	if not _dragging and event.position.distance_to(_press_position) > DRAG_THRESHOLD:
		if _pressed_device.fixed:
			message.emit("%s faz parte do cenário desta fase e não pode ser movido." % _pressed_device.display_name, ControlPanelLog.Kind.WARNING)
			_pressed_device = null
			return
		_dragging = true
		_drag_origin_cell = _pressed_device.get_cell(GRID_SIZE)
		_cancel_selection()
	if _dragging:
		var cell := _cell_at(event.position)
		_move_device(_pressed_device, cell)
		_set_highlight(cell, _cell_problem(cell, _pressed_device) == "")


func _on_left_press(event: InputEventMouseButton) -> void:
	var device := _device_at(event.global_position)
	if device == null:
		_cancel_selection()
		return
	_pressed_device = device
	_press_position = event.position
	_dragging = false


func _on_left_release() -> void:
	if _pressed_device == null:
		return
	var device := _pressed_device
	_pressed_device = null
	if _dragging:
		_dragging = false
		_clear_highlight()
		var problem := _cell_problem(device.get_cell(GRID_SIZE), device)
		if problem != "":
			message.emit(problem, ControlPanelLog.Kind.ERROR)
			_move_device(device, _drag_origin_cell)
		return
	_on_device_clicked(device)


## Clique (sem arrastar): 1º clique seleciona, 2º clique em outro cria o cabo.
func _on_device_clicked(device: Device) -> void:
	if device == _pending_device:
		_cancel_selection()
		return
	if _pending_device == null:
		if not device.has_free_port():
			message.emit(_ports_full_message(device), ControlPanelLog.Kind.ERROR)
			return
		_pending_device = device
		device.selected = true
		_preview_line.points = PackedVector2Array([device.position, device.position])
		_preview_line.visible = true
		return
	try_connect(_pending_device, device)
	_cancel_selection()


## Clique direito: cancela a seleção, ou devolve o dispositivo ao painel,
## ou remove o cabo sob o mouse.
func _on_right_click(global_point: Vector2) -> void:
	if _pending_device:
		_cancel_selection()
		return
	var device := _device_at(global_point)
	if device:
		remove_device(device)
		return
	var cable := _cable_at(global_point)
	if cable:
		remove_cable(cable)


func _move_device(device: Device, cell: Vector2i) -> void:
	device.position = Vector2(cell) * GRID_SIZE
	for cable in device.cables:
		cable.update_points()


func _cancel_selection() -> void:
	if _pending_device:
		_pending_device.selected = false
	_pending_device = null
	if _preview_line:
		_preview_line.visible = false


## Cancela um arrasto em andamento, devolvendo o dispositivo ao lugar original.
func _cancel_drag() -> void:
	if _dragging and _pressed_device:
		_move_device(_pressed_device, _drag_origin_cell)
	_dragging = false
	_pressed_device = null
	_clear_highlight()


func _update_hover(global_point: Vector2) -> void:
	var device := _device_at(global_point)
	if device != _hovered_device:
		if _hovered_device:
			_hovered_device.hovered = false
		_hovered_device = device
		if device:
			device.hovered = true
	# Cabo só fica destacado se o mouse não estiver sobre um dispositivo.
	var cable: Cable = null if device else _cable_at(global_point)
	if cable != _hovered_cable:
		if _hovered_cable:
			_hovered_cable.hovered = false
		_hovered_cable = cable
		if cable:
			cable.hovered = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (device or cable) else Control.CURSOR_ARROW


## Devolve o dispositivo sob o ponto (coordenadas globais), ou null.
## O que está sendo arrastado é ignorado.
func _device_at(global_point: Vector2) -> Device:
	for device in get_devices():
		if _dragging and device == _pressed_device:
			continue
		if device.contains_global_point(global_point):
			return device
	return null


## Devolve o cabo sob o ponto (coordenadas globais), ou null.
func _cable_at(global_point: Vector2) -> Cable:
	var local := _board.to_local(global_point)
	for cable in get_cables():
		if cable.is_near(local):
			return cable
	return null
