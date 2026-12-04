class_name ModelPreview
extends SubViewportContainer
## Criatura girando dentro de uma tela 2D (escolha inicial e evolução).

var holder: Node3D

func _init(height: float = 220.0) -> void:
	custom_minimum_size = Vector2(height * 1.6, height)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	add_child(viewport)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.2, 2.9)
	camera.rotation_degrees.x = -12.0
	camera.fov = 40.0
	viewport.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	viewport.add_child(light)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.45
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	viewport.add_child(world_env)
	holder = Node3D.new()
	viewport.add_child(holder)

func show_model(model_id: String) -> void:
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	holder.add_child(ModelKit.spawn(model_id))
	holder.rotation.y = 0.5

func _process(delta: float) -> void:
	if is_visible_in_tree():
		holder.rotation.y += delta * 0.8
