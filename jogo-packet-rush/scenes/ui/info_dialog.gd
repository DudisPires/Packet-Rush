class_name InfoDialog
extends Control
## Janela de texto usada para a mensagem de boas-vindas, o conceito de cada
## fase e a apresentação de um dispositivo novo. Uso (dentro de uma função):
##     await %InfoDialog.present("CONCEITO", "Título", "Texto com [b]BBCode[/b]")
## A função só "volta" quando o jogador clica no botão.

signal closed

var _icon: DeviceIcon


func _ready() -> void:
	UIStyle.apply_panel(%Panel, UIStyle.PANEL_BG, UIStyle.ACCENT)
	%Panel.get_theme_stylebox("panel").set_content_margin_all(24)
	%Tag.add_theme_font_size_override("font_size", 13)
	%Tag.add_theme_color_override("font_color", UIStyle.WARNING)
	%Title.add_theme_font_size_override("font_size", 26)
	%Title.add_theme_color_override("font_color", UIStyle.ACCENT)
	%Body.add_theme_font_size_override("normal_font_size", 15)
	%Body.add_theme_font_size_override("bold_font_size", 15)
	%Body.add_theme_color_override("default_color", UIStyle.TEXT)
	UIStyle.apply_button(%ContinueButton, UIStyle.SUCCESS, 16)
	%ContinueButton.pressed.connect(_on_continue)
	Glossary.connect_links(%Body)

	# Ícone grande do dispositivo apresentado (escondido quando não há).
	_icon = DeviceIcon.new()
	_icon.scale = Vector2(1.5, 1.5)
	%IconHolder.add_child(_icon)
	%IconHolder.resized.connect(func(): _icon.position = %IconHolder.size / 2.0)


## Mostra a janela e espera o jogador clicar no botão.
## device_type: tipo do JSON ("switch"...) para mostrar o ícone, ou "" para nenhum.
func present(tag: String, title: String, body: String, device_type := "", button_text := "Continuar") -> void:
	%Tag.text = tag
	%Tag.visible = tag != ""
	%Title.text = title
	%Body.text = Glossary.linkify(body)
	# Se o texto cita termos do glossário, avisa que dá para clicar neles.
	if "[g=" in body:
		var hint := "Clique nos termos marcados com o livro para saber mais no Glossário."
		if not Glossary.ENABLED:
			hint = "Os termos marcados com o livro serão explicados no Glossário (em breve)."
		%Body.append_text("\n\n[font_size=13][color=#%s][img=14]%s[/img] %s[/color][/font_size]" % [
			UIStyle.TEXT_DIM.to_html(false), Glossary.BOOK_ICON, hint])
	%IconHolder.visible = device_type != ""
	if device_type != "":
		_icon.shape = Device.type_from_name(device_type)
	%ContinueButton.text = button_text
	show()
	%ContinueButton.grab_focus()
	await closed


func _on_continue() -> void:
	hide()
	closed.emit()
