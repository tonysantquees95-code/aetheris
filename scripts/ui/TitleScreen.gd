extends Control
## Novo jogo (com escolha do inicial) e Continuar.

signal new_game_requested(starter_id: String)
signal continue_requested
signal settings_requested
signal update_requested

var column: BoxContainer
var has_save: bool = false
var selected: String = GameState.STARTERS[0]

func _ready() -> void:
	theme = UiKit.theme()
	var background := ColorRect.new()
	background.color = Color(0.04, 0.08, 0.15)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	UiKit.safe_margin(self).add_child(center)
	column = UiKit.box(true, 14)
	column.custom_minimum_size.x = 700
	center.add_child(column)

func open(save_available: bool, notice: String = "") -> void:
	has_save = save_available
	_show_menu(notice)

func _show_menu(notice: String = "") -> void:
	_clear()
	column.add_child(UiKit.label("PROJETO AETHERIS", 52))
	if not notice.is_empty():
		column.add_child(UiKit.label(notice))
	var continue_btn := UiKit.button("Continuar", func() -> void: continue_requested.emit())
	continue_btn.disabled = not has_save
	var new_btn := UiKit.button("Novo Jogo", _on_new_pressed)
	column.add_child(continue_btn)
	column.add_child(new_btn)
	column.add_child(UiKit.button("Configurações", func() -> void: settings_requested.emit()))
	column.add_child(UiKit.button("Atualizar", func() -> void: update_requested.emit()))
	(continue_btn if has_save else new_btn).grab_focus()

func _on_new_pressed() -> void:
	if not has_save:
		_show_starters()
		return
	_clear()
	column.add_child(UiKit.label("Começar de novo?", 36))
	column.add_child(UiKit.label("O progresso salvo será substituído."))
	var back := UiKit.button("Voltar", func() -> void: _show_menu())
	column.add_child(back)
	column.add_child(UiKit.button("Sim, começar de novo", _show_starters))
	back.grab_focus()

func _show_starters() -> void:
	_clear()
	column.add_child(UiKit.label("Escolha sua criatura inicial", 36))
	var row := UiKit.box(false, 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	var preview := ModelPreview.new(200.0)
	column.add_child(preview)
	column.move_child(preview, row.get_index())
	var group := ButtonGroup.new()
	for id in GameState.STARTERS:
		var sp: Dictionary = DataLoader.species_db.get(id, {})
		if sp.is_empty():
			continue
		var choice := UiKit.button("", func() -> void:
			selected = id
			preview.show_model(id))
		choice.toggle_mode = true
		choice.button_group = group
		choice.custom_minimum_size = Vector2(210, 110)
		choice.text = "%s\n%s" % [sp["name"], UiKit.type_names(sp["types"])]
		choice.toggled.connect(func(on: bool) -> void:
			choice.text = "%s%s\n%s" % ["✓ " if on else "", sp["name"], UiKit.type_names(sp["types"])])
		row.add_child(choice)
		if id == selected:
			choice.button_pressed = true
			preview.show_model(id)
			choice.grab_focus.call_deferred()
	column.add_child(UiKit.button("Começar aventura", func() -> void: new_game_requested.emit(selected)))
	column.add_child(UiKit.button("Voltar", func() -> void: _show_menu()))

func _clear() -> void:
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
