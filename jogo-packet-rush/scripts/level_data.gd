class_name LevelData
extends RefCounted

var name := ""
var objective := ""
var concepts: Array[String] = []
var hint := ""
var concept_title := ""
var concept_text := ""
var introduces: Array[String] = []
var max_latency_ms := 100
var allowed_losses := 0
var ideal_cables := 1
var cable_latency_ms := 10

var devices: Array[Dictionary] = []
var packets: Array[Dictionary] = []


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


func stars_for_cables(cable_count: int) -> int:
	if cable_count <= ideal_cables:
		return 3
	if cable_count == ideal_cables + 1:
		return 2
	return 1
