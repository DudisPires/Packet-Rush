class_name LevelLoader
extends RefCounted
## Lê uma fase em JSON. Formato (o editor de fases em tools/level_editor gera tudo isso):
##   "nome", "objetivo", "dica": textos
##   "conceitos": [textos], "conceito": { "titulo", "texto" }
##   "introduz": tipos apresentados nesta fase (computador, switch, roteador, servidor):
##             mostra a janela explicativa e libera o tipo na Loja
##   "desbloqueados": tipos liberados na Loja desde o início, sem apresentação. Sem esta
##             chave, valem os tipos apresentados nas fases anteriores da campanha
##   "orcamento": dinheiro disponível
##   "custo_ideal": gasto máximo para 3 estrelas
##   "custo_bom": gasto máximo para 2 estrelas (padrão: custo_ideal + 25%)
##   "loja": ids de levels/catalogo.json à venda nesta fase ("cabo_fibra" = fibra óptica)
##   "precos": { id_do_item: preço, "cabo_ethernet_por_metro": preço }  (opcional;
##             só para esta fase, o resto usa o preço padrão do catálogo)
##   "efeitos": [{ "tipo": id, "parametros": {...} }]  (ver scripts/effects/)
##   "latencia_maxima", "perdas_permitidas", "latencia_cabo": regras da transmissão
##   "dispositivos": [{ "id", "tipo", "nome", "ip", "posicao": [x, y],
##                      "portas" (opcional), "alcance" (opcional, Wi-Fi de roteador) }]
##   "tamanho": [largura, altura] da área jogável em células (padrão [17, 9])
##   "distancias_grandes": true = cada quadrado vale "metros_por_quadrado" metros (padrão
##             10) e os equipamentos aparecem menores
##   "obstaculos": em células; bloqueiam dispositivos, cabos e Wi-Fi:
##             { "tipo": "parede", "de": [x, y], "ate": [x, y], "espessura": metros }
##             { "tipo": "bloco", "posicao": [x, y], "tamanho": [largura, altura] }
##   "posicao" dos dispositivos e das paredes pode ser fracionária (ex.: 3.5)
##   "servidores_minimos": quantos servidores precisam estar na rede, contando os fixos
##             (colocados pelo criador em "dispositivos") e os comprados na Loja
##   "trafego": "servidores" = os computadores só trocam pacotes com servidores
##             (cliente-servidor); sem a chave, computadores também falam entre si
##   "quantidade_pacotes": quantos pacotes cada transmissão envia. Origem e destino de
##             cada pacote são sorteados (computador -> computador/servidor, servidor ->
##             computador) e cada computador e servidor envia pelo menos 1. O jogador não
##             sabe de antemão quem fala com quem.

const VALID_TYPES := ["computador", "switch", "roteador", "servidor"]
const TEXTS_PATH := "res://levels/textos.json"
const DEFAULT_PACKET_COUNT := 30


