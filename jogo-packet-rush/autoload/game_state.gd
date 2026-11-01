extends Node
## Autoload "GameState": guarda o progresso entre cenas (qual fase está ativa)
## e centraliza a troca de cenas. Acesse de qualquer script com GameState.<algo>.

const TITLE_SCENE := "res://scenes/title/title_screen.tscn"
const LEVEL_SCENE := "res://scenes/level/level.tscn"

## Ordem das fases. Para adicionar uma fase nova, crie o JSON em res://levels/
## e coloque o caminho aqui.
const LEVEL_PATHS: Array[String] = [
	"res://levels/fase_1.json",
	"res://levels/fase_2.json",
]

## Índice (em LEVEL_PATHS) da fase que está sendo jogada.
var current_level_index := 0
## Mostrar a mensagem de boas-vindas ao abrir a próxima fase (só ao clicar Jogar).
var show_welcome := false
## true quando a fase é reiniciada: não repete as janelas de introdução.
var replaying := false


func start_game() -> void:
	current_level_index = 0
	show_welcome = true
	replaying = false
	get_tree().change_scene_to_file(LEVEL_SCENE)


func get_current_level_path() -> String:
	return LEVEL_PATHS[current_level_index]


func get_level_count() -> int:
	return LEVEL_PATHS.size()


## Tipos de dispositivo já apresentados ao jogador ANTES da fase "level_index"
## (soma dos "introduz" das fases anteriores).
func introduced_before(level_index: int) -> Array[String]:
	var types: Array[String] = []
	for i in level_index:
		var data := LevelLoader.load_level(LEVEL_PATHS[i])
		if data:
			for t in data.introduces:
				if t not in types:
					types.append(t)
	return types


func has_next_level() -> bool:
	return current_level_index + 1 < LEVEL_PATHS.size()


func go_to_next_level() -> void:
	if has_next_level():
		current_level_index += 1
		replaying = false
		get_tree().change_scene_to_file(LEVEL_SCENE)
	else:
		go_to_title()


func restart_level() -> void:
	replaying = true
	get_tree().reload_current_scene()


func go_to_title() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE)
