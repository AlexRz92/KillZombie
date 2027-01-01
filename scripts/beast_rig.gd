extends Node
## Anima a una bestia con esqueleto, hueso por hueso y en vivo: los pasos salen de la velocidad real (las patas
## pisan y no patinan), el cuerpo tiene inercia, la cola y el cuello llegan tarde, y los ataques de
## beast_moves.gd se suman encima sin cortar el paso. Se usa como un AnimationPlayer.

const Moves = preload("res://scripts/beast_moves.gd")
const LOCO := ["idle", "walk", "run", ""]
const CH := ["y", "z", "pitch", "yaw", "roll", "neck", "nyaw", "head", "hroll", "tail", "taily", "wing", "rear", "pw", "px", "py", "pz", "trem", "limp", "down"]

var mats: Array = []
var model: Node3D             # cuerpo: aqui va el vuelo y el salto
var fly := 0.0
var tempo := 1.0              # las grandes se mueven mas pesado
var alias := {}               # movimientos propios de cada bestia: {"cast": ["howl", 1.0]}
var neck_k := 1.0             # cuanto baja el cuello al atacar (las de cuello erguido, poco)
var rear_k := 1.0             # cuanto se empina
var hoof := false             # con pezuñas no da zarpazos
var droop := 0.0              # curva de la cola en reposo
var demo := 0.0               # velocidad fingida para fotos y pruebas
var current_animation := ""
var skel: Skeleton3D

var rp: Array = []            # posicion de descanso de cada hueso
var par: PackedInt32Array = []
var rot: Array = []           # giro global de cada hueso este cuadro
var pos: Array = []
var legs: Array = []
var necks: Array = []         # cadenas de cuello: {b: [..], fix, delay}
var tails: Array = []         # cola y trompa: {b, y, p, vy, vp, soft}
var wing: Array = []          # {b, arc, side}
var iroot := 0
var ispine := 0
var ichest := 0
var ll := 0.5                 # largo de pata

var act := ""
var act_t := 0.0
var act_sp := 1.0
var ch := {}                  # valor suavizado de cada canal
var cv := {}
var t := randf() * 10.0
var phase := randf()
var vel := Vector3.ZERO
var yaw_rate := 0.0
var last_p := Vector3.INF
var last_yaw := 0.0
var acc := 0.0
var air := 1.0
var fa := 0.0                 # cuanto vuela ahora, 0..1
var flap := 0.0
var flinch_t := 0.0
var ny := 0.0                 # cuello: inercia
var np := 0.0
var nyv := 0.0
var npv := 0.0


func setup(s: Skeleton3D) -> void:
	skel = s
	for c in CH:
		ch[c] = 0.0
		cv[c] = 0.0
	for i in range(s.get_bone_count()):
		rp.append(s.get_bone_global_rest(i).origin)
		par.append(s.get_bone_parent(i))
		rot.append(Quaternion.IDENTITY)
		pos.append(rp[i])
	iroot = s.find_bone("root")
	ispine = s.find_bone("spine")
	ichest = s.find_bone("chest")
	for n in ["bl", "br", "fl", "fr"]:
		var a := s.find_bone(n + "1")
		if a < 0:
			continue
		var b := s.find_bone(n + "2")
		var c := s.find_bone(n + "3")
		var d := s.find_bone(n + "4")
		var hip: Vector3 = rp[a]
		var line: Vector3 = (rp[c] - hip).normalized()
		var dev: Vector3 = (rp[b] - hip) - line * (rp[b] - hip).dot(line)
		if dev.length() < 0.03:
			dev = Vector3(0, 0, 1.0 if n[0] == "b" or hoof else -1.0) * 0.03
		legs.append({"a": a, "b": b, "c": c, "d": d, "front": n[0] == "f", "left": n[1] == "l", "pole": dev.normalized(),
			"u": hip.distance_to(rp[b]), "l": rp[b].distance_to(rp[c])})
	ll = 0.0
	var k := 0
	for l in legs:
		if not l.front:
			ll += rp[l.a].y - rp[l.d].y
			k += 1
	ll /= maxf(1.0, k)
	var heads := [["neck", "head", 0.0, 0.0], ["necka", "heada", -0.38, 0.1], ["neckb", "headb", 0.38, 0.2]]
	for h in heads:
		var hb := s.find_bone(h[1])
		if hb < 0:
			continue
		var bs: Array = []
		for i in range(1, 5):
			var b := s.find_bone(h[0] + str(i))
			if b >= 0:
				bs.append(b)
		bs.append(hb)
		# el modelo puede venir mirando de lado: se corrige para que mire al frente
		var d: Vector3 = rp[s.find_bone(h[1] + "_end")] - rp[hb]
		necks.append({"end": s.find_bone(h[1] + "_end"), "b": bs, "fix": wrapf(h[2] - atan2(d.x, d.z), -PI, PI), "delay": h[3]})
	for n in ["tail", "trunk"]:
		var bs: Array = []
		for i in range(1, 9):
			var b := s.find_bone(n + str(i))
			if b >= 0 and s.find_bone(n + str(i + 1)) >= 0:
				bs.append(b)
		if not bs.is_empty():
			var z: Array = []
			z.resize(bs.size())
			z.fill(0.0)
			tails.append({"b": bs, "y": z.duplicate(), "p": z.duplicate(), "vy": z.duplicate(), "vp": z.duplicate(), "trunk": n == "trunk"})
	for side in [["wl", 1.0], ["wr", -1.0]]:
		if s.find_bone(side[0] + "1") < 0:
			continue
		var bs: Array = []
		var arcs: Array = []
		var aim := [Vector3(1, 0.3, 0.05), Vector3(1, 0.3, 0.1), Vector3(1, -0.05, -0.3), Vector3(1, -0.15, -0.55)]
		for i in range(4):
			var b := s.find_bone(side[0] + str(i + 1))
			var e := s.find_bone(side[0] + str(i + 2))
			bs.append(b)
			arcs.append(Quaternion((rp[e] - rp[b]).normalized(), (aim[i] * Vector3(side[1], 1, 1)).normalized()))
		wing.append({"b": bs, "arc": arcs, "side": side[1]})


