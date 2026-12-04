extends Area3D

signal healing_requested(respawn_point: Vector3)

func _ready() -> void:
	body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			# ponto de retorno ao lado do cristal, para não reativar a cura ao reaparecer
			healing_requested.emit(global_position + Vector3(0, 0.2, 2.5)))
