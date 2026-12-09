class_name LevelEffect
extends RefCounted
## Base de todo efeito especial de fase (ataque hacker, rompimento de cabo...).
##
## Para criar um efeito novo:
##   1. Crie um script em scripts/effects/ com `extends LevelEffect`.
##   2. Sobrescreva get_id(), get_display_name(), get_description(), get_param_defs()
##      e os ganchos que precisar (on_level_start, before_packet...).
##   3. Registre o script em EffectRegistry.SCRIPTS.
## O editor de fases monta o formulário sozinho a partir de get_param_defs().
##
## Cada parâmetro em get_param_defs() é um Dictionary:
##   "chave": nome no JSON          "rotulo": texto no editor
##   "tipo": "int" | "float" | "bool" | "texto" | "dispositivo"
##   "padrao": valor padrão         "min"/"max"/"passo": limites (int/float)
##   "filtro_tipo": para "dispositivo", o tipo aceito (ex.: "servidor"); "" = qualquer.
##                  O valor é o id do dispositivo, ou "" para escolher um aleatório.
##   "ajuda": explicação curta (dica no editor)

## Parâmetros já com os padrões preenchidos.
var params := {}


func get_id() -> String:
	return ""


func get_display_name() -> String:
	return ""


## Texto para o jogador (aparece no início da fase).
func get_description() -> String:
	return ""


func get_param_defs() -> Array:
	return []


## Junta os parâmetros do JSON com os padrões.
func configure(values: Dictionary) -> void:
	params = {}
	for def in get_param_defs():
		var value = values.get(def.chave, def.padrao)
		match def.tipo:
			"int":
				value = int(value)
			"float":
				value = float(value)
			"bool":
				value = bool(value)
			_:
				value = str(value)
		params[def.chave] = value


func param(key: String) -> Variant:
	return params.get(key)


## Confere os parâmetros; devolve uma lista de erros (vazia = tudo certo).
func validate(level: LevelData) -> Array[String]:
	var errors: Array[String] = []
	for def in get_param_defs():
		var value = params.get(def.chave)
		if def.tipo in ["int", "float"]:
			if def.has("min") and value < def.min:
				errors.append("%s: \"%s\" deve ser no mínimo %s." % [get_display_name(), def.rotulo, def.min])
			if def.has("max") and value > def.max:
				errors.append("%s: \"%s\" deve ser no máximo %s." % [get_display_name(), def.rotulo, def.max])
		elif def.tipo == "dispositivo" and value != "":
			var device := level.find_device(value)
			if device.is_empty():
				errors.append("%s: dispositivo '%s' não existe na fase." % [get_display_name(), value])
			elif def.get("filtro_tipo", "") != "" and device.type != def.filtro_tipo:
				errors.append("%s: '%s' precisa ser um %s." % [get_display_name(), value, def.filtro_tipo])
	if params.has("pacote_inicio") and params.pacote_inicio > level.total_packets():
		errors.append("%s: começa no pacote %d, mas a fase só envia %d pacote(s); o efeito nunca aconteceria." % [
			get_display_name(), params.pacote_inicio, level.total_packets()])
	return errors


## Chamado quando a fase carrega (antes do jogador montar a rede).
func on_level_start(_ctx: EffectContext) -> void:
	pass


## Chamado no início de cada transmissão.
func on_transmission_start(_ctx: EffectContext) -> void:
	pass


## Chamado antes de cada pacote sair (packet_number começa em 1).
func before_packet(_ctx: EffectContext, _packet_number: int) -> void:
	pass


## Chamado no fim de cada transmissão (o contexto desfaz as falhas depois disso).
func on_transmission_end(_ctx: EffectContext) -> void:
	pass


## Sorteio com chance em % (0 a 100).
func roll(ctx: EffectContext, chance_percent: int) -> bool:
	return ctx.rng.randi_range(1, 100) <= chance_percent
