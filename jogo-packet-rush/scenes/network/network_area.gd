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

## Emitido quando algo acontece que deve aparecer no log da fase.
signal message(text: String, kind: ControlPanelLog.Kind)

var _board: Node2D
var _cables_layer: Node2D
var _devices_layer: Node2D
var _packets_layer: Node2D
## Tamanho (em pixels) do conjunto de dispositivos, usado para centralizar.
var _board_size := Vector2.ZERO
var _hovered_device: Device = null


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


# --- Entrada de mouse ---------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_update_hover(event.global_position)


func _update_hover(global_point: Vector2) -> void:
	var device := _device_at(global_point)
	if device == _hovered_device:
		return
	if _hovered_device:
		_hovered_device.hovered = false
	_hovered_device = device
	if device:
		device.hovered = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if device else Control.CURSOR_ARROW


## Devolve o dispositivo sob o ponto (coordenadas globais), ou null.
func _device_at(global_point: Vector2) -> Device:
	for device in get_devices():
		if device.contains_global_point(global_point):
			return device
	return null
