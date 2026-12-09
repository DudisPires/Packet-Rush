class_name NetworkSimulator
extends RefCounted


class RouteResult:
	var success := false
	var path: Array[String] = []
	var latency_ms := 0
	var reason := ""


static func find_route(graph: NetworkGraph, src: String, dst: String) -> RouteResult:
	var result := RouteResult.new()
	var needs_router := not IpUtils.same_subnet_24(graph.get_ip(src), graph.get_ip(dst))

	if graph.is_down(src):
		result.path.assign([src])
		result.reason = "%s está fora do ar (%s) e não consegue enviar o pacote." % [graph.get_device_name(src), graph.get_down_reason(src)]
		return result

	var path := _bfs(graph, src, dst, needs_router, false)
	if not path.is_empty() and graph.is_down(dst):
		# O pacote chega até o vizinho do destino e é perdido ali.
		result.path = path.slice(0, path.size() - 1)
		result.reason = "%s está fora do ar (%s): o pacote chegou até %s e foi perdido." % [
			graph.get_device_name(dst), graph.get_down_reason(dst), graph.get_device_name(path[path.size() - 2])]
		return result
	if not path.is_empty():
		result.success = true
		result.path = path
		result.latency_ms = route_latency(graph, path)
		return result

	var src_name := graph.get_device_name(src)
	var dst_name := graph.get_device_name(dst)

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

	if graph.neighbors(src).is_empty():
		result.path.assign([src])
		result.reason = "%s não tem nenhuma conexão (cabo ou Wi-Fi), então o pacote não tem por onde sair." % src_name
		return result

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
		result.reason = where + "%s não tem nenhuma conexão (cabo ou Wi-Fi), então não há como entregar o pacote a ele." % dst_name
	else:
		var detail := "não existe ligação (cabos ou Wi-Fi) até %s. Verifique as conexões." % dst_name
		if where == "":
			detail = detail[0].to_upper() + detail.substr(1)
		result.reason = where + detail
	return result


## Soma a latência de cada ligação (cabo ou Wi-Fi) e de cada switch/roteador no caminho.
static func route_latency(graph: NetworkGraph, path: Array[String]) -> int:
	var total := 0
	for i in range(1, path.size()):
		total += graph.get_edge_latency(path[i - 1], path[i])
	for i in range(1, path.size() - 1):
		total += graph.get_latency(path[i])
	return total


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
			continue

		if node != src and not (hosts_forward or graph.is_forwarder(node)):
			continue
		if node != src and graph.is_down(node):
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


static func _rebuild_path(parent: Dictionary, end_state: Array) -> Array[String]:
	var path: Array[String] = []
	var state = end_state
	while state != null:
		path.push_front(state[0])
		state = parent[_key(state[0], state[1])]
	return path


static func _cut_at_first_switch(graph: NetworkGraph, path: Array[String]) -> Array[String]:
	for i in path.size():
		if graph.is_switch(path[i]):
			return path.slice(0, i + 1)
	return path.slice(0, 1)
