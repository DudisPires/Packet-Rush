extends Control
## Cena da fase. É o "maestro": carrega a fase atual (GameState), preenche os
## cards e liga a área de rede, o simulador e a interface entre si.

## Dados da fase carregada do JSON.
var level: LevelData
## Label do card de informações que mostra quantos cabos estão em uso.
var _cables_value: Label

const PACKET_SCENE := preload("res://scenes/network/packet.tscn")
## Velocidade da animação: segundos de animação para cada ms de latência.
const ANIM_SECONDS_PER_MS := 0.03
## Intervalo (s) entre a saída de um pacote e do próximo.
const PACKET_INTERVAL := 0.35

## Estado da transmissão em andamento.
var _transmitting := false
var _packets_sent := 0
var _packets_lost := 0
var _packets_in_flight := 0
var _latencies: Array[int] = []


func _ready() -> void:
	_style_layout()
	%MenuButton.pressed.connect(GameState.go_to_title)
	%GlossaryButton.pressed.connect(%GlossaryPanel.open_entry.bind(""))
	%StartButton.pressed.connect(_on_start_pressed)
	%NetworkArea.message.connect(%ControlPanel.log_message)
	%NetworkArea.cables_changed.connect(_on_cables_changed)
	%NetworkArea.devices_changed.connect(_update_palette)
	%DevicePalette.message.connect(%ControlPanel.log_message)

	level = LevelLoader.load_level(GameState.get_current_level_path())
	if level == null:
		%ControlPanel.log_message("Erro ao carregar a fase %s. Veja o console do Godot." % GameState.get_current_level_path(), ControlPanelLog.Kind.ERROR)
		%StartButton.disabled = true
		return

	_fill_header()
	_fill_cards()
	# Os dispositivos apresentados nesta fase começam bloqueados e são
	# liberados depois da janela de apresentação (_run_intro).
	var introduced := GameState.introduced_before(GameState.current_level_index)
	if GameState.replaying:
		introduced.append_array(level.introduces)
	%DevicePalette.set_introduced(introduced)
	%NetworkArea.load_level(level)
	_run_intro()


## Janelas antes de jogar: boas-vindas (só na 1ª vez), conceito da fase e
## apresentação de cada dispositivo novo. Ao reiniciar a fase, pula tudo.
func _run_intro() -> void:
	%NetworkArea.editing_enabled = false
	%StartButton.disabled = true
	%ControlPanel.log_message("%s iniciada." % level.name)

	if not GameState.replaying:
		var texts := LevelLoader.load_texts()
		if GameState.show_welcome and texts.has("boas_vindas"):
			GameState.show_welcome = false
			await %InfoDialog.present("", texts.boas_vindas.titulo, texts.boas_vindas.texto, "", "Começar")
		if level.concept_title != "":
			await %InfoDialog.present("CONCEITO DA FASE", level.concept_title, level.concept_text)
		for type in level.introduces:
			var info: Dictionary = texts.get("dispositivos", {}).get(type, {})
			if not info.is_empty():
				await %InfoDialog.present("NOVO DISPOSITIVO", info.titulo, info.texto, type, "Desbloquear")
			await %DevicePalette.unlock(type)
			%ControlPanel.log_message("%s desbloqueado no painel Dispositivos." % info.get("titulo", type), ControlPanelLog.Kind.SUCCESS)

	%NetworkArea.editing_enabled = true
	%StartButton.disabled = false
	%ControlPanel.log_message("Arraste os dispositivos do painel para a rede e ligue-os com cabos.")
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
	UIStyle.apply_button(%GlossaryButton, UIStyle.ACCENT_SOFT, 14)
	%GlossaryButton.icon = load(Glossary.BOOK_ICON)
	%GlossaryButton.add_theme_constant_override("icon_max_width", 20)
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
		%ConceptsCard.add_rich_line("•  " + concept, UIStyle.TEXT, 13)
	%InfoCard.add_row("Pacotes a enviar:", str(level.total_packets()))
	%InfoCard.add_row("Latência máxima:", "%d ms" % level.max_latency_ms)
	%InfoCard.add_row("Perdas permitidas:", str(level.allowed_losses))
	_cables_value = %InfoCard.add_row("Cabos usados:", "0")
	%StatusCard.reset(level.total_packets())


## Atualiza as quantidades do painel Dispositivos com o que ainda falta colocar.
func _update_palette() -> void:
	for type in NetworkArea.DEVICE_SCENES:
		var unplaced: Array[Dictionary] = %NetworkArea.get_unplaced(type)
		var required_left := unplaced.any(func(d): return d.required)
		%DevicePalette.set_count(type, unplaced.size(), required_left)


func _on_cables_changed(count: int) -> void:
	_cables_value.text = str(count)


func _on_start_pressed() -> void:
	if _transmitting:
		return
	_start_transmission()


# --- Transmissão -------------------------------------------------------------

## Confere se a rede montada pode transmitir. Explica no log o que falta.
func _check_network_ready() -> bool:
	var missing: Array[Dictionary] = %NetworkArea.get_missing_required()
	if not missing.is_empty():
		var names: Array[String] = []
		for d in missing:
			names.append(d.name)
		%ControlPanel.log_message("Faltam dispositivos obrigatórios na rede: %s. Arraste-os do painel Dispositivos: sem eles não há quem envie ou receba os pacotes." % ", ".join(names), ControlPanelLog.Kind.ERROR)
		return false
	# Não impede a transmissão, mas avisa sobre equipamentos soltos.
	for device in %NetworkArea.get_devices():
		if device.cables.is_empty():
			%ControlPanel.log_message("Atenção: %s está na rede mas sem nenhum cabo ligado; ele não participa da comunicação." % device.display_name, ControlPanelLog.Kind.WARNING)
	return true


