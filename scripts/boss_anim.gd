extends AnimationPlayer
## Reproductor de los jefes con esqueleto de persona. El golpe de la animacion cae justo cuando el juego hace daño:
## el arma sube rapido, se queda un instante arriba cargando, baja de golpe y el cuerpo remata despacio.

## animacion -> [segundo en que el arma esta arriba, segundo en que pega]
const HITS := {
	"Melee_1H_Slash": [0.38, 0.55], "Melee_1H_Stab": [0.5, 0.7], "Melee_2H_Attack": [0.26, 0.47], "Melee_2H_Slam": [0.66, 0.93],
	"Melee_Block_Attack": [0.26, 0.43], "Melee_Dualwield_Slash": [0.42, 0.48], "Melee_Dualwield_SlashCombo": [0.36, 0.55],
	"Melee_Unarmed_Punch": [0.36, 0.5], "Melee_Unarmed_Kick": [0.34, 0.6], "Melee_Unarmed_Smash": [0.62, 0.92],
	"Melee_1H_Attack_Chop": [0.38, 0.6], "Melee_1H_Attack_Slice_Diagonal": [0.2, 0.42], "Melee_1H_Attack_Slice_Horizontal": [0.08, 0.25],
	"Melee_1H_Attack_Stab": [0.16, 0.38], "Melee_1H_Attack_Jump_Chop": [0.55, 0.73], "Melee_2H_Attack_Chop": [0.5, 0.83],
	"Ranged_Magic_Shoot": [0.02, 0.12], "Ranged_Magic_Raise": [0.12, 0.32], "Ranged_Magic_Summon": [2.2, 2.92],
	"Ranged_Magic_Spellcasting_Long": [1.1, 1.45],
}
const HOLD := 0.7          # parte de la carga en que el arma ya esta arriba

var act := {}


func timed(clip: String, hit: float) -> void:
	if not has_animation(clip):
		return
	var h: Array = HITS.get(clip, [0.2, 0.45])
	# los conjuros largos no se ven enteros: se entra poco antes del gesto
	var from := maxf(0.0, float(h[0]) - 0.45)
	act = {"clip": clip, "t": 0.0, "hit": maxf(0.08, hit), "from": from, "up": h[0], "at": h[1]}
	play(clip, 0.13)
	seek(from, true)


func _process(delta: float) -> void:
	if act.is_empty():
		return
	if current_animation != act.clip:
		act = {}
		speed_scale = 1.0
		return
	act.t += delta
	var k: float = act.t / act.hit
	if k < 1.0:
		var goal: float
		if k < HOLD:
			goal = lerpf(act.from, act.up, 1.0 - pow(1.0 - k / HOLD, 2.2))
		else:
			goal = lerpf(act.up, act.at, pow((k - HOLD) / (1.0 - HOLD), 1.7))
		speed_scale = maxf(0.0, (goal - current_animation_position) / maxf(delta, 0.001))
	else:
		var after: float = act.t - act.hit
		if current_animation_position < act.at - 0.02:
			seek(act.at, true)
		# se clava un momento en el impacto y luego recupera
		speed_scale = 0.25 if after < 0.07 else 1.15
