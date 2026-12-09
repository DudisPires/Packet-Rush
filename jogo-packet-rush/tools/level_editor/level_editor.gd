extends Control
## Editor de fases do Packet Rush. É uma ferramenta separada do jogo: não é aberta
## pelo menu e não deve ir no jogo exportado. Para abrir:
##   godot --path jogo-packet-rush res://tools/level_editor/level_editor.tscn
##
## Edita o JSON da fase (formato em scripts/level_loader.gd). Os preços padrão vêm de
## levels/catalogo.json e só mudam editando aquele arquivo; aqui só se definem preços
## específicos da fase. Os efeitos especiais e seus parâmetros vêm de EffectRegistry.

const LEVELS_DIR := "res://levels/"
const NOT_LEVELS := ["catalogo.json", "textos.json", "glossario.json", "fases.json"]
const INT_FIELDS := ["orcamento", "custo_ideal", "custo_bom", "latencia_maxima", "perdas_permitidas", "latencia_cabo", "quantidade_pacotes", "servidores_minimos"]
## Tipos que o criador posiciona no mapa (servidores são comprados pelo jogador).
const PLACEABLE_TYPES := ["computador", "servidor", "switch", "roteador"]
## Ordem das chaves ao salvar (chaves desconhecidas são mantidas no fim).
const KEY_ORDER := ["nome", "objetivo", "conceitos", "conceito", "introduz", "desbloqueados", "dica",
	"orcamento", "custo_ideal", "custo_bom", "loja", "precos", "efeitos",
	"quantidade_pacotes", "servidores_minimos", "latencia_maxima", "perdas_permitidas", "latencia_cabo",
	"trafego", "tamanho", "distancias_grandes", "metros_por_quadrado", "obstaculos", "dispositivos"]
const TYPE_LABELS := { "computador": "Computador", "servidor": "Servidor", "switch": "Switch", "roteador": "Roteador", "parede": "Parede", "bloco": "Bloco" }
const ID_PREFIX := { "computador": "pc", "servidor": "srv", "switch": "sw", "roteador": "rt" }
const NAME_PREFIX := { "computador": "PC", "servidor": "Servidor", "switch": "Switch", "roteador": "Roteador" }
const IP_BASE := { "computador": 10, "servidor": 100, "switch": 2, "roteador": 1 }
const MAX_PACKETS := 500
## Tamanho aproximado que cabe nas 4 linhas do card Objetivo do jogo.
const OBJECTIVE_SOFT_LIMIT := 140
const DEFAULT_PORTS := { "computador": 1, "servidor": 1, "switch": 5, "roteador": 4 }

var data := {}
var _current_path := ""
var _dirty := false
var _pending_action := Callable()

var _title: Label
var _file_list: OptionButton
var _file_name: LineEdit
var _in_campaign: CheckBox
var _tabs: TabContainer
var _general_box: VBoxContainer
var _objective_box: VBoxContainer
var _packets_hint: Label
var _shop_box: VBoxContainer
var _effects_box: VBoxContainer
var _effect_picker: OptionButton
var _map: LevelEditorMap
var _place_buttons := {}
var _device_box: HBoxContainer
var _thickness_spin: SpinBox
var _snap_check: CheckBox
var _width_spin: SpinBox
var _height_spin: SpinBox
var _messages: RichTextLabel
var _confirm: ConfirmationDialog


func _ready() -> void:
	_build_ui()
	_refresh_file_list()
	_new_level()


