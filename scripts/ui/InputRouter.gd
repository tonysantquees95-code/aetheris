extends Node
## Entrada unificada: teclado, controle e joystick virtual.

var virtual_move: Vector2 = Vector2.ZERO

func _ready() -> void:
	_add_stick("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_stick("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_stick("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_stick("move_back", JOY_AXIS_LEFT_Y, 1.0)

func get_move_vector() -> Vector2:
	if virtual_move.length() > 0.05:
		return virtual_move.limit_length(1.0)
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")

func _add_stick(action: String, axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = -1
	event.axis = axis
	event.axis_value = value
	InputMap.action_add_event(action, event)
