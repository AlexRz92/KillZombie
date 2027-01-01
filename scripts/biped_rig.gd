extends Node
## Anima al hombre lobo: animaciones de captura (Quaternius, CC0) fundidas entre si, con inercia del cuerpo encima.
## Misma interfaz que beast_rig.gd.

# nombre del juego -> [[clip, desde, hasta, velocidad], ...] encadenados sin corte
const ACTS := {
	"bite": [["claw_a", 0.0, 0.43, 1.5], ["claw_a_rec", 0.0, 0.5, 1.6]],
	"bite2": [["claw_b", 0.0, 0.53, 1.6], ["claw_b_rec", 0.0, 0.5, 1.6]],
	"cast": [["hook", 0.0, 0.47, 1.2], ["hook_rec", 0.0, 0.5, 1.4]],
	"swipe": [["claw_b", 0.0, 0.53, 0.7], ["claw_b_rec", 0.0, 0.7, 1.3]],
	"attack": [["smash", 0.0, 1.2, 1.0]],
	"summon": [["combo", 0.0, 1.5, 1.2]],
	"dance": [["combo", 0.0, 1.9, 1.1]],
	"Death_A": [["death", 0.0, 2.35, 1.2]],
}
## Los jefes tienen su propio repertorio.
const ACTS_BOSS := {
	"cast": [["spell_in", 0.0, 0.5, 1.3], ["spell", 0.0, 0.5, 1.0], ["spell_out", 0.0, 0.4, 1.0]],
	"channel": [["spell_in", 0.0, 0.5, 1.2], ["spell", 0.0, 2.0, 1.0], ["spell_out", 0.0, 0.4, 1.0]],
	"summon": [["spell_in", 0.0, 0.5, 1.2], ["spell", 0.0, 0.5, 1.0], ["spell_out", 0.0, 0.4, 1.0]],
	"spit": [["crouch", 0.0, 0.5, 1.0]],
	"scream": [["crouch", 0.0, 0.95, 1.0]],
	"breath": [["crouch", 0.0, 2.4, 1.0]],
	"windup": [["crouch", 0.0, 0.8, 1.0]],
	"takeoff": [["leap", 0.0, 0.85, 1.0]],
	"land": [["land", 0.0, 0.9, 1.1]],
	"dance": [["combo", 0.0, 1.9, 1.0]],
}
## golpes: [clip, instante en que pega, final]. Se estiran para pegar justo cuando el juego lo pide.
const HITS := {"attack": ["smash", 0.29, 1.15], "swipe": ["scratch", 0.55, 1.5], "claw_a": ["claw_a", 0.19, 0.43], "claw_b": ["claw_b", 0.2, 0.53], "hook": ["hook", 0.2, 0.47]}
## empuje del tronco encima de la animacion: [tiempo, inclinacion...]. + = hacia adelante
const BODY := {"scream": [0, 0, 0.5, -0.38, 0.62, 0.42, 0.85, 0.34, 1.1, 0], "spit": [0, 0, 0.14, -0.28, 0.22, 0.36, 0.5, 0], "breath": [0, 0, 0.6, -0.34, 0.75, 0.3, 2.2, 0.26, 2.5, 0],
	"channel": [0, 0, 0.5, -0.16, 2.4, -0.16, 2.8, 0], "windup": [0, 0, 0.35, 0.34, 0.8, 0.38, 1.0, 0.1]}
const LOCO := ["idle", "walk", "run", ""]

var mats: Array = []
var model: Node3D
var fly := 0.0
var tempo := 1.0
var demo := 0.0
var current_animation := ""
var skel: Skeleton3D
var ap: AnimationPlayer
var act: Array = []
var step := 0
var left := 0.0
var flip := false
var dead := false
var boss := false
var body: Array = []
var body_t := 0.0
var _bent: Array = []
var shake := 0.0
var k_fast := false            # los zarpazos entran de golpe; lo demas, fundido
var vel := Vector3.ZERO
var last_p := Vector3.INF
var last_yaw := 0.0
var yaw_rate := 0.0
var lean := Vector2.ZERO
var lv := Vector2.ZERO


