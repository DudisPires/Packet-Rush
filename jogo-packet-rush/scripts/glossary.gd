class_name Glossary
extends RefCounted
## Dados do glossário (res://levels/glossario.json) e o "link" para ele.
##
## Nos textos do jogo (JSON das fases, textos.json, glossário), marque um termo assim:
##     [g=endereco_ip]endereço IP[/g]
## linkify() transforma isso num link clicável com o ícone de livro. Ao clicar,
## qualquer GlossaryPanel aberto na cena mostra o termo (veja handle_meta).

## Glossário liberado para o jogador? Enquanto for false, os botões mostram
## "Em breve" e os termos marcados abrem só um aviso. Mude para true para liberar.
const ENABLED := false

const DATA_PATH := "res://levels/glossario.json"
const BOOK_ICON := "res://assets/icons/book.svg"
## Grupo em que o GlossaryPanel se registra, para ser achado de qualquer lugar.
const PANEL_GROUP := "glossary_panel"
const META_PREFIX := "glossario:"

## Cache: carregado na primeira vez que alguém pede.
static var _data := {}


## Lista de categorias, na ordem de exibição.
static func categories() -> Array:
	return _load().get("categorias", [])


## Todos os termos: [{ id, termo, categoria, texto }, ...]
static func entries() -> Array:
	return _load().get("termos", [])


static func get_entry(id: String) -> Dictionary:
	for e in entries():
		if e.id == id:
			return e
	return {}


## Troca [g=id]texto[/g] por um link BBCode com o ícone de livro.
## (Entre o texto e o ícone vai um espaço que não quebra linha, U+00A0, para o
## livro nunca ficar sozinho na linha de baixo.)
static func linkify(text: String) -> String:
	var regex := RegEx.create_from_string("\\[g=([a-z0-9_]+)\\](.*?)\\[/g\\]")
	return regex.sub(text, "[url=%s$1][color=#%s]$2[/color]\u00a0[img=14]%s[/img][/url]" % [
		META_PREFIX, UIStyle.ACCENT.to_html(false), BOOK_ICON], true)


## Liga um RichTextLabel ao glossário: links [g=...] passam a abrir o termo.
static func connect_links(label: RichTextLabel) -> void:
	label.meta_clicked.connect(handle_meta.bind(label))


## Chamado quando um link de RichTextLabel é clicado.
static func handle_meta(meta: Variant, from: Node) -> void:
	var text := str(meta)
	if text.begins_with(META_PREFIX):
		from.get_tree().call_group(PANEL_GROUP, "open_entry", text.trim_prefix(META_PREFIX))


## Aplica ícone e texto padrão num botão que abre o glossário.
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
