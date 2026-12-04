extends Node
## Fluxo geral: tela inicial -> mundo <-> batalha.

enum Flow { TITLE, WORLD, BATTLE, TEAM, EVOLUTION, MENU }

@onready var player: CharacterBody3D = $CoastalClearing/Player3D
@onready var wild: Area3D = $CoastalClearing/WildCreature3D
@onready var heal_point: Area3D = $CoastalClearing/HealPoint
@onready var battle: Node = $BattleController
@onready var hud: Control = $UI/HudOverlay
@onready var title: Control = $UI/TitleScreen
@onready var touch: Control = $UI/TouchControls

@onready var zone: Node3D = $CoastalClearing
@onready var team: Control = $UI/TeamScreen
@onready var evolution: Control = $UI/EvolutionScreen
@onready var menu: Control = $UI/MenuScreen
@onready var stage: Node3D = $BattleStage
@onready var fade: ColorRect = $UI/Fade
@onready var sun: DirectionalLight3D = $CoastalClearing/DirectionalLight3D

var flow: Flow = Flow.TITLE
var wild_ticket: int = 0 # cancela um reaparecimento agendado em outra área
var menu_return: Flow = Flow.WORLD

func _ready() -> void:
	get_tree().quit_on_go_back = false
	wild.encounter_triggered.connect(_on_encounter_triggered)
	heal_point.healing_requested.connect(_on_healing_requested)
	battle.battle_log_added.connect(hud.append_log)
	battle.battle_ended.connect(_on_battle_ended)
	hud.bind_battle(battle)
	hud.menu_pressed.connect(_open_menu.bind("menu"))
	title.settings_requested.connect(_open_menu.bind("settings"))
	title.update_requested.connect(_open_menu.bind("update"))
	menu.closed.connect(_close_menu)
	menu.save_requested.connect(func() -> void:
		_close_menu()
		_on_save_pressed())
	menu.load_requested.connect(func() -> void:
		_close_menu()
		_on_load_pressed())
	menu.quit_requested.connect(func() -> void:
		_close_menu()
		_autosave()
		get_tree().quit())
	stage.bind(battle)
	battle.capsule_thrown.connect(Sfx.play.bind("capsule"))
	Config.changed.connect(func() -> void: sun.shadow_enabled = Config.shadows_enabled())
	sun.shadow_enabled = Config.shadows_enabled()
	hud.team_pressed.connect(_on_team_pressed)
	team.closed.connect(_on_team_closed)
	evolution.finished.connect(_on_evolution_finished)
	zone.exit_touched.connect(_on_exit_touched, CONNECT_DEFERRED)
	zone.trainer_touched.connect(_on_trainer_touched, CONNECT_DEFERRED)
	title.new_game_requested.connect(_on_new_game)
	title.continue_requested.connect(_on_continue)
	_set_flow(Flow.TITLE)
	title.open(SaveManager.has_save())

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_autosave()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back()

func _on_back() -> void:
	match flow:
		Flow.TEAM:
			team.close()
		Flow.MENU:
			menu.back()
		Flow.WORLD:
			_open_menu("menu")
		Flow.BATTLE:
			hud.show_message("Termine a batalha antes de sair.")
		Flow.TITLE:
			get_tree().quit()

func _open_menu(page: String) -> void:
	if flow != Flow.WORLD and flow != Flow.TITLE:
		return
	menu_return = flow
	_set_flow(Flow.MENU)
	menu.open(page, menu_return == Flow.TITLE)

func _close_menu() -> void:
	if flow == Flow.MENU:
		_set_flow(menu_return)

func _set_flow(next: Flow) -> void:
	flow = next
	player.movement_locked = next != Flow.WORLD
	wild.paused = next != Flow.WORLD
	title.visible = next == Flow.TITLE or (next == Flow.MENU and menu_return == Flow.TITLE)
	hud.visible = next == Flow.WORLD or next == Flow.BATTLE
	team.visible = next == Flow.TEAM
	evolution.visible = next == Flow.EVOLUTION
	menu.visible = next == Flow.MENU
	if next == Flow.BATTLE:
		var color: Array = DataLoader.zones_db[GameState.zone]["groundColor"]
		stage.open(Color(color[0], color[1], color[2]))
		_fade_in()
	elif stage.visible:
		stage.close()
		player.camera.make_current()
		_fade_in()
	if next == Flow.BATTLE:
		Sfx.music("battle")
	elif next == Flow.TITLE:
		Sfx.music("title")
	elif next == Flow.WORLD:
		Sfx.music("world")
	hud.set_battle_mode(next == Flow.BATTLE)
	touch.set_active(next == Flow.WORLD)

func _fade_in() -> void:
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 0.35)

func _on_new_game(starter_id: String) -> void:
	if GameState.init_new_game(starter_id):
		_enter_world()
		SaveManager.save_game() # já dá para "Continuar"; o save antigo vira .bak
		hud.show_message("Explore a clareira. O cristal azul cura sua equipe.")

