extends Control

var level: LevelData
var _spent_value: Label
var _servers_value: Label

const PACKET_SCENE := preload("res://scenes/network/packet.tscn")
const ANIM_SECONDS_PER_MS := 0.03
const PACKET_INTERVAL := 0.35
## Com muitos pacotes, o intervalo encurta para o envio todo levar no máximo isso.
const MAX_SEND_SECONDS := 9.0
const MIN_PACKET_INTERVAL := 0.08
const OBJECTIVE_MAX_LINES := 4

var _transmitting := false
var _packets_sent := 0
var _packets_lost := 0
var _packets_in_flight := 0
var _latencies: Array[int] = []
## Pacotes desta transmissão (sorteados ao iniciar).
var _packets_total := 0
var _effects: Array[LevelEffect] = []
## Só começa a guardar depois de restaurar (senão a rede vazia da carga apagaria a salva).
var _network_restored := false
## Tipos liberados na Loja ao abrir a fase (os apresentados liberam depois da janela).
var _unlocked_at_start: Array[String] = []
var _effect_ctx: EffectContext


func _ready() -> void:
	_style_layout()
	%MenuButton.pressed.connect(GameState.go_to_level_select)
	%GlossaryButton.pressed.connect(%GlossaryPanel.open_entry.bind(""))
	%StartButton.pressed.connect(_on_start_pressed)
	%NetworkArea.message.connect(%ControlPanel.log_message)
	%NetworkArea.cost_changed.connect(_on_cost_changed)
	%DevicePalette.message.connect(%ControlPanel.log_message)
	%DevicePalette.cable_type_selected.connect(_on_cable_type_selected)

	level = LevelLoader.load_level(GameState.get_current_level_path())
	if level == null:
		%ControlPanel.log_message("Erro ao carregar a fase %s. Veja o console do Godot." % GameState.get_current_level_path(), ControlPanelLog.Kind.ERROR)
		%StartButton.disabled = true
		return

	_fill_header()
	_fill_cards()
	# Liberado na Loja = desbloqueados da fase (ou, em fases antigas, o que as fases
	# anteriores apresentaram); os apresentados nesta fase liberam depois da janela.
	var introduced: Array[String] = []
	if level.has_unlocked_list:
		introduced.assign(level.unlocked)
	else:
		introduced = GameState.introduced_before(GameState.current_level_index)
	if GameState.replaying:
		introduced.append_array(level.introduces)
	_unlocked_at_start = introduced
	%DevicePalette.set_introduced(introduced)
	%DevicePalette.apply_level(level)
	%NetworkArea.load_level(level)
	_restore_network()
	_effects = LevelLoader.create_effects(level)
	_effect_ctx = EffectContext.new(level, %NetworkArea, %ControlPanel.log_message)
	_run_intro()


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
			if Catalog.items().any(func(item): return item.tipo == type):
				await %DevicePalette.unlock(type)
				%ControlPanel.log_message("%s liberado na Loja." % info.get("titulo", type), ControlPanelLog.Kind.SUCCESS)
		for effect in _effects:
			await %InfoDialog.present("EVENTO ESPECIAL", effect.get_display_name(), effect.get_description(), "", "Entendi")

	for effect in _effects:
		%ControlPanel.log_message("Evento desta fase: %s. %s" % [effect.get_display_name(), effect.get_description()], ControlPanelLog.Kind.WARNING)
		effect.on_level_start(_effect_ctx)

	%NetworkArea.editing_enabled = true
	%StartButton.disabled = false
	if not Catalog.items().any(func(item): return level.sells_type(item.tipo, _released_types())):
		%ControlPanel.log_message("Ligue os dispositivos com cabos. Cada metro de cabo sai do orçamento de %s." % Catalog.money(level.budget))
	else:
		%ControlPanel.log_message("Compre equipamentos na Loja (arraste para a rede) e ligue tudo com cabos. Orçamento: %s." % Catalog.money(level.budget))
	if level.hint != "":
		%ControlPanel.log_message("Dica: " + level.hint, ControlPanelLog.Kind.WARNING)
	if not level.devices.is_empty() or not level.obstacles.is_empty():
		%ControlPanel.log_message("Itens com o selo FIXO fazem parte do cenário: não podem ser movidos nem removidos.", ControlPanelLog.Kind.WARNING)
	if level.big_distances:
		%ControlPanel.log_message("Distâncias grandes: cada quadrado do mapa vale %s m. Use a roda do mouse para aproximar." % _format_meters(level.meters_per_cell), ControlPanelLog.Kind.WARNING)
	%ControlPanel.log_message("Clique em \"Iniciar Transmissão\" para testar a conexão.")


