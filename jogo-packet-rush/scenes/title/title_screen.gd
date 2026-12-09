extends Control
## Tela de título: a arte da capa (CoverArt, animada) com os botões no lugar das
## etiquetas, logo abaixo do lema.


func _ready() -> void:
	UIStyle.apply_button(%PlayButton, UIStyle.SUCCESS, 20)
	UIStyle.apply_button(%GlossaryButton, UIStyle.ACCENT_SOFT, 20)
	Glossary.setup_button(%GlossaryButton, 24)
	UIStyle.apply_button(%EditorButton, UIStyle.ACCENT_SOFT, 18)
	UIStyle.apply_button(%QuitButton, UIStyle.ACCENT_SOFT, 20)

	%PlayButton.pressed.connect(_on_play_pressed)
	%GlossaryButton.pressed.connect(%GlossaryPanel.open_entry.bind(""))
	%EditorButton.pressed.connect(GameState.open_level_editor)
	%EditorButton.visible = GameState.can_open_level_editor()
	%QuitButton.pressed.connect(_on_quit_pressed)
	%CoverArt.layout_changed.connect(_place_menu)
	_place_menu()
	%PlayButton.grab_focus()


## Põe os botões onde a capa mostra as etiquetas, na mesma escala da arte.
func _place_menu() -> void:
	var art: CoverArt = %CoverArt
	%Menu.scale = Vector2.ONE * art.art_scale()
	%Menu.position = art.to_screen(CoverArt.MENU_POSITION)


func _on_play_pressed() -> void:
	GameState.start_game()


func _on_quit_pressed() -> void:
	get_tree().quit()