static func load_texts() -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(TEXTS_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Não foi possível ler %s" % TEXTS_PATH)
		return {}
	return data


## Lê o arquivo JSON cru (sem validar). Devolve {} se não der para ler.
static func read_raw(path: String, errors: Array[String] = []) -> Dictionary:
	if not FileAccess.file_exists(path):
		errors.append("Fase não encontrada: %s" % path)
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("JSON inválido em %s (linha %d): %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("A raiz de %s precisa ser um objeto {}" % path)
		return {}
	return json.data


static func load_level(path: String) -> LevelData:
	var errors: Array[String] = []
	var raw := read_raw(path, errors)
	var level: LevelData = null
	if errors.is_empty():
		level = parse(raw, errors)
	for e in errors:
		push_error("%s: %s" % [path, e])
	return level if errors.is_empty() else null


## Converte o dicionário da fase em LevelData. Erros vão para `errors`; com algum
## erro o resultado não deve ser usado.
static func parse(raw: Dictionary, errors: Array[String]) -> LevelData:
	var level := LevelData.new()
	level.name = str(raw.get("nome", "Fase sem nome"))
	level.objective = str(raw.get("objetivo", ""))
	for c in raw.get("conceitos", []):
		level.concepts.append(str(c))
	level.hint = str(raw.get("dica", ""))
	level.max_latency_ms = int(raw.get("latencia_maxima", 100))
	level.allowed_losses = int(raw.get("perdas_permitidas", 0))
	level.cable_latency_ms = int(raw.get("latencia_cabo", 10))
	level.budget = int(raw.get("orcamento", 1000))
	level.ideal_cost = int(raw.get("custo_ideal", level.budget))
	level.good_cost = int(raw.get("custo_bom", ceili(level.ideal_cost * 1.25)))
	if level.ideal_cost > level.good_cost:
		errors.append("\"custo_ideal\" (%d) não pode ser maior que \"custo_bom\" (%d)." % [level.ideal_cost, level.good_cost])
	if level.ideal_cost > level.budget:
		errors.append("\"custo_ideal\" (%d) é maior que o orçamento (%d)." % [level.ideal_cost, level.budget])
	var concept: Dictionary = raw.get("conceito", {})
	level.concept_title = str(concept.get("titulo", ""))
	level.concept_text = str(concept.get("texto", ""))
	for t in raw.get("introduz", []):
		if str(t) not in VALID_TYPES:
			errors.append("tipo inválido em \"introduz\": '%s'" % t)
		else:
			level.introduces.append(str(t))
	if raw.has("desbloqueados"):
		level.has_unlocked_list = true
		for t in raw.desbloqueados:
			if str(t) not in VALID_TYPES:
				errors.append("tipo inválido em \"desbloqueados\": '%s'" % t)
			elif str(t) not in level.unlocked:
				level.unlocked.append(str(t))
	for item_id in raw.get("loja", []):
		if str(item_id) != Catalog.CABLE_FIBER_SHOP_ID and Catalog.get_item(str(item_id)).is_empty():
			errors.append("item '%s' da \"loja\" não existe em %s" % [item_id, Catalog.DATA_PATH])
		else:
			level.shop.append(str(item_id))

	var prices: Dictionary = raw.get("precos", {})
	for key in prices:
		if key not in [Catalog.CABLE_PRICE_KEY, Catalog.CABLE_WALL_PRICE_KEY, Catalog.CABLE_FIBER_PRICE_KEY, Catalog.CABLE_FIBER_INITIAL_KEY] and Catalog.get_item(key).is_empty():
			errors.append("\"precos\": item '%s' não existe no catálogo" % key)
		elif int(prices[key]) < 0:
			errors.append("\"precos\": preço de '%s' não pode ser negativo" % key)
		else:
			level.price_overrides[key] = int(prices[key])

	level.big_distances = bool(raw.get("distancias_grandes", false))
	var default_meters := LevelData.BIG_DISTANCE_METERS if level.big_distances else Catalog.meters_per_cell()
	level.meters_per_cell = float(raw.get("metros_por_quadrado", default_meters))
	level.device_scale = LevelData.BIG_DEVICE_SCALE if level.big_distances else 1.0
	if level.meters_per_cell <= 0 or level.meters_per_cell > 1000:
		errors.append("\"metros_por_quadrado\" (%s) precisa estar entre 0 e 1000" % level.meters_per_cell)
	var size_raw: Array = raw.get("tamanho", [MapGeometry.DEFAULT_SIZE.x, MapGeometry.DEFAULT_SIZE.y])
	level.map_size = Vector2i(int(size_raw[0]), int(size_raw[1]))
	if level.map_size.x < MapGeometry.MIN_SIZE.x or level.map_size.y < MapGeometry.MIN_SIZE.y \
			or level.map_size.x > MapGeometry.MAX_SIZE.x or level.map_size.y > MapGeometry.MAX_SIZE.y:
		errors.append("\"tamanho\" %s fora dos limites (de %s a %s)" % [level.map_size, MapGeometry.MIN_SIZE, MapGeometry.MAX_SIZE])

	var board := Rect2(Vector2.ZERO, MapGeometry.board_size(level.map_size)).grow(0.01)
	for o in raw.get("obstaculos", []):
		var obstacle := MapGeometry.from_json(o)
		if obstacle.is_empty():
			errors.append("obstáculo inválido: use {\"tipo\": \"parede\", \"de\", \"ate\", \"espessura\"} ou {\"tipo\": \"bloco\", \"posicao\", \"tamanho\"}")
			continue
		if obstacle.type == "bloco":
			var rect: Rect2 = obstacle.rect
			if rect.size.x <= 0 or rect.size.y <= 0:
				errors.append("bloco em %s com tamanho inválido %s" % [rect.position, rect.size])
				continue
			if not board.encloses(rect):
				errors.append("bloco em %s passa da borda do mapa" % rect.position)
		else:
			var thickness: float = obstacle.thickness_m
			if thickness < MapGeometry.MIN_WALL_THICKNESS_M or thickness > MapGeometry.MAX_WALL_THICKNESS_M:
				errors.append("parede com espessura %s m fora dos limites (%s a %s m)" % [thickness, MapGeometry.MIN_WALL_THICKNESS_M, MapGeometry.MAX_WALL_THICKNESS_M])
			if not board.has_point(obstacle.a) or not board.has_point(obstacle.b):
				errors.append("parede de %s a %s passa da borda do mapa" % [obstacle.a, obstacle.b])
		level.obstacles.append(obstacle)

	for d in raw.get("dispositivos", []):
		var id := str(d.get("id", ""))
		var type := str(d.get("tipo", ""))
		var ip := str(d.get("ip", ""))
		if id == "" or not level.find_device(id).is_empty():
			errors.append("dispositivo sem id ou com id repetido ('%s')" % id)
			continue
		if type not in VALID_TYPES:
			errors.append("tipo inválido '%s' no dispositivo '%s' (use %s)" % [type, id, VALID_TYPES])
			continue
		if not IpUtils.is_valid_ip(ip):
			errors.append("IP inválido '%s' no dispositivo '%s'" % [ip, id])
		if not d.has("posicao"):
			errors.append("dispositivo '%s' sem \"posicao\" (os dispositivos da fase ficam fixos no mapa)" % id)
			continue
		# Posição em células; pode ser fracionária (o editor permite desligar o encaixe no grid).
		var cell := Vector2(float(d.posicao[0]), float(d.posicao[1]))
		if not MapGeometry.in_bounds(cell, level.map_size):
			errors.append("'%s' em %s está fora do mapa (%dx%d)" % [id, cell, level.map_size.x, level.map_size.y])
		elif MapGeometry.obstacle_at(cell, level.obstacles) != null:
			errors.append("'%s' em %s está em cima de um obstáculo" % [id, cell])
		level.devices.append({
			"id": id,
			"type": type,
			"name": str(d.get("nome", id)),
			"ip": ip,
			"ports": int(d.get("portas", -1)),
			"wifi_range_m": float(d.get("alcance", 0)),
			"fixed": true,
			"cell": cell,
		})

	if raw.has("pacotes"):
		errors.append("\"pacotes\" (lista de origem/destino) não é mais usado: os pacotes são sorteados. Use \"quantidade_pacotes\".")
	level.packet_count = int(raw.get("quantidade_pacotes", DEFAULT_PACKET_COUNT))
	level.min_servers = int(raw.get("servidores_minimos", 0))
	level.server_traffic_only = str(raw.get("trafego", "")) == "servidores"
	if level.server_traffic_only and maxi(level.fixed_server_count(), level.min_servers) == 0:
		errors.append("\"trafego\": \"servidores\" precisa de pelo menos um servidor (fixo ou em \"servidores_minimos\")")
	var computers := level.computer_count()
	var fixed_servers := level.fixed_server_count()
	if level.min_servers > fixed_servers and not level.sells_servers():
		errors.append("\"servidores_minimos\" é %d e o mapa tem %d servidor(es) fixo(s), mas nenhum servidor está à venda na \"loja\"" % [level.min_servers, fixed_servers])
	if computers == 0 or (computers == 1 and maxi(fixed_servers, level.min_servers) == 0):
		errors.append("o mapa precisa de pelo menos 2 computadores, ou 1 computador e um servidor (fixo ou obrigatório), para trocar pacotes")
	elif level.packet_count < level.min_endpoints():
		errors.append("\"quantidade_pacotes\" (%d) é menor que computadores + servidores (%d): cada um precisa enviar pelo menos 1 pacote" % [
			level.packet_count, level.min_endpoints()])
	if level.allowed_losses > level.total_packets():
		errors.append("\"perdas_permitidas\" (%d) é maior que o número de pacotes (%d)" % [level.allowed_losses, level.total_packets()])

	for e in raw.get("efeitos", []):
		var effect_id := str(e.get("tipo", ""))
		var effect := EffectRegistry.create(effect_id, e.get("parametros", {}))
		if effect == null:
			errors.append("efeito desconhecido '%s' (disponíveis: %s)" % [effect_id, EffectRegistry.ids()])
			continue
		errors.append_array(effect.validate(level))
		level.effects.append({ "tipo": effect_id, "parametros": effect.params })

	return level


## Cria os efeitos configurados de uma fase.
static func create_effects(level: LevelData) -> Array[LevelEffect]:
	var list: Array[LevelEffect] = []
	for e in level.effects:
		list.append(EffectRegistry.create(e.tipo, e.parametros))
	return list
