class_name Scenery
extends RefCounted
## Árvores, pedras e tufos sem colisão: árvores e pedras ficam fora das paredes.

static func build(zone_id: String, ground: Color) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(zone_id) # o mesmo cenário toda vez
	var leaf: Color = {"clareira": Color(0.16, 0.5, 0.25), "bosque": Color(0.07, 0.27, 0.2), "falesias": Color(0.6, 0.28, 0.12)}.get(zone_id, ground)
	var rock := Color(0.45, 0.42, 0.4) if zone_id != "falesias" else Color(0.45, 0.24, 0.17)

	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.2
	trunk.bottom_radius = 0.3
	trunk.height = 1.4
	trunk.radial_segments = 6
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.4
	crown.height = 2.8
	crown.radial_segments = 7
	var stone := SphereMesh.new()
	stone.radius = 0.8
	stone.height = 1.1
	stone.radial_segments = 6
	stone.rings = 3
	var tuft := CylinderMesh.new()
	tuft.top_radius = 0.0
	tuft.bottom_radius = 0.18
	tuft.height = 0.35
	tuft.radial_segments = 4

	var trunks: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	var tufts: Array[Transform3D] = []
	for i in 130:
		var at := Vector3(rng.randf_range(-32, 32), 0, rng.randf_range(-34, 26))
		if absf(at.x) < 22.5 and absf(at.z) < 22.5:
			continue
		var s: float = rng.randf_range(0.8, 1.4)
		var basis := Basis.from_scale(Vector3.ONE * s)
		if rng.randf() < (0.75 if zone_id != "falesias" else 0.2):
			trunks.append(Transform3D(basis, at + Vector3(0, -0.4 + 0.7 * s, 0)))
			crowns.append(Transform3D(basis, at + Vector3(0, -0.4 + 2.5 * s, 0)))
		else:
			stones.append(Transform3D(basis.rotated(Vector3.UP, rng.randf() * TAU), at))
	for i in 220:
		var at := Vector3(rng.randf_range(-19, 19), 0.17, rng.randf_range(-19, 19))
		tufts.append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.6, 1.3)), at))

	# chão além das paredes, para o cenário não flutuar
	var apron := PlaneMesh.new()
	apron.size = Vector2(120, 120)
	_batch(root, apron, ground.darkened(0.18), [Transform3D(Basis.IDENTITY, Vector3(0, -0.55, 0))])
	_batch(root, trunk, Color(0.36, 0.23, 0.14), trunks)
	_batch(root, crown, leaf, crowns)
	_batch(root, stone, rock, stones)
	_batch(root, tuft, ground.lightened(0.18), tufts)
	return root

static func _batch(root: Node3D, mesh: Mesh, color: Color, transforms: Array) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
