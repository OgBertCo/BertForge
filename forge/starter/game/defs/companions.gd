extends RefCounted
## Who can come along and fight beside the player (docs/ENGINE.md §7.11). An id is usually a character's: their
## body, guns and abilities; anything else of the character's row can be said differently here. A level brings
## them ("companions": ["friend"] in its sidecar), or somebody joins on the way (dialogue action ["join", "friend"]).

const MAX := 2               # at a time, in the story

const COMPANIONS := {
	#"friend": {"character": "hero", "name": "A friend", "damage": 0.6, "skill": 1, "hp": 120.0, "lines": {
		#"join": ["Lead the way."], "fight": ["Over there!"], "down": ["I'm down!"], "up": ["Back up."], "wait": ["I'll stay here."],
		#"come": ["Coming."], "go": ["On it."], "leave": ["See you."]}},
}
