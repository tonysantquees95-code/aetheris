extends Node
## Preferências do aparelho (separadas do save): volumes e perfil gráfico.

signal changed

const LEVELS: Array[String] = ["Desligado", "Baixo", "Médio", "Alto"]
const PROFILES: Array[String] = ["Economia", "Equilibrado", "Bonito"]
const VOLUMES: Array[float] = [0.0, 0.25, 0.55, 1.0]

var path: String = "user://config.json"
var music: int = 2
var sfx: int = 2
var graphics: int = 1

func _ready() -> void:
	if FileAccess.file_exists(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			music = _read(data, "music", music, LEVELS.size())
			sfx = _read(data, "sfx", sfx, LEVELS.size())
			graphics = _read(data, "graphics", graphics, PROFILES.size())
	apply.call_deferred()

func set_value(key: String, value: int) -> void:
	set(key, value)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"music": music, "sfx": sfx, "graphics": graphics}))
	apply()

func apply() -> void:
	var viewport := get_tree().root
	viewport.scaling_3d_scale = [0.65, 0.85, 1.0][graphics]
	viewport.msaa_3d = Viewport.MSAA_2X if graphics == 2 else Viewport.MSAA_DISABLED
	Engine.max_fps = [30, 60, 60][graphics]
	changed.emit()

func shadows_enabled() -> bool:
	return graphics == 2

func _read(data: Dictionary, key: String, fallback: int, size: int) -> int:
	var value: Variant = data.get(key)
	return clampi(int(value), 0, size - 1) if value is float or value is int else fallback
