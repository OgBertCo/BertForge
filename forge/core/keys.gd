class_name Keys
extends RefCounted
## What every key, mouse button and controller button does (BERT-FORGE §13.5): the actions with their
## standard keys, the player's own choices on top, and the names to show for them.
##
## A game adds actions in the table its manifest calls "settings" (game/defs/settings.gd):
##   ACTIONS {id: {name, group, keys, in}}   new ones, or the engine's with other keys
##   HIDDEN_ACTIONS [id]                     engine actions this game doesn't use: unbound, not listed
## A new action is read like any other: Input.is_action_just_pressed("lamp").
##
## A binding is a short code: "key:W" (the key in that place on a US keyboard, whatever is printed on
## it), "mouse:1", "joy:0" or "jaxis:5+". Tables may write KEY_W for "key:W". Up to two keys or mouse
## buttons and one controller button each. Two actions can only share a key if they are never used in
## the same place ("in": ["arena"], ["hub"], ["mission"]; left out means everywhere).
##
## Text can name the key the player really has: "Press {key:interact}" (Keys.fill); {key:move} is all four.

const GROUPS := [["move", "Moving"], ["fight", "Fighting"], ["ability", "Abilities"], ["flight", "In an Exoframe, or weightless"], ["other", "Everything else"], ["look", "Looking with a stick or keys"]]
const KEY_SLOTS := 2
const PAD_SLOT := 2                        # the third box in a row on the Keys page
const ANY_PAD := -1                        # any controller will do, not only the first one plugged in

