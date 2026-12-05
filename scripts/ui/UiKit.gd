class_name UiKit
extends RefCounted
## Visual do jogo e margens seguras, usados por todas as telas.

const PANEL: Color = Color(0.07, 0.11, 0.2, 0.93)
const BUTTON: Color = Color(0.13, 0.22, 0.36)
const ACCENT: Color = Color(0.25, 0.85, 0.8)
const TEXT: Color = Color(0.94, 0.97, 1.0)

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 22
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, 18))
	t.set_stylebox("normal", "Button", _box(BUTTON, 12))
	t.set_stylebox("hover", "Button", _box(BUTTON.lightened(0.12), 12))
	t.set_stylebox("pressed", "Button", _box(ACCENT.darkened(0.45), 12, ACCENT))
	t.set_stylebox("disabled", "Button", _box(BUTTON.darkened(0.45), 12))
	var focus := _box(Color.TRANSPARENT, 12, ACCENT)
	focus.draw_center = false
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", TEXT)
	var track := _box(BUTTON.darkened(0.45), 12)
	var fill := _box(ACCENT, 12)
	track.set_content_margin_all(0)
	fill.set_content_margin_all(0)
	t.set_stylebox("background", "ProgressBar", track)
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_color("font_color", "Label", TEXT)
	return t

static func type_names(types: Array) -> String:
	var names: Dictionary = {"FIRE": "Fogo", "WATER": "Água", "NATURE": "Natureza", "WIND": "Vento", "ROCK": "Rocha"}
	return " / ".join(types.map(func(t: Variant) -> String: return names.get(t, "Neutro")))

static func button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 64)
	b.pressed.connect(action)
	return b

static func label(text: String, font_size: int = 22) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func box(vertical: bool, gap: int = 12) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	return b

## position = (esquerda, topo); size = (direita, base), em coordenadas da interface.
static func safe_insets(node: CanvasItem) -> Rect2:
	if not OS.has_feature("mobile"):
		return Rect2()
	var screen := Vector2(DisplayServer.window_get_size())
	var display := Vector2(DisplayServer.screen_get_size())
	# Com as barras do sistema fixas, o Android já põe o jogo entre elas: não há o que descontar.
	if screen.x < display.x or screen.y < display.y:
		return Rect2()
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if screen.x <= 0.0 or screen.y <= 0.0:
		return Rect2()
	var factor: Vector2 = node.get_viewport_rect().size / screen
	var top_left: Vector2 = safe.position.max(Vector2.ZERO) * factor
	var bottom_right: Vector2 = (screen - safe.end).max(Vector2.ZERO) * factor
	return Rect2(top_left, bottom_right)

static func safe_margin(owner_node: Control) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owner_node.add_child(margin)
	var apply := func() -> void:
		var inset: Rect2 = safe_insets(owner_node)
		margin.add_theme_constant_override("margin_left", int(inset.position.x) + 16)
		margin.add_theme_constant_override("margin_top", int(inset.position.y) + 12)
		margin.add_theme_constant_override("margin_right", int(inset.size.x) + 16)
		margin.add_theme_constant_override("margin_bottom", int(inset.size.y) + 12)
	apply.call()
	owner_node.get_viewport().size_changed.connect(apply)
	return margin

static func _box(color: Color, radius: int, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(12)
	if border.a > 0.0:
		s.set_border_width_all(3)
		s.border_color = border
	return s
