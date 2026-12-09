class_name LevelData
extends RefCounted

var name := ""
var objective := ""
var concepts: Array[String] = []
var hint := ""
var concept_title := ""
var concept_text := ""
## Tipos apresentados nesta fase: janela explicativa e liberação animada na Loja.
var introduces: Array[String] = []
## Tipos já liberados na Loja desde o início, sem apresentação ("desbloqueados").
var unlocked: Array[String] = []
## A fase traz a lista "desbloqueados"? Sem ela (fases antigas), vale o que as fases
## anteriores da campanha apresentaram.
var has_unlocked_list := false
var max_latency_ms := 100
var allowed_losses := 0
var cable_latency_ms := 10

## Dinheiro disponível para comprar equipamentos e cabos.
var budget := 1000
## Gasto máximo para 3 estrelas.
var ideal_cost := 0
## Gasto máximo para 2 estrelas.
var good_cost := 0
## Ids do catálogo (levels/catalogo.json) à venda nesta fase. Vazio = tudo que estiver
## liberado (apresentado ou desbloqueado) fica à venda.
var shop: Array[String] = []
## Preços só desta fase: { id_do_item: preço, "cabo_ethernet_por_metro": preço }.
## O que não estiver aqui usa o preço padrão do catálogo.
var price_overrides := {}
## Efeitos especiais: [{ "tipo": id, "parametros": {...} }] (ver scripts/effects/).
var effects: Array[Dictionary] = []

## Tipos que enviam e recebem pacotes.
const ENDPOINT_TYPES := ["computador", "servidor"]

## Dispositivos fixos do cenário (computadores, e switches/roteadores já instalados).
## Servidores não ficam aqui: o jogador compra na Loja.
var devices: Array[Dictionary] = []
## "Distâncias grandes": cada quadrado vale mais metros e os equipamentos aparecem
## menores (para caber uma rede maior, como a de um bairro ou de uma cidade).
const BIG_DISTANCE_METERS := 10.0
const BIG_DEVICE_SCALE := 0.6
var big_distances := false
## Quantos metros cada quadrado do grid vale nesta fase.
var meters_per_cell := 1.0
## Tamanho dos equipamentos no mapa (1 = normal; menor em "distâncias grandes").
var device_scale := 1.0
## Área jogável em células (dispositivos vão de 1 até largura/altura).
var map_size := MapGeometry.DEFAULT_SIZE
## Obstáculos físicos (paredes-linha e blocos), no formato de MapGeometry.
## Bloqueiam dispositivos, cabos e o sinal Wi-Fi.
var obstacles: Array[Dictionary] = []
## Quantos pacotes cada transmissão envia. Origem e destino de cada um são sorteados.
var packet_count := 30
## Quantos servidores precisam estar na rede (contando os fixos da fase e os comprados).
var min_servers := 0
## Tráfego cliente-servidor: os computadores só trocam pacotes com servidores (nada de
## computador -> computador). JSON: "trafego": "servidores".
var server_traffic_only := false


## Pacotes de uma transmissão: a quantidade da fase, ou mais se houver mais
## computadores e servidores do que isso (cada um envia pelo menos 1).
func packets_for(endpoint_count: int) -> int:
	return maxi(packet_count, endpoint_count)


## Pacotes esperados com o mínimo de servidores (usado nas validações e no card).
func total_packets() -> int:
	return packets_for(min_endpoints())


func computer_count() -> int:
	return devices.filter(func(d): return d.type == "computador").size()


## Servidores colocados pelo criador da fase (fixos no mapa).
func fixed_server_count() -> int:
	return devices.filter(func(d): return d.type == "servidor").size()


## Menor número de computadores + servidores que vai estar na rede.
func min_endpoints() -> int:
	return computer_count() + maxi(fixed_server_count(), min_servers)


## Item à venda nesta fase: os marcados em "loja"; com a loja vazia, todos. Em ambos os
## casos só dá para comprar se o tipo estiver liberado (apresentado ou desbloqueado).
func is_for_sale(item_id: String) -> bool:
	var devices_shop := device_shop()
	return devices_shop.is_empty() or item_id in devices_shop


## Itens da "loja" sem a fibra: a fibra não conta para "loja vazia = vende tudo".
func device_shop() -> Array:
	return shop.filter(func(id): return id != Catalog.CABLE_FIBER_SHOP_ID)


## Algum item deste tipo está à venda e o tipo está liberado em `released_types`?
func sells_type(type: String, released_types: Array) -> bool:
	if type not in released_types:
		return false
	return Catalog.items().any(func(item): return item.tipo == type and is_for_sale(item.id))


