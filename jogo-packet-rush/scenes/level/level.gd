extends Control
## Cena da fase. É o "maestro": monta a interface, carrega a fase atual
## (GameState) e liga a área de rede, o simulador e os cards entre si.


func _ready() -> void:
	_style_layout()
	%MenuButton.pressed.connect(GameState.go_to_title)
	%StartButton.pressed.connect(_on_start_pressed)

	%ControlPanel.log_message("Fase iniciada.")


## Aplica cores/estilos nos elementos fixos do layout.
func _style_layout() -> void:
	UIStyle.apply_panel(%Header)
	UIStyle.apply_panel(%NetworkFrame, UIStyle.BG_DARK)
	%Logo.add_theme_font_size_override("font_size", 26)
	%Logo.add_theme_color_override("font_color", UIStyle.ACCENT)
	%Tagline.add_theme_color_override("font_color", UIStyle.TEXT_DIM)
	%LevelName.add_theme_font_size_override("font_size", 16)
	UIStyle.apply_button(%MenuButton, UIStyle.ACCENT_SOFT, 14)
	UIStyle.apply_button(%StartButton, UIStyle.SUCCESS, 18)


func _on_start_pressed() -> void:
	%ControlPanel.log_message("Simulação ainda não implementada.", ControlPanelLog.Kind.WARNING)
