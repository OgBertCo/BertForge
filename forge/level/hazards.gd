class_name Hazards
extends RefCounted
## The hazard cell (":" in the grid) and its variants, chosen with the cell option "hazard".
## One character per role, the variant in opts (BERT-FORGE §10.3).

const CHAR := ":"
const KINDS := {
	"oil": {"name": "Oil puddle", "color": "#3a3020", "desc": "Soaks whoever walks through. Shoot it, blast it or burn it and it goes up."},
	"gas_pipe": {"name": "Gas pipe", "color": "#a8d040", "desc": "Shoot it: 30 s of gas that hurts everyone inside and blinds enemies."},
	"steam_valve": {"name": "Steam valve", "color": "#e0e8f0", "desc": "Shoot it: 60 s of steam. Blinds enemies who walk in and puts fires out."},
	"shock_box": {"name": "Electrical box", "color": "#60c8ff", "desc": "Shoot it: arcs to everyone within 5 m (damage, knockback, stun). Re-arms after 12 s."},
	"spike_trap": {"name": "Spike plate", "color": "#b0b0b8", "desc": "Step on it: 28 damage and a slow. Re-arms after 3 s."},
	"caltrops": {"name": "Caltrops", "color": "#808088", "desc": "Slows and cuts anyone standing in them."},
	"tripwire": {"name": "Tripwire mine", "color": "#ff4030", "desc": "A laser across the cell (Z / X turns it). Crossing it sets off a 4 m blast."},
}


static func spawn(kind: String, opts: Dictionary, rot: int) -> Node3D:
	match kind:
		"oil":
			var p := LiquidPuddle.new()
			p.life = INF
			p.radius = float(opts.get("radius", 1.7))
			return p
		"gas_pipe", "steam_valve", "shock_box":
			var f := HazardFixture.new()
			f.kind = kind
			return f
		"spike_trap", "caltrops", "tripwire":
			var t := Trap.new()
			t.kind = kind
			t.along_z = false               # the level turns the node itself
			return t
	return null