func _style_layout() -> void:
	UIStyle.apply_panel(%Header)
	UIStyle.apply_panel(%NetworkFrame, UIStyle.BG_DARK)
	%NetworkFrame.get_theme_stylebox("panel").set_content_margin_all(1)
	%Logo.add_theme_font_size_override("font_size", 26)
	%Logo.add_theme_color_override("font_color", UIStyle.ACCENT)
	%LevelName.add_theme_font_size_override("font_size", 16)
	UIStyle.apply_button(%MenuButton, UIStyle.ACCENT_SOFT, 14)
	UIStyle.apply_button(%GlossaryButton, UIStyle.ACCENT_SOFT, 14)
	Glossary.setup_button(%GlossaryButton, 20)
	UIStyle.apply_button(%StartButton, UIStyle.SUCCESS, 18)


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
		sb.bg_color = UIStyle.ACCENT if i <= GameState.current_level_index else Color.TRANSPARENT
		dot.add_theme_stylebox_override("panel", sb)
		%LevelProgress.add_child(dot)


func _fill_cards() -> void:
	# Até 4 linhas para não empurrar o resto da coluna; o texto inteiro fica no tooltip.
	var objective_label: Label = %ObjectiveCard.add_line(level.objective)
	objective_label.max_lines_visible = OBJECTIVE_MAX_LINES
	objective_label.tooltip_text = level.objective
	objective_label.mouse_filter = Control.MOUSE_FILTER_PASS
	for concept in level.concepts:
		%ConceptsCard.add_rich_line("•  " + concept, UIStyle.TEXT, 13)
	%InfoCard.add_row("Latência máxima:", "%d ms" % level.max_latency_ms)
	%InfoCard.add_row("Máx. de perdas:", str(level.allowed_losses))
	if not level.effects.is_empty():
		var names: Array[String] = []
		for e in level.effects:
			names.append(EffectRegistry.create(e.tipo).get_display_name())
		%InfoCard.add_row("Eventos:", ", ".join(names), UIStyle.DANGER)
	%InfoCard.add_row("Orçamento:", Catalog.money(level.budget))
	%InfoCard.add_row("Meta 3 estrelas:", "até %s" % Catalog.money(level.ideal_cost), UIStyle.WARNING)
	_spent_value = %InfoCard.add_row("Gasto:", Catalog.money(0), UIStyle.SUCCESS)
	if level.min_servers > 0:
		_servers_value = %InfoCard.add_row("Servidores na rede:", "0 / %d" % level.min_servers, UIStyle.DANGER)
	%StatusCard.reset(level.total_packets())


func _on_cost_changed(cost: int) -> void:
	# Toda mudança na rede passa por aqui: guarda para restaurar ao repetir a fase.
	if _network_restored:
		GameState.save_network(GameState.get_current_level_path(), %NetworkArea.export_network())
	var balance := level.budget - cost
	_spent_value.text = Catalog.money(cost)
	if _servers_value:
		var servers: int = %NetworkArea.count_of_type("servidor")
		_servers_value.text = "%d / %d" % [servers, level.min_servers]
		_servers_value.add_theme_color_override("font_color", UIStyle.SUCCESS if servers >= level.min_servers else UIStyle.DANGER)
	# Verde até a meta de 3 estrelas, amarelo até a de 2, vermelho acima.
	var spent_color := UIStyle.SUCCESS
	if cost > level.good_cost:
		spent_color = UIStyle.DANGER
	elif cost > level.ideal_cost:
		spent_color = UIStyle.WARNING
	_spent_value.add_theme_color_override("font_color", spent_color)
	%DevicePalette.set_balance(balance)


