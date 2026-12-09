extends SceneTree
## Gera a capa do jogo em PNG. Rode da pasta do projeto Godot:
##   godot --path . -s res://tools/cover/render_cover.gd
## A imagem vai para ../docs/capa.png (pasta docs do repositório), em 1920x1080.
## Para outro tamanho 16:9, passe a largura depois de "--":
##   godot --path . -s res://tools/cover/render_cover.gd -- 3840
## O desenho é feito num viewport fora da tela, então não depende do tamanho do monitor.

const OUTPUT := "res://../docs/capa.png"
const DEFAULT_WIDTH := 1920


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var width := DEFAULT_WIDTH
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			width = arg.to_int()
	var out_size := Vector2i(width, roundi(width * 9.0 / 16.0))

	var viewport := SubViewport.new()
	viewport.size = out_size
	# A capa é desenhada em 1280x720 e escalada para o tamanho pedido, sem perder nitidez.
	viewport.size_2d_override = Vector2i(1280, 720)
	viewport.size_2d_override_stretch = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	root.add_child(viewport)
	var cover: Control = load("res://tools/cover/cover.tscn").instantiate()
	viewport.add_child(cover)
	cover.size = Vector2(1280, 720)

	# Espera alguns quadros para as fontes e os ícones serem desenhados.
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUTPUT)
	var err := image.save_png(path)
	if err == OK:
		print("Capa salva em %s (%dx%d)" % [path, image.get_width(), image.get_height()])
	else:
		print("Erro %d ao salvar %s" % [err, path])
	quit()
