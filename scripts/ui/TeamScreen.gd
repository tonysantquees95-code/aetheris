extends Control
## Equipe e caixa. Toque numa criatura para ver detalhes e escolher o que fazer.

signal closed

var party_list: VBoxContainer
var box_list: VBoxContainer
var party_title: Label
var box_title: Label
var info: Label
var actions: HFlowContainer
var picked_party: int = -1
var picked_box: int = -1

func _ready() -> void:
	theme = UiKit.theme()
	var background := ColorRect.new()
	background.color = Color(0.04, 0.08, 0.15)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var root := UiKit.box(true, 12)
	UiKit.safe_margin(self).add_child(root)

	var columns := UiKit.box(false, 20)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)
	party_title = UiKit.label("", 28)
	party_list = _column(columns, party_title)
	box_title = UiKit.label("", 28)
	box_list = _column(columns, box_title)

	info = UiKit.label("")
	info.custom_minimum_size.y = 64
	root.add_child(info)
	actions = HFlowContainer.new()
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("h_separation", 12)
	actions.add_theme_constant_override("v_separation", 12)
	root.add_child(actions)

func _column(parent: Control, heading: Label) -> VBoxContainer:
	var column := UiKit.box(true, 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	column.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var list := UiKit.box(true, 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list

func open() -> void:
	picked_party = -1
	picked_box = -1
	_refresh()

func close() -> void:
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func pick_party(index: int) -> void:
	picked_party = -1 if picked_party == index else index
	_refresh()

func pick_box(index: int) -> void:
	picked_box = -1 if picked_box == index else index
	_refresh()

func _refresh() -> void:
	party_title.text = "Equipe %d/%d" % [GameState.party.size(), GameState.MAX_PARTY_SIZE]
	box_title.text = "Caixa (%d)" % GameState.storage_box.size()
	_fill(party_list, GameState.party, picked_party, pick_party)
	_fill(box_list, GameState.storage_box, picked_box, pick_box)
	if GameState.storage_box.is_empty():
		box_list.add_child(UiKit.label("Vazia. Com a equipe cheia,\nas capturas vêm para cá."))

	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	var both: bool = picked_party >= 0 and picked_box >= 0
	var shown: Dictionary = {}
	if picked_box >= 0:
		shown = GameState.storage_box[picked_box]
	elif picked_party >= 0:
		shown = GameState.party[picked_party]
	if shown.is_empty():
		info.text = "Toque numa criatura. Para trocar, marque uma de cada lado."
	elif both:
		info.text = "Trocar %s (equipe) por %s (caixa)?" % [GameState.party[picked_party]["name"], shown["name"]]
	else:
		var moves: Array = shown["moves"].map(func(id: Variant) -> String: return DataLoader.get_move(str(id))["name"])
		info.text = "%s · %s · XP %d/%d\nGolpes: %s" % [shown["name"], UiKit.type_names(shown["types"]), shown["xp"], shown["nextLevelXp"], ", ".join(moves)]

	if both:
		_action("Trocar", GameState.can_swap(picked_party, picked_box), GameState.swap_with_box.bind(picked_party, picked_box))
	elif picked_party >= 0:
		_action("Ir na frente", picked_party > 0, GameState.make_lead.bind(picked_party))
		_action("Guardar na caixa", GameState.can_deposit(picked_party), GameState.deposit.bind(picked_party))
	elif picked_box >= 0:
		_action("Levar na equipe", GameState.party.size() < GameState.MAX_PARTY_SIZE, GameState.withdraw.bind(picked_box))
	var back := UiKit.button("Voltar ao jogo", close)
	actions.add_child(back)
	(func() -> void:
		if is_instance_valid(back) and back.is_inside_tree():
			back.grab_focus()).call_deferred()

func _fill(list: VBoxContainer, creatures: Array[Dictionary], picked: int, on_pick: Callable) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for i in creatures.size():
		var c: Dictionary = creatures[i]
		var mark: String = "✓ " if i == picked else ""
		var entry := UiKit.button("%s%s  Nv.%d  %d/%d HP" % [mark, c["name"], c["level"], c["currentHp"], c["maxHp"]], on_pick.bind(i))
		entry.toggle_mode = true
		entry.set_pressed_no_signal(i == picked)
		entry.clip_text = true
		list.add_child(entry)

func _action(text: String, allowed: bool, change: Callable) -> void:
	var b := UiKit.button(text, func() -> void:
		change.call()
		picked_party = -1
		picked_box = -1
		_refresh.call_deferred())
	b.disabled = not allowed
	actions.add_child(b)
