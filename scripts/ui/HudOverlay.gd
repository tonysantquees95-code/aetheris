extends Control
## HUD de exploração e batalha. Apenas mostra o estado e repassa ações.

signal team_pressed
signal menu_pressed

var battle: Node

var status_label: Label
var message_label: Label
var world_buttons: BoxContainer
var battle_panel: PanelContainer
var enemy_label: Label
var player_label: Label
var moves_row: BoxContainer
var actions_row: BoxContainer
var party_row: HFlowContainer
var log_label: RichTextLabel
var choosing_party: bool = false
var message_id: int = 0

func _ready() -> void:
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var root := UiKit.box(true, 8)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.safe_margin(self).add_child(root)

	var top := UiKit.box(false)
	root.add_child(top)
	var status_panel := PanelContainer.new()
	status_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(status_panel)
	status_label = UiKit.label("")
	status_panel.add_child(status_label)
	world_buttons = UiKit.box(false)
	top.add_child(world_buttons)
	world_buttons.add_child(UiKit.button("Equipe", func() -> void: team_pressed.emit()))
	world_buttons.add_child(UiKit.button("Menu", func() -> void: menu_pressed.emit()))

	message_label = UiKit.label("")
	message_label.add_theme_color_override("font_outline_color", Color.BLACK)
	message_label.add_theme_constant_override("outline_size", 8)
	root.add_child(message_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(spacer)

	battle_panel = PanelContainer.new()
	root.add_child(battle_panel)
	var column := UiKit.box(true, 10)
	battle_panel.add_child(column)
	enemy_label = UiKit.label("")
	player_label = UiKit.label("")
	log_label = RichTextLabel.new()
	log_label.custom_minimum_size.y = 84
	log_label.scroll_following = true
	moves_row = UiKit.box(false)
	actions_row = UiKit.box(false)
	party_row = HFlowContainer.new()
	party_row.add_theme_constant_override("h_separation", 12)
	party_row.add_theme_constant_override("v_separation", 12)
	for node in [enemy_label, player_label, log_label, moves_row, party_row, actions_row]:
		column.add_child(node)

	GameState.party_updated.connect(refresh)
	GameState.inventory_updated.connect(refresh)

func bind_battle(controller: Node) -> void:
	battle = controller
	battle.battle_state_changed.connect(func() -> void:
		choosing_party = false
		refresh())

func set_battle_mode(active: bool) -> void:
	var was_active: bool = battle_panel.visible
	battle_panel.visible = active
	world_buttons.visible = not active
	choosing_party = false
	if active and not was_active:
		log_label.clear()
		message_label.text = ""
	refresh()

func append_log(text: String) -> void:
	log_label.append_text(text + "\n")

func show_message(text: String) -> void:
	message_id += 1
	var id: int = message_id
	message_label.text = text
	await get_tree().create_timer(3.5).timeout
	if id == message_id:
		message_label.text = ""

func refresh() -> void:
	var lead: int = GameState.first_healthy_index()
	if lead >= 0:
		var c: Dictionary = GameState.party[lead]
		var zone_name: String = DataLoader.zones_db.get(GameState.zone, {}).get("name", "")
		status_label.text = "%s\nEquipe %d/6 · %s Nv.%d (%d/%d HP) · Cápsulas %d · Tônicos %d" % [
			zone_name, GameState.party.size(), c["name"], c["level"], c["currentHp"], c["maxHp"],
			GameState.item_count("aether_capsule"), GameState.item_count("vital_tonic")]
	if not battle_panel.visible or battle.player_creature.is_empty():
		return
	var p: Dictionary = battle.player_creature
	var e: Dictionary = battle.enemy_creature
	var owner_text: String = "Selvagem"
	if battle.is_trainer_battle():
		owner_text = "%s (+%d na reserva):" % [battle.trainer["name"], battle.reserve.size()]
	enemy_label.text = "%s %s (Nv.%d) · HP %d/%d" % [owner_text, e["name"], e["level"], e["currentHp"], e["maxHp"]]
	player_label.text = "Seu %s (Nv.%d) · HP %d/%d" % [p["name"], p["level"], p["currentHp"], p["maxHp"]]
	_rebuild_buttons()

func _rebuild_buttons() -> void:
	for row in [moves_row, actions_row, party_row]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	if not battle.in_battle:
		return
	var picking: bool = choosing_party or battle.must_switch
	moves_row.visible = not picking
	party_row.visible = picking
	if picking:
		for i in GameState.party.size():
			var c: Dictionary = GameState.party[i]
			var choice := UiKit.button("%s Nv.%d  %d/%d" % [c["name"], c["level"], c["currentHp"], c["maxHp"]], battle.switch_to.bind(i))
			choice.disabled = not battle.can_switch_to(i)
			party_row.add_child(choice)
		if not battle.must_switch:
			actions_row.add_child(UiKit.button("Voltar", _toggle_party))
	else:
		for move_id in battle.player_creature["moves"]:
			var move_btn := UiKit.button(str(DataLoader.get_move(move_id)["name"]), battle.execute_player_move.bind(move_id))
			move_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			moves_row.add_child(move_btn)
		if not battle.is_trainer_battle():
			actions_row.add_child(UiKit.button("Cápsula (%d)" % GameState.item_count("aether_capsule"), battle.attempt_throw_capsule))
		actions_row.add_child(UiKit.button("Tônico (%d)" % GameState.item_count("vital_tonic"), battle.use_tonic))
		actions_row.add_child(UiKit.button("Trocar", _toggle_party))
	if not battle.is_trainer_battle():
		actions_row.add_child(UiKit.button("Fugir", battle.flee))
	_focus_first.call_deferred()

func _toggle_party() -> void:
	choosing_party = not choosing_party
	refresh()

func _focus_first() -> void:
	for row in [moves_row, party_row, actions_row]:
		if not row.visible:
			continue
		for child in row.get_children():
			if child is Button and not child.disabled and child.is_inside_tree():
				child.grab_focus()
				return
