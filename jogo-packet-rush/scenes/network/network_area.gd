class_name NetworkArea
extends Control
## Área da rede: o tabuleiro da fase com grid, obstáculos, dispositivos e cabos.
## O tabuleiro (`_board`) tem o tamanho da fase e é escalado para caber no painel;
## todas as posições internas são "coordenadas do tabuleiro" (célula × GRID_SIZE).

const GRID_SIZE := 40
const MIN_CELL_DISTANCE := 3
const DRAG_THRESHOLD := 8.0
## Passo das posições com o encaixe no grid desligado (em células; 0,1 m).
const FREE_STEP := 0.1
## Escala máxima ao ampliar mapas pequenos (no enquadramento inicial).
const MAX_SCALE := 1.25
## Zoom do jogador sobre o enquadramento inicial (roda do mouse).
const MIN_ZOOM := 0.6
const MAX_ZOOM := 3.0
const ZOOM_STEP := 1.15
## Quanto do tabuleiro precisa continuar visível ao arrastar a câmera (pixels).
const PAN_MARGIN := 80.0
## Primeiro número de host para IPs de servidores comprados (ex.: 192.168.1.100).
const SERVER_IP_START := 100

const DEVICE_SCENES := {
	"computador": preload("res://scenes/devices/computer.tscn"),
	"switch": preload("res://scenes/devices/switch.tscn"),
	"roteador": preload("res://scenes/devices/router.tscn"),
	"servidor": preload("res://scenes/devices/server.tscn"),
}

const CABLE_SCENE := preload("res://scenes/network/cable.tscn")

signal message(text: String, kind: ControlPanelLog.Kind)
## Total gasto (equipamentos comprados + cabos) mudou.
signal cost_changed(cost: int)

var editing_enabled := true:
	set(value):
		editing_enabled = value
		if not editing_enabled:
			_cancel_selection()
			_cancel_drag()

var _level: LevelData
var _board: Node2D
var _grid_layer: Node2D
var _wireless_layer: Node2D
var _cables_layer: Node2D
## Selos "FIXO" das paredes (acima dos cabos).
var _badges_layer: Node2D
var _devices_layer: Node2D
var _packets_layer: Node2D
var _hovered_device: Device = null
var _hovered_cable: Cable = null
## Fio sendo construído, em partes: cada trecho clicado já vira fio de verdade (cobrado)
## em _pending_base, com a ponta solta no fim. Começa num dispositivo (_pending_device)
## ou na ponta solta de um fio incompleto. Esc encerra e deixa o fio com ponta solta.
var _building := false
var _pending_device: Device = null
var _pending_base: Cable = null
var _preview_line: Line2D
## Rótulo com metros e preço do fio em construção, junto ao cursor.
var _preview_label: Node2D

var _pressed_device: Device = null
var _press_position := Vector2.ZERO
var _dragging := false
var _drag_origin_cell := Vector2.ZERO
var _highlight_cell = null
var _highlight_valid := true
## Multiplicador do alcance do Wi-Fi (efeitos especiais, ex.: interferência).
var wifi_range_multiplier := 1.0:
	set(value):
		wifi_range_multiplier = value
		if _wireless_layer:
			_wireless_layer.queue_redraw()
var _purchase_counter := 0
var _name_counters := {}
## Tipo de cabo usado nos fios novos (escolhido na Loja).
var cable_type := Catalog.CABLE_ETHERNET
## Parede sob o mouse (para mostrar o selo "FIXO"); -1 = nenhuma.
var _hovered_obstacle := -1
## Durante import_network: não escreve no log a cada compra.
var _quiet := false
var _clear_button: Button
## Câmera: zoom sobre o enquadramento inicial e deslocamento em pixels.
var _zoom := 1.0
var _pan := Vector2.ZERO
## Arrastar a câmera: botão do meio, ou botão esquerdo num espaço vazio.
var _camera_button := MOUSE_BUTTON_NONE
var _camera_press := Vector2.ZERO
var _camera_moved := false
var _fit_button: Button
var _snap_button: Button
## Encaixar no grid (true) ou posicionar livre em passos de FREE_STEP células (false).
## Vale para comprar/mover equipamentos e para as curvas dos cabos.
var snap_enabled := true:
	set(value):
		snap_enabled = value
		if _snap_button:
			_snap_button.set_pressed_no_signal(value)
			_snap_button.text = "Grid: encaixar" if value else "Grid: livre"
		if _grid_layer:
			_grid_layer.queue_redraw()


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_board = Node2D.new()
	_board.name = "Board"
	add_child(_board)
	_grid_layer = _add_layer("Grid")
	_grid_layer.draw.connect(_draw_grid)
	_wireless_layer = _add_layer("Wireless")
	_wireless_layer.draw.connect(_draw_wireless)
	_cables_layer = _add_layer("Cables")
	_badges_layer = _add_layer("WallBadges")
	_badges_layer.draw.connect(_draw_wall_badges)
	_devices_layer = _add_layer("Devices")
	_packets_layer = _add_layer("Packets")
	_preview_line = Line2D.new()
	_preview_line.width = 2.0
	_preview_line.default_color = Color(UIStyle.ACCENT, 0.5)
	_preview_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_preview_line.visible = false
	_cables_layer.add_child(_preview_line)
	_preview_label = Node2D.new()
	_preview_label.visible = false
	_preview_label.draw.connect(_draw_preview_label)
	_cables_layer.add_child(_preview_label)
	mouse_exited.connect(_clear_highlight)
	resized.connect(_fit_board)
	_fit_button = Button.new()
	_fit_button.text = "Ajustar visão"
	_fit_button.tooltip_text = "Volta o zoom e a posição para mostrar o mapa inteiro.\nRoda do mouse: zoom · arrastar espaço vazio ou botão do meio: mover"
	UIStyle.apply_button(_fit_button, UIStyle.ACCENT_SOFT, 12)
	_fit_button.focus_mode = Control.FOCUS_NONE
	_fit_button.pressed.connect(reset_view)
	add_child(_fit_button)
	_snap_button = Button.new()
	_snap_button.toggle_mode = true
	_snap_button.button_pressed = true
	_snap_button.text = "Grid: encaixar"
	_snap_button.tooltip_text = "Encaixar no grid: equipamentos e curvas dos cabos caem nas interseções.\nDesligado: posição livre (passos de 0,1 m)."
	UIStyle.apply_button(_snap_button, UIStyle.ACCENT_SOFT, 12)
	_snap_button.focus_mode = Control.FOCUS_NONE
	_snap_button.toggled.connect(func(on): snap_enabled = on)
	add_child(_snap_button)
	_clear_button = Button.new()
	_clear_button.text = "Limpar rede"
	_clear_button.tooltip_text = "Devolve todos os equipamentos comprados e todos os cabos (o dinheiro volta)."
	UIStyle.apply_button(_clear_button, UIStyle.ACCENT_SOFT, 12)
	_clear_button.focus_mode = Control.FOCUS_NONE
	_clear_button.pressed.connect(_on_clear_pressed)
	add_child(_clear_button)


