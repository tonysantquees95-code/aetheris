extends Node
## Estado do jogo. Não conhece cenas nem UI.

signal party_updated
signal inventory_updated

const MAX_PARTY_SIZE: int = 6
const MAX_LEVEL: int = 100
const MAX_MOVES: int = 4
const STARTERS: Array[String] = ["ignisfox", "marishell", "sylphling"]
const SUPPLIES: Dictionary = {"aether_capsule": 10, "vital_tonic": 5}
const START_POSITION: Vector3 = Vector3(0, 1.2, 8)
const START_ZONE: String = "clareira"

var party: Array[Dictionary] = []
var storage_box: Array[Dictionary] = []
var inventory: Dictionary = SUPPLIES.duplicate()
var player_position: Vector3 = START_POSITION
var safe_respawn_position: Vector3 = START_POSITION
var zone: String = START_ZONE
var respawn_zone: String = START_ZONE
var defeated_trainers: Array[String] = []

func init_new_game(starter_id: String) -> bool:
	var starter: Dictionary = create_creature_instance(starter_id, 5)
	if starter.is_empty():
		return false
	party.clear()
	party.append(starter)
	storage_box.clear()
	inventory = SUPPLIES.duplicate()
	player_position = START_POSITION
	safe_respawn_position = START_POSITION
	zone = START_ZONE
	respawn_zone = START_ZONE
	defeated_trainers.clear()
	party_updated.emit()
	inventory_updated.emit()
	return true

func create_creature_instance(species_id: String, level: int) -> Dictionary:
	var sp: Dictionary = DataLoader.species_db.get(species_id, {})
	if sp.is_empty():
		push_warning("[GameState] Espécie desconhecida: " + species_id)
		return {}
	var lv: int = clampi(level, 1, MAX_LEVEL)
	var stats: Dictionary = _stats_for(sp, lv)
	var moves: Array = []
	for entry in sp["learnset"]:
		if int(entry["level"]) <= lv:
			_learn_move(moves, str(entry["moveId"]))
	if moves.is_empty():
		moves.append("quick_tackle")
	return {
		"uid": "%d_%d" % [int(Time.get_unix_time_from_system()), randi()],
		"speciesId": species_id,
		"name": str(sp["name"]),
		"types": sp["types"].duplicate(),
		"level": lv,
		"xp": 0,
		"nextLevelXp": lv * 25,
		"maxHp": stats["hp"],
		"currentHp": stats["hp"],
		"stats": stats,
		"moves": moves,
		"catchRate": int(sp["catchRate"]),
		"baseXpYield": int(sp.get("baseXpYield", 50)),
		"status": "NONE"
	}

