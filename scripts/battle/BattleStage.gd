extends Node3D
## Palco 3D da batalha. Só desenha: as regras continuam no BattleController.

const STEP: float = 0.45
const PLAYER_SPOT := Vector3(-2.2, 0, 0.6)
const ENEMY_SPOT := Vector3(2.2, 0, -0.6)

var battle: Node
var camera: Camera3D
var ground: StandardMaterial3D
var spots: Array[Node3D] = []
var shown: Array[String] = ["", ""]
var next_free: float = 0.0 # segundos até terminar a fila de golpes

func _ready() -> void:
	position = Vector3(0, -60, 0)
	camera = Camera3D.new()
	camera.position = Vector3(0, 2.6, 7.2)
	camera.rotation_degrees.x = -10.0
	camera.fov = 55.0
	camera.v_offset = -1.5 # sobe o palco na tela, acima do painel de batalha
	add_child(camera)
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 40.0
	floor_mesh.bottom_radius = 40.0
	floor_mesh.height = 0.2
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	floor_node.position.y = -0.1
	ground = StandardMaterial3D.new()
	floor_node.material_override = ground
	add_child(floor_node)
	for at in [PLAYER_SPOT, ENEMY_SPOT]:
		var spot := Node3D.new()
		spot.position = at
		spot.rotation.y = PI / 2.0 - 0.45 if at.x < 0.0 else -PI / 2.0 + 0.45
		spot.scale = Vector3.ONE * 1.25
		add_child(spot)
		spots.append(spot)
	visible = false

func bind(controller: Node) -> void:
	battle = controller
	battle.battle_state_changed.connect(_schedule_sync)
	battle.attack_performed.connect(_on_attack)

func open(ground_color: Color) -> void:
	ground.albedo_color = ground_color
	shown = ["", ""]
	next_free = 0.0
	for spot in spots:
		_clear(spot)
	visible = true
	camera.make_current()

func close() -> void:
	visible = false
	camera.clear_current()

func _process(delta: float) -> void:
	next_free = maxf(0.0, next_free - delta)

func _clear(spot: Node3D) -> void:
	for child in spot.get_children():
		spot.remove_child(child)
		child.queue_free()

func _schedule_sync() -> void:
	if next_free <= 0.0:
		_sync()
	else:
		get_tree().create_timer(next_free).timeout.connect(_sync)

func _sync() -> void:
	if not visible or battle.player_creature.is_empty():
		return
	var creatures: Array = [battle.player_creature, battle.enemy_creature]
	for i in 2:
		var id: String = creatures[i]["speciesId"]
		var key: String = id + str(creatures[i]["uid"])
		if shown[i] != key:
			shown[i] = key
			_clear(spots[i])
			var model := ModelKit.spawn(id)
			spots[i].add_child(model)
			model.scale = Vector3.ONE * 0.2
			create_tween().tween_property(model, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK)
		if int(creatures[i]["currentHp"]) <= 0 and spots[i].get_child_count() > 0:
			create_tween().tween_property(spots[i].get_child(0), "scale", Vector3(1, 0.05, 1), 0.35)

func _on_attack(by_player: bool, hit: bool, damage: int) -> void:
	var delay: float = minf(next_free, STEP * 2.0) # toques rápidos não acumulam fila
	next_free = delay + STEP
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if not visible:
		return
	var from: Node3D = spots[0 if by_player else 1]
	var to: Node3D = spots[1 if by_player else 0]
	var home: Vector3 = PLAYER_SPOT if by_player else ENEMY_SPOT
	var target_home: Vector3 = ENEMY_SPOT if by_player else PLAYER_SPOT
	var tween := create_tween()
	tween.tween_property(from, "position", home.lerp(target_home, 0.55), 0.14)
	tween.tween_callback(func() -> void: Sfx.play("hit" if hit and damage > 0 else "miss"))
	if hit and damage > 0:
		tween.tween_property(to, "position", target_home + Vector3(0.35 if by_player else -0.35, 0, 0), 0.05)
		tween.tween_property(to, "position", target_home, 0.1)
	tween.tween_property(from, "position", home, 0.14)
