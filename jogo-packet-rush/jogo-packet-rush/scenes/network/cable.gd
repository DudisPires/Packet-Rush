class_name Cable
extends Line2D
## Fio de rede: uma linha com trechos retos (pontos no grid) que pode ligar dois
## dispositivos. Cada trecho pode ser removido separadamente; aí o fio vira pedaços
## "incompletos" (com uma ou as duas pontas soltas), que continuam no mapa e custando,
## mas não levam pacotes até serem completados.

const HIT_DISTANCE := 8.0
const NORMAL_WIDTH := 4.0
const HOVER_WIDTH := 7.0
const LABEL_FONT_SIZE := 11
const BEND_RADIUS := 3.0
## Raio para clicar numa ponta solta (pixels do tabuleiro).
const END_HIT_RADIUS := 12.0

## Dispositivo no começo do fio (path[0]) e no fim (último ponto); null = ponta solta.
var device_a: Device
var device_b: Device
## Todos os pontos do fio, do começo ao fim (as pontas ligadas seguem o dispositivo).
var path: Array[Vector2] = []
## Comprimento em metros inteiros (o cabo é vendido por metro).
var length_m := 0
## Preço do metro nesta fase (pode ser diferente do catálogo).
var price_per_meter := 10
## Metros por quadrado da fase e tamanho dos traços (menores em "distâncias grandes").
var meters_per_cell := 1.0
var width_scale := 1.0:
	set(value):
		width_scale = value
		width = NORMAL_WIDTH * value
## Custo fixo deste cabo (a fibra tem custo inicial; ao dividir o cabo, fica num pedaço só).
var initial_cost := 0
## Tipo do cabo: Catalog.CABLE_ETHERNET ou Catalog.CABLE_FIBER (mais cara e mais rápida).
var cable_type := Catalog.CABLE_ETHERNET
## Fração do atraso de um cabo Ethernet que este cabo leva (fibra < 1 = mais rápida).
var latency_factor := 1.0
## Metros do fio que passam por dentro de paredes (pagam o adicional abaixo).
var wall_m := 0
var wall_price_per_meter := 15
## Obstáculos da fase (formato do MapGeometry), para medir os metros em paredes.
var obstacles: Array = []
## Motivo de estar rompido (efeito especial); "" = funcionando.
var cut_reason := "":
	set(value):
		cut_reason = value
		_refresh_color()

var hovered := false:
	set(value):
		hovered = value
		width = (HOVER_WIDTH if hovered and is_complete() and hovered_segment < 0 else NORMAL_WIDTH) * width_scale
		_refresh_color()
## Trecho sob o mouse (para mostrar qual será removido); -1 = nenhum.
var hovered_segment := -1:
	set(value):
		hovered_segment = value
		queue_redraw()


## Pontos de dobra (entre as pontas).
var waypoints: Array[Vector2]:
	get:
		var bends: Array[Vector2] = []
		if path.size() > 2:
			bends = path.slice(1, path.size() - 1)
		return bends


func _ready() -> void:
	width = NORMAL_WIDTH * width_scale
	begin_cap_mode = Line2D.LINE_CAP_ROUND
	end_cap_mode = Line2D.LINE_CAP_ROUND
	joint_mode = Line2D.LINE_JOINT_ROUND
	antialiased = true
	_refresh_color()


## Comprimento em metros de um caminho (pontos do tabuleiro), arredondado para cima.
static func meters_for_path(points_list: Array, grid_size: int, meters_per_cell := 1.0) -> int:
	var pixels := 0.0
	for i in range(1, points_list.size()):
		pixels += (points_list[i - 1] as Vector2).distance_to(points_list[i])
	var meters := pixels / grid_size * meters_per_cell
	return maxi(1, ceili(snappedf(meters, 0.01)))


func cost() -> int:
	return initial_cost + length_m * price_per_meter + wall_m * wall_price_per_meter


func is_cut() -> bool:
	return cut_reason != ""


## Liga dois dispositivos (só fios completos levam pacotes).
func is_complete() -> bool:
	return device_a != null and device_b != null


## Cor do cabo pelo tipo: azul (Ethernet) ou laranja (fibra óptica).
func base_color() -> Color:
	return UIStyle.FIBER if cable_type == Catalog.CABLE_FIBER else UIStyle.ACCENT


func _refresh_color() -> void:
	if is_cut():
		default_color = Color(UIStyle.DANGER, 0.35)
	elif not is_complete():
		default_color = Color(UIStyle.WARNING, 0.85)
	else:
		default_color = UIStyle.DANGER if hovered and hovered_segment < 0 else base_color()
	queue_redraw()


## Fio completo de a até b passando pelas dobras.
func connect_devices(a: Device, b: Device, bends: Array[Vector2] = []) -> void:
	var pts: Array[Vector2] = [a.position]
	pts.append_array(bends)
	pts.append(b.position)
	setup_path(pts, a, b)


