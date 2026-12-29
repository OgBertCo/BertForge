extends RefCounted
## Things to buy, carry and use in a hub, and the shops that sell them (docs/ENGINE.md §15).
##   "coffee": {"name": "Coffee", "price": 6, "color": "#6a4a30", "desc": "+20 energy.", "effects": {"energy": 20.0}},
## Where a level counts cold, hunger and thirst (§7.15), effects can be hunger, thirst and warmth:
##   "soup": {"name": "Soup", "price": 8, "color": "#c07a3a", "effects": {"hunger": 40.0, "thirst": 15.0, "warmth": 45.0}},
##   "corner_shop": {"name": "Corner shop", "items": ["coffee"]},
## With "carry" it can go on the item bar of a battle royale (§6.12): what it gives, how many seconds that takes, how many go
## on one place, how many lie together and how common that is. Its model is in game/assets/vox/weapons.

const ITEMS := {
	"bandage": {"name": "Bandage", "price": 12, "color": "#f2ead8", "desc": "Restores 25 health.",
		"effects": {"hp": 25.0},
		"carry": {"hp": 30.0, "time": 2.5, "stack": 5, "found": 2, "common": 10, "model": "bandage", "model_origin": Vector3(4.5, 1.5, 4.5)}},
	"medkit": {"name": "Medkit", "price": 40, "color": "#ff4a5a", "desc": "Restores 50 health.",
		"effects": {"hp": 50.0},
		"carry": {"hp": 100.0, "time": 6.0, "stack": 2, "common": 3, "model": "medkit", "model_origin": Vector3(11, 16, 4)}},
	"shield_cell": {"name": "Shield cell", "price": 30, "color": "#58b8ff", "desc": "Fifty points of shield, for a battle royale.",
		"carry": {"armor": 50.0, "time": 3.0, "stack": 4, "found": 2, "common": 9, "model": "shield_cell", "model_origin": Vector3(4, 5, 4)}},
	"shield_pack": {"name": "Shield pack", "price": 80, "color": "#58b8ff", "desc": "A full shield, for a battle royale.",
		"carry": {"armor": 100.0, "time": 5.0, "stack": 1, "common": 3, "model": "shield_pack", "model_origin": Vector3(12, 22, 5)}},
}

const SHOPS := {
}
