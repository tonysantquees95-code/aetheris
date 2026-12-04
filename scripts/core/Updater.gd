extends Node
## Procura a versão publicada no GitHub (tags "1.N") e abre o download no navegador.
## O Android pede o toque para instalar. Em build local (número 0) a procura funciona, mas nunca "atualiza".

signal changed

const LATEST: String = "https://api.github.com/repos/tonysantquees95-code/aetheris/releases/latest"

var status: String = ""
var download_url: String = ""
var busy: bool = false

func installed_build() -> int:
	return int(ProjectSettings.get_setting("application/config/build", 0))

func check() -> void:
	if busy:
		return
	busy = true
	download_url = ""
	_say("Procurando atualização...")
	var request := HTTPRequest.new()
	request.timeout = 15.0
	add_child(request)
	request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		request.queue_free()
		busy = false
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			_say("Não consegui procurar agora. Confira a internet.")
		else:
			read_release(JSON.parse_string(body.get_string_from_utf8())))
	if request.request(LATEST, ["User-Agent: Aetheris", "Accept: application/vnd.github+json"]) != OK:
		request.queue_free()
		busy = false
		_say("Não consegui procurar agora.")

## Separado para ser testado sem internet.
func read_release(data: Variant) -> void:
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
	_say("Versão %s disponível. Toque em Baixar e depois no arquivo para instalar." % tag if not download_url.is_empty() else "Você já está na versão mais nova.")

func download() -> void:
	if not download_url.is_empty():
		OS.shell_open(download_url)

func _say(text: String) -> void:
	status = text
	changed.emit()
