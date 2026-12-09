class_name EffectContext
extends RefCounted
## O que um efeito pode ver e mudar na fase. Os efeitos só mexem na rede por aqui,
## assim as regras ficam num lugar só e tudo é desfeito ao fim da transmissão.

var level: LevelData
var area: NetworkArea
var rng := RandomNumberGenerator.new()
var _log: Callable


func _init(level_data: LevelData, network_area: NetworkArea, log_callable: Callable) -> void:
	level = level_data
	area = network_area
	_log = log_callable
	rng.randomize()


func notify(text: String, kind := ControlPanelLog.Kind.WARNING) -> void:
	if _log.is_valid():
		_log.call(text, kind)


func devices_of_type(type_name: String) -> Array[Device]:
	var list: Array[Device] = []
	for device in area.get_devices():
		if type_name == "" or device.get_type_name() == type_name:
			list.append(device)
	return list


## Dispositivos funcionando de um tipo ("" = todos).
func working_devices_of_type(type_name: String) -> Array[Device]:
	return devices_of_type(type_name).filter(func(d): return not d.is_down())


## Escolhe o alvo de um efeito: o id indicado, ou um aleatório entre os que funcionam.
func pick_device(device_id: String, type_name: String) -> Device:
	if device_id != "":
		return area.get_device_by_id(device_id)
	var options := working_devices_of_type(type_name)
	if options.is_empty():
		return null
	return options[rng.randi_range(0, options.size() - 1)]


## Sorteia um cabo funcionando. only_infrastructure: prefere cabos entre switches e
## roteadores; se a rede não tiver nenhum, sorteia entre todos. only_fiber: só cabos de
## fibra óptica.
func pick_cable(only_infrastructure := false, only_fiber := false) -> Cable:
	var options := area.get_cables().filter(func(c):
		return not c.is_cut() and c.is_complete() and (not only_fiber or c.cable_type == Catalog.CABLE_FIBER))
	if only_infrastructure:
		var infrastructure := options.filter(func(c): return _is_infrastructure(c))
		if not infrastructure.is_empty():
			options = infrastructure
	if options.is_empty():
		return null
	return options[rng.randi_range(0, options.size() - 1)]


func _is_infrastructure(cable: Cable) -> bool:
	return cable.device_a.is_forwarder() and cable.device_b.is_forwarder()


## Deixa um dispositivo fora do ar até restore_device() ou o fim da transmissão.
func take_down(device: Device, reason: String) -> void:
	device.down_reason = reason


func restore_device(device: Device) -> void:
	device.down_reason = ""


func cut_cable(cable: Cable, reason: String) -> void:
	cable.cut_reason = reason


func restore_cable(cable: Cable) -> void:
	cable.cut_reason = ""


## Multiplica o alcance de todos os roteadores (ex.: 0.5 = metade). Vale a fase toda.
func set_wifi_range_multiplier(value: float) -> void:
	area.wifi_range_multiplier = value


## Desfaz falhas temporárias (dispositivos fora do ar, cabos rompidos).
func clear_failures() -> void:
	for device in area.get_devices():
		device.down_reason = ""
	for cable in area.get_cables():
		cable.cut_reason = ""
