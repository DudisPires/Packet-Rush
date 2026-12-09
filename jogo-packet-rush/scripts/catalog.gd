class_name Catalog
extends RefCounted
## Preços e características dos equipamentos à venda (levels/catalogo.json).

const DATA_PATH := "res://levels/catalogo.json"
## Chave do preço do cabo (no catálogo e nos "precos" de uma fase).
const CABLE_PRICE_KEY := "cabo_ethernet_por_metro"
## Chave do adicional por metro de cabo passando por dentro de paredes.
const CABLE_WALL_PRICE_KEY := "cabo_parede_por_metro"
## Tipos de cabo. A fibra óptica é mais cara por metro, mas o pacote passa mais rápido.
const CABLE_ETHERNET := "ethernet"
const CABLE_FIBER := "fibra"
## Chave do preço do metro de fibra (no catálogo e nos "precos" de uma fase).
const CABLE_FIBER_PRICE_KEY := "cabo_fibra_por_metro"
## Chave do custo inicial (fixo) de cada cabo de fibra.
const CABLE_FIBER_INITIAL_KEY := "cabo_fibra_inicial"
## Id que põe a fibra na "loja" de uma fase (o cabo Ethernet está sempre à venda).
const CABLE_FIBER_SHOP_ID := "cabo_fibra"

static var _data := {}


static func items() -> Array:
	return _load().get("itens", [])


static func get_item(id: String) -> Dictionary:
	for item in items():
		if item.id == id:
			return item
	return {}


static func meters_per_cell() -> float:
	return float(_load().get("metros_por_celula", 1))


static func cable_price_per_meter() -> int:
	return int(_load().get(CABLE_PRICE_KEY, 10))


static func fiber_price_per_meter() -> int:
	return int(_load().get(CABLE_FIBER_PRICE_KEY, 6))


## Custo fixo de cada cabo de fibra (instalação), além do preço por metro.
static func fiber_initial_price() -> int:
	return int(_load().get(CABLE_FIBER_INITIAL_KEY, 120))


## Fração do atraso do cabo Ethernet que a fibra leva (0.3 = 30%).
static func fiber_latency_factor() -> float:
	return float(_load().get("fibra_fator_latencia", 0.3))


static func cable_type_name(cable_type: String) -> String:
	return "Fibra óptica" if cable_type == CABLE_FIBER else "Cabo Ethernet"


static func cable_wall_price_per_meter() -> int:
	return int(_load().get(CABLE_WALL_PRICE_KEY, 15))


static func wifi_latency_ms() -> int:
	return int(_load().get("latencia_wifi", 15))


## Formata um valor em reais: 2000 -> "R$ 2.000".
static func money(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = "." + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return "%sR$ %s%s" % ["-" if value < 0 else "", digits, out]


static func _load() -> Dictionary:
	if _data.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_data = parsed
		else:
			push_error("Não foi possível ler %s" % DATA_PATH)
	return _data