## Boca de la cabeza i, en el mundo y en este instante.
func mouth(i := 0) -> Vector3:
	var c: Dictionary = necks[mini(i, necks.size() - 1)]
	var h: int = c.b[-1]
	return skel.global_transform * ((pos[c.end] as Vector3) + (pos[c.end] - pos[h]).normalized() * 0.06)


## Hasta donde llega la boca por delante del cuerpo (en el mundo) cuando estira el cuello para escupir.
func reach() -> float:
	return (absf(rp[necks[0].end].z) + 0.2 * ll) * skel.global_transform.basis.get_scale().x


## Punta del ala (1 = izquierda, -1 = derecha).
func wing_tip(side: float) -> Vector3:
	for c in wing:
		if c.side == side:
			return skel.global_transform * (pos[c.b[3]] as Vector3)
	return mouth()


func has_animation(k: String) -> bool:
	return k in LOCO or Moves.LIB.has(k) or alias.has(k) or k == "dance"


func play(k: String, _blend := 0.0, sp := 1.0) -> void:
	current_animation = k
	if k in LOCO:
		if k == "run" and act == "windup":
			act = ""
		return
	var a: Array = alias.get(k, [k, 1.0])
	if not Moves.LIB.has(a[0]):
		a = ["summon", 1.0]
	act = a[0]
	act_sp = sp * a[1]
	act_t = 0.0


func stop() -> void:
	current_animation = ""
	act = ""
	model.position = Vector3.ZERO
	air = 1.0
	for c in CH:
		ch[c] = 0.0
		cv[c] = 0.0


func seek(s: float, _update := false) -> void:
	for i in range(int(s / 0.03)):
		_process(0.03)


## Respingo al recibir un golpe: un empujon a los resortes, no una animacion aparte.
func flinch() -> void:
	if flinch_t > 0.0 or act == "Death_A":
		return
	flinch_t = 0.9
	var k := 0.35 if act != "" else 1.0
	cv["pitch"] -= 1.3 * k
	cv["yaw"] += randf_range(-1.6, 1.6) * k
	cv["z"] -= 1.6 * k
	npv -= 3.0
	nyv += randf_range(-3.0, 3.0)


func _track(tr: Array, at: float) -> float:
	var n := tr.size()
	if at <= tr[0]:
		return tr[1]
	for i in range(2, n, 2):
		if at < tr[i]:
			var u: float = (at - tr[i - 2]) / (tr[i] - tr[i - 2])
			return lerpf(tr[i - 1], tr[i + 1], u * u * (3.0 - 2.0 * u))
	return tr[n - 1]


