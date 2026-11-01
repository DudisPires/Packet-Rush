class_name Cable
extends Line2D
## Cabo de rede ligando dois dispositivos. É só um Line2D com duas pontas;
## a NetworkArea cria/remove os cabos e cuida dos cliques.

## Distância máxima (px) do mouse até a linha para considerar "em cima do cabo".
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


## Liga o cabo aos dois dispositivos e posiciona as pontas.
func connect_devices(a: Device, b: Device) -> void:
	device_a = a
	device_b = b
	a.cables.append(self)
	b.cables.append(self)
	update_points()


## Desliga o cabo dos dispositivos (antes de ser removido).
func disconnect_devices() -> void:
	device_a.cables.erase(self)
	device_b.cables.erase(self)


## Recalcula as pontas (útil se os dispositivos forem movidos no futuro).
func update_points() -> void:
	points = PackedVector2Array([device_a.position, device_b.position])


## Dado um dispositivo do cabo, devolve o da outra ponta.
func other_end(device: Device) -> Device:
	return device_b if device == device_a else device_a


func connects(a: Device, b: Device) -> bool:
	return (device_a == a and device_b == b) or (device_a == b and device_b == a)


## Diz se um ponto (coordenadas locais do Board) está perto da linha do cabo.
func is_near(point: Vector2) -> bool:
	var closest := Geometry2D.get_closest_point_to_segment(point, points[0], points[1])
	return closest.distance_to(point) <= HIT_DISTANCE
