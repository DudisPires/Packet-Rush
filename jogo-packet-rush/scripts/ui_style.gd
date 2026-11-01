class_name UIStyle
extends RefCounted
## Cores e estilos visuais do jogo, todos num lugar só.
## Para mudar o "visual" do jogo (ex.: tema claro), altere apenas este arquivo.

# --- Paleta (baseada no mockup: azul escuro com destaques em azul neon) ---
const BG_DARK := Color("#07111f")        # fundo da janela
const PANEL_BG := Color("#0c1a2e")       # fundo dos painéis/cards
const PANEL_BORDER := Color("#1f3b5c")   # borda dos painéis
const GRID_LINE := Color("#13263f")      # linhas do grid da área de rede
const ACCENT := Color("#3fa9ff")         # azul neon (títulos, cabos)
const ACCENT_SOFT := Color("#2a6fb0")    # azul mais apagado
const TEXT := Color("#e6f0ff")           # texto principal
const TEXT_DIM := Color("#8fa6c4")       # texto secundário (IPs, timestamps)
const SUCCESS := Color("#3ccf6e")        # verde (botão iniciar, rede estável)
const DANGER := Color("#ff5a5a")         # vermelho (erros, pacotes perdidos)
const WARNING := Color("#ffc94a")        # amarelo (avisos, estrelas)
const PACKET := Color("#7df9ff")         # cor dos pacotes animados


## Cria o StyleBox padrão dos painéis/cards (fundo escuro + borda arredondada).
static func panel_style(bg: Color = PANEL_BG, border: Color = PANEL_BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


## Aplica o estilo de painel em qualquer PanelContainer.
static func apply_panel(panel: PanelContainer, bg: Color = PANEL_BG, border: Color = PANEL_BORDER) -> void:
	panel.add_theme_stylebox_override("panel", panel_style(bg, border))


## Estiliza um botão com uma cor de fundo (usado no "Iniciar Transmissão", menu, etc.).
static func apply_button(button: Button, color: Color, font_size: int = 16) -> void:
	var normal := panel_style(color.darkened(0.15), color)
	var hover := panel_style(color, color.lightened(0.3))
	var pressed := panel_style(color.darkened(0.35), color)
	var disabled := panel_style(PANEL_BG, PANEL_BORDER)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", TEXT_DIM)
	button.add_theme_font_size_override("font_size", font_size)


## Cria um Label já com cor e tamanho de fonte.
static func make_label(text: String, font_size: int = 14, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
