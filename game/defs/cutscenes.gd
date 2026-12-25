extends RefCounted
## Cutscenes: lists of steps played by forge/story/cutscene.gd (its header lists every step).
## Camera and actor marks named here are placed in the level editor (Cutscene marks in the palette).

const CUTSCENES := {
	# plays the first time a new game reaches the hub
	"welcome": {"name": "Orientation day", "level": "res://game/levels/hub.txt",
		"on": {"event": "entered", "scene": "hub"}, "if": {"step": ["main_01", 0]}, "handheld": 0.5,
		"steps": [
			["fade", "out", 0.0],
			["place", "player", "arrive"],
			["place", "tink", "tink_waits"],
			["cut", "cam_atrium", {"to": "cam_atrium_low", "time": 7.0}],
			["fade", "in", 1.4, {"wait": false}],
			["caption", "TEST FACILITY 7\nResidential atrium, {time}", 3.0],
			["wait", 2.2],
			["walk", "player", "meet", {"wait": false}],
			["wait", 2.4],
			["cut", {"on": "player", "size": "full", "angle": 38}, {"follow": "player"}],
			["wait", 1.6],
			["cut", {"on": "tink", "size": "medium", "angle": -18}, {"push": 0.25, "time": 3.0}],
			["emote", "tink", "!"],
			["pose", "tink", "wave"],
			["say", "tink", "Oh! You're the new operator! Hi! Hi!"],
			["pose", "tink", ""],
			["cut", {"on": "player", "size": "full", "angle": 150}, {"look": "tink"}],
			["run", "tink", "player"],
			["face", "player", "tink", 0.3],
			["cut", {"two": ["player", "tink"]}],
			["say", "tink", "I'm Tink. I build things. Mostly on purpose."],
			["cut", {"over": "tink", "on": "player"}],
			["gaze", "player", "tink"],
			["pose", "player", "nod"],
			["wait", 1.0],
			["pose", "player", ""],
			["cut", {"on": "tink", "size": "close", "angle": 20}, {"push": 0.15, "time": 4.0}],
			["say", "tink", "Director Hale wants to see you. Office, south-east corner."],
			["face", "tink", "cam_office", 0.4],
			["pose", "tink", "point"],
			["cut", "cam_office", {"push": 0.8, "time": 3.5}],
			["say", "tink", "Follow the lamps. And don't touch the desk. Everyone touches the desk."],
			["pose", "tink", ""],
		]},

	# the boss walks on: played by a radio row in breach.json, which then spawns the real fight
	"warden_online": {"name": "The Warden comes online", "level": "res://game/levels/breach.txt", "handheld": 0.6,
		"steps": [
			["sound", "alarm"],
			["cut", {"on": "player", "size": "medium", "angle": 30}, {"push": 0.3, "time": 3.0}],
			["say", "control", "Grid's back... wait."],
			["spawn", "boss", {"enemy": "warden", "at": "cell:17,23,1"}],
			["pose", "boss", "slump"],
			["cut", {"at": [68.0, 2.4, 49.0], "look": [53.0, 6.0, 70.0], "fov": 30}, {"to": {"at": [65.0, 3.4, 53.0], "look": [52.5, 6.2, 70.5], "fov": 20}, "time": 3.2}],
			["shake", 0.7],
			["say", "control", "Something big just came online on the catwalk.", {"time": 2.4}],
			["pose", "boss", ""],
			["anim", "boss", {"combat": true}],
			["cut", {"on": "boss", "size": "medium", "angle": 14, "height": -0.55}, {"push": 0.5, "time": 2.6}],
			["sound", "explosion"],
			["shake", 1.0],
			["flash", 0.25, "#ff6a4a"],
			["say", "director", "That's the Warden. Put it down."],
		]},
}

## Extra named poses for this game: part -> [x, y, z] degrees (see CutsceneActor.POSES).
const POSES := {}
