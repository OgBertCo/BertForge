extends RefCounted
## Life-sim items and shops. Effects: hunger / energy / mood (needs), thirst and warmth where a
## level has them (docs/ENGINE.md §7.15), hp, and buffs that carry
## into the next mission(s): gauge_mult (Reflex gauge), damage_mult, armor_mult, speed_mult.

const ITEMS := {
	"coffee": {"name": "Coffee", "price": 6, "color": "#6a4a30", "desc": "A jolt. +20 energy.",
		"effects": {"energy": 20.0, "mood": 4.0, "thirst": 15.0, "warmth": 35.0}},
	"sandwich": {"name": "Sandwich", "price": 8, "color": "#e0c080", "desc": "+25 hunger.",
		"effects": {"hunger": 25.0}},
	"noodles": {"name": "Cup noodles", "price": 12, "color": "#ff9a3d", "desc": "Hot and salty. +40 hunger.",
		"effects": {"hunger": 40.0, "mood": 3.0, "warmth": 45.0}},
	"energy_drink": {"name": "Overclock Soda", "price": 20, "color": "#3de0ff",
		"desc": "+35 energy, and your Reflex gauge is 1.5x bigger next mission.",
		"effects": {"energy": 35.0, "buff": {"id": "soda", "label": "Reflex gauge x1.5 next mission", "gauge_mult": 1.5, "missions": 1}}},
	"medkit": {"name": "Medkit", "price": 40, "color": "#ff4a5a", "desc": "Restores 50 health.",
		"effects": {"hp": 50.0}},
	"focus_tonic": {"name": "Focus Tonic", "price": 60, "color": "#b080ff", "desc": "+20% damage next mission.",
		"effects": {"mood": 5.0, "buff": {"id": "tonic", "label": "Damage x1.2 next mission", "damage_mult": 1.2, "missions": 1}}},
	# for out there, where it's cold and a long way back (hunger, thirst and warmth: docs/ENGINE.md §7.15)
	"thermos": {"name": "Hot tea", "price": 10, "color": "#c8463c", "model": "thermos", "desc": "Warms you up from the inside.",
		"effects": {"thirst": 30.0, "warmth": 70.0, "mood": 2.0}},
	"ration": {"name": "Trail ration", "price": 9, "color": "#a98b54", "model": "ration", "desc": "Dry, but it keeps you going. +45 hunger.",
		"effects": {"hunger": 45.0}},
	"bottle": {"name": "Bottle of water", "price": 4, "color": "#6cc4ee", "model": "bottle", "desc": "Water. +50 thirst.",
		"effects": {"thirst": 50.0}},
	"flowers": {"name": "Hydroponic flowers", "price": 25, "color": "#ff7ac8", "desc": "A gift. Someone might like these."},
	"servo": {"name": "Servo actuator", "price": 0, "color": "#a0a8b8", "desc": "Salvaged from a security unit."},
}

const SHOPS := {
	"commissary": {"name": "Commissary", "line": "Bram's counter. Cash only, no credit, no refunds.",
		"items": ["coffee", "sandwich", "noodles", "energy_drink", "thermos", "ration", "bottle", "medkit", "focus_tonic", "flowers"]},
	"vending": {"name": "Vending machine", "items": ["coffee", "noodles", "energy_drink"]},
}