func _add_layer(layer_name: String) -> Node2D:
	var layer := Node2D.new()
	layer.name = layer_name
	_board.add_child(layer)
	return layer


func load_level(level: LevelData) -> void:
	_level = level
	for data in level.devices:
		_spawn_device(data, data.cell)
	_fit_board()
	_network_changed()


# ---------------------------------------------------------------- tabuleiro

func map_size() -> Vector2i:
	return _level.map_size if _level else MapGeometry.DEFAULT_SIZE


## Tamanho do tabuleiro em pixels: 1 célula de margem nas bordas e 2 embaixo (nomes).
func board_pixel_size() -> Vector2:
	return MapGeometry.board_size(map_size()) * GRID_SIZE


## Escala e centraliza o tabuleiro para caber no painel, aplicando o zoom e o
## deslocamento da câmera do jogador.
func _fit_board() -> void:
	if _board == null or size.x <= 0 or size.y <= 0:
		return
	var board_size := board_pixel_size()
	var s := minf(MAX_SCALE, minf(size.x / board_size.x, size.y / board_size.y)) * _zoom
	_board.scale = Vector2(s, s)
	_pan = _clamp_pan(_pan, board_size * s)
	_board.position = ((size - board_size * s) / 2.0).floor() + _pan
	_grid_layer.queue_redraw()
	if _fit_button:
		_fit_button.size = _fit_button.get_combined_minimum_size()
		_fit_button.position = Vector2(size.x - _fit_button.size.x - 6, 6)
		_fit_button.visible = _zoom != 1.0 or _pan != Vector2.ZERO
	if _snap_button:
		# Canto de baixo: o tabuleiro tem uma faixa livre embaixo (nomes dos equipamentos).
		_snap_button.size = _snap_button.get_combined_minimum_size()
		_snap_button.position = Vector2(6, size.y - _snap_button.size.y - 6)
	if _clear_button and _snap_button:
		_clear_button.size = _clear_button.get_combined_minimum_size()
		_clear_button.position = Vector2(_snap_button.position.x + _snap_button.size.x + 6, _snap_button.position.y)


## Não deixa a câmera perder o tabuleiro de vista.
func _clamp_pan(pan: Vector2, scaled_board: Vector2) -> Vector2:
	var limit := ((scaled_board + size) / 2.0 - Vector2(PAN_MARGIN, PAN_MARGIN)).max(Vector2.ZERO)
	return pan.clamp(-limit, limit)


## Volta ao enquadramento inicial (mapa inteiro centralizado).
func reset_view() -> void:
	_zoom = 1.0
	_pan = Vector2.ZERO
	_fit_board()


func get_zoom() -> float:
	return _zoom


## Zoom mantendo fixo o ponto do mapa sob `anchor` (pixels locais do painel).
func zoom_at(anchor: Vector2, factor: float) -> void:
	var board_point := _to_board(anchor)
	# Equipamentos menores (distâncias grandes) permitem aproximar mais.
	_zoom = clampf(_zoom * factor, MIN_ZOOM, MAX_ZOOM / device_scale())
	_fit_board()
	_pan += anchor - (_board.position + board_point * _board.scale)
	_fit_board()
	_update_preview()


## Converte um ponto local do Control para coordenadas do tabuleiro.
func _to_board(local_point: Vector2) -> Vector2:
	return (local_point - _board.position) / _board.scale


## Posição (em células) sob um ponto do tabuleiro: interseção do grid com o encaixe
## ligado, ou passos de FREE_STEP com ele desligado.
func _cell_at(board_point: Vector2) -> Vector2:
	var cell := board_point / GRID_SIZE
	return cell.round() if snap_enabled else cell.snapped(Vector2(FREE_STEP, FREE_STEP))


static func cell_to_board(cell: Vector2) -> Vector2:
	return cell * GRID_SIZE


static func board_to_cell(point: Vector2) -> Vector2:
	return point / GRID_SIZE


func _obstacles() -> Array:
	return _level.obstacles if _level else []


## O caminho (pontos do tabuleiro) atravessa algum bloco? (paredes não bloqueiam cabo)
func path_blocked(path: Array) -> bool:
	return MapGeometry.path_blocked(path.map(func(p): return board_to_cell(p)), _obstacles())


