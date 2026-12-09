extends Control


func _ready() -> void:
	_style()
	%PlayButton.pressed.connect(_on_play_pressed)
	%GlossaryButton.pressed.connect(%GlossaryPanel.open_entry.bind(""))
	%EditorButton.pressed.connect(GameState.open_level_editor)
	%QuitButton.pressed.connect(_on_quit_pressed)
	%PlayButton.grab_focus()
	_play_intro_animation()


func _style() -> void:
	var panel := UIStyle.panel_style(Color(UIStyle.PANEL_BG, 0.88), Color(UIStyle.ACCENT, 0.6))
	panel.set_content_margin_all(36)
	panel.set_corner_radius_all(12)
	panel.shadow_color = Color(UIStyle.ACCENT, 0.18)
	panel.shadow_size = 24
	%MenuPanel.add_theme_stylebox_override("panel", panel)

	%Title.add_theme_font_size_override("font_size", 60)
	%Title.add_theme_color_override("font_color", UIStyle.ACCENT)
	%Title.add_theme_color_override("font_shadow_color", Color(UIStyle.ACCENT, 0.45))
	%Title.add_theme_constant_override("shadow_offset_x", 0)
	%Title.add_theme_constant_override("shadow_offset_y", 0)
	%Title.add_theme_constant_override("shadow_outline_size", 14)
	%Footer.add_theme_font_size_override("font_size", 13)
	%Footer.add_theme_color_override("font_color", Color(UIStyle.TEXT_DIM, 0.7))

	UIStyle.apply_button(%PlayButton, UIStyle.SUCCESS, 20)
	UIStyle.apply_button(%GlossaryButton, UIStyle.ACCENT_SOFT, 20)
	Glossary.setup_button(%GlossaryButton, 24)
	UIStyle.apply_button(%EditorButton, UIStyle.ACCENT_SOFT, 20)
	UIStyle.apply_button(%QuitButton, UIStyle.ACCENT_SOFT, 20)
	%EditorButton.visible = GameState.can_open_level_editor()


func _play_intro_animation() -> void:
	%MenuPanel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(%MenuPanel, "modulate:a", 1.0, 0.6)
	for button in [%PlayButton, %GlossaryButton, %EditorButton, %QuitButton]:
		if not button.visible:
			continue
		button.modulate.a = 0.0
		tween.tween_property(button, "modulate:a", 1.0, 0.25)


func _on_play_pressed() -> void:
	GameState.start_game()


func _on_quit_pressed() -> void:
	get_tree().quit()
