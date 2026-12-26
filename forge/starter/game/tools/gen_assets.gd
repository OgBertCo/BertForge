extends SceneTree
## Paints every character in gen_characters.gd:
##   godot --headless --path . --script res://game/tools/gen_assets.gd
## Weapons and props are .vox files: edit them in MagicaVoxel (free), or have an agent write them with
## VoxWriter (forge/vox/vox_writer.gd).

const GenCharacters := preload("res://game/tools/gen_characters.gd")


func _init() -> void:
	GenCharacters.generate("res://game/assets/vox/characters")
	print("done")
	quit()
