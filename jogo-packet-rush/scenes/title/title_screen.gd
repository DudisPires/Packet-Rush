extends Control


func _ready() -> void:
	%Title.add_theme_font_size_override("font_size", 64)
	%Title.add_theme_color_override("font_color", UIStyle.ACCENT)

	UIStyle.apply_button(%PlayButton, UIStyle.SUCCESS, 20)
	UIStyle.apply_button(%GlossaryButton, UIStyle.ACCENT_SOFT, 20)
	Glossary.setup_button(%GlossaryButton, 24)
	UIStyle.apply_button(%EditorButton, UIStyle.ACCENT_SOFT, 20)
	UIStyle.apply_button(%QuitButton, UIStyle.ACCENT_SOFT, 20)
	%EditorButton.visible = GameState.can_open_level_editor()

	%PlayButton.pressed.connect(_on_play_pressed)
	%GlossaryButton.pressed.connect(%GlossaryPanel.open_entry.bind(""))
	%EditorButton.pressed.connect(GameState.open_level_editor)
	%QuitButton.pressed.connect(_on_quit_pressed)
	%PlayButton.grab_focus()


func _on_play_pressed() -> void:
	GameState.start_game()


func _on_quit_pressed() -> void:
	get_tree().quit()
