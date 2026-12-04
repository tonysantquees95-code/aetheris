extends SceneTree
## Simula as batalhas contra treinadores com as regras reais do jogo.
## godot --headless --path . -s res://tools/balance_sim.gd

const RUNS: int = 400

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var state: Node = root.get_node("GameState")
	var data: Node = root.get_node("DataLoader")
	var battle: Node = load("res://scripts/battle/BattleController.gd").new()
	root.add_child(battle)
	for scenario in [["nina", 5, 6, 7], ["bruno", 9, 11, 13], ["dara", 14, 16, 18]]:
		for starter in state.STARTERS:
			var line: String = "%-6s %-10s" % [scenario[0], starter]
			for level in scenario.slice(1):
				for extra in [0, 2]:
					var wins: int = 0
					for run in RUNS:
						state.init_new_game(starter)
						state.defeated_trainers.clear()
						state.party[0] = _evolved(state, data, starter, level)
						var others: Array = ["brisaclaw", "sylphling", "marishell", "ignisfox"].filter(func(s: String) -> bool: return s != starter)
						others.shuffle()
						for i in extra:
							state.party.append(_evolved(state, data, others[i], level - 1))
						if _fight(state, data, battle, scenario[0]):
							wins += 1
					line += "  Nv%d+%d:%3d%%" % [level, extra, wins * 100 / RUNS]
			print(line)
	quit()

func _evolved(state: Node, data: Node, id: String, level: int) -> Dictionary:
	var rule: Dictionary = data.species_db[id].get("evolution", {})
	if not rule.is_empty() and level >= int(rule["level"]):
		id = rule["targetSpeciesId"]
	return state.create_creature_instance(id, level)

func _fight(state: Node, data: Node, battle: Node, trainer: String) -> bool:
	var result: Array = [""]
	var on_end := func(r: String) -> void: result[0] = r
	battle.battle_ended.connect(on_end)
	battle.start_trainer_battle(trainer)
	var turns: int = 0
	while battle.in_battle and turns < 200:
		turns += 1
		var me: Dictionary = battle.player_creature
		if battle.must_switch:
			battle.switch_to(state.first_healthy_index())
		elif me["currentHp"] < me["maxHp"] * 0.35 and state.item_count("vital_tonic") > 0:
			battle.use_tonic()
		else:
			var best: String = me["moves"][0]
			var score: float = -1.0
			for id in me["moves"]:
				var m: Dictionary = data.get_move(id)
				var atk: float = me["stats"]["atk" if m["category"] == "PHYSICAL" else "spAtk"]
				var s: float = m["power"] * m["accuracy"] * atk * data.get_type_multiplier(m["type"], battle.enemy_creature["types"]) * (1.2 if m["type"] in me["types"] else 1.0)
				if s > score:
					score = s
					best = id
			battle.execute_player_move(best)
	battle.battle_ended.disconnect(on_end)
	return result[0] == "VICTORY"
