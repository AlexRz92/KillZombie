extends Node
## Sonidos y musica. Uso: Sfx.play("hit")

const NAMES := ["slash", "hit", "kunai", "bolt", "frost", "boom", "gem", "coin", "levelup", "hurt", "die", "roar",
	"click", "upgrade", "chest", "gameover", "spit", "whoosh", "rumble", "fire", "tab", "open", "epic", "legend"]

var streams := {}
var muted := false
var players: Array = []
var last_play := {}
var music: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		var s = load("res://assets/sfx/%s.wav" % n)
		if s:
			streams[n] = s
	for i in range(10):
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	music = AudioStreamPlayer.new()
	music.volume_db = -9.0
	var m = load("res://assets/sfx/music.wav")
	if m is AudioStreamWAV:
		m.loop_mode = AudioStreamWAV.LOOP_FORWARD
		m.loop_begin = 0
		m.loop_end = m.data.size() / 2
		music.stream = m
	add_child(music)


func play(n: String, vol_db := 0.0, pitch_var := 0.08) -> void:
	if muted or not Save.sfx_on or not streams.has(n):
		return
	var now := Time.get_ticks_msec()
	if now - int(last_play.get(n, 0)) < 45:
		return
	last_play[n] = now
	for p in players:
		if not p.playing:
			p.stream = streams[n]
			p.volume_db = vol_db
			p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
			p.play()
			return


func start_music() -> void:
	if Save.music_on and music.stream and not music.playing:
		music.play()


func stop_music() -> void:
	music.stop()
