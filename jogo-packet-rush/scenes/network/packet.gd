class_name Packet
extends Node2D

const RADIUS := 6.0

var color := UIStyle.PACKET:
	set(value):
		color = value
		queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS + 3, Color(color, 0.25))
	draw_circle(Vector2.ZERO, RADIUS, color)


func travel(points: Array[Vector2], durations: Array[float]) -> void:
	position = points[0]
	if points.size() < 2:
		return
	var tween := create_tween()
	for i in range(1, points.size()):
		tween.tween_property(self, "position", points[i], durations[i - 1])
	await tween.finished


func arrive() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(0.2, 0.2), 0.2)
	await tween.finished
	queue_free()


func drop() -> void:
	color = UIStyle.DANGER
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "scale", Vector2(2.5, 2.5), 0.4)
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	await tween.finished
	queue_free()
