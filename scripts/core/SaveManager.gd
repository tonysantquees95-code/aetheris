extends Node
## Save versionado com escrita via arquivo temporário, backup .bak e recuperação.

const SCHEMA_VERSION: int = 1

var save_path: String = "user://aetheris_save.json"
var backup_path: String = "user://aetheris_save.bak"
var last_load_used_backup: bool = false

func has_save() -> bool:
	return not _read_valid(save_path).is_empty() or not _read_valid(backup_path).is_empty()

func save_game() -> bool:
	if GameState.party.is_empty():
		return false
	var pos: Vector3 = GameState.player_position
	var respawn: Vector3 = GameState.safe_respawn_position
	var payload: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"timestamp": Time.get_datetime_string_from_system(true),
		"party": GameState.party,
		"storage_box": GameState.storage_box,
		"zone": GameState.zone,
		"respawn_zone": GameState.respawn_zone,
		"defeated_trainers": GameState.defeated_trainers,
		"inventory": GameState.inventory,
		"player_position": [pos.x, pos.y, pos.z],
		"respawn_position": [respawn.x, respawn.y, respawn.z]
	}
	var tmp_path: String = save_path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("[SaveManager] Falha ao gravar save.")
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		return false
	# Só um save íntegro vira backup: um arquivo corrompido não apaga o backup bom.
	if not _read_valid(save_path).is_empty():
		DirAccess.copy_absolute(save_path, backup_path)
	return DirAccess.rename_absolute(tmp_path, save_path) == OK

func load_game() -> bool:
	last_load_used_backup = false
	if _apply(_read_valid(save_path)):
		return true
	last_load_used_backup = _apply(_read_valid(backup_path))
	return last_load_used_backup

func _read_valid(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	var version: Variant = data.get("schema_version")
	if not (version is float or version is int) or int(version) != SCHEMA_VERSION:
		return {}
	if not (data.get("party") is Array and data.get("inventory") is Dictionary):
		return {}
	for raw in data["party"]:
		if raw is Dictionary and DataLoader.species_db.has(str(raw.get("speciesId", ""))):
			return data
	return {}

func _apply(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var party: Array[Dictionary] = _restore_list(data["party"])
	var box: Array[Dictionary] = _restore_list(data.get("storage_box", []))
	while party.size() > GameState.MAX_PARTY_SIZE:
		box.append(party.pop_back())
	GameState.party = party
	GameState.storage_box = box
	var inventory: Dictionary = {}
	for item in GameState.SUPPLIES:
		var amount: Variant = data["inventory"].get(item, 0)
		inventory[item] = maxi(0, int(amount)) if amount is float or amount is int else 0
	GameState.inventory = inventory
	GameState.player_position = _read_position(data.get("player_position"))
	GameState.safe_respawn_position = _read_position(data.get("respawn_position"))
	# campos novos do Marco 2: um save antigo não os tem e começa na clareira
	GameState.zone = _read_zone(data.get("zone"))
	GameState.respawn_zone = _read_zone(data.get("respawn_zone"))
	GameState.defeated_trainers.clear()
	var beaten: Variant = data.get("defeated_trainers")
	if beaten is Array:
		for id in beaten:
			if DataLoader.trainers_db.has(str(id)):
				GameState.defeated_trainers.append(str(id))
	if GameState.first_healthy_index() < 0:
		GameState.heal_all_party()
	GameState.party_updated.emit()
	GameState.inventory_updated.emit()
	return true

func _restore_list(raw_list: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if raw_list is Array:
		for raw in raw_list:
			var c: Dictionary = GameState.restore_creature(raw)
			if not c.is_empty():
				result.append(c)
	return result

func _read_zone(raw: Variant) -> String:
	return raw if raw is String and DataLoader.zones_db.has(raw) else GameState.START_ZONE

func _read_position(raw: Variant) -> Vector3:
	if raw is Array and raw.size() == 3 and raw.all(func(v: Variant) -> bool: return v is float or v is int):
		var p := Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
		if p.is_finite() and absf(p.x) < 19.0 and absf(p.z) < 19.0 and p.y > -1.0 and p.y < 10.0:
			return p
	return GameState.START_POSITION
