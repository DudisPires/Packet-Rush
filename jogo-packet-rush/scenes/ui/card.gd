class_name Card
extends PanelContainer
## Card genérico da interface: um título em destaque e uma área de conteúdo.
## É reaproveitado por todos os painéis (Objetivo, Conceitos, Status...).
## Scripts mais específicos (ex.: ControlPanelLog) herdam desta classe.

## Texto exibido no cabeçalho do card (aparece em maiúsculas).
@export var title := "CARD":
	set(value):
		title = value
		if is_node_ready():
			%Title.text = title.to_upper()


func _ready() -> void:
	UIStyle.apply_panel(self)
	%Title.text = title.to_upper()
	%Title.add_theme_color_override("font_color", UIStyle.ACCENT)
	%Title.add_theme_font_size_override("font_size", 15)
	%Marker.color = UIStyle.ACCENT


## Container onde o conteúdo do card é colocado.
func get_content() -> VBoxContainer:
	return %Content


## Remove todo o conteúdo do card.
func clear_content() -> void:
	for child in %Content.get_children():
		child.queue_free()


## Adiciona uma linha de texto simples (quebra linha automaticamente).
func add_line(text: String, color: Color = UIStyle.TEXT, font_size: int = 14) -> Label:
	var label := UIStyle.make_label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	%Content.add_child(label)
	return label


## Adiciona uma linha com BBCode. Termos marcados com [g=id]...[/g] viram
## links para o glossário (com o ícone de livro).
func add_rich_line(bbcode: String, color: Color = UIStyle.TEXT, font_size: int = 14) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_font_size_override("bold_font_size", font_size)
	label.add_theme_color_override("default_color", color)
	label.text = Glossary.linkify(bbcode)
	Glossary.connect_links(label)
	%Content.add_child(label)
	return label


## Adiciona uma linha "chave ........ valor". Devolve o Label do valor,
## para que ele possa ser atualizado depois.
func add_row(key: String, value: String, value_color: Color = UIStyle.TEXT) -> Label:
	var row := HBoxContainer.new()
	var key_label := UIStyle.make_label(key, 14, UIStyle.TEXT_DIM)
	key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_label := UIStyle.make_label(value, 14, value_color)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(key_label)
	row.add_child(value_label)
	%Content.add_child(row)
	return value_label
