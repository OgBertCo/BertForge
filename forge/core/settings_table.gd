class_name SettingsTable
extends RefCounted
## Every setting the player can change, as rows (BERT-FORGE §13.4). The settings screen is built from
## them, Game.settings holds the values, and `Game.set_setting(id, value)` changes one.
##
## A game adds its own in the table its manifest calls "settings" (game/defs/settings.gd):
##   SETTINGS {id: row}   more rows, on these pages or on its own (PAGES [[id, name]])
##   DEFAULTS {id: value} other starting values for the engine's rows
##   HIDDEN   [id]        engine rows this game doesn't offer: they stay at their default
##   DIFFICULTIES         its own levels of difficulty (Difficulty)
##
## Row: page, name, kind, default, hint (shown under the page), needs (left out unless the game has it)
##   kind "toggle"   true / false
##        "slider"   min, max, step, show: "%" (of 1.0), "x" (of 1.0), "ratio" (of the default), or a unit
##        "choice"   options [[value, text, hint?], ...]
##        "volume"   decibels, shown as 0 to 100 %

const PAGES := [["game", "Game"], ["difficulty", "Difficulty"], ["controls", "Controls"], ["keys", "Keys"], ["display", "Display"], ["sound", "Sound"]]
const SILENT := -80.0

const ROWS := {
	# ---------------------------------------------------------------- game
	"language": {"page": "game", "name": "Language", "kind": "choice", "default": "auto", "options": [], "needs": "languages",
		"hint": "Changes at once. Names of keys follow it too."},
	"camera_mode": {"page": "game", "name": "Camera", "kind": "choice", "default": "toggle", "needs": "camera",
		"options": [["fp", "First person"], ["tp", "Third person"], ["toggle", "Both ({key:toggle_view})"]],
		"hint": "Where you see the action from. Some levels and characters have a camera of their own."},
	"fov": {"page": "game", "name": "Field of view", "kind": "slider", "default": 82.0, "min": 60.0, "max": 110.0, "step": 1.0, "show": "°",
		"hint": "How wide you see. Higher feels faster, and can help with motion sickness."},
	"reflex": {"page": "game", "name": "Reflex Time", "kind": "toggle", "default": true, "needs": "reflex",
		"hint": "Slows the world when you aim on the move. Single-player missions only."},
	"blood": {"page": "game", "name": "Blood", "kind": "toggle", "default": true, "needs": "blood",
		"hint": "Off: hits puff grey dust, and nothing is left behind."},
	"shake": {"page": "game", "name": "Screen shake", "kind": "slider", "default": 1.0, "min": 0.0, "max": 1.0, "step": 0.05, "show": "%",
		"hint": "How much explosions and hits rock the camera."},
	"bob": {"page": "game", "name": "View bob", "kind": "slider", "default": 1.0, "min": 0.0, "max": 1.0, "step": 0.05, "show": "%",
		"hint": "How much the view and your hands sway as you run."},
	"tipsy_view": {"page": "game", "name": "Drunken view", "kind": "slider", "default": 1.0, "min": 0.0, "max": 1.0, "step": 0.05, "show": "%", "needs": "drinks",
		"hint": "How much the picture swims and doubles after a few drinks. At 0 only its colours change."},
	"crosshair": {"page": "game", "name": "Crosshair", "kind": "choice", "default": "#ffffff",
		"options": [["#ffffff", "White"], ["#5af08a", "Green"], ["#3de0ff", "Cyan"], ["#ffe14a", "Yellow"], ["#ff6ad5", "Pink"]],
		"hint": "The colour of the crosshair."},
	"color_vision": {"page": "game", "name": "Colours", "kind": "choice", "default": "standard",
		"options": [["standard", "Standard"], ["red_green", "For red-green colour blindness"], ["blue_yellow", "For blue-yellow colour blindness"]],
		"hint": "Friends, enemies, goals, keycards, teams and warnings in colours that are easy to tell apart. They all have a sign of their own too, whatever you choose."},
	"hud_scale": {"page": "game", "name": "HUD size", "kind": "slider", "default": 1.0, "min": 0.7, "max": 1.4, "step": 0.05, "show": "%",
		"hint": "Health, ammo, abilities, objectives and the map."},
	"text_scale": {"page": "game", "name": "Subtitle size", "kind": "slider", "default": 1.0, "min": 0.8, "max": 1.6, "step": 0.1, "show": "%",
		"hint": "Radio lines and the words spoken in cutscenes."},
	"guide": {"page": "game", "name": "Directions", "kind": "choice", "default": "hints",
		"options": [["off", "None"], ["hints", "Hints ({key:bearings})"], ["markers", "Markers"]],
		"hint": "Hints: {key:bearings} tells you which way and roughly how far, never the route. Markers always show the exact place."},
	"guide_stuck": {"page": "game", "name": "Show me the way when I'm stuck", "kind": "choice", "default": 5,
		"options": [[0, "Never"], [3, "After 3 minutes"], [5, "After 5 minutes"], [10, "After 10 minutes"]],
		"hint": "No closer to any objective for that long, and a yellow ring shows roughly where to go next. Fights don't count."},
	"minimap": {"page": "game", "name": "Minimap", "kind": "choice", "default": "seen",
		"options": [["off", "Off"], ["seen", "What I've seen"], ["whole", "The whole floor"]],
		"hint": "The small map in the corner. {key:map} opens the big one."},
	"map_enemies": {"page": "game", "name": "Enemies on the map", "kind": "choice", "default": "seen",
		"options": [["off", "Never"], ["seen", "While I know of them"], ["all", "Always"]],
		"hint": "While you know of them: for a few seconds after you last saw them. In a battle royale \"Always\" is no more than that."},
	"stealth_marks": {"page": "game", "name": "Who is noticing you", "kind": "choice", "default": "all",
		"options": [["all", "Arcs and signs"], ["arcs", "Arcs only"], ["off", "Off"]],
		"hint": "An arc round the crosshair towards whoever is about to find you out, and a ? or ! over their heads."},
	"map_turns": {"page": "game", "name": "Minimap turns with you", "kind": "toggle", "default": false, "hint": "Off: north is always up."},
	"hints": {"page": "game", "name": "Tutorial prompts", "kind": "toggle", "default": true,
		"hint": "What to press, the first time it matters. Off and on again shows them all once more."},
	"autosave": {"page": "game", "name": "Save the story for me", "kind": "toggle", "default": true, "needs": "story",
		"hint": "When you come back from a mission and when you leave. Off: only when you save it yourself."},
	"flashes": {"page": "game", "name": "Lightning flashes", "kind": "toggle", "default": true,
		"hint": "Off: a thunderstorm never lights up the sky. For eyes that can't take flashing."},
	"show_fps": {"page": "game", "name": "Show frame rate", "kind": "toggle", "default": false, "hint": "In the top left corner (F3)."},
	# ---------------------------------------------------------------- difficulty (Difficulty)
	"difficulty": {"page": "difficulty", "name": "Level", "kind": "choice", "default": "normal", "options": [],
		"hint": "For missions. Arena bots have a skill of their own. Change it whenever you like, in the middle of a mission too."},
	"foe_damage": {"page": "difficulty", "name": "Damage you take", "kind": "slider", "default": 1.0, "min": 0.1, "max": 3.0, "step": 0.05, "show": "%",
		"hint": "How much an enemy's hits hurt you and whoever is with you."},
	"foe_hp": {"page": "difficulty", "name": "Enemies' health", "kind": "slider", "default": 1.0, "min": 0.3, "max": 3.0, "step": 0.05, "show": "%"},
	"foe_aim": {"page": "difficulty", "name": "Enemies' aim", "kind": "slider", "default": 1.0, "min": 0.2, "max": 2.0, "step": 0.05, "show": "%",
		"hint": "How often they hit what they shoot at."},
	"foe_react": {"page": "difficulty", "name": "Time they take to react", "kind": "slider", "default": 1.0, "min": 0.3, "max": 3.0, "step": 0.05, "show": "%",
		"hint": "From seeing you to the first shot. More is easier."},
	"foe_notice": {"page": "difficulty", "name": "Time they take to notice you", "kind": "slider", "default": 1.0, "min": 0.3, "max": 3.0, "step": 0.05, "show": "%",
		"hint": "When you creep, and in missions where sneaking counts. More is easier."},
	"wave_size": {"page": "difficulty", "name": "Size of waves", "kind": "slider", "default": 1.0, "min": 0.5, "max": 3.0, "step": 0.05, "show": "%",
		"hint": "How many come when a mission sends for more. Whoever stands in the level already stays the same."},
	"survival": {"page": "difficulty", "name": "Cold, hunger and thirst", "kind": "choice", "default": "normal", "needs": "survival",
		"options": [["off", "Off"], ["gentle", "Gentle"], ["normal", "Normal"], ["hard", "Hard"]],
		"hint": "In levels that have them. Gentle: slower to come, and they never cost health."},
	"ammo_found": {"page": "difficulty", "name": "Ammunition you find", "kind": "slider", "default": 1.0, "min": 0.3, "max": 3.0, "step": 0.05, "show": "%"},
	# ---------------------------------------------------------------- controls
	"mouse_sens": {"page": "controls", "name": "Mouse speed", "kind": "slider", "default": 0.0022, "min": 0.0003, "max": 0.0066, "step": 0.0001, "show": "ratio",
		"hint": "How far the view turns when you move the mouse."},
	"aim_sens": {"page": "controls", "name": "Speed while aiming", "kind": "slider", "default": 1.0, "min": 0.2, "max": 1.5, "step": 0.05, "show": "x",
		"hint": "Mouse and stick, while you aim down the sights."},
	"flight_sens": {"page": "controls", "name": "Speed while flying", "kind": "slider", "default": 1.0, "min": 0.2, "max": 2.0, "step": 0.05, "show": "x", "needs": "flyers",
		"hint": "How fast an Exoframe turns with the mouse or the stick, compared with looking on foot."},
	"flight_brake": {"page": "controls", "name": "Brake by itself in space", "kind": "toggle", "default": false, "needs": "flyers",
		"hint": "Off: let go and you drift on, until you push the other way. On: the jets stop you as soon as you let go."},
	"frame_level": {"page": "controls", "name": "Turn upright by itself in space", "kind": "toggle", "default": true, "needs": "flyers",
		"hint": "An Exoframe, or you in your suit, comes back the right way up, slowly, unless you've rolled right over."},
	"invert_y": {"page": "controls", "name": "Invert up and down", "kind": "toggle", "default": false, "hint": "Mouse and stick."},
	"aim_mode": {"page": "controls", "name": "Aim", "kind": "choice", "default": "hold", "options": [["hold", "Hold"], ["toggle", "Press once"]],
		"hint": "Press once to aim and once more to stop, or hold it. Blocking with a blade is always held."},
	"crouch_mode": {"page": "controls", "name": "Crouch", "kind": "choice", "default": "hold", "options": [["hold", "Hold"], ["toggle", "Press once"]],
		"hint": "With \"Press once\", jumping or sprinting stands you up again."},
	"sprint_mode": {"page": "controls", "name": "Sprint", "kind": "choice", "default": "tap", "options": [["tap", "Press once"], ["hold", "Hold"]],
		"hint": "Press once to sprint until you stop, or hold it."},
	"pad_look": {"page": "controls", "name": "Stick speed", "kind": "slider", "default": 1.0, "min": 0.3, "max": 2.5, "step": 0.05, "show": "x",
		"hint": "How fast a controller's stick turns the view."},
	"pad_deadzone": {"page": "controls", "name": "Stick dead zone", "kind": "slider", "default": 0.25, "min": 0.05, "max": 0.6, "step": 0.01, "show": "%",
		"hint": "How far the sticks move before anything happens. Turn it up if the view drifts by itself."},
	"pad_boost": {"page": "controls", "name": "Faster turns at full stick", "kind": "toggle", "default": true,
		"hint": "Holding the stick all the way over speeds the turn up, so looking behind you is quick and aiming stays fine."},
	"aim_help": {"page": "controls", "name": "Aim help (controller)", "kind": "choice", "default": "normal",
		"options": [["off", "Off"], ["light", "A little"], ["normal", "Normal"], ["strong", "A lot"]],
		"hint": "Slows and steadies the stick over an enemy's body. Headshots stay up to you: push the stick up. Never works on the mouse."},
	"rumble": {"page": "controls", "name": "Rumble (controller)", "kind": "slider", "default": 1.0, "min": 0.0, "max": 1.0, "step": 0.05, "show": "%"},
	# ---------------------------------------------------------------- display (Video)
	"window_mode": {"page": "display", "name": "Window", "kind": "choice", "default": "window",
		"options": [["window", "In a window"], ["borderless", "Full screen"], ["fullscreen", "Full screen, exclusive"]],
		"hint": "Exclusive can be a little faster, but takes longer to switch to other programs."},
	"window_size": {"page": "display", "name": "Window size", "kind": "choice", "default": "", "options": [],
		"hint": "Only when the game is in a window."},
	"vsync": {"page": "display", "name": "VSync", "kind": "toggle", "default": true, "hint": "Stops the picture tearing. Off answers a little faster."},
	"max_fps": {"page": "display", "name": "Frame rate limit", "kind": "choice", "default": 0,
		"options": [[0, "None"], [30, "30"], [60, "60"], [90, "90"], [120, "120"], [144, "144"], [165, "165"], [240, "240"]],
		"hint": "A limit keeps a laptop cooler and quieter."},
	"render_scale": {"page": "display", "name": "Render scale", "kind": "slider", "default": 1.0, "min": 0.5, "max": 1.0, "step": 0.05, "show": "%",
		"hint": "Draws the 3D picture smaller and scales it up. The first thing to turn down if the game is slow."},
	"aa": {"page": "display", "name": "Smooth edges", "kind": "choice", "default": "msaa4",
		"options": [["off", "Off"], ["fxaa", "FXAA (fast)"], ["msaa2", "MSAA 2x"], ["msaa4", "MSAA 4x"], ["msaa8", "MSAA 8x (slow)"]],
		"hint": "Anti-aliasing."},
	"shadows": {"page": "display", "name": "Shadows", "kind": "choice", "default": "high", "options": [["low", "Low"], ["medium", "Medium"], ["high", "High"]],
		"hint": "How sharp the shadows are."},
	"ao": {"page": "display", "name": "Contact shadows", "kind": "toggle", "default": true, "hint": "Soft shade in corners and under things."},
	"weather": {"page": "display", "name": "Rain and snow", "kind": "choice", "default": "full", "options": [["full", "All of it"], ["less", "Half as much"]],
		"hint": "How many drops and flakes are drawn. What the weather does stays the same."},
	"glow": {"page": "display", "name": "Glow", "kind": "toggle", "default": true, "hint": "Light spilling from lamps, screens and sparks."},
	"brightness": {"page": "display", "name": "Brightness", "kind": "slider", "default": 1.0, "min": 0.6, "max": 1.8, "step": 0.05, "show": "%",
		"hint": "Turn it up if dark levels are too dark on your screen."},
	# ---------------------------------------------------------------- sound
	"master_db": {"page": "sound", "name": "Everything", "kind": "volume", "default": 0.0},
	"music_db": {"page": "sound", "name": "Music", "kind": "volume", "default": -8.0},
	"sfx_db": {"page": "sound", "name": "Effects", "kind": "volume", "default": 0.0, "hint": "Guns, steps, doors and the clicks in menus."},
	"voice_db": {"page": "sound", "name": "Voices", "kind": "volume", "default": 0.0, "hint": "Recorded lines, in games that have them."},
}

