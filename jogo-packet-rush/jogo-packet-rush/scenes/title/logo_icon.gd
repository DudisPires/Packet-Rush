@tool
class_name LogoIcon
extends Control
## Logo do Packet Rush: um switch no centro ligado a quatro quadradinhos.
## Animado, um pacote sai do centro rumo a um canto sorteado, entra no quadradinho e
## some; depois de uma pausa sai de novo do centro rumo a outro canto.

@export var color := UIStyle.ACCENT
@export var animated := true

## Duração (s) de cada etapa: ir até o canto, sumir dentro do quadrado e esperar.
const TRAVEL_SECONDS := 0.9
const VANISH_SECONDS := 0.35
const PAUSE_SECONDS := 0.45

var _rng := RandomNumberGenerator.new()
var _target := 0
var _stage := 0
var _stage_time := 0.0


func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(72, 72)
	_rng.randomize()
	_target = _rng.randi_range(0, 3)


func _process(delta: float) -> void:
	if not animated:
		return
	_stage_time += delta
	var durations := [TRAVEL_SECONDS, VANISH_SECONDS, PAUSE_SECONDS]
	if _stage_time >= durations[_stage]:
		_stage_time = 0.0
		_stage = (_stage + 1) % 3
		if _stage == 0:
			# Próximo canto sorteado, nunca o mesmo duas vezes seguidas.
			_target = (_target + _rng.randi_range(1, 3)) % 4
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.36
	var node := r * 0.38
	var corners := [c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r), c + Vector2(-r, r)]
	for p in corners:
		draw_line(c, p, Color(color, 0.7), 3.0, true)
	for p in corners:
		draw_rect(Rect2(p - Vector2(node, node) / 2.0, Vector2(node, node)), color)
	draw_rect(Rect2(c - Vector2(node, node) * 0.65, Vector2(node, node) * 1.3), Color.WHITE)
	draw_rect(Rect2(c - Vector2(node, node) * 0.65, Vector2(node, node) * 1.3), color, false, 2.0)
	if not animated:
		return
	var target: Vector2 = corners[_target]
	var radius := node * 0.35
	match _stage:
		0:
			# Viajando pelo fio, com aceleração suave.
			var t := ease(_stage_time / TRAVEL_SECONDS, -1.8)
			draw_circle(c.lerp(target, t), radius, UIStyle.PACKET)
		1:
			# Entrando no quadradinho: encolhe até sumir e o quadrado acende.
			var t := _stage_time / VANISH_SECONDS
			draw_rect(Rect2(target - Vector2(node, node) / 2.0, Vector2(node, node)), Color(UIStyle.PACKET, 0.6 * (1.0 - t)))
			draw_circle(target, radius * (1.0 - t), UIStyle.PACKET)