## Custo de um caminho de cabo do tipo indicado (padrão: o tipo escolhido na Loja):
## { "meters", "wall_m", "cost" }. initial = custo fixo do cabo (-1 = o do tipo nesta
## fase; passe o do cabo existente ao continuar um fio, para não cobrar de novo).
func path_cost(path: Array, type := "", initial := -1) -> Dictionary:
	var meters := Cable.meters_for_path(path, GRID_SIZE, _meters_per_cell())
	var wall := MapGeometry.wall_meters(path.map(func(p): return board_to_cell(p)), _obstacles(), _meters_per_cell())
	var kind := type if type != "" else cable_type
	var fixed := initial if initial >= 0 else _level.cable_initial(kind)
	return { "meters": meters, "wall_m": wall,
		"cost": fixed + meters * _level.cable_price(kind) + wall * _level.cable_wall_price_per_meter() }


# ---------------------------------------------------------------- consultas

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


## Cabo funcionando entre dois dispositivos (ou null).
func get_cable_between(a: Device, b: Device) -> Cable:
	for cable in a.cables:
		if cable.connects(a, b) and not cable.is_cut():
			return cable
	return null


## Computadores e servidores na rede agora: [{ "id", "type" }].
func get_endpoints() -> Array:
	var list := []
	for device in get_devices():
		if device.get_type_name() in LevelData.ENDPOINT_TYPES:
			list.append({ "id": device.device_id, "type": device.get_type_name() })
	return list


func count_of_type(type_name: String) -> int:
	return get_devices().filter(func(d): return d.get_type_name() == type_name).size()


func get_packets_layer() -> Node2D:
	return _packets_layer


## Total gasto: equipamentos comprados + metros de cabo.
func total_cost() -> int:
	var total := 0
	for device in get_devices():
		total += device.price
	for cable in get_cables():
		total += cable.cost()
	return total


func remaining_budget() -> int:
	return (_level.budget if _level else 0) - total_cost()


## Pares [roteador, computador] em que o computador está no alcance do Wi-Fi
## e nenhuma parede fica no caminho do sinal.
func get_wireless_links() -> Array:
	var links := []
	for router in get_devices():
		if not router.has_wifi() or router.is_down():
			continue
		for client in get_devices():
			if client.accepts_wifi() and _in_wifi_range(router, client):
				links.append([router, client])
	return links


func wifi_range_px(router: Device) -> float:
	return router.wifi_range_m * wifi_range_multiplier / _meters_per_cell() * GRID_SIZE


## Metros por quadrado nesta fase (maior em "distâncias grandes").
func _meters_per_cell() -> float:
	return _level.meters_per_cell if _level else 1.0


## Tamanho dos equipamentos nesta fase (menor em "distâncias grandes").
func device_scale() -> float:
	return _level.device_scale if _level else 1.0


func _in_wifi_range(router: Device, client: Device) -> bool:
	if router.position.distance_to(client.position) > wifi_range_px(router) + 0.5:
		return false
	return not MapGeometry.wifi_blocked(board_to_cell(router.position), board_to_cell(client.position), _obstacles())


# ---------------------------------------------------------------- compra e venda

## Compra um item do catálogo e o coloca no grid.
func place_device(model_id: String, cell: Vector2) -> Device:
	var item := Catalog.get_item(model_id)
	if item.is_empty():
		return null
	var price := _level.item_price(model_id)
	if price > remaining_budget():
		message.emit("Saldo insuficiente: %s (%s) custa %s e restam %s do orçamento." % [
			item.nome, item.detalhe, Catalog.money(price), Catalog.money(remaining_budget())], ControlPanelLog.Kind.ERROR)
		return null
	var problem := _cell_problem(cell, null)
	if problem != "":
		message.emit(problem, ControlPanelLog.Kind.ERROR)
		return null
	_purchase_counter += 1
	_name_counters[item.nome] = _name_counters.get(item.nome, 0) + 1
	var data := {
		"id": "compra_%d" % _purchase_counter,
		"type": item.tipo,
		"name": "%s %d" % [item.nome, _name_counters[item.nome]],
		"subtitle": item.detalhe,
		"model_id": model_id,
		"price": price,
		"ports": int(item.get("portas", -1)),
		"wifi_range_m": float(item.get("alcance", 0)),
	}
	if item.tipo == "servidor":
		# Servidores enviam e recebem pacotes, então precisam de um IP na rede da fase.
		data.ip = _free_server_ip()
	var device := _spawn_device(data, cell)
	if not _quiet:
		message.emit("%s (%s) comprado por %s." % [device.display_name, item.detalhe, Catalog.money(price)], ControlPanelLog.Kind.INFO)
	_network_changed()
	return device


## Próximo IP livre na rede dos computadores da fase (ex.: 192.168.1.100).
func _free_server_ip() -> String:
	var base := "192.168.1"
	for device in get_devices():
		if device.get_type_name() == "computador" and IpUtils.is_valid_ip(device.ip_address):
			base = device.ip_address.substr(0, device.ip_address.rfind("."))
			break
	var used := get_devices().map(func(d): return d.ip_address)
	for host in range(SERVER_IP_START, 255):
		var ip := "%s.%d" % [base, host]
		if ip not in used:
			return ip
	return "%s.254" % base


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
	message.emit("%s devolvido: %s voltaram para o orçamento." % [device.display_name, Catalog.money(device.price)], ControlPanelLog.Kind.INFO)
	_network_changed()


func _spawn_device(data: Dictionary, cell: Vector2) -> Device:
	var device: Device = DEVICE_SCENES[data.type].instantiate()
	device.setup(data)
	device.scale = Vector2.ONE * device_scale()
	device.position = cell_to_board(Vector2(cell))
	_devices_layer.add_child(device)
	return device


## Redesenha as ligações Wi-Fi (ex.: depois que um efeito derruba um roteador).
func redraw_wireless() -> void:
	_wireless_layer.queue_redraw()


