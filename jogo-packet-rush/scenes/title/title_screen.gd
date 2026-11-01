extends Control
## Tela de título: Jogar, Glossário e Sair, sobre um fundo animado de rede
## (NetworkBackground, veja title_background.gd).
## Os nós são definidos no .tscn; aqui só aplicamos estilo e ligamos os sinais.


func _ready() -> void:
	_style()
	%PlayButton.pressed.connect(_on_play_pressed)
	%GlossaryButton.pressed.connect(%GlossaryPanel.open_entry.bind(""))
	%QuitButton.pressed.connect(_on_quit_pressed)
	%PlayButton.grab_focus()
	_play_intro_animation()


func _style() -> void:
	# Painel do menu semitransparente, para o fundo animado aparecer em volta.
	var panel := UIStyle.panel_style(Color(UIStyle.PANEL_BG, 0.88), Color(UIStyle.ACCENT, 0.6))
	panel.set_content_margin_all(36)
	panel.set_corner_radius_all(12)
	panel.shadow_color = Color(UIStyle.ACCENT, 0.18)
	panel.shadow_size = 24
	%MenuPanel.add_theme_stylebox_override("panel", panel)

	# Título com "brilho" neon (sombra da mesma cor, sem deslocamento).
	%Title.add_theme_font_size_override("font_size", 60)
	%Title.add_theme_color_override("font_color", UIStyle.ACCENT)
	%Title.add_theme_color_override("font_shadow_color", Color(UIStyle.ACCENT, 0.45))
	%Title.add_theme_constant_override("shadow_offset_x", 0)
	%Title.add_theme_constant_override("shadow_offset_y", 0)
	%Title.add_theme_constant_override("shadow_outline_size", 14)
	%Subtitle.add_theme_font_size_override("font_size", 20)
	%Subtitle.add_theme_color_override("font_color", UIStyle.TEXT_DIM)
	%Footer.add_theme_font_size_override("font_size", 13)
	%Footer.add_theme_color_override("font_color", Color(UIStyle.TEXT_DIM, 0.7))

	UIStyle.apply_button(%PlayButton, UIStyle.SUCCESS, 20)
	UIStyle.apply_button(%GlossaryButton, UIStyle.ACCENT_SOFT, 20)
	%GlossaryButton.icon = load(Glossary.BOOK_ICON)
	%GlossaryButton.add_theme_constant_override("icon_max_width", 24)
	UIStyle.apply_button(%QuitButton, UIStyle.ACCENT_SOFT, 20)


## O menu aparece suavemente, e os botões entram um depois do outro.
func _play_intro_animation() -> void:
	%MenuPanel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(%MenuPanel, "modulate:a", 1.0, 0.6)
	for button in [%PlayButton, %GlossaryButton, %QuitButton]:
		button.modulate.a = 0.0
		tween.tween_property(button, "modulate:a", 1.0, 0.25)


func _on_play_pressed() -> void:
	GameState.start_game()


func _on_quit_pressed() -> void:
	get_tree().quit()