const WINDOW_SIZES := ["1280x720", "1600x900", "1920x1080", "2560x1440", "3200x1800", "3840x2160"]

static var _rows := {}


## The rows of this game: the engine's, with the game's own changes and additions.
static func rows() -> Dictionary:
	if _rows.is_empty():
		_rows = _build()
	return _rows


static func row(id: String) -> Dictionary:
	return rows().get(id, {})


## Call when the tables behind the rows changed (tests swap them).
static func refresh() -> void:
	_rows = {}


static func _build() -> Dictionary:
	var g: Dictionary = Registry.settings_table
	var out := {}
	for id: String in ROWS:
		var r: Dictionary = (ROWS[id] as Dictionary).duplicate(true)
		r["default"] = _project_default(id, r.default)
		out[id] = r
	out.window_size["options"] = _sizes()
	out.difficulty["options"] = Difficulty.options()
	out.language["options"] = [["auto", "As on this computer"]] + Lang.languages().map(func(code: String) -> Array: return [code, Lang.name_of(code)])
	var extra: Dictionary = g.get("SETTINGS", {})
	for id: String in extra:
		out[id] = (extra[id] as Dictionary).duplicate(true)
	var given: Dictionary = g.get("DEFAULTS", {})
	for id: String in given:
		if out.has(id):
			out[id]["default"] = clean(out[id], given[id])
		else:
			push_warning("Settings: DEFAULTS names '%s', which is no setting" % id)
	if Difficulty.on():          # its parts start where it does
		var v := Difficulty.values(str(out.difficulty.default))
		for id: String in v:
			out[id]["default"] = float(v[id])
	for id: String in g.get("HIDDEN", []):
		if out.has(id):
			out[id]["hidden"] = true
	return out