func _on_continue() -> void:
	if not SaveManager.load_game():
		title.open(false, "Não foi possível ler o save. Comece um novo jogo.")
		return
	_enter_world()
	hud.show_message("Backup recuperado." if SaveManager.last_load_used_backup else "Bem-vindo de volta!")

func _enter_world() -> void:
	_load_zone(GameState.player_position)
	_set_flow(Flow.WORLD)

func _load_zone(position: Vector3) -> void:
	player.teleport(position)
	zone.apply(GameState.zone)
	_spawn_wild()
	hud.refresh()

func _spawn_wild() -> void:
	wild_ticket += 1
	var data: Dictionary = DataLoader.zones_db[GameState.zone]
	wild.respawn(str(data["wild"].pick_random()), randi_range(int(data["levels"][0]), int(data["levels"][1])), player.global_position)

func _on_encounter_triggered(species_id: String, level: int) -> void:
	if flow != Flow.WORLD:
		return
	_set_flow(Flow.BATTLE)
	if not battle.start_battle(species_id, level):
		_set_flow(Flow.WORLD) # nunca deixar o jogador preso
		_spawn_wild()

func _on_trainer_touched(trainer_id: String) -> void:
	if flow != Flow.WORLD:
		return
	var data: Dictionary = DataLoader.trainers_db[trainer_id]
	if trainer_id in GameState.defeated_trainers:
		hud.show_message("%s: \"%s\"" % [data["name"], data["after"]])
		return
	_set_flow(Flow.BATTLE)
	if not battle.start_trainer_battle(trainer_id):
		_set_flow(Flow.WORLD)

func _on_exit_touched(side: String) -> void:
	if flow != Flow.WORLD:
		return
	var exit: Dictionary = DataLoader.zones_db[GameState.zone]["exits"].get(side, {})
	if exit.is_empty():
		return
	var needed: String = str(exit.get("requires", ""))
	if not needed.is_empty() and not needed in GameState.defeated_trainers:
		hud.show_message("Caminho fechado. Vença %s." % DataLoader.trainers_db[needed]["name"])
		return
	GameState.zone = str(exit["to"])
	# entra pelo lado oposto, longe da passagem de volta
	_load_zone(Vector3(0, 1.2, 14 if side == "north" else -14))
	Sfx.play("door")
	_fade_in()
	_autosave()
	hud.show_message(str(DataLoader.zones_db[GameState.zone]["name"]))

func _on_battle_ended(result: String) -> void:
	hud.refresh()
	var wait: float = stage.next_free
	await get_tree().create_timer(wait).timeout
	Sfx.play({"VICTORY": "victory", "DEFEAT": "defeat", "CAUGHT": "catch", "FLED": "door"}[result])
	await get_tree().create_timer(maxf(0.3, 1.6 - wait)).timeout
	if result == "DEFEAT":
		GameState.zone = GameState.respawn_zone
		_load_zone(GameState.safe_respawn_position)
	elif battle.is_trainer_battle():
		zone.apply(GameState.zone)
	var evolved: Array[Dictionary] = GameState.evolve_ready()
	_set_flow(Flow.WORLD)
	_autosave() # salva antes da cena: fechar o jogo nela não perde a evolução
	if not evolved.is_empty():
		_set_flow(Flow.EVOLUTION)
		evolution.play(evolved)
	if wild.active_in_world:
		return
	wild_ticket += 1
	var ticket: int = wild_ticket
	await get_tree().create_timer(3.0).timeout
	if ticket == wild_ticket and not battle.in_battle:
		_spawn_wild()

func _on_evolution_finished() -> void:
	if flow == Flow.EVOLUTION:
		_set_flow(Flow.WORLD)

func _on_team_pressed() -> void:
	if flow == Flow.WORLD:
		_set_flow(Flow.TEAM)
		team.open()

func _on_team_closed() -> void:
	if flow == Flow.TEAM:
		_set_flow(Flow.WORLD)
		_autosave()
		hud.refresh()

func _on_healing_requested(respawn_point: Vector3) -> void:
	if flow != Flow.WORLD:
		return
	Sfx.play("heal")
	GameState.heal_all_party()
	GameState.restock_supplies()
	GameState.safe_respawn_position = respawn_point
	GameState.respawn_zone = GameState.zone
	_autosave()
	hud.show_message("Equipe curada e suprimentos repostos.")

func _autosave() -> void:
	if flow == Flow.WORLD:
		SaveManager.save_game()

func _on_save_pressed() -> void:
	if flow == Flow.WORLD:
		hud.show_message("Progresso salvo." if SaveManager.save_game() else "Falha ao salvar.")

func _on_load_pressed() -> void:
	if flow != Flow.WORLD:
		return
	if SaveManager.load_game():
		_load_zone(GameState.player_position)
		hud.show_message("Save carregado.")
	else:
		hud.show_message("Nenhum save válido.")
