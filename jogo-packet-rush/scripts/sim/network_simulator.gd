class_name NetworkSimulator
extends RefCounted
## Regras da rede e busca de rota. Lógica pura: recebe um NetworkGraph e
## devolve um RouteResult dizendo se o pacote chega, por onde passa, quanto
## demora e — se falhar — o motivo explicado de forma didática.
##
## Regras (simplificadas para o jogo):
## 1. Computadores e servidores não repassam pacotes; só switches e roteadores.
## 2. Switch só encaminha dentro da mesma sub-rede (/24).
## 3. Para origem e destino em sub-redes diferentes, a rota precisa passar por
##    pelo menos um roteador.
## 4. Latência = (nº de cabos x latência do cabo) + latência de cada
##    dispositivo intermediário (switch/roteador).


## Resultado do roteamento de um pacote.
class RouteResult:
	var success := false
	## Ids dos dispositivos percorridos, da origem até o destino.
	## Em caso de falha: até o ponto onde o pacote é descartado.
	var path: Array[String] = []
	var latency_ms := 0
	## Explicação didática da falha (vazio se deu certo).
	var reason := ""


static func find_route(graph: NetworkGraph, src: String, dst: String, cable_latency_ms: int) -> RouteResult:
	var result := RouteResult.new()
	var needs_router := not IpUtils.same_subnet_24(graph.get_ip(src), graph.get_ip(dst))

	# Tentativa normal: respeitando todas as regras.
	var path := _bfs(graph, src, dst, needs_router, false)
	if not path.is_empty():
		result.success = true
		result.path = path
		result.latency_ms = route_latency(graph, path, cable_latency_ms)
		return result

	# Não achou rota válida. Agora descobrimos POR QUE, para explicar ao jogador.
	var src_name := graph.get_device_name(src)
	var dst_name := graph.get_device_name(dst)

	# a) Existe caminho, mas sem roteador entre redes diferentes?
	if needs_router:
		var no_router_path := _bfs(graph, src, dst, false, false)
		if not no_router_path.is_empty():
			result.path = _cut_at_first_switch(graph, no_router_path)
			result.reason = ("%s (%s) e %s (%s) estão em redes diferentes (%s e %s). "
				+ "O switch só entrega pacotes dentro da mesma rede; para ir de uma rede a outra "
				+ "o pacote precisa passar por um roteador.") % [
				src_name, graph.get_ip(src), dst_name, graph.get_ip(dst),
				IpUtils.network_24(graph.get_ip(src)), IpUtils.network_24(graph.get_ip(dst))]
			return result

	# b) Existiria caminho se computadores/servidores repassassem pacotes?
	var through_hosts := _bfs(graph, src, dst, needs_router, true)
	if not through_hosts.is_empty():
		for i in range(1, through_hosts.size() - 1):
			var id := through_hosts[i]
			if not graph.is_forwarder(id):
				result.path = through_hosts.slice(0, i + 1)
				result.reason = ("O caminho até %s passaria por %s, mas computadores e servidores "
					+ "não repassam pacotes de outros dispositivos. Use um switch para interligar "
					+ "vários equipamentos.") % [dst_name, graph.get_device_name(id)]
				return result

	# c) Não há ligação física até o destino.
	if graph.neighbors(src).is_empty():
		result.path.assign([src])
		result.reason = "%s não tem nenhum cabo ligado, então o pacote não tem por onde sair." % src_name
		return result

	# O pacote sai mesmo assim: vai até o primeiro switch/roteador ligado à
	# origem e é perdido lá, porque dali não há caminho até o destino.
	var first_hop := ""
	for next in graph.neighbors(src):
		if graph.is_forwarder(next):
			first_hop = next
			break
	if first_hop == "":
		result.path.assign([src])
	else:
		result.path.assign([src, first_hop])

	var where := ""
	if first_hop != "":
		where = "O pacote saiu de %s e chegou ao %s, mas foi perdido: " % [src_name, graph.get_device_name(first_hop)]
	if graph.neighbors(dst).is_empty():
		result.reason = where + "%s não tem nenhum cabo ligado, então não há como entregar o pacote a ele." % dst_name
	else:
		var detail := "não existe ligação física (cabos) até %s. Verifique as conexões." % dst_name
		if where == "":
			detail = detail[0].to_upper() + detail.substr(1)
		result.reason = where + detail
	return result


## Soma a latência de uma rota: cada cabo + cada dispositivo intermediário.
static func route_latency(graph: NetworkGraph, path: Array[String], cable_latency_ms: int) -> int:
	var total := (path.size() - 1) * cable_latency_ms
	for i in range(1, path.size() - 1):
		total += graph.get_latency(path[i])
	return total


## Busca em largura (BFS) da origem ao destino. Como a BFS visita os vizinhos
## "em camadas", o primeiro caminho encontrado é o com menos saltos.
##
## O estado da busca é (dispositivo, já_passou_por_roteador), porque o mesmo
## dispositivo pode ser visitado antes e depois de passar por um roteador.
## - needs_router: só aceita chegar ao destino depois de passar por um roteador.
## - hosts_forward: finge que computadores/servidores repassam pacotes
##   (usado só para diagnosticar o erro).
static func _bfs(graph: NetworkGraph, src: String, dst: String, needs_router: bool, hosts_forward: bool) -> Array[String]:
	var start := [src, false]
	var queue: Array = [start]
	var parent := { _key(src, false): null }

	while not queue.is_empty():
		var state: Array = queue.pop_front()
		var node: String = state[0]
		var routed: bool = state[1]

		if node == dst:
			if routed or not needs_router:
				return _rebuild_path(parent, state)
			continue  # chegou sem roteador: não serve, e o destino não repassa.

		# Só a origem e os dispositivos que encaminham podem "passar adiante".
		if node != src and not (hosts_forward or graph.is_forwarder(node)):
			continue

		for next in graph.neighbors(node):
			var next_routed: bool = routed or graph.is_router(next)
			var key := _key(next, next_routed)
			if parent.has(key):
				continue
			var next_state := [next, next_routed]
			parent[key] = state
			queue.append(next_state)

	return []


static func _key(id: String, routed: bool) -> String:
	return "%s|%s" % [id, routed]


## Volta pelos "pais" do estado final até a origem, montando o caminho.
static func _rebuild_path(parent: Dictionary, end_state: Array) -> Array[String]:
	var path: Array[String] = []
	var state = end_state
	while state != null:
		path.push_front(state[0])
		state = parent[_key(state[0], state[1])]
	return path


## Para mostrar onde o pacote morre: corta o caminho no primeiro switch
## (é ele que descarta o pacote de outra rede). Sem switch, morre na origem.
static func _cut_at_first_switch(graph: NetworkGraph, path: Array[String]) -> Array[String]:
	for i in path.size():
		if graph.is_switch(path[i]):
			return path.slice(0, i + 1)
	return path.slice(0, 1)
