extends Node3D
## Pinta a área atual e cria as passagens e o treinador a partir de data/zones.

signal exit_touched(side: String)
signal trainer_touched(trainer_id: String)

const EXIT_Z: Dictionary = {"north": -18.0, "south": 18.0}
const TRAINER_POSITION: Vector3 = Vector3(6, 1.0, -7)

var spawned: Array[Node] = []

func apply(zone_id: String) -> void:
	for node in spawned:
		remove_child(node)
		node.queue_free()
	spawned.clear()
	var data: Dictionary = DataLoader.zones_db[zone_id]
	($Ground/MeshInstance3D as MeshInstance3D).set_surface_override_material(0, _material(_color(data["groundColor"])))
	($WorldEnvironment as WorldEnvironment).environment.background_color = _color(data["skyColor"])
	var scenery := Scenery.build(zone_id, _color(data["groundColor"]))
	add_child(scenery)
	spawned.append(scenery)
	for side in data["exits"]:
		var exit: Dictionary = data["exits"][side]
		var needed: String = str(exit.get("requires", ""))
		var open: bool = needed.is_empty() or needed in GameState.defeated_trainers
		var pad := BoxMesh.new()
		pad.size = Vector3(5, 0.2, 2)
		var title: String = DataLoader.zones_db[exit["to"]]["name"]
		var slab := MeshInstance3D.new()
		slab.mesh = pad
		slab.material_override = _material(Color(0.25, 0.85, 0.8) if open else Color(0.75, 0.2, 0.2))
		_marker(Vector3(0, 0.1, EXIT_Z[side]), slab,
			title if open else title + " (fechado)", Vector3(5, 3, 2), exit_touched.emit.bind(side))
	var trainer: Dictionary = DataLoader.trainers_db.get(data["trainer"], {})
	if not trainer.is_empty():
		var done: String = " (vencido)" if data["trainer"] in GameState.defeated_trainers else ""
		var person := ModelKit.spawn(str(data["trainer"]))
		person.position.y = -1.0
		person.scale = Vector3.ONE * 1.3
		_marker(TRAINER_POSITION, person, trainer["name"] + done, Vector3(2.6, 2, 2.6),
			trainer_touched.emit.bind(str(data["trainer"])))

func _marker(at: Vector3, visual: Node3D, text: String, area_size: Vector3, on_touch: Callable) -> void:
	var area := Area3D.new()
	area.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = area_size
	shape.shape = box
	area.add_child(shape)
	area.add_child(visual)
	var tag := Label3D.new()
	tag.text = text
	tag.position.y = 1.8
	tag.font_size = 64
	tag.pixel_size = 0.012
	tag.outline_size = 20
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	area.add_child(tag)
	area.body_entered.connect(func(body: Node3D) -> void:
		# confere a posição real: logo após um teleporte a física ainda pode ver a antiga
		var offset: Vector3 = body.global_position - area.global_position
		if body.is_in_group("player") and absf(offset.x) < area_size.x / 2.0 + 1.0 and absf(offset.z) < area_size.z / 2.0 + 1.0:
			on_touch.call())
	add_child(area)
	spawned.append(area)

func _color(rgb: Array) -> Color:
	return Color(rgb[0], rgb[1], rgb[2])

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material
