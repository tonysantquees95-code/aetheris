extends Area3D

signal encounter_triggered(species_id: String, level: int)

@export var patrol_radius: float = 3.5
@export var move_speed: float = 2.2

var model: Node3D

var species_id: String = "brisaclaw"
var level: int = 4
var origin_pos: Vector3
var patrol_target: Vector3
var active_in_world: bool = false
var paused: bool = true

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	visible = false

## Reaparece longe do jogador, com a cor da espécie.
func respawn(new_species: String, new_level: int, player_pos: Vector3) -> void:
	species_id = new_species
	level = new_level
	var pos := Vector3(randf_range(-12.0, 12.0), 1.0, randf_range(-12.0, 12.0))
	if Vector2(pos.x - player_pos.x, pos.z - player_pos.z).length() < 7.0:
		pos.x = -12.0 if player_pos.x > 0.0 else 12.0
	global_position = pos
	origin_pos = pos
	_pick_new_target()
	if model != null:
		remove_child(model)
		model.queue_free()
	model = ModelKit.spawn(species_id)
	model.position.y = -1.0
	model.scale = Vector3.ONE * 1.3
	add_child(model)
	visible = true
	active_in_world = true

func _process(delta: float) -> void:
	if paused or not active_in_world:
		return
	var to_target := patrol_target - global_position
	to_target.y = 0.0
	if to_target.length() < 0.35:
		_pick_new_target()
	else:
		global_position += to_target.normalized() * move_speed * delta
		if model != null:
			model.rotation.y = lerp_angle(model.rotation.y, atan2(to_target.x, to_target.z), minf(1.0, 8.0 * delta))
			ModelKit.play(model, "walk")

func _pick_new_target() -> void:
	var angle := randf() * TAU
	var dist := randf_range(0.8, patrol_radius)
	patrol_target = origin_pos + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)

func _on_body_entered(body: Node3D) -> void:
	if active_in_world and not paused and body.is_in_group("player"):
		active_in_world = false
		visible = false
		encounter_triggered.emit(species_id, level)