const ACTIONS := {
	"move_forward": {"name": "Forward", "group": "move", "keys": [KEY_W, KEY_UP, "jaxis:1-"]},
	"move_back": {"name": "Back", "group": "move", "keys": [KEY_S, KEY_DOWN, "jaxis:1+"]},
	"move_left": {"name": "Left", "group": "move", "keys": [KEY_A, KEY_LEFT, "jaxis:0-"]},
	"move_right": {"name": "Right", "group": "move", "keys": [KEY_D, KEY_RIGHT, "jaxis:0+"]},
	"jump": {"name": "Jump", "group": "move", "keys": [KEY_SPACE, "joy:0"]},
	"crouch": {"name": "Crouch, slide", "group": "move", "keys": [KEY_CTRL, KEY_C, "joy:1"]},
	"sprint": {"name": "Sprint", "group": "move", "keys": [KEY_SHIFT, "joy:7"]},
	"grapple": {"name": "Grapple hook, at anything", "group": "move", "keys": [KEY_X, "mouse:8"], "needs": "free_hooks"},
	"fire": {"name": "Fire", "group": "fight", "keys": ["mouse:1", "jaxis:5+"]},
	"aim": {"name": "Aim, block", "group": "fight", "keys": ["mouse:2", "jaxis:4+"]},
	"reload": {"name": "Reload", "group": "fight", "keys": [KEY_R, "joy:2"]},
	"melee": {"name": "Quick melee", "group": "fight", "keys": [KEY_F, "joy:8"]},
	"weapon_next": {"name": "Next weapon", "group": "fight", "keys": ["mouse:5", "joy:10"]},
	"weapon_prev": {"name": "Previous weapon", "group": "fight", "keys": ["mouse:4", "joy:9"]},
	"pair": {"name": "Left-hand gun", "group": "fight", "keys": [KEY_Q]},
	"ability_1": {"name": "Ability 1", "group": "ability", "keys": [KEY_1, "joy:11"]},
	"ability_2": {"name": "Ability 2", "group": "ability", "keys": [KEY_2, "joy:14"]},
	"ability_3": {"name": "Ability 3", "group": "ability", "keys": [KEY_3, "joy:12"]},
	"ability_4": {"name": "Ability 4", "group": "ability", "keys": [KEY_4, "joy:13"]},
	"ability_5": {"name": "Ability 5", "group": "ability", "keys": [KEY_5]},
	"roll_left": {"name": "Roll to the left", "group": "flight", "keys": [KEY_Q, "joy:9"], "in": ["flight"], "needs": "flyers"},
	"roll_right": {"name": "Roll to the right", "group": "flight", "keys": [KEY_E, "joy:10"], "in": ["flight"], "needs": "flyers"},
	"frame_switch": {"name": "Arms or guns", "group": "flight", "keys": [KEY_F, "joy:2"], "in": ["flight"], "needs": "flyers"},
	"frame_cold": {"name": "Engines off, drift quietly", "group": "flight", "keys": [KEY_Z, "joy:11"], "in": ["flight"], "needs": "flyers"},
	"frame_level": {"name": "Turn the right way up", "group": "flight", "keys": [KEY_R, "joy:8"], "in": ["flight"], "needs": "flyers"},
	"frame_out": {"name": "Climb out", "group": "flight", "keys": [KEY_X, "joy:3"], "in": ["flight"], "needs": "flyers"},
	"interact": {"name": "Use, talk, open", "group": "other", "keys": [KEY_E, "joy:3"]},
	"throw": {"name": "Throw a pebble, to be heard", "group": "other", "keys": [KEY_H], "in": ["mission"]},
	"drop": {"name": "Put down what's in your hand", "group": "other", "keys": [KEY_G], "in": ["arena"]},
	"command": {"name": "Companions: go there (hold: come back)", "group": "other", "keys": [KEY_G], "in": ["mission"], "needs": "companions"},
	"toggle_view": {"name": "First / third person", "group": "other", "keys": [KEY_V]},
	"swap_shoulder": {"name": "Swap shoulder", "group": "other", "keys": [KEY_B]},
	"bearings": {"name": "Get your bearings", "group": "other", "keys": [KEY_T, "joy:4"], "in": ["mission"]},
	"map": {"name": "Map", "group": "other", "keys": [KEY_M], "in": ["mission", "arena"]},
	"quest_log": {"name": "Quest log", "group": "other", "keys": [KEY_J], "in": ["mission", "hub"]},
	"inventory": {"name": "Inventory", "group": "other", "keys": [KEY_I, "joy:4"], "in": ["hub"]},
	"scoreboard": {"name": "Scoreboard", "group": "other", "keys": [KEY_TAB, "joy:4"], "in": ["arena"]},
	"pause": {"name": "Menu", "group": "other", "keys": [KEY_ESCAPE, "joy:6"]},
	"look_left": {"name": "Look left", "group": "look", "keys": ["jaxis:2-"]},
	"look_right": {"name": "Look right", "group": "look", "keys": ["jaxis:2+"]},
	"look_up": {"name": "Look up", "group": "look", "keys": ["jaxis:3-"]},
	"look_down": {"name": "Look down", "group": "look", "keys": ["jaxis:3+"]},
}
## What a pilot uses as well, by the same keys: the ones "in": ["flight"] can't be on any of these.
const FLYING := ["move_forward", "move_back", "move_left", "move_right", "jump", "crouch", "sprint", "fire", "aim", "toggle_view",
	"bearings", "map", "pause", "look_left", "look_right", "look_up", "look_down"]
const MOVES := ["move_forward", "move_left", "move_back", "move_right"]
const STICKS := ["move_forward", "move_back", "move_left", "move_right", "look_left", "look_right", "look_up", "look_down"]

## Always opens the menu and can't be given away, so there is always a way back to this page.
const MENU_KEY := "key:Escape"
const RESERVED := {MENU_KEY: "Esc always opens the menu.", "key:F3": "", "key:F5": "", "key:F7": "", "key:F8": "", "key:F12": ""}

const SIGNS := {"BracketLeft": "[", "BracketRight": "]", "Semicolon": ";", "Apostrophe": "'", "Comma": ",", "Period": ".",
	"Slash": "/", "BackSlash": "\\", "Minus": "-", "Equal": "=", "QuoteLeft": "`", "Asterisk": "*", "Plus": "+", "Escape": "Esc",
	"PageUp": "Page Up", "PageDown": "Page Down", "CapsLock": "Caps Lock", "Kp Add": "Num +", "Kp Subtract": "Num -",
	"Kp Multiply": "Num *", "Kp Divide": "Num /", "Kp Period": "Num .", "Kp Enter": "Num Enter"}
