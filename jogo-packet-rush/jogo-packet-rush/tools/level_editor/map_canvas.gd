class_name LevelEditorMap
extends Control
## Mapa do editor de fases: posiciona dispositivos fixos, paredes e blocos.
## O tamanho do grid vem da fase ("tamanho") e o desenho se ajusta ao espaço.
##   Dispositivo: clique num lugar vazio coloca o tipo escolhido; arrastar move;
##                clique seleciona; clique direito remove.
##   Parede (WALL_TOOL): arraste de um ponto a outro; a espessura vem de wall_thickness_m.
##   Bloco (BLOCK_TOOL): arraste de um canto ao outro (obstáculo retangular maciço).
##   Clique numa parede/bloco seleciona; clique direito remove.
##   Encaixe: com snap_enabled, tudo cai nas interseções do grid; sem, em passos de 0,1.
##   Zoom: roda do mouse (na direção do cursor); botão do meio arrasta o mapa.

signal device_added(type: String, pos: Vector2)
signal device_moved(index: int, pos: Vector2)
signal device_removed(index: int)
## obstacle: obstáculo no formato do JSON ("parede" com de/ate/espessura, ou "bloco").
signal obstacle_added(obstacle: Dictionary)
signal obstacle_removed(index: int)
signal obstacle_selected(index: int)
signal selection_changed(index: int)
signal message(text: String)

const WALL_TOOL := "parede"
const BLOCK_TOOL := "bloco"
## Distância mínima entre centros de dispositivos fixos (em células).
const MIN_DEVICE_DISTANCE := 2.0
## Passo das posições com o encaixe no grid desligado (em células).
const FREE_STEP := 0.1
const MIN_CELL_PX := 10.0
const MAX_CELL_PX := 44.0
const MIN_ZOOM := 0.5
const MAX_ZOOM := 6.0
const ZOOM_STEP := 1.15
## Tamanho do ícone em relação à célula (no jogo, o ícone ocupa ~1,6 célula).
const ICON_RATIO := 0.8 / NetworkArea.GRID_SIZE

## Escala da fase: equipamentos menores e mais metros por quadrado em "distâncias grandes".
var device_scale := 1.0
var meters_per_cell := 1.0
## Ferramenta atual: tipo de dispositivo, WALL_TOOL, BLOCK_TOOL ou "" (só selecionar).
var place_type := ""
## Encaixar no grid (true) ou posicionar livre em passos de 0,1 (false).
var snap_enabled := true
## Espessura das paredes novas, em metros.
var wall_thickness_m := MapGeometry.DEFAULT_WALL_THICKNESS_M
var selected := -1:
	set(value):
		selected = value
		queue_redraw()
var selected_obstacle := -1:
	set(value):
		selected_obstacle = value
		queue_redraw()

var _devices: Array = []
var _obstacles: Array = []
var _map_size := MapGeometry.DEFAULT_SIZE
var _icons: Array[DeviceIcon] = []
var _drag_index := -1
var _drag_moved := false
## Desenho em andamento (parede ou bloco): ponto inicial e atual, em células.
var _shape_start = null
var _shape_end := Vector2.ZERO
var _hover_point = null
## A cruz do cursor grudou numa parede existente (ponta ou linha)?
var _hover_snapped := false
## Distância (em células) em que a ponta de uma parede nova gruda numa parede existente.
const WALL_SNAP_RADIUS := 0.45
## Escala atual: pixels por célula e canto do tabuleiro.
var _cell := 32.0
var _origin := Vector2.ZERO
var _zoom := 1.0
var _pan := Vector2.ZERO
var _panning := false


func _ready() -> void:
	custom_minimum_size = Vector2(300, 200)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(_layout)
	mouse_exited.connect(func(): _hover_point = null; queue_redraw())


## devices: "dispositivos" do JSON; obstacles: "obstaculos"; map_size: "tamanho".
func set_level(devices: Array, obstacles: Array, map_size: Vector2i) -> void:
	_devices = devices
	_obstacles = obstacles
	_map_size = map_size
	for icon in _icons:
		icon.queue_free()
	_icons.clear()
	for d in _devices:
		var icon := DeviceIcon.new()
		icon.shape = Device.type_from_name(d.tipo)
		add_child(icon)
		_icons.append(icon)
	if selected >= _devices.size():
		selected = -1
	if selected_obstacle >= _obstacles.size():
		selected_obstacle = -1
	_layout()