func _on_start_pressed() -> void:
	if _transmitting:
		return
	_start_transmission()


func _check_network_ready() -> bool:
	var servers: int = %NetworkArea.count_of_type("servidor")
	if servers < level.min_servers:
		%ControlPanel.log_message("Esta fase exige pelo menos %d servidor(es) na rede e você tem %d. Compre na Loja e arraste para o mapa." % [
			level.min_servers, servers], ControlPanelLog.Kind.ERROR)
		return false
	var loose: int = %NetworkArea.get_incomplete_cables().size()
	if loose > 0:
		%ControlPanel.log_message("Atenção: há %d fio(s) com ponta solta (amarelos). Eles não levam pacotes: clique no anel da ponta para completar, ou remova." % loose, ControlPanelLog.Kind.WARNING)
	var on_wifi := {}
	for link in %NetworkArea.get_wireless_links():
		on_wifi[link[1]] = true
	for device in %NetworkArea.get_devices():
		if device.cables.is_empty() and not on_wifi.has(device):
			%ControlPanel.log_message("Atenção: %s não tem nenhuma conexão (cabo ou Wi-Fi); ele não participa da comunicação." % device.display_name, ControlPanelLog.Kind.WARNING)
	return true


func _start_transmission() -> void:
	if not _check_network_ready():
		return
	_transmitting = true
	_packets_sent = 0
	_packets_lost = 0
	_packets_in_flight = 0
	_latencies.clear()
	# Origem e destino de cada pacote são sorteados agora, entre os computadores e
	# servidores que estão na rede: o jogador não sabe antes quem vai falar com quem.
	var packets := level.generate_packets(_effect_ctx.rng, %NetworkArea.get_endpoints())
	_packets_total = packets.size()
	%NetworkArea.editing_enabled = false
	%StartButton.disabled = true
	%StatusCard.reset(_packets_total)
	%StatusCard.set_state("Transmitindo...", UIStyle.ACCENT)
	%ControlPanel.log_message("Iniciando transmissão de %d pacote(s)..." % _packets_total)

	for effect in _effects:
		effect.on_transmission_start(_effect_ctx)

	var interval := clampf(MAX_SEND_SECONDS / maxi(packets.size(), 1), MIN_PACKET_INTERVAL, PACKET_INTERVAL)
	# A rota é recalculada a cada pacote: um efeito pode mudar a rede no meio do caminho.
	var last_logged := {}
	for i in packets.size():
		var entry: Dictionary = packets[i]
		for effect in _effects:
			effect.before_packet(_effect_ctx, i + 1)
		%NetworkArea.redraw_wireless()
		_apply_failover(entry, last_logged)
		var graph := _build_graph()
		var route := NetworkSimulator.find_route(graph, entry.source, entry.destination)
		if not route.success:
			route = _reroute_to_reachable_server(graph, entry, route, last_logged)
		_log_route(graph, entry, route, last_logged)
		var sender: Device = %NetworkArea.get_device_by_id(entry.source)
		if sender.device_type == Device.Type.COMPUTER:
			sender.talk()
		_send_packet(graph, route, %NetworkArea.get_device_by_id(entry.source).device_type == Device.Type.SERVER)
		await get_tree().create_timer(interval).timeout


## Redundância: se o servidor de origem ou de destino de um pacote estiver fora do ar
## (ex.: ataque DDoS), outro servidor funcionando faz o papel dele, como um espelho do
## serviço. Com um servidor só, não há para onde desviar e o pacote se perde.
func _apply_failover(entry: Dictionary, last_logged: Dictionary) -> void:
	for key in ["source", "destination"]:
		var device: Device = %NetworkArea.get_device_by_id(entry[key])
		if device == null or device.device_type != Device.Type.SERVER or not device.is_down():
			continue
		var backups: Array = %NetworkArea.get_devices().filter(func(d):
			return d.device_type == Device.Type.SERVER and not d.is_down() and d != device)
		if backups.is_empty():
			continue
		var backup: Device = backups[_effect_ctx.rng.randi_range(0, backups.size() - 1)]
		var note := "failover:%s>%s" % [device.device_id, backup.device_id]
		if not last_logged.has(note):
			last_logged[note] = true
			%ControlPanel.log_message("%s está fora do ar: %s assumiu o atendimento (servidor espelho)." % [device.display_name, backup.display_name], ControlPanelLog.Kind.SUCCESS)
		entry[key] = backup.device_id


