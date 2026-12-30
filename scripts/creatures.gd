extends RefCounted
## Monstruos de Quaternius (CC0, assets/models/monsters). Devuelven el mismo
## diccionario que Models.character(), con animaciones "walk", "run", "attack",
## "cast", "summon" y "Death_A", para que el juego los trate como a cualquiera.

const DIR := "res://assets/models/monsters/"
## Nombre que usa el juego -> nombres posibles en el paquete (el primero que exista).
const ANIMS := {
	"walk": ["Walk", "Flying", "Flying_Idle", "Jump"],
	"run": ["Run", "Fast_Flying", "Walk", "Flying", "Jump"],
	"attack": ["Attack", "Bite_Front", "Punch", "Headbutt"],
	"cast": ["Wave", "Headbutt", "Attack", "Punch"],
	"summon": ["Yes", "Wave", "Attack", "Punch"],
	"Death_A": ["Death"],
}

static var _libs := {}


static func _library(file: String, src: AnimationPlayer) -> AnimationLibrary:
	if _libs.has(file):
		return _libs[file]
	# los .glb traen nombres como "SpiderArmature|Spider_Walk"
	var found := {}
	for full in src.get_animation_list():
		var n := String(full).get_slice("|", String(full).get_slice_count("|") - 1)
		for prefix in ["Spider_", "Rat_", "Frog_", "Snake_", "Wasp_"]:
			n = n.trim_prefix(prefix)
		found[n] = full
	var lib := AnimationLibrary.new()
	for key in ANIMS:
		for cand in ANIMS[key]:
			if found.has(cand):
				var a: Animation = src.get_animation(found[cand]).duplicate()
				a.loop_mode = Animation.LOOP_LINEAR if key in ["walk", "run"] else Animation.LOOP_NONE
				lib.add_animation(key, a)
				break
	if not lib.has_animation("Death_A"):
		# la serpiente no trae muerte: se aplasta contra el suelo
		var d := Animation.new()
		d.length = 0.7
		var t := d.add_track(Animation.TYPE_VALUE)
		d.track_set_path(t, NodePath("..:scale"))
		d.track_insert_key(t, 0.0, Vector3.ONE)
		d.track_insert_key(t, 0.7, Vector3(1.4, 0.08, 1.4))
		lib.add_animation("Death_A", d)
	_libs[file] = lib
	return lib


static func build(def: Dictionary) -> Dictionary:
	var root := Node3D.new()
	var model := Node3D.new()
	root.add_child(model)
	model.scale = Vector3.ONE * float(def.get("scale", 1.0))
	var lift := Node3D.new()
	lift.position.y = def.get("lift", 0.0)
	model.add_child(lift)
	var inst: Node3D = load(DIR + def.file).instantiate()
	inst.rotation.y = def.get("yaw", 0.0)
	lift.add_child(inst)

	var ms: Array = Models.meshes(inst)
	var tint: Color = def.get("tint", Color.WHITE)
	for mi in ms:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in range(mi.mesh.get_surface_count()):
			# varios no usan textura: el color va en el material y hay que conservarlo
			var base: Material = mi.mesh.surface_get_material(i)
			var col: Color = base.albedo_color * tint if base is StandardMaterial3D else tint
			mi.set_surface_override_material(i, Models.toon(base, null, col))

	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	var lib := _library(def.file, ap)
	for n in ap.get_animation_library_list():
		ap.remove_animation_library(n)
	ap.add_animation_library("", lib)
	return {"root": root, "model": model, "anim": ap, "meshes": ms, "skel": null, "weapons": [], "body": ms, "gear": [], "lift": lift}
