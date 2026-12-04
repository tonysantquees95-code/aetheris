extends Node
## Regras da batalha. Sem UI: a interface só chama as ações e escuta os sinais.

signal battle_log_added(text: String)
signal battle_state_changed
signal capsule_thrown
signal attack_performed(by_player: bool, hit: bool, damage: int)
signal battle_ended(result: String) # VICTORY, DEFEAT, CAUGHT, FLED

const TONIC_HEAL: int = 30

var player_creature: Dictionary = {}
var enemy_creature: Dictionary = {}
var in_battle: bool = false
var must_switch: bool = false
var trainer: Dictionary = {} # vazio em batalha selvagem
var reserve: Array[Dictionary] = []

func start_battle(wild_species_id: String, wild_level: int) -> bool:
	if in_battle:
		return false
	if GameState.first_healthy_index() < 0:
		GameState.heal_all_party()
	var lead: int = GameState.first_healthy_index()
	var enemy: Dictionary = GameState.create_creature_instance(wild_species_id, wild_level)
	if lead < 0 or enemy.is_empty():
		return false
	player_creature = GameState.party[lead]
	enemy_creature = enemy
	trainer = {}
	reserve.clear()
	in_battle = true
	must_switch = false
	battle_log_added.emit("Um %s selvagem (Nv.%d) apareceu!" % [enemy["name"], enemy["level"]])
	battle_state_changed.emit()
	return true

func start_trainer_battle(trainer_id: String) -> bool:
	var data: Dictionary = DataLoader.trainers_db.get(trainer_id, {})
	if in_battle or data.is_empty():
		return false
	var team: Array[Dictionary] = []
	for member in data["team"]:
		var c: Dictionary = GameState.create_creature_instance(str(member["speciesId"]), int(member["level"]))
		if not c.is_empty():
			team.append(c)
	if team.is_empty():
		return false
	if GameState.first_healthy_index() < 0:
		GameState.heal_all_party()
	player_creature = GameState.party[GameState.first_healthy_index()]
	enemy_creature = team.pop_front()
	reserve = team
	trainer = data
	in_battle = true
	must_switch = false
	battle_log_added.emit("%s: \"%s\"" % [data["name"], data["intro"]])
	battle_log_added.emit("%s enviou %s (Nv.%d)!" % [data["name"], enemy_creature["name"], enemy_creature["level"]])
	battle_state_changed.emit()
	return true

func is_trainer_battle() -> bool:
	return not trainer.is_empty()

func execute_player_move(move_id: String) -> void:
	if not _can_act() or not move_id in player_creature["moves"]:
		return
	var p_move: Dictionary = DataLoader.get_move(move_id)
	var e_move: Dictionary = _random_enemy_move()
	for actor in TurnResolver.resolve_order(player_creature, p_move, enemy_creature, e_move):
		if actor == "PLAYER":
			_perform_attack(player_creature, enemy_creature, p_move)
		else:
			_perform_attack(enemy_creature, player_creature, e_move)
		if _check_faint_conditions():
			break
	battle_state_changed.emit()

func attempt_throw_capsule() -> void:
	if not _can_act():
		return
	if is_trainer_battle():
		battle_log_added.emit("Não dá para capturar a criatura de um treinador.")
		return
	if not GameState.consume_item("aether_capsule"):
		battle_log_added.emit("Sem Cápsulas Aether na mochila!")
		return
	battle_log_added.emit("Você lançou uma Cápsula Aether!")
	capsule_thrown.emit()
	if CatchSystem.attempt_catch(enemy_creature, 1.15)["caught"]:
		var label: String = "equipe" if GameState.add_captured_creature(enemy_creature) == "PARTY" else "caixa de armazenamento"
		battle_log_added.emit("%s foi capturado e enviado para a %s!" % [enemy_creature["name"], label])
		_finish_battle("CAUGHT")
		return
	battle_log_added.emit("%s escapou da cápsula!" % enemy_creature["name"])
	_enemy_turn()

