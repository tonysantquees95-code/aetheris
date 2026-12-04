extends Control
## Joystick virtual (canto inferior esquerdo). Só aparece em tela de toque.

const RADIUS: float = 110.0

var enabled_on_device: bool = false
var finger: int = -1
var knob: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	enabled_on_device = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() \
		or "--touch" in OS.get_cmdline_user_args()
	set_active(false)

func set_active(active: bool) -> void:
	visible = active and enabled_on_device
	_release()

func _center() -> Vector2:
	var inset: Rect2 = UiKit.safe_insets(self)
	return Vector2(inset.position.x + RADIUS + 40.0, size.y - inset.size.y - RADIUS - 30.0)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var local: Vector2 = make_input_local(event).position
		if event.pressed and finger < 0 and local.distance_to(_center()) <= RADIUS * 1.4:
			finger = event.index
			_move_knob(local)
		elif not event.pressed and event.index == finger:
			_release()
	elif event is InputEventScreenDrag and event.index == finger:
		_move_knob(make_input_local(event).position)

func _move_knob(local: Vector2) -> void:
	knob = (local - _center()).limit_length(RADIUS)
	InputRouter.virtual_move = knob / RADIUS
	queue_redraw()

func _release() -> void:
	finger = -1
	knob = Vector2.ZERO
	InputRouter.virtual_move = Vector2.ZERO
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release()

func _draw() -> void:
	draw_circle(_center(), RADIUS, Color(UiKit.PANEL, 0.55))
	draw_arc(_center(), RADIUS, 0.0, TAU, 64, UiKit.ACCENT, 4.0, true)
	draw_circle(_center() + knob, RADIUS * 0.42, UiKit.ACCENT)