## What project.godot asks for is what the screen starts on, so nothing changes until the player does.
static func _project_default(id: String, fallback: Variant) -> Variant:
	match id:
		"window_mode":
			match int(ProjectSettings.get_setting("display/window/size/mode", 0)):
				3: return "borderless"
				4: return "fullscreen"
		"vsync":
			return int(ProjectSettings.get_setting("display/window/vsync/vsync_mode", 1)) != 0
		"aa":
			var ms := int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0))
			if ms > 0:
				return ["", "msaa2", "msaa4", "msaa8"][clampi(ms, 1, 3)]
			return "fxaa" if int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/screen_space_aa", 0)) == 1 else "off"
	return fallback


## The game's own window size, then the usual ones that fit this screen.
static func _sizes() -> Array:
	var own := "%dx%d" % [ProjectSettings.get_setting("display/window/size/viewport_width", 1152), ProjectSettings.get_setting("display/window/size/viewport_height", 648)]
	var out := [["", own.replace("x", " x ")]]
	var room := Vector2i(1 << 20, 1 << 20)
	if DisplayServer.get_name() != "headless":
		room = DisplayServer.screen_get_size()
	for s: String in WINDOW_SIZES:
		var v := to_size(s)
		if s != own and v.x <= room.x and v.y <= room.y:
			out.append([s, s.replace("x", " x ")])
	return out


