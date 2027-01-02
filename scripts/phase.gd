extends RefCounted
## Segunda fase de los jefes. A media vida la pelea se para: el jefe se transforma delante de ti (crece, arde con su
## elemento y cambia de nombre), el mapa se tiñe de su color y el terreno empieza a atacar con el.

const Data = preload("res://scripts/data.gd")
const Falls = preload("res://scripts/falls.gd")
const MORPH := 2.5
const TITLE := {"ice": "CERO ABSOLUTO", "fire": "FURIA INFERNAL", "soul": "ALMA DESATADA", "machine": "SOBRECARGA", "earth": "IRA DE LA TIERRA"}
const TINT := {"ice": Color("#6ac8ff"), "fire": Color("#ff5a1a"), "soul": Color("#3affa0"), "machine": Color("#ffd23a"), "earth": Color("#ff9a3a")}
## los que no siguen el color de su elemento
const OWN := {"vampiro": ["SED DE SANGRE", Color("#ff1a3a")], "necro": ["HECHIZO PROHIBIDO", Color("#b45aff")], "engendro": ["TORMENTA VIVA", Color("#5ab8ff")], "wraith": ["ECO ETERNO", Color("#5ad8ff")]}

var g
var title := ""
var z = null
var kind := ""
var col := Color.WHITE
var t := 0.0
var on := false                 # segunda fase en marcha
var mood := 0.0                 # cuanto se ha teñido el mapa
var beat := 0.0
var turn := 0
var aura: Node3D
var light: OmniLight3D
var base := {}
var wall: Array = []


func setup(game) -> void:
	g = game


func active() -> bool:
	return z != null and z.has("morph") and not g.sim_mode


func cam() -> Vector3:
	return Vector3(z.pos.x, 0, z.pos.y) + g.CAM_OFFSET * lerpf(0.62, 0.8, clampf(t / MORPH, 0.0, 1.0)) + Vector3(0, 0.7, 0)


func begin(boss: Dictionary) -> void:
	z = boss
	kind = Falls.element(Data.BOSSES[z.def].id)
	title = TITLE[kind]
	col = TINT[kind]
	if OWN.has(Data.BOSSES[z.def].id):
		title = OWN[Data.BOSSES[z.def].id][0]
		col = OWN[Data.BOSSES[z.def].id][1]
	t = 0.0
	on = true
	beat = 5.0
	z["morph"] = true
	z.busy = 0.0
	z.drive = 0.0
	g.bosses.jobs = []
	if g.sim_mode or g.warm:
		_finish()
		return
	g.hurt_cd = MORPH + 0.6
	for s in g.eshots:
		s.life = 0.0
	z.c.anim.speed_scale = 1.0
	g.bosses._anim(z, "summon" if Data.BOSSES[z.def].has("summon") else "cast", 0.7)
	Sfx.play("boss_rage", 3.0)
	Sfx.buzz(120)
	# la horda sale despedida: hueco para el duelo
	for o in g.enemies:
		if not o.dead and not o.boss and o.pos.distance_to(z.pos) < 9.0:
			o.kb = (o.pos - z.pos).normalized() * 22.0
			o["stun"] = MORPH
	g.fx.ring(z.pos, 8.0, col, 0.7, 0.08, 0.2)


func update(delta: float) -> void:
	if not on:
		if mood > 0.0:
			mood = maxf(0.0, mood - delta * 0.8)
			_paint()
		return
	if z == null or z.dead:
		stop()
		return
	if z.has("morph"):
		_morph(delta)
		return
	mood = minf(1.0, mood + delta * 0.6)
	_paint()
	if is_instance_valid(aura):
		aura.position = Vector3(z.pos.x, 0, z.pos.y)
		light.light_energy = 2.2 + 0.7 * sin(g.time * 7.0)
	if g.state == "play" and g.hp > 0.0:
		beat -= delta
		if beat <= 0.0:
			beat = 6.2 if g.trial == "" else 5.0
			turn += 1
			_arena()


