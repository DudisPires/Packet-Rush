extends LevelEffect
## Interferência eletromagnética: reduz o alcance do Wi-Fi de todos os roteadores
## durante a fase inteira (máquinas industriais, micro-ondas, paredes de metal...).


func get_id() -> String:
	return "interferencia"


func get_display_name() -> String:
	return "Interferência eletromagnética"


func get_description() -> String:
	return "Há muita interferência eletromagnética no local: o sinal Wi-Fi dos roteadores alcança uma distância menor."


func get_param_defs() -> Array:
	return [
		{ "chave": "reducao_alcance", "rotulo": "Redução do alcance (%)", "tipo": "int", "padrao": 50, "min": 0, "max": 90, "passo": 5,
			"ajuda": "50 = o Wi-Fi alcança metade da distância normal." },
	]


func on_level_start(ctx: EffectContext) -> void:
	var reduction: int = param("reducao_alcance")
	ctx.set_wifi_range_multiplier(1.0 - reduction / 100.0)
	ctx.notify("Interferência eletromagnética: o alcance do Wi-Fi está %d%% menor nesta fase." % reduction)
