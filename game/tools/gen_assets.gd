extends SceneTree
## Regenerates every voxel model this game ships (characters, enemies, NPCs, weapons, props).
##   godot --headless --path . --script res://game/tools/gen_assets.gd
## Edit the specs in gen_characters.gd / gen_items.gd and run it again; or edit the .vox files
## directly in MagicaVoxel afterwards (don't run the generator again then, it overwrites them).

const GenCharacters := preload("res://game/tools/gen_characters.gd")
const GenItems := preload("res://game/tools/gen_items.gd")
const GenVehicles := preload("res://game/tools/gen_vehicles.gd")
const GenFrames := preload("res://game/tools/gen_frames.gd")


func _init() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--only="):
			only = String(a).substr(7)
	if only == "" or only == "characters":
		GenCharacters.generate("res://game/assets/vox/characters")
	if only == "" or only == "weapons":
		GenItems.weapons("res://game/assets/vox/weapons")
	if only == "" or only == "props":
		GenItems.props("res://game/assets/vox/props")
	if only == "" or only == "vehicles":
		GenVehicles.save_all("res://game/assets/vox/props")
	if only == "" or only == "frames":
		GenFrames.save_all("res://game/assets/vox/props")
	print("done")
	quit()
