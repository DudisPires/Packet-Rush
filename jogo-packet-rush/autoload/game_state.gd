extends Node

const TITLE_SCENE := "res://scenes/title/title_screen.tscn"
const LEVEL_SELECT_SCENE := "res://scenes/level_select/level_select.tscn"
const LEVEL_SCENE := "res://scenes/level/level.tscn"
const LEVEL_EDITOR_SCENE := "res://tools/level_editor/level_editor.tscn"
const SAVE_PATH := "user://progresso.cfg"
## Redes montadas pelo jogador em cada fase (restauradas ao repetir/reabrir a fase).
const NETWORKS_PATH := "user://redes.json"
## Ordem das fases da campanha.
const CAMPAIGN_PATH := "res://levels/fases.json"
## Argumento de linha de comando para abrir uma fase direto (usado pelo editor):
##   godot --path jogo-packet-rush -- --fase=res://levels/minha_fase.json
const TEST_ARG := "--fase="

var level_paths: Array[String] = []
var current_level_index := 0
var show_welcome := false
var replaying := false
## Jogando uma única fase aberta pelo editor (sem campanha).
var test_mode := false

var _welcome_seen := false
var _best_stars := {}  # nome do arquivo da fase (ex.: "fase_1") -> melhor nº de estrelas (1 a 3)
var _networks := {}  # nome do arquivo da fase -> rede montada (NetworkArea.export_network)


func _ready() -> void:
	level_paths = load_campaign()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(TEST_ARG):
			test_mode = true
			level_paths.assign([arg.trim_prefix(TEST_ARG)])
			current_level_index = 0
			get_tree().change_scene_to_file.call_deferred(LEVEL_SCENE)
			return
	_load_progress()
	_load_networks()


static func load_campaign() -> Array[String]:
	var paths: Array[String] = []
	var data = JSON.parse_string(FileAccess.get_file_as_string(CAMPAIGN_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Não foi possível ler %s" % CAMPAIGN_PATH)
		return paths
	for p in data.get("fases", []):
		paths.append(str(p))
	return paths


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
	return level_paths[current_level_index]


func get_level_count() -> int:
	return level_paths.size()


func introduced_before(level_index: int) -> Array[String]:
	var types: Array[String] = []
	if test_mode:
		# Fase de teste: tudo que existe é considerado já apresentado.
		types.assign(LevelLoader.VALID_TYPES)
		return types
	for i in level_index:
		var data := LevelLoader.load_level(level_paths[i])
		if data:
			for t in data.introduces:
				if t not in types:
					types.append(t)
	return types


func has_next_level() -> bool:
	return current_level_index + 1 < level_paths.size()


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
	if test_mode:
		get_tree().quit()
		return
	level_paths = load_campaign()
	get_tree().change_scene_to_file(TITLE_SCENE)


## O editor grava em res://, que só pode ser alterado rodando o projeto pelo Godot
## (no jogo exportado essa pasta é somente leitura).
func can_open_level_editor() -> bool:
	return OS.has_feature("editor") and ResourceLoader.exists(LEVEL_EDITOR_SCENE)


func open_level_editor() -> void:
	if can_open_level_editor():
		get_tree().change_scene_to_file(LEVEL_EDITOR_SCENE)


func go_to_level_select() -> void:
	if test_mode:
		get_tree().quit()
		return
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)


# --- Progresso ---
# As estrelas são guardadas pelo nome do arquivo da fase, assim o progresso continua
# certo mesmo se o editor mudar a ordem das fases em fases.json.

static func _progress_key(path: String) -> String:
	return path.get_file().get_basename()



func get_stars(index: int) -> int:
	if index < 0 or index >= level_paths.size():
		return 0
	return _best_stars.get(_progress_key(level_paths[index]), 0)


func is_level_unlocked(index: int) -> bool:
	return index == 0 or get_stars(index - 1) > 0


func first_incomplete_level() -> int:
	for i in level_paths.size():
		if get_stars(i) == 0:
			return i
	return level_paths.size()


func record_result(stars: int) -> void:
	if test_mode:
		return
	if stars > get_stars(current_level_index):
		_best_stars[_progress_key(level_paths[current_level_index])] = stars
		_save_progress()


func _save_progress() -> void:
	var config := ConfigFile.new()
	for key in _best_stars:
		config.set_value("estrelas", key, _best_stars[key])
	config.save(SAVE_PATH)


func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK or not config.has_section("estrelas"):
		return
	for key in config.get_section_keys("estrelas"):
		var stars: int = config.get_value("estrelas", key, 0)
		if stars > 0:
			_best_stars[key] = stars


# --- Rede montada em cada fase ---
# Guardada a cada mudança e restaurada quando a fase é aberta de novo (repetir ou pela
# seleção de fases). No modo teste do editor fica só na memória, não vai para o arquivo.

func get_saved_network(path: String) -> Dictionary:
	return _networks.get(_progress_key(path), {})


func save_network(path: String, network: Dictionary) -> void:
	var key := _progress_key(path)
	if network.get("equipamentos", []).is_empty() and network.get("cabos", []).is_empty():
		_networks.erase(key)
	else:
		_networks[key] = network
	if test_mode:
		return
	var file := FileAccess.open(NETWORKS_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_networks))


func _load_networks() -> void:
	if not FileAccess.file_exists(NETWORKS_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(NETWORKS_PATH))
	if typeof(data) == TYPE_DICTIONARY:
		_networks = data
