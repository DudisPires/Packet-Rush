extends Node

const TITLE_SCENE := "res://scenes/title/title_screen.tscn"
const LEVEL_SCENE := "res://scenes/level/level.tscn"

const LEVEL_PATHS: Array[String] = [
	"res://levels/fase_1.json",
	"res://levels/fase_2.json",
]

var current_level_index := 0
var show_welcome := false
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
