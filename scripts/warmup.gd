extends Node
## Ensayo escondido detras de la pantalla de carga. El celular prepara cada efecto la primera vez que lo
## dibuja y eso se siente como un tiron; aqui se dibuja todo una vez antes de jugar: golpes, poderes,
## enemigos, jefes, botin y las ventanas con sus letras. No toca la partida guardada.

const Data = preload("res://scripts/data.gd")
const Minis = preload("res://scripts/minis.gd")

## Materiales usados. Si se soltaran, el motor borraria sus programas y habria que prepararlos de nuevo.
static var keep: Array = []
static var done := false

var progress := 0.0
var g
var _seen := {}
var _fresh: Array = []
var _lights: Array = []
var _dark := false             # apaga las luces de los efectos: cada uno se dibuja con luz cerca y sin ella


func run() -> void:
	if done:
		return
	done = true
	var vp := get_viewport()
	vp.gui_disable_input = true
	Sfx.muted = true
	get_tree().node_added.connect(_on_node)
	g = load("res://scenes/game.tscn").instantiate()
	g.warm = true
	add_child(g)
	g.set_process_input(false)
	g.set_process_unhandled_input(false)
	g.max_hp = 1e9
	g.hp = 1e9
	g.speed = 0.0
	g.wave = 1
	g.break_t = 1e9
	await _wait(3)
	# enemigos y jefes, unos pocos por cuadro
	var kinds: Array = Data.ENEMIES.keys()
	for i in range(kinds.size()):
		var z: Dictionary = g._spawn(kinds[i], g.pos + Vector2.RIGHT.rotated(TAU * i / kinds.size()) * (3.0 + (i % 3) * 1.6))
		_tough(z)
		if i % 4 == 3:
			await _wait(1)
			progress = 0.25 * i / kinds.size()
	for i in range(Data.BOSSES.size()):
		var c: Dictionary = g._new_enemy_model(Data.BOSSES[i].model)
		c.root.position = Vector3(g.pos.x - 6.0 + i % 5 * 3.0, 0, g.pos.y - 8.0 - 3.0 * (i / 5))
		await _wait(1)
	progress = 0.35
	# la bestia que se lleva puesta
	if Data.PETS.has(Save.pet):
		var c: Dictionary = Minis.build(Save.pet, 1.0, Data.pet_form(Save.pets[Save.pet].lvl if Save.pets.has(Save.pet) else 1))
		c.root.position = Vector3(g.pos.x + 2.5, 0, g.pos.y)
		g.add_child(c.root)
		keep.append(c.meshes[0].material_override)
	# una luz fija: todo se prepara tambien en su version "iluminado por un poder"
	var li := OmniLight3D.new()
	li.light_energy = 0.4
	li.omni_range = 30.0
	li.position = Vector3(g.pos.x, 4.0, g.pos.y)
	g.add_child(li)
	Models.set_overlay(g.hero.meshes, Models.hurt_mat)
	await _wait(2)
	li.visible = false
	Models.set_overlay(g.hero.meshes, null)
	# todos los poderes a la vez: normales a oscuras, normales y evolucionados
	for pass_i in range(3):
		var lv: int = [Data.MAX_SKILL, Data.MAX_SKILL, Data.EVOLVED][pass_i]
		_dark = pass_i == 0
		g.skills = {}
		for id in Data.SKILLS:
			if Data.SKILLS[id].type == "weapon":
				g.skills[id] = lv
				g.timers[id] = 0.0
		for r in g.powers.cds.keys():
			g.powers.cds[r] = 0.0
		g.ability.cd_left = 0.0
		if lv == Data.MAX_SKILL:
			g.ability.use()
		for z in g.enemies:
			g._hit(z, 1.0, Vector2.ZERO)
		var from: float = progress
		var until := Time.get_ticks_msec() + 1300
		while Time.get_ticks_msec() < until or g.frames_run < 12:
			await _wait(1)
			progress = move_toward(progress, from + 0.14, 0.01)
		progress = from + 0.14
		g.frames_run = 0
	g.skills = {"slash": 1}
	# efectos sueltos: subir de nivel, muerte, explosiones, avisos, golpes de jefe y botin
	var p: Vector2 = g.pos + Vector2(1.5, 1.0)
	for k in range(2):
		_dark = k == 0
		g.fx.level_up(p)
		g.fx.explosion(p, 3.0)
		g.fx.death(p)
		g.fx.telegraph(p, 2.0, 0.4)
		g.fx.line_warn(p, Vector2.RIGHT, 5.0, 0.4)
		g.fx.crack_line(p, Vector2.RIGHT, 5.0, 0.4)
		g.fx.beam(Vector3(p.x, 9, p.y), Vector3(p.x, 0, p.y), 0.6, Color.WHITE, 0.3)
		g._shockwave(p + Vector2(20, 0), 3.0, 0.0)
		g.fx.ring(p, 1.6, Color.WHITE)
		g.fx.bolt(Vector3(p.x, 9, p.y), Vector3(p.x, 0, p.y))
		g.fx.debris(Vector3(p.x, 1, p.y), Color.WHITE)
		var rock: Node3D = g.fx.meteor_rock(0.85)
		g.add_child(rock)
		rock.position = Vector3(p.x, 1.5, p.y)
		await _wait(3)
		rock.queue_free()
	for kind in ["acid", "bullet", "boss", "magic", "spike", "ember"]:
		g._enemy_shot(p + Vector2(4, 4), Vector2.RIGHT, 0.0, kind)
	for k in [["gem", 1], ["gem", 4], ["gem", 12], ["coin", 1], ["meat", 0], ["magnet", 0], ["chest", 0]]:
		g._pickup(k[0], g.pos + Vector2(8.0, -4.0 + randf()), k[1])
	for z in g.enemies.slice(0, 6):
		g._kill(z)
	g.boss_panel.visible = true
	g._banner("¡JEFE DERROTADO!", Color.WHITE)
	await _wait(5)
	progress = 0.85
	# ventanas: las letras tambien se dibujan por primera vez aqui, con todos los nombres
	var ids: Array = Data.SKILLS.keys()
	for i in range(0, ids.size(), 3):
		g.choices = ids.slice(i, i + 3)
		g.level = i + 10
		g._show_levelup()
		await _wait(2)
	g.choices = ["_heal", "_power", "_vital"]
	g._show_levelup()
	await _wait(1)
	g._close_overlay()
	g.state = "play"
	g._show_pause()
	await _wait(2)
	progress = 1.0
	Engine.time_scale = 1.0
	get_tree().node_added.disconnect(_on_node)
	_collect()
	g.queue_free()
	g = null
	await get_tree().process_frame
	vp.gui_disable_input = false
	Sfx.muted = false


