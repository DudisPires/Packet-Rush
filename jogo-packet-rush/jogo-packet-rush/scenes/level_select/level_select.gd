extends Control


func _ready() -> void:
	%Title.add_theme_font_size_override("font_size", 40)
	%Title.add_theme_color_override("font_color", UIStyle.ACCENT)
	UIStyle.apply_button(%BackButton, UIStyle.ACCENT_SOFT, 16)
	%BackButton.pressed.connect(GameState.go_to_title)

	for i in GameState.get_level_count():
		%Grid.add_child(_make_card(i))

	# Foca o botão da primeira fase ainda não concluída
	var focus_index := mini(GameState.first_incomplete_level(), GameState.get_level_count() - 1)
	var button: Button = %Grid.get_child(focus_index).get_meta("button")
	button.grab_focus()


func _make_card(index: int) -> Control:
	var data := LevelLoader.load_level(GameState.level_paths[index])
	var unlocked := GameState.is_level_unlocked(index)
	var stars := GameState.get_stars(index)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(270, 230)
	UIStyle.apply_panel(panel, UIStyle.PANEL_BG, UIStyle.ACCENT if unlocked else UIStyle.TEXT_DIM)
	panel.get_theme_stylebox("panel").set_content_margin_all(16)
	if not unlocked:
		panel.modulate = Color(0.6, 0.6, 0.65)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var number := UIStyle.make_label("FASE %d" % (index + 1), 13, UIStyle.WARNING)
	box.add_child(number)

	var level_title := "???"
	var concept := "Complete a fase anterior para liberar."
	if data:
		if unlocked:
			level_title = _short_name(data.name)
			concept = data.concept_title
	var title_label := UIStyle.make_label(level_title, 22, UIStyle.TEXT if unlocked else UIStyle.TEXT_DIM)
	box.add_child(title_label)

	var concept_label := UIStyle.make_label(concept, 13, UIStyle.TEXT_DIM)
	concept_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	concept_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(concept_label)

	var rating := StarRating.new()
	rating.star_radius = 14.0
	rating.stars = stars
	rating.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(rating)

	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 40)
	if not unlocked:
		button.text = "Bloqueada"
		button.disabled = true
		UIStyle.apply_button(button, UIStyle.ACCENT_SOFT, 15)
	else:
		button.text = "Jogar" if stars == 0 else "Jogar de novo"
		UIStyle.apply_button(button, UIStyle.SUCCESS if stars == 0 else UIStyle.ACCENT_SOFT, 15)
		button.pressed.connect(GameState.start_level.bind(index))
	box.add_child(button)

	panel.set_meta("button", button)
	return panel


## "Fase 3: Servidor" -> "Servidor" (aceita também o separador antigo " - ").
func _short_name(full_name: String) -> String:
	for separator in [": ", " - "]:
		var parts := full_name.split(separator, true, 1)
		if parts.size() > 1:
			return parts[1]
	return full_name


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		GameState.go_to_title()
