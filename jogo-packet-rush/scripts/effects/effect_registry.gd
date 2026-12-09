class_name EffectRegistry
extends RefCounted
## Lista de efeitos especiais disponíveis. Para adicionar um efeito, crie o script
## (veja LevelEffect) e acrescente uma linha aqui: "id_no_json": preload(script).

const SCRIPTS := {
	"ataque_ddos": preload("res://scripts/effects/ddos_attack.gd"),
	"rompimento_cabo": preload("res://scripts/effects/cable_break.gd"),
	"interferencia": preload("res://scripts/effects/interference.gd"),
}


static func ids() -> Array:
	return SCRIPTS.keys()


static func exists(id: String) -> bool:
	return SCRIPTS.has(id)


## Cria o efeito já configurado (parâmetros que faltarem usam o padrão).
static func create(id: String, values := {}) -> LevelEffect:
	if not SCRIPTS.has(id):
		return null
	var effect: LevelEffect = SCRIPTS[id].new()
	effect.configure(values)
	return effect