static func to_size(s: String) -> Vector2i:
	var p := s.split("x")
	return Vector2i(int(p[0]), int(p[1])) if p.size() == 2 else Vector2i.ZERO


## Pages in order: the engine's, then the game's own.
static func pages() -> Array:
	var own: Array = Registry.settings_table.get("PAGES", [])
	return PAGES + own.filter(func(p: Array) -> bool: return not PAGES.any(func(q: Array) -> bool: return q[0] == p[0]))


## The ids to show on a page. Rows whose feature this game doesn't have stay out.
static func on_page(page: String) -> Array:
	return rows().keys().filter(func(id: String) -> bool: return row(id).get("page", "") == page and offered(id))


static func offered(id: String) -> bool:
	var r := row(id)
	if r.is_empty() or r.get("hidden", false) == true:
		return false
	match str(r.get("needs", "")):
		"camera": return Registry.camera_mode == ""
		"blood": return Registry.blood
		"story": return FileAccess.file_exists(Registry.path("hub_level"))
		"survival": return Survival.offered()
		"drinks": return Registry.abilities.values().any(func(a: Dictionary) -> bool: return a.has("drink"))
		"languages": return Lang.languages().size() > 1
		"reflex": return Registry.movement.get("reflex", true) != false
		"flyers": return not Registry.flyers.is_empty()
	return true