func _measure(delta: float) -> void:
	var gt := model.global_transform if model.is_inside_tree() else Transform3D()
	var p := gt.origin
	var yw := atan2(gt.basis.z.x, gt.basis.z.z)
	var v := Vector3.ZERO
	var yr := 0.0
	if last_p != Vector3.INF and delta > 0.0:
		var d := p - last_p
		d.y = 0.0
		if d.length() < 30.0 * delta + 0.02:
			v = gt.basis.inverse() * (d / delta)
			v.y = 0.0
		yr = clampf(wrapf(yw - last_yaw, -PI, PI) / delta, -8.0, 8.0)
	last_p = p
	last_yaw = yw
	if demo > 0.0:
		v = Vector3(0, 0, demo)
	elif act == "Death_A":
		v = Vector3.ZERO
	var e := 1.0 - exp(-12.0 * delta)
	acc = lerpf(acc, clampf((v.z - vel.z) / maxf(delta, 0.005), -30.0, 30.0) * 0.1, e)
	vel = vel.lerp(v, e)
	yaw_rate = lerpf(yaw_rate, yr, 1.0 - exp(-9.0 * delta))


func _process(delta: float) -> void:
	if skel == null or delta <= 0.0:
		return
	delta = minf(delta, 0.05)
	t += delta
	flinch_t -= delta
	_measure(delta)
	# --- movimiento en curso
	var mv: Dictionary = {}
	if act != "":
		act_t += delta * act_sp
		if act_t > Moves.LIB[act].len:
			act = ""
			if not current_animation in LOCO:
				current_animation = "idle"
		else:
			mv = Moves.LIB[act]
	var om: float = mv.get("k", 11.0)
	for c in CH:
		var goal: float = _track(mv[c], act_t) if mv.has(c) else 0.0
		if c in ["pw", "px", "py", "pz", "rear", "limp"]:
			ch[c] = lerpf(ch[c], goal, 1.0 - exp(-om * 1.1 * delta))
			continue
		# resorte apenas por debajo del critico: se pasa un pelo y se asienta
		for s in range(2):
			cv[c] += (om * om * (goal - ch[c]) - 1.5 * om * cv[c]) * delta * 0.5
			ch[c] += cv[c] * delta * 0.5
	var dead := act == "Death_A"
	# --- paso
	var sp := vel.length()
	var rel := sp / ll
	var rr := clampf((rel - 2.0) / 3.0, 0.0, 1.0)      # 0 camina, 1 galopa
	air = move_toward(air, 0.0 if dead else 1.0, delta * 2.6)
	var flying := fly > 0.0 and air > 0.01
	fa = air if fly > 0.0 else 0.0
	var stride := clampf(ll * (0.95 + 0.4 * rel), 0.5 * ll, 2.7 * ll)
	var freq := sp / stride
	var turn := clampf((absf(yaw_rate) - 0.7) * 0.6, 0.0, 1.0) * (1.0 - clampf(rel * 2.0, 0.0, 1.0))
	freq = maxf(freq, turn * 1.5 * tempo)
	phase = fposmod(phase + freq * delta, 1.0)
	var duty := lerpf(0.64, 0.38, rr)
	var amp := stride * duty * 0.5 * clampf(rel * 5.0, 0.0, 1.0)
	var dir := vel / maxf(sp, 0.001)
	var go := clampf(rel * 3.0, 0.0, 1.0)
	var w := TAU * phase
	# --- cuerpo
	var y: float = ch.y * ll
	var pitch: float = ch.pitch * (rear_k if ch.pitch < 0.0 else 1.0)
	var roll: float = ch.roll
	var yaw: float = ch.yaw
	var flex := 0.0
	var fl := 0.0
	if flying:
		var beat := lerpf(7.5, 10.5, clampf(rel * 0.25, 0.0, 1.0)) * tempo
		flap = fposmod(flap + beat * delta, TAU)
		fl = flap + 0.45 * sin(flap)                   # baja rapido, sube despacio
		y += -sin(fl - 0.6) * 0.075
		pitch += clampf(vel.z * 0.07, -0.15, 0.42) + sin(fl) * 0.035
		roll += clampf(-yaw_rate * 0.14, -0.5, 0.5)
	else:
		flap = fposmod(flap + delta * 1.3, TAU)
		y += go * ll * (-0.03 - 0.06 * rr + (1.0 - rr) * 0.022 * -cos(2.0 * w) + rr * 0.10 * sin(w + 0.6))
		pitch += go * rr * 0.11 * sin(w - 0.9) + clampf(-acc * 0.03, -0.12, 0.12)
		flex = go * (rr * 0.24 * sin(w + 0.5) + (1.0 - rr) * 0.02 * sin(2.0 * w))
		roll += go * (1.0 - rr) * 0.045 * sin(w) + clampf(-yaw_rate * vel.z * 0.03, -0.25, 0.25)
		yaw += go * (1.0 - rr) * 0.05 * cos(w)
		y += sin(t * 1.7 * tempo) * 0.010 * (1.0 - go)
	if not legs.is_empty() and legs.size() == 2 and not flying:
		pitch *= 0.6
	if ch.trem > 0.02:
		pitch += sin(t * 47.0) * 0.014 * ch.trem
		roll += sin(t * 39.0) * 0.012 * ch.trem
	y -= (rp[iroot].y - 0.24) * ch.down * (1.0 if fly <= 0.0 else 1.0)
	var qb := Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch + flex * 0.5) * Quaternion(Vector3.BACK, roll)
	rot[iroot] = qb
	pos[iroot] = rp[iroot] + Vector3(0, y, ch.z * ll)
	_bone(ispine, qb * Quaternion(Vector3.RIGHT, -flex * 0.6) * Quaternion(Vector3.UP, -yaw * 0.15 + clampf(yaw_rate * 0.05, -0.2, 0.2)))
	_bone(ichest, rot[ispine] * Quaternion(Vector3.RIGHT, -flex * 0.5 - pitch * 0.08 + sin(t * 1.7 * tempo) * 0.012) * Quaternion(Vector3.UP, yaw * 0.25 + clampf(yaw_rate * 0.05, -0.2, 0.2)))
	_do_necks(delta, pitch, go, mv)
	_do_tails(delta, go, dead)
	_do_wings(fl)
	_do_legs(delta, duty, amp, dir, go, rr, turn)
	model.position.y = fly * air
	skel.set_bone_pose_position(iroot, pos[iroot])
	for i in range(rot.size()):
		var q: Quaternion = rot[i] if par[i] < 0 else (rot[par[i]] as Quaternion).inverse() * rot[i]
		skel.set_bone_pose_rotation(i, q.normalized())


