class_name Tiers
extends RefCounted
## How good a gun is that has been found (BERT-FORGE §16.5). "rifle@s" is a rifle of tier S: the same row of the weapons table
## with some of its numbers better. Every key of a weapon can have a tier behind it, wherever it goes: on the ground, in a
## hand, over the wire. SSS isn't a better version of anything: rows that say "tier": "sss" are guns of their own, one of a
## kind, with a "desc" that says what's special.
##
## A game's own numbers, or other tiers, go into TIERS of its weapons table: {"s": {"damage": 1.5}}. Shares, not sums: 1.25 is a
## quarter more. A weapon row with "tiers": false is always found as it is.
## Each tier has a letter as well as a colour (Palette "tier_b"...), so nobody has to go by the colour.

const ROWS := {
	"b": {},
	"a": {"damage": 1.1, "reload": 0.85, "spread": 0.85, "ads_spread": 0.85, "kick": 0.9},
	"s": {"damage": 1.2, "reload": 0.7, "spread": 0.7, "ads_spread": 0.7, "kick": 0.8, "mag": 1.25},
	"sss": {},
}


static func rows() -> Dictionary:
	var out := ROWS.duplicate(true)
	for t: String in Registry.weapon_tiers:
		out[t] = (out.get(t, {}) as Dictionary).merged(Registry.weapon_tiers[t], true)
	return out


## "rifle@s" -> "rifle"
static func base(weapon: String) -> String:
	return weapon.get_slice("@", 0)


## "rifle@s" -> "s", and what a row says of itself. "": none.
static func of(weapon: String) -> String:
	return weapon.get_slice("@", 1) if weapon.contains("@") else str(Registry.weapons.get(weapon, {}).get("tier", ""))


## 0 without one, then upwards in the order of the table.
static func rank(weapon: String) -> int:
	return rows().keys().find(of(weapon)) + 1


static func key(id: String, tier: String) -> String:
	return "%s@%s" % [id, tier] if tier != "" and Registry.weapons.get(id, {}).get("tiers", true) == true and not Registry.weapons.get(id, {}).has("tier") else id


static func color(tier: String) -> Color:
	return Palette.of("tier_" + tier) if tier != "" else Color.WHITE


static func letter(tier: String) -> String:
	return tier.to_upper()


## "Lancer Rifle S"
static func title(key_: String) -> String:
	var t := of(key_)
	return Lang.t(str(Registry.weapon(key_).get("name", key_))) + (" " + letter(t) if t != "" else "")


## The row made as good as its tier says. Whole numbers stay whole.
static func better(row: Dictionary, tier: String) -> Dictionary:
	var by: Dictionary = rows().get(tier, {})
	for k: String in by:
		for d: Variant in [row, row.get("projectile", {})]:
			var name := "blast" if k == "damage" and is_same(d, row.get("projectile")) else k
			if d is Dictionary and d.has(name):
				var now: float = float(d[name]) * float(by[k])
				if d[name] is int:
					d[name] = roundi(now)
				else:
					d[name] = now
	row["tier"] = tier
	return row
