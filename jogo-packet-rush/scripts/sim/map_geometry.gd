class_name MapGeometry
extends RefCounted
## Regras de espaço do mapa, em células do grid (1 célula = metros_por_celula metros):
## limites da fase e obstáculos. Usado pelo jogo, pelo carregador e pelo editor.
##
## Obstáculos (formato interno):
##   { "type": "parede", "a": Vector2, "b": Vector2, "half": float }  parede-linha de a até b,
##        com meia espessura `half` (em células). Pode ser fina, grossa, diagonal.
##   { "type": "bloco", "rect": Rect2 }  bloco retangular maciço.
## No JSON da fase:
##   { "tipo": "parede", "de": [x, y], "ate": [x, y], "espessura": metros }
##   { "tipo": "bloco", "posicao": [x, y], "tamanho": [largura, altura] }

## Tamanho padrão da área jogável (células onde dá para pôr dispositivos).
const DEFAULT_SIZE := Vector2i(17, 9)
const MIN_SIZE := Vector2i(6, 4)
const MAX_SIZE := Vector2i(40, 24)
## Folga ao redor de um obstáculo onde não se pode pôr um dispositivo (em células).
const DEVICE_CLEARANCE := 0.5
## Encolhe o obstáculo um pouco: cabo encostado na borda da parede é permitido.
const EDGE_TOLERANCE := 0.05
const DEFAULT_WALL_THICKNESS_M := 0.3
const MIN_WALL_THICKNESS_M := 0.1
const MAX_WALL_THICKNESS_M := 3.0
## Paredes a partir desta espessura barram o Wi-Fi; as mais finas deixam passar.
const WIFI_BLOCK_THICKNESS_M := 0.5


## Converte um obstáculo do JSON para o formato interno ({} se for inválido).
static func from_json(o: Dictionary) -> Dictionary:
	if o.has("de") and o.has("ate"):
		var thickness := float(o.get("espessura", DEFAULT_WALL_THICKNESS_M))
		return {
			"type": "parede",
			"a": Vector2(float(o.de[0]), float(o.de[1])),
			"b": Vector2(float(o.ate[0]), float(o.ate[1])),
			# A espessura é desenhada em quadrados (1 m = 1 quadrado na escala normal),
			# então a parede tem o mesmo tamanho na tela em qualquer escala.
			"half": thickness / 2.0,
			"thickness_m": thickness,
		}
	if o.has("posicao") and o.has("tamanho"):
		# Formato antigo ("parede" retangular) também vira bloco.
		return { "type": "bloco", "rect": Rect2(float(o.posicao[0]), float(o.posicao[1]), float(o.tamanho[0]), float(o.tamanho[1])) }
	return {}


## Tamanho do tabuleiro (a borda real do mapa no jogo), em células: 1 célula de folga
## nas laterais e em cima e 2 embaixo (espaço dos nomes dos equipamentos).
## Paredes e blocos podem ir até essa borda; dispositivos ficam de 1 até largura/altura.
static func board_size(map_size: Vector2i) -> Vector2:
	return Vector2(map_size.x + 1, map_size.y + 2)


## Ponto dentro da área jogável (de 1 até largura/altura)?
static func in_bounds(point: Vector2, map_size: Vector2i) -> bool:
	return point.x >= 1 and point.y >= 1 and point.x <= map_size.x and point.y <= map_size.y


## Obstáculo que impede um dispositivo neste ponto (ou null).
static func obstacle_at(point: Vector2, obstacles: Array) -> Variant:
	for o in obstacles:
		if o.type == "bloco":
			if (o.rect as Rect2).grow(DEVICE_CLEARANCE).has_point(point):
				return o
		elif _point_segment_distance(point, o.a, o.b) < o.half + DEVICE_CLEARANCE:
			return o
	return null


## O segmento a-b (em células) atravessa um bloco? Paredes não bloqueiam cabo: o cabo
## pode atravessar ou correr por dentro delas, pagando mais por metro (wall_meters).
static func segment_blocked(a: Vector2, b: Vector2, obstacles: Array) -> bool:
	for o in obstacles:
		if o.type == "bloco" and segment_hits_rect(a, b, (o.rect as Rect2).grow(-EDGE_TOLERANCE)):
			return true
	return false


## O sinal Wi-Fi entre a e b é barrado? Blocos e paredes grossas barram; finas não.
static func wifi_blocked(a: Vector2, b: Vector2, obstacles: Array) -> bool:
	for o in obstacles:
		if o.type == "bloco":
			if segment_hits_rect(a, b, (o.rect as Rect2).grow(-EDGE_TOLERANCE)):
				return true
		elif o.thickness_m >= WIFI_BLOCK_THICKNESS_M and segment_distance(a, b, o.a, o.b) < maxf(o.half - EDGE_TOLERANCE, 0.01):
			return true
	return false


## Metros de cabo dentro de paredes num caminho (pontos em células). Cada pedaço que
## passa por uma parede conta em metros inteiros, no mínimo 1 m por travessia.
static func wall_meters(points: Array, obstacles: Array, meters_per_cell := 1.0) -> int:
	var total := 0
	for o in obstacles:
		if o.type != "parede" or (o.a as Vector2).distance_to(o.b) < 0.001:
			continue
		var poly := wall_polygon(o)
		for i in range(1, points.size()):
			var segment := PackedVector2Array([points[i - 1], points[i]])
			for piece in Geometry2D.intersect_polyline_with_polygon(segment, poly):
				var length := 0.0
				for j in range(1, piece.size()):
					length += piece[j - 1].distance_to(piece[j])
				if length > 0.001:
					total += maxi(1, ceili(snappedf(length * meters_per_cell, 0.01)))
	return total


