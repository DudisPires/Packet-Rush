class_name Glossary
extends RefCounted

const ENABLED := false

const DATA_PATH := "res://levels/glossario.json"
const BOOK_ICON := "res://assets/icons/book.svg"
const PANEL_GROUP := "glossary_panel"
const META_PREFIX := "glossario:"

static var _data := {}


static func categories() -> Array:
	return _load().get("categorias", [])


static func entries() -> Array:
	return _load().get("termos", [])


static func get_entry(id: String) -> Dictionary:
	for e in entries():
		if e.id == id:
			return e
	return {}


static func linkify(text: String) -> String:
	var regex := RegEx.create_from_string("\\[g=([a-z0-9_]+)\\](.*?)\\[/g\\]")
	return regex.sub(text, "[url=%s$1][color=#%s]$2[/color]\u00a0[img=14]%s[/img][/url]" % [
		META_PREFIX, UIStyle.ACCENT.to_html(false), BOOK_ICON], true)


static func connect_links(label: RichTextLabel) -> void:
	label.meta_clicked.connect(handle_meta.bind(label))


static func handle_meta(meta: Variant, from: Node) -> void:
	var text := str(meta)
	if text.begins_with(META_PREFIX):
		from.get_tree().call_group(PANEL_GROUP, "open_entry", text.trim_prefix(META_PREFIX))


static func setup_button(button: Button, icon_size: int) -> void:
	button.icon = load(BOOK_ICON)
	button.add_theme_constant_override("icon_max_width", icon_size)
	if not ENABLED:
		button.text = "Glossário (Em breve)"
		button.modulate = Color(1, 1, 1, 0.6)


static func _load() -> Dictionary:
	if _data.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_data = parsed
		else:
			push_error("Não foi possível ler %s" % DATA_PATH)
	return _data