# ---------------------------------------------------------------- interface

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.BG_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)

	# Barra de arquivo
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	root.add_child(bar)
	bar.add_child(_button("Menu", func(): _ask_discard(GameState.go_to_title)))
	_title = UIStyle.make_label("EDITOR DE FASES", 18, UIStyle.ACCENT)
	bar.add_child(_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	_file_list = OptionButton.new()
	_file_list.custom_minimum_size.x = 130
	bar.add_child(_file_list)
	bar.add_child(_button("Abrir", func(): _ask_discard(_open_selected)))
	bar.add_child(_button("Nova fase", func(): _ask_discard(_new_level)))
	bar.add_child(UIStyle.make_label("Arquivo:", 13, UIStyle.TEXT_DIM))
	_file_name = LineEdit.new()
	_file_name.custom_minimum_size.x = 130
	_file_name.placeholder_text = "fase_4.json"
	bar.add_child(_file_name)
	_in_campaign = CheckBox.new()
	_in_campaign.text = "Na campanha"
	_in_campaign.tooltip_text = "Inclui a fase em levels/fases.json (ordem das fases do jogo)."
	_in_campaign.toggled.connect(func(_on): _set_dirty())
	bar.add_child(_in_campaign)
	bar.add_child(_button("Validar", _validate_and_report))
	bar.add_child(_button("Salvar", _save, UIStyle.SUCCESS))
	bar.add_child(_button("Testar no jogo", _test_in_game, UIStyle.WARNING))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	_tabs = TabContainer.new()
	_tabs.custom_minimum_size.x = 470
	body.add_child(_tabs)
	_general_box = _add_tab("Geral")
	_objective_box = _add_tab("Objetivo")
	_shop_box = _add_tab("Loja e preços")
	_effects_box = _add_tab("Efeitos")

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	body.add_child(right)

	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 4)
	right.add_child(tools)
	tools.add_child(UIStyle.make_label("Colocar:", 13, UIStyle.TEXT_DIM))
	for type in PLACEABLE_TYPES + [LevelEditorMap.WALL_TOOL, LevelEditorMap.BLOCK_TOOL]:
		var b := Button.new()
		b.text = TYPE_LABELS[type]
		b.toggle_mode = true
		b.toggled.connect(_on_place_toggled.bind(type))
		_place_buttons[type] = b
		tools.add_child(b)
	_place_buttons[LevelEditorMap.WALL_TOOL].tooltip_text = "Arraste de um ponto a outro para desenhar uma parede (fina ou grossa, conforme a Espessura). Pode ser diagonal; deixe vãos para as portas."
	_place_buttons[LevelEditorMap.BLOCK_TOOL].tooltip_text = "Arraste de um canto ao outro para desenhar um bloco retangular maciço."
	var size_spacer := Control.new()
	size_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(size_spacer)
	tools.add_child(UIStyle.make_label("Tamanho:", 13, UIStyle.TEXT_DIM))
	_width_spin = SpinBox.new()
	_width_spin.min_value = MapGeometry.MIN_SIZE.x
	_width_spin.max_value = MapGeometry.MAX_SIZE.x
	_width_spin.tooltip_text = "Largura da área jogável, em células (1 célula = 1 m)."
	_width_spin.value_changed.connect(func(v): _set_map_size(Vector2i(int(v), data.tamanho[1])))
	tools.add_child(_width_spin)
	tools.add_child(UIStyle.make_label("x", 13, UIStyle.TEXT_DIM))
	_height_spin = SpinBox.new()
	_height_spin.min_value = MapGeometry.MIN_SIZE.y
	_height_spin.max_value = MapGeometry.MAX_SIZE.y
	_height_spin.tooltip_text = "Altura da área jogável, em células (1 célula = 1 m)."
	_height_spin.value_changed.connect(func(v): _set_map_size(Vector2i(data.tamanho[0], int(v))))
	tools.add_child(_height_spin)
	var fit_button := _button("Ajustar", func(): _map.reset_view())
	fit_button.tooltip_text = "Volta o zoom para mostrar o mapa inteiro."
	tools.add_child(fit_button)

	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 6)
	right.add_child(options)
	options.add_child(UIStyle.make_label("Espessura da parede (m):", 12, UIStyle.TEXT_DIM))
	_thickness_spin = SpinBox.new()
	_thickness_spin.min_value = MapGeometry.MIN_WALL_THICKNESS_M
	_thickness_spin.max_value = MapGeometry.MAX_WALL_THICKNESS_M
	_thickness_spin.step = 0.1
	_thickness_spin.value = MapGeometry.DEFAULT_WALL_THICKNESS_M
	_thickness_spin.tooltip_text = "Espessura das paredes novas (e da parede selecionada). 0,1 m = fina, 1 m ou mais = grossa."
	_thickness_spin.value_changed.connect(_on_thickness_changed)
	options.add_child(_thickness_spin)
	_snap_check = CheckBox.new()
	_snap_check.text = "Encaixar no grid"
	_snap_check.button_pressed = true
	_snap_check.tooltip_text = "Ligado: dispositivos e paredes caem nas interseções do grid.\nDesligado: posição livre (passos de 0,1 m), para plantas como salas e corredores."
	_snap_check.toggled.connect(func(on): _map.snap_enabled = on; _map.queue_redraw())
	options.add_child(_snap_check)
	options.add_child(UIStyle.make_label("· clique: seleciona · direito: remove · roda: zoom · botão do meio: mover", 11, UIStyle.TEXT_DIM))

	var map_frame := PanelContainer.new()
	map_frame.add_theme_stylebox_override("panel", UIStyle.panel_style(UIStyle.BG_DARK))
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_stretch_ratio = 2.5
	right.add_child(map_frame)
	_map = LevelEditorMap.new()
	map_frame.add_child(_map)
	_map.obstacle_added.connect(_on_obstacle_added)
	_map.obstacle_removed.connect(func(i):
		data.obstaculos.remove_at(i)
		_set_dirty()
		_refresh_map())
	_map.device_added.connect(_on_device_added)
	_map.device_moved.connect(func(_i, _c): _set_dirty(); _rebuild_device_panel())
	_map.device_removed.connect(_remove_device)
	_map.selection_changed.connect(func(_i): _rebuild_device_panel())
	_map.obstacle_selected.connect(func(_i): _rebuild_device_panel())
	_map.message.connect(func(t): _msg(t, UIStyle.WARNING))

	_device_box = HBoxContainer.new()
	_device_box.add_theme_constant_override("separation", 6)
	_device_box.custom_minimum_size.y = 34
	right.add_child(_device_box)

	_messages = RichTextLabel.new()
	_messages.bbcode_enabled = true
	_messages.scroll_following = true
	_messages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_messages.add_theme_font_size_override("normal_font_size", 12)
	_messages.add_theme_stylebox_override("normal", UIStyle.panel_style(UIStyle.BG_DARK))
	right.add_child(_messages)

	_confirm = ConfirmationDialog.new()
	_confirm.title = "Alterações não salvas"
	_confirm.dialog_text = "A fase atual tem alterações não salvas. Descartar?"
	_confirm.ok_button_text = "Descartar"
	_confirm.cancel_button_text = "Voltar"
	_confirm.confirmed.connect(func(): _pending_action.call())
	add_child(_confirm)


func _add_tab(tab_name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	return box


func _button(text: String, on_pressed: Callable, color := UIStyle.ACCENT_SOFT) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_pressed)
	UIStyle.apply_button(b, color, 13)
	return b


func _section(box: Control, text: String) -> void:
	var label := UIStyle.make_label(text.to_upper(), 13, UIStyle.ACCENT)
	box.add_child(label)


func _grid(box: Control, columns := 2) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	return grid


func _field(grid: Control, label: String, control: Control, tooltip := "") -> Control:
	var l := UIStyle.make_label(label, 13, UIStyle.TEXT_DIM)
	l.tooltip_text = tooltip
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.tooltip_text = tooltip
	grid.add_child(control)
	return control


