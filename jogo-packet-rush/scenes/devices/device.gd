class_name Device
extends Node2D
## Cena base de todos os dispositivos de rede (Computador, Switch, Roteador,
## Servidor). Cada tipo é uma cena herdada de device.tscn que só muda as
## propriedades exportadas abaixo (tipo, portas, latência).

enum Type { COMPUTER, SWITCH, ROUTER, SERVER }

## Nome do tipo como aparece no JSON das fases.
const TYPE_NAMES := {
	Type.COMPUTER: "computador",
	Type.SWITCH: "switch",
	Type.ROUTER: "roteador",
	Type.SERVER: "servidor",
}

## Converte o nome do JSON ("switch") para o enum (Type.SWITCH).
static func type_from_name(type_name: String) -> Type:
	return TYPE_NAMES.find_key(type_name)


## Área clicável (em coordenadas locais): ícone + textos.
const HIT_RECT := Rect2(-40, -32, 80, 84)

@export var device_type: Type = Type.COMPUTER
## Quantos cabos podem ser ligados ao dispositivo.
@export var max_ports := 1
## Atraso (ms) que o dispositivo adiciona ao encaminhar um pacote.
@export var latency_ms := 0

var device_id := ""
var display_name := ""
var ip_address := ""
## Já vem posicionado pela fase: o jogador não pode mover nem remover.
var fixed := false
## Precisa estar na rede para a transmissão poder começar.
var required := false
## Cabos ligados a este dispositivo (preenchido pela NetworkArea).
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


## Configura o dispositivo com os dados vindos do JSON da fase.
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


## Cell do grid em que o dispositivo está.
func get_cell(grid_size: int) -> Vector2i:
	return Vector2i((position / grid_size).round())


func get_type_name() -> String:
	return TYPE_NAMES[device_type]


## Switches e roteadores repassam pacotes; computadores e servidores só
## enviam/recebem (são as "pontas" da comunicação).
func is_forwarder() -> bool:
	return device_type == Type.SWITCH or device_type == Type.ROUTER


func used_ports() -> int:
	return cables.size()


func has_free_port() -> bool:
	return cables.size() < max_ports


## Ponto (em coordenadas globais) onde os cabos se prendem: centro do ícone.
func get_anchor_point() -> Vector2:
	return global_position


## Diz se um ponto (em coordenadas globais) está sobre o dispositivo.
func contains_global_point(point: Vector2) -> bool:
	return HIT_RECT.has_point(to_local(point))


func _draw() -> void:
	# Fundo escuro atrás do nome/IP, para os cabos não passarem por cima do texto.
	var text_width: float = max(%NameLabel.get_minimum_size().x, %IpLabel.get_minimum_size().x) + 8
	draw_rect(Rect2(-text_width / 2.0, 29, text_width, 31), Color(UIStyle.BG_DARK, 0.9))
	# Destaque desenhado atrás do ícone (o _draw do pai vem antes dos filhos).
	if selected:
		draw_rect(HIT_RECT.grow(2), Color(UIStyle.ACCENT, 0.18))
		draw_rect(HIT_RECT.grow(2), UIStyle.ACCENT, false, 2.0)
	elif hovered:
		draw_rect(HIT_RECT, Color(UIStyle.ACCENT, 0.08))
