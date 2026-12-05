extends Node
## Procura a versão publicada no GitHub (tags "1.N"), baixa o APK dentro do jogo com barra de progresso,
## confere o arquivo e entrega ao Android para instalar quando a pessoa tocar.
## Em build local (número 0) a procura funciona, mas nunca "atualiza".

signal changed

enum State { IDLE, CHECKING, AVAILABLE, DOWNLOADING, READY }

const LATEST: String = "https://api.github.com/repos/tonysantquees95-code/aetheris/releases/latest"
const FOLDER: String = "user://atualizacao"
const FILE: String = FOLDER + "/Aetheris.apk"
const INSTALLER: String = "AetherisInstalador"

var state: State = State.IDLE
var status: String = ""
var download_url: String = ""
var version: String = ""
var expected_size: int = 0
var expected_hash: String = ""
var progress: float = 0.0

var _download: HTTPRequest

func installed_build() -> int:
	return int(ProjectSettings.get_setting("application/config/build", 0))

func check() -> void:
	if state == State.CHECKING or state == State.DOWNLOADING:
		return
	state = State.CHECKING
	download_url = ""
	_say("Procurando atualização...")
	var request := HTTPRequest.new()
	request.timeout = 15.0
	request.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(request)
	request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		request.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			_fail("Não consegui procurar agora. Confira a internet.")
		else:
			read_release(JSON.parse_string(body.get_string_from_utf8())))
	if request.request(LATEST, ["User-Agent: Aetheris", "Accept: application/vnd.github+json"]) != OK:
		request.queue_free()
		_fail("Não consegui procurar agora.")

## Separado para ser testado sem internet.
func read_release(data: Variant) -> void:
	state = State.IDLE
	download_url = ""
	if not data is Dictionary:
		_say("Resposta inesperada. Tente depois.")
		return
	var tag: String = str(data.get("tag_name", ""))
	var number: int = int(tag.trim_prefix("1.")) if tag.begins_with("1.") else 0
	var assets: Variant = data.get("assets")
	if assets is Array:
		for asset in assets:
			var url: String = str(asset.get("browser_download_url", "")) if asset is Dictionary else ""
			if url.begins_with("https://github.com/tonysantquees95-code/aetheris/") and url.ends_with("/Aetheris.apk") \
					and installed_build() > 0 and number > installed_build():
				download_url = url
				version = tag
				expected_size = int(asset.get("size", 0))
				var digest: Variant = asset.get("digest")
				expected_hash = str(digest).trim_prefix("sha256:") if digest != null else ""
	if download_url.is_empty():
		_say("Você já está na versão mais nova.")
	else:
		state = State.AVAILABLE
		_say("Versão %s disponível." % version)

func download() -> void:
	if state != State.AVAILABLE:
		return
	# Sem o instalador (PC), abre no navegador.
	if not Engine.has_singleton(INSTALLER):
		OS.shell_open(download_url)
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.remove_absolute(FILE)
	_download = HTTPRequest.new()
	_download.download_file = FILE
	_download.timeout = 600.0
	_download.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_download)
	_download.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		finish_download(result == HTTPRequest.RESULT_SUCCESS and code == 200))
	if _download.request(download_url, ["User-Agent: Aetheris"]) != OK:
		finish_download(false)
		return
	progress = 0.0
	state = State.DOWNLOADING
	_say("Baixando a versão %s... 0%%" % version)

func _process(_delta: float) -> void:
	if state != State.DOWNLOADING or not is_instance_valid(_download):
		return
	var total: int = expected_size if expected_size > 0 else _download.get_body_size()
	if total <= 0:
		return
	var now: float = clampf(float(_download.get_downloaded_bytes()) / total, 0.0, 1.0)
	if int(now * 100) != int(progress * 100):
		progress = now
		_say("Baixando a versão %s... %d%%" % [version, int(now * 100)])

func finish_download(ok: bool) -> void:
	if is_instance_valid(_download):
		_download.queue_free()
	if ok and file_is_good(FILE):
		progress = 1.0
		state = State.READY
		_say("Versão %s baixada. Toque em Instalar." % version)
	else:
		DirAccess.remove_absolute(FILE)
		state = State.AVAILABLE
		_say("O download falhou. Confira a internet e tente de novo.")

## Confere tamanho e, quando o GitHub informa, a impressão digital do arquivo.
func file_is_good(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var size: int = file.get_length()
	file.close()
	if size <= 0 or (expected_size > 0 and size != expected_size):
		return false
	return expected_hash.is_empty() or FileAccess.get_sha256(path) == expected_hash

func install() -> void:
	if state != State.READY or not Engine.has_singleton(INSTALLER):
		return
	if not FileAccess.file_exists(FILE):
		state = State.AVAILABLE
		_say("O arquivo sumiu. Baixe de novo.")
		return
	var answer: String = str(Engine.get_singleton(INSTALLER).call("instalar", ProjectSettings.globalize_path(FILE)))
	if answer == "permissao":
		_say("Permita instalar apps pelo Aetheris, volte e toque em Instalar.")
	elif answer != "ok":
		_say("Não consegui abrir o instalador.")
	else:
		_say("Confirme a instalação na tela do Android.")

func _fail(text: String) -> void:
	state = State.IDLE
	_say(text)

func _say(text: String) -> void:
	status = text
	changed.emit()
