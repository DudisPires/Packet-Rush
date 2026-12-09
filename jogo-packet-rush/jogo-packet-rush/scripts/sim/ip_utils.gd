class_name IpUtils
extends RefCounted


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


static func network_24(ip: String) -> String:
	var parts := ip.split(".")
	return "%s.%s.%s.0/24" % [parts[0], parts[1], parts[2]]


static func same_subnet_24(ip_a: String, ip_b: String) -> bool:
	return network_24(ip_a) == network_24(ip_b)
