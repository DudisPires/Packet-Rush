class_name CoverArt
extends Control
## Arte do Packet Rush (a mesma da capa, docs/capa.png): título e uma rede com os
## ícones do jogo (carinha pixelada, cabos, Wi-Fi e pacotes). Usada na tela de título
## (animada, com os botões no lugar das etiquetas) e pela ferramenta tools/cover.
##
## A arte é desenhada em coordenadas 1280x720 (ART_SIZE) e escalada para caber no
## Control, centralizada; o fundo e o grid preenchem o resto da tela. Use to_screen()
## para posicionar algo por cima da arte (ex.: os botões do menu).

signal layout_changed

const ART_SIZE := Vector2(1280, 720)
const TITLE_FONTS := ["Segoe UI Black", "Arial Black", "Montserrat Black", "Segoe UI", "Arial"]
const TEXT_FONTS := ["Segoe UI Semibold", "Segoe UI", "Arial"]
## Onde ficam as etiquetas (ou os botões do menu), em coordenadas da arte.
const MENU_POSITION := Vector2(88, 510)

## Centro da rede (switch) e os dispositivos em volta: tipo, posição, escala, expressão e IP.
const HUB := Vector2(930, 372)
const DEVICES := [
	{ "type": Device.Type.SWITCH, "pos": Vector2(930, 372), "scale": 2.1, "face": "", "label": "" },
	{ "type": Device.Type.COMPUTER, "pos": Vector2(752, 176), "scale": 1.75, "face": "falando", "label": "192.168.1.10" },
	{ "type": Device.Type.COMPUTER, "pos": Vector2(1118, 168), "scale": 1.75, "face": "surpreso", "label": "192.168.1.20" },
	{ "type": Device.Type.SERVER, "pos": Vector2(730, 552), "scale": 1.9, "face": "", "label": "192.168.1.100" },
	{ "type": Device.Type.ROUTER, "pos": Vector2(1092, 560), "scale": 1.8, "face": "", "label": "" },
	{ "type": Device.Type.COMPUTER, "pos": Vector2(1205, 400), "scale": 1.45, "face": "feliz", "label": "" },
]
const TALKER := 1
const RECEIVER := 2
## Cabos (caminhos com curvas, como no jogo), todos chegando ao switch.
const CABLES := [
	[Vector2(752, 176), Vector2(752, 290), Vector2(930, 290), Vector2(930, 372)],
	[Vector2(930, 372), Vector2(1118, 372), Vector2(1118, 168)],
	[Vector2(730, 552), Vector2(730, 460), Vector2(930, 460), Vector2(930, 372)],
	[Vector2(930, 372), Vector2(1010, 372), Vector2(1010, 560), Vector2(1092, 560)],
]
## Pacotes: cabo, posição ao longo dele (0 a 1), se saem de um servidor (amarelos) e
## velocidade quando animado (fração do cabo por segundo).
const PACKETS := [
	{ "cable": 0, "t": 0.42, "server": false, "speed": 0.32 },
	{ "cable": 1, "t": 0.82, "server": false, "speed": 0.28 },
	{ "cable": 2, "t": 0.62, "server": true, "speed": 0.24 },
	{ "cable": 3, "t": 0.67, "server": false, "speed": 0.3 },
]
## Piscadas na tela de título: intervalo sorteado entre piscadas e quanto dura cada uma.
const BLINK_INTERVAL := Vector2(1.8, 5.0)
const BLINK_SECONDS := 0.14
## Easter egg: clicar num computador da tela de título deixa ele surpreso por um tempo.
const SURPRISE_SECONDS := 1.2
## Raio (em coordenadas da arte, por unidade de escala do ícone) para acertar o clique.
const CLICK_RADIUS := 36.0

## Mostra as etiquetas (Redes de computadores, Puzzle, Educativo). Na tela de título
## ficam escondidas, porque os botões ocupam esse lugar.
@export var show_tags := true:
	set(value):
		show_tags = value
		if _art:
			_art.queue_redraw()
## Tela de título: pacotes andando pelos cabos e os computadores piscando de vez em quando
## (ninguém fala). Desligado (capa estática), o PC da esquerda aparece falando.
@export var animated := false

