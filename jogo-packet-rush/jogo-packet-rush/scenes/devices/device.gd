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
## Posição (y) do selo "FIXO", acima do ícone.
const FIXED_BADGE_Y := -40.0
const FIXED_BADGE_FONT := 10
## Animação da carinha: quanto dura falar (ao enviar) e a cada quanto a boca abre/fecha.
const TALK_SECONDS := 0.9
const MOUTH_TOGGLE_SECONDS := 0.12

@export var device_type: Type = Type.COMPUTER
@export var max_ports := 1
@export var latency_ms := 0

var device_id := ""
var display_name := ""
var ip_address := ""
## Texto da segunda linha quando o dispositivo não tem IP (ex.: "4 portas").
var subtitle := ""
## Dispositivo do cenário da fase: não pode ser movido nem vendido.
var fixed := false
## Id do item do catálogo, para equipamentos comprados pelo jogador.
var model_id := ""
var price := 0
## Alcance do Wi-Fi em metros (0 = sem Wi-Fi).
var wifi_range_m := 0.0
var cables: Array = []
## Motivo de estar fora do ar (ex.: "ataque DDoS"); "" = funcionando.
var down_reason := "":
	set(value):
		down_reason = value
		if is_node_ready():
			$Icon.modulate = Color(1, 0.45, 0.45, 0.6) if value != "" else Color.WHITE
		queue_redraw()

## Carinha: falando (boca mexendo) ou uma expressão por um tempo; depois volta a "feliz".
var _talking := false
var _face_left := 0.0
var _mouth_timer := 0.0

var selected := false:
	set(value):
		selected = value
		queue_redraw()
var hovered := false:
	set(value):
		hovered = value
		queue_redraw()


func _ready() -> void:
	set_process(false)
	$Icon.shape = device_type
	%NameLabel.add_theme_color_override("font_color", UIStyle.TEXT)
	%NameLabel.add_theme_font_size_override("font_size", 14)
	%IpLabel.add_theme_color_override("font_color", UIStyle.TEXT_DIM)
	%IpLabel.add_theme_font_size_override("font_size", 12)
	_update_labels()


func setup(data: Dictionary) -> void:
	device_id = data.id
	display_name = data.name
	ip_address = data.get("ip", "")
	subtitle = data.get("subtitle", "")
	fixed = data.get("fixed", false)
	model_id = data.get("model_id", "")
	price = data.get("price", 0)
	wifi_range_m = data.get("wifi_range_m", 0.0)
	if data.get("ports", -1) > 0:
		max_ports = data.ports
	if is_node_ready():
		_update_labels()


func _update_labels() -> void:
	%NameLabel.text = display_name
	%IpLabel.text = ip_address if ip_address != "" else subtitle
	queue_redraw()


func get_cell(grid_size: int) -> Vector2i:
	return Vector2i((position / grid_size).round())


func get_type_name() -> String:
	return TYPE_NAMES[device_type]


func is_forwarder() -> bool:
	return device_type == Type.SWITCH or device_type == Type.ROUTER


## Animação de falar (boca abrindo e fechando), usada ao enviar um pacote.
func talk() -> void:
	_talking = true
	_face_left = TALK_SECONDS
	_mouth_timer = 0.0
	$Icon.face = "falando"
	set_process(true)


## Mostra uma expressão por alguns segundos (ex.: "surpreso" ao receber, "triste").
func react(face: String, seconds := 0.8) -> void:
	_talking = false
	_face_left = seconds
	$Icon.face = face
	set_process(true)


func is_talking() -> bool:
	return _talking


func get_face() -> String:
	return $Icon.face


func _process(delta: float) -> void:
	_face_left -= delta
	if _talking:
		_mouth_timer += delta
		if _mouth_timer >= MOUTH_TOGGLE_SECONDS:
			_mouth_timer = 0.0
			$Icon.face = "feliz" if $Icon.face == "falando" else "falando"
	if _face_left <= 0.0:
		_talking = false
		$Icon.face = "feliz"
		set_process(false)


func is_down() -> bool:
	return down_reason != ""


func has_wifi() -> bool:
	return wifi_range_m > 0.0


## Só computadores se conectam por Wi-Fi (servidores e switches usam cabo).
func accepts_wifi() -> bool:
	return device_type == Type.COMPUTER


func used_ports() -> int:
	return cables.size()


func has_free_port() -> bool:
	return cables.size() < max_ports


func get_anchor_point() -> Vector2:
	return global_position


func contains_global_point(point: Vector2) -> bool:
	return HIT_RECT.has_point(to_local(point))


## Selo "FIXO" com cadeado, centralizado em `center`. Marca o que foi colocado pelo
## criador da fase (não pode ser movido nem removido). Também usado nas paredes.
static func draw_fixed_badge(canvas: CanvasItem, center: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var text := "FIXO"
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FIXED_BADGE_FONT)
	var lock_w := 8.0
	var box_size := Vector2(lock_w + 4 + text_size.x + 10, 15)
	var box := Rect2(center - box_size / 2.0, box_size)
	canvas.draw_rect(box, Color(UIStyle.BG_DARK, 0.92))
	canvas.draw_rect(box, UIStyle.WARNING, false, 1.0)
	# Cadeado: arco (alça) + corpo.
	var lock_pos := box.position + Vector2(5, 3)
	canvas.draw_arc(lock_pos + Vector2(lock_w / 2.0, 4), 2.6, PI, TAU, 8, UIStyle.WARNING, 1.4)
	canvas.draw_rect(Rect2(lock_pos + Vector2(0, 4), Vector2(lock_w, 6)), UIStyle.WARNING)
	canvas.draw_string(font, Vector2(lock_pos.x + lock_w + 4, box.position.y + 11.5), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, FIXED_BADGE_FONT, UIStyle.WARNING)


func _draw() -> void:
	var text_width: float = max(%NameLabel.get_minimum_size().x, %IpLabel.get_minimum_size().x) + 8
	draw_rect(Rect2(-text_width / 2.0, 29, text_width, 31), Color(UIStyle.BG_DARK, 0.9))
	if selected:
		draw_rect(HIT_RECT.grow(2), Color(UIStyle.ACCENT, 0.18))
		draw_rect(HIT_RECT.grow(2), UIStyle.ACCENT, false, 2.0)
	elif hovered:
		draw_rect(HIT_RECT, Color(UIStyle.ACCENT, 0.08))
	if fixed:
		Device.draw_fixed_badge(self, Vector2(0, FIXED_BADGE_Y))
	if is_down():
		draw_line(Vector2(-20, -22), Vector2(20, 18), UIStyle.DANGER, 4.0)
		draw_line(Vector2(20, -22), Vector2(-20, 18), UIStyle.DANGER, 4.0)
		var text := "FORA DO AR"
		var font := ThemeDB.fallback_font
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var box := Rect2(Vector2(-text_size.x / 2.0 - 4, -68 if fixed else -50), text_size + Vector2(8, 4))
		draw_rect(box, UIStyle.DANGER)
		draw_string(font, Vector2(box.position.x + 4, box.position.y + text_size.y - 1), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UIStyle.TEXT)