func use_tonic() -> void:
	if not _can_act():
		return
	if int(player_creature["currentHp"]) >= int(player_creature["maxHp"]):
		battle_log_added.emit("%s já está com a energia cheia." % player_creature["name"])
		return
	if not GameState.consume_item("vital_tonic"):
		battle_log_added.emit("Sem Tônicos Vitais na mochila!")
		return
	player_creature["currentHp"] = mini(int(player_creature["maxHp"]), int(player_creature["currentHp"]) + TONIC_HEAL)
	battle_log_added.emit("%s recuperou energia com um Tônico Vital." % player_creature["name"])
	_enemy_turn()

func can_switch_to(index: int) -> bool:
	return in_battle and index >= 0 and index < GameState.party.size() \
		and int(GameState.party[index]["currentHp"]) > 0 \
		and not is_same(GameState.party[index], player_creature)

func switch_to(index: int) -> void:
	if not can_switch_to(index):
		return
	var forced: bool = must_switch
	must_switch = false
	player_creature = GameState.party[index]
	battle_log_added.emit("Vai, %s!" % player_creature["name"])
	if forced:
		battle_state_changed.emit() # troca após desmaio é gratuita
	else:
		_enemy_turn()

func flee() -> void:
	if not in_battle:
		return
	if is_trainer_battle():
		battle_log_added.emit("Não dá para fugir de um treinador.")
		return
	battle_log_added.emit("Você fugiu em segurança.")
	_finish_battle("FLED")

func _can_act() -> bool:
	return in_battle and not must_switch

func _enemy_turn() -> void:
	_perform_attack(enemy_creature, player_creature, _random_enemy_move())
	_check_faint_conditions()
	battle_state_changed.emit()

func _random_enemy_move() -> Dictionary:
	var moves: Array = enemy_creature["moves"]
	return DataLoader.get_move(str(moves.pick_random()) if not moves.is_empty() else "")

func _perform_attack(attacker: Dictionary, defender: Dictionary, move: Dictionary) -> void:
	var mult: float = DataLoader.get_type_multiplier(str(move["type"]), defender["types"])
	var res: Dictionary = DamageCalculator.calculate_damage(attacker, defender, move, mult)
	attack_performed.emit(is_same(attacker, player_creature), bool(res["hit"]), int(res["damage"]))
	if not res["hit"]:
		battle_log_added.emit("%s usou %s, mas errou!" % [attacker["name"], move["name"]])
		return
	defender["currentHp"] = maxi(0, int(defender["currentHp"]) - int(res["damage"]))
	var extra: String = ""
	if res["damage"] > 0 and mult > 1.05:
		extra = " (Super efetivo!)"
	elif res["damage"] > 0 and mult < 0.95:
		extra = " (Pouco efetivo)"
	battle_log_added.emit("%s usou %s e causou %d de dano!%s" % [attacker["name"], move["name"], res["damage"], extra])

func _check_faint_conditions() -> bool:
	if int(enemy_creature["currentHp"]) <= 0:
		@warning_ignore("integer_division")
		var xp: int = int(enemy_creature["baseXpYield"]) * int(enemy_creature["level"]) / 3
		if is_trainer_battle():
			xp = xp * 3 / 2
		for line in GameState.grant_xp(player_creature, maxi(12, xp)):
			battle_log_added.emit(line)
		if not reserve.is_empty():
			enemy_creature = reserve.pop_front()
			battle_log_added.emit("%s enviou %s (Nv.%d)!" % [trainer["name"], enemy_creature["name"], enemy_creature["level"]])
			return true
		if is_trainer_battle():
			if not str(trainer["id"]) in GameState.defeated_trainers:
				GameState.defeated_trainers.append(str(trainer["id"]))
			GameState.restock_supplies()
			battle_log_added.emit("%s: \"%s\" Suprimentos repostos." % [trainer["name"], trainer["defeated"]])
		_finish_battle("VICTORY")
		return true
	if int(player_creature["currentHp"]) > 0:
		return false
	battle_log_added.emit("%s ficou sem energia!" % player_creature["name"])
	if GameState.first_healthy_index() >= 0:
		must_switch = true
		battle_log_added.emit("Escolha outra criatura.")
	else:
		battle_log_added.emit("Sua equipe caiu. Voltando ao ponto seguro...")
		GameState.heal_all_party()
		_finish_battle("DEFEAT")
	return true

func _finish_battle(result: String) -> void:
	in_battle = false
	must_switch = false
	battle_ended.emit(result)