func _tough(z: Dictionary) -> void:
	z.hp = 1e12
	z.maxhp = 1e12
	z.speed = 0.0


func _wait(n: int) -> void:
	for i in range(n):
		_lights = _lights.filter(func(l): return is_instance_valid(l))
		for l in _lights:
			l.visible = not _dark
		await get_tree().process_frame
		_collect()


func _on_node(n: Node) -> void:
	if n is OmniLight3D:
		_lights.append(n)
	if n is GeometryInstance3D or n is CanvasItem:
		_fresh.append(n)


func _collect() -> void:
	for n in _fresh:
		if not is_instance_valid(n):
			continue
		if n is GeometryInstance3D:
			_hold(n.material_override)
			_hold(n.material_overlay)
			if n is MeshInstance3D and n.mesh != null:
				for i in range(n.mesh.get_surface_count()):
					_hold(n.get_surface_override_material(i))
			elif n is CPUParticles3D and n.mesh is PrimitiveMesh:
				_hold(n.mesh.material)
	_fresh.clear()


## Basta un ejemplar por combinacion de ajustes: es lo que decide el programa que se compila.
func _hold(m: Material) -> void:
	if not (m is BaseMaterial3D):
		return
	var key := ""
	for q in ["transparency", "blend_mode", "cull_mode", "depth_draw_mode", "no_depth_test", "shading_mode", "diffuse_mode", "specular_mode",
			"vertex_color_use_as_albedo", "vertex_color_is_srgb", "albedo_texture_force_srgb", "emission_enabled", "emission_operator", "rim_enabled", "billboard_mode",
			"billboard_keep_scale", "texture_filter", "texture_repeat", "disable_receive_shadows", "disable_ambient_light", "normal_enabled",
			"ao_enabled", "metallic_texture_channel", "roughness_texture_channel", "proximity_fade_enabled", "grow", "fixed_size", "particles_anim_loop"]:
		key += str(m.get(q)) + ","
	for t in ["albedo_texture", "metallic_texture", "roughness_texture", "emission_texture", "rim_texture"]:
		key += str(m.get(t) != null)
	if not _seen.has(key):
		_seen[key] = true
		keep.append(m)