func _morph(delta: float) -> void:
	t += delta
	g.hurt_cd = maxf(g.hurt_cd, 0.4)
	z.face = 0.25      # de cara a la camara
	var u := clampf(t / 0.95, 0.0, 1.0)
	var c: Dictionary = z.c
	var p3 := Vector3(z.pos.x, 0, z.pos.y)
	if t < 0.95:
		# junta fuerza: todo acude hacia el y el mapa se apaga
		c.model.position = Vector3(randf_range(-0.09, 0.09), 0.5 * u * u, randf_range(-0.05, 0.05)) * 1.0
		g.shake = maxf(g.shake, 0.3 + 0.6 * u)
		for i in range(2):
			var a := randf() * TAU
			var far := p3 + Vector3(cos(a) * 5.0, randf_range(0.3, 4.5), sin(a) * 5.0)
			g.fx.beam(far, p3 + Vector3(0, 2.0, 0), 0.05, col.lightened(0.3), 0.13)
		if randf() < 0.5:
			g.fx.spark(p3 + Vector3(0, 2.0, 0), 1.0 + 2.5 * u, col.lightened(0.5), 0.1, 4.0)
		g.world.sun.light_energy = lerpf(g.world.sun.light_energy, 0.15, delta * 6.0)
		return
	if not z.has("grown"):
		_finish()
	c.model.position = Vector3.ZERO
	if t >= MORPH:
		z.erase("morph")
		z.atk = 0.5
		z.last = []


