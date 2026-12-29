class_name Palette
extends RefCounted
## What colours mean, in one place, and other ones for players who can't tell some of them apart (BERT-FORGE §13.13).
## Code asks for a role, never for a colour: Palette.of("foe"). UiKit.OK, Door.LOCK_COLORS and the like ask here too.
##
## A game's own colours go into the manifest's COLORS, for everybody or for one kind of eyes:
##   const COLORS := {"standard": {"goal": "#ff9d00"}, "red_green": {"goal": "#ffd000"}}
##
## Colour is never the only sign of anything: keycards, wires and teams have an Emblem, and on the map friends are round and
## enemies are triangles. TOGETHER lists what is seen side by side; palette_test looks at it through the eyes the colours are for.

## The setting "color_vision" -> whose eyes it's for.
const EYES := {"standard": ["all"], "red_green": ["deutan", "protan"], "blue_yellow": ["tritan"]}

const STANDARD := {
	"accent": "#3de0ff", "accent2": "#ff4fa3", "gold": "#ffc94a", "good": "#5af08a", "danger": "#ff4a5a", "warn": "#ffae3d",      # menus and messages
	"you": "#3de0ff", "goal": "#ffc94a", "goal_extra": "#c8b8ff", "friend": "#66ff80", "foe": "#ff4d4d", "foe_search": "#ffcc4d", "foe_calm": "#e6ddd4",
	"door": "#c79452", "stairs": "#76765c", "ladder": "#a8e06b", "lift": "#a885f2", "switch": "#ffb84d", "rope": "#ffdb59",          # places on the map
	"ring": "#b45cff", "route": "#ff8a70",
	"key_red": "#e63333", "key_blue": "#4073f2", "key_gold": "#f2bf33",
	"team_red": "#ff5959", "team_blue": "#5999ff",
	"hp": "#ff4a5a", "armor": "#5999ff", "hurt": "#ff2626", "laser": "#ff1a1a", "hit_head": "#ffd933", "hit_kill": "#ff3333",
	"calm": "#7fe0a0", "wary": "#ffc94a", "found": "#ff4636",                                                                # a camera, and what it thinks
	"here": "#80ffbf", "away": "#ffb859",                                                                                # is the elevator here?
	"tier_b": "#5aa8ff", "tier_a": "#c46bff", "tier_s": "#ffb02e", "tier_sss": "#ff4f7a",                                      # how good a find is (there's a letter as well)
}

## What's different for each. Red and green are what's hard to tell apart for one man in twelve; blue and orange never are.
const OTHER := {
	"red_green": {
		"good": "#4aa8ff", "danger": "#ff6a1f", "warn": "#ffe04a", "gold": "#ffd84a",
		"you": "#ffffff", "goal": "#ffe04a", "goal_extra": "#a88a28", "friend": "#4aa8ff", "foe": "#ff7d2a", "foe_search": "#ffb454", "foe_calm": "#707070",
		"ladder": "#7fd4ff", "stairs": "#6f7488", "lift": "#5a78ff",
		"key_red": "#d9400f", "key_blue": "#3f7bff", "key_gold": "#ffe04a",
		"team_red": "#ff7a2e", "team_blue": "#4a90ff",
		"hp": "#ff6a1f", "hurt": "#ff6a1f", "laser": "#ff5a1a", "hit_head": "#ffe04a", "hit_kill": "#ff6a1f",
		"calm": "#5ab4ff", "wary": "#ffe04a", "found": "#ff5a1a", "here": "#5ac8ff", "away": "#ffb03a",
		"tier_b": "#3f7bff", "tier_a": "#c9d4ff", "tier_s": "#ffd21a", "tier_sss": "#ff6a1f",
	},
	"blue_yellow": {
		"you": "#f4f8ff", "goal": "#ff9d3a", "goal_extra": "#b06030", "friend": "#22d07a", "foe_search": "#ffb0a0", "foe_calm": "#808080",
		"door": "#d8a878", "lift": "#e0407a", "stairs": "#5f7076", "ladder": "#6fe8c8",
		"warn": "#ffb06a", "wary": "#ffc0a0", "ring": "#c04cff", "route": "#ffb39a",
		"tier_b": "#4fb4d8", "tier_a": "#7d5ac8", "tier_s": "#ffd8a8", "tier_sss": "#ff3355",
	},
}

