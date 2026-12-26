extends RefCounted
## This game's people and machines, as descriptions for FigurePainter (forge/vox/figure_painter.gd).
## Change a colour and paint them again:
##   godot --headless --path . --script res://game/tools/gen_assets.gd
## Or edit the .vox files in MagicaVoxel, keeping body parts inside the rig's regions, and don't paint
## them again after that.
##   hair_style   crop, undercut, slick, bun          top   jacket, coat, suit, labcoat
##   a colour     beard, specs, visor, trim, belt, gloves, tie: leave one out and it isn't there
##   true         pockets, collar, fingerless (gloves), lashes

## Grown-up proportions, 36 x 66 x 20 voxels.
const REALISTIC := {
	"hero": {"skin": "#c98f6a", "eyes": "#3a2a1c", "lips": "#9a5a4a", "hair": "#2a201c", "hair_hi": "#4a3a30",
		"hair_style": "crop", "top": "jacket", "jacket": "#3a6aa8", "shirt": "#aab0bc", "trim": "#5ab0ff",
		"pants": "#3a4250", "pockets": true, "shoes": "#2a2c34", "gloves": "#2a2c34", "fingerless": true, "belt": "#3a3020"},
	"guard": {"robot": true, "armor": "#b8bcc6", "joint": "#2a2d34", "visor": "#ff5a3a", "accent": "#ff5a3a"},
}

## Big heads, 34 x 64 x 22 voxels. Used with chibi.rig.json.
##   "kid": {"skin": "#f2c8a4", "brow": "#a04a10", "hair": "#ff8a2a", "hair_hi": "#ffc060", "hair_style": "spiky",
##   	"top": "hoodie", "cloth": "#ff9a3d", "panel": "#5a5e68", "pants": "#5a5e68", "boots": "#3a3a40", "cuff": "#ff9a3d"},
const CHIBI := {
}


static func generate(dir: String) -> void:
	FigurePainter.generate(dir, REALISTIC, CHIBI)
