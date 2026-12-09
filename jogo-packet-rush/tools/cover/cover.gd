extends CoverArt
## Capa do Packet Rush (docs/capa.png): a mesma arte da tela de título
## (scenes/title/cover_art.gd), parada e com as etiquetas no lugar dos botões.
## Ferramenta separada do jogo. Para gerar a imagem, veja render_cover.gd.


func _init() -> void:
	show_tags = true
	animated = false
