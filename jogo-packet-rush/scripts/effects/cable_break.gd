extends LevelEffect
## Rompimento de cabo: um cabo aleatório da rede do jogador deixa de funcionar.
## Redes com caminhos alternativos (redundância) continuam entregando os pacotes.

var _cable: Cable
var _end_packet := 0


func get_id() -> String:
	return "rompimento_cabo"


func get_display_name() -> String:
	return "Rompimento de cabo"


func get_description() -> String:
	return "Obras na região podem romper um dos seus cabos durante a transmissão. Ter um caminho alternativo evita a perda de pacotes."


func get_param_defs() -> Array:
	return [
		{ "chave": "chance", "rotulo": "Chance de acontecer (%)", "tipo": "int", "padrao": 100, "min": 0, "max": 100, "passo": 5,
			"ajuda": "Sorteada a cada transmissão." },
		{ "chave": "pacote_inicio", "rotulo": "Rompe no pacote nº", "tipo": "int", "padrao": 2, "min": 1, "max": 500, "passo": 1,
			"ajuda": "O cabo rompe antes desse pacote sair." },
		{ "chave": "duracao_pacotes", "rotulo": "Fica rompido por quantos pacotes", "tipo": "int", "padrao": 0, "min": 0, "max": 500, "passo": 1,
			"ajuda": "0 = até o fim da transmissão." },
		{ "chave": "apenas_infraestrutura", "rotulo": "Só cabos entre switches e roteadores", "tipo": "bool", "padrao": false,
			"ajuda": "Marcado: rompe só cabos entre switches e roteadores, nunca o de um computador ou servidor (que têm 1 porta e não teriam caminho alternativo). Se a rede não tiver nenhum desses cabos, sorteia entre todos." },
	]


func on_transmission_start(_ctx: EffectContext) -> void:
	_cable = null


func before_packet(ctx: EffectContext, packet_number: int) -> void:
	if _cable == null and packet_number == param("pacote_inicio"):
		if not roll(ctx, param("chance")):
			return
		_cable = ctx.pick_cable(param("apenas_infraestrutura"))
		if _cable == null:
			return
		ctx.cut_cable(_cable, "rompido")
		var duration: int = param("duracao_pacotes")
		_end_packet = packet_number + duration if duration > 0 else 0
		ctx.notify("ROMPIMENTO DE CABO! O cabo entre %s e %s foi rompido." % [_cable.device_a.display_name, _cable.device_b.display_name], ControlPanelLog.Kind.ERROR)
	elif _cable != null and _end_packet > 0 and packet_number == _end_packet:
		ctx.restore_cable(_cable)
		ctx.notify("O cabo entre %s e %s foi consertado." % [_cable.device_a.display_name, _cable.device_b.display_name], ControlPanelLog.Kind.SUCCESS)
		_end_packet = 0
