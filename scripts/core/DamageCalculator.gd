class_name DamageCalculator
extends RefCounted

static func calculate_damage(attacker: Dictionary, defender: Dictionary, move: Dictionary, type_multiplier: float = 1.0, rng: RandomNumberGenerator = null) -> Dictionary:
	var accuracy: int = int(move.get("accuracy", 100))
	var roll := randi_range(1, 100) if rng == null else rng.randi_range(1, 100)
	if roll > accuracy:
		return {"hit": false, "damage": 0, "multiplier": type_multiplier, "crit": false}

	var power: int = int(move.get("power", 0))
	if power <= 0:
		return {"hit": true, "damage": 0, "multiplier": type_multiplier, "crit": false}

	var level: int = maxi(1, int(attacker.get("level", 1)))
	var category: String = str(move.get("category", "PHYSICAL"))
	var atk_stat: float = float(attacker["stats"]["atk"] if category == "PHYSICAL" else attacker["stats"]["spAtk"])
	var def_stat: float = maxf(1.0, float(defender["stats"]["def"] if category == "PHYSICAL" else defender["stats"]["spDef"]))

	var stab := 1.2 if str(move.get("type", "NEUTRAL")) in attacker.get("types", []) else 1.0
	var crit_roll := randf() if rng == null else rng.randf()
	var is_crit := crit_roll < 0.0625
	var crit_mult := 1.35 if is_crit else 1.0
	var variance := randf_range(0.92, 1.0) if rng == null else rng.randf_range(0.92, 1.0)

	var base_dmg := (((2.0 * float(level) / 5.0) + 2.0) * float(power) * (atk_stat / def_stat) / 50.0) + 2.0
	var final_dmg := maxi(1, int(round(base_dmg * stab * type_multiplier * crit_mult * variance)))

	return {
		"hit": true,
		"damage": final_dmg,
		"multiplier": type_multiplier,
		"crit": is_crit
	}