## El estallido: a partir de aqui es otro jefe.
func _finish() -> void:
	var b: Dictionary = Data.BOSSES[z.def]
	z["grown"] = true
	z.dmg *= 1.12
	if g.sim_mode or g.warm:
		z.erase("morph")
		return
	var c: Dictionary = z.c
	var p: Vector2 = z.pos
	var p3 := Vector3(p.x, 0, p.y)
	base = {"sun": g.world.sun.light_color, "amb": g.world.env.ambient_light_color, "sat": g.world.env.adjustment_saturation}
	g.shake = 2.8
	Sfx.buzz(320)
	Sfx.music.pitch_scale = 1.09
	g.fx.explosion(p, 5.5, col.lightened(0.6), col)
	g.fx.pillar(p, 2.2, col, 18.0, 1.1)
	for i in range(3):
		g.fx.ring(p, 6.0 + 4.0 * i, col, 0.6 + 0.15 * i, 0.07, 0.12)
	g.fx.scorch(p, 5.0)
	# crece, arde por el borde y le brillan las grietas
	var tw: Tween = c.root.create_tween()
	c.model.scale *= 0.9
	tw.tween_property(c.model, "scale", c.model.scale / 0.9 * 1.24, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	z.r *= 1.12
	c.shadow.scale *= 1.2
	_armor(c)
	aura = Node3D.new()
	g.add_child(aura)
	aura.position = p3
	var runes: MeshInstance3D = g.fx.runes(col)
	if runes.get_parent() != null:
		runes.get_parent().remove_child(runes)
	aura.add_child(runes)
	runes.position = Vector3(0, 0.08, 0)
	runes.scale = Vector3.ONE * 6.2
	for q in [[24, 1.1, 0.9, 3.4, 1.6], [12, 1.5, 1.4, 2.2, 0.8]]:
		var em: CPUParticles3D = g.fx.emitter(col, q[0], q[1], q[2], q[3])
		em.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		em.emission_ring_axis = Vector3.UP
		em.emission_ring_radius = q[4]
		em.emission_ring_inner_radius = q[4] * 0.5
		em.emission_ring_height = 0.4
		em.position = Vector3(0, 0.4, 0)
		aura.add_child(em)
	light = OmniLight3D.new()
	light.light_color = col
	light.omni_range = 9.0
	light.position = Vector3(0, 3.2, 0)
	aura.add_child(light)
	g.boss_name.text = "%s · %s" % [String(z.name), title.substr(0, 1) + title.substr(1).to_lower()]
	g.boss_name.add_theme_color_override("font_color", col.lightened(0.55))
	_plate(String(z.name).to_upper(), title)
	match kind:
		"ice": g.fx.frost_nova(p, 8.0)
		"earth": g.fx.debris(p3 + Vector3(0, 0.4, 0), Color(0.42, 0.34, 0.26), 24, 14.0)
		"machine": g.fx.burst(p3 + Vector3(0, 2, 0), col, 30, 11.0, 0.3, 0.9, -12.0, "fx_spark", true)
		"soul": g.fx.burst(p3 + Vector3(0, 1.5, 0), col, 26, 5.0, 0.9, 1.4, 3.0, "fx_glow", true)


## Piel encendida: cada material del jefe recibe una segunda capa con su color. Los cuernos o puas salen de la espalda.
func _armor(c: Dictionary) -> void:
	var rim: ShaderMaterial = Models.rim_mat(col, 1.5, 1.5)
	for mi in c.meshes:
		if mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			var m = mi.get_surface_override_material(i)
			if m == null:
				m = mi.mesh.surface_get_material(i)
			if m != null:
				var n: Material = m.duplicate()
				n.next_pass = rim
				mi.set_surface_override_material(i, n)
	var holder: Node3D = c.model
	var sk: Skeleton3D = c.get("skel")
	if sk != null and sk.find_bone("chest") >= 0:
		var ba := BoneAttachment3D.new()
		ba.bone_name = "chest"
		sk.add_child(ba)
		holder = ba
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.darkened(0.35)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.9
	mat.rim_enabled = true
	mat.rim = 0.6
	var big := 1.0 if holder is BoneAttachment3D else 0.9
	for i in range(7):
		var a := (i - 3) * 0.36
		var h := (1.15 - 0.2 * absf(i - 3)) * big
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.13 * big
		cone.height = h
		cone.radial_segments = 5
		cone.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = mat
		# abanico de puas a la espalda
		var up := Vector3(sin(a) * 0.95, cos(a), -0.75).normalized()
		mi.position = Vector3(sin(a) * 0.34, 0.3, -0.34) * big + up * h * 0.5
		mi.quaternion = Quaternion(Vector3.UP, up)
		holder.add_child(mi)


func _plate(who: String, title: String) -> void:
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.hud.add_child(ui)
	var fl := ColorRect.new()
	fl.set_anchors_preset(Control.PRESET_FULL_RECT)
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.color = Color(col.lightened(0.6), 0.85)
	ui.add_child(fl)
	var p := Control.new()
	p.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	p.offset_top = -350
	p.offset_bottom = -180
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c := col
	p.draw.connect(func():
		var w := p.size.x
		p.draw_colored_polygon(PackedVector2Array([Vector2(-20, 34), Vector2(w + 20, 6), Vector2(w + 20, 132), Vector2(-20, 160)]), Color(c.darkened(0.82), 0.9))
		for y in [[28, 9], [154, 9]]:
			p.draw_colored_polygon(PackedVector2Array([Vector2(-20, y[0]), Vector2(w + 20, y[0] - 28), Vector2(w + 20, y[0] - 28 + y[1]), Vector2(-20, y[0] + y[1])]), c))
	ui.add_child(p)
	for q in [["SEGUNDA FASE · " + who, 19, c.lightened(0.55), 36.0, 28.0, 5], [title, 44, Color.WHITE, 62.0, 64.0, 12]]:
		var l: Label = g.UI.label(q[0], q[1], q[2], q[5])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_preset(Control.PRESET_TOP_WIDE)
		l.offset_top = q[3]
		l.offset_bottom = q[3] + q[4]
		l.rotation = -0.05
		l.pivot_offset = Vector2(270, q[4] / 2.0)
		p.add_child(l)
	p.position.x = 620.0
	var tw := ui.create_tween()
	tw.tween_property(fl, "color:a", 0.0, 0.5)
	tw.parallel().tween_property(p, "position:x", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.0)
	tw.tween_property(p, "position:x", -640.0, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(ui.queue_free)


## Luz del mapa entre lo normal y el color del jefe.
func _paint() -> void:
	if base.is_empty():
		return
	var w = g.world
	# en el volcan todo es ya rojo: con luz roja encima no se distinguia a nadie, asi que se oscurece en violeta
	if w.theme == "volcan":
		w.sun.light_color = (base.sun as Color).lerp(Color(1.0, 0.86, 0.78), 0.7 * mood)
		w.env.ambient_light_color = (base.amb as Color).lerp(Color(0.5, 0.42, 0.95), 0.6 * mood)
	else:
		w.sun.light_color = (base.sun as Color).lerp(col.lightened(0.45), 0.5 * mood)
		w.env.ambient_light_color = (base.amb as Color).lerp(col.darkened(0.15), 0.45 * mood)
	w.env.adjustment_saturation = lerpf(base.sat, base.sat * 1.12, mood)
	if g.weather.splash == null:
		w.sun.light_energy = lerpf(w.sun.light_energy, g.weather.sun0 * (1.0 - 0.3 * mood), 0.1)


func stop() -> void:
	if not on:
		return
	on = false
	Sfx.music.pitch_scale = 1.0
	if is_instance_valid(aura):
		aura.queue_free()
	g.boss_name.add_theme_color_override("font_color", Color("#ff8a8a"))
	z = null


# ------------------------------------------------------------------ EL TERRENO PELEA CON EL JEFE

func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## Un golpe avisado que no sale del jefe sino del suelo o del cielo.
func _blow(p: Vector2, r: float, wait: float, mult: float, show: Callable) -> void:
	g.fx.telegraph(p, r, wait, Color(col, 0.95))
	g.bosses._later(z, wait, func():
		show.call()
		g.shake = maxf(g.shake, 0.4)
		if g.pos.distance_to(p) < r + 0.2:
			g._hurt(z.dmg * mult))


func _arena() -> void:
	var me: Vector2 = g.pos
	match kind:
		"ice":
			# dos hileras de pinchos de hielo en cruz
			var a := randf() * PI
			for arm in range(4):
				for i in range(1, 5):
					var q := me + Vector2.RIGHT.rotated(a + PI / 2.0 * arm) * (2.0 * i - 1.0)
					_blow(q, 1.15, 0.95 + 0.07 * i, 0.55, func():
						g.bosses._ice(z, q, 1.1)
						Sfx.play("frost", -12.0))
		"fire":
			# anillo de fuego que deja el suelo ardiendo, con una salida
			var gap := randi() % 9
			for i in range(9):
				if i == gap or i == (gap + 1) % 9:
					continue
				var q := me + Vector2.RIGHT.rotated(TAU * i / 9.0) * 3.9
				_blow(q, 1.5, 1.05, 0.6, func():
					g.fx.blast(q, 1.7, Color(1.0, 0.78, 0.25), Color(0.95, 0.3, 0.03))
					g.fx.pillar(q, 0.5, Color(1.0, 0.45, 0.08), 6.0, 0.4)
					g.hazards.burn(q, 1.3, 2.8)
					Sfx.play("fire", -10.0))
		"soul":
			# almas que salen de alrededor y se clavan donde estabas
			for i in range(8):
				var d := Vector2.RIGHT.rotated(TAU * i / 8.0 + randf() * 0.3)
				g.bosses._later(z, 0.14 * i + 0.1, func():
					var from: Vector2 = g.pos + d * 7.5
					g.fx.spark(_v3(from, 1.4), 2.0, col, 0.2, 4.0)
					g._enemy_shot(from, -d, z.dmg * 0.5, "magic", 7.5, col, _v3(from, 1.4)))
			Sfx.play("dark", -4.0)
		"machine":
			# descargas en linea que barren la pantalla
			var d := Vector2.RIGHT.rotated(randf() * TAU)
			var s := d.orthogonal()
			for i in range(5):
				var o := me + s * (i - 2) * 2.5 - d * 8.0
				var w := 0.8 + 0.16 * i
				g.fx.line_warn(o, d, 16.0, w, 1.3)
				g.bosses._later(z, w, func():
					g.fx.beam(_v3(o, 0.9), _v3(o + d * 16.0, 0.9), 0.42, col, 0.28)
					g.shake = maxf(g.shake, 0.35)
					Sfx.play("bolt", -8.0)
					var rel: Vector2 = g.pos - o
					if absf(rel.cross(d)) < 0.95 and rel.dot(d) > 0.0 and rel.dot(d) < 16.0:
						g._hurt(z.dmg * 0.6))
		_:
			# lluvia de rocas: la primera apunta al heroe
			for i in range(7):
				var q := me + (Vector2.ZERO if i == 0 else Vector2.RIGHT.rotated(randf() * TAU) * randf_range(2.2, 6.0))
				var w := 0.95 + 0.13 * i
				var rock: Node3D = g.fx.meteor_rock(0.7)
				g.add_child(rock)
				var tw: Tween = rock.create_tween()
				rock.position = _v3(q + Vector2(2.0, -2.0), 16.0)
				tw.tween_property(rock, "position", _v3(q, 0.4), w).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				tw.tween_callback(rock.queue_free)
				_blow(q, 1.6, w, 0.6, func():
					g.fx.debris(_v3(q, 0.3), Color(0.42, 0.34, 0.26), 9, 9.0)
					g.fx.ring(q, 1.8, Color(1.0, 0.7, 0.4), 0.25, 0.12, 0.3)
					Sfx.play("boom", -12.0))