var _art: Node2D
var _icons: Array[DeviceIcon] = []
var _packets: Array = []
var _title_font: SystemFont
var _text_font: SystemFont
## Por computador (índice em DEVICES): tempo até a próxima piscada e a expressão normal.
var _blink := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# Animada (tela de título), recebe cliques para o easter egg; os botões ficam por cima.
	mouse_filter = Control.MOUSE_FILTER_PASS if animated else Control.MOUSE_FILTER_IGNORE
	_title_font = SystemFont.new()
	_title_font.font_names = PackedStringArray(TITLE_FONTS)
	_title_font.font_weight = 900
	_text_font = SystemFont.new()
	_text_font.font_names = PackedStringArray(TEXT_FONTS)
	_text_font.font_weight = 600
	_packets = PACKETS.duplicate(true)

	_art = Node2D.new()
	_art.name = "Art"
	add_child(_art)
	_art.draw.connect(_draw_art)
	for d in DEVICES:
		var icon := DeviceIcon.new()
		icon.shape = d.type
		icon.position = d.pos
		icon.scale = Vector2.ONE * d.scale
		if d.face != "":
			icon.face = d.face
		_art.add_child(icon)
		_icons.append(icon)
	var logo := LogoIcon.new()
	logo.animated = animated
	logo.custom_minimum_size = Vector2(118, 118)
	logo.size = Vector2(118, 118)
	logo.position = Vector2(84, 92)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(logo)

	resized.connect(_layout)
	_layout()
	if animated:
		_icons[TALKER].face = "feliz"
		for i in DEVICES.size():
			if DEVICES[i].type == Device.Type.COMPUTER:
				_blink[i] = { "next": _rng.randf_range(0.4, BLINK_INTERVAL.y), "closed": 0.0, "surprised": 0.0, "face": _icons[i].face }
	set_process(animated)


func _gui_input(event: InputEvent) -> void:
	if not animated or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var point: Vector2 = (event.position - _art.position) / art_scale()
	for i in _blink:
		if point.distance_to(DEVICES[i].pos) <= CLICK_RADIUS * DEVICES[i].scale:
			surprise(i)
			accept_event()
			return


## Easter egg: o computador `index` (em DEVICES) fica surpreso por um tempo.
func surprise(index: int) -> void:
	if not _blink.has(index):
		return
	_blink[index].surprised = SURPRISE_SECONDS
	_blink[index].closed = 0.0
	_icons[index].face = "surpreso"


## Escala da arte (1 = 1280x720 em pixels da tela).
func art_scale() -> float:
	return _art.scale.x if _art else 1.0


## Ponto da arte (coordenadas 1280x720) na tela.
func to_screen(art_point: Vector2) -> Vector2:
	return _art.position + art_point * art_scale()


func _layout() -> void:
	if _art == null or size.x <= 0 or size.y <= 0:
		return
	var s := minf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	_art.scale = Vector2(s, s)
	_art.position = ((size - ART_SIZE * s) / 2.0).floor()
	queue_redraw()
	_art.queue_redraw()
	layout_changed.emit()


func _process(delta: float) -> void:
	for p in _packets:
		p.t = fmod(p.t + p.speed * delta, 1.0)
	# Piscadas: cada computador fecha os olhos por um instante, em momentos sorteados.
	for i in _blink:
		var b: Dictionary = _blink[i]
		if b.surprised > 0.0:
			b.surprised -= delta
			if b.surprised <= 0.0:
				_icons[i].face = b.face
			continue
		if b.closed > 0.0:
			b.closed -= delta
			if b.closed <= 0.0:
				_icons[i].face = b.face
				b.next = _rng.randf_range(BLINK_INTERVAL.x, BLINK_INTERVAL.y)
		else:
			b.next -= delta
			if b.next <= 0.0:
				_icons[i].face = "piscando"
				b.closed = BLINK_SECONDS
	_art.queue_redraw()


# ---------------------------------------------------------------- fundo (tela inteira)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UIStyle.BG_DARK)
	# Grid do tabuleiro, alinhado com a arte e mais forte perto da rede.
	var step := 40.0 * art_scale()
	var hub := to_screen(HUB)
	var x := fmod(_art.position.x, step) if _art else 0.0
	while x <= size.x:
		var alpha := 0.25 + 0.45 * clampf(1.0 - absf(x - hub.x) / (700.0 * art_scale()), 0.0, 1.0)
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(UIStyle.GRID_LINE, alpha), 1.0)
		x += step
	var y := fmod(_art.position.y, step) if _art else 0.0
	while y <= size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(UIStyle.GRID_LINE, 0.55), 1.0)
		y += step


# ---------------------------------------------------------------- arte (1280x720)

func _draw_art() -> void:
	# Brilho atrás da rede (muitas camadas fracas, para não aparecerem anéis).
	for i in 60:
		_art.draw_circle(HUB, 480.0 - i * 7.5, Color(UIStyle.ACCENT_SOFT, 0.006))
	_draw_network()
	_draw_title()