func sells_servers() -> bool:
	if device_shop().is_empty():
		# Loja vazia vende tudo que estiver liberado. Sem a lista "desbloqueados" (fase
		# antiga), a liberação vem das fases anteriores e não dá para saber aqui.
		return not has_unlocked_list or "servidor" in unlocked or "servidor" in introduces
	return device_shop().any(func(id): return Catalog.get_item(id).get("tipo", "") == "servidor")


## Destinos possíveis para um remetente: computador -> outro computador ou servidor;
## servidor -> computador (servidor não envia para servidor). Com server_only (tráfego
## cliente-servidor), computador só envia para servidor.
## endpoints: [{ "id", "type" }] dos computadores e servidores na rede.
static func destinations_for(sender: Dictionary, endpoints: Array, server_only := false) -> Array:
	return endpoints.filter(func(d):
		if d.id == sender.id:
			return false
		if sender.type == "servidor":
			return d.type != "servidor"
		return d.type == "servidor" or not server_only)


## Sorteia os pacotes de uma transmissão: [{ "source", "destination" }].
## endpoints: computadores e servidores que estão na rede agora (fixos + comprados).
## Primeiro cada um envia 1 pacote (em ordem aleatória); o resto sai de remetentes
## sorteados. O destino de cada pacote também é sorteado.
func generate_packets(rng: RandomNumberGenerator, endpoints: Array) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var all_senders := endpoints.filter(func(d): return not destinations_for(d, endpoints, server_traffic_only).is_empty())
	if all_senders.is_empty():
		return list
	var order: Array = all_senders.duplicate()
	_shuffle(order, rng)
	var total := packets_for(all_senders.size())
	while order.size() < total:
		order.append(all_senders[rng.randi_range(0, all_senders.size() - 1)])
	for i in total:
		var source: Dictionary = order[i]
		var options := destinations_for(source, endpoints, server_traffic_only)
		list.append({ "source": source.id, "destination": options[rng.randi_range(0, options.size() - 1)].id })
	return list


static func _shuffle(array: Array, rng: RandomNumberGenerator) -> void:
	for i in range(array.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = array[i]
		array[i] = array[j]
		array[j] = tmp


func find_device(id: String) -> Dictionary:
	for d in devices:
		if d.id == id:
			return d
	return {}


func item_price(item_id: String) -> int:
	if price_overrides.has(item_id):
		return int(price_overrides[item_id])
	return int(Catalog.get_item(item_id).get("preco", 0))


func cable_price_per_meter() -> int:
	if price_overrides.has(Catalog.CABLE_PRICE_KEY):
		return int(price_overrides[Catalog.CABLE_PRICE_KEY])
	return Catalog.cable_price_per_meter()


## Preço do metro de um tipo de cabo nesta fase (Catalog.CABLE_ETHERNET ou CABLE_FIBER).
func cable_price(cable_type: String) -> int:
	if cable_type != Catalog.CABLE_FIBER:
		return cable_price_per_meter()
	if price_overrides.has(Catalog.CABLE_FIBER_PRICE_KEY):
		return int(price_overrides[Catalog.CABLE_FIBER_PRICE_KEY])
	return Catalog.fiber_price_per_meter()


## Custo fixo de cada cabo deste tipo nesta fase (o Ethernet não tem; a fibra tem).
func cable_initial(cable_type: String) -> int:
	if cable_type != Catalog.CABLE_FIBER:
		return 0
	if price_overrides.has(Catalog.CABLE_FIBER_INITIAL_KEY):
		return int(price_overrides[Catalog.CABLE_FIBER_INITIAL_KEY])
	return Catalog.fiber_initial_price()


## A fibra óptica está à venda nesta fase? Só quando a "loja" tem "cabo_fibra" (as
## fases antigas, com a loja vazia, não vendem fibra).
func sells_fiber() -> bool:
	return Catalog.CABLE_FIBER_SHOP_ID in shop


## Adicional por metro de cabo dentro de paredes.
func cable_wall_price_per_meter() -> int:
	if price_overrides.has(Catalog.CABLE_WALL_PRICE_KEY):
		return int(price_overrides[Catalog.CABLE_WALL_PRICE_KEY])
	return Catalog.cable_wall_price_per_meter()


func stars_for_cost(cost: int) -> int:
	if cost <= ideal_cost:
		return 3
	if cost <= good_cost:
		return 2
	return 1
