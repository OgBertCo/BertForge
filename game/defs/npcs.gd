extends RefCounted
## Non-player characters. "social" ones show on the relationships page.
## Models come from game/tools/gen_assets.gd (characters folder).

const NPCS := {
	"director": {"name": "Director Hale", "model": "director", "rig": "realistic.rig.json", "color": "#ffc94a",
		"dialogue": "director", "social": true},
	"bram": {"name": "Bram", "model": "bram", "rig": "chibi.rig.json", "color": "#ff9a3d",
		"dialogue": "bram", "social": true, "shop": "commissary"},
	"osei": {"name": "Dr. Osei", "model": "osei", "rig": "realistic.rig.json", "color": "#8cf0c8",
		"dialogue": "osei", "social": true},
	"tink": {"name": "Tink", "model": "tink", "rig": "chibi.rig.json", "color": "#b080ff",
		"dialogue": "tink", "social": true, "wander": true},
	"scientist": {"name": "Researcher", "model": "osei", "rig": "realistic.rig.json", "color": "#d0e0ff",
		"tint": "#c8d0e8", "hp": 70.0, "freed_line": "You came for us! Lead the way, I'll keep my head down."},
	"dot": {"name": "Dot Calloway", "model": "dot", "color": "#8fd3b6", "dialogue": "dot"},
	"rooster": {"name": "Rooster Mabry", "model": "rooster", "color": "#e08a4a", "dialogue": "rooster"},
	# playable people who come along when asked (game/defs/companions.gd); once they do, they're not standing here
	"mox": {"name": "Mox Okafor", "model": "mox", "color": "#f2b632", "dialogue": "mox", "companion": "mox"},
	"ida": {"name": "Sheriff Ida Quill", "model": "ida", "color": "#e0b060", "dialogue": "ida", "companion": "ida"},
	"control": {"name": "Control", "color": "#3de0ff"},
}