## Redundância, parte 2: se o servidor do pacote está no ar mas inalcançável (ex.: um
## cabo rompido no caminho), tenta outro servidor que se consiga alcançar.
func _reroute_to_reachable_server(graph: NetworkGraph, entry: Dictionary, route: NetworkSimulator.RouteResult, last_logged: Dictionary) -> NetworkSimulator.RouteResult:
	for key in ["destination", "source"]:
		var device: Device = %NetworkArea.get_device_by_id(entry[key])
		if device == null or device.device_type != Device.Type.SERVER:
			continue
		for other in %NetworkArea.get_devices():
			if other == device or other.device_type != Device.Type.SERVER or other.is_down():
				continue
			var trial := entry.duplicate()
			trial[key] = other.device_id
			var alternative := NetworkSimulator.find_route(graph, trial.source, trial.destination)
			if alternative.success:
				var note := "alcance:%s>%s" % [device.device_id, other.device_id]
				if not last_logged.has(note):
					last_logged[note] = true
					%ControlPanel.log_message("%s está fora de alcance: %s assumiu o atendimento (servidor espelho)." % [device.display_name, other.display_name], ControlPanelLog.Kind.SUCCESS)
				entry[key] = other.device_id
				return alternative
	return route


## Tipos liberados na Loja depois da introdução: desbloqueados + apresentados.
func _released_types() -> Array:
	return _unlocked_at_start + level.introduces


func _build_graph() -> NetworkGraph:
	return NetworkGraph.build(%NetworkArea.get_devices(), %NetworkArea.get_cables(),
		%NetworkArea.get_wireless_links(), level.cable_latency_ms, Catalog.wifi_latency_ms())


## Mostra a rota de um par origem/destino só quando ela muda (evita repetir a cada pacote).
func _log_route(graph: NetworkGraph, entry: Dictionary, route: NetworkSimulator.RouteResult, last_logged: Dictionary) -> void:
	var pair_key := "%s>%s" % [entry.source, entry.destination]
	var header := "%s -> %s" % [graph.get_device_name(entry.source), graph.get_device_name(entry.destination)]
	var text := ""
	var kind := ControlPanelLog.Kind.SUCCESS
	if route.success:
		var names: Array[String] = []
		for id in route.path:
			names.append(graph.get_device_name(id))
		text = "%s: rota %s (%d ms)." % [header, " -> ".join(names), route.latency_ms]
	else:
		text = "%s: FALHOU. %s" % [header, route.reason]
		kind = ControlPanelLog.Kind.ERROR
	if last_logged.get(pair_key, "") != text:
		last_logged[pair_key] = text
		%ControlPanel.log_message(text, kind)


func _send_packet(graph: NetworkGraph, route: NetworkSimulator.RouteResult, from_server: bool) -> void:
	_packets_sent += 1
	_packets_in_flight += 1
	_refresh_status()

	var packet: Packet = PACKET_SCENE.instantiate()
	if from_server:
		packet.color = UIStyle.WARNING
	packet.scale = Vector2.ONE * level.device_scale
	%NetworkArea.get_packets_layer().add_child(packet)

	# O pacote segue o desenho do cabo (com as curvas); no Wi-Fi vai em linha reta.
	var points: Array[Vector2] = []
	var durations: Array[float] = []
	for idx in route.path.size():
		var device: Device = %NetworkArea.get_device_by_id(route.path[idx])
		if idx == 0:
			points.append(device.position)
			continue
		var previous: Device = %NetworkArea.get_device_by_id(route.path[idx - 1])
		var hop_seconds: float = (graph.get_edge_latency(previous.device_id, device.device_id) + device.latency_ms) * ANIM_SECONDS_PER_MS
		var cable: Cable = %NetworkArea.get_cable_between(previous, device)
		var segment: Array[Vector2] = [previous.position, device.position]
		if cable and not graph.is_wireless(previous.device_id, device.device_id):
			segment = cable.path_from(previous)
		var hop_length := 0.0
		for i in range(1, segment.size()):
			hop_length += segment[i - 1].distance_to(segment[i])
		for i in range(1, segment.size()):
			points.append(segment[i])
			durations.append(hop_seconds * (segment[i - 1].distance_to(segment[i]) / maxf(hop_length, 0.001)))
	await packet.travel(points, durations)

	if route.success:
		_latencies.append(route.latency_ms)
		# Quem recebe fica surpreso.
		var receiver: Device = %NetworkArea.get_device_by_id(route.path.back())
		if receiver and receiver.device_type == Device.Type.COMPUTER:
			receiver.react("surpreso", 0.8)
		await packet.arrive()
	else:
		_packets_lost += 1
		var sender: Device = %NetworkArea.get_device_by_id(route.path[0])
		if sender and sender.device_type == Device.Type.COMPUTER:
			sender.react("triste", 1.0)
		await packet.drop()

	_packets_in_flight -= 1
	_refresh_status()
	if _packets_in_flight == 0 and _packets_sent == _packets_total:
		_finish_transmission()