func _spin(value: float, min_value: float, max_value: float, step: float, on_change: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = min_value
	s.max_value = max_value
	s.step = step
	s.value = value
	s.value_changed.connect(func(v): on_change.call(v); _set_dirty())
	return s


func _line(text: String, on_change: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.text_changed.connect(func(t): on_change.call(t); _set_dirty())
	return e


func _text(text: String, on_change: Callable, height := 60) -> TextEdit:
	var e := TextEdit.new()
	e.text = text
	e.custom_minimum_size.y = height
	e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	e.text_changed.connect(func(): on_change.call(e.text); _set_dirty())
	return e


func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _msg(text: String, color := UIStyle.TEXT) -> void:
	_messages.append_text("[color=#%s]%s[/color]\n" % [color.to_html(false), text])


func _set_dirty(value := true) -> void:
	_dirty = value
	# O nome do arquivo já aparece no campo "Arquivo"; aqui só o aviso de não salvo.
	_title.text = "EDITOR DE FASES%s" % (" *" if _dirty else "")
	_title.tooltip_text = "Alterações não salvas" if _dirty else ""


# ---------------------------------------------------------------- abas

func _rebuild_all() -> void:
	_build_general()
	_build_objective()
	_build_shop()
	_build_effects()
	_map.selected = -1
	_refresh_map()
	_map.reset_view()
	_rebuild_device_panel()


func _build_general() -> void:
	_clear(_general_box)
	_section(_general_box, "Textos da fase")
	var grid := _grid(_general_box)
	_field(grid, "Nome", _line(data.nome, func(t): data.nome = t))
	_field(grid, "Objetivo", _text(data.objetivo, func(t): data.objetivo = t, 56),
		"Aparece no card Objetivo durante a fase.")
	_field(grid, "Dica", _text(data.dica, func(t): data.dica = t, 48),
		"Aparece no Painel de Controle quando a fase começa.")
	_field(grid, "Conceitos", _text("\n".join(data.conceitos), func(t): data.conceitos = Array(t.split("\n", false)), 60),
		"Um por linha. Aceita links do glossário: [g=switch]Switch[/g]")

	_section(_general_box, "Janela de conceito (antes da fase)")
	var grid2 := _grid(_general_box)
	_field(grid2, "Título", _line(data.conceito.get("titulo", ""), func(t): data.conceito.titulo = t))
	_field(grid2, "Texto", _text(data.conceito.get("texto", ""), func(t): data.conceito.texto = t, 110),
		"Aceita BBCode ([b]negrito[/b]) e links do glossário.")

	_section(_general_box, "Dispositivos apresentados")
	_general_box.add_child(UIStyle.make_label(
		"Mostra uma janela explicando o dispositivo no início da fase e o libera na Loja.", 11, UIStyle.TEXT_DIM))
	var presented_row := HBoxContainer.new()
	_general_box.add_child(presented_row)
	_section(_general_box, "Dispositivos desbloqueados")
	_general_box.add_child(UIStyle.make_label(
		"Já liberados na Loja desde o início, sem janela (o jogador já conhece). O que não\nestiver apresentado nem desbloqueado aparece na Loja como \"Em breve\".", 11, UIStyle.TEXT_DIM))
	var unlocked_row := HBoxContainer.new()
	_general_box.add_child(unlocked_row)

	var unlocked_boxes := {}
	for type in LevelLoader.VALID_TYPES:
		var u := CheckBox.new()
		u.text = TYPE_LABELS[type]
		u.toggled.connect(func(on):
			if on and type not in data.desbloqueados:
				data.desbloqueados.append(type)
				_put_type_on_sale(type)
			elif not on:
				data.desbloqueados.erase(type)
			_set_dirty())
		unlocked_row.add_child(u)
		unlocked_boxes[type] = u
	for type in LevelLoader.VALID_TYPES:
		var c := CheckBox.new()
		c.text = TYPE_LABELS[type]
		c.button_pressed = type in data.introduz
		c.toggled.connect(func(on):
			if on and type not in data.introduz:
				data.introduz.append(type)
				_put_type_on_sale(type)
			elif not on:
				data.introduz.erase(type)
			_sync_unlocked_box(unlocked_boxes[type], type)
			_set_dirty())
		presented_row.add_child(c)
		_sync_unlocked_box(unlocked_boxes[type], type)


## Ao liberar um tipo numa fase com lista de venda, os itens dele entram na venda
## (com a lista vazia, tudo que estiver liberado já fica à venda).
func _put_type_on_sale(type: String) -> void:
	if _device_shop_empty():
		return
	var added := []
	for item in Catalog.items():
		if item.tipo == type and item.id not in data.loja:
			data.loja.append(item.id)
			added.append(item.id)
	if not added.is_empty():
		data.loja.sort_custom(func(a, b): return _catalog_index(a) < _catalog_index(b))
		_msg("Coloquei à venda: %s (aba Loja e preços)." % ", ".join(added), UIStyle.TEXT_DIM)
		_build_shop()


## Algum item deste tipo fica à venda no jogo (lista vazia = todos)?
func _type_on_sale(type: String) -> bool:
	return Catalog.items().any(func(item): return item.tipo == type and (_device_shop_empty() or item.id in data.loja))


## A lista de venda não tem nenhum equipamento (só a fibra, ou nada): vende todos.
func _device_shop_empty() -> bool:
	return data.loja.all(func(id): return id == Catalog.CABLE_FIBER_SHOP_ID)


## Um tipo apresentado já fica liberado: a caixa "desbloqueado" aparece marcada e travada.
func _sync_unlocked_box(box: CheckBox, type: String) -> void:
	var presented: bool = type in data.introduz
	box.disabled = presented
	box.set_pressed_no_signal(presented or type in data.desbloqueados)
	box.tooltip_text = "Já liberado porque é apresentado nesta fase." if presented else ""


func _build_objective() -> void:
	_clear(_objective_box)
	_section(_objective_box, "Orçamento e estrelas")
	var grid := _grid(_objective_box)
	_field(grid, "Orçamento (R$)", _spin(data.orcamento, 0, 1000000, 10, func(v): data.orcamento = int(v)),
		"Dinheiro que o jogador tem para comprar equipamentos e cabos.")
	_field(grid, "3 estrelas: gasto até", _spin(data.custo_ideal, 0, 1000000, 10, func(v): data.custo_ideal = int(v)),
		"Monte a solução mais barata no jogo para achar este valor.")
	var good_row := HBoxContainer.new()
	var auto := CheckBox.new()
	auto.text = "automático (+25%)"
	auto.button_pressed = not data.has("custo_bom")
	var good_spin := _spin(data.get("custo_bom", ceili(data.custo_ideal * 1.25)), 0, 1000000, 10, func(v): data.custo_bom = int(v))
	good_spin.editable = data.has("custo_bom")
	auto.toggled.connect(func(on):
		good_spin.editable = not on
		if on:
			data.erase("custo_bom")
		else:
			data.custo_bom = int(good_spin.value)
		_set_dirty())
	good_row.add_child(good_spin)
	good_row.add_child(auto)
	_field(grid, "2 estrelas: gasto até", good_row)

	_section(_objective_box, "Regras da transmissão")
	var grid2 := _grid(_objective_box)
	_field(grid2, "Latência máxima (ms)", _spin(data.latencia_maxima, 1, 10000, 1, func(v): data.latencia_maxima = int(v)))
	_field(grid2, "Máximo de pacotes perdidos", _spin(data.perdas_permitidas, 0, MAX_PACKETS, 1, func(v): data.perdas_permitidas = int(v)),
		"Quantos pacotes podem se perder e ainda assim vencer. Útil para fases com efeitos (ex.: DDoS).")
	_field(grid2, "Latência por cabo (ms)", _spin(data.latencia_cabo, 0, 1000, 1, func(v): data.latencia_cabo = int(v)))

	_section(_objective_box, "Escala do mapa")
	var scale_grid := _grid(_objective_box)
	var big := CheckBox.new()
	big.text = "Distâncias grandes"
	big.button_pressed = data.get("distancias_grandes", false)
	var meters_spin := _spin(data.get("metros_por_quadrado", LevelData.BIG_DISTANCE_METERS), 1, 1000, 1, func(v):
		if data.get("distancias_grandes", false):
			data.metros_por_quadrado = int(v)
			_refresh_map())
	meters_spin.editable = big.button_pressed
	big.toggled.connect(func(on):
		meters_spin.editable = on
		if on:
			data.distancias_grandes = true
			data.metros_por_quadrado = int(meters_spin.value)
		else:
			data.erase("distancias_grandes")
			data.erase("metros_por_quadrado")
		_set_dirty()
		_refresh_map())
	_field(scale_grid, "Mapa", big, "Cada quadrado vale mais metros e os equipamentos aparecem menores, para redes maiores (bairro, cidade). O jogador pode dar zoom.")
	_field(scale_grid, "Metros por quadrado", meters_spin, "Quantos metros cada quadrado do grid vale nesta fase (afeta o preço dos cabos e o alcance do Wi-Fi).")

	_section(_objective_box, "Pacotes")
	var grid3 := _grid(_objective_box)
	_field(grid3, "Pacotes por transmissão", _spin(data.quantidade_pacotes, 1, MAX_PACKETS, 1, func(v):
		data.quantidade_pacotes = int(v)
		_update_packets_hint()),
		"Quanto mais pacotes, mais pares diferentes aparecem e mais a rede é testada.")
	var traffic := CheckBox.new()
	traffic.text = "Só cliente-servidor"
	traffic.button_pressed = data.get("trafego", "") == "servidores"
	traffic.toggled.connect(func(on):
		if on:
			data.trafego = "servidores"
		else:
			data.erase("trafego")
		_set_dirty())
	_field(grid3, "Tráfego", traffic, "Marcado: os computadores só trocam pacotes com servidores (ex.: jogadores e o servidor do jogo). Desmarcado: computadores também falam entre si.")
	_field(grid3, "Servidores obrigatórios", _spin(data.servidores_minimos, 0, 20, 1, func(v):
		data.servidores_minimos = int(v)
		_update_packets_hint()),
		"Quantos servidores precisam estar na rede, contando os fixos que você colocou no mapa. Se forem mais que os fixos, o jogador compra o resto (ponha o Servidor à venda).")
	var info := UIStyle.make_label(
		"Origem e destino de cada pacote são sorteados a cada transmissão (PC → PC, PC → servidor, servidor → PC) e o jogador não sabe quais serão. Cada computador e servidor envia pelo menos 1 pacote. Servidores podem ser fixos (Colocar > Servidor) ou comprados pelo jogador.", 11, UIStyle.TEXT_DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_box.add_child(info)
	_packets_hint = UIStyle.make_label("", 12, UIStyle.WARNING)
	_objective_box.add_child(_packets_hint)
	_update_packets_hint()


## Mostra o mínimo de pacotes (um por computador/servidor do mapa).
func _update_packets_hint() -> void:
	if _packets_hint == null:
		return
	var fixed_servers: int = data.dispositivos.filter(func(d): return d.tipo == "servidor").size()
	var senders: int = data.dispositivos.filter(func(d): return d.tipo == "computador").size() + maxi(fixed_servers, data.servidores_minimos)
	var ok: bool = data.quantidade_pacotes >= senders
	_packets_hint.text = "Mínimo: %d (computadores + servidores)%s" % [senders, "" if ok else ". A quantidade atual está abaixo!"]
	_packets_hint.add_theme_color_override("font_color", UIStyle.TEXT_DIM if ok else UIStyle.DANGER)


## OptionButton com os dispositivos do mapa (filtrados por tipo).
func _device_picker(current: String, type_filter: String, allow_random: bool, on_change: Callable) -> OptionButton:
	var o := OptionButton.new()
	var ids: Array = []
	if allow_random:
		o.add_item("(aleatório)")
		ids.append("")
	for d in data.dispositivos:
		if type_filter == "" or d.tipo == type_filter:
			o.add_item("%s (%s)" % [d.nome, d.id])
			ids.append(d.id)
	if current not in ids:
		o.add_item("(escolha)" if current == "" else "%s (não existe)" % current)
		ids.append(current)
	o.select(ids.find(current))
	o.item_selected.connect(func(idx): on_change.call(ids[idx]); _set_dirty())
	return o


func _build_shop() -> void:
	_clear(_shop_box)
	_section(_shop_box, "Itens à venda e preços desta fase")
	_shop_box.add_child(UIStyle.make_label(
		"Nenhum marcado = tudo que estiver apresentado ou desbloqueado\n(aba Geral) fica à venda. Marque só alguns para limitar.\nO preço padrão vem de levels/catalogo.json e só muda lá;\nmarque \"Preço da fase\" para usar outro valor só nesta fase.", 11, UIStyle.TEXT_DIM))
	var grid := _grid(_shop_box, 4)
	for header in ["À venda", "Padrão", "Preço da fase", ""]:
		grid.add_child(UIStyle.make_label(header, 12, UIStyle.ACCENT))
	for item in Catalog.items():
		var sale := CheckBox.new()
		var extra := ""
		if item.has("portas"):
			extra = " · %d portas" % int(item.portas)
		sale.text = "%s %s" % [item.nome, item.detalhe]
		sale.tooltip_text = "%s%s" % [item.id, extra]
		sale.button_pressed = item.id in data.loja
		sale.toggled.connect(func(on):
			if on and item.id not in data.loja:
				data.loja.append(item.id)
				data.loja.sort_custom(func(a, b): return _catalog_index(a) < _catalog_index(b))
			elif not on:
				data.loja.erase(item.id)
			_set_dirty())
		grid.add_child(sale)
		_add_price_cells(grid, item.id, int(item.preco))
	grid.add_child(UIStyle.make_label("Cabo Ethernet (/m)", 13))
	_add_price_cells(grid, Catalog.CABLE_PRICE_KEY, Catalog.cable_price_per_meter())
	# Fibra óptica: mais cara por metro, mas os pacotes passam mais rápido.
	var fiber := CheckBox.new()
	fiber.text = "Fibra óptica (/m)"
	fiber.tooltip_text = "Tem custo inicial por cabo, metro mais barato, e o pacote leva só %d%% do atraso do cabo Ethernet." % roundi(Catalog.fiber_latency_factor() * 100)
	fiber.button_pressed = Catalog.CABLE_FIBER_SHOP_ID in data.loja
	fiber.toggled.connect(func(on):
		if on and Catalog.CABLE_FIBER_SHOP_ID not in data.loja:
			data.loja.append(Catalog.CABLE_FIBER_SHOP_ID)
		elif not on:
			data.loja.erase(Catalog.CABLE_FIBER_SHOP_ID)
		_set_dirty())
	grid.add_child(fiber)
	_add_price_cells(grid, Catalog.CABLE_FIBER_PRICE_KEY, Catalog.fiber_price_per_meter())
	var fiber_initial := UIStyle.make_label("Fibra: custo por cabo", 13)
	fiber_initial.tooltip_text = "Valor fixo cobrado em cada cabo de fibra (instalação), além dos metros."
	fiber_initial.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_child(fiber_initial)
	_add_price_cells(grid, Catalog.CABLE_FIBER_INITIAL_KEY, Catalog.fiber_initial_price())
	var wall_label := UIStyle.make_label("Cabo em parede (+/m)", 13)
	wall_label.tooltip_text = "Cobrado a mais por metro de cabo que atravessa ou corre por dentro de uma parede (no mínimo 1 m por travessia)."
	wall_label.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_child(wall_label)
	_add_price_cells(grid, Catalog.CABLE_WALL_PRICE_KEY, Catalog.cable_wall_price_per_meter())


func _add_price_cells(grid: GridContainer, key: String, default_price: int) -> void:
	grid.add_child(UIStyle.make_label(Catalog.money(default_price), 13, UIStyle.TEXT_DIM))
	var custom := CheckBox.new()
	custom.button_pressed = data.precos.has(key)
	var spin := _spin(data.precos.get(key, default_price), 0, 1000000, 1, func(v):
		if data.precos.has(key):
			data.precos[key] = int(v))
	spin.editable = custom.button_pressed
	custom.toggled.connect(func(on):
		spin.editable = on
		if on:
			data.precos[key] = int(spin.value)
		else:
			data.precos.erase(key)
		_set_dirty())
	grid.add_child(custom)
	grid.add_child(spin)


func _catalog_index(id: String) -> int:
	var items := Catalog.items()
	for i in items.size():
		if items[i].id == id:
			return i
	return items.size()


func _build_effects() -> void:
	_clear(_effects_box)
	_section(_effects_box, "Efeitos especiais")
	_effects_box.add_child(UIStyle.make_label(
		"Eventos que atrapalham a rede. Ajuste os parâmetros para balancear a fase.", 11, UIStyle.TEXT_DIM))
	var add_row := HBoxContainer.new()
	_effect_picker = OptionButton.new()
	for id in EffectRegistry.ids():
		_effect_picker.add_item(EffectRegistry.create(id).get_display_name())
		_effect_picker.set_item_metadata(_effect_picker.item_count - 1, id)
	add_row.add_child(_effect_picker)
	add_row.add_child(_button("+ Adicionar efeito", func():
		var id: String = _effect_picker.get_item_metadata(_effect_picker.selected)
		data.efeitos.append({ "tipo": id, "parametros": EffectRegistry.create(id).params })
		_set_dirty()
		_build_effects()))
	_effects_box.add_child(add_row)

	for i in data.efeitos.size():
		var e: Dictionary = data.efeitos[i]
		var effect := EffectRegistry.create(e.tipo, e.parametros)
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UIStyle.panel_style())
		var box := VBoxContainer.new()
		panel.add_child(box)
		var header := HBoxContainer.new()
		box.add_child(header)
		if effect == null:
			header.add_child(UIStyle.make_label("Efeito desconhecido: %s" % e.tipo, 14, UIStyle.DANGER))
		else:
			var name_label := UIStyle.make_label(effect.get_display_name(), 15, UIStyle.WARNING)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			header.add_child(name_label)
		header.add_child(_button("Remover", func(): data.efeitos.remove_at(i); _set_dirty(); _build_effects()))
		if effect != null:
			var desc := UIStyle.make_label(effect.get_description(), 11, UIStyle.TEXT_DIM)
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(desc)
			var grid := _grid(box)
			e.parametros = effect.params
			for def in effect.get_param_defs():
				_field(grid, def.rotulo, _param_control(def, e.parametros), def.get("ajuda", ""))
		_effects_box.add_child(panel)


## Cria o campo de um parâmetro de efeito a partir da sua definição.
func _param_control(def: Dictionary, values: Dictionary) -> Control:
	var key: String = def.chave
	match def.tipo:
		"int", "float":
			var step: float = def.get("passo", 1 if def.tipo == "int" else 0.1)
			return _spin(values[key], def.get("min", -1000000), def.get("max", 1000000), step,
				func(v): values[key] = int(v) if def.tipo == "int" else float(v))
		"bool":
			var c := CheckBox.new()
			c.button_pressed = values[key]
			c.toggled.connect(func(on): values[key] = on; _set_dirty())
			return c
		"dispositivo":
			return _device_picker(values[key], def.get("filtro_tipo", ""), true, func(id): values[key] = id)
		_:
			return _line(str(values[key]), func(t): values[key] = t)


# ---------------------------------------------------------------- mapa e dispositivos

## Metros por quadrado da fase em edição.
func _meters_per_cell() -> float:
	if data.get("distancias_grandes", false):
		return float(data.get("metros_por_quadrado", LevelData.BIG_DISTANCE_METERS))
	return Catalog.meters_per_cell()


func _refresh_map() -> void:
	_map.meters_per_cell = _meters_per_cell()
	_map.device_scale = LevelData.BIG_DEVICE_SCALE if data.get("distancias_grandes", false) else 1.0
	_map.set_level(data.dispositivos, data.obstaculos, Vector2i(data.tamanho[0], data.tamanho[1]))
	_width_spin.set_value_no_signal(data.tamanho[0])
	_height_spin.set_value_no_signal(data.tamanho[1])


func _set_map_size(new_size: Vector2i) -> void:
	data.tamanho = [new_size.x, new_size.y]
	_set_dirty()
	_refresh_map()
	var outside: Array = data.dispositivos.filter(func(d): return not MapGeometry.in_bounds(LevelEditorMap.pos_of(d), new_size))
	if not outside.is_empty():
		_msg("%d dispositivo(s) ficaram fora do mapa (contorno vermelho): mova ou remova." % outside.size(), UIStyle.WARNING)


func _on_obstacle_added(obstacle: Dictionary) -> void:
	var geom := LevelEditorMap.geometry_obstacles([obstacle])
	for d in data.dispositivos:
		if MapGeometry.obstacle_at(LevelEditorMap.pos_of(d), geom) != null:
			_msg("A parede ficaria em cima (ou colada) de %s. Mova o dispositivo ou desenhe a parede em outro lugar." % d.nome, UIStyle.WARNING)
			return
	data.obstaculos.append(obstacle)
	_set_dirty()
	_refresh_map()


## Muda a espessura das paredes novas e, se houver, da parede selecionada.
func _on_thickness_changed(value: float) -> void:
	_map.wall_thickness_m = snappedf(value, 0.1)
	var i := _map.selected_obstacle
	if i >= 0 and i < data.obstaculos.size() and data.obstaculos[i].has("espessura"):
		data.obstaculos[i].espessura = snappedf(value, 0.1)
		_set_dirty()
		_refresh_map()


func _on_place_toggled(on: bool, type: String) -> void:
	if on:
		for other in _place_buttons:
			if other != type:
				_place_buttons[other].set_pressed_no_signal(false)
		_map.place_type = type
	elif _map.place_type == type:
		_map.place_type = ""


func _on_device_added(type: String, pos: Vector2) -> void:
	var n := 1
	while _device_index(ID_PREFIX[type] + str(n)) >= 0:
		n += 1
	var device := {
		"id": ID_PREFIX[type] + str(n),
		"tipo": type,
		"nome": "%s %d" % [NAME_PREFIX[type], n],
		"ip": _free_ip(IP_BASE[type]),
		"posicao": [LevelEditorMap.json_number(pos.x), LevelEditorMap.json_number(pos.y)],
	}
	if type == "roteador":
		device.alcance = 6
	data.dispositivos.append(device)
	_set_dirty()
	_map.selected = data.dispositivos.size() - 1
	_refresh_after_devices_change()


func _remove_device(index: int) -> void:
	var id: String = data.dispositivos[index].id
	data.dispositivos.remove_at(index)
	_clear_effect_references(id, "")
	_map.selected = -1
	_set_dirty()
	_refresh_after_devices_change()


func _refresh_after_devices_change() -> void:
	_refresh_map()
	_update_packets_hint()
	_build_effects()
	_rebuild_device_panel()


func _device_index(id: String) -> int:
	for i in data.dispositivos.size():
		if data.dispositivos[i].id == id:
			return i
	return -1


func _free_ip(start: int) -> String:
	var used: Array = data.dispositivos.map(func(d): return d.ip)
	for host in range(start, 255):
		var ip := "192.168.1.%d" % host
		if ip not in used:
			return ip
	return "192.168.1.254"


func _rebuild_device_panel() -> void:
	_clear(_device_box)
	var wall_index := _map.selected_obstacle
	if wall_index >= 0 and wall_index < data.obstaculos.size():
		_build_obstacle_panel(wall_index)
		return
	var index := _map.selected
	if index < 0 or index >= data.dispositivos.size():
		_device_box.add_child(UIStyle.make_label("Escolha uma ferramenta em \"Colocar\" e clique no mapa, ou clique num dispositivo/parede para editar.", 12, UIStyle.TEXT_DIM))
		return
	var d: Dictionary = data.dispositivos[index]
	_device_box.add_child(UIStyle.make_label("%s em (%s, %s)" % [TYPE_LABELS[d.tipo], d.posicao[0], d.posicao[1]], 13, UIStyle.ACCENT))
	_device_box.add_child(UIStyle.make_label("ID", 12, UIStyle.TEXT_DIM))
	var id_edit := LineEdit.new()
	id_edit.text = d.id
	id_edit.custom_minimum_size.x = 70
	id_edit.tooltip_text = "Enter para confirmar. Pacotes e efeitos que usam este id são atualizados."
	id_edit.text_submitted.connect(func(t): _rename_device(index, t.strip_edges()))
	_device_box.add_child(id_edit)
	_device_box.add_child(UIStyle.make_label("Nome", 12, UIStyle.TEXT_DIM))
	var name_edit := _line(d.nome, func(t): d.nome = t; _map.queue_redraw())
	name_edit.custom_minimum_size.x = 100
	_device_box.add_child(name_edit)
	_device_box.add_child(UIStyle.make_label("IP", 12, UIStyle.TEXT_DIM))
	var ip_edit := _line(d.ip, func(t): d.ip = t.strip_edges())
	ip_edit.custom_minimum_size.x = 110
	_device_box.add_child(ip_edit)
	_device_box.add_child(UIStyle.make_label("Portas", 12, UIStyle.TEXT_DIM))
	var ports := _spin(d.get("portas", DEFAULT_PORTS[d.tipo]), 1, 48, 1, func(v):
		if int(v) == DEFAULT_PORTS[d.tipo]:
			d.erase("portas")
		else:
			d.portas = int(v))
	_device_box.add_child(ports)
	if d.tipo == "roteador":
		_device_box.add_child(UIStyle.make_label("Wi-Fi (m)", 12, UIStyle.TEXT_DIM))
		_device_box.add_child(_spin(d.get("alcance", 0), 0, 30, 1, func(v): d.alcance = int(v); _map.queue_redraw()))
	_device_box.add_child(_button("Remover", func(): _remove_device(index)))


## Painel da parede/bloco selecionado: tamanho, espessura e remover.
func _build_obstacle_panel(index: int) -> void:
	var o: Dictionary = data.obstaculos[index]
	if o.has("de"):
		var length := Vector2(float(o.de[0]), float(o.de[1])).distance_to(Vector2(float(o.ate[0]), float(o.ate[1]))) * _meters_per_cell()
		_device_box.add_child(UIStyle.make_label("Parede de (%s, %s) a (%s, %s), %.1f m" % [o.de[0], o.de[1], o.ate[0], o.ate[1], length], 13, UIStyle.ACCENT))
		_device_box.add_child(UIStyle.make_label("Espessura (m)", 12, UIStyle.TEXT_DIM))
		_device_box.add_child(_spin(float(o.espessura), MapGeometry.MIN_WALL_THICKNESS_M, MapGeometry.MAX_WALL_THICKNESS_M, 0.1, func(v):
			o.espessura = snappedf(v, 0.1)
			_map.queue_redraw()
			_refresh_map()))
	else:
		_device_box.add_child(UIStyle.make_label("Bloco em (%s, %s), %s x %s" % [o.posicao[0], o.posicao[1], o.tamanho[0], o.tamanho[1]], 13, UIStyle.ACCENT))
	_device_box.add_child(_button("Remover", func():
		data.obstaculos.remove_at(index)
		_map.selected_obstacle = -1
		_set_dirty()
		_refresh_map()
		_rebuild_device_panel()))


func _rename_device(index: int, new_id: String) -> void:
	var old_id: String = data.dispositivos[index].id
	if new_id == old_id:
		return
	if not RegEx.create_from_string("^[a-z0-9_]+$").search(new_id):
		_msg("ID inválido: use só letras minúsculas, números e _.", UIStyle.DANGER)
		_rebuild_device_panel()
		return
	if _device_index(new_id) >= 0:
		_msg("Já existe um dispositivo com o id '%s'." % new_id, UIStyle.DANGER)
		_rebuild_device_panel()
		return
	data.dispositivos[index].id = new_id
	_clear_effect_references(old_id, new_id)
	_set_dirty()
	_refresh_after_devices_change()


## Atualiza (ou limpa, se new_id == "") parâmetros de efeito que apontam para um dispositivo.
func _clear_effect_references(old_id: String, new_id: String) -> void:
	for e in data.efeitos:
		var effect := EffectRegistry.create(e.tipo, e.parametros)
		if effect == null:
			continue
		for def in effect.get_param_defs():
			if def.tipo == "dispositivo" and e.parametros.get(def.chave) == old_id:
				e.parametros[def.chave] = new_id


# ---------------------------------------------------------------- arquivos

func _level_files() -> Array[String]:
	var files: Array[String] = []
	for f in DirAccess.get_files_at(LEVELS_DIR):
		if f.ends_with(".json") and f not in NOT_LEVELS:
			files.append(f)
	files.sort()
	return files


func _refresh_file_list() -> void:
	_file_list.clear()
	for f in _level_files():
		_file_list.add_item(f)


func _ask_discard(action: Callable) -> void:
	if not _dirty:
		action.call()
		return
	_pending_action = action
	_confirm.popup_centered()


func _new_level() -> void:
	data = {
		"nome": "Nova fase", "objetivo": "", "conceitos": [], "conceito": { "titulo": "", "texto": "" },
		"introduz": [], "desbloqueados": [], "dica": "", "orcamento": 500, "custo_ideal": 300, "loja": [], "precos": {},
		"efeitos": [], "latencia_maxima": 100, "perdas_permitidas": 0, "latencia_cabo": 10,
		"quantidade_pacotes": LevelLoader.DEFAULT_PACKET_COUNT, "servidores_minimos": 0,
		"tamanho": [MapGeometry.DEFAULT_SIZE.x, MapGeometry.DEFAULT_SIZE.y], "obstaculos": [], "dispositivos": [],
	}
	_current_path = ""
	var n := 1
	while FileAccess.file_exists(LEVELS_DIR + "fase_%d.json" % n):
		n += 1
	_file_name.text = "fase_%d.json" % n
	_in_campaign.set_pressed_no_signal(true)
	_rebuild_all()
	_set_dirty(false)
	_msg("Nova fase criada. Coloque computadores e paredes no mapa, ponha servidores à venda na Loja, defina os pacotes e salve.", UIStyle.TEXT_DIM)


func _open_selected() -> void:
	if _file_list.selected < 0:
		return
	open_level(LEVELS_DIR + _file_list.get_item_text(_file_list.selected))


func open_level(path: String) -> void:
	var errors: Array[String] = []
	var raw := LevelLoader.read_raw(path, errors)
	if not errors.is_empty():
		for e in errors:
			_msg(e, UIStyle.DANGER)
		return
	data = _normalize(raw, path)
	_current_path = path
	_file_name.text = path.get_file()
	_in_campaign.set_pressed_no_signal(path in GameState.load_campaign())
	_rebuild_all()
	_set_dirty(false)
	_msg("Aberta: %s" % path, UIStyle.SUCCESS)
	_validate_and_report()


## Converte números do JSON (sempre float) para int e garante todas as chaves.
func _normalize(raw: Dictionary, path: String) -> Dictionary:
	var d := raw.duplicate(true)
	for key in ["nome", "objetivo", "dica"]:
		d[key] = str(d.get(key, ""))
	d.conceitos = Array(d.get("conceitos", [])).map(func(c): return str(c))
	var concept: Dictionary = d.get("conceito", {})
	d.conceito = { "titulo": str(concept.get("titulo", "")), "texto": str(concept.get("texto", "")) }
	d.introduz = Array(d.get("introduz", [])).map(func(t): return str(t))
	if d.has("desbloqueados"):
		d.desbloqueados = Array(d.desbloqueados).map(func(t): return str(t))
	else:
		# Fase antiga: o que estava liberado era o que as fases anteriores apresentaram.
		# Grava isso explicitamente para o comportamento não mudar.
		var known := []
		for t in _types_known_before(path):
			if t not in known and t not in d.introduz:
				known.append(t)
		d.desbloqueados = known
		if not known.is_empty():
			_msg("Esta fase não tinha \"Dispositivos desbloqueados\": marquei os que as fases anteriores apresentaram (%s). Salve para gravar." % ", ".join(known), UIStyle.WARNING)
	d.loja = Array(d.get("loja", [])).map(func(t): return str(t))
	for key in INT_FIELDS:
		if d.has(key):
			d[key] = int(d[key])
	d.orcamento = d.get("orcamento", 500)
	d.custo_ideal = d.get("custo_ideal", d.orcamento)
	d.latencia_maxima = d.get("latencia_maxima", 100)
	d.perdas_permitidas = d.get("perdas_permitidas", 0)
	d.latencia_cabo = d.get("latencia_cabo", 10)
	var prices := {}
	for key in d.get("precos", {}):
		prices[key] = int(d.precos[key])
	d.precos = prices
	var size_raw: Array = d.get("tamanho", [MapGeometry.DEFAULT_SIZE.x, MapGeometry.DEFAULT_SIZE.y])
	d.tamanho = [int(size_raw[0]), int(size_raw[1])]
	var walls := []
	for o in d.get("obstaculos", []):
		if o.has("de") and o.has("ate"):
			walls.append({ "tipo": "parede", "de": [LevelEditorMap.json_number(float(o.de[0])), LevelEditorMap.json_number(float(o.de[1]))],
				"ate": [LevelEditorMap.json_number(float(o.ate[0])), LevelEditorMap.json_number(float(o.ate[1]))],
				"espessura": snappedf(float(o.get("espessura", MapGeometry.DEFAULT_WALL_THICKNESS_M)), 0.1) })
		elif o.has("posicao") and o.has("tamanho"):
			# Formato antigo ("parede" retangular) vira bloco.
			walls.append({ "tipo": "bloco", "posicao": [LevelEditorMap.json_number(float(o.posicao[0])), LevelEditorMap.json_number(float(o.posicao[1]))],
				"tamanho": [LevelEditorMap.json_number(float(o.tamanho[0])), LevelEditorMap.json_number(float(o.tamanho[1]))] })
	d.obstaculos = walls
	d.servidores_minimos = d.get("servidores_minimos", 0)
	if d.get("distancias_grandes", false):
		d.distancias_grandes = true
		d.metros_por_quadrado = LevelEditorMap.json_number(float(d.get("metros_por_quadrado", LevelData.BIG_DISTANCE_METERS)))
	else:
		d.erase("distancias_grandes")
		d.erase("metros_por_quadrado")
	var devices := []
	for dev in d.get("dispositivos", []):
		var p: Array = dev.get("posicao", [1, 1])
		dev.posicao = [LevelEditorMap.json_number(float(p[0])), LevelEditorMap.json_number(float(p[1]))]
		if dev.has("portas"):
			dev.portas = int(dev.portas)
		if dev.has("alcance"):
			dev.alcance = int(dev.alcance)
		dev.nome = str(dev.get("nome", dev.get("id", "")))
		devices.append(dev)
	d.dispositivos = devices
	if d.has("pacotes"):
		# Formato antigo (origem/destino fixos): vira só a quantidade.
		var old_total := 0
		for p in d.pacotes:
			old_total += int(p.get("quantidade", 1))
		d.erase("pacotes")
		d.quantidade_pacotes = maxi(old_total, LevelLoader.DEFAULT_PACKET_COUNT)
		_msg("Esta fase usava pacotes com origem e destino fixos. Agora eles são sorteados: defini %d pacotes por transmissão. Salve para gravar no formato novo." % d.quantidade_pacotes, UIStyle.WARNING)
	d.quantidade_pacotes = d.get("quantidade_pacotes", LevelLoader.DEFAULT_PACKET_COUNT)
	var effects := []
	for e in d.get("efeitos", []):
		var effect := EffectRegistry.create(str(e.get("tipo", "")), e.get("parametros", {}))
		effects.append({ "tipo": str(e.get("tipo", "")), "parametros": effect.params if effect else e.get("parametros", {}) })
	d.efeitos = effects
	return d


## Monta o dicionário que vai para o arquivo, na ordem de KEY_ORDER.
func _to_json_data() -> Dictionary:
	var out := {}
	for key in KEY_ORDER:
		if not data.has(key):
			continue
		if key in ["precos", "efeitos"] and data[key].is_empty():
			continue
		out[key] = data[key]
	for key in data:
		if key not in out and not (key in ["precos", "efeitos"] and data[key].is_empty()):
			out[key] = data[key]
	return out


## Erros (impedem testar) e avisos da fase atual.
func _validate() -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var level := LevelLoader.parse(_to_json_data(), errors)
	if not RegEx.create_from_string("^[a-z0-9_]+\\.json$").search(_file_name.text.strip_edges()):
		errors.append("Nome de arquivo inválido: use algo como fase_4.json (minúsculas, números e _).")
	elif _file_name.text.strip_edges() in NOT_LEVELS:
		errors.append("Esse nome de arquivo é reservado.")
	var released: Array = data.desbloqueados + data.introduz
	var fixed_count: int = data.dispositivos.filter(func(d): return d.tipo == "servidor").size()
	if data.servidores_minimos <= fixed_count and "servidor" in released and _type_on_sale("servidor"):
		warnings.append("Há servidor à venda, mas \"Servidores obrigatórios\" não pede nenhum além dos fixos: o jogador pode simplesmente não comprar.")
	if data.objetivo.length() > OBJECTIVE_SOFT_LIMIT:
		warnings.append("O objetivo tem %d caracteres; no jogo cabem cerca de %d (4 linhas) e o resto fica cortado." % [
			data.objetivo.length(), OBJECTIVE_SOFT_LIMIT])
	var ips := {}
	for d in data.dispositivos:
		if ips.has(d.ip):
			warnings.append("%s e %s têm o mesmo IP (%s)." % [ips[d.ip], d.nome, d.ip])
		ips[d.ip] = d.nome
	# Itens à venda cujo tipo o jogador ainda não conheceu aparecem como "Em breve".
	for item_id in data.loja:
		if item_id == Catalog.CABLE_FIBER_SHOP_ID:
			continue
		var type: String = Catalog.get_item(item_id).get("tipo", "")
		if type not in released:
			warnings.append("%s está à venda, mas o tipo '%s' não está apresentado nem desbloqueado (aba Geral). No jogo ele ficaria \"Em breve\"." % [item_id, type])
	# Tipos liberados que não têm nenhum item à venda aparecem como "Fora de estoque".
	for type in released:
		var in_catalog := Catalog.items().any(func(item): return item.tipo == type)
		if in_catalog and not _type_on_sale(type):
			warnings.append("O tipo '%s' está liberado, mas nenhum item dele está marcado à venda (aba Loja e preços): no jogo apareceria \"Fora de estoque\"." % type)
	if level and level.total_packets() > 0 and level.effects.size() > 0 and level.allowed_losses == 0:
		warnings.append("Há efeitos especiais e nenhuma perda permitida: confira se a fase ainda é vencível.")
	return { "errors": errors, "warnings": warnings }


## Tipos apresentados (ou desbloqueados) nas fases da campanha antes de `path`.
func _types_known_before(path: String) -> Array:
	var campaign := GameState.load_campaign()
	var limit := campaign.find(path)
	if limit < 0:
		limit = campaign.size()
	var types := []
	for i in limit:
		var level := LevelLoader.load_level(campaign[i])
		if level:
			types.append_array(level.introduces)
			types.append_array(level.unlocked)
	return types


func _validate_and_report() -> bool:
	var result := _validate()
	if result.errors.is_empty() and result.warnings.is_empty():
		_msg("Validação: nenhum problema encontrado.", UIStyle.SUCCESS)
	for e in result.errors:
		_msg("ERRO: " + e, UIStyle.DANGER)
	for w in result.warnings:
		_msg("Aviso: " + w, UIStyle.WARNING)
	return result.errors.is_empty()


func _save() -> bool:
	var ok := _validate_and_report()
	var file_name := _file_name.text.strip_edges()
	if not RegEx.create_from_string("^[a-z0-9_]+\\.json$").search(file_name) or file_name in NOT_LEVELS:
		_msg("Não salvei: corrija o nome do arquivo.", UIStyle.DANGER)
		return false
	var path := LEVELS_DIR + file_name
	if path != _current_path and FileAccess.file_exists(path):
		_msg("Já existe %s. Abra esse arquivo para editá-lo ou escolha outro nome." % file_name, UIStyle.DANGER)
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_msg("Não foi possível gravar %s (erro %d)." % [path, FileAccess.get_open_error()], UIStyle.DANGER)
		return false
	file.store_string(JSON.stringify(_to_json_data(), "\t", false) + "\n")
	file.close()
	_current_path = path
	_update_campaign(path, _in_campaign.button_pressed)
	_refresh_file_list()
	_set_dirty(false)
	_msg("Salvo em %s%s." % [path, "" if ok else " (com erros: o jogo não vai conseguir abrir a fase)"], UIStyle.SUCCESS if ok else UIStyle.WARNING)
	return ok


func _update_campaign(path: String, include: bool) -> void:
	var raw = JSON.parse_string(FileAccess.get_file_as_string(GameState.CAMPAIGN_PATH))
	if typeof(raw) != TYPE_DICTIONARY:
		raw = { "fases": [] }
	var list: Array = raw.get("fases", [])
	if include == (path in list):
		return
	if include:
		list.append(path)
		_msg("Fase incluída no fim da campanha (levels/fases.json).", UIStyle.TEXT_DIM)
	else:
		list.erase(path)
		_msg("Fase retirada da campanha (levels/fases.json).", UIStyle.TEXT_DIM)
	raw.fases = list
	var file := FileAccess.open(GameState.CAMPAIGN_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(raw, "\t", false) + "\n")


func _test_in_game() -> void:
	if not _save():
		_msg("Corrija os erros antes de testar.", UIStyle.DANGER)
		return
	var args := ["--path", ProjectSettings.globalize_path("res://"), "--", GameState.TEST_ARG + _current_path]
	var pid := OS.create_process(OS.get_executable_path(), args)
	if pid < 0:
		_msg("Não foi possível abrir o jogo.", UIStyle.DANGER)
	else:
		_msg("Jogo aberto com %s (feche a janela para voltar)." % _current_path.get_file(), UIStyle.SUCCESS)
