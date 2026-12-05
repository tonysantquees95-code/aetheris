extends Control
## Menu de pausa, configurações e confirmação de saída.

signal closed
signal save_requested
signal load_requested
signal quit_requested

var column: BoxContainer
var page: String = "menu"
var from_title: bool = false
var update_label: Label
var download_button: Button
var check_button: Button
var progress_bar: ProgressBar

func _ready() -> void:
	theme = UiKit.theme()
	var background := ColorRect.new()
	background.color = Color(0.04, 0.08, 0.15, 0.96)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	UiKit.safe_margin(self).add_child(center)
	column = UiKit.box(true, 16)
	column.custom_minimum_size.x = 760
	center.add_child(column)
	Updater.changed.connect(_refresh_update)

func open(start_page: String = "menu", opened_from_title: bool = false) -> void:
	from_title = opened_from_title
	_show(start_page)

## Voltar do Android ou Esc: sobe um nível.
func back() -> void:
	if page != "menu" and not from_title:
		_show("menu")
	else:
		closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()

func _show(next: String) -> void:
	page = next
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	var first: Button
	if page == "menu":
		column.add_child(UiKit.label("Menu", 36))
		first = _add("Voltar ao jogo", func() -> void: closed.emit())
		_add("Salvar", func() -> void: save_requested.emit())
		_add("Carregar", func() -> void: load_requested.emit())
		_add("Configurações", _show.bind("settings"))
		_add("Atualizar", _show.bind("update"))
		_add("Sair do jogo", _show.bind("quit"))
	elif page == "update":
		column.add_child(UiKit.label("Atualizar", 36))
		column.add_child(UiKit.label("Versão instalada: %s" % ProjectSettings.get_setting("application/config/version", "?")))
		update_label = UiKit.label(Updater.status)
		column.add_child(update_label)
		progress_bar = ProgressBar.new()
		progress_bar.max_value = 1.0
		progress_bar.step = 0.001
		progress_bar.show_percentage = false
		progress_bar.custom_minimum_size.y = 24
		column.add_child(progress_bar)
		check_button = _add("Procurar atualização", Updater.check)
		first = check_button
		download_button = _add("Baixar", _update_action)
		_add("Voltar", back)
		_refresh_update()
	elif page == "quit":
		column.add_child(UiKit.label("Sair do jogo?", 36))
		column.add_child(UiKit.label("O progresso é salvo antes de fechar."))
		first = _add("Continuar jogando", func() -> void: closed.emit())
		_add("Salvar e sair", func() -> void: quit_requested.emit())
	else:
		column.add_child(UiKit.label("Configurações", 36))
		_choice("Música", "music", Config.LEVELS)
		_choice("Efeitos", "sfx", Config.LEVELS)
		_choice("Gráficos", "graphics", Config.PROFILES)
		column.add_child(UiKit.label("Economia: 30 quadros, gasta menos bateria. Bonito: sombras e bordas suaves.", 18))
		var screen := DisplayServer.screen_get_size()
		var window := DisplayServer.window_get_size()
		column.add_child(UiKit.label("Versão %s · tela %d×%d · jogo %d×%d" % [
			ProjectSettings.get_setting("application/config/version", "?"), screen.x, screen.y, window.x, window.y], 16))
		first = _add("Voltar", back)
	if first.disabled:
		first = column.get_child(column.get_child_count() - 1)
	first.grab_focus.call_deferred()

func _refresh_update() -> void:
	if page == "update" and is_instance_valid(update_label):
		update_label.text = Updater.status
		var state: int = Updater.state
		download_button.visible = state == Updater.State.AVAILABLE or state == Updater.State.READY
		download_button.text = "Instalar" if state == Updater.State.READY else "Baixar"
		check_button.disabled = state == Updater.State.CHECKING or state == Updater.State.DOWNLOADING
		progress_bar.visible = state == Updater.State.DOWNLOADING or state == Updater.State.READY
		progress_bar.value = Updater.progress

func _update_action() -> void:
	if Updater.state == Updater.State.READY:
		Updater.install()
	else:
		Updater.download()

func _add(text: String, action: Callable) -> Button:
	var button := UiKit.button(text, action)
	column.add_child(button)
	return button

func _choice(title: String, key: String, options: Array[String]) -> void:
	var row := UiKit.box(false, 14)
	column.add_child(row)
	var name_label := UiKit.label(title)
	name_label.custom_minimum_size.x = 120
	row.add_child(name_label)
	var group := ButtonGroup.new()
	for i in options.size():
		var selected: bool = int(Config.get(key)) == i
		var button := UiKit.button(("✓ " if selected else "") + options[i], func() -> void: pass)
		button.toggle_mode = true
		button.button_group = group
		button.set_pressed_no_signal(selected)
		button.custom_minimum_size.x = 0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggled.connect(func(on: bool) -> void:
			button.text = ("✓ " if on else "") + options[i]
			if on:
				Config.set_value(key, i))
		row.add_child(button)