const MOUSE := {1: "Left mouse", 2: "Right mouse", 3: "Middle mouse", 4: "Wheel up", 5: "Wheel down", 6: "Wheel left", 7: "Wheel right", 8: "Mouse 4", 9: "Mouse 5"}
const PAD := {
	"xbox": {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 5: "Guide", 6: "Menu", 7: "LS", 8: "RS", 9: "LB", 10: "RB", "4": "LT", "5": "RT"},
	"playstation": {0: "Cross", 1: "Circle", 2: "Square", 3: "Triangle", 4: "Create", 5: "PS", 6: "Options", 7: "L3", 8: "R3", 9: "L1", 10: "R1", "4": "L2", "5": "R2"},
	"nintendo": {0: "B", 1: "A", 2: "Y", 3: "X", 4: "-", 5: "Home", 6: "+", 7: "LS", 8: "RS", 9: "L", 10: "R", "4": "ZL", "5": "ZR"},
}
const DPAD := {11: "D-pad up", 12: "D-pad down", 13: "D-pad left", 14: "D-pad right"}
const SHORT := {"Left mouse": "LMB", "Right mouse": "RMB", "Middle mouse": "MMB", "Wheel up": "Wh up", "Wheel down": "Wh dn", "Mouse 4": "M4", "Mouse 5": "M5",
	"D-pad up": "▲", "D-pad down": "▼", "D-pad left": "◀", "D-pad right": "▶", "Page Up": "PgUp", "Page Down": "PgDn", "Caps Lock": "Caps", "Backspace": "Bksp"}

static var using_pad := false              # was the last thing touched a controller? Prompts follow it
static var brand := "xbox"
static var pad := 0                        # the controller they're holding

static var _table := {}                    # id -> row, with codes in "keys"
static var _binds := {}                    # id -> [codes]
static var _token: RegEx


# ------------------------------------------------------------------ the table

## Every action of this game, in order.
static func actions() -> Dictionary:
	if _table.is_empty():
		var g: Dictionary = Registry.settings_table
		var rows := ACTIONS.duplicate(true)
		var extra: Dictionary = g.get("ACTIONS", {})
		for id: String in extra:
			rows[id] = (rows.get(id, {}) as Dictionary).merged(extra[id], true)
		for id: String in g.get("HIDDEN_ACTIONS", []):
			if rows.has(id):
				rows[id]["keys"] = []
				rows[id]["hidden"] = true
		for id: String in rows:
			# nothing in this game that would listen to it
			if rows[id].has("needs") and (Registry.get(str(rows[id].needs)) as Dictionary).is_empty():
				rows[id]["keys"] = []
				rows[id]["hidden"] = true
			var list := []
			for k: Variant in rows[id].get("keys", []):
				var c := _code(k)
				if event_for(c) == null:
					push_warning("Keys: '%s' has a key nobody can press: %s" % [id, k])
				else:
					list.append(c)
			rows[id]["keys"] = list.filter(func(c: String) -> bool: return not is_pad(c)) + list.filter(is_pad)
		_table = rows
	return _table


static func _code(k: Variant) -> String:
	return "key:" + OS.get_keycode_string(k) if k is int else str(k)


## Puts every action on the input map with its standard keys. Game calls it once, then load_from().
static func setup() -> void:
	_table = {}
	_binds = {}
	for id: String in actions():
		_binds[id] = (_table[id]["keys"] as Array).duplicate()
		_apply(id)


static func _apply(id: String) -> void:
	if InputMap.has_action(id):
		if Input.is_action_pressed(id):
			Input.action_release(id)
		InputMap.action_erase_events(id)
	else:
		InputMap.add_action(id, 0.25)
	for c: String in _binds[id]:
		InputMap.action_add_event(id, event_for(c))


