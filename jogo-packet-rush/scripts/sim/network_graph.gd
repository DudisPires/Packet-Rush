class_name NetworkGraph
extends RefCounted
## Grafo da rede montado a partir dos dispositivos e cabos da fase.
## Vértices = dispositivos (pelo id); arestas = cabos (não direcionadas).
## É só dados: não guarda referências para nós da cena, então pode ser
## usado/testado sem a interface.

## id -> { name, ip, type (Device.Type), latency_ms }
var nodes := {}
## id -> Array de ids vizinhos (lista de adjacência)
var adjacency := {}


## Monta o grafo a partir do que está na NetworkArea.
static func build(devices: Array[Device], cables: Array[Cable]) -> NetworkGraph:
	var graph := NetworkGraph.new()
	for d in devices:
		graph.add_node(d.device_id, d.display_name, d.ip_address, d.device_type, d.latency_ms)
	for c in cables:
		graph.add_edge(c.device_a.device_id, c.device_b.device_id)
	return graph


func add_node(id: String, node_name: String, ip: String, type: Device.Type, latency_ms: int) -> void:
	nodes[id] = { "name": node_name, "ip": ip, "type": type, "latency_ms": latency_ms }
	adjacency[id] = []


func add_edge(a: String, b: String) -> void:
	adjacency[a].append(b)
	adjacency[b].append(a)


func neighbors(id: String) -> Array:
	return adjacency.get(id, [])


func get_device_name(id: String) -> String:
	return nodes[id].name


func get_ip(id: String) -> String:
	return nodes[id].ip


func get_latency(id: String) -> int:
	return nodes[id].latency_ms


func is_router(id: String) -> bool:
	return nodes[id].type == Device.Type.ROUTER


func is_switch(id: String) -> bool:
	return nodes[id].type == Device.Type.SWITCH


## Só switches e roteadores repassam pacotes de outros dispositivos.
func is_forwarder(id: String) -> bool:
	return is_router(id) or is_switch(id)
