@tool
class_name DeviceIcon
extends Node2D

const SIZE := Vector2(64, 52)

@export var shape: Device.Type = Device.Type.COMPUTER:
	set(value):
		shape = value
		queue_redraw()
@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
## Expressão da carinha do computador: "feliz", "falando" (boca aberta), "surpreso",
## "piscando" (olhos fechados) ou "triste".
var face := "feliz":
	set(value):
		if face != value:
			face = value
			queue_redraw()

## Tamanho de um "pixel" da carinha.
const FACE_PIXEL := 3.0


func _draw() -> void:
	if texture:
		draw_texture_rect(texture, Rect2(-SIZE / 2.0, SIZE), false)
		return
	match shape:
		Device.Type.COMPUTER: _draw_computer()
		Device.Type.SWITCH: _draw_switch()
		Device.Type.ROUTER: _draw_router()
		Device.Type.SERVER: _draw_server()


func _draw_computer() -> void:
	draw_rect(Rect2(-28, -26, 56, 38), Color("#cfd8e6"))
	draw_rect(Rect2(-24, -22, 48, 30), UIStyle.ACCENT)
	_draw_face()
	draw_rect(Rect2(-4, 12, 8, 8), Color("#9aa8bb"))
	draw_rect(Rect2(-16, 20, 32, 5), Color("#cfd8e6"))


## Carinha pixelada na tela do computador. Cada string é uma linha de "pixels"
## (# = aceso); o desenho fica centralizado na tela.
func _draw_face() -> void:
	var rows: Array
	match face:
		"falando":
			rows = [
				".##....##.",
				".##....##.",
				"..........",
				"....##....",
				"...#..#...",
				"....##....",
			]
		"piscando":
			rows = [
				"..........",
				"..........",
				".##....##.",
				"..#....#..",
				"...####...",
				"..........",
			]
		"surpreso":
			rows = [
				"###....###",
				"#.#....#.#",
				"###....###",
				"..........",
				"....##....",
				"....##....",
			]
		"triste":
			rows = [
				".##....##.",
				".##....##.",
				"..........",
				"..........",
				"...####...",
				"..#....#..",
			]
		_:
			rows = [
				".##....##.",
				".##....##.",
				"..........",
				"..#....#..",
				"...####...",
				"..........",
			]
	var origin := Vector2(-rows[0].length() * FACE_PIXEL / 2.0, -19.0)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "#":
				draw_rect(Rect2(origin + Vector2(x, y) * FACE_PIXEL, Vector2(FACE_PIXEL, FACE_PIXEL)), UIStyle.BG_DARK)


func _draw_switch() -> void:
	draw_rect(Rect2(-32, -10, 64, 22), Color("#2d5f9a"))
	draw_rect(Rect2(-32, -10, 64, 22), UIStyle.ACCENT, false, 1.5)
	for i in 5:
		draw_rect(Rect2(-26 + i * 11, -3, 8, 8), Color("#cfd8e6"))


func _draw_router() -> void:
	draw_line(Vector2(-18, -6), Vector2(-24, -24), Color("#9aa8bb"), 3)
	draw_line(Vector2(18, -6), Vector2(24, -24), Color("#9aa8bb"), 3)
	draw_rect(Rect2(-30, -8, 60, 22), Color("#3a4a5e"))
	draw_rect(Rect2(-30, -8, 60, 22), UIStyle.ACCENT, false, 1.5)
	for i in 3:
		draw_circle(Vector2(-20 + i * 8, 3), 2.5, UIStyle.SUCCESS)


func _draw_server() -> void:
	draw_rect(Rect2(-18, -26, 36, 52), Color("#3a4a5e"))
	draw_rect(Rect2(-18, -26, 36, 52), UIStyle.ACCENT, false, 1.5)
	for i in 4:
		var y := -21 + i * 12
		draw_rect(Rect2(-13, y, 26, 8), Color("#2d5f9a"))
		draw_circle(Vector2(9, y + 4), 1.8, UIStyle.ACCENT)
