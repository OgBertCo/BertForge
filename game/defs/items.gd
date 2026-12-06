extends RefCounted
## Life-sim items and shops. Effects: hunger / energy / mood (needs), hp, and buffs that carry
## into the next mission(s): gauge_mult (Reflex gauge), damage_mult, armor_mult, speed_mult.

const ITEMS := {
	"coffee": {"name": "Coffee", "price": 6, "color": "#6a4a30", "desc": "A jolt. +20 energy.",
		"effects": {"energy": 20.0, "mood": 4.0}},
	"sandwich": {"name": "Sandwich", "price": 8, "color": "#e0c080", "desc": "+25 hunger.",
		"effects": {"hunger": 25.0}},
	"noodles": {"name": "Cup noodles", "price": 12, "color": "#ff9a3d", "desc": "Hot and salty. +40 hunger.",
		"effects": {"hunger": 40.0, "mood": 3.0}},
	"energy_drink": {"name": "Overclock Soda", "price": 20, "color": "#3de0ff",
		"desc": "+35 energy, and your Reflex gauge is 1.5x bigger next mission.",
		"effects": {"energy": 35.0, "buff": {"id": "soda", "label": "Reflex gauge x1.5 next mission", "gauge_mult": 1.5, "missions": 1}}},
	"medkit": {"name": "Medkit", "price": 40, "color": "#ff4a5a", "desc": "Restores 50 health.",
		"effects": {"hp": 50.0}},
	"focus_tonic": {"name": "Focus Tonic", "price": 60, "color": "#b080ff", "desc": "+20% damage next mission.",
		"effects": {"mood": 5.0, "buff": {"id": "tonic", "label": "Damage x1.2 next mission", "damage_mult": 1.2, "missions": 1}}},
	"flowers": {"name": "Hydroponic flowers", "price": 25, "color": "#ff7ac8", "desc": "A gift. Someone might like these."},
	"servo": {"name": "Servo actuator", "price": 0, "color": "#a0a8b8", "desc": "Salvaged from a security unit."},
}

const SHOPS := {
	"commissary": {"name": "Commissary", "line": "Bram's counter. Cash only, no credit, no refunds.",
		"items": ["coffee", "sandwich", "noodles", "energy_drink", "medkit", "focus_tonic", "flowers"]},
	"vending": {"name": "Vending machine", "items": ["coffee", "noodles", "energy_drink"]},
}
