extends Node
## Animacion del heroe en la partida. Los golpes son combos: el tiempo de cada animacion lo lleva el juego, de modo
## que el brazo se carga ANTES del golpe, la hoja pasa justo cuando hace daño y el cuerpo remata y enlaza con el
## siguiente. De pie ataca con todo el cuerpo; corriendo, las piernas siguen y solo gira el torso.

const Twist = preload("res://scripts/torso_twist.gd")
const UPPER := ["spine", "chest", "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l", "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r", "head"]
const LOWER := ["hips", "upperleg.l", "lowerleg.l", "foot.l", "toes.l", "upperleg.r", "lowerleg.r", "foot.r", "toes.r"]
## animacion, donde empieza la carga, donde pega, donde termina el remate
const COMBO := {
	"rogue": [["Melee_1H_Attack_Slice_Diagonal", 0.22, 0.41, 0.74], ["Melee_Dualwield_Attack_Slice", 0.34, 0.56, 1.0], ["Melee_Dualwield_Attack_Stab", 0.16, 0.39, 0.78],
		["Melee_Dualwield_Attack_Chop", 0.2, 0.46, 1.02], ["Melee_1H_Attack_Slice_Horizontal", 0.05, 0.25, 0.7]],
	"knight": [["Melee_1H_Attack_Slice_Horizontal", 0.05, 0.25, 0.75], ["Melee_1H_Attack_Slice_Diagonal", 0.2, 0.41, 0.85], ["Melee_1H_Attack_Chop", 0.3, 0.56, 1.0]],
	"barbarian": [["Melee_2H_Attack_Spin", 0.42, 0.66, 1.62]],
	"necro": [["Ranged_Magic_Shoot", 0.0, 0.12, 0.8], ["Ranged_Magic_Raise", 0.12, 0.3, 0.85]],
	"mage": [["Ranged_Magic_Shoot", 0.0, 0.12, 0.8], ["Ranged_Magic_Raise", 0.12, 0.3, 0.85]],
}
## Pistolero, segun su arma: disparo, pose de las manos y huesos que la sostienen
const GUN_COMBO := [
	[["Ranged_1H_Shooting", 0.0, 0.05, 0.36]], [["Dual_Shoot", 0.0, 0.05, 0.36]],
	[["Ranged_2H_Shoot", 0.28, 0.31, 0.62]], [["Ranged_2H_Shooting", 0.0, 0.04, 0.3]],
	[["Ranged_2H_Shoot", 0.28, 0.31, 0.62]],
]
## armas que se mueven distinto a las de siempre de su clase
const WEAPON_COMBO := {
	"mandoble": [["Melee_2H_Attack_Slice", 0.1, 0.38, 0.95], ["Melee_2H_Attack_Chop", 0.45, 0.83, 1.4]],
	"guadana": [["Melee_2H_Attack_Slice", 0.1, 0.38, 0.95], ["Melee_2H_Attack_Chop", 0.45, 0.83, 1.4]],
	"katana": [["Melee_1H_Attack_Slice_Diagonal", 0.22, 0.41, 0.8], ["Melee_1H_Attack_Slice_Horizontal", 0.05, 0.25, 0.7], ["Melee_1H_Attack_Stab", 0.14, 0.38, 0.8]],
	"garras": [["Melee_Dualwield_Attack_Stab", 0.16, 0.39, 0.78], ["Melee_Unarmed_Attack_Punch_A", 0.2, 0.42, 0.8], ["Melee_Dualwield_Attack_Slice", 0.34, 0.56, 1.0]],
}
const GUN_HOLD := ["Gun_Hold", "Dual_Hold", "Gun_Hold2", "Gun_Hold2", "Gun_Hold2"]
const ARM_R := ["upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r"]
const ARM_L := ["upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l"]

var g                         # la partida (game.gd)
var hero: Dictionary
var tree: AnimationTree
var twist: SkeletonModifier3D
var combo: Array = []
var nodes := {}
var ranged := false
var gun := false
var grip := 0.0               # cuanto levanta el arma: del todo al disparar, a medias al descansar
var at := 0                   # golpe del combo
var slot := 0                 # 0 = A, 1 = B: se alternan para fundir un golpe con el siguiente
var clips := [{}, {}]         # {c, t, state, dur, from}
var mix := 0.0
var weight := 0.0
var legs := 0.0
var hip := 0.0                # hacia donde miran las piernas
var back := 1.0
var run := 0.0
var idle_t := 9.0
var lean := Vector2.ZERO
var lean_v := Vector2.ZERO
var push := 0.0
var push_v := 0.0
var last_v := Vector2.ZERO