## Polígono de uma parede-linha, em células (com as pontas quadradas).
static func wall_polygon(o: Dictionary) -> PackedVector2Array:
	return obstacle_polygon(o)


## Algum trecho do caminho (lista de pontos em células) atravessa um obstáculo?
static func path_blocked(points: Array, obstacles: Array) -> bool:
	for i in range(1, points.size()):
		if segment_blocked(points[i - 1], points[i], obstacles):
			return true
	return false


static func segment_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	if rect.has_point(a) or rect.has_point(b):
		return true
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i + 1) % 4]) != null:
			return true
	return false


## Menor distância entre os segmentos p1-p2 e q1-q2 (0 se eles se cruzam).
static func segment_distance(p1: Vector2, p2: Vector2, q1: Vector2, q2: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(p1, p2, q1, q2) != null:
		return 0.0
	return minf(minf(_point_segment_distance(p1, q1, q2), _point_segment_distance(p2, q1, q2)),
		minf(_point_segment_distance(q1, p1, p2), _point_segment_distance(q2, p1, p2)))


static func _point_segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)


## Distância de um ponto até o obstáculo (para clicar nele no editor).
static func distance_to_obstacle(point: Vector2, o: Dictionary) -> float:
	if o.type == "bloco":
		return 0.0 if (o.rect as Rect2).has_point(point) else INF
	return maxf(_point_segment_distance(point, o.a, o.b) - o.half, 0.0)


## Centro do obstáculo (onde vai o selo "FIXO").
static func obstacle_center(o: Dictionary) -> Vector2:
	if o.type == "bloco":
		return (o.rect as Rect2).get_center()
	return (o.a + o.b) / 2.0


## Contorno (polígono) de um obstáculo, em células. Paredes têm pontas quadradas
## (estendidas meia espessura), para cantos em L fecharem sem dente.
static func obstacle_polygon(o: Dictionary) -> PackedVector2Array:
	if o.type == "bloco":
		var r: Rect2 = o.rect
		return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var a: Vector2 = o.a
	var b: Vector2 = o.b
	var half: float = o.half
	var dir := (b - a).normalized() if a.distance_to(b) > 0.0001 else Vector2.RIGHT
	var n := dir.orthogonal() * half
	var ext := dir * half
	return PackedVector2Array([a - ext + n, b + ext + n, b + ext - n, a - ext - n])


## Desenha todos os obstáculos. Onde paredes (ou blocos) se encontram, elas se fundem:
## o preenchimento é desenhado primeiro e o contorno de cada uma é recortado pelas
## outras, então não sobra linha atravessando o encaixe.
static func draw_obstacles(canvas: CanvasItem, obstacles: Array, cell_size: float) -> void:
	var polys: Array[PackedVector2Array] = []
	for o in obstacles:
		if o.is_empty():
			polys.append(PackedVector2Array())
			continue
		var poly := obstacle_polygon(o)
		var scaled := PackedVector2Array()
		for p in poly:
			scaled.append(p * cell_size)
		polys.append(scaled)
	for i in obstacles.size():
		if obstacles[i].is_empty():
			continue
		canvas.draw_colored_polygon(polys[i], UIStyle.OBSTACLE)
		if obstacles[i].type == "bloco":
			_draw_hatch(canvas, obstacles[i].rect, cell_size)
	for i in obstacles.size():
		if obstacles[i].is_empty():
			continue
		var width := 2.0 if obstacles[i].type == "bloco" or obstacles[i].half * cell_size > 3.0 else 1.0
		var outline := polys[i].duplicate()
		outline.append(polys[i][0])
		var pieces: Array = [outline]
		for j in obstacles.size():
			if j == i or polys[j].is_empty():
				continue
			var kept: Array = []
			for piece in pieces:
				kept.append_array(Geometry2D.clip_polyline_with_polygon(piece, polys[j]))
			pieces = kept
		for piece in pieces:
			if piece.size() >= 2:
				canvas.draw_polyline(piece, UIStyle.OBSTACLE_LINE, width)


## Desenha um obstáculo sozinho (prévia no editor).
static func draw_obstacle(canvas: CanvasItem, o: Dictionary, cell_size: float) -> void:
	draw_obstacles(canvas, [o], cell_size)


## Hachurado diagonal do bloco: linhas x + y = constante, recortadas ao retângulo.
static func _draw_hatch(canvas: CanvasItem, cell_rect: Rect2, cell_size: float) -> void:
	var rect := Rect2(cell_rect.position * cell_size, cell_rect.size * cell_size)
	var step := cell_size / 2.0
	var offset := step
	while offset < rect.size.x + rect.size.y:
		var t_min := maxf(0.0, offset - rect.size.x)
		var t_max := minf(offset, rect.size.y)
		if t_min < t_max:
			canvas.draw_line(rect.position + Vector2(offset - t_min, t_min), rect.position + Vector2(offset - t_max, t_max), UIStyle.OBSTACLE_LINE, 1.0)
		offset += step


## Ponto de encaixe de uma ponta de parede: a ponta de uma parede próxima, ou o ponto
## mais próximo na linha de uma parede (encontro em T). Devolve null se nada estiver
## a menos de `radius` células.
static func wall_snap_point(point: Vector2, obstacles: Array, radius: float) -> Variant:
	var best = null
	var best_dist := radius
	for o in obstacles:
		if o.is_empty() or o.type != "parede":
			continue
		for end in [o.a, o.b]:
			var d: float = point.distance_to(end)
			if d <= best_dist:
				best = end
				best_dist = d
	if best != null:
		return best
	for o in obstacles:
		if o.is_empty() or o.type != "parede":
			continue
		var p := Geometry2D.get_closest_point_to_segment(point, o.a, o.b)
		var d := point.distance_to(p)
		if d <= best_dist:
			best = p
			best_dist = d
	return best
