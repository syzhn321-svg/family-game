class_name LoreNoteProp
extends StaticBody3D

## Readable weathered journal page resting inside the secret cellar ritual chamber.

var note_title: String = "Torn Journal Page"
var note_body: String = "I kept the three keys inside the wall safe beneath the stairs. Only purple light still reveals the four numbers I painted across the house.\n\nIf you are reading this inside the cellar room, do not disturb the yellow cloth or extinguish the incense. It keeps the spirit bound away from the rear pen where the Dorper sheep sleeps.\n\nLeave before she hears you."


func setup(p_title: String = "", p_body: String = "") -> void:
	if not p_title.is_empty():
		note_title = p_title
	if not p_body.is_empty():
		note_body = p_body

	add_to_group("interactable")
	set_meta("interactable", true)
	collision_layer = 1
	collision_mask = 0

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.32, 0.14, 0.38)
	col.shape = bs
	col.position = Vector3(0.0, 0.05, 0.0)
	add_child(col)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.68, 0.50)
	mat.roughness = 0.94
	var mi := MeshInstance3D.new()
	mi.name = "PaperMesh"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.24, 0.012, 0.32)
	bm.material = mat
	mi.mesh = bm
	mi.position = Vector3(0.0, 0.008, 0.0)
	mi.rotation_degrees.y = 14.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func get_interact_prompt() -> String:
	return "Read Old Journal Page"


func interact(actor: Node = null) -> void:
	if actor and actor.has_method("open_lore_note"):
		actor.call("open_lore_note", note_title, note_body)