func _bone(i: int, q: Quaternion) -> void:
	var p := par[i]
	rot[i] = q
	pos[i] = pos[p] + rot[p] * (rp[i] - rp[p])


## El cuello compensa el vaiven del cuerpo (la cabeza va estable) y llega un poco tarde a todo.
func _do_necks(delta: float, pitch: float, go: float, mv: Dictionary) -> void:
	var look := (sin(t * 0.43) + sin(t * 0.71 + 1.3)) * 0.13 * (1.0 - go) + clampf(yaw_rate * 0.12, -0.4, 0.4)
	nyv += (90.0 * (look - ny) - 13.0 * nyv) * delta
	ny += nyv * delta
	var hold: float = -pitch * 0.75 * (1.0 - ch.down)
	npv += (170.0 * (hold - np) - 20.0 * npv) * delta
	np += npv * delta
	for k in range(necks.size()):
		var c: Dictionary = necks[k]
		var n: int = c.b.size()
		var nk: float = ch.neck
		var hd: float = ch.head
		if k > 0 and mv.has("neck"):
			# varias cabezas: atacan una detras de otra
			nk = _track(mv.neck, act_t - c.delay * act_sp)
			hd = _track(mv.head, act_t - c.delay * act_sp) if mv.has("head") else 0.0
			c["s"] = lerpf(c.get("s", 0.0), nk, 1.0 - exp(-26.0 * delta))
			nk = c.s
		elif k > 0:
			c["s"] = lerpf(c.get("s", 0.0), 0.0, 1.0 - exp(-8.0 * delta))
			nk = c.s
		if nk > 0.0:
			nk *= neck_k
		var wob := sin(t * 1.3 * tempo + k * 2.1) * 0.05
		var prev: Quaternion = rot[ichest]
		for i in range(n):
			var last := i == n - 1
			var m := maxf(1.0, n - 1)
			var yv: float = (c.fix * 0.62 + ny * 0.6 + ch.nyaw * 0.6 + wob) / m if not last else c.fix * 0.38 + ny * 0.4 + ch.nyaw * 0.4
			var pv: float = (nk + np + wob * 0.6) / m if not last else hd - nk * 0.35 + sin(t * 1.3 * tempo + k * 2.1 - 0.8) * 0.03
			var q := Quaternion(Vector3.UP, yv)
			# con la correccion de mirada, "abajo" es el eje X ya girado
			q = Quaternion(Vector3.RIGHT, pv) * q if i == 0 or not last else q * Quaternion(Vector3.RIGHT.rotated(Vector3.UP, -c.fix), pv)
			if last:
				q = Quaternion(Vector3.BACK, ch.hroll + sin(t * 43.0) * 0.03 * ch.trem) * q
			prev = prev * q
			_bone(c.b[i], prev)
		if skel.get_bone_children(c.b[n - 1]).size() > 0:
			for e in skel.get_bone_children(c.b[n - 1]):
				_bone(e, prev)