## How far the sticks have to move (the "pad_deadzone" setting).
static func set_deadzone(v: float) -> void:
	for id: String in STICKS:
		if InputMap.has_action(id):
			InputMap.action_set_deadzone(id, v)


# ------------------------------------------------------------------ codes

static func is_pad(code: String) -> bool:
	return code.begins_with("j")


## null for a code that means nothing.
static func event_for(code: String) -> InputEvent:
	var at := code.find(":")
	if at < 0:
		return null
	var v := code.substr(at + 1)
	match code.substr(0, at):
		"key":
			var k := OS.find_keycode_from_string(v)
			if k == KEY_NONE:
				return null
			var e := InputEventKey.new()
			e.physical_keycode = k
			return e
		"mouse":
			if not v.is_valid_int() or not MOUSE.has(int(v)):
				return null
			var e := InputEventMouseButton.new()
			e.button_index = int(v) as MouseButton
			return e
		"joy":
			if not v.is_valid_int() or int(v) < 0 or int(v) >= JOY_BUTTON_SDL_MAX:
				return null
			var e := InputEventJoypadButton.new()
			e.button_index = int(v) as JoyButton
			e.device = ANY_PAD
			return e
		"jaxis":
			var n := v.left(-1)
			if not (v.ends_with("+") or v.ends_with("-")) or not n.is_valid_int() or int(n) < 0 or int(n) >= JOY_AXIS_SDL_MAX:
				return null
			var e := InputEventJoypadMotion.new()
			e.axis = int(n) as JoyAxis
			e.device = ANY_PAD
			e.axis_value = 1.0 if v.ends_with("+") else -1.0
			return e
	return null


## Presses something, or lets it go, as the hardware would: for Input.parse_input_event (tests, --press).
static func press_event(code: String, down: bool) -> InputEvent:
	var e := event_for(code)
	if e is InputEventJoypadMotion:
		(e as InputEventJoypadMotion).axis_value *= 1.0 if down else 0.0
	else:
		e.set("pressed", down)
	if e is InputEventKey:
		(e as InputEventKey).keycode = (e as InputEventKey).physical_keycode      # Godot's own menu actions go by this one
	elif is_pad(code):
		e.device = 0
	return e


## The code of something just pressed, "" for anything else (releases, repeats, a stick barely moved).
static func code_of(e: InputEvent) -> String:
	if e is InputEventKey:
		var k := e as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode != KEY_NONE:
			return "key:" + OS.get_keycode_string(k.physical_keycode)
	elif e is InputEventMouseButton and e.is_pressed():
		return "mouse:%d" % (e as InputEventMouseButton).button_index
	elif e is InputEventJoypadButton and e.is_pressed():
		return "joy:%d" % (e as InputEventJoypadButton).button_index
	elif e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.6:
		var m := e as InputEventJoypadMotion
		return "jaxis:%d%s" % [m.axis, "+" if m.axis_value > 0.0 else "-"]
	return ""


# ------------------------------------------------------------------ the player's choices

static func codes(id: String) -> Array:
	return _binds.get(id, [])


## What's in a box on the Keys page: 0 and 1 are keys or mouse buttons, 2 is the controller.
static func in_slot(id: String, slot: int) -> String:
	var list := _column(id, slot == PAD_SLOT)
	var i := 0 if slot == PAD_SLOT else slot
	return list[i] if i < list.size() else ""


static func _column(id: String, on_pad: bool) -> Array:
	return codes(id).filter(func(c: String) -> bool: return is_pad(c) == on_pad)


static func is_fixed(id: String, slot: int) -> bool:
	return in_slot(id, slot) == MENU_KEY


## Why a key can't be used, "" if it can.
static func refusal(code: String) -> String:
	if event_for(code) == null:
		return "That can't be used."
	if RESERVED.has(code):
		return str(RESERVED[code]) + "." if RESERVED[code] != "" else "%s is one of the engine's own keys." % code_label(code)
	return ""


