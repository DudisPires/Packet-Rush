extends Control
## Cena da fase. É o "maestro": carrega a fase atual (GameState), preenche os
## cards e liga a área de rede, o simulador e a interface entre si.

## Dados da fase carregada do JSON.
var level: LevelData
## Label do card de informações que mostra quantos cabos estão em uso.
var _cables_value: Label


func _ready() -> void:
	_style_layout()
	%MenuButton.pressed.connect(GameState.go_to_title)
	%StartButton.pressed.connect(_on_start_pressed)
	%NetworkArea.message.connect(%ControlPanel.log_message)
	%NetworkArea.cables_changed.connect(_on_cables_changed)

	level = LevelLoader.load_level(GameState.get_current_level_path())
	if level == null:
		%ControlPanel.log_message("Erro ao carregar a fase %s. Veja o console do Godot." % GameState.get_current_level_path(), ControlPanelLog.Kind.ERROR)
		%StartButton.disabled = true
		return

	_fill_header()
	_fill_cards()
	%NetworkArea.load_devices(level)

	%ControlPanel.log_message("%s iniciada." % level.name)
	%ControlPanel.log_message("Conecte os dispositivos e configure a rede.")
	if level.hint != "":
		%ControlPanel.log_message("Dica: " + level.hint, ControlPanelLog.Kind.WARNING)
	%ControlPanel.log_message("Clique em \"Iniciar Transmissão\" para testar a conexão.")


## Aplica cores/estilos nos elementos fixos do layout.
func _style_layout() -> void:
	UIStyle.apply_panel(%Header)
	UIStyle.apply_panel(%NetworkFrame, UIStyle.BG_DARK)
	# Sem margem interna: o grid vai até a borda do painel.
	%NetworkFrame.get_theme_stylebox("panel").set_content_margin_all(1)
	%Logo.add_theme_font_size_override("font_size", 26)
	%Logo.add_theme_color_override("font_color", UIStyle.ACCENT)
	%Tagline.add_theme_color_override("font_color", UIStyle.TEXT_DIM)
	%LevelName.add_theme_font_size_override("font_size", 16)
	UIStyle.apply_button(%MenuButton, UIStyle.ACCENT_SOFT, 14)
	UIStyle.apply_button(%StartButton, UIStyle.SUCCESS, 18)


## Cabeçalho: nome da fase e "bolinhas" de progresso (uma por fase).
func _fill_header() -> void:
	%LevelName.text = level.name
	for i in GameState.get_level_count():
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(7)
		sb.set_border_width_all(2)
		sb.border_color = UIStyle.ACCENT
		# Fases já passadas/atual ficam preenchidas.
		sb.bg_color = UIStyle.ACCENT if i <= GameState.current_level_index else Color.TRANSPARENT
		dot.add_theme_stylebox_override("panel", sb)
		%LevelProgress.add_child(dot)


## Cards da direita com os textos do JSON.
func _fill_cards() -> void:
	%ObjectiveCard.add_line(level.objective)
	for concept in level.concepts:
		%ConceptsCard.add_line("•  " + concept, UIStyle.TEXT, 13)
	%InfoCard.add_row("Pacotes a enviar:", str(level.total_packets()))
	%InfoCard.add_row("Latência máxima:", "%d ms" % level.max_latency_ms)
	%InfoCard.add_row("Perdas permitidas:", str(level.allowed_losses))
	_cables_value = %InfoCard.add_row("Cabos usados:", "0")
	%StatusCard.reset(level.total_packets())


func _on_cables_changed(count: int) -> void:
	_cables_value.text = str(count)


func _on_start_pressed() -> void:
	%ControlPanel.log_message("Simulação ainda não implementada.", ControlPanelLog.Kind.WARNING)
