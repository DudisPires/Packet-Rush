class_name LevelLoader
extends RefCounted
## Lê um arquivo JSON de fase (res://levels/*.json) e transforma em LevelData.
## Se o arquivo tiver algum problema, mostra o erro no console do Godot
## (push_error) e devolve null.
##
## Formato do JSON (chaves em português):
## {
##   "nome": "Fase 1 - Cabo Direto",
##   "objetivo": "texto",
##   "conceitos": ["texto", ...],
##   "dica": "texto opcional",
##   "latencia_maxima": 50,          (ms)
##   "perdas_permitidas": 0,
##   "cabos_ideais": 1,              (3 estrelas com até esse nº de cabos)
##   "latencia_cabo": 10,            (opcional, ms por cabo)
##   "dispositivos": [
##     { "id": "pc1", "tipo": "computador", "nome": "PC 1",
##       "ip": "192.168.1.10", "posicao": [0, 0], "portas": 1 (opcional) }
##   ],
##   "pacotes": [ { "origem": "pc1", "destino": "pc2", "quantidade": 3 } ]
## }
## "posicao" é em células do grid (não em pixels).
## "tipo" pode ser: computador, switch, roteador, servidor.

const VALID_TYPES := ["computador", "switch", "roteador", "servidor"]


static func load_level(path: String) -> LevelData:
	if not FileAccess.file_exists(path):
		push_error("Fase não encontrada: %s" % path)
		return null

	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK:
		push_error("JSON inválido em %s (linha %d): %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("A raiz de %s precisa ser um objeto {}" % path)
		return null

	var raw: Dictionary = json.data
	var level := LevelData.new()
	level.name = str(raw.get("nome", "Fase sem nome"))
	level.objective = str(raw.get("objetivo", ""))
	for c in raw.get("conceitos", []):
		level.concepts.append(str(c))
	level.hint = str(raw.get("dica", ""))
	# Números do JSON chegam como float; convertemos para int.
	level.max_latency_ms = int(raw.get("latencia_maxima", 100))
	level.allowed_losses = int(raw.get("perdas_permitidas", 0))
	level.ideal_cables = int(raw.get("cabos_ideais", 1))
	level.cable_latency_ms = int(raw.get("latencia_cabo", 10))

	# --- Dispositivos ---
	for d in raw.get("dispositivos", []):
		var id := str(d.get("id", ""))
		var type := str(d.get("tipo", ""))
		var ip := str(d.get("ip", ""))
		var pos: Array = d.get("posicao", [0, 0])
		if id == "" or not level.find_device(id).is_empty():
			push_error("%s: dispositivo sem id ou com id repetido ('%s')" % [path, id])
			return null
		if type not in VALID_TYPES:
			push_error("%s: tipo inválido '%s' (use %s)" % [path, type, VALID_TYPES])
			return null
		if not IpUtils.is_valid_ip(ip):
			push_error("%s: IP inválido '%s' no dispositivo '%s'" % [path, ip, id])
			return null
		level.devices.append({
			"id": id,
			"type": type,
			"name": str(d.get("nome", id)),
			"ip": ip,
			"cell": Vector2i(int(pos[0]), int(pos[1])),
			"ports": int(d.get("portas", -1)),
		})

	# --- Pacotes ---
	for p in raw.get("pacotes", []):
		var src := str(p.get("origem", ""))
		var dst := str(p.get("destino", ""))
		if level.find_device(src).is_empty() or level.find_device(dst).is_empty():
			push_error("%s: pacote com origem/destino desconhecido (%s -> %s)" % [path, src, dst])
			return null
		level.packets.append({ "source": src, "destination": dst, "count": int(p.get("quantidade", 1)) })

	return level
