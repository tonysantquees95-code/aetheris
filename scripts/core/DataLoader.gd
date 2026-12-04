extends Node
## Carrega e valida os dados. Registro inválido é descartado (nunca derruba o jogo).

const STAT_KEYS: Array[String] = ["hp", "atk", "def", "spAtk", "spDef", "spd"]
const CATEGORIES: Array[String] = ["PHYSICAL", "SPECIAL", "STATUS"]
const FALLBACK_MOVE: Dictionary = {"id": "quick_tackle", "name": "Investida", "type": "NEUTRAL", "category": "PHYSICAL", "power": 35, "accuracy": 100, "priority": 0}

var species_db: Dictionary = {}
var moves_db: Dictionary = {}
var type_chart: Dictionary = {}
var zones_db: Dictionary = {}
var trainers_db: Dictionary = {}

func _ready() -> void:
	load_all_data()

func load_all_data() -> void:
	type_chart = _load_json_file("res://data/type_chart.json")
	moves_db = _load_directory("res://data/moves", ["id", "name", "type", "category", "power", "accuracy"], _is_valid_move)
	species_db = _load_directory("res://data/species", ["id", "name", "types", "baseStats", "catchRate", "learnset"], _is_valid_species)
	trainers_db = _load_directory("res://data/trainers", ["id", "name", "team", "intro", "defeated", "after", "color"], _is_valid_trainer)
	zones_db = _load_directory("res://data/zones", ["id", "name", "groundColor", "skyColor", "wild", "levels", "exits", "trainer"], _is_valid_zone)
	print("[DataLoader] Carregadas %d espécies e %d golpes." % [species_db.size(), moves_db.size()])

func get_move(move_id: String) -> Dictionary:
	return moves_db.get(move_id, FALLBACK_MOVE)

func get_type_multiplier(move_type: String, defender_types: Array) -> float:
	var mult: float = 1.0
	var chart_row: Dictionary = type_chart.get(move_type, {})
	for def_type in defender_types:
		mult *= float(chart_row.get(def_type, 1.0))
	return clampf(mult, 0.25, 2.25)

func _load_directory(dir_path: String, required_keys: Array[String], validator: Callable) -> Dictionary:
	var result: Dictionary = {}
	var dir := DirAccess.open(dir_path)
	if dir == null:
		push_error("[DataLoader] Diretório não encontrado: " + dir_path)
		return result
	for file_name in dir.get_files():
		if not file_name.ends_with(".json"):
			continue
		var data: Dictionary = _load_json_file(dir_path.path_join(file_name))
		if not data.has_all(required_keys) or not validator.call(data):
			push_error("[DataLoader] Registro inválido ignorado: " + file_name)
			continue
		result[str(data["id"])] = data
	return result

func _is_valid_move(m: Dictionary) -> bool:
	return type_chart.has(m["type"]) and str(m["category"]) in CATEGORIES \
		and float(m["power"]) >= 0.0 and float(m["accuracy"]) > 0.0

func _is_valid_species(s: Dictionary) -> bool:
	if not (s["types"] is Array and s["baseStats"] is Dictionary and s["learnset"] is Array):
		return false
	for t in s["types"]:
		if not type_chart.has(t):
			return false
	for key in STAT_KEYS:
		if float(s["baseStats"].get(key, 0)) <= 0.0:
			return false
	for entry in s["learnset"]:
		if not (entry is Dictionary and moves_db.has(entry.get("moveId", ""))):
			return false
	return true

func _is_valid_trainer(t: Dictionary) -> bool:
	if not t["team"] is Array or t["team"].is_empty():
		return false
	return t["team"].all(func(m: Variant) -> bool: return m is Dictionary and species_db.has(m.get("speciesId", "")) and int(m.get("level", 0)) > 0)

func _is_valid_zone(z: Dictionary) -> bool:
	if not (z["wild"] is Array and z["levels"] is Array and z["exits"] is Dictionary) or z["wild"].is_empty() or z["levels"].size() != 2:
		return false
	return z["wild"].all(func(id: Variant) -> bool: return species_db.has(id))

func _load_json_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("[DataLoader] Arquivo inexistente: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("[DataLoader] JSON inválido em: " + path)
		return {}
	return parsed