static func pos_of(d: Dictionary) -> Vector2:
	return Vector2(float(d.posicao[0]), float(d.posicao[1]))


## Número para o JSON: inteiro quando é inteiro, senão 1 casa decimal.
static func json_number(v: float) -> Variant:
	# Via texto, para 7.3 virar exatamente 7.3 (snappedf daria 7.300000000000001).
	var r := ("%.1f" % v).to_float()
	return int(round(r)) if is_equal_approx(r, round(r)) else r


static func geometry_obstacles(obstacles: Array) -> Array:
	return obstacles.map(func(o): return MapGeometry.from_json(o))


## Problema de colocar um dispositivo neste ponto ("" = ok).
func cell_problem(pos: Vector2, ignore_index: int) -> String:
	if not MapGeometry.in_bounds(pos, _map_size):
		return "Fora do mapa: x vai de 1 a %d e y de 1 a %d." % [_map_size.x, _map_size.y]
	if MapGeometry.obstacle_at(pos, geometry_obstacles(_obstacles)) != null:
		return "Em cima (ou colado) de uma parede."
	for i in _devices.size():
		var min_distance := MIN_DEVICE_DISTANCE * device_scale
		if i != ignore_index and pos_of(_devices[i]).distance_to(pos) < min_distance:
			return "Muito perto de %s: deixe pelo menos %s células entre os dispositivos." % [_devices[i].nome, snappedf(min_distance, 0.1)]
	return ""


## Volta ao zoom e posição iniciais (mapa inteiro centralizado).
func reset_view() -> void:
	_zoom = 1.0
	_pan = Vector2.ZERO
	_layout()


func get_zoom() -> float:
	return _zoom


## Aplica zoom mantendo fixo o ponto do mapa que está sob `anchor` (pixels do Control).
func zoom_at(anchor: Vector2, factor: float) -> void:
	var cell_under := _to_cell(anchor)
	_zoom = clampf(_zoom * factor, MIN_ZOOM, MAX_ZOOM / device_scale)
	_layout()
	_pan += anchor - _to_screen(cell_under)
	_layout()


func _layout() -> void:
	var board := MapGeometry.board_size(_map_size)
	var fit := clampf(minf(size.x / board.x, size.y / board.y), MIN_CELL_PX, MAX_CELL_PX)
	_cell = fit * _zoom
	_origin = ((size - board * _cell) / 2.0).floor() + _pan
	for i in _icons.size():
		_icons[i].position = _to_screen(pos_of(_devices[i]))
		_icons[i].scale = Vector2.ONE * _cell * ICON_RATIO * device_scale
	queue_redraw()


func _to_screen(cell: Vector2) -> Vector2:
	return _origin + cell * _cell


func _to_cell(point: Vector2) -> Vector2:
	return (point - _origin) / _cell


## Ponto do mapa sob o mouse, encaixado no grid ou em passos de 0,1.
func snap_point(screen_point: Vector2) -> Vector2:
	var p := _to_cell(screen_point)
	return p.round() if snap_enabled else p.snapped(Vector2(FREE_STEP, FREE_STEP))


func _device_at(point: Vector2) -> int:
	var half := Vector2(0.7, 0.6) * _cell
	for i in range(_devices.size() - 1, -1, -1):
		var center := _to_screen(pos_of(_devices[i]))
		if Rect2(center - half, half * 2).has_point(point):
			return i
	return -1


func _obstacle_at(point: Vector2) -> int:
	var cell := _to_cell(point)
	var tolerance := 6.0 / _cell
	var geom := geometry_obstacles(_obstacles)
	for i in range(geom.size() - 1, -1, -1):
		if not geom[i].is_empty() and MapGeometry.distance_to_obstacle(cell, geom[i]) <= tolerance:
			return i
	return -1


