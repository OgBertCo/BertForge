extends RefCounted
## The sample's people and machines, as descriptions for FigurePainter (forge/vox/figure_painter.gd).
## Paint them again with gen_assets.gd, or edit the .vox files in MagicaVoxel afterwards, keeping body
## parts inside the rig's regions (and don't paint them again then).

# ------------------------------------------------------------------ specs

const REALISTIC := {
	"nova": {"skin": "#c98f6a", "eyes": "#4a2a18", "lips": "#9a5a4a", "hair": "#1a1418", "hair_hi": "#3de0ff",
		"hair_style": "undercut", "top": "jacket", "jacket": "#1c2030", "shirt": "#e6e8f0", "trim": "#3de0ff",
		"pants": "#2c3448", "pockets": true, "shoes": "#eceef2", "sole": "#3de0ff", "gloves": "#20232c", "fingerless": true,
		"lashes": true, "belt": "#3a3020"},
	"silas": {"skin": "#e8c4a8", "eyes": "#3a5a7a", "lips": "#a0706a", "hair": "#cfd4dc", "hair_hi": "#f4f6fa",
		"hair_style": "slick", "top": "coat", "jacket": "#15141c", "shirt": "#2a2430", "trim": "#ff4fa3",
		"collar": true, "pants": "#1a1a22", "shoes": "#0c0c10", "gloves": "#0e0e12", "visor": "#ff4fa3"},
	"director": {"skin": "#a46a48", "eyes": "#2a1a12", "lips": "#7a4a3a", "hair": "#8a8a90", "hair_hi": "#b0b0b8",
		"hair_style": "crop", "top": "suit", "jacket": "#1e2a44", "shirt": "#e8e8ea", "tie": "#d8a830",
		"pants": "#1e2a44", "shoes": "#1a120c", "specs": "#202020", "beard": "#8a8a90"},
	"osei": {"skin": "#5a3a28", "eyes": "#1a120c", "lips": "#6a3a30", "hair": "#141012", "hair_hi": "#2a2228",
		"hair_style": "bun", "top": "labcoat", "jacket": "#eef0f4", "shirt": "#3aa08a", "pants": "#3aa08a",
		"shoes": "#e0e0e0", "lashes": true},
	"trooper": {"robot": true, "armor": "#c8ccd4", "joint": "#2a2d34", "visor": "#ff3040", "accent": "#ff3040"},
	"brute": {"robot": true, "bulky": true, "armor": "#5a5e6a", "joint": "#1e2026", "visor": "#ffae3d", "accent": "#ffae3d"},
	# the service staff of the Grey Heron, and whoever gives them their orders
	"steward": {"robot": true, "armor": "#e9e2d2", "joint": "#2b3340", "visor": "#ff4a3a", "accent": "#2fb3a6", "waistcoat": "#1f6f68", "bow": "#1b2a30", "cap": "#1f6f68"},
	"usher": {"robot": true, "armor": "#d8d2c4", "joint": "#33212a", "visor": "#ff4a3a", "accent": "#ff8a3a", "waistcoat": "#a3302c", "bow": "#f2ead8", "cap": "#a3302c"},
	"porter": {"robot": true, "bulky": true, "armor": "#c9902f", "joint": "#2a2622", "visor": "#ff4a3a", "accent": "#fff0c0", "waistcoat": "#5a3422", "cap": "#5a3422"},
	"purser": {"robot": true, "armor": "#dfe3ea", "joint": "#232a3a", "visor": "#ff4a3a", "accent": "#6fb4ff", "waistcoat": "#26365e", "bow": "#ffc23c", "peaked": "#26365e"},
	"duty_officer": {"robot": true, "bulky": true, "armor": "#f0ece2", "joint": "#1b2030", "visor": "#ff2f2f", "accent": "#ffc23c", "sash": "#a3302c", "epaulettes": "#ffc23c", "peaked": "#1f2a4a"},
}

const CHIBI := {
	"pip": {"skin": "#f2c8a4", "brow": "#a04a10", "hair": "#ff8a2a", "hair_hi": "#ffc060", "hair_style": "spiky",
		"band": "#e03030", "top": "jumpsuit", "cloth": "#ff9a3d", "panel": "#5a5e68", "belt": "#ffc94a", "stripes": true,
		"pants": "#5a5e68", "boots": "#3a3a40", "cuff": "#ff9a3d", "gauntlets": "#4a4e58"},
	"juniper": {"skin": "#8a5a3c", "brow": "#1e3a20", "hair": "#3a9a4a", "hair_hi": "#6ad070", "hair_style": "braids",
		"goggles": "#d8a830", "lens": "#60e0ff", "top": "coverall", "cloth": "#d8b040", "panel": "#a88a30",
		"belt": "#6a4a2a", "pants": "#d8b040", "boots": "#4a3a2a", "cuff": "#6a4a2a", "gloves": "#3a3a42"},
	"bram": {"skin": "#e0b090", "brow": "#5a3a20", "hair": "#5a3a20", "hair_style": "bald", "beard": "#6a4428",
		"top": "apron", "cloth": "#e8e0d0", "panel": "#c04040", "apron": "#7a5a3a", "pants": "#3a3a48",
		"boots": "#2a2020", "cuff": "#3a3030"},
	"tink": {"skin": "#f0d0b8", "brow": "#2a3a7a", "hair": "#4a7ae0", "hair_hi": "#8ab0ff", "hair_style": "messy",
		"top": "hoodie", "cloth": "#8a5ad8", "panel": "#6a3ab0", "pants": "#2a2a38", "boots": "#e8e8ec",
		"cuff": "#b080ff", "headphones": "#20202a"},
	"skitter": {"robot": true, "armor": "#7a808c", "joint": "#22252c", "visor": "#ff3040"},
	"tender": {"robot": true, "armor": "#6a9a4e", "joint": "#2e2a22", "visor": "#ffb43a"},
}


static func generate(dir: String) -> void:
	FigurePainter.generate(dir, REALISTIC, CHIBI)
