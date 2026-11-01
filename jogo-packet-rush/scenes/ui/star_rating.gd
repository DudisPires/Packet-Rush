class_name StarRating
extends Control
## Desenha de 0 a 3 estrelas (preenchidas ou vazias) usando polígonos.
## Para trocar por sprites no futuro, basta substituir o _draw() por TextureRects.

@export var max_stars := 3:
	set(value):
		max_stars = value
		_update_size()
@export var stars := 0:
	set(value):
		stars = clampi(value, 0, max_stars)
		queue_redraw()
@export var star_radius := 10.0:
	set(value):
		star_radius = value
		_update_size()
@export var spacing := 6.0


func _ready() -> void:
	_update_size()


func _update_size() -> void:
	custom_minimum_size = Vector2(max_stars * star_radius * 2 + (max_stars - 1) * spacing, star_radius * 2)
	queue_redraw()


func _draw() -> void:
	for i in max_stars:
		var center := Vector2(star_radius + i * (star_radius * 2 + spacing), size.y / 2.0)
		var points := _star_points(center, star_radius, star_radius * 0.45)
		if i < stars:
			draw_colored_polygon(points, UIStyle.WARNING)
		else:
			# Estrela vazia: só o contorno.
			var outline := points.duplicate()
			outline.append(points[0])
			draw_polyline(outline, UIStyle.TEXT_DIM, 1.5, true)


## Calcula os 10 vértices de uma estrela de 5 pontas.
func _star_points(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var radius := outer if i % 2 == 0 else inner
		var angle := -PI / 2.0 + i * PI / 5.0
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return pts
