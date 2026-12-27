extends RefCounted
## Tutorial prompts for the whole game (docs/ENGINE.md §13.7): each shows in its situation until the player has
## done it once. Those of one level are in its sidecar ("hints") or on its trigger cells.

const HINTS := [
	{"id": "reload", "when": "empty", "text": "Empty. {key:reload} reloads", "do": "reload"},
	{"id": "swap", "when": "dry", "text": "Out of ammunition. {key:weapon_next} takes the next weapon", "do": "weapon_next"},
	{"id": "hurt", "when": "hurt", "text": "You're badly hurt. Red crosses heal you, and cover costs nothing", "time": 5.0},
	{"id": "lost", "when": "lost", "text": "Not sure where to go? {key:bearings} gets your bearings, {key:map} opens the map", "do": "bearings", "time": 12.0},
	{"id": "companion", "when": "companion", "text": "{key:command} sends your companions where you look, or at whom\nHold it to call them back", "do": "command", "time": 12.0},
	{"id": "help_up", "when": "companion_down", "text": "Somebody's down. Go to them and press {key:interact}", "do": "event:companion_up"},
	{"id": "ladder", "when": "ladder", "text": "Walk into a ladder to climb it. {key:jump} lets go", "do": "climb"},
	{"id": "zipline", "when": "zipline", "text": "{key:interact} takes hold of the cable. {key:jump} leaps off it, {key:crouch} lets go", "do": "zipline", "time": 10.0},
	{"id": "hook", "when": "hook", "text": "{key:interact} throws your grapple hook at the ring. {key:jump} lets go of it early", "do": "hook", "time": 10.0},
	{"id": "noticed", "when": "noticed", "text": "Somebody is noticing you: that's the arc round the middle. Get out of sight, or into the dark, before it fills", "time": 7.0},
	{"id": "behind", "when": "behind", "text": "They don't know you're there. {key:interact} takes them down from behind", "do": "takedown", "time": 8.0},
	{"id": "body", "when": "body", "text": "Bodies are found. {key:interact} picks one up, and puts it down again where nobody looks", "do": "carry", "time": 10.0},
	{"id": "alarm", "when": "alarm", "text": "The alarm brings everybody. Turn it off at a red panel with {key:interact}, or keep out of sight until it stops", "time": 8.0},
	{"id": "cold", "when": "cold", "text": "You're losing warmth: the ring by the snowflake fills up. A fire or a stove brings you round, a roof slows it down", "time": 9.0},
	{"id": "hungry", "when": "hungry", "text": "Something to eat would help. {key:inventory} shows what you carry", "time": 7.0},
	{"id": "thirsty", "when": "thirsty", "text": "You need something to drink. {key:inventory} shows what you carry", "time": 7.0},
	{"id": "dive", "when": "water", "text": "Look down and swim to dive. {key:jump} takes you up", "do": "dive", "time": 10.0},
	{"id": "breath", "when": "under_water", "text": "Watch your breath: {key:jump} takes you up", "time": 5.0},
]
