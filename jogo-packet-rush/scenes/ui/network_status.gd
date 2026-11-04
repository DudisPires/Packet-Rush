class_name NetworkStatus
extends Card

var _sent_value: Label
var _latency_value: Label
var _lost_value: Label
var _state_label: Label


func _ready() -> void:
	super._ready()
	_sent_value = add_row("Pacotes enviados", "0 / 0")
	_latency_value = add_row("Latência média", "-- ms")
	_lost_value = add_row("Pacotes perdidos", "--")
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	get_content().add_child(spacer)
	_state_label = add_line("", UIStyle.TEXT_DIM, 15)


func reset(total_packets: int) -> void:
	_sent_value.text = "0 / %d" % total_packets
	_latency_value.text = "-- ms"
	_lost_value.text = "--"
	_lost_value.add_theme_color_override("font_color", UIStyle.TEXT)
	set_state("Aguardando transmissão", UIStyle.TEXT_DIM)


func update_stats(sent: int, total: int, avg_latency: float, lost: int) -> void:
	_sent_value.text = "%d / %d" % [sent, total]
	_latency_value.text = "-- ms" if avg_latency < 0 else "%d ms" % roundi(avg_latency)
	_lost_value.text = str(lost)
	_lost_value.add_theme_color_override("font_color", UIStyle.DANGER if lost > 0 else UIStyle.TEXT)


func set_state(text: String, color: Color) -> void:
	_state_label.text = text
	_state_label.add_theme_color_override("font_color", color)
