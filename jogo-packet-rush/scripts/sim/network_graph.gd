class_name NetworkGraph
extends RefCounted

var nodes := {}
var adjacency := {}
## Latência (ms) de cada ligação, pela chave de _edge_key(a, b).
var edge_latency := {}
## Ligações sem fio, pela mesma chave.
var wireless := {}


## wireless_links: pares [roteador, computador] dentro do alcance do Wi-Fi.
static func build(devices: Array[Device], cables: Array[Cable], wireless_links: Array, cable_latency_ms: int, wifi_latency_ms: int) -> NetworkGraph:
	var graph := NetworkGraph.new()
	for d in devices:
		graph.add_node(d.device_id, d.display_name, d.ip_address, d.device_type, d.latency_ms, d.down_reason)
	for c in cables:
		if c.is_cut() or not c.is_complete():
			continue
		# A fibra óptica tem atraso menor (latency_factor < 1).
		graph.add_edge(c.device_a.device_id, c.device_b.device_id, maxi(1, roundi(cable_latency_ms * c.latency_factor)))
	for link in wireless_links:
		graph.add_edge(link[0].device_id, link[1].device_id, wifi_latency_ms, true)
	return graph


func add_node(id: String, node_name: String, ip: String, type: Device.Type, latency_ms: int, down_reason := "") -> void:
	nodes[id] = { "name": node_name, "ip": ip, "type": type, "latency_ms": latency_ms, "down": down_reason }
	adjacency[id] = []


func add_edge(a: String, b: String, latency_ms: int, is_wireless := false) -> void:
	var key := _edge_key(a, b)
	if edge_latency.has(key):
		# Cabo e Wi-Fi entre os mesmos dois: vale a ligação mais rápida.
		if latency_ms < edge_latency[key]:
			edge_latency[key] = latency_ms
			wireless[key] = is_wireless
		return
	edge_latency[key] = latency_ms
	wireless[key] = is_wireless
	adjacency[a].append(b)
	adjacency[b].append(a)


func neighbors(id: String) -> Array:
	return adjacency.get(id, [])


func get_edge_latency(a: String, b: String) -> int:
	return edge_latency.get(_edge_key(a, b), 0)


func is_wireless(a: String, b: String) -> bool:
	return wireless.get(_edge_key(a, b), false)


func get_device_name(id: String) -> String:
	return nodes[id].name


func get_ip(id: String) -> String:
	return nodes[id].ip


func get_latency(id: String) -> int:
	return nodes[id].latency_ms


## Motivo de o dispositivo estar fora do ar ("" = funcionando).
func get_down_reason(id: String) -> String:
	return nodes[id].down


func is_down(id: String) -> bool:
	return nodes[id].down != ""


func is_router(id: String) -> bool:
	return nodes[id].type == Device.Type.ROUTER


func is_switch(id: String) -> bool:
	return nodes[id].type == Device.Type.SWITCH


func is_forwarder(id: String) -> bool:
	return is_router(id) or is_switch(id)


static func _edge_key(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]
