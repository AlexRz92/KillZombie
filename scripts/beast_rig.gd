extends Node
## Mueve a una bestia sin esqueleto: camina, galopa, aletea y muerde cambiando los valores de su shader.
## Se usa como un AnimationPlayer: play("run"), current_animation, seek(), stop(), has_animation().

## Movimientos de una sola vez y lo que duran. attack/summon/Death_A los usan los jefes.
const ONCE := {"bite": 0.35, "cast": 0.5, "dance": 0.9, "attack": 1.25, "breath": 2.6, "summon": 1.2, "Death_A": 99.0}
# paso y velocidad del paso
const POSE := {"idle": [0.0, 1.0], "walk": [0.55, 8.5], "run": [1.0, 13.0], "bite": [0.0, 6.0], "cast": [0.0, 6.0], "dance": [0.0, 7.0],
	"attack": [0.0, 5.0], "breath": [0.0, 4.0], "summon": [0.0, 7.0], "Death_A": [0.0, 0.0]}

var mats: Array = []          # materiales del modelo
var model: Node3D
var fly := 0.0                # altura de vuelo; 0 = camina
var wings := false
var tempo := 1.0              # las grandes se mueven mas pesado
var speed := 1.0
var current_animation := ""
var t := 0.0
var phase := 0.0
var gait := 0.0
var flap := 0.0
var fold := 0.0
var lunge := 0.0
var air := 1.0                # 0 = posada en el suelo

var ap: AnimationPlayer       # solo las que traen esqueleto (hombre lobo, yeti)
var skel: Skeleton3D
var arms := 0.0               # brazos en alto, 0..1
var chest := 0.0


## Camina y corre con sus huesos; los golpes levantan los brazos encima de la pose.
func use_bones(a: AnimationPlayer, s: Skeleton3D) -> void:
	ap = a
	skel = s
	for n in ["walk", "run"]:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	# de pie: la postura de medio paso, quieta
	var w: Animation = ap.get_animation("walk")
	var still := Animation.new()
	still.length = 1.0
	still.loop_mode = Animation.LOOP_LINEAR
	for i in range(w.get_track_count()):
		var k := still.add_track(w.track_get_type(i))
		still.track_set_path(k, w.track_get_path(i))
		var at := w.length * 0.26
		match w.track_get_type(i):
			Animation.TYPE_POSITION_3D: still.position_track_insert_key(k, 0.0, w.position_track_interpolate(i, at))
			Animation.TYPE_ROTATION_3D: still.rotation_track_insert_key(k, 0.0, w.rotation_track_interpolate(i, at))
			Animation.TYPE_SCALE_3D: still.scale_track_insert_key(k, 0.0, w.scale_track_interpolate(i, at))
	ap.get_animation_library("").add_animation("still", still)
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.play("still")


func _bones(k: String, u: float, delta: float) -> void:
	var n: String = k if k in ["walk", "run"] else "still"
	if ap.current_animation != n:
		ap.play(n, 0.15)
	ap.advance(delta * tempo * (speed if n != "still" else 1.0) * 1.2)
	var up := 0.0
	var lean := 0.0
	match k:
		"bite":
			up = 1.0 - smoothstep(0.25, 0.55, u)
			lean = 0.7 * sin(u * PI)
		"cast", "dance", "summon":
			up = sin(u * PI)
			lean = -0.35 * sin(u * PI)
		"attack":
			up = smoothstep(0.0, 0.4, u) * (1.0 - smoothstep(0.68, 0.76, u))
			lean = -0.3 * up + 0.8 * smoothstep(0.68, 0.76, u) * (1.0 - smoothstep(0.85, 1.0, u))
	var e := minf(1.0, delta * 22.0)
	arms = lerpf(arms, up, e)
	chest = lerpf(chest, lean + sin(Time.get_ticks_msec() * 0.002) * 0.02, e)
	_turn("Spine", chest * 0.6)
	_turn("LeftArm", -arms * 2.3)
	_turn("RightArm", -arms * 2.3)


## Gira un hueso alrededor del eje de los hombros, sin importar como venga orientado.
func _turn(bone: String, a: float) -> void:
	var i := skel.find_bone(bone)
	if i < 0 or absf(a) < 0.001:
		return
	var par := skel.get_bone_global_pose(skel.get_bone_parent(i)).basis.orthonormalized()
	var q := Quaternion(par.inverse() * Basis(Vector3.RIGHT, a) * par)
	skel.set_bone_pose_rotation(i, (q * skel.get_bone_pose_rotation(i)).normalized())


func has_animation(k: String) -> bool:
	return POSE.has(k)


