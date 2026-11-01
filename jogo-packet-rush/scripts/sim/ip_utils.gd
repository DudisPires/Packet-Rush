class_name IpUtils
extends RefCounted
## Funções utilitárias para endereços IPv4.
## Nesta versão do jogo toda rede é /24 (máscara 255.255.255.0): os três
## primeiros números do IP identificam a rede e o último identifica o host.


## Verifica se o texto é um IPv4 válido (4 números de 0 a 255 separados por ponto).
static func is_valid_ip(ip: String) -> bool:
	var parts := ip.split(".")
	if parts.size() != 4:
		return false
	for part in parts:
		if not part.is_valid_int():
			return false
		var n := part.to_int()
		if n < 0 or n > 255:
			return false
	return true


## Devolve o endereço da rede /24 de um IP. Ex.: "192.168.1.10" -> "192.168.1.0/24".
static func network_24(ip: String) -> String:
	var parts := ip.split(".")
	return "%s.%s.%s.0/24" % [parts[0], parts[1], parts[2]]


## Dois IPs estão na mesma sub-rede /24 se os três primeiros números são iguais.
static func same_subnet_24(ip_a: String, ip_b: String) -> bool:
	return network_24(ip_a) == network_24(ip_b)