func setup(game, h: Dictionary, id: String, style: Dictionary) -> void:
	g = game
	hero = h
	hip = g.facing
	ranged = style.type == "ranged"
	gun = id == "ranger"
	combo = COMBO.get(id, COMBO.knight) if not gun else GUN_COMBO[g.guns.kind]
	var w = Save.weapon_item()
	if w != null and WEAPON_COMBO.has(w.type):
		combo = WEAPON_COMBO[w.type]
	var ap: AnimationPlayer = h.anim
	tree = AnimationTree.new()
	h.model.add_child(tree)
	tree.anim_player = tree.get_path_to(ap)
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace1D.new()
	loco.add_blend_point(_clip("Idle_A" if not ranged else "Idle_B"), 0.0)
	loco.add_blend_point(_clip("Running_A"), 1.0)
	bt.add_node("loco", loco)
	bt.add_node("pace", AnimationNodeTimeScale.new())
	bt.connect_node("pace", 0, "loco")
	var last := "pace"
	if gun:
		# el arma va siempre por delante, tambien al correr
		bt.add_node("hold", _clip(GUN_HOLD[g.guns.kind]))
		bt.add_node("arm", _blend(ARM_R if g.guns.kind == 0 else ARM_R + ARM_L))
		bt.connect_node("arm", 0, last)
		bt.connect_node("arm", 1, "hold")
		last = "arm"
	# dos juegos iguales de golpes: uno mueve piernas y cadera, el otro de la cintura para arriba
	for part in [["leg", LOWER], ["top", UPPER]]:
		for k in ["A", "B"]:
			var n: String = part[0] + k
			nodes[n] = _clip(combo[0][0])
			bt.add_node(n, nodes[n])
			bt.add_node(n + "s", AnimationNodeTimeSeek.new())
			bt.connect_node(n + "s", 0, n)
		bt.add_node(part[0] + "mix", AnimationNodeBlend2.new())
		bt.connect_node(part[0] + "mix", 0, part[0] + "As")
		bt.connect_node(part[0] + "mix", 1, part[0] + "Bs")
		bt.add_node(part[0], _blend(part[1]))
		bt.connect_node(part[0], 0, last)
		bt.connect_node(part[0], 1, part[0] + "mix")
		last = part[0]
	var hshot := AnimationNodeOneShot.new()
	hshot.fadein_time = 0.06
	hshot.fadeout_time = 0.18
	bt.add_node("hit", _clip("Hit_A"))
	bt.add_node("hshot", hshot)
	bt.connect_node("hshot", 0, last)
	bt.connect_node("hshot", 1, "hit")
	bt.connect_node("output", 0, "hshot")
	tree.tree_root = bt
	tree.active = true
	var sk: Skeleton3D = h.root.find_child("Skeleton3D", true, false)
	twist = Twist.new()
	sk.add_child(twist)


