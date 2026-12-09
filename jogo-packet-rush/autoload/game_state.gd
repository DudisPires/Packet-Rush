extends Node

const TITLE_SCENE := "res://scenes/title/title_screen.tscn"
const LEVEL_SELECT_SCENE := "res://scenes/level_select/level_select.tscn"
const LEVEL_SCENE := "res://scenes/level/level.tscn"
const SAVE_PATH := "user://progresso.cfg"

const LEVEL_PATHS: Array[String] = [
	"res://levels/fase_1.json",
	"res://levels/fase_2.json",
	"res://levels/fase_3.json",
	"res://levels/fase_4.json",
]

var current_level_index := 0
var show_welcome := false
var replaying := false

var _welcome_seen := false
var _best_stars := {}  # índice da fase -> melhor nº de estrelas (1 a 3)


func _ready() -> void:
	_load_progress()


func start_game() -> void:
	go_to_level_select()


func start_level(index: int) -> void:
	if not is_level_unlocked(index):
		return
	current_level_index = index
	show_welcome = not _welcome_seen
	_welcome_seen = true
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
		go_to_level_select()


func restart_level() -> void:
	replaying = true
	get_tree().reload_current_scene()


func go_to_title() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE)


func go_to_level_select() -> void:
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)


# --- Progresso ---

func get_stars(index: int) -> int:
	return _best_stars.get(index, 0)


func is_level_unlocked(index: int) -> bool:
	return index == 0 or get_stars(index - 1) > 0


func first_incomplete_level() -> int:
	for i in LEVEL_PATHS.size():
		if get_stars(i) == 0:
			return i
	return LEVEL_PATHS.size()


func record_result(stars: int) -> void:
	if stars > get_stars(current_level_index):
		_best_stars[current_level_index] = stars
		_save_progress()


func _save_progress() -> void:
	var config := ConfigFile.new()
	for i in _best_stars:
		config.set_value("estrelas", str(i), _best_stars[i])
	config.save(SAVE_PATH)


func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	for i in LEVEL_PATHS.size():
		var stars: int = config.get_value("estrelas", str(i), 0)
		if stars > 0:
			_best_stars[i] = stars