func play(k: String, _blend := 0.0, sp := 1.0) -> void:
	current_animation = k
	speed = sp
	t = 0.0


func stop() -> void:
	current_animation = ""
	model.rotation = Vector3.ZERO
	model.position = Vector3.ZERO


func seek(s: float, _update := false) -> void:
	for i in range(int(s / 0.03) + 1):
		_process(0.03)


func _process(delta: float) -> void:
	var k := current_animation if POSE.has(current_animation) else "idle"
	t += delta * (speed if ONCE.has(k) else 1.0) * (tempo if k == "cast" else 1.0)
	if ONCE.has(k) and t > ONCE[k]:
		k = "idle"
		current_animation = "idle"
	var p: Array = POSE[k]
	var e := minf(1.0, delta * 10.0)
	var dead := k == "Death_A"
	gait = lerpf(gait, 0.0 if fly > 0.0 else p[0], e)
	var sp: float = p[1]
	if fly > 0.0 and not dead:
		sp = {"idle": 6.5, "walk": 8.0, "run": 10.5}.get(k, 9.0)
	elif wings and k == "idle":
		sp = 1.6
	phase = fposmod(phase + delta * sp * tempo * (clampf(speed, 0.7, 1.4) if k in ["walk", "run"] else 1.0), TAU)
	var want := 0.0
	if dead:
		want = 0.0
	elif fly > 0.0:
		want = 0.55
	elif wings:
		want = {"idle": 0.07, "walk": 0.14, "run": 0.24, "cast": 0.5, "dance": 0.6, "attack": 0.35, "breath": 0.12, "summon": 0.6}.get(k, 0.2)
	flap = lerpf(flap, want, e)
	fold = lerpf(fold, -0.7 if dead else 0.0, e * 0.6)
	var u := clampf(t / ONCE[k], 0.0, 1.0) if ONCE.has(k) else 0.0
	var pitch := 0.0
	var roll := 0.0
	var hop := 0.0
	var l := 0.0
	match k:
		"bite":
			l = sin(u * PI)
		"cast":
			pitch = -sin(u * PI) * 0.28      # se alza y suelta el golpe
			l = sin(u * PI) * 0.6
		"dance":
			pitch = -sin(u * PI) * 0.4
			hop = sin(u * PI) * 0.18
			l = sin(u * PI) * 0.5
		"attack":
			# se levanta despacio, aguanta arriba y cae con todo el peso
			if u < 0.68:
				pitch = -0.42 * smoothstep(0.0, 0.5, u)
				hop = 0.12 * smoothstep(0.0, 0.5, u)
			else:
				var v := clampf((u - 0.68) / 0.1, 0.0, 1.0)
				pitch = lerpf(-0.42, 0.14 * (1.0 - smoothstep(0.8, 1.0, u)), v)
				hop = 0.12 * (1.0 - v)
				l = 1.0 - smoothstep(0.85, 1.0, u)
		"breath":
			pitch = -0.2 * smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.22, 0.3, u))
			l = smoothstep(0.24, 0.32, u) * (1.0 - smoothstep(0.9, 1.0, u))
		"summon":
			pitch = -sin(u * PI) * 0.34 + sin(u * 40.0) * 0.02
			l = -0.5 * sin(u * PI)
		"run":
			pitch = sin(phase * 2.0) * (0.0 if fly > 0.0 else 0.05) + (0.16 if fly > 0.0 else 0.0)
		"Death_A":
			# se alza una ultima vez, cae de lado y se queda quieta
			roll = 1.35 * smoothstep(0.22, 0.6, t)
			pitch = -0.25 * sin(clampf(t / 0.5, 0.0, 1.0) * PI)
			l = -0.4
	lunge = l if ONCE.has(k) else lerpf(lunge, 0.0, e)
	air = move_toward(air, 0.0 if dead else 1.0, delta * 2.2)
	if ap != null:
		_bones(k, u, delta)
		if k != "Death_A":
			pitch *= 0.4
	var q := minf(1.0, delta * 16.0)
	model.rotation.x = lerpf(model.rotation.x, pitch, q)
	model.rotation.z = lerpf(model.rotation.z, roll, q)
	model.position.y = hop
	for m in mats:
		m.set_shader_parameter("phase", phase)
		m.set_shader_parameter("gait", gait)
		m.set_shader_parameter("flap", flap)
		m.set_shader_parameter("fold", fold)
		m.set_shader_parameter("lunge", lunge)
		m.set_shader_parameter("lift", (fly + sin(phase) * -0.06) * air if fly > 0.0 else 0.0)