## Cola y trompa: cada tramo persigue al anterior con un resorte mas flojo.
func _do_tails(delta: float, go: float, dead: bool) -> void:
	for c in tails:
		var n: int = c.b.size()
		for i in range(n):
			var f := float(i + 1) / n
			var wave := 0.0 if dead else sin(t * (1.5 + 2.2 * go) * tempo - i * 0.75) * (0.07 + 0.05 * go)
			var gy: float = wave - clampf(yaw_rate * 0.16, -0.45, 0.45) * f + ch.taily * 0.5 - ch.yaw * 0.35 * f
			var gp: float = sin(t * 1.1 * tempo - i * 0.6) * 0.035 - ch.tail * 0.4 + clampf(vel.y * 0.02 - acc * 0.03, -0.12, 0.12) + droop * (1.0 - 1.9 * f)
			if c.trunk:
				gy = wave * 0.9 + ch.nyaw * 0.3
				gp = sin(t * 1.2 * tempo - i * 0.7) * 0.07 - ch.neck * 0.45 + (-0.18 if ch.trem > 0.1 else 0.0)
			var k := lerpf(150.0, 60.0, f)
			var d := 2.0 * 0.5 * sqrt(k)
			c.vy[i] += (k * (gy - c.y[i]) - d * c.vy[i]) * delta
			c.y[i] += c.vy[i] * delta
			c.vp[i] += (k * (gp - c.p[i]) - d * c.vp[i]) * delta
			c.p[i] += c.vp[i] * delta
			var q: Quaternion = rot[par[c.b[i]]]
			_bone(c.b[i], q * Quaternion(Vector3.UP, c.y[i]) * Quaternion(Vector3.RIGHT, c.p[i]))
		for e in skel.get_bone_children(c.b[n - 1]):
			_bone(e, rot[c.b[n - 1]])


## Alas por tramos: el hombro manda y la punta llega tarde, como un latigo.
func _do_wings(fl: float) -> void:
	for c in wing:
		var s: float = c.side
		var spread := 0.9 * fa + clampf(ch.wing, 0.0, 1.0) * lerpf(0.55, 0.1, fa)
		var f := lerpf(0.05, 0.62, fa)
		var base: Quaternion = rot[ichest]
		for i in range(4):
			var lag := i * 0.62
			var a: float = f * sin(lerpf(flap, fl, fa) - lag) * [0.8, 0.95, 1.1, 1.25][i]
			a += ch.wing * [0.55, 0.6, 0.5, 0.4][i] + 0.1 * fa
			if ch.down > 0.01:
				a -= ch.down * 0.25
			var q: Quaternion = Quaternion.IDENTITY.slerp(c.arc[i], spread)
			_bone(c.b[i], base * Quaternion(Vector3.BACK, a * s) * Quaternion(Vector3.RIGHT, spread * 0.85 - a * 0.25) * q)
		for e in skel.get_bone_children(c.b[3]):
			_bone(e, rot[c.b[3]])