func _network_changed() -> void:
	_wireless_layer.queue_redraw()
	cost_changed.emit(total_cost())


func _cell_problem(cell: Vector2, ignore: Device) -> String:
	if not MapGeometry.in_bounds(Vector2(cell), map_size()):
		return "Posição fora da área da rede: coloque o dispositivo mais para dentro do grid."
	if MapGeometry.obstacle_at(Vector2(cell), _obstacles()) != null:
		return "Não dá para instalar um equipamento em cima de uma parede."
	for other in get_devices():
		if other == ignore:
			continue
		var diff: Vector2 = (other.position / GRID_SIZE - cell).abs()
		var min_distance := MIN_CELL_DISTANCE * device_scale()
		if diff.x < min_distance and diff.y < min_distance:
			return "Muito perto de %s: deixe um espaço entre os dispositivos para os cabos e os nomes ficarem visíveis." % other.display_name
	return ""


# ---------------------------------------------------------------- cabos

## Liga a e b com um cabo que passa pelas dobras `bends` (pontos do tabuleiro).
func try_connect(a: Device, b: Device, bends: Array[Vector2] = []) -> bool:
	if a == b:
		return false
	for cable in get_cables():
		if cable.connects(a, b):
			message.emit("%s e %s já estão ligados por um cabo." % [a.display_name, b.display_name], ControlPanelLog.Kind.WARNING)
			return false
	for device in [a, b]:
		if not device.has_free_port():
			message.emit(_ports_full_message(device), ControlPanelLog.Kind.ERROR)
			return false
	var path: Array = [a.position]
	path.append_array(bends)
	path.append(b.position)
	if path_blocked(path):
		message.emit("O cabo atravessaria um bloco maciço. Clique em pontos vazios do grid antes de clicar no destino para fazer curvas e desviar.", ControlPanelLog.Kind.ERROR)
		return false
	var cost_info := path_cost(path)
	var meters: int = cost_info.meters
	var price: int = cost_info.cost
	if price > remaining_budget():
		message.emit("Saldo insuficiente: um cabo de %d m entre %s e %s custa %s e restam %s. Aproxime os equipamentos ou use menos cabo." % [
			meters, a.display_name, b.display_name, Catalog.money(price), Catalog.money(remaining_budget())], ControlPanelLog.Kind.ERROR)
		return false

	var cable := _new_cable()
	cable.connect_devices(a, b, bends)
	var curves := "" if bends.is_empty() else ", %d curva(s)" % bends.size()
	if cost_info.wall_m > 0:
		curves += ", %d m dentro de parede" % cost_info.wall_m
	message.emit("Cabo ligado: %s <-> %s (%d m%s, %s)." % [a.display_name, b.display_name, meters, curves, Catalog.money(price)], ControlPanelLog.Kind.INFO)
	_network_changed()
	return true


func _new_cable(type := "") -> Cable:
	var cable: Cable = CABLE_SCENE.instantiate()
	cable.cable_type = type if type != "" else cable_type
	cable.price_per_meter = _level.cable_price(cable.cable_type)
	cable.initial_cost = _level.cable_initial(cable.cable_type)
	cable.meters_per_cell = _meters_per_cell()
	cable.width_scale = device_scale()
	cable.latency_factor = Catalog.fiber_latency_factor() if cable.cable_type == Catalog.CABLE_FIBER else 1.0
	cable.wall_price_per_meter = _level.cable_wall_price_per_meter()
	cable.obstacles = _obstacles()
	# Fica abaixo da linha de prévia e do rótulo de metragem.
	_cables_layer.add_child(cable)
	_cables_layer.move_child(cable, 0)
	return cable


## Continua um fio incompleto (com a ponta solta no fim) passando por `bends` até `device`.
func try_extend(base: Cable, device: Device, bends: Array[Vector2] = []) -> bool:
	if base.device_a == device:
		message.emit("O fio já começa em %s: escolha outro dispositivo para a outra ponta." % device.display_name, ControlPanelLog.Kind.WARNING)
		return false
	if base.device_a:
		for cable in get_cables():
			if cable.connects(base.device_a, device):
				message.emit("%s e %s já estão ligados por um cabo." % [base.device_a.display_name, device.display_name], ControlPanelLog.Kind.WARNING)
				return false
	if not device.has_free_port():
		message.emit(_ports_full_message(device), ControlPanelLog.Kind.ERROR)
		return false
	var new_part: Array = [base.path.back()]
	new_part.append_array(bends)
	new_part.append(device.position)
	if path_blocked(new_part):
		message.emit("O fio atravessaria um bloco maciço. Clique em pontos vazios do grid para fazer curvas e desviar.", ControlPanelLog.Kind.ERROR)
		return false
	var full: Array[Vector2] = base.path.duplicate()
	full.append_array(bends)
	full.append(device.position)
	var extra: int = path_cost(full, base.cable_type, base.initial_cost).cost - base.cost()
	if extra > remaining_budget():
		message.emit("Saldo insuficiente: completar o fio custa mais %s e restam %s." % [Catalog.money(extra), Catalog.money(remaining_budget())], ControlPanelLog.Kind.ERROR)
		return false
	base.setup_path(full, base.device_a, device)
	var origin := base.device_a.display_name if base.device_a else "ponta solta"
	message.emit("Fio completado: %s <-> %s (%d m no total, mais %s)." % [origin, device.display_name, base.length_m, Catalog.money(extra)], ControlPanelLog.Kind.INFO)
	_network_changed()
	return true


func remove_cable(cable: Cable) -> void:
	message.emit("Fio removido: %s <-> %s (%s devolvidos)." % [_end_name(cable.device_a), _end_name(cable.device_b), Catalog.money(cable.cost())], ControlPanelLog.Kind.INFO)
	_destroy_cable(cable)
	_network_changed()


