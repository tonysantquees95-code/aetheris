extends Node
## Música e efeitos. Todo botão do jogo ganha o clique automaticamente.

var music_player: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
var current_music: String = ""
var next_voice: int = 0

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	for i in 6:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	Config.changed.connect(_apply_volume)
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is Button:
			(node as Button).pressed.connect(play.bind("click")))
	_apply_volume()

func music(track: String) -> void:
	if track == current_music:
		return
	current_music = track
	var stream := load("res://assets/audio/music_%s.wav" % track) as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	music_player.stream = stream
	if Config.music > 0:
		music_player.play()

func play(effect: String) -> void:
	if Config.sfx == 0:
		return
	var voice: AudioStreamPlayer = voices[next_voice]
	next_voice = (next_voice + 1) % voices.size()
	voice.stream = load("res://assets/audio/sfx_%s.wav" % effect)
	voice.volume_db = linear_to_db(Config.VOLUMES[Config.sfx])
	voice.play()

func _apply_volume() -> void:
	if Config.music == 0:
		music_player.stop()
		return
	music_player.volume_db = linear_to_db(Config.VOLUMES[Config.music] * 0.6)
	if music_player.stream != null and not music_player.playing:
		music_player.play()