## Actions that already use a key and would get in the way of `id`.
static func clashes(id: String, code: String) -> Array:
	return _binds.keys().filter(func(o: String) -> bool: return o != id and (_binds[o] as Array).has(code) and _meet(id, o))


static func _meet(a: String, b: String) -> bool:
	var pa: Array = actions()[a].get("in", [])
	var pb: Array = actions()[b].get("in", [])
	if pa.has("flight") != pb.has("flight"):             # most of what's done on foot isn't done up there
		return FLYING.has(a if pb.has("flight") else b)
	return pa.is_empty() or pb.is_empty() or pa.any(func(p: String) -> bool: return pb.has(p))


## Puts a key in a box. Whatever used it before loses it: returns those actions. Check refusal() first.
static func bind(id: String, slot: int, code: String) -> Array:
	if refusal(code) != "" or is_pad(code) != (slot == PAD_SLOT) or is_fixed(id, slot):
		return []
	var lost := clashes(id, code)
	for o: String in lost:
		(_binds[o] as Array).erase(code)
		_apply(o)
	var mine := _column(id, false)
	var on_pad := _column(id, true)
	var list := on_pad if slot == PAD_SLOT else mine
	var i := 0 if slot == PAD_SLOT else slot
	var was: String = list[i] if i < list.size() else ""
	if list.has(code) and was != code:          # it was in the other box: they swap
		list[list.find(code)] = was
	if i < list.size():
		list[i] = code
	else:
		list.append(code)
	_binds[id] = _tidy(mine) + _tidy(on_pad)
	_apply(id)
	return lost


static func _tidy(list: Array) -> Array:
	var out := []
	for c: String in list:
		if c != "" and not out.has(c):
			out.append(c)
	return out


static func clear(id: String, slot: int) -> void:
	if not is_fixed(id, slot):
		(_binds[id] as Array).erase(in_slot(id, slot))
		_apply(id)


static func is_changed(id: String) -> bool:
	return codes(id) != actions()[id]["keys"]


## Back to the standard keys for one action. Returns the actions that lose a key by it.
static func restore(id: String) -> Array:
	var lost := []
	for c: String in actions()[id]["keys"]:
		for o: String in clashes(id, c):
			(_binds[o] as Array).erase(c)
			_apply(o)
			if not lost.has(o):
				lost.append(o)
	_binds[id] = (actions()[id]["keys"] as Array).duplicate()
	_apply(id)
	return lost


static func restore_all() -> void:
	for id: String in actions():
		_binds[id] = (actions()[id]["keys"] as Array).duplicate()
		_apply(id)


# ------------------------------------------------------------------ the settings file

## Only what the player changed is written, so new standard keys in an update still arrive.
static func save_to(cf: ConfigFile) -> void:
	for id: String in _binds:
		if is_changed(id):
			cf.set_value("keys", id, codes(id))


static func load_from(cf: ConfigFile) -> void:
	restore_all()
	if not cf.has_section("keys"):
		return
	var mine := []
	for id in cf.get_section_keys("keys"):
		var saved: Variant = cf.get_value("keys", id)
		if not actions().has(id) or actions()[id].get("hidden", false) == true or not saved is Array:
			continue
		var list := []
		var room := {false: KEY_SLOTS, true: 1}
		for c: Variant in saved:
			if c is String and event_for(c) != null and (not RESERVED.has(c) or (id == "pause" and c == MENU_KEY)) and int(room[is_pad(c)]) > 0:
				list.append(c)
				room[is_pad(c)] -= 1
		if id == "pause" and not list.has(MENU_KEY):
			list.push_front(MENU_KEY)
		_binds[id] = _tidy(list)
		mine.append(id)
	# an action that's new, or whose standard key changed, doesn't take a key the player gave to another
	for id: String in _binds:
		if not mine.has(id):
			_binds[id] = (_binds[id] as Array).filter(func(c: String) -> bool:
				return not mine.any(func(o: String) -> bool: return (_binds[o] as Array).has(c) and _meet(id, o)))
	for id: String in _binds:
		_apply(id)


# ------------------------------------------------------------------ names