func _start_transmission() -> void:
	if not _check_network_ready():
		return
	_transmitting = true
	_packets_sent = 0
	_packets_lost = 0
	_packets_in_flight = 0
	_latencies.clear()
	%NetworkArea.editing_enabled = false
	%StartButton.disabled = true
	%StatusCard.reset(level.total_packets())
	%StatusCard.set_state("Transmitindo...", UIStyle.ACCENT)
	%ControlPanel.log_message("Iniciando transmissão de %d pacote(s)..." % level.total_packets())

	# 1) Monta o grafo com a rede como está agora.
	var graph := NetworkGraph.build(%NetworkArea.get_devices(), %NetworkArea.get_cables())

	# 2) Calcula a rota de cada envio e explica no log.
	var routes: Array[NetworkSimulator.RouteResult] = []
	for entry in level.packets:
		var route := NetworkSimulator.find_route(graph, entry.source, entry.destination, level.cable_latency_ms)
		routes.append(route)
		var header := "%s -> %s" % [graph.get_device_name(entry.source), graph.get_device_name(entry.destination)]
		if route.success:
			var names: Array[String] = []
			for id in route.path:
				names.append(graph.get_device_name(id))
			%ControlPanel.log_message("%s: rota %s (%d ms)." % [header, " -> ".join(names), route.latency_ms], ControlPanelLog.Kind.SUCCESS)
		else:
			%ControlPanel.log_message("%s: FALHOU. %s" % [header, route.reason], ControlPanelLog.Kind.ERROR)

	# 3) Solta os pacotes um a um (cada animação roda sozinha, sem esperar a anterior).
	for i in level.packets.size():
		for n in level.packets[i].count:
			_send_packet(routes[i])
			await get_tree().create_timer(PACKET_INTERVAL).timeout


## Anima um pacote pela rota e contabiliza o resultado quando ele termina.
func _send_packet(route: NetworkSimulator.RouteResult) -> void:
	_packets_sent += 1
	_packets_in_flight += 1
	_refresh_status()

	var packet: Packet = PACKET_SCENE.instantiate()
	%NetworkArea.get_packets_layer().add_child(packet)

	# Pontos da animação e tempo de cada trecho (proporcional à latência).
	var points: Array[Vector2] = []
	var durations: Array[float] = []
	for idx in route.path.size():
		var device: Device = %NetworkArea.get_device_by_id(route.path[idx])
		points.append(device.position)
		if idx > 0:
			var hop_ms: int = level.cable_latency_ms + device.latency_ms
			durations.append(hop_ms * ANIM_SECONDS_PER_MS)
	await packet.travel(points, durations)

	if route.success:
		_latencies.append(route.latency_ms)
		await packet.arrive()
	else:
		_packets_lost += 1
		await packet.drop()

	_packets_in_flight -= 1
	_refresh_status()
	if _packets_in_flight == 0 and _packets_sent == level.total_packets():
		_finish_transmission()


func _refresh_status() -> void:
	%StatusCard.update_stats(_packets_sent, level.total_packets(), _average_latency(), _packets_lost)


func _average_latency() -> float:
	if _latencies.is_empty():
		return -1.0
	var total := 0
	for l in _latencies:
		total += l
	return float(total) / _latencies.size()


## Confere o objetivo da fase depois que todos os pacotes terminaram.
func _finish_transmission() -> void:
	_transmitting = false
	%NetworkArea.editing_enabled = true
	%StartButton.disabled = false

	var max_latency := 0
	for l in _latencies:
		max_latency = maxi(max_latency, l)
	var losses_ok := _packets_lost <= level.allowed_losses
	var latency_ok := max_latency <= level.max_latency_ms

	%ControlPanel.log_message("Transmissão concluída: %d entregue(s), %d perdido(s)." % [_latencies.size(), _packets_lost])
	if not losses_ok:
		%ControlPanel.log_message("Pacotes perdidos demais: %d (máximo permitido: %d). Corrija a rede e tente de novo." % [_packets_lost, level.allowed_losses], ControlPanelLog.Kind.ERROR)
	if not latency_ok:
		%ControlPanel.log_message("Latência alta demais: um pacote levou %d ms (máximo: %d ms). Cada cabo e cada dispositivo no caminho somam atraso: tente uma rota com menos saltos." % [max_latency, level.max_latency_ms], ControlPanelLog.Kind.ERROR)

	if losses_ok and latency_ok:
		%StatusCard.set_state("Rede estável", UIStyle.SUCCESS)
		_on_level_completed()
	else:
		%StatusCard.set_state("Rede com falhas", UIStyle.DANGER)


func _on_level_completed() -> void:
	var cable_count: int = %NetworkArea.get_cables().size()
	var stars := level.stars_for_cables(cable_count)
	%HeaderStars.stars = stars
	%NetworkArea.editing_enabled = false
	%StartButton.disabled = true
	%ControlPanel.log_message("Objetivo cumprido! %d cabo(s) usado(s) (ideal: %d) = %d estrela(s)." % [cable_count, level.ideal_cables, stars], ControlPanelLog.Kind.SUCCESS)

	var summary := "Pacotes entregues: %d de %d\nLatência média: %d ms\nCabos usados: %d (ideal: %d)" % [
		_latencies.size(), level.total_packets(), roundi(_average_latency()), cable_count, level.ideal_cables]
	if stars < 3:
		summary += "\n\nDica: dá para cumprir o objetivo usando menos cabos."
	%VictoryDialog.show_result(stars, summary)
