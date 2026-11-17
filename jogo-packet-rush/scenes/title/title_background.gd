class_name TitleBackground
extends Control

const CELL_SIZE := 170.0
const MENU_AREA := Vector2(560, 470)
const FOOTER_AREA := Vector2(640, 90)
const PACKET_COUNT := 16
const GRID_SIZE := 40
const RNG_SEED := 2026

var _rng := RandomNumberGenerator.new()
var _free_areas: Array[Rect2] = []
var _time := 0.0
var _nodes: Array[Dictionary] = []
var _edges: Array = []
var _node_edges := {}
var _packets: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_build)
	_build()


func _build() -> void:
	for n in _nodes:
		n.icon.queue_free()
	_nodes.clear()
	_edges.clear()
	_node_edges.clear()
	_packets.clear()
	if size.x < 10 or size.y < 10:
		return
	_rng.seed = RNG_SEED

	var cols := int(size.x / CELL_SIZE) + 1
	var rows := int(size.y / CELL_SIZE) + 1
	_free_areas = [
		Rect2(size / 2.0 - MENU_AREA / 2.0, MENU_AREA).grow(30),
		Rect2(Vector2(size.x / 2.0 - FOOTER_AREA.x / 2.0, size.y - FOOTER_AREA.y), FOOTER_AREA),
	]
	for cy in rows:
		for cx in cols:
			var pos := Vector2(cx + 0.5, cy + 0.5) * CELL_SIZE
			pos += Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3)) * CELL_SIZE
			if _in_free_area(pos):
				continue
			_add_node(pos, _random_type())

	for i in _nodes.size():
		var by_distance := range(_nodes.size())
		by_distance.erase(i)
		by_distance.sort_custom(func(a, b):
			return _nodes[i].base.distance_to(_nodes[a].base) < _nodes[i].base.distance_to(_nodes[b].base))
		for j in by_distance.slice(0, 2):
			_add_edge(i, j)

	if not _edges.is_empty():
		for k in PACKET_COUNT:
			var edge := _rng.randi() % _edges.size()
			_packets.append({
				"edge": edge,
				"from": _edges[edge][_rng.randi() % 2],
				"t": _rng.randf(),
				"speed": _rng.randf_range(0.25, 0.5),
			})


func _random_type() -> Device.Type:
	var roll := _rng.randf()
	if roll < 0.45:
		return Device.Type.COMPUTER
	if roll < 0.68:
		return Device.Type.SWITCH
	if roll < 0.88:
		return Device.Type.SERVER
	return Device.Type.ROUTER


func _add_node(pos: Vector2, type: Device.Type) -> void:
	var icon := DeviceIcon.new()
	icon.shape = type
	icon.scale = Vector2.ONE * _rng.randf_range(0.7, 1.0)
	add_child(icon)
	_nodes.append({ "base": pos, "icon": icon, "phase": _rng.randf() * TAU, "flash": 0.0 })
	_node_edges[_nodes.size() - 1] = []


func _in_free_area(point: Vector2) -> bool:
	return _free_areas.any(func(r: Rect2): return r.has_point(point))


func _add_edge(a: int, b: int) -> void:
	for e in _edges:
		if (e[0] == a and e[1] == b) or (e[0] == b and e[1] == a):
			return
	for k in range(1, 10):
		if _in_free_area(_nodes[a].base.lerp(_nodes[b].base, k / 10.0)):
			return
	_edges.append([a, b])
	_node_edges[a].append(_edges.size() - 1)
	_node_edges[b].append(_edges.size() - 1)


func _node_pos(i: int) -> Vector2:
	var n: Dictionary = _nodes[i]
	return n.base + Vector2(0, sin(_time * 0.8 + n.phase) * 4.0)


func _process(delta: float) -> void:
	_time += delta

	for p in _packets:
		p.t += p.speed * delta
		if p.t < 1.0:
			continue
		var edge: Array = _edges[p.edge]
		var arrived: int = edge[1] if p.from == edge[0] else edge[0]
		_nodes[arrived].flash = 1.0
		var options: Array = _node_edges[arrived].duplicate()
		if options.size() > 1:
			options.erase(p.edge)
		p.edge = options[_rng.randi() % options.size()]
		p.from = arrived
		p.t = 0.0

	for i in _nodes.size():
		var n: Dictionary = _nodes[i]
		n.flash = maxf(0.0, n.flash - delta * 1.5)
		n.icon.position = _node_pos(i)
		n.icon.modulate = Color(1, 1, 1, 0.35 + 0.5 * n.flash)
	queue_redraw()


func _draw() -> void:
	var x := 0.0
	while x <= size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(UIStyle.GRID_LINE, 0.6))
		x += GRID_SIZE
	var y := 0.0
	while y <= size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(UIStyle.GRID_LINE, 0.6))
		y += GRID_SIZE

	for e in _edges:
		draw_line(_node_pos(e[0]), _node_pos(e[1]), Color(UIStyle.ACCENT, 0.18), 2.0, true)

	for i in _nodes.size():
		var flash: float = _nodes[i].flash
		if flash > 0.0:
			draw_arc(_node_pos(i), 30.0 + (1.0 - flash) * 40.0, 0, TAU, 32, Color(UIStyle.PACKET, flash * 0.4), 2.0, true)

	for p in _packets:
		var edge: Array = _edges[p.edge]
		var to: int = edge[1] if p.from == edge[0] else edge[0]
		var start := _node_pos(p.from)
		var end := _node_pos(to)
		for k in 6:
			var t: float = p.t - k * 0.025
			if t < 0.0:
				break
			var alpha := 1.0 - k / 6.0
			draw_circle(start.lerp(end, t), 4.0 - k * 0.5, Color(UIStyle.PACKET, alpha * 0.8))
		draw_circle(start.lerp(end, p.t), 9.0, Color(UIStyle.PACKET, 0.15))