static func defaults() -> Dictionary:
	var out := {}
	for id: String in rows():
		out[id] = rows()[id].default
	return out


## A value the row can really have: wrong types and numbers out of range (an edited or old file) are put right.
static func clean(r: Dictionary, v: Variant) -> Variant:
	var d: Variant = r.get("default")
	match str(r.get("kind", "")):
		"toggle":
			return v if v is bool else d
		"slider":
			if not (v is float or v is int) or not is_finite(float(v)):
				return d
			return clampf(float(v), float(r.min), float(r.max))
		"volume":
			if not (v is float or v is int) or not is_finite(float(v)):
				return d
			return clampf(float(v), SILENT, 6.0)
		"choice":
			for o: Array in r.get("options", []):
				if typeof(o[0]) == typeof(v) and o[0] == v:
					return v
			return d
	return v


## The value as the screen writes it.
static func text(r: Dictionary, v: Variant) -> String:
	match str(r.get("kind", "")):
		"toggle":
			return Lang.t("On") if v == true else Lang.t("Off")
		"volume":
			return "%d %%" % percent(float(v))
		"choice":
			for o: Array in r.get("options", []):
				if typeof(o[0]) == typeof(v) and o[0] == v:
					return Keys.fill(str(o[1]))
			return str(v)
	match str(r.get("show", "")):
		"%": return "%d %%" % roundi(float(v) * 100.0)
		"x": return "%.2f x" % float(v)
		"ratio": return "%.2f x" % (float(v) / maxf(float(r.default), 0.000001))
		"°": return "%d°" % roundi(float(v))
		"": return str(snappedf(float(v), 0.01))
	return "%s %s" % [str(snappedf(float(v), 0.01)), r.show]


static func percent(db: float) -> int:
	return 0 if db <= SILENT else roundi(db_to_linear(db) * 100.0)


static func from_percent(p: float) -> float:
	return SILENT if p <= 0.0 else linear_to_db(p / 100.0)
