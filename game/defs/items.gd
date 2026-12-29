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
		"effects": {"hp": 50.0},
		"carry": {"hp": 100.0, "time": 6.0, "stack": 2, "common": 3, "model": "medkit", "model_origin": Vector3(11, 16, 4)}},
	# what a battle royale leaves lying about besides guns (docs/ENGINE.md §6.12): carried on the item bar, used when they like
	"bandage": {"name": "Bandage", "price": 12, "color": "#f2ead8", "desc": "Restores 25 health.",
		"effects": {"hp": 25.0},
		"carry": {"hp": 30.0, "time": 2.5, "stack": 5, "found": 2, "common": 10, "model": "bandage", "model_origin": Vector3(4.5, 1.5, 4.5)}},
	"shield_cell": {"name": "Shield cell", "price": 30, "color": "#58b8ff", "desc": "Fifty points of shield, for a battle royale.",
		"carry": {"armor": 50.0, "time": 3.0, "stack": 4, "found": 2, "common": 9, "model": "shield_cell", "model_origin": Vector3(4, 5, 4)}},
	"shield_pack": {"name": "Shield pack", "price": 80, "color": "#58b8ff", "desc": "A full shield, for a battle royale.",
		"carry": {"armor": 100.0, "time": 5.0, "stack": 1, "common": 3, "model": "shield_pack", "model_origin": Vector3(12, 22, 5)}},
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