func _clip(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a


func _blend(bones: Array) -> AnimationNodeBlend2:
	var b := AnimationNodeBlend2.new()
	b.filter_enabled = true
	for n in bones:
		b.set_filter_path(NodePath("Rig_Medium/Skeleton3D:" + n), true)
	return b


func hurt() -> void:
	tree.set("parameters/hshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	lean_v += Vector2(-3.0, randf_range(-2.0, 2.0))


func stop() -> void:
	tree.active = false
	twist.twist = 0.0
	twist.bend = 0.0
	twist.active = false
	hero.model.rotation = Vector3.ZERO
	hero.model.position = Vector3.ZERO
	set_process(false)


func _start() -> void:
	var c: Array = combo[at]
	at = (at + 1) % combo.size()
	slot = 1 - slot
	clips[slot] = {"c": c, "t": c[1], "hit": false, "k": 0.0}
	var k: String = ["A", "B"][slot]
	nodes["leg" + k].animation = c[0]
	nodes["top" + k].animation = c[0]


## Carga el siguiente golpe. left = segundos que faltan para que pegue.
func windup(left: float) -> void:
	var cur: Dictionary = clips[slot]
	if not cur.is_empty() and not cur.hit:
		return
	_start()
	clips[slot]["wind"] = maxf(0.04, left)


## El golpe sale ahora.
func strike(kind_push := 1.0) -> void:
	var cur: Dictionary = clips[slot]
	if cur.is_empty() or cur.hit:
		_start()
		cur = clips[slot]
	cur.hit = true
	cur.t = maxf(cur.t, cur.c[2] - 0.03)
	cur.k = 0.0
	idle_t = 0.0
	push_v += (5.2 if not ranged else -2.6) * kind_push


func tick(delta: float) -> void:
	# el golpe de armas avisa con su propio reloj: se empieza a cargar un instante antes
	var wait: float = g.timers.get("slash", 9.0)
	var lead := clampf(g._base_cd("slash", 1) * 0.36, 0.1, 0.24)
	if wait > 0.0 and wait < lead and idle_t < 1.2 and g.skills.has("slash") and g._nearest(g.pos, g.style.range + 1.6) != null:
		windup(wait)
	idle_t += delta
	var gap: float = maxf(0.18, g._cd(g._base_cd("slash", 1)) - lead)
	for i in range(2):
		var c: Dictionary = clips[i]
		if c.is_empty():
			continue
		if not c.hit:
			# la carga frena al llegar arriba, como un resorte que se aprieta
			c.k = minf(1.0, c.k + delta / c.wind)
			c.t = lerpf(c.c[1], c.c[2] - 0.03, 1.0 - pow(1.0 - c.k, 1.6))
		else:
			# la hoja pasa a toda velocidad y el remate se va frenando
			var dur := clampf(gap * 1.05, 0.2, c.c[3] - c.c[2] + 0.1)
			c.k = minf(1.0, c.k + delta / dur)
			c.t = lerpf(c.c[2] - 0.03, c.c[3], 1.0 - pow(1.0 - c.k, 1.9))
		var n: String = ["A", "B"][i]
		tree.set("parameters/leg%ss/seek_request" % n, c.t)
		tree.set("parameters/top%ss/seek_request" % n, c.t)
	mix = move_toward(mix, float(slot), delta / 0.085)
	tree.set("parameters/legmix/blend_amount", smoothstep(0.0, 1.0, mix))
	tree.set("parameters/topmix/blend_amount", smoothstep(0.0, 1.0, mix))
	var cur: Dictionary = clips[slot]
	var busy: bool = not cur.is_empty() and (not cur.hit or cur.k < 0.86)
	weight = lerpf(weight, 1.0 if busy else 0.0, 1.0 - exp(-(30.0 if busy else 8.5) * delta))
	# --- piernas y torso
	var v: Vector2 = g.joy_vec if g.moving else Vector2.ZERO
	run = lerpf(run, v.length(), 1.0 - exp(-11.0 * delta))
	legs = lerpf(legs, 1.0 - clampf(run * 2.2, 0.0, 1.0), 1.0 - exp(-14.0 * delta))
	tree.set("parameters/top/blend_amount", weight)
	tree.set("parameters/leg/blend_amount", weight * legs)
	tree.set("parameters/loco/blend_position", run)
	if gun:
		grip = lerpf(grip, 1.0 if idle_t < 1.1 or g.aim_lock > 0.0 else 0.55, 1.0 - exp(-9.0 * delta))
		tree.set("parameters/arm/blend_amount", grip)
	var want: float = g.facing
	var aiming: bool = g.aim_lock > 0.0 or busy
	if g.moving:
		want = atan2(v.x, v.y)
		if aiming and absf(wrapf(want - g.facing, -PI, PI)) > (1.9 if back > 0.0 else 1.5):
			want += PI              # huye de espaldas: corre hacia atras sin dejar de pegar
			back = -1.0
		else:
			back = 1.0
	elif aiming:
		back = 1.0
	hip = lerp_angle(hip, want, 1.0 - exp(-(15.0 if g.moving else 20.0) * delta))
	tree.set("parameters/pace/scale", back * lerpf(1.0, clampf(g.speed / 5.0, 0.85, 1.45), run))
	hero.root.rotation.y = hip
	var tw := clampf(wrapf(g.facing - hip, -PI, PI), -1.75, 1.75) if aiming else 0.0
	twist.twist = lerpf(twist.twist, tw, 1.0 - exp(-22.0 * delta))
	# --- peso del cuerpo: se echa adelante al arrancar, se ladea en las curvas y empuja con cada golpe
	var dv := (v - last_v) / maxf(delta, 0.004)
	last_v = v
	var f := Vector2(sin(hip), cos(hip))
	var goal := Vector2(v.dot(f) * 0.08, 0.0)
	lean_v += ((goal - lean) * 150.0 - lean_v * 15.0 + Vector2(dv.dot(f) * 0.25, -dv.dot(Vector2(f.y, -f.x)) * 0.35)) * delta
	lean += lean_v * delta
	lean = lean.clamp(Vector2(-0.3, -0.3), Vector2(0.35, 0.3))
	push_v += (-push * 210.0 - push_v * 19.0) * delta
	push += push_v * delta
	var aim := Vector2(sin(g.facing - hip), cos(g.facing - hip)) * clampf(push, -0.35, 0.45)
	hero.model.position = Vector3(aim.x, hero.model.position.y, aim.y)
	hero.model.rotation = Vector3(lean.x, 0, lean.y)
	twist.bend = clampf(push * 0.45, -0.15, 0.2)