## Reconstrói uma criatura salva a partir dos dados atuais. Devolve {} se for inválida.
func restore_creature(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var c: Dictionary = create_creature_instance(str(raw.get("speciesId", "")), _to_int(raw.get("level"), 1))
	if c.is_empty():
		return {}
	c["uid"] = str(raw.get("uid", c["uid"]))
	c["xp"] = clampi(_to_int(raw.get("xp"), 0), 0, int(c["nextLevelXp"]) - 1)
	c["currentHp"] = clampi(_to_int(raw.get("currentHp"), int(c["maxHp"])), 0, int(c["maxHp"]))
	var saved_moves: Variant = raw.get("moves")
	if saved_moves is Array:
		var moves: Array = []
		for id in saved_moves:
			if DataLoader.moves_db.has(str(id)):
				_learn_move(moves, str(id))
		if not moves.is_empty():
			c["moves"] = moves
	return c

func add_captured_creature(creature: Dictionary) -> String:
	creature["currentHp"] = creature["maxHp"]
	creature["status"] = "NONE"
	if party.size() < MAX_PARTY_SIZE:
		party.append(creature)
		party_updated.emit()
		return "PARTY"
	storage_box.append(creature)
	return "STORAGE_BOX"

func grant_xp(creature: Dictionary, amount: int) -> Array[String]:
	var logs: Array[String] = ["%s ganhou %d XP!" % [creature["name"], amount]]
	var sp: Dictionary = DataLoader.species_db.get(creature["speciesId"], {})
	creature["xp"] = int(creature["xp"]) + maxi(0, amount)
	while int(creature["level"]) < MAX_LEVEL and int(creature["xp"]) >= maxi(1, int(creature["nextLevelXp"])):
		creature["xp"] = int(creature["xp"]) - int(creature["nextLevelXp"])
		creature["level"] = int(creature["level"]) + 1
		creature["nextLevelXp"] = int(creature["level"]) * 25
		logs.append("%s subiu para o nível %d!" % [creature["name"], creature["level"]])
		if sp.is_empty():
			continue
		creature["stats"] = _stats_for(sp, int(creature["level"]))
		var gained: int = int(creature["stats"]["hp"]) - int(creature["maxHp"])
		creature["maxHp"] = creature["stats"]["hp"]
		creature["currentHp"] = mini(int(creature["maxHp"]), int(creature["currentHp"]) + gained)
		for entry in sp["learnset"]:
			if int(entry["level"]) == int(creature["level"]) and _learn_move(creature["moves"], str(entry["moveId"])):
				logs.append("%s aprendeu %s!" % [creature["name"], DataLoader.get_move(str(entry["moveId"]))["name"]])
	party_updated.emit()
	return logs

func heal_all_party() -> void:
	for c in party + storage_box:
		c["currentHp"] = c["maxHp"]
		c["status"] = "NONE"
	party_updated.emit()

## Repõe até o estoque inicial (sem reduzir o que passar disso).
func restock_supplies() -> void:
	for item in SUPPLIES:
		inventory[item] = maxi(int(inventory.get(item, 0)), int(SUPPLIES[item]))
	inventory_updated.emit()

func item_count(item: String) -> int:
	return int(inventory.get(item, 0))

func consume_item(item: String) -> bool:
	if item_count(item) <= 0:
		return false
	inventory[item] = item_count(item) - 1
	inventory_updated.emit()
	return true

func first_healthy_index() -> int:
	for i in party.size():
		if int(party[i]["currentHp"]) > 0:
			return i
	return -1

## Evolui quem da equipe já atingiu o nível. Devolve o que mudou, para a cena.
func evolve_ready() -> Array[Dictionary]:
	var done: Array[Dictionary] = []
	for c in party:
		var old: Dictionary = DataLoader.species_db.get(c["speciesId"], {})
		var rule: Dictionary = old.get("evolution", {})
		var sp: Dictionary = DataLoader.species_db.get(str(rule.get("targetSpeciesId", "")), {})
		if sp.is_empty() or int(c["level"]) < int(rule.get("level", MAX_LEVEL + 1)):
			continue
		var stats: Dictionary = _stats_for(sp, int(c["level"]))
		if int(c["currentHp"]) > 0:
			c["currentHp"] = clampi(int(c["currentHp"]) + int(stats["hp"]) - int(c["maxHp"]), 1, int(stats["hp"]))
		c["speciesId"] = str(sp["id"])
		c["name"] = str(sp["name"])
		c["types"] = sp["types"].duplicate()
		c["stats"] = stats
		c["maxHp"] = stats["hp"]
		c["catchRate"] = int(sp["catchRate"])
		c["baseXpYield"] = int(sp.get("baseXpYield", 50))
		var learned: Array[String] = []
		for entry in sp["learnset"]:
			if int(entry["level"]) <= int(c["level"]) and _learn_move(c["moves"], str(entry["moveId"])):
				learned.append(str(DataLoader.get_move(str(entry["moveId"]))["name"]))
		done.append({"fromId": str(old["id"]), "toId": str(sp["id"]), "from": str(old["name"]), "to": c["name"], "fromColor": old.get("color", [1, 1, 1]), "toColor": sp.get("color", [1, 1, 1]), "learned": learned})
	if not done.is_empty():
		party_updated.emit()
	return done

# --- equipe e caixa: sempre sobra alguém com energia na equipe ---

func can_deposit(index: int) -> bool:
	if index < 0 or index >= party.size():
		return false
	for i in party.size():
		if i != index and int(party[i]["currentHp"]) > 0:
			return true
	return false

func deposit(index: int) -> bool:
	if not can_deposit(index):
		return false
	storage_box.append(party.pop_at(index))
	party_updated.emit()
	return true

func withdraw(box_index: int) -> bool:
	if box_index < 0 or box_index >= storage_box.size() or party.size() >= MAX_PARTY_SIZE:
		return false
	party.append(storage_box.pop_at(box_index))
	party_updated.emit()
	return true

func can_swap(index: int, box_index: int) -> bool:
	if index < 0 or index >= party.size() or box_index < 0 or box_index >= storage_box.size():
		return false
	return int(storage_box[box_index]["currentHp"]) > 0 or can_deposit(index)

func swap_with_box(index: int, box_index: int) -> bool:
	if not can_swap(index, box_index):
		return false
	var leaving: Dictionary = party[index]
	party[index] = storage_box[box_index]
	storage_box[box_index] = leaving
	party_updated.emit()
	return true

func make_lead(index: int) -> bool:
	if index <= 0 or index >= party.size():
		return false
	party.push_front(party.pop_at(index))
	party_updated.emit()
	return true

func _stats_for(sp: Dictionary, level: int) -> Dictionary:
	var stats: Dictionary = {}
	for key in DataLoader.STAT_KEYS:
		stats[key] = int(sp["baseStats"][key]) + level * (3 if key == "hp" else 2)
	return stats

func _learn_move(moves: Array, move_id: String) -> bool:
	if move_id in moves or moves.size() >= MAX_MOVES:
		return false
	moves.append(move_id)
	return true

func _to_int(value: Variant, fallback: int) -> int:
	return int(value) if value is float or value is int else fallback