func setup(a: AnimationPlayer, s: Skeleton3D) -> void:
	ap = a
	skel = s
	for n in ["idle", "walk", "jog", "run"]:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.play("idle")


func mouth(_i := 0) -> Vector3:
	var b := skel.find_bone("headfront")
	return skel.global_transform * skel.get_bone_global_pose(b if b >= 0 else skel.find_bone("Head")).origin


func has_animation(k: String) -> bool:
	return k in LOCO or ACTS.has(k) or ACTS_BOSS.has(k) or HITS.has(k)


func play(k: String, _blend := 0.0, sp := 1.0) -> void:
	current_animation = k
	if k in LOCO:
		if k == "run" and not act.is_empty() and act[0][0] == "crouch":
			act = []                  # se acabo el aviso: sale corriendo
		return
	body = BODY.get(k, []) if boss else []
	body_t = 0.0
	if k == "bite":
		flip = not flip               # alterna zarpa derecha e izquierda
		if flip:
			k = "bite2"
	if boss and ACTS_BOSS.has(k):
		act = ACTS_BOSS[k]
	elif boss and HITS.has(k):
		return timed(k, HITS[k][1] / sp)
	else:
		act = ACTS.get(k, ACTS.summon)
	dead = k == "Death_A"
	k_fast = k.begins_with("bite")
	step = -1
	_next(sp)


## Golpe que llega a los `hit` segundos: la carga es lenta y el manotazo, a toda velocidad.
func timed(k: String, hit: float) -> void:
	var h: Array = HITS.get(k, HITS.attack)
	current_animation = k
	body = []
	dead = false
	k_fast = false
	var load: float = h[1] - 0.07
	act = [[h[0], 0.0, load, load / maxf(0.05, hit - 0.07)], [h[0], load, h[2], 1.0]]
	step = -1
	_next()


func _next(sp := 1.0) -> void:
	step += 1
	if step >= act.size():
		if dead:
			left = 1e9
			return
		act = []
		if not current_animation in LOCO:
			current_animation = "idle"
		return
	var q: Array = act[step]
	if step > 0 and act[step - 1][0] == q[0]:
		ap.play(q[0], 0.0, q[3] * sp)      # sigue el mismo movimiento, solo cambia el ritmo
	else:
		ap.play(q[0], (0.1 if k_fast else 0.18) if step == 0 else 0.12, q[3] * sp)
	ap.seek(q[1])
	left = (q[2] - q[1]) / (q[3] * sp)


func stop() -> void:
	current_animation = ""
	act = []
	dead = false
	model.transform = Transform3D()


func seek(s: float, _update := false) -> void:
	for i in range(int(s / 0.03)):
		_process(0.03)


func flinch() -> void:
	lv += Vector2(-2.2, randf_range(-1.5, 1.5))