## Retângulo do bloco entre dois cantos (com tamanho mínimo de um passo).
func block_rect(a: Vector2, b: Vector2) -> Rect2:
	var step := 1.0 if snap_enabled else FREE_STEP
	var pos := Vector2(minf(a.x, b.x), minf(a.y, b.y))
	var dims := Vector2(maxf(absf(a.x - b.x), step), maxf(absf(a.y - b.y), step))
	return Rect2(pos, dims)


## Obstáculo (no formato do JSON) que está sendo desenhado agora.
func _shape_json() -> Dictionary:
	if place_type == WALL_TOOL:
		return { "tipo": "parede", "de": [json_number(_shape_start.x), json_number(_shape_start.y)],
			"ate": [json_number(_shape_end.x), json_number(_shape_end.y)], "espessura": wall_thickness_m }
	var r := block_rect(_shape_start, _shape_end)
	return { "tipo": "bloco", "posicao": [json_number(r.position.x), json_number(r.position.y)],
		"tamanho": [json_number(r.size.x), json_number(r.size.y)] }


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_at(event.position, ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP)
		accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_panning = event.pressed
		mouse_default_cursor_shape = Control.CURSOR_MOVE if _panning else Control.CURSOR_ARROW
		accept_event()
		return
	if event is InputEventMouseMotion and _panning:
		_pan += event.relative
		_layout()
		return
	if event is InputEventMouseMotion:
		_hover_point = _tool_point(event.position) if place_type != "" else null
		queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_on_left_press(event.position)
		else:
			_on_left_release()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var index := _device_at(event.position)
		if index >= 0:
			device_removed.emit(index)
			return
		var wall := _obstacle_at(event.position)
		if wall >= 0:
			obstacle_removed.emit(wall)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		if _shape_start != null:
			_shape_end = _tool_point(event.position)
			queue_redraw()
		elif _drag_index >= 0:
			var pos := snap_point(event.position)
			if pos != pos_of(_devices[_drag_index]) and cell_problem(pos, _drag_index) == "":
				_devices[_drag_index].posicao = [json_number(pos.x), json_number(pos.y)]
				_drag_moved = true
				_layout()


func _on_left_press(point: Vector2) -> void:
	if place_type == WALL_TOOL or place_type == BLOCK_TOOL:
		_shape_start = _tool_point(point)
		_shape_end = _shape_start
		queue_redraw()
		return
	var index := _device_at(point)
	if index >= 0:
		selected_obstacle = -1
		selected = index
		selection_changed.emit(index)
		_drag_index = index
		_drag_moved = false
		return
	if place_type != "":
		var pos := snap_point(point)
		var problem := cell_problem(pos, -1)
		if problem != "":
			message.emit(problem)
		else:
			device_added.emit(place_type, pos)
		return
	# Sem ferramenta: clicar seleciona uma parede/bloco (ou limpa a seleção).
	selected = -1
	selected_obstacle = _obstacle_at(point)
	if selected_obstacle >= 0:
		obstacle_selected.emit(selected_obstacle)
	else:
		selection_changed.emit(-1)


func _on_left_release() -> void:
	if _shape_start != null:
		var shape := _shape_json()
		var long_enough: bool = place_type == BLOCK_TOOL or (_shape_start as Vector2).distance_to(_shape_end) >= FREE_STEP
		_shape_start = null
		queue_redraw()
		if long_enough:
			obstacle_added.emit(shape)
	elif _drag_index >= 0 and _drag_moved:
		device_moved.emit(_drag_index, pos_of(_devices[_drag_index]))
	_drag_index = -1


## Ponto da ferramenta sob o mouse. Com a ferramenta Parede, a ponta gruda numa parede
## existente (na ponta dela, ou na linha para encontros em T), mesmo com o grid livre.
func _tool_point(screen_point: Vector2) -> Vector2:
	var p := _clamp_point(snap_point(screen_point))
	_hover_snapped = false
	if place_type == WALL_TOOL:
		var raw := _to_cell(screen_point)
		var snapped = MapGeometry.wall_snap_point(raw, geometry_obstacles(_obstacles), WALL_SNAP_RADIUS)
		if snapped != null:
			_hover_snapped = true
			return Vector2(json_number(snapped.x), json_number(snapped.y))
	return p