## Remove só o trecho `segment` (de path[i] a path[i+1]). O que sobra de cada lado
## continua no mapa como fio incompleto, com a ponta solta onde o trecho estava.
func remove_cable_segment(cable: Cable, segment: int) -> void:
	if segment < 0 or segment + 1 >= cable.path.size():
		return
	var left: Array[Vector2] = cable.path.slice(0, segment + 1)
	var right: Array[Vector2] = cable.path.slice(segment + 1)
	var old_cost := cable.cost()
	var type := cable.cable_type
	var initial := cable.initial_cost
	var a := cable.device_a
	var b := cable.device_b
	var pieces_cost := 0
	_destroy_cable(cable)
	for piece in [[left, a, null], [right, null, b]]:
		if piece[0].size() >= 2:
			var c := _new_cable(type)
			# O custo inicial fica só no primeiro pedaço que sobrar.
			c.initial_cost = initial
			initial = 0
			c.setup_path(piece[0], piece[1], piece[2])
			pieces_cost += c.cost()
	message.emit("Trecho removido: %s devolvidos. Clique na ponta solta (anel amarelo) para continuar o fio." % Catalog.money(old_cost - pieces_cost), ControlPanelLog.Kind.INFO)
	_network_changed()


func _destroy_cable(cable: Cable) -> void:
	if cable == _hovered_cable:
		_hovered_cable = null
	cable.disconnect_devices()
	_cables_layer.remove_child(cable)
	cable.queue_free()


func _end_name(device: Device) -> String:
	return device.display_name if device else "ponta solta"


## Fio com ponta solta sob o ponto (pixels globais) e qual ponta: [cable, 0|1] ou [].
func _free_end_at(global_point: Vector2) -> Array:
	var local := _board.to_local(global_point)
	for cable in get_cables():
		if cable.is_complete():
			continue
		var end := cable.free_end_at(local)
		if end >= 0:
			return [cable, end]
	return []


func get_incomplete_cables() -> Array[Cable]:
	var list: Array[Cable] = []
	for cable in get_cables():
		if not cable.is_complete():
			list.append(cable)
	return list


func _ports_full_message(device: Device) -> String:
	if device.max_ports == 1:
		return "%s tem só 1 porta de rede e ela já está em uso. Para ligar vários dispositivos entre si, use um switch." % device.display_name
	return "%s já está com todas as suas %d portas ocupadas. Remova um cabo (clique direito) ou use um modelo com mais portas." % [device.display_name, device.max_ports]


## Coloca o próximo trecho do fio em construção até `cell`. O trecho vira fio de
## verdade na hora (cobrado); o fio fica com a ponta solta ali até chegar a um destino.
func _add_bend(cell: Vector2) -> void:
	if not MapGeometry.in_bounds(Vector2(cell), map_size()):
		message.emit("A curva do cabo precisa ficar dentro da área da rede.", ControlPanelLog.Kind.WARNING)
		return
	var point := cell_to_board(Vector2(cell))
	var last := _pending_last_point()
	if point == last:
		return
	if path_blocked([last, point]):
		message.emit("Esse trecho do cabo atravessaria um bloco maciço: escolha outro ponto para a curva.", ControlPanelLog.Kind.WARNING)
		return
	var path := _pending_path()
	path.append(point)
	var extra: int = path_cost(path, _pending_type(), _pending_initial()).cost - (_pending_base.cost() if _pending_base else 0)
	if extra > remaining_budget():
		message.emit("Saldo insuficiente: esse trecho custa %s e restam %s." % [Catalog.money(extra), Catalog.money(remaining_budget())], ControlPanelLog.Kind.ERROR)
		return
	if _pending_base:
		_pending_base.setup_path(path, _pending_base.device_a, null)
	else:
		_pending_base = _new_cable()
		_pending_base.setup_path(path, _pending_device, null)
	_network_changed()
	_update_preview()


## Custo fixo do fio em construção: o do fio sendo continuado, ou -1 (o do tipo).
func _pending_initial() -> int:
	return _pending_base.initial_cost if _pending_base else -1


## Tipo do fio em construção: o do fio que está sendo continuado, ou o escolhido na Loja.
func _pending_type() -> String:
	return _pending_base.cable_type if _pending_base else cable_type


## Caminho já colocado do fio em construção (do começo até a ponta solta).
func _pending_path() -> Array[Vector2]:
	if _pending_base:
		return _pending_base.path.duplicate()
	var start: Array[Vector2] = [_pending_device.position]
	return start


func _pending_last_point() -> Vector2:
	return _pending_path().back()


## Começa um fio novo a partir de um dispositivo.
func _start_wire(device: Device) -> void:
	_cancel_selection()
	_building = true
	_pending_device = device
	_pending_base = null
	device.selected = true
	_preview_line.visible = true
	_preview_label.visible = true
	_update_preview()


## Continua um fio incompleto pela ponta solta `end` (0 = começo, 1 = fim).
func _continue_wire(cable: Cable, end: int) -> void:
	_cancel_selection()
	if end == 0:
		cable.reverse()
	_building = true
	_pending_base = cable
	_pending_device = cable.device_a
	if _pending_device:
		_pending_device.selected = true
	_preview_line.visible = true
	_preview_label.visible = true
	_update_preview()


## Ponto onde a prévia termina: o dispositivo sob o mouse, ou a célula mais próxima.
func _preview_end() -> Vector2:
	if _hovered_device:
		return _hovered_device.position
	return cell_to_board(_cell_at(_board.get_local_mouse_position()))


