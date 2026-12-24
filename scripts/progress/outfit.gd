class_name Outfit
extends Object
# Troca o corpo vestido do herói por outro traje (tools/outfits.mjs), no mesmo esqueleto. O rosto, o cabelo,
# a arma e a bainha continuam os dele; os panos soltos da roupa original somem com ela.

static func wear(fig: Fighter, id: String, k: String) -> void:
	var model: String = Catalog.OUTFITS.get(k, {}).get("model", "")
	if model == "":
		return
	var path := "res://assets/outfits/%s_%s.glb" % [id, model]
	if not ResourceLoader.exists(path):
		return
	var body: MeshInstance3D = null
	for mi: MeshInstance3D in fig.meshes:
		if str(mi.name) == "body":
			body = mi
		elif str(mi.name).begins_with("cloth"):
			mi.visible = false
	if body == null:
		return
	var scene: Node = load(path).instantiate()
	var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	body.mesh = src.mesh
	body.skin = src.skin
	scene.free()