## Paredes e blocos vão até a borda real do tabuleiro (a mesma do jogo).
func _clamp_point(p: Vector2) -> Vector2:
	return p.clamp(Vector2.ZERO, MapGeometry.board_size(_map_size))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UIStyle.BG_DARK)
	var board := MapGeometry.board_size(_map_size)
	var grid_color := UIStyle.GRID_LINE if snap_enabled else Color(UIStyle.GRID_LINE, 0.5)
	for x in int(board.x) + 1:
		draw_line(_to_screen(Vector2(x, 0)), _to_screen(Vector2(x, board.y)), grid_color)
	for y in int(board.y) + 1:
		draw_line(_to_screen(Vector2(0, y)), _to_screen(Vector2(board.x, y)), grid_color)
	# Borda real do mapa: igual à borda do tabuleiro no jogo.
	draw_rect(Rect2(_to_screen(Vector2.ZERO), board * _cell), UIStyle.ACCENT, false, 2.0)

	var geom := geometry_obstacles(_obstacles)
	draw_set_transform(_origin)
	# Todas juntas, para as paredes que se encontram se fundirem (com a prévia também).
	var all := geom.duplicate()
	var preview := {}
	if _shape_start != null:
		preview = MapGeometry.from_json(_shape_json())
		all.append(preview)
	MapGeometry.draw_obstacles(self, all, _cell)
	if selected_obstacle >= 0 and selected_obstacle < geom.size() and not geom[selected_obstacle].is_empty():
		_draw_selection_outline(geom[selected_obstacle])
	if not preview.is_empty():
		_draw_selection_outline(preview, UIStyle.WARNING)
	draw_set_transform(Vector2.ZERO)
	if _hover_point != null:
		var hp := _to_screen(_hover_point)
		var color := UIStyle.SUCCESS if _hover_snapped else UIStyle.WARNING
		draw_line(hp - Vector2(6, 0), hp + Vector2(6, 0), color, 1.5)
		draw_line(hp - Vector2(0, 6), hp + Vector2(0, 6), color, 1.5)
		if _hover_snapped:
			draw_arc(hp, 7.0, 0, TAU, 16, color, 1.5)

	var font := ThemeDB.fallback_font
	for i in _devices.size():
		var d: Dictionary = _devices[i]
		var center := _to_screen(pos_of(d))
		var box := Rect2(center - Vector2(0.75, 0.65) * _cell, Vector2(1.5, 1.4) * _cell)
		if d.tipo == "roteador" and float(d.get("alcance", 0)) > 0:
			var radius := float(d.alcance) / meters_per_cell * _cell
			draw_arc(center, radius, 0, TAU, 48, Color(UIStyle.SUCCESS, 0.5), 1.0, true)
		if i == selected:
			draw_rect(box, UIStyle.ACCENT, false, 2.0)
		var label := "%s" % d.get("nome", d.id)
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var label_pos := center + Vector2(-text_size.x / 2.0, 0.5 * _cell)
		draw_rect(Rect2(label_pos - Vector2(2, 0), text_size + Vector2(4, 2)), Color(UIStyle.BG_DARK, 0.85))
		draw_string(font, label_pos + Vector2(0, text_size.y - 2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UIStyle.TEXT)
		if not MapGeometry.in_bounds(pos_of(d), _map_size) or MapGeometry.obstacle_at(pos_of(d), geom) != null:
			draw_rect(box, UIStyle.DANGER, false, 2.0)


## Contorno de destaque de um obstáculo (com a transformação já em _origin).
func _draw_selection_outline(o: Dictionary, color := UIStyle.ACCENT) -> void:
	if o.type == "bloco":
		var r: Rect2 = o.rect
		draw_rect(Rect2(r.position * _cell, r.size * _cell).grow(2), color, false, 2.0)
		return
	var a: Vector2 = o.a * _cell
	var b: Vector2 = o.b * _cell
	var half: float = maxf(o.half * _cell, 1.0) + 3.0
	if a.distance_to(b) < 0.5:
		draw_arc(a, half, 0, TAU, 16, color, 2.0)
		return
	var n := (b - a).normalized().orthogonal() * half
	draw_polyline(PackedVector2Array([a + n, b + n, b - n, a - n, a + n]), color, 2.0)
