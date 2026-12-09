extends LevelEffect
## Rompimento de cabo (obras na cidade): um cabo aleatório da rede do jogador deixa de
## funcionar por um tempo. Pode atingir só cabos de fibra óptica e se repetir.
## Redes com caminhos alternativos (redundância) continuam entregando os pacotes.

var _cable: Cable
var _end_packet := 0
## Pacote em que o próximo rompimento tenta acontecer (-1 = não haverá mais).
var _next_start := -1


func get_id() -> String:
	return "rompimento_cabo"


func get_display_name() -> String:
	return "Obras: rompimento de cabo"


func get_description() -> String:
	if param("so_fibra"):
		return "Há obras na cidade e as escavações podem romper cabos de fibra óptica durante a transmissão. Cabos Ethernet não são atingidos. Ter um caminho alternativo evita a perda de pacotes."
	return "Obras na região podem romper um dos seus cabos durante a transmissão. Ter um caminho alternativo evita a perda de pacotes."


func get_param_defs() -> Array:
	return [
		{ "chave": "chance", "rotulo": "Chance de acontecer (%)", "tipo": "int", "padrao": 100, "min": 0, "max": 100, "passo": 5,
			"ajuda": "Sorteada a cada rompimento." },
		{ "chave": "pacote_inicio", "rotulo": "Rompe no pacote nº", "tipo": "int", "padrao": 2, "min": 1, "max": 500, "passo": 1,
			"ajuda": "O primeiro cabo rompe antes desse pacote sair." },
		{ "chave": "duracao_pacotes", "rotulo": "Fica rompido por quantos pacotes", "tipo": "int", "padrao": 0, "min": 0, "max": 500, "passo": 1,
			"ajuda": "0 = até o fim da transmissão (aí não há próximo rompimento)." },
		{ "chave": "intervalo_pacotes", "rotulo": "Intervalo entre rompimentos (pacotes)", "tipo": "int", "padrao": 0, "min": 0, "max": 500, "passo": 1,
			"ajuda": "0 = um rompimento só. Ex.: 6 = quando um cabo é consertado, outro rompe 6 pacotes depois." },
		{ "chave": "so_fibra", "rotulo": "Só cabos de fibra óptica", "tipo": "bool", "padrao": false,
			"ajuda": "Marcado: as obras só rompem fibra (o Ethernet fica a salvo)." },
		{ "chave": "apenas_infraestrutura", "rotulo": "Só cabos entre switches e roteadores", "tipo": "bool", "padrao": false,
			"ajuda": "Marcado: rompe só cabos entre switches e roteadores, nunca o de um computador ou servidor (que têm 1 porta e não teriam caminho alternativo). Se a rede não tiver nenhum desses cabos, sorteia entre todos." },
	]


func on_transmission_start(_ctx: EffectContext) -> void:
	_cable = null
	_end_packet = 0
	_next_start = param("pacote_inicio")


func before_packet(ctx: EffectContext, packet_number: int) -> void:
	if _cable != null and _end_packet > 0 and packet_number == _end_packet:
		ctx.restore_cable(_cable)
		ctx.notify("O cabo entre %s e %s foi consertado." % [_name(_cable.device_a), _name(_cable.device_b)], ControlPanelLog.Kind.SUCCESS)
		_cable = null
		_end_packet = 0
		_schedule_next(packet_number)
	if _cable == null and packet_number == _next_start:
		if not roll(ctx, param("chance")):
			_schedule_next(packet_number)
			return
		_cable = ctx.pick_cable(param("apenas_infraestrutura"), param("so_fibra"))
		if _cable == null:
			_schedule_next(packet_number)
			return
		ctx.cut_cable(_cable, "rompido")
		var duration: int = param("duracao_pacotes")
		_end_packet = packet_number + duration if duration > 0 else 0
		var kind := "de fibra " if _cable.cable_type == Catalog.CABLE_FIBER else ""
		ctx.notify("OBRAS! O cabo %sentre %s e %s foi rompido." % [kind, _name(_cable.device_a), _name(_cable.device_b)], ControlPanelLog.Kind.ERROR)


func _schedule_next(packet_number: int) -> void:
	var interval: int = param("intervalo_pacotes")
	_next_start = packet_number + interval if interval > 0 else -1


func _name(device: Device) -> String:
	return device.display_name if device else "?"
