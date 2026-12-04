class_name CatchSystem
extends RefCounted

static func attempt_catch(target: Dictionary, capsule_bonus: float = 1.0, rng: RandomNumberGenerator = null) -> Dictionary:
	var max_hp := maxf(1.0, float(target.get("maxHp", 1)))
	var cur_hp := clampf(float(target.get("currentHp", max_hp)), 0.0, max_hp)
	var catch_rate := clampf(float(target.get("catchRate", 45)), 1.0, 255.0)
	var status_bonus := 1.3 if str(target.get("status", "NONE")) != "NONE" else 1.0

	var hp_factor := (3.0 * max_hp - 2.0 * cur_hp) / (3.0 * max_hp)
	var probability := clampf((hp_factor * (catch_rate / 255.0) * capsule_bonus * status_bonus) + 0.12, 0.05, 0.95)
	var roll := randf() if rng == null else rng.randf()
	return {
		"caught": roll <= probability,
		"probability": probability
	}
