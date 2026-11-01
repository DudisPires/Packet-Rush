class_name LevelData
extends RefCounted
## Dados de uma fase, já lidos e validados a partir do JSON (veja LevelLoader).
## Usar uma classe (em vez de um Dictionary solto) deixa claro quais campos existem.

var name := ""
var objective := ""
var concepts: Array[String] = []
var hint := ""                 # dica mostrada no log ao iniciar a fase (opcional)
## Explicação de um conceito de redes, mostrada numa janela antes da fase.
var concept_title := ""
var concept_text := ""
## Tipos de dispositivo apresentados (e desbloqueados) nesta fase. Ex.: ["switch"]
var introduces: Array[String] = []
var max_latency_ms := 100      # latência máxima permitida por pacote
var allowed_losses := 0        # quantos pacotes podem se perder
var ideal_cables := 1          # nº de cabos para ganhar 3 estrelas
var cable_latency_ms := 10     # latência de cada cabo percorrido

## Estoque de dispositivos da fase. Cada um:
## { id, type, name, ip, ports: int (-1 = padrão do tipo),
##   required: bool  -> precisa estar na rede para transmitir,
##   fixed: bool     -> já vem posicionado pela fase (não pode mover/remover),
##   cell: Vector2i  -> posição no grid (só para os fixos) }
var devices: Array[Dictionary] = []
## Cada envio: { source: id, destination: id, count: int }
var packets: Array[Dictionary] = []


## Total de pacotes que a fase manda transmitir.
func total_packets() -> int:
	var total := 0
	for p in packets:
		total += p.count
	return total


func find_device(id: String) -> Dictionary:
	for d in devices:
		if d.id == id:
			return d
	return {}


## Estrelas pela eficiência: menos cabos = mais estrelas.
## Até "cabos_ideais" = 3, um cabo a mais = 2, mais que isso = 1.
func stars_for_cables(cable_count: int) -> int:
	if cable_count <= ideal_cables:
		return 3
	if cable_count == ideal_cables + 1:
		return 2
	return 1