## The name of the key the player has for an action, on what they are playing with now: "E", "Space",
## "Left mouse", "RB". An action without one there gives its other one.
static func label(id: String) -> String:
	for on_pad: bool in [using_pad, not using_pad]:
		var list := _column(id, on_pad)
		if not list.is_empty():
			return code_label(list[0])
	return Lang.t("no key")


## The same, for tight corners: "LMB".
static func short(id: String) -> String:
	for on_pad: bool in [using_pad, not using_pad]:
		var list := _column(id, on_pad)
		if not list.is_empty():
			var l := _printed(list[0])
			return Lang.c("key, short", SHORT[l]) if SHORT.has(l) else code_label(list[0])
	return ""


static func code_label(code: String) -> String:
	var l := _printed(code)
	return Lang.c("key", l) if l.length() > 1 else l


## In English, as it says in the tables above.
static func _printed(code: String) -> String:
	var e := event_for(code)
	if e is InputEventKey:
		var k := (e as InputEventKey).physical_keycode
		if DisplayServer.get_name() != "headless":
			var printed := DisplayServer.keyboard_get_label_from_physical(k)      # what's on this keyboard's key
			if printed != KEY_NONE and k < KEY_SPECIAL:
				k = printed
		var s := OS.get_keycode_string(k)
		return SIGNS.get(s, s.replace("Kp ", "Num "))
	if e is InputEventMouseButton:
		return MOUSE[int((e as InputEventMouseButton).button_index)]
	var names: Dictionary = PAD[brand]
	if e is InputEventJoypadButton:
		var b := int((e as InputEventJoypadButton).button_index)
		return names.get(b, DPAD.get(b, Lang.t("Button %d", b)))
	if e is InputEventJoypadMotion:
		var m := e as InputEventJoypadMotion
		if names.has(str(m.axis)):
			return names[str(m.axis)]
		var dir := ("right" if m.axis_value > 0.0 else "left") if m.axis % 2 == 0 else ("down" if m.axis_value > 0.0 else "up")
		return "%s stick %s" % ["L" if m.axis < 2 else "R", dir]
	return ""


## "WASD", or what the player has instead.
static func move_label() -> String:
	var l := MOVES.map(func(id: String) -> String: return label(id))
	if MOVES.all(func(id: String) -> bool: return not _column(id, using_pad).is_empty() and str(_column(id, using_pad)[0]) in ["jaxis:0-", "jaxis:0+", "jaxis:1-", "jaxis:1+"]):
		return Lang.c("key", "Left stick")
	return ("" if l.all(func(s: String) -> bool: return s.length() == 1) else " ").join(PackedStringArray(l))


## "[E] Open the locker"
static func prompt(id: String, what: String) -> String:
	return "[%s] %s" % [label(id), Lang.t(what)] if what != "" else ""


## The text in the player's language, with the player's keys in it: "Hold {key:jump}" -> "Hold Space".
static func fill(text: String) -> String:
	text = Lang.t(text)
	if not text.contains("{key:"):
		return text
	if _token == null:
		_token = RegEx.create_from_string("\\{key:(\\w+)\\}")
	var out := text
	for m in _token.search_all(text):
		var id := m.get_string(1)
		if id == "move":
			out = out.replace(m.get_string(), move_label())
		elif _binds.has(id):
			out = out.replace(m.get_string(), label(id))
	return out


## Keeps track of what the player has in their hands. Game passes every event through here.
static func notice(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5):
		if not using_pad:
			brand = _brand(Input.get_joy_name(e.device))
		using_pad = true
		pad = e.device
	elif e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length() > 3.0):
		using_pad = false


static func _brand(joy: String) -> String:
	var n := joy.to_lower()
	for w in ["playstation", "dualshock", "dualsense", "sony", "ps3", "ps4", "ps5"]:
		if n.contains(w):
			return "playstation"
	for w in ["nintendo", "switch", "joy-con", "joycon"]:
		if n.contains(w):
			return "nintendo"
	return "xbox"
