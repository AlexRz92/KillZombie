extends Node
## Sonidos y musica. Uso: Sfx.play("hit")

const NAMES := ["slash", "hit", "kunai", "bolt", "frost", "boom", "gem", "coin", "levelup", "hurt", "die", "roar",
	"click", "upgrade", "chest", "gameover", "spit", "whoosh", "rumble", "fire", "gun", "shotgun", "tab", "open", "epic", "legend",
	"boss_in", "boss_rage", "boss_die", "horn", "ab_knight", "ab_barbarian", "ab_rogue", "ab_mage", "ab_ranger", "ab_necro",
	"vortex", "saw", "meteor", "holy", "dark", "shield", "splash"]
## estos mandan: bajan la musica mientras suenan
const BIG := {"boss_in": 3.2, "boss_rage": 2.8, "boss_die": 3.4, "ab_knight": 1.4, "ab_barbarian": 1.3, "ab_rogue": 1.1, "ab_mage": 1.7, "ab_ranger": 1.2, "ab_necro": 1.9}

var streams := {}
var muted := false
var players: Array = []
var last_play := {}
var music: AudioStreamPlayer      # la que suena; la otra se usa para cruzar una pista con la siguiente
var music_b: AudioStreamPlayer
var track := "menu"
const MUSIC_DB := -8.0
var duck_tw: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		var s = load("res://assets/sfx/%s.wav" % n)
		if s:
			streams[n] = s
	for i in range(16):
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
	if BIG.has(n):
		_duck(BIG[n])
		pitch_var = 0.0
	for p in players:
		if not p.playing:
			p.stream = streams[n]
			p.volume_db = vol_db
			p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
			p.play()
			return


## La musica se aparta un momento y vuelve sola.
func _duck(t: float) -> void:
	if not music.playing:
		return
	if duck_tw != null and duck_tw.is_valid():
		duck_tw.kill()
	duck_tw = create_tween()
	duck_tw.tween_property(music, "volume_db", MUSIC_DB - 11.0, 0.08)
	duck_tw.tween_interval(t)
	duck_tw.tween_property(music, "volume_db", MUSIC_DB, 0.9)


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
	music.pitch_scale = 1.0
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
