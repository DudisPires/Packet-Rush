extends LevelEffect
## Ataque hacker DDoS: um servidor aleatório (entre os comprados) sai do ar durante parte
## da transmissão. Pacotes enviados para ele nesse período são perdidos.
## Com "intervalo_pacotes" > 0 os ataques se repetem: quando um termina, o próximo
## começa depois desse número de pacotes (a chance é sorteada de novo a cada ataque).

var _target: Device
var _end_packet := 0
## Pacote em que o próximo ataque tenta começar (-1 = não haverá mais ataques).
var _next_start := -1


func get_id() -> String:
	return "ataque_ddos"


func get_display_name() -> String:
	return "Ataque DDoS"


func get_description() -> String:
	return "Hackers podem inundar um servidor de requisições falsas (ataque DDoS) e derrubá-lo durante a transmissão. Pacotes enviados a ele nesse período se perdem."


func get_param_defs() -> Array:
	return [
		{ "chave": "chance", "rotulo": "Chance de acontecer (%)", "tipo": "int", "padrao": 100, "min": 0, "max": 100, "passo": 5,
			"ajuda": "Sorteada a cada ataque." },
		{ "chave": "pacote_inicio", "rotulo": "Começa no pacote nº", "tipo": "int", "padrao": 3, "min": 1, "max": 500, "passo": 1,
			"ajuda": "O primeiro ataque começa antes desse pacote sair." },
		{ "chave": "duracao_pacotes", "rotulo": "Dura quantos pacotes", "tipo": "int", "padrao": 2, "min": 0, "max": 500, "passo": 1,
			"ajuda": "0 = até o fim da transmissão (aí não há próximo ataque)." },
		{ "chave": "intervalo_pacotes", "rotulo": "Intervalo entre ataques (pacotes)", "tipo": "int", "padrao": 0, "min": 0, "max": 500, "passo": 1,
			"ajuda": "0 = um ataque só. Ex.: 5 = quando um ataque acaba, o próximo começa 5 pacotes depois." },
	]


func on_transmission_start(_ctx: EffectContext) -> void:
	_target = null
	_end_packet = 0
	_next_start = param("pacote_inicio")


func before_packet(ctx: EffectContext, packet_number: int) -> void:
	if _target != null and _end_packet > 0 and packet_number == _end_packet:
		ctx.restore_device(_target)
		ctx.notify("O ataque DDoS terminou: %s voltou a funcionar." % _target.display_name, ControlPanelLog.Kind.SUCCESS)
		_target = null
		_end_packet = 0
		_schedule_next(packet_number)
	if _target == null and packet_number == _next_start:
		if not roll(ctx, param("chance")):
			_schedule_next(packet_number)
			return
		_target = ctx.pick_device("", "servidor")
		if _target == null:
			_schedule_next(packet_number)
			return
		ctx.take_down(_target, "ataque DDoS")
		var duration: int = param("duracao_pacotes")
		_end_packet = packet_number + duration if duration > 0 else 0
		ctx.notify("ATAQUE DDoS! %s está recebendo milhares de requisições falsas e saiu do ar." % _target.display_name, ControlPanelLog.Kind.ERROR)


func _schedule_next(packet_number: int) -> void:
	var interval: int = param("intervalo_pacotes")
	_next_start = packet_number + interval if interval > 0 else -1
