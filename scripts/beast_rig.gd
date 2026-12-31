extends Node
## Mueve a una bestia sin esqueleto: camina, galopa, aletea y muerde cambiando los valores de su shader.
## Se usa como un AnimationPlayer: play("run"), current_animation, seek().

const ONCE := {"bite": 0.35, "cast": 0.5, "dance": 0.9}
# paso, velocidad del paso, aleteo, velocidad de alas
const POSE := {"idle": [0.0, 1.0], "walk": [0.55, 8.5], "run": [1.0, 13.0], "bite": [0.0, 6.0], "cast": [0.0, 6.0], "dance": [0.0, 7.0]}

var mats: Array = []          # materiales del modelo
var model: Node3D
var fly := 0.0                # altura de vuelo; 0 = camina
var wings := false
var current_animation := ""
var t := 0.0
var phase := 0.0
var gait := 0.0
var flap := 0.0
var fold := 0.0
var lunge := 0.0


func play(k: String, _blend := 0.0) -> void:
	current_animation = k
	t = 0.0


func seek(s: float, _update := false) -> void:
	for i in range(int(s / 0.03) + 1):
		_process(0.03)


func _process(delta: float) -> void:
	t += delta
	var k := current_animation if POSE.has(current_animation) else "idle"
	if ONCE.has(k) and t > ONCE[k]:
		k = "idle"
		current_animation = "idle"
	var p: Array = POSE[k]
	var e := minf(1.0, delta * 10.0)
	gait = lerpf(gait, 0.0 if fly > 0.0 else p[0], e)
	var sp: float = p[1]
	if fly > 0.0:
		sp = {"idle": 6.5, "walk": 8.0, "run": 10.5}.get(k, 9.0)
	elif wings and k == "idle":
		sp = 1.6
	phase = fposmod(phase + delta * sp, TAU)
	var want := 0.0
	if fly > 0.0:
		want = 0.55
	elif wings:
		want = {"idle": 0.07, "walk": 0.14, "run": 0.24, "cast": 0.5, "dance": 0.6}.get(k, 0.2)
	flap = lerpf(flap, want, e)
	var u := clampf(t / ONCE[k], 0.0, 1.0) if ONCE.has(k) else 0.0
	lunge = sin(u * PI) * (1.0 if k == "bite" else 0.6) if ONCE.has(k) else lerpf(lunge, 0.0, e)
	var pitch := 0.0
	var hop := 0.0
	if k == "cast":
		pitch = -sin(u * PI) * 0.28      # se alza y suelta el golpe
	elif k == "dance":
		pitch = -sin(u * PI) * 0.4
		hop = sin(u * PI) * 0.18
	elif k == "run":
		pitch = sin(phase * 2.0) * (0.0 if fly > 0.0 else 0.05) + (0.16 if fly > 0.0 else 0.0)
	model.rotation.x = lerpf(model.rotation.x, pitch, minf(1.0, delta * 16.0))
	model.position.y = hop
	for m in mats:
		m.set_shader_parameter("phase", phase)
		m.set_shader_parameter("gait", gait)
		m.set_shader_parameter("flap", flap)
		m.set_shader_parameter("lunge", lunge)
		m.set_shader_parameter("lift", fly + sin(phase) * -0.06 if fly > 0.0 else 0.0)