func _do_legs(delta: float, duty: float, amp: float, dir: Vector3, go: float, rr: float, turn: float) -> void:
	# desfase de cada pata: andando va de a una, galopando van casi en parejas
	var off := {"bl": 0.0, "fl": lerpf(0.25, 0.5, rr), "br": lerpf(0.5, 0.13, rr), "fr": lerpf(0.75, 0.63, rr)}
	if legs.size() == 2:
		off.br = 0.5
	for l in legs:
		var body: int = ichest if l.front else iroot
		var qb: Quaternion = rot[body]
		var hip: Vector3 = pos[body] + qb * (rp[l.a] - rp[body])
		var home: Vector3 = rp[l.d]
		var toe := home
		var tilt := 0.0
		var p := fposmod(phase + off[("f" if l.front else "b") + ("l" if l.left else "r")], 1.0)
		var step := maxf(go, turn)
		if p < duty:
			var k := p / duty
			toe += dir * amp * (1.0 - 2.0 * k)
			tilt = smoothstep(0.6, 1.0, k) * lerpf(0.35, 0.8, rr) * step
		else:
			var q := (p - duty) / (1.0 - duty)
			toe += dir * amp * -cos(PI * q)
			toe.y += sin(PI * pow(q, 0.8)) * ll * lerpf(0.16, 0.3, rr) * step
			tilt = lerpf(lerpf(0.35, 0.8, rr), -0.12, smoothstep(0.0, 0.9, q)) * step + sin(PI * q) * 0.5 * step
		if fa > 0.0 or ch.limp > 0.01:
			var h: float = maxf(fa, ch.limp)
			var hang: Vector3 = pos[body] + qb * (home - rp[body] + Vector3(0, 0.16, -0.22) * ll * lerpf(0.5, 1.0, fa))
			hang.z += sin(t * 2.3 + (1.0 if l.left else 0.0)) * 0.02
			toe = toe.lerp(hang, h)
			tilt = lerpf(tilt, lerpf(0.2, 0.7, fa), h)
		if l.front:
			if ch.rear > 0.01:
				var tuck: Vector3 = hip + qb * (Vector3(0, -0.62 + (0.08 if l.left else -0.06), 0.42 + (0.1 if l.left else -0.05)) * ll)
				toe = toe.lerp(tuck, ch.rear * rear_k)
				tilt = lerpf(tilt, 1.1, ch.rear * rear_k)
			if l.left and ch.pw > 0.01 and not (hoof and absf(ch.px) > 0.2):
				toe = toe.lerp(hip + Vector3(ch.px, ch.py, ch.pz) * ll, ch.pw)
				toe.y = maxf(toe.y, home.y)
				tilt = lerpf(tilt, 0.5, ch.pw)
		# la pata no se teletransporta: persigue su sitio
		if l.has("toe"):
			var e := 1.0 - exp(-lerpf(26.0, 48.0, rr) * delta)
			toe = (l.toe as Vector3).lerp(toe, e)
			tilt = lerpf(l.tilt, tilt, e)
		l["toe"] = toe
		l["tilt"] = tilt
		# --- pie, tobillo y rodilla
		var foot := Quaternion(Vector3.UP, ch.yaw * 0.4) * Quaternion(Vector3.RIGHT, tilt)
		if ch.limp > 0.01 or fa > 0.0:
			foot = foot.slerp(qb * Quaternion(Vector3.RIGHT, tilt), maxf(ch.limp, fa))
		var ank: Vector3 = toe - foot * (rp[l.d] - rp[l.c])
		var v := ank - hip
		var dd := clampf(v.length(), absf(l.u - l.l) + 0.01, (l.u + l.l) * 0.998)
		var n := v.normalized()
		var x: float = (dd * dd + l.u * l.u - l.l * l.l) / (2.0 * dd)
		var hh := sqrt(maxf(0.0, l.u * l.u - x * x))
		var pole: Vector3 = qb * l.pole
		pole = (pole - n * pole.dot(n)).normalized()
		var knee := hip + n * x + pole * hh
		ank = hip + n * dd
		var lim := 1150.0 * delta * (1.0 + rr)           # grados que puede girar una articulacion en este cuadro
		var v1: Vector3 = qb * (rp[l.b] - rp[l.a])
		var g1 := _limit(l, "q1", Quaternion(v1.normalized(), (knee - hip).normalized()) * qb, lim)
		rot[l.a] = g1
		pos[l.a] = hip
		knee = hip + g1 * (rp[l.b] - rp[l.a])
		var v2: Vector3 = g1 * (rp[l.c] - rp[l.b])
		var g2 := _limit(l, "q2", Quaternion(v2.normalized(), (ank - knee).normalized()) * g1, lim)
		rot[l.b] = g2
		pos[l.b] = knee
		foot = _limit(l, "q3", foot, lim)
		rot[l.c] = foot
		pos[l.c] = knee + g2 * (rp[l.c] - rp[l.b])
		rot[l.d] = foot
		pos[l.d] = pos[l.c] + foot * (rp[l.d] - rp[l.c])


func _limit(l: Dictionary, k: String, q: Quaternion, deg: float) -> Quaternion:
	if l.has(k):
		var a := rad_to_deg((l[k] as Quaternion).angle_to(q))
		if a > deg:
			q = (l[k] as Quaternion).slerp(q, deg / a)
	l[k] = q.normalized()
	return l[k]
