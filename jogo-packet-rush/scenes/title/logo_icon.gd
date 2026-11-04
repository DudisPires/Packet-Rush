@tool
class_name LogoIcon
extends Control
## (Ainda não usado: reservado para a capa da versão de lançamento.)
## Logo do Packet Rush: quatro "nós" de rede ligados ao centro, com um pacote
## girando entre eles. Desenhado em código; para usar uma imagem, troque este
## nó por um TextureRect.

@export var color := UIStyle.ACCENT
@export var animated := true

var _time := 0.0


func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(72, 72)


func _process(delta: float) -> void:
	if animated:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.36
	var node := r * 0.38
	var corners := [c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r), c + Vector2(-r, r)]
	# Ligações até o centro.
	for p in corners:
		draw_line(c, p, Color(color, 0.7), 3.0, true)
	# Nós dos cantos e o do centro.
	for p in corners:
		draw_rect(Rect2(p - Vector2(node, node) / 2.0, Vector2(node, node)), color)
	draw_rect(Rect2(c - Vector2(node, node) * 0.65, Vector2(node, node) * 1.3), Color.WHITE)
	draw_rect(Rect2(c - Vector2(node, node) * 0.65, Vector2(node, node) * 1.3), color, false, 2.0)
	# Pacote indo do centro a cada canto, um de cada vez.
	if animated:
		var step := fmod(_time * 1.2, 4.0)
		var target: Vector2 = corners[int(step)]
		var t := step - floorf(step)
		draw_circle(c.lerp(target, t), node * 0.35, UIStyle.PACKET)
