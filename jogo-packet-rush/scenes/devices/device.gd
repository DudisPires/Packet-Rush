class_name Device
extends Node2D

enum Type { COMPUTER, SWITCH, ROUTER, SERVER }

const TYPE_NAMES := {
	Type.COMPUTER: "computador",
	Type.SWITCH: "switch",
	Type.ROUTER: "roteador",
	Type.SERVER: "servidor",
}

static func type_from_name(type_name: String) -> Type:
	return TYPE_NAMES.find_key(type_name)


const HIT_RECT := Rect2(-40, -32, 80, 84)

@export var device_type: Type = Type.COMPUTER
@export var max_ports := 1
@export var latency_ms := 0

var device_id := ""
var display_name := ""
var ip_address := ""
var fixed := false
var required := false
var cables: Array = []

var selected := false:
	set(value):
		selected = value
		queue_redraw()
var hovered := false:
	set(value):
		hovered = value
		queue_redraw()


func _ready() -> void:
	$Icon.shape = device_type
	%NameLabel.add_theme_color_override("font_color", UIStyle.TEXT)
	%NameLabel.add_theme_font_size_override("font_size", 14)
	%IpLabel.add_theme_color_override("font_color", UIStyle.TEXT_DIM)
	%IpLabel.add_theme_font_size_override("font_size", 12)
	_update_labels()


func setup(data: Dictionary) -> void:
	device_id = data.id
	display_name = data.name
	ip_address = data.ip
	fixed = data.get("fixed", false)
	required = data.get("required", false)
	if data.get("ports", -1) > 0:
		max_ports = data.ports
	if is_node_ready():
		_update_labels()


func _update_labels() -> void:
	%NameLabel.text = display_name
	%IpLabel.text = ip_address
	queue_redraw()


func get_cell(grid_size: int) -> Vector2i:
	return Vector2i((position / grid_size).round())


func get_type_name() -> String:
	return TYPE_NAMES[device_type]


func is_forwarder() -> bool:
	return device_type == Type.SWITCH or device_type == Type.ROUTER


func used_ports() -> int:
	return cables.size()


func has_free_port() -> bool:
	return cables.size() < max_ports


func get_anchor_point() -> Vector2:
	return global_position


func contains_global_point(point: Vector2) -> bool:
	return HIT_RECT.has_point(to_local(point))


func _draw() -> void:
	var text_width: float = max(%NameLabel.get_minimum_size().x, %IpLabel.get_minimum_size().x) + 8
	draw_rect(Rect2(-text_width / 2.0, 29, text_width, 31), Color(UIStyle.BG_DARK, 0.9))
	if selected:
		draw_rect(HIT_RECT.grow(2), Color(UIStyle.ACCENT, 0.18))
		draw_rect(HIT_RECT.grow(2), UIStyle.ACCENT, false, 2.0)
	elif hovered:
		draw_rect(HIT_RECT, Color(UIStyle.ACCENT, 0.08))