func _draw_network() -> void:
	# Wi-Fi do roteador até o PC da direita.
	var router: Vector2 = DEVICES[4].pos
	for i in 20:
		_art.draw_circle(router, 170.0 - i * 7.0, Color(UIStyle.SUCCESS, 0.004))
	for k in 3:
		_art.draw_arc(router + Vector2(0, -24), 34.0 + k * 22.0, -PI * 0.85, -PI * 0.15, 24, Color(UIStyle.SUCCESS, 0.55 - k * 0.15), 3.0, true)
	_art.draw_dashed_line(router, DEVICES[5].pos, Color(UIStyle.SUCCESS, 0.85), 3.0, 10.0)

	# Cabos: um "brilho" largo embaixo e o cabo por cima, com as curvas arredondadas.
	for cable in CABLES:
		var line := PackedVector2Array(cable)
		_art.draw_polyline(line, Color(UIStyle.ACCENT, 0.12), 16.0, true)
		_art.draw_polyline(line, UIStyle.ACCENT, 5.0, true)
		for i in range(1, line.size() - 1):
			_art.draw_circle(line[i], 4.5, UIStyle.ACCENT)

	# Pacotes com rastro.
	for p in _packets:
		var color := UIStyle.WARNING if p.server else UIStyle.PACKET
		var cable: Array = CABLES[p.cable]
		for k in 7:
			var t: float = p.t - k * 0.035
			if t < 0.0:
				break
			_art.draw_circle(_point_on(cable, t), 9.0 - k, Color(color, 0.75 - k * 0.1))
		var head := _point_on(cable, p.t)
		_art.draw_circle(head, 22.0, Color(color, 0.18))
		_art.draw_circle(head, 10.0, color)

	# Etiquetas de IP embaixo dos dispositivos.
	for d in DEVICES:
		if d.label == "":
			continue
		var text: String = d.label
		var text_size := _text_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		var pos: Vector2 = d.pos + Vector2(-text_size.x / 2.0, 34.0 * d.scale)
		_art.draw_rect(Rect2(pos - Vector2(8, 4), text_size + Vector2(16, 8)), Color(UIStyle.BG_DARK, 0.9))
		_art.draw_string(_text_font, pos + Vector2(0, text_size.y - 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIStyle.TEXT_DIM)

	# Quem está surpreso ganha risquinhos de "susto" no canto do monitor.
	for i in _icons.size():
		if _icons[i].face != "surpreso":
			continue
		var corner: Vector2 = DEVICES[i].pos + Vector2(32, -29) * DEVICES[i].scale
		for angle in [-0.9, -0.35, 0.2]:
			var dir := Vector2.RIGHT.rotated(angle)
			_art.draw_line(corner + dir * 10.0, corner + dir * 26.0, UIStyle.WARNING, 4.0, true)
	# Na capa estática, quem envia "fala": ondinhas saindo da boca do PC da esquerda.
	if not animated:
		var mouth: Vector2 = DEVICES[TALKER].pos + Vector2(62, -14)
		for k in 2:
			_art.draw_arc(mouth, 10.0 + k * 9.0, -0.6, 0.6, 12, Color(UIStyle.TEXT, 0.7 - k * 0.25), 3.0, true)


## Ponto a uma fração `t` do comprimento de um caminho.
func _point_on(path: Array, t: float) -> Vector2:
	t = clampf(t, 0.0, 1.0)
	var total := 0.0
	for i in range(1, path.size()):
		total += (path[i - 1] as Vector2).distance_to(path[i])
	var target := total * t
	for i in range(1, path.size()):
		var seg := (path[i - 1] as Vector2).distance_to(path[i])
		if target <= seg:
			return (path[i - 1] as Vector2).lerp(path[i], target / maxf(seg, 0.001))
		target -= seg
	return path.back()


func _draw_title() -> void:
	# Rastros de velocidade ("rush") saindo da esquerda.
	var streaks := [[248, 300, 0.55], [292, 420, 0.4], [356, 240, 0.35], [404, 380, 0.5], [452, 200, 0.3]]
	for s in streaks:
		var y: float = s[0]
		var length: float = s[1]
		for k in 12:
			var x0 := 40.0 + k * length / 12.0
			_art.draw_line(Vector2(x0, y), Vector2(x0 + length / 12.0, y), Color(UIStyle.PACKET, s[2] * (1.0 - k / 12.0) * 0.5), 3.0)

	_glow_text("PACKET", Vector2(80, 340), 118, UIStyle.TEXT, UIStyle.ACCENT)
	_glow_text("RUSH", Vector2(80, 462), 150, UIStyle.ACCENT, UIStyle.PACKET)

	if not show_tags:
		return
	# Etiquetas no estilo dos botões do jogo.
	var x := MENU_POSITION.x
	for tag in ["Redes de computadores", "Puzzle", "Educativo"]:
		var text_size := _text_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		var box := Rect2(Vector2(x, MENU_POSITION.y), text_size + Vector2(24, 14))
		_art.draw_rect(box, Color(UIStyle.ACCENT_SOFT, 0.35))
		_art.draw_rect(box, UIStyle.ACCENT_SOFT, false, 1.5)
		_art.draw_string(_text_font, Vector2(x + 12, MENU_POSITION.y + text_size.y + 1), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UIStyle.TEXT)
		x += box.size.x + 12.0


## Texto grande com brilho (camadas de contorno translúcidas).
func _glow_text(text: String, pos: Vector2, font_size: int, color: Color, glow: Color) -> void:
	for layer in [[26, 0.06], [16, 0.1], [8, 0.18]]:
		_art.draw_string_outline(_title_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, layer[0], Color(glow, layer[1]))
	_art.draw_string(_title_font, pos + Vector2(4, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.45))
	_art.draw_string(_title_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
