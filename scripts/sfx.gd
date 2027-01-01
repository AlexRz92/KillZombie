extends Node
## Sonidos y musica. Uso: Sfx.play("hit")

const NAMES := ["slash", "hit", "kunai", "bolt", "frost", "boom", "gem", "coin", "levelup", "hurt", "die", "roar",
	"click", "upgrade", "chest", "gameover", "spit", "whoosh", "rumble", "fire", "gun", "shotgun", "tab", "open", "epic", "legend"]

var streams := {}
var muted := false
var players: Array = []
var last_play := {}
var music: AudioStreamPlayer      # la que suena; la otra se usa para cruzar una pista con la siguiente
var music_b: AudioStreamPlayer
var track := "menu"
const MUSIC_DB := -8.0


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
	add_child(music)
	music_b = AudioStreamPlayer.new()
	add_child(music_b)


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


## Vibracion corta del telefono (en milisegundos).
func buzz(ms: int) -> void:
	if Save.vib_on and not muted and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


## Pone la musica de un sitio: "menu", el id de un mapa o "jefe". Cambia con un fundido.
func start_music(name := "") -> void:
	if name != "":
		if name == track and music.playing:
			return
		track = name
	elif music.playing:
		return
	if not Save.music_on:
		return
	var path := "res://assets/sfx/mus_%s.ogg" % track
	if not ResourceLoader.exists(path):
		return
	var st: AudioStreamOggVorbis = load(path)
	st.loop = true
	var old := music
	music = music_b
	music_b = old
	music.stream = st
	music.volume_db = -40.0
	music.play()
	var tw := create_tween().set_parallel()
	tw.tween_property(music, "volume_db", MUSIC_DB, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if old.playing:
		tw.tween_property(old, "volume_db", -45.0, 0.7)
		tw.chain().tween_callback(func():
			if old != music:
				old.stop())


func stop_music() -> void:
	music.stop()
	music_b.stop()
