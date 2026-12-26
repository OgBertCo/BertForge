extends RefCounted
## Who can come along and fight (docs/ENGINE.md §7.11). An id is usually a character's: their body, guns and
## abilities. Anything else of the character's row can be said differently here.

const MAX := 2               # at a time, in the story

const COMPANIONS := {
	"mox": {"damage": 0.55, "skill": 1, "near": 3.5,
		"lines": {
			"join": ["Two for one. I like it.", "You lead, I'll carry the bags."],
			"fight": ["Company!", "They look upset.", "Delivery for you!"],
			"down": ["Ow. Ow. Okay. Little help?", "I'm down! It's fine! It isn't fine!"],
			"up": ["Good as new. Nearly.", "Who's counting?"],
			"wait": ["I'll be here.", "Fine, I'll count tiles."],
			"come": ["Coming!", "Right behind you."],
			"go": ["On my way.", "Over there? Sure."],
			"leave": ["Call if you need a courier."]}},
	"ida": {"damage": 0.6, "skill": 2, "near": 4.0, "leash": 18.0, "start_weapons": ["fists", "rifle"],
		"lines": {
			"join": ["I'll cover you.", "Lead on. I've got your back."],
			"fight": ["Hands where I can see them!", "Here we go."],
			"down": ["I'm hit.", "Give me a minute."],
			"up": ["Back on my feet.", "Takes more than that."],
			"wait": ["I'll hold here.", "Nobody gets past."],
			"come": ["With you.", "Moving."],
			"go": ["I see it.", "Going."],
			"leave": ["Stay out of trouble."]}},
	"juniper": {"damage": 0.6, "gets_up": 10.0,
		"lines": {
			"join": ["Oh good, field testing."],
			"fight": ["Testing, testing!", "That one's mine!"],
			"down": ["Needs a rethink..."],
			"up": ["Version two."],
			"wait": ["I'll take readings."],
			"come": ["Coming!"],
			"go": ["On it."],
			"leave": ["Back to the bench."]}},
}
