class_name GlossaryPanel
extends Control
## Janela do Glossário: lista de termos à esquerda (agrupados por categoria)
## e a explicação à direita. Os termos vêm de res://levels/glossario.json.
##
## Abre pelo botão "Glossário" ou clicando num termo com o ícone de livro em
## qualquer texto do jogo (veja Glossary.linkify). Termos dentro da explicação
## também são clicáveis e navegam pelo próprio glossário.
##
## Enquanto Glossary.ENABLED for false, mostra só o aviso "em breve" (%ComingSoon).

## id do termo -> Button da lista
var _buttons := {}
var _current_id := ""


func _ready() -> void:
	add_to_group(Glossary.PANEL_GROUP)
	UIStyle.apply_panel(%Panel, UIStyle.PANEL_BG, UIStyle.ACCENT)
	%Panel.get_theme_stylebox("panel").set_content_margin_all(20)
	%Icon.texture = load(Glossary.BOOK_ICON)
	%Title.add_theme_font_size_override("font_size", 24)
	%Title.add_theme_color_override("font_color", UIStyle.ACCENT)
	UIStyle.apply_button(%CloseButton, UIStyle.ACCENT_SOFT, 15)
	%CloseButton.pressed.connect(close)
	%EntryCategory.add_theme_font_size_override("font_size", 12)
	%EntryCategory.add_theme_color_override("font_color", UIStyle.WARNING)
	%EntryTitle.add_theme_font_size_override("font_size", 26)
	%EntryTitle.add_theme_color_override("font_color", UIStyle.TEXT)
	%EntryText.add_theme_font_size_override("normal_font_size", 16)
	%EntryText.add_theme_font_size_override("bold_font_size", 16)
	%EntryText.add_theme_font_size_override("italics_font_size", 16)
	%EntryText.add_theme_color_override("default_color", UIStyle.TEXT)
	Glossary.connect_links(%EntryText)
	_build_list()

	# Aviso de "em breve".
	var soon_style := UIStyle.panel_style(UIStyle.PANEL_BG, UIStyle.ACCENT)
	soon_style.set_content_margin_all(24)
	%ComingSoon.add_theme_stylebox_override("panel", soon_style)
	%SoonIcon.texture = load(Glossary.BOOK_ICON)
	%SoonTitle.add_theme_font_size_override("font_size", 22)
	%SoonTitle.add_theme_color_override("font_color", UIStyle.ACCENT)
	%SoonText.add_theme_font_size_override("font_size", 15)
	%SoonText.add_theme_color_override("font_color", UIStyle.TEXT)
	UIStyle.apply_button(%SoonButton, UIStyle.ACCENT_SOFT, 15)
	%SoonButton.pressed.connect(close)


func _build_list() -> void:
	for category in Glossary.categories():
		var header := UIStyle.make_label(str(category).to_upper(), 12, UIStyle.WARNING)
		if %List.get_child_count() > 0:
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(0, 8)
			%List.add_child(spacer)
		%List.add_child(header)
		for entry in Glossary.entries():
			if entry.categoria != category:
				continue
			var button := Button.new()
			button.text = entry.termo
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.toggle_mode = true
			button.focus_mode = Control.FOCUS_NONE
			_style_list_button(button)
			button.pressed.connect(show_entry.bind(entry.id))
			%List.add_child(button)
			_buttons[entry.id] = button


func _style_list_button(button: Button) -> void:
	var normal := StyleBoxEmpty.new()
	normal.content_margin_left = 8
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	var selected := UIStyle.panel_style(UIStyle.ACCENT_SOFT, UIStyle.ACCENT)
	selected.content_margin_left = 8
	selected.content_margin_top = 4
	selected.content_margin_bottom = 4
	var hover := selected.duplicate()
	hover.bg_color = Color(UIStyle.ACCENT_SOFT, 0.35)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", selected)
	button.add_theme_stylebox_override("hover_pressed", selected)
	button.add_theme_color_override("font_color", UIStyle.TEXT_DIM)
	button.add_theme_color_override("font_hover_color", UIStyle.TEXT)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", 14)


## Abre o glossário. Sem id, mostra o último termo visto (ou o primeiro).
func open_entry(id := "") -> void:
	%Panel.visible = Glossary.ENABLED
	%ComingSoon.visible = not Glossary.ENABLED
	if not Glossary.ENABLED:
		show()
		%SoonButton.grab_focus()
		return
	if id == "":
		id = _current_id if _current_id != "" else str(Glossary.entries()[0].id)
	show_entry(id)
	show()


func close() -> void:
	hide()


## Mostra a explicação de um termo (sem abrir/fechar a janela).
func show_entry(id: String) -> void:
	var entry := Glossary.get_entry(id)
	if entry.is_empty():
		push_warning("Termo do glossário não encontrado: %s" % id)
		return
	_current_id = id
	%EntryCategory.text = str(entry.categoria).to_upper()
	%EntryTitle.text = entry.termo
	%EntryText.text = Glossary.linkify(entry.texto)
	%EntryText.scroll_to_line(0)
	for key in _buttons:
		_buttons[key].set_pressed_no_signal(key == id)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
