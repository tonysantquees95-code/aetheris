class_name TurnResolver
extends RefCounted

static func resolve_order(player_creature: Dictionary, player_move: Dictionary, enemy_creature: Dictionary, enemy_move: Dictionary) -> Array[String]:
	var p_prio := int(player_move.get("priority", 0))
	var e_prio := int(enemy_move.get("priority", 0))
	if p_prio != e_prio:
		return _order(p_prio > e_prio)
	var p_spd := int(player_creature["stats"]["spd"])
	var e_spd := int(enemy_creature["stats"]["spd"])
	if p_spd == e_spd:
		return _order(randf() >= 0.5)
	return _order(p_spd > e_spd)

## Array tipado de verdade: um literal dentro de "a if x else b" perde o tipo e falha.
static func _order(player_first: bool) -> Array[String]:
	var order: Array[String] = ["PLAYER", "ENEMY"]
	if not player_first:
		order.reverse()
	return order
