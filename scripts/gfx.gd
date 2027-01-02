extends RefCounted
## Calidad de los graficos. 1 bajo, 2 medio, 3 alto. En automatico empieza alto y baja solo si el juego va lento.

const SLOW := 38.0            # por debajo de estos cuadros por segundo se considera lento

var t := 0.0
var frames := 0
var wait := 6.0


static func level() -> int:
	return Save.gfx if Save.gfx > 0 else Save.gfx_auto


## Parte de las particulas que se dibujan.
static func k() -> float:
	return [0.4, 0.4, 0.7, 1.0][level()]


static func max_alive() -> int:
	return [36, 36, 46, 52][level()]


static func apply(vp: Viewport) -> void:
	var l := level()
	vp.scaling_3d_scale = [0.7, 0.7, 0.88, 1.0][l]
	vp.msaa_3d = Viewport.MSAA_2X if l >= 3 else Viewport.MSAA_DISABLED


func watch(g, delta: float) -> void:
	if Save.gfx != 0 or g.sim_mode or g.warm or g.state != "play" or Engine.time_scale < 1.0 or DisplayServer.get_name() == "headless":
		return
	if wait > 0.0:
		wait -= delta
		return
	t += delta
	frames += 1
	if t < 5.0:
		return
	var fps := Engine.get_frames_per_second()
	t = 0.0
	if fps < SLOW and Save.gfx_auto > 1 and OS.has_feature("mobile"):
		Save.gfx_auto -= 1
		Save.save_game()
		apply(g.get_viewport())
		g.world.sun.shadow_enabled = Save.gfx_auto >= 2
		g.world.env.glow_enabled = Save.gfx_auto >= 2
		wait = 6.0
