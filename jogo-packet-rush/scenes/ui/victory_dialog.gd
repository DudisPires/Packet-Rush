class_name VictoryDialog
extends Control
## Janela de vitória: mostra as estrelas, um resumo da transmissão e os
## botões "Repetir fase" e "Próxima fase" (ou "Voltar ao menu" na última fase).
## Fica escondida na cena da fase até show_result() ser chamado.


func _ready() -> void:
	UIStyle.apply_panel(%Panel, UIStyle.PANEL_BG, UIStyle.ACCENT)
	%Panel.get_theme_stylebox("panel").set_content_margin_all(24)
	%Title.add_theme_font_size_override("font_size", 28)
	%Title.add_theme_color_override("font_color", UIStyle.SUCCESS)
	%Summary.add_theme_color_override("font_color", UIStyle.TEXT)
	UIStyle.apply_button(%RetryButton, UIStyle.ACCENT_SOFT, 16)
	UIStyle.apply_button(%NextButton, UIStyle.SUCCESS, 16)
	%RetryButton.pressed.connect(GameState.restart_level)
	%NextButton.pressed.connect(GameState.go_to_next_level)


func show_result(stars: int, summary: String) -> void:
	%Stars.stars = stars
	%Summary.text = summary
	if not GameState.has_next_level():
		%Title.text = "TODAS AS FASES CONCLUÍDAS!"
		%NextButton.text = "Voltar ao menu"
	show()
	%NextButton.grab_focus()