## Seen side by side, so they must look different.
const TOGETHER := {
	"messages": ["good", "danger", "warn"],
	"the map: people": ["you", "friend", "foe", "foe_calm"],
	"the map: goals": ["you", "friend", "goal", "goal_extra"],
	"the map: places": ["door", "ladder", "lift", "stairs"],
	"keycards": ["key_red", "key_blue", "key_gold"],
	"teams": ["team_red", "team_blue"],
	"a camera": ["calm", "wary", "found"],
	"an elevator": ["here", "away"],
	"the crosshair": ["hit_head", "hit_kill"],
	"bars": ["hp", "armor"],
	"the ring": ["ring", "route"],
	"what is found": ["tier_b", "tier_a", "tier_s", "tier_sss"],
}
const ENOUGH := 15.0            # apart() of two that are easy to tell from each other at a glance

static var which := "standard"
static var _now := {}


static func of(role: String) -> Color:
	if _now.is_empty():
		use(which)
	return _now.get(role, Color.WHITE)


## Switches to the colours of a setting. Game.colors_changed says so to whoever has painted something already.
static func use(kind: String) -> void:
	which = kind if EYES.has(kind) else "standard"
	_now = table(which)


static func table(kind: String) -> Dictionary:
	var out := {}
	for rows: Dictionary in [STANDARD, Registry.colors.get("standard", {}), OTHER.get(kind, {}), Registry.colors.get(kind, {}) if kind != "standard" else {}]:
		for role: String in rows:
			out[role] = Color(str(rows[role]))
	return out


static func keys() -> Dictionary:
	return {"red": of("key_red"), "blue": of("key_blue"), "gold": of("key_gold")}


static func teams() -> Array:
	return [of("team_red"), of("team_blue")]


# ------------------------------------------------------------------ other people's eyes

## How a colour looks to somebody without one kind of cone: "protan" (red), "deutan" (green), "tritan" (blue). In linear light, after
## Machado, Oliveira and Fernandes, "A Physiologically-based Model for Simulation of Color Vision Deficiency" (2009).
const MISSING := {
	"protan": [0.152286, 1.052583, -0.204868, 0.114503, 0.786281, 0.099216, -0.003882, -0.048116, 1.051998],
	"deutan": [0.367322, 0.860646, -0.227968, 0.280085, 0.672501, 0.047413, -0.011820, 0.042940, 0.968881],
	"tritan": [1.255528, -0.076749, -0.178779, -0.078411, 0.930809, 0.147602, 0.004733, 0.691367, 0.303900],
}


static func seen_by(c: Color, eyes: String) -> Color:
	if not MISSING.has(eyes):
		return c
	var m: Array = MISSING[eyes]
	var l := c.srgb_to_linear()
	return Color(clampf(m[0] * l.r + m[1] * l.g + m[2] * l.b, 0.0, 1.0), clampf(m[3] * l.r + m[4] * l.g + m[5] * l.b, 0.0, 1.0),
		clampf(m[6] * l.r + m[7] * l.g + m[8] * l.b, 0.0, 1.0), c.a).linear_to_srgb()


## How different two colours look (the distance in OKLab, black to white is 100). Under 5 nobody would notice.
static func apart(a: Color, b: Color, eyes := "all") -> float:
	return _lab(seen_by(a, eyes)).distance_to(_lab(seen_by(b, eyes))) * 100.0


static func _lab(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	var x := pow(0.4122214708 * l.r + 0.5363325363 * l.g + 0.0514459929 * l.b, 1.0 / 3.0)
	var y := pow(0.2119034982 * l.r + 0.6806995451 * l.g + 0.1073969566 * l.b, 1.0 / 3.0)
	var z := pow(0.0883024619 * l.r + 0.2817188376 * l.g + 0.6299787005 * l.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * x + 0.7936177850 * y - 0.0040720468 * z, 1.9779984951 * x - 2.4285922050 * y + 0.4505937099 * z,
		0.0259040371 * x + 0.7827717662 * y - 0.8086757660 * z)


## Pairs from TOGETHER that are too much alike for the eyes a setting is for: [place, role, role, eyes, how far apart].
static func too_alike(kind: String) -> Array:
	var out := []
	var t := table(kind)
	for place: String in TOGETHER:
		var roles: Array = TOGETHER[place]
		for i in roles.size():
			for j in range(i + 1, roles.size()):
				for eyes: String in EYES[kind]:
					var d := apart(t[roles[i]], t[roles[j]], eyes)
					if d < ENOUGH:
						out.append([place, roles[i], roles[j], eyes, d])
	return out
