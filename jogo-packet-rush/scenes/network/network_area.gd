class_name NetworkArea
extends Control
## Área central da fase: desenha o grid e contém os dispositivos, cabos e pacotes.
## Todos ficam dentro de "Board" (um Node2D), que é centralizado na área.
## Toda a entrada de mouse da rede é tratada aqui em _gui_input.

## Tamanho de uma célula do grid, em pixels. As posições do JSON são em células.
const GRID_SIZE := 40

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

## Quando false (ex.: durante a transmissão), o jogador não pode mexer nos cabos.
var editing_enabled := true:
	set(value):
		editing_enabled = value
		if not editing_enabled:
			_cancel_selection()

var _board: Node2D
var _cables_layer: Node2D
var _devices_layer: Node2D
var _packets_layer: Node2D
## Tamanho (em pixels) do conjunto de dispositivos, usado para centralizar.
var _board_size := Vector2.ZERO
var _hovered_device: Device = null
var _hovered_cable: Cable = null
## Primeiro dispositivo clicado, esperando o segundo clique para criar o cabo.
var _pending_device: Device = null
## Linha "fantasma" do dispositivo selecionado até o mouse.
var _preview_line: Line2D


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
	resized.connect(_center_board)


func _add_layer(layer_name: String) -> Node2D:
	var layer := Node2D.new()
	layer.name = layer_name
	_board.add_child(layer)
	return layer


## Cria os dispositivos da fase nas posições definidas no JSON.
func load_devices(level: LevelData) -> void:
	var max_cell := Vector2i.ZERO
	for data in level.devices:
		var device: Device = DEVICE_SCENES[data.type].instantiate()
		device.setup(data)
		device.position = Vector2(data.cell) * GRID_SIZE
		_devices_layer.add_child(device)
		max_cell = max_cell.max(data.cell)
	_board_size = Vector2(max_cell) * GRID_SIZE
	_center_board()


func get_devices() -> Array[Device]:
	var list: Array[Device] = []
	for child in _devices_layer.get_children():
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
		if child is Cable:
			list.append(child)
	return list


## Camada onde os pacotes animados devem ser adicionados.
func get_packets_layer() -> Node2D:
	return _packets_layer


## Centraliza o Board na área, alinhado ao grid (para os dispositivos ficarem
## exatamente sobre as interseções das linhas).
func _center_board() -> void:
	if _board == null:
		return
	# Desconta um pouco embaixo por causa dos textos (nome/IP) sob os ícones.
	var offset := (size - _board_size - Vector2(0, 40)) / 2.0
	_board.position = (offset / GRID_SIZE).floor() * GRID_SIZE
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


# --- Entrada de mouse ---------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_update_hover(event.global_position)
		if _pending_device:
			_preview_line.points = PackedVector2Array([_pending_device.position, _board.get_local_mouse_position()])
	elif event is InputEventMouseButton and event.pressed:
		if not editing_enabled:
			message.emit("Aguarde o fim da transmissão para alterar os cabos.", ControlPanelLog.Kind.WARNING)
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_on_left_click(event.global_position)
			MOUSE_BUTTON_RIGHT:
				_on_right_click(event.global_position)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_cancel_selection()


## Clique esquerdo: 1º clique seleciona um dispositivo, 2º clique em outro cria o cabo.
func _on_left_click(global_point: Vector2) -> void:
	var device := _device_at(global_point)
	if device == null or device == _pending_device:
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


## Clique direito: remove o cabo sob o mouse (ou cancela a seleção).
func _on_right_click(global_point: Vector2) -> void:
	if _pending_device:
		_cancel_selection()
		return
	var cable := _cable_at(global_point)
	if cable:
		remove_cable(cable)


func _cancel_selection() -> void:
	if _pending_device:
		_pending_device.selected = false
	_pending_device = null
	if _preview_line:
		_preview_line.visible = false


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
func _device_at(global_point: Vector2) -> Device:
	for device in get_devices():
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
