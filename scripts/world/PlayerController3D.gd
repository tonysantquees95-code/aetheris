extends CharacterBody3D

@export var move_speed: float = 7.0
@export var rotation_speed: float = 10.0
@export var camera_offset: Vector3 = Vector3(0, 4.6, 6.4)

@onready var camera: Camera3D = $Camera3D

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var movement_locked: bool = false
var model: Node3D

func _ready() -> void:
	model = ModelKit.spawn("player")
	model.position.y = -0.8
	model.scale = Vector3.ONE * 1.3
	add_child(model)
	camera.top_level = true # a câmera segue a posição, mas não gira com o personagem
	camera.rotation = Vector3(deg_to_rad(-30.0), 0.0, 0.0)
	teleport(GameState.player_position)

func teleport(target: Vector3) -> void:
	global_position = target
	velocity = Vector3.ZERO
	GameState.player_position = target
	camera.global_position = target + camera_offset

func _physics_process(delta: float) -> void:
	if global_position.y < -5.0:
		teleport(GameState.safe_respawn_position)
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	var input_vec: Vector2 = Vector2.ZERO if movement_locked else InputRouter.get_move_vector()
	velocity.x = input_vec.x * move_speed
	velocity.z = input_vec.y * move_speed
	if input_vec.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(input_vec.x, input_vec.y), minf(1.0, rotation_speed * delta))
	move_and_slide()
	ModelKit.play(model, "walk" if input_vec.length() > 0.05 else "idle")
	camera.global_position = global_position + camera_offset
	if not movement_locked and is_on_floor():
		GameState.player_position = global_position