func _update_preview() -> void:
	if not _building:
		return
	# Os trechos já colocados são fio de verdade; a prévia é só o próximo trecho.
	var pts: Array[Vector2] = [_pending_last_point(), _preview_end()]
	_preview_line.points = PackedVector2Array(pts)
	var blocked := path_blocked([pts[pts.size() - 2], pts[pts.size() - 1]])
	var line_color := UIStyle.FIBER if _pending_type() == Catalog.CABLE_FIBER else UIStyle.ACCENT
	_preview_line.default_color = Color(UIStyle.DANGER if blocked else line_color, 0.6)
	_preview_label.queue_redraw()


## Metros do fio em construção (até o cursor) e quanto ele vai custar a mais.
func _preview_stats() -> Dictionary:
	var pts := _pending_path()
	pts.append(_preview_end())
	var info := path_cost(pts, _pending_type(), _pending_initial())
	var extra: int = info.cost
	if _pending_base:
		extra -= _pending_base.cost()
	return { "meters": info.meters, "wall_m": info.wall_m, "extra": extra, "end": pts.back(),
		"blocked": path_blocked([pts[pts.size() - 2], pts[pts.size() - 1]]) }


func _draw_preview_label() -> void:
	if not _building:
		return
	var stats := _preview_stats()
	var wall_text := " (%d m em parede)" % stats.wall_m if stats.wall_m > 0 else ""
	var kind := " fibra" if _pending_type() == Catalog.CABLE_FIBER else ""
	var text := "%d m%s%s · %s" % [stats.meters, kind, wall_text, Catalog.money(stats.extra)]
	if _pending_base:
		text = "%d m%s%s · +%s" % [stats.meters, kind, wall_text, Catalog.money(stats.extra)]
	var bad: bool = stats.blocked or stats.extra > remaining_budget()
	var font := ThemeDB.fallback_font
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var pos: Vector2 = stats.end + Vector2(14, -26)
	var box := Rect2(pos - Vector2(5, 2), text_size + Vector2(10, 4))
	_preview_label.draw_rect(box, Color(UIStyle.BG_DARK, 0.95))
	_preview_label.draw_rect(box, UIStyle.DANGER if bad else UIStyle.ACCENT, false, 1.5)
	_preview_label.draw_string(font, pos + Vector2(0, text_size.y - 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
		UIStyle.DANGER if bad else UIStyle.TEXT)


# ---------------------------------------------------------------- arrastar da loja

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary and data.has("model_id")) or not editing_enabled:
		return false
	var cell := _cell_at(_to_board(at_position))
	_set_highlight(cell, _cell_problem(cell, null) == "")
	return true


func _drop_data(at_position: Vector2, data: Variant) -> void:
	_clear_highlight()
	place_device(data.model_id, _cell_at(_to_board(at_position)))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_clear_highlight()


func _set_highlight(cell: Vector2, valid: bool) -> void:
	if _highlight_cell != null and _highlight_cell == cell and _highlight_valid == valid:
		return
	_highlight_cell = cell
	_highlight_valid = valid
	_grid_layer.queue_redraw()


func _clear_highlight() -> void:
	if _highlight_cell != null:
		_highlight_cell = null
		_grid_layer.queue_redraw()


# ---------------------------------------------------------------- desenho

func _draw_grid() -> void:
	var board_size := board_pixel_size()
	# Sem encaixe, o grid fica mais apagado (serve só de referência).
	var grid_color := UIStyle.GRID_LINE if snap_enabled else Color(UIStyle.GRID_LINE, 0.45)
	var x := 0.0
	while x <= board_size.x:
		_grid_layer.draw_line(Vector2(x, 0), Vector2(x, board_size.y), grid_color)
		x += GRID_SIZE
	var y := 0.0
	while y <= board_size.y:
		_grid_layer.draw_line(Vector2(0, y), Vector2(board_size.x, y), grid_color)
		y += GRID_SIZE
	_grid_layer.draw_rect(Rect2(Vector2.ZERO, board_size), UIStyle.PANEL_BORDER, false, 2.0)
	MapGeometry.draw_obstacles(_grid_layer, _obstacles(), GRID_SIZE)
	if _highlight_cell != null:
		var color := UIStyle.SUCCESS if _highlight_valid else UIStyle.DANGER
		var rect := Rect2(Vector2(_highlight_cell) * GRID_SIZE - Vector2(GRID_SIZE, GRID_SIZE), Vector2(GRID_SIZE, GRID_SIZE) * 2)
		_grid_layer.draw_rect(rect, Color(color, 0.15))
		_grid_layer.draw_rect(rect, color, false, 2.0)


## Selo "FIXO" da parede sob o mouse (numa planta com muitas paredes, mostrar o selo
## em todas poluiria o mapa; os dispositivos fixos mostram o selo sempre).
func _draw_wall_badges() -> void:
	if _hovered_obstacle >= 0 and _hovered_obstacle < _obstacles().size():
		var o: Dictionary = _obstacles()[_hovered_obstacle]
		Device.draw_fixed_badge(_badges_layer, MapGeometry.obstacle_center(o) * GRID_SIZE)


func _obstacle_index_at(board_point: Vector2) -> int:
	var point := board_to_cell(board_point)
	var obstacles := _obstacles()
	for i in obstacles.size():
		if MapGeometry.distance_to_obstacle(point, obstacles[i]) < 0.15:
			return i
	return -1


func _draw_wireless() -> void:
	for router in get_devices():
		if router.has_wifi():
			var radius := wifi_range_px(router)
			_wireless_layer.draw_circle(router.position, radius, Color(UIStyle.SUCCESS, 0.06))
			_wireless_layer.draw_arc(router.position, radius, 0, TAU, 64, Color(UIStyle.SUCCESS, 0.45), 1.5, true)
	for link in get_wireless_links():
		_wireless_layer.draw_dashed_line(link[0].position, link[1].position, Color(UIStyle.SUCCESS, 0.8), 2.0, 8.0)


