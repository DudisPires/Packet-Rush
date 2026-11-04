class_name Cable
extends Line2D

const HIT_DISTANCE := 8.0
const NORMAL_WIDTH := 4.0
const HOVER_WIDTH := 7.0

var device_a: Device
var device_b: Device

var hovered := false:
	set(value):
		hovered = value
		width = HOVER_WIDTH if hovered else NORMAL_WIDTH
		default_color = UIStyle.DANGER if hovered else UIStyle.ACCENT


func _ready() -> void:
	width = NORMAL_WIDTH
	default_color = UIStyle.ACCENT
	begin_cap_mode = Line2D.LINE_CAP_ROUND
	end_cap_mode = Line2D.LINE_CAP_ROUND
	antialiased = true


func connect_devices(a: Device, b: Device) -> void:
	device_a = a
	device_b = b
	a.cables.append(self)
	b.cables.append(self)
	update_points()


func disconnect_devices() -> void:
	device_a.cables.erase(self)
	device_b.cables.erase(self)


func update_points() -> void:
	points = PackedVector2Array([device_a.position, device_b.position])


func other_end(device: Device) -> Device:
	return device_b if device == device_a else device_a


func connects(a: Device, b: Device) -> bool:
	return (device_a == a and device_b == b) or (device_a == b and device_b == a)


func is_near(point: Vector2) -> bool:
	var closest := Geometry2D.get_closest_point_to_segment(point, points[0], points[1])
	return closest.distance_to(point) <= HIT_DISTANCE
