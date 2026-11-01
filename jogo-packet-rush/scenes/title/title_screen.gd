extends Control
## Tela de título: Jogar, Glossário e Sair.
## Os nós são definidos no .tscn; aqui só aplicamos estilo e ligamos os sinais.


func _ready() -> void:
	%Title.add_theme_font_size_override("font_size", 64)
	%Title.add_theme_color_override("font_color", UIStyle.ACCENT)
	%Subtitle.add_theme_font_size_override("font_size", 20)
	%Subtitle.add_theme_color_override("font_color", UIStyle.TEXT_DIM)

	UIStyle.apply_button(%PlayButton, UIStyle.SUCCESS, 20)
	UIStyle.apply_button(%GlossaryButton, UIStyle.ACCENT_SOFT, 20)
	%GlossaryButton.icon = load(Glossary.BOOK_ICON)
	%GlossaryButton.add_theme_constant_override("icon_max_width", 24)
	UIStyle.apply_button(%QuitButton, UIStyle.ACCENT_SOFT, 20)

	%PlayButton.pressed.connect(_on_play_pressed)
	%GlossaryButton.pressed.connect(%GlossaryPanel.open_entry.bind(""))
	%QuitButton.pressed.connect(_on_quit_pressed)
	%PlayButton.grab_focus()


func _on_play_pressed() -> void:
	GameState.start_game()


func _on_quit_pressed() -> void:
	get_tree().quit()
