class_name ModelKit
extends RefCounted
## Carrega os modelos .glb e controla as animações "idle" e "walk".

static func spawn(model_id: String) -> Node3D:
	var path := "res://assets/models/%s.glb" % model_id
	if not ResourceLoader.exists(path):
		var fallback := MeshInstance3D.new()
		fallback.mesh = SphereMesh.new()
		fallback.position.y = 0.5
		return fallback
	var model: Node3D = (load(path) as PackedScene).instantiate()
	play(model, "idle")
	return model

static func play(model: Node3D, anim: String) -> void:
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null or not player.has_animation(anim) or player.current_animation == anim:
		return
	player.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
	player.play(anim, 0.15)