# ---------------------------------------------------------------- mouse

func _gui_input(event: InputEvent) -> void:
	if _handle_camera(event):
		return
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


## Zoom (roda) e arrastar a câmera. Funciona até durante a transmissão.
## Devolve true se o evento foi usado pela câmera.
func _handle_camera(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_at(event.position, ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP)
		accept_event()
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_camera_button = MOUSE_BUTTON_MIDDLE if event.pressed else MOUSE_BUTTON_NONE
		_camera_moved = false
		accept_event()
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed \
			and not _building and _device_at(event.global_position) == null \
			and _free_end_at(event.global_position).is_empty():
		# Botão esquerdo num espaço vazio: pode virar arrasto de câmera.
		_camera_button = MOUSE_BUTTON_LEFT
		_camera_press = event.position
		_camera_moved = false
		_cancel_selection()
		return true
	if event is InputEventMouseButton and not event.pressed and event.button_index == _camera_button:
		_camera_button = MOUSE_BUTTON_NONE
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		return true
	if event is InputEventMouseMotion and _camera_button != MOUSE_BUTTON_NONE:
		if not _camera_moved and _camera_button == MOUSE_BUTTON_LEFT and event.position.distance_to(_camera_press) < DRAG_THRESHOLD:
			return true
		_camera_moved = true
		mouse_default_cursor_shape = Control.CURSOR_MOVE
		_pan += event.relative
		_fit_board()
		return true
	return false


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_cancel_selection()
		_cancel_drag()


func _on_mouse_motion(event: InputEventMouseMotion) -> void:
	_update_hover(event.global_position)
	_update_preview()

	if _pressed_device == null or not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	if not _dragging and event.position.distance_to(_press_position) > DRAG_THRESHOLD:
		if _pressed_device.fixed:
			message.emit("%s faz parte do cenário desta fase e não pode ser movido." % _pressed_device.display_name, ControlPanelLog.Kind.WARNING)
			_pressed_device = null
			return
		_dragging = true
		_drag_origin_cell = _pressed_device.position / GRID_SIZE
		_cancel_selection()
	if _dragging:
		var cell := _cell_at(_to_board(event.position))
		_move_device(_pressed_device, cell)
		_set_highlight(cell, _move_problem(_pressed_device) == "")


func _on_left_press(event: InputEventMouseButton) -> void:
	var device := _device_at(event.global_position)
	if device == null:
		if _building:
			_add_bend(_cell_at(_to_board(event.position)))
		else:
			var end := _free_end_at(event.global_position)
			if not end.is_empty():
				_continue_wire(end[0], end[1])
			else:
				_cancel_selection()
		return
	_pressed_device = device
	_press_position = event.position
	_dragging = false


## Problema da posição atual de um dispositivo arrastado ("" = ok).
func _move_problem(device: Device) -> String:
	var problem := _cell_problem(device.position / GRID_SIZE, device)
	if problem != "":
		return problem
	for cable in device.cables:
		if path_blocked(cable.full_path()):
			return "Nessa posição um cabo de %s atravessaria um bloco maciço." % device.display_name
	if remaining_budget() < 0:
		return "Nessa posição os cabos de %s ficariam mais compridos e o gasto passaria do orçamento em %s." % [
			device.display_name, Catalog.money(-remaining_budget())]
	return ""


func _on_left_release() -> void:
	if _pressed_device == null:
		return
	var device := _pressed_device
	_pressed_device = null
	if _dragging:
		_dragging = false
		_clear_highlight()
		var problem := _move_problem(device)
		if problem != "":
			message.emit(problem, ControlPanelLog.Kind.ERROR)
			_move_device(device, _drag_origin_cell)
		return
	_on_device_clicked(device)


func _on_device_clicked(device: Device) -> void:
	if not _building:
		if not device.has_free_port():
			message.emit(_ports_full_message(device), ControlPanelLog.Kind.ERROR)
			return
		_start_wire(device)
		return
	if device == _pending_device:
		# Clicar de novo na origem encerra a construção (o que já foi feito fica).
		_cancel_selection()
		return
	var done := try_extend(_pending_base, device) if _pending_base else try_connect(_pending_device, device)
	if done:
		_cancel_selection()


func _on_right_click(global_point: Vector2) -> void:
	if _building:
		_undo_last_segment()
		return
	var device := _device_at(global_point)
	if device:
		remove_device(device)
		return
	var cable := _cable_at(global_point)
	if cable:
		if Input.is_key_pressed(KEY_SHIFT):
			remove_cable(cable)
		else:
			remove_cable_segment(cable, cable.segment_at(_board.to_local(global_point)))


func _move_device(device: Device, cell: Vector2) -> void:
	var target := cell_to_board(Vector2(cell))
	if device.position == target:
		return
	device.position = target
	for cable in device.cables:
		cable.update_points()
	_network_changed()


## Clique direito na construção: remove o último trecho colocado (devolvendo o
## dinheiro). Sem trechos, encerra a construção.
func _undo_last_segment() -> void:
	if _pending_base == null:
		_cancel_selection()
		return
	var path := _pending_base.path.duplicate()
	path.pop_back()
	if path.size() >= 2:
		_pending_base.setup_path(path, _pending_base.device_a, null)
	else:
		_destroy_cable(_pending_base)
		_pending_base = null
		if _pending_device == null:
			_cancel_selection()
	_network_changed()
	_update_preview()


func _cancel_selection() -> void:
	if _pending_device:
		_pending_device.selected = false
	if _building and _pending_base and not _pending_base.is_complete():
		message.emit("Fio deixado com ponta solta (%d m). Clique no anel amarelo para continuar." % _pending_base.length_m, ControlPanelLog.Kind.INFO)
	_building = false
	_pending_device = null
	_pending_base = null
	if _preview_line:
		_preview_line.visible = false
		_preview_label.visible = false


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
	var cable: Cable = null if (device or _building) else _cable_at(global_point)
	if cable != _hovered_cable:
		if _hovered_cable:
			_hovered_cable.hovered = false
			_hovered_cable.hovered_segment = -1
		_hovered_cable = cable
		if cable:
			cable.hovered = true
	if cable:
		# Destaca só o trecho que o clique direito vai remover.
		cable.hovered_segment = cable.segment_at(_board.to_local(global_point))
	var wall := -1 if (device or cable) else _obstacle_index_at(_board.to_local(global_point))
	if wall != _hovered_obstacle:
		_hovered_obstacle = wall
		_badges_layer.queue_redraw()
	var free_end := not _building and not device and not _free_end_at(global_point).is_empty()
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (device or cable or free_end) else Control.CURSOR_ARROW


func _device_at(global_point: Vector2) -> Device:
	for device in get_devices():
		if _dragging and device == _pressed_device:
			continue
		if device.contains_global_point(global_point):
			return device
	return null


func _cable_at(global_point: Vector2) -> Cable:
	var local := _board.to_local(global_point)
	for cable in get_cables():
		if cable.is_near(local):
			return cable
	return null


# ---------------------------------------------------------------- guardar e restaurar

## Rede montada pelo jogador, para guardar e restaurar depois (posições em células):
## { "equipamentos": [{ "id", "modelo", "posicao" }],
##   "cabos": [{ "tipo", "caminho": [[x, y], ...], "de": id ou "", "ate": id ou "" }] }
func export_network() -> Dictionary:
	var devices := []
	for device in get_devices():
		if device.fixed or device.model_id == "":
			continue
		var cell := board_to_cell(device.position)
		devices.append({ "id": device.device_id, "modelo": device.model_id, "posicao": [cell.x, cell.y] })
	var cables := []
	for cable in get_cables():
		var points := []
		for p in cable.path:
			var cell := board_to_cell(p)
			points.append([cell.x, cell.y])
		cables.append({
			"tipo": cable.cable_type,
			"custo_inicial": cable.initial_cost,
			"caminho": points,
			"de": cable.device_a.device_id if cable.device_a else "",
			"ate": cable.device_b.device_id if cable.device_b else "",
		})
	return { "equipamentos": devices, "cabos": cables }


## Restaura uma rede guardada por export_network. O que não couber mais (posição
## inválida, sem porta, sem saldo, bloco no caminho) é ignorado.
## Devolve { "devices", "cables", "skipped" }.
func import_network(data: Dictionary) -> Dictionary:
	var result := { "devices": 0, "cables": 0, "skipped": 0 }
	var by_old_id := {}
	_quiet = true
	for d in data.get("equipamentos", []):
		var pos: Array = d.get("posicao", [0, 0])
		var device := place_device(str(d.get("modelo", "")), Vector2(float(pos[0]), float(pos[1])))
		if device:
			by_old_id[str(d.get("id", ""))] = device
			result.devices += 1
		else:
			result.skipped += 1
	for c in data.get("cabos", []):
		var a := _restored_device(str(c.get("de", "")), by_old_id)
		var b := _restored_device(str(c.get("ate", "")), by_old_id)
		var path: Array[Vector2] = []
		for p in c.get("caminho", []):
			path.append(cell_to_board(Vector2(float(p[0]), float(p[1]))))
		var type := str(c.get("tipo", Catalog.CABLE_ETHERNET))
		if type == Catalog.CABLE_FIBER and not _level.sells_fiber():
			type = Catalog.CABLE_ETHERNET
		if a:
			path[0] = a.position
		if b:
			path[path.size() - 1] = b.position
		var ok := path.size() >= 2 and not path_blocked(path)
		ok = ok and (a == null or a.has_free_port()) and (b == null or b.has_free_port())
		ok = ok and (a == null or b == null or not get_cables().any(func(x): return x.connects(a, b)))
		var initial := mini(int(c.get("custo_inicial", _level.cable_initial(type))), _level.cable_initial(type))
		ok = ok and path_cost(path, type, initial).cost <= remaining_budget()
		if not ok:
			result.skipped += 1
			continue
		var restored := _new_cable(type)
		restored.initial_cost = initial
		restored.setup_path(path, a, b)
		result.cables += 1
	_quiet = false
	_network_changed()
	return result


## Dispositivo de um cabo guardado: fixo da fase (mesmo id) ou comprado (id novo).
func _restored_device(id: String, by_old_id: Dictionary) -> Device:
	if id == "":
		return null
	if by_old_id.has(id):
		return by_old_id[id]
	var fixed_device := get_device_by_id(id)
	return fixed_device if fixed_device and fixed_device.fixed else null


## Devolve tudo que o jogador comprou e todos os cabos.
func clear_network() -> void:
	_cancel_selection()
	_quiet = true
	for cable in get_cables():
		_destroy_cable(cable)
	for device in get_devices():
		if not device.fixed:
			if device == _hovered_device:
				_hovered_device = null
			_devices_layer.remove_child(device)
			device.queue_free()
	_quiet = false
	_network_changed()


func _on_clear_pressed() -> void:
	if not editing_enabled:
		message.emit("Aguarde: a rede não pode ser alterada agora.", ControlPanelLog.Kind.WARNING)
		return
	clear_network()
	message.emit("Rede limpa: todos os equipamentos e cabos foram devolvidos.", ControlPanelLog.Kind.INFO)