func _process(delta: float) -> void:
	if ap == null or delta <= 0.0:
		return
	delta = minf(delta, 0.05)
	var gt := model.get_parent_node_3d().global_transform if model.is_inside_tree() else Transform3D()
	var p := gt.origin
	var yw := atan2(gt.basis.z.x, gt.basis.z.z)
	var v := Vector3(0, 0, demo)
	var yr := 0.0
	if last_p != Vector3.INF and demo <= 0.0:
		var d := p - last_p
		d.y = 0.0
		if d.length() < 30.0 * delta:
			v = gt.basis.inverse() * (d / delta)
		yr = clampf(wrapf(yw - last_yaw, -PI, PI) / delta, -8.0, 8.0)
	last_p = p
	last_yaw = yw
	var acc := (v.z - vel.z)
	vel = vel.lerp(v, 1.0 - exp(-12.0 * delta))
	yaw_rate = lerpf(yaw_rate, yr, 1.0 - exp(-9.0 * delta))
	if act.is_empty():
		var s := vel.length()
		var n := "idle" if s < 0.25 else ("walk" if s < 1.1 else ("jog" if s < 2.6 else "run"))
		var sp: float = {"idle": 1.0, "walk": clampf(s / 0.7, 0.8, 1.9), "jog": clampf(s / 2.0, 0.8, 1.5), "run": clampf(s / 3.6, 0.85, 1.5)}[n]
		if ap.current_animation != n:
			ap.play(n, 0.16)
		ap.speed_scale = sp
	else:
		ap.speed_scale = 1.0
		left -= delta
		if left <= 0.0:
			_next()
	# se deshace lo que se doblo el cuadro anterior: la animacion no siempre reescribe huesos quietos
	for q in _bent:
		skel.set_bone_pose_rotation(q[0], q[1])
	_bent.clear()
	ap.advance(delta)
	# inclinacion con inercia: hacia adelante al correr y hacia dentro en las curvas
	body_t += delta
	shake = move_toward(shake, 0.0, delta)
	var goal := Vector2(clampf(vel.z * 0.045 + acc * 0.02, -0.15, 0.28), clampf(-yaw_rate * 0.05, -0.25, 0.25)) if not dead else Vector2.ZERO
	lv += ((goal - lean) * 160.0 - lv * 17.0) * delta
	lean += lv * delta
	if not body.is_empty():
		_torso(_track(body, body_t))
	if boss and not dead:
		_look()
	model.rotation = Vector3(lean.x, 0, lean.y)


func _track(tr: Array, at: float) -> float:
	for i in range(2, tr.size(), 2):
		if at < tr[i]:
			var u: float = (at - tr[i - 2]) / (tr[i] - tr[i - 2])
			return lerpf(tr[i - 1], tr[i + 1], u * u * (3.0 - 2.0 * u))
	return tr[-1]


## Dobla la espalda y el cuello vertebra a vertebra; al gritar, tiembla.
func _torso(a: float) -> void:
	var tr := sin(body_t * 55.0) * 0.025 if a > 0.2 else 0.0
	for q in [["Spine02", 0.35], ["Spine01", 0.35], ["Spine", 0.3], ["neck", 0.25], ["Head", -0.55 if a < 0.0 else -0.2]]:
		var i := skel.find_bone(q[0])
		var g := skel.get_bone_global_pose(skel.get_bone_parent(i)).basis.orthonormalized()
		var r := Quaternion(g.inverse() * Basis(Vector3.RIGHT, a * (q[1] if a > 0.0 or q[0] != "Head" else 0.5) + tr) * g)
		_bend(i, r)


func _bend(i: int, r: Quaternion) -> void:
	var was := skel.get_bone_pose_rotation(i)
	_bent.append([i, was])
	skel.set_bone_pose_rotation(i, (r * was).normalized())


## Por muy encorvado que vaya, la cara siempre mira al frente.
func _look() -> void:
	for k in range(2):
		var i := skel.find_bone(["neck", "Head"][k])
		var h := skel.find_bone("Head")
		var f := skel.get_bone_global_pose(skel.find_bone("headfront")).origin - skel.get_bone_global_pose(h).origin
		var now := atan2(-f.y, Vector2(f.x, f.z).length())      # + = mira al suelo
		var fix := clampf(now - 0.42, -0.2, 1.5) * ([0.5, 0.9][k] as float)
		var side: Vector3 = (Vector3(f.z, 0, -f.x)).normalized() if Vector2(f.x, f.z).length() > 0.02 else Vector3.RIGHT
		var g := skel.get_bone_global_pose(skel.get_bone_parent(i)).basis.orthonormalized()
		_bend(i, Quaternion(g.inverse() * Basis(side, -fix) * g))
