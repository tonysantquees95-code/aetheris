extends SceneTree
## godot --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd

var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	_run()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FALHOU: " + what)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	await process_frame
	var state: Node = root.get_node("GameState")
	var saves: Node = root.get_node("SaveManager")
	var input: Node = root.get_node("InputRouter")
	root.get_node("Config").path = "user://test_config.json"
	saves.save_path = "user://test_save.json"
	saves.backup_path = "user://test_save.bak"
	for path in [saves.save_path, saves.backup_path]:
		DirAccess.remove_absolute(path)

	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	root.add_child(main)
	await frames(10)
	var player: CharacterBody3D = main.player
	var battle: Node = main.battle
	check(main.title.visible and player.movement_locked, "abre na tela inicial")
	check(not saves.has_save() and not saves.load_game(), "sem arquivo não trava")

	main._on_new_game("marishell")
	main.wild.paused = true
	await frames(20)
	check(state.party[0]["speciesId"] == "marishell" and not player.movement_locked, "novo jogo com inicial escolhido")
	check(saves.has_save(), "novo jogo já salva")

	# joystick com toque simulado
	var touch: Control = main.touch
	touch.enabled_on_device = true
	touch.set_active(true)
	var to_window: Transform2D = root.get_final_transform() * touch.get_global_transform_with_canvas()
	var press := InputEventScreenTouch.new()
	press.position = to_window * (touch._center() + Vector2(80, 0))
	press.pressed = true
	Input.parse_input_event(press)
	await frames(5)
	check(input.virtual_move.x > 0.5, "joystick responde ao toque")
	press.pressed = false
	Input.parse_input_event(press)
	await frames(5)
	check(input.virtual_move == Vector2.ZERO, "joystick solta")

	var offset: Vector3 = player.camera.global_position - player.global_position
	input.virtual_move = Vector2(0, -1)
	await frames(30)
	check((player.camera.global_position - player.global_position).distance_to(offset) < 0.05, "câmera não gira")
	input.virtual_move = Vector2(1, 0)
	await frames(500)
	check(player.global_position.x < 20.5 and player.global_position.y > 0.0, "paredes seguram o jogador")
	input.virtual_move = Vector2.ZERO

	# cura
	state.party[0]["currentHp"] = 1
	state.inventory["aether_capsule"] = 0
	player.teleport(main.heal_point.global_position)
	await frames(10)
	check(state.party[0]["currentHp"] == state.party[0]["maxHp"] and state.item_count("aether_capsule") == 10, "ponto de cura")
	check(saves.has_save(), "autosave na cura")

	# troca, desmaio e derrota
	state.add_captured_creature(state.create_creature_instance("ignisfox", 5))
	main._on_encounter_triggered("brisaclaw", 4)
	check(battle.in_battle and player.movement_locked, "batalha começa")
	main._on_load_pressed()
	check(battle.in_battle, "carregar é ignorado na batalha")
	battle.switch_to(1)
	check(battle.player_creature["speciesId"] == "ignisfox", "troca de criatura")
	battle.player_creature["currentHp"] = 0
	battle._check_faint_conditions()
	check(battle.must_switch and battle.in_battle, "desmaio pede troca")
	var hp_before: int = battle.enemy_creature["currentHp"]
	battle.execute_player_move(battle.player_creature["moves"][0])
	check(battle.enemy_creature["currentHp"] == hp_before, "criatura desmaiada não ataca")
	battle.switch_to(state.first_healthy_index())
	check(not battle.must_switch, "troca forçada")
	for c in state.party:
		c["currentHp"] = 0
	battle._check_faint_conditions()
	await create_timer(2.0).timeout
	check(not battle.in_battle and not player.movement_locked and state.first_healthy_index() == 0, "derrota sem softlock")

	# fuga, vitória e captura
	for result in ["FLED", "VICTORY", "CAUGHT"]:
		await create_timer(3.2).timeout
		main.wild.paused = true
		main._on_encounter_triggered("sylphling", 3)
		if result == "FLED":
			battle.flee()
		elif result == "VICTORY":
			battle.enemy_creature["currentHp"] = 0
			battle._check_faint_conditions()
		else:
			var tries: int = 0
			while battle.in_battle and tries < 200:
				tries += 1
				state.heal_all_party()
				state.restock_supplies()
				battle.enemy_creature["currentHp"] = 1
				battle.attempt_throw_capsule()
		await create_timer(2.0).timeout
		check(not battle.in_battle and not player.movement_locked and not main.hud.battle_panel.visible, "fim sem softlock: " + result)
	check(state.party.size() == 3, "capturada entrou na equipe")
	while state.party.size() < 6:
		state.add_captured_creature(state.create_creature_instance("ignisfox", 3))
	check(state.add_captured_creature(state.create_creature_instance("ignisfox", 3)) == "STORAGE_BOX", "equipe cheia vai para a caixa")

	# XP
	var rookie: Dictionary = state.create_creature_instance("ignisfox", 3)
	state.grant_xp(rookie, 80)
	check(rookie["level"] == 4 and "quick_tackle" in rookie["moves"], "sobe de nível e aprende golpe")

	# save, backup e corrupção
	check(saves.save_game() and saves.save_game(), "salvar duas vezes")
	var party_size: int = state.party.size()
	state.init_new_game("ignisfox")
	check(saves.load_game() and state.party.size() == party_size and state.storage_box.size() == 1, "carregar")
	FileAccess.open(saves.save_path, FileAccess.WRITE).store_string("{quebrado")
	check(saves.load_game() and saves.last_load_used_backup, "corrompido usa o backup")
	check(saves.save_game() and FileAccess.file_exists(saves.backup_path), "salvar após corrupção")
	for bad in ["{x", "[]", '{"schema_version":99}', '{"schema_version":1,"party":[5],"inventory":{}}']:
		for path in [saves.save_path, saves.backup_path]:
			FileAccess.open(path, FileAccess.WRITE).store_string(bad)
		check(not saves.load_game(), "rejeita save inválido: " + bad)
	FileAccess.open(saves.save_path, FileAccess.WRITE).store_string('{"schema_version":1,"party":[{"speciesId":"ignisfox","level":"x"}],"inventory":{"aether_capsule":null},"player_position":[null,1,2]}')
	check(saves.load_game() and state.player_position == state.START_POSITION, "campos ruins são corrigidos")
	await _marco2(main, state, saves)
	await _marco3(main, state)
	for path in [saves.save_path, saves.backup_path]:
		DirAccess.remove_absolute(path)

	print("%d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _win(battle: Node) -> void:
	var guard: int = 0
	while battle.in_battle and guard < 10:
		guard += 1
		battle.enemy_creature["currentHp"] = 0
		battle._check_faint_conditions()

func _marco2(main: Node, state: Node, saves: Node) -> void:
	var battle: Node = main.battle
	var player: CharacterBody3D = main.player
	var data: Node = root.get_node("DataLoader")
	check(data.species_db.size() == 8 and data.zones_db.size() == 3 and data.trainers_db.size() == 3, "dados do Marco 2")

	# save do Marco 1 (sem os campos novos)
	FileAccess.open(saves.save_path, FileAccess.WRITE).store_string('{"schema_version":1,"party":[{"speciesId":"marishell","level":9}],"inventory":{}}')
	DirAccess.remove_absolute(saves.backup_path)
	main._on_continue()
	main.wild.paused = true
	await frames(10)
	check(state.zone == "clareira" and state.defeated_trainers.is_empty() and state.party[0]["level"] == 9, "save antigo abre")

	# passagens andando de verdade, e bloqueio
	player.teleport(Vector3(0, 1.2, -18))
	await frames(20)
	main.wild.paused = true
	check(state.zone == "bosque" and player.global_position.z > 10.0, "passagem leva ao bosque")
	check(main.hud.status_label.text.begins_with("Bosque"), "topo mostra a área")
	check(main.wild.level >= 8 and main.wild.species_id in data.zones_db["bosque"]["wild"], "selvagem da área")
	main._on_exit_touched("north")
	check(state.zone == "bosque", "falésias fechadas sem vencer o guardião")

	# treinador tocado de verdade: sem fuga nem captura, perde e volta
	player.teleport(Vector3(6, 1.2, -7))
	await frames(20)
	check(battle.in_battle and battle.is_trainer_battle() and battle.reserve.size() == 2, "treinador inicia batalha")
	var capsules: int = state.item_count("aether_capsule")
	battle.flee()
	battle.attempt_throw_capsule()
	check(battle.in_battle and state.item_count("aether_capsule") == capsules, "sem fuga e sem captura")
	for c in state.party:
		c["currentHp"] = 0
	battle._check_faint_conditions()
	await create_timer(2.0).timeout
	main.wild.paused = true
	check(not player.movement_locked and state.zone == "clareira" and state.defeated_trainers.is_empty(), "derrota volta ao ponto de cura")

	# vitória abre o caminho
	state.zone = "bosque"
	main._load_zone(state.START_POSITION)
	main._on_trainer_touched("bruno")
	_win(battle)
	await create_timer(2.0).timeout
	check("bruno" in state.defeated_trainers and state.party[0]["level"] > 9, "vitória marca o treinador e dá XP")
	if main.flow == main.Flow.EVOLUTION:
		main._on_evolution_finished()
	main._on_trainer_touched("bruno")
	check(not battle.in_battle, "treinador vencido não repete")
	main._on_exit_touched("north")
	main.wild.paused = true
	check(state.zone == "falesias", "caminho aberto")
	check(saves.save_game(), "salva nas falésias")
	state.init_new_game("ignisfox")
	check(saves.load_game() and state.zone == "falesias" and "bruno" in state.defeated_trainers, "área e vitórias voltam do save")

	# evolução
	for pair in [["ignisfox", 16, "pyrovulp"], ["marishell", 16, "coraltort"], ["sylphling", 16, "floravale"], ["brisaclaw", 20, "galeroc"]]:
		state.init_new_game("ignisfox")
		state.party[0] = state.create_creature_instance(pair[0], pair[1] - 1)
		check(state.evolve_ready().is_empty(), "não evolui antes: " + pair[0])
		state.grant_xp(state.party[0], 999)
		var uid: String = state.party[0]["uid"]
		check(state.evolve_ready().size() == 1 and state.party[0]["speciesId"] == pair[2] and state.party[0]["uid"] == uid and state.party[0]["moves"].size() == 3, "evolui: " + pair[2])
	check(saves.save_game() and saves.load_game() and state.party[0]["speciesId"] == "galeroc", "evoluída volta do save")

	# evolução pela batalha
	state.init_new_game("ignisfox")
	main._enter_world()
	main.wild.paused = true
	state.party[0] = state.create_creature_instance("ignisfox", 15)
	state.party[0]["xp"] = 374
	main._on_encounter_triggered("sylphling", 5)
	_win(battle)
	await create_timer(2.0).timeout
	check(main.flow == main.Flow.EVOLUTION and player.movement_locked and state.party[0]["speciesId"] == "pyrovulp", "cena de evolução")
	await create_timer(3.0).timeout
	check(not main.evolution.next_button.disabled, "cena termina")
	main.evolution.next_button.pressed.emit()
	check(main.flow == main.Flow.WORLD and not player.movement_locked, "volta ao mundo")

	# equipe e caixa
	main.wild.paused = true
	main._on_team_pressed()
	check(main.team.visible and player.movement_locked, "abre a equipe")
	check(not state.deposit(0) and state.party.size() == 1, "não guarda a única criatura")
	while state.party.size() < 6:
		state.add_captured_creature(state.create_creature_instance("brisaclaw", 4))
	state.add_captured_creature(state.create_creature_instance("marishell", 4))
	check(not state.withdraw(0), "equipe cheia não recebe")
	main.team.pick_party(0)
	main.team.pick_box(0)
	check(state.swap_with_box(0, 0) and state.party[0]["speciesId"] == "marishell" and state.storage_box[0]["speciesId"] == "pyrovulp", "troca com a caixa")
	for i in range(1, 6):
		state.party[i]["currentHp"] = 0
	state.storage_box[0]["currentHp"] = 0
	check(not state.deposit(0) and not state.swap_with_box(0, 0), "não fica só com desmaiadas")
	check(state.deposit(1) and state.make_lead(1) and state.withdraw(0), "guardar, ordenar e retirar")
	main.team.open()
	main.team.close()
	check(main.flow == main.Flow.WORLD and not player.movement_locked, "fecha a equipe")

func _marco3(main: Node, state: Node) -> void:
	var battle: Node = main.battle
	var config: Node = root.get_node("Config")
	var data: Node = root.get_node("DataLoader")

	# atacar de verdade (o erro que deixava os golpes sem efeito)
	for starter in state.STARTERS:
		state.init_new_game(starter)
		main._enter_world()
		main.wild.paused = true
		main._on_encounter_triggered("brisaclaw", 5)
		var before: int = battle.enemy_creature["currentHp"]
		var tries: int = 0
		while battle.in_battle and battle.enemy_creature["currentHp"] == before and tries < 20:
			tries += 1
			state.heal_all_party()
			battle.execute_player_move(battle.player_creature["moves"][0])
		check(battle.enemy_creature["currentHp"] < before, "golpe causa dano: " + starter)
		check(main.stage.visible and main.stage.camera.current, "palco de batalha ativo")
		battle.flee()
		await create_timer(5.0).timeout
		check(main.flow == main.Flow.WORLD and main.player.camera.current, "câmera volta ao mundo")

	for id in data.species_db.keys() + data.trainers_db.keys() + ["player"]:
		var model: Node3D = ModelKit.spawn(id)
		var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		check(anim != null and anim.has_animation("idle") and anim.has_animation("walk"), "modelo animado: " + id)
		model.free()

	# menu e voltar do Android
	main.wild.paused = true
	main._on_back()
	check(main.flow == main.Flow.MENU and main.player.movement_locked, "voltar abre o menu")
	main.menu._show("settings")
	main._on_back()
	check(main.flow == main.Flow.MENU and main.menu.page == "menu", "voltar sobe um nível")
	main._on_back()
	check(main.flow == main.Flow.WORLD, "voltar fecha o menu")
	config.set_value("graphics", 2)
	check(main.sun.shadow_enabled and root.msaa_3d == Viewport.MSAA_2X, "perfil Bonito")
	config.set_value("graphics", 0)
	check(not main.sun.shadow_enabled and Engine.max_fps == 30, "perfil Economia")
	config.set_value("music", 0)
	check(not root.get_node("Sfx").music_player.playing, "música desliga")
	Engine.max_fps = 0

	# atualização (sem internet)
	var updater: Node = root.get_node("Updater")
	var url := "https://github.com/tonysantquees95-code/aetheris/releases/download/1.9/Aetheris.apk"
	var release := {"tag_name": "1.9", "assets": [{"browser_download_url": url}]}
	ProjectSettings.set_setting("application/config/build", 8)
	updater.read_release(release)
	check(updater.download_url == url, "acha versão nova")
	ProjectSettings.set_setting("application/config/build", 9)
	updater.read_release(release)
	check(updater.download_url.is_empty(), "não oferece a mesma versão")
	ProjectSettings.set_setting("application/config/build", 1)
	updater.read_release({"tag_name": "1.9", "assets": [{"browser_download_url": "https://exemplo.com/Aetheris.apk"}]})
	check(updater.download_url.is_empty(), "recusa link de fora")
	var sample := "user://teste_atualizacao.bin"
	var out := FileAccess.open(sample, FileAccess.WRITE)
	out.store_string("aetheris")
	out.close()
	updater.expected_size = 8
	updater.expected_hash = "aetheris".sha256_text()
	check(updater.file_is_good(sample), "aceita download íntegro")
	updater.expected_hash = "outra".sha256_text()
	check(not updater.file_is_good(sample), "recusa arquivo alterado")
	updater.expected_hash = ""
	updater.expected_size = 9
	check(not updater.file_is_good(sample), "recusa download incompleto")
	DirAccess.remove_absolute(sample)
	ProjectSettings.set_setting("application/config/build", 1)
	updater.read_release(release)
	main.menu._show("update")
	check(main.menu.download_button.visible and main.menu.download_button.text == "Baixar", "mostra Baixar")
	updater.state = updater.State.READY
	updater.changed.emit()
	check(main.menu.download_button.text == "Instalar" and main.menu.progress_bar.visible, "mostra Instalar")
	updater.state = updater.State.IDLE
	ProjectSettings.set_setting("application/config/build", 0)
	DirAccess.remove_absolute(config.path)