## Define o fio pelo caminho e pelas pontas ligadas (qualquer uma pode ser null).
func setup_path(pts: Array[Vector2], a: Device, b: Device) -> void:
	if device_a and device_a != a:
		device_a.cables.erase(self)
	if device_b and device_b != b:
		device_b.cables.erase(self)
	path = pts.duplicate()
	device_a = a
	device_b = b
	for d in [a, b]:
		if d and self not in d.cables:
			d.cables.append(self)
	update_points()


func disconnect_devices() -> void:
	if device_a:
		device_a.cables.erase(self)
	if device_b:
		device_b.cables.erase(self)


## Caminho completo, com as pontas ligadas na posição atual dos dispositivos.
func full_path() -> Array[Vector2]:
	return path.duplicate()


## Caminho começando no dispositivo indicado (para animar o pacote no sentido certo).
func path_from(device: Device) -> Array[Vector2]:
	var p := full_path()
	if device == device_b:
		p.reverse()
	return p


## Inverte o sentido do fio (o começo vira o fim).
func reverse() -> void:
	var p := path.duplicate()
	p.reverse()
	var a := device_a
	path = p
	device_a = device_b
	device_b = a
	update_points()


func update_points() -> void:
	if device_a and not path.is_empty():
		path[0] = device_a.position
	if device_b and path.size() > 1:
		path[path.size() - 1] = device_b.position
	points = PackedVector2Array(path)
	length_m = Cable.meters_for_path(path, NetworkArea.GRID_SIZE, meters_per_cell)
	wall_m = MapGeometry.wall_meters(path.map(func(p): return NetworkArea.board_to_cell(p)), obstacles, meters_per_cell)
	_refresh_color()


func other_end(device: Device) -> Device:
	return device_b if device == device_a else device_a


func connects(a: Device, b: Device) -> bool:
	return is_complete() and ((device_a == a and device_b == b) or (device_a == b and device_b == a))


func is_near(point: Vector2) -> bool:
	return segment_at(point) >= 0


## Índice do trecho perto do ponto (trecho i vai de path[i] a path[i+1]); -1 = nenhum.
func segment_at(point: Vector2) -> int:
	for i in range(1, path.size()):
		var closest := Geometry2D.get_closest_point_to_segment(point, path[i - 1], path[i])
		if closest.distance_to(point) <= HIT_DISTANCE:
			return i - 1
	return -1


## Qual ponta solta está perto do ponto: 0 = começo, 1 = fim, -1 = nenhuma.
func free_end_at(point: Vector2) -> int:
	if device_b == null and path.back().distance_to(point) <= END_HIT_RADIUS:
		return 1
	if device_a == null and path.front().distance_to(point) <= END_HIT_RADIUS:
		return 0
	return -1


func _draw() -> void:
	if path.size() < 2:
		return
	for bend in waypoints:
		draw_circle(bend, BEND_RADIUS, default_color)
	if hovered and hovered_segment >= 0 and hovered_segment + 1 < path.size():
		draw_line(path[hovered_segment], path[hovered_segment + 1], UIStyle.DANGER, HOVER_WIDTH)
	# Pontas soltas: anel para mostrar onde continuar o fio.
	if device_a == null:
		draw_arc(path.front(), 6.0, 0, TAU, 16, UIStyle.WARNING, 2.0)
	if device_b == null:
		draw_arc(path.back(), 6.0, 0, TAU, 16, UIStyle.WARNING, 2.0)

	var text := "%d m" % length_m
	if cable_type == Catalog.CABLE_FIBER:
		text += " fibra"
	if wall_m > 0:
		text += " (%d m em parede)" % wall_m
	if is_cut():
		text = "ROMPIDO"
	elif hovered:
		text += " · " + Catalog.money(cost())
	if not is_complete() and not is_cut():
		text += " · solto"
	# O rótulo fica no meio do trecho mais longo.
	var longest := 1
	for i in range(1, path.size()):
		if path[i - 1].distance_to(path[i]) > path[longest - 1].distance_to(path[longest]):
			longest = i
	var font := ThemeDB.fallback_font
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE)
	var center := (path[longest - 1] + path[longest]) / 2.0
	var box := Rect2(center - text_size / 2.0 - Vector2(4, 1), text_size + Vector2(8, 2))
	draw_rect(box, Color(UIStyle.BG_DARK, 0.9))
	var color := UIStyle.TEXT_DIM
	if hovered or is_cut():
		color = UIStyle.DANGER
	elif not is_complete():
		color = UIStyle.WARNING
	draw_string(font, Vector2(box.position.x + 4, center.y + text_size.y / 2.0 - 3), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, color)