func _refresh_status() -> void:
	%StatusCard.update_stats(_packets_sent, _packets_total, _average_latency(), _packets_lost)


func _average_latency() -> float:
	if _latencies.is_empty():
		return -1.0
	var total := 0
	for l in _latencies:
		total += l
	return float(total) / _latencies.size()


func _finish_transmission() -> void:
	_transmitting = false
	for effect in _effects:
		effect.on_transmission_end(_effect_ctx)
	_effect_ctx.clear_failures()
	%NetworkArea.redraw_wireless()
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
	var cost: int = %NetworkArea.total_cost()
	var stars := level.stars_for_cost(cost)
	GameState.record_result(stars)
	%HeaderStars.stars = stars
	%NetworkArea.editing_enabled = false
	%StartButton.disabled = true
	%ControlPanel.log_message("Objetivo cumprido! Gasto de %s (meta: até %s) = %d estrela(s)." % [
		Catalog.money(cost), Catalog.money(level.ideal_cost), stars], ControlPanelLog.Kind.SUCCESS)

	var summary := "Pacotes entregues: %d de %d\nLatência média: %d ms\nGasto: %s de %s (meta para 3 estrelas: até %s)" % [
		_latencies.size(), _packets_total, roundi(_average_latency()),
		Catalog.money(cost), Catalog.money(level.budget), Catalog.money(level.ideal_cost)]
	if stars < 3:
		summary += "\n\nDica: dá para cumprir o objetivo gastando menos. Encurte os cabos ou escolha modelos mais baratos."
		if level.sells_type("roteador", _released_types()):
			summary += " Computadores no alcance de um roteador dispensam cabo."
	%VictoryDialog.show_result(stars, summary)


func _on_cable_type_selected(cable_type: String) -> void:
	%NetworkArea.cable_type = cable_type
	if cable_type == Catalog.CABLE_FIBER:
		%ControlPanel.log_message("Fibra óptica selecionada: %s por cabo + %s/m, e os pacotes passam mais rápido." % [
			Catalog.money(level.cable_initial(cable_type)), Catalog.money(level.cable_price(cable_type))])
	else:
		%ControlPanel.log_message("Cabo Ethernet selecionado: %s/m." % Catalog.money(level.cable_price(cable_type)))



## Restaura a rede que o jogador já tinha montado nesta fase (se houver).
func _restore_network() -> void:
	var saved := GameState.get_saved_network(GameState.get_current_level_path())
	if not saved.is_empty():
		var result: Dictionary = %NetworkArea.import_network(saved)
		if result.devices + result.cables > 0:
			%ControlPanel.log_message("Sua rede anterior foi restaurada (%d equipamento(s), %d cabo(s)). Use \"Limpar rede\" para começar do zero." % [result.devices, result.cables], ControlPanelLog.Kind.SUCCESS)
		if result.skipped > 0:
			%ControlPanel.log_message("%d item(ns) da rede anterior não couberam mais nesta fase e ficaram de fora." % result.skipped, ControlPanelLog.Kind.WARNING)
	_network_restored = true


static func _format_meters(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value
