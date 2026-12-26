extends RefCounted
## What there is to play, and the story around it (docs/ENGINE.md §15).

## The menu's Missions page. A level needs a row here to show up on it.
const MISSIONS := {
	"first_room": {"name": "First Room", "level": "res://game/levels/first_room.txt",
		"desc": "Three rooms, five guards and a way out. Yours to change."},
}

## Missions in a row: {"name": ..., "desc": ..., "missions": ["first_room", ...], "carry": true} (§7.9).
const CAMPAIGNS := {
}

const QUESTS := {
}

## Missions offered on a job board in a hub.
const JOBS := {
}
