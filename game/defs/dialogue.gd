extends RefCounted
## Dialogue trees (see DialogueRunner for the node format, conditions and actions).

const DIALOGUE := {
	"director": {
		"start": {"if": {"step": ["main_01", 0]}, "else": "debrief1",
			"text": "You must be the new operator. Welcome to Test Facility 7. We build the systems other people's wars run on, and you're here to break them before anyone else does.",
			"choices": [
				{"text": "What's the job?", "next": "job"},
				{"text": "Happy to be here, Director.", "next": "job", "do": [["affection", "director", 3]]},
				{"text": "Do I get paid for this?", "next": "pay"},
			]},
		"job": {"text": "Start with a calibration run in the east wing. The job board by the commissary has the details. Come back to me when it's done.", "next": ""},
		"pay": {"text": "Every job pays. Bram at the commissary will happily take it off you again.", "next": "job"},
		"debrief1": {"if": {"step": ["main_01", 3]}, "else": "debrief2",
			"text": "Clean run. The telemetry looks good. You've got your clearance; Sector C has been acting up and I may need you there.",
			"choices": [{"text": "Ready when you are.", "next": ""}, {"text": "Ask about Sector C.", "next": "sector_c"}]},
		"sector_c": {"text": "Containment research. Half the security grid there stopped answering an hour ago. Check the board when you're rested.", "next": ""},
		"debrief2": {"if": {"step": ["main_02", 2]}, "else": "idle",
			"text": "You got them out. All of them. I'll make sure the board knows whose name goes on that report.",
			"do": [["affection", "director", 8]], "next": ""},
		"idle": {"text": "Keep your gear clean and your reports short, operator.",
			"choices": [{"text": "Any work going?", "do": [["jobs", "board"]]}, {"text": "Goodbye.", "next": ""}]},
	},
	"bram": {
		"start": {"text": "Commissary's open. Coffee's hot, noodles are hotter, and the Overclock Soda is legally a beverage.",
			"choices": [
				{"text": "Let me see what you've got.", "do": [["shop", "commissary"]]},
				{"text": "How's business?", "next": "biz"},
				{"text": "[Give flowers]", "if": {"item": "flowers"}, "do": [["take_item", "flowers", 1], ["affection", "bram", 10]], "next": "flowers"},
				{"text": "Later, Bram.", "next": ""},
			]},
		"biz": {"text": "Operators come in hungry, go out broke. Best business model in the facility.", "do": [["affection", "bram", 1]], "next": "start"},
		"flowers": {"text": "For me? ...They'll look great next to the register. Don't tell anyone I said thanks.", "next": ""},
	},
	"osei": {
		"start": {"text": "Dr. Osei, medical. If you're bleeding, sit down. If you're not, I could murder a coffee.",
			"choices": [
				{"text": "Patch me up. (30)", "if": {"money": 30}, "do": [["money", -30], ["heal", 100]], "next": "patched"},
				{"text": "I'll get you that coffee.", "if": {"quest": ["side_coffee", "inactive"]}, "do": [["quest_start", "side_coffee"]], "next": ""},
				{"text": "[Give coffee]", "if": {"item": "coffee"}, "do": [["take_item", "coffee", 1], ["event", "osei_coffee"]], "next": "coffee"},
				{"text": "How do you like it here?", "next": "chat"},
				{"text": "Bye, doc.", "next": ""},
			]},
		"patched": {"text": "Good as new. Mostly. Try to get shot less.", "next": ""},
		"coffee": {"text": "Oh, you absolute legend. I take back half of what I said about operators.", "next": ""},
		"chat": {"if": {"affection": ["osei", 10]}, "else": "chat_cold",
			"text": "Honestly? The patients are interesting and the coffee is terrible. You're improving one of those.", "next": ""},
		"chat_cold": {"text": "It's a job. Ask me again when I know you better.", "next": ""},
	},
	"tink": {
		"start": {"text": "Oh! Hi! Are you an operator? Can I see your gun? No? Okay. Hey, do you ever shoot the security bots? Their servos are SO good.",
			"choices": [
				{"text": "I could bring you some servos.", "if": {"quest": ["side_parts", "inactive"]}, "do": [["quest_start", "side_parts"]], "next": "deal"},
				{"text": "Here are your servos.", "if": {"step": ["side_parts", 1], "item": "servo"}, "do": [["take_item", "servo", 3], ["event", "tink_servos"]], "next": "thanks"},
				{"text": "What are you building?", "next": "build"},
				{"text": "See you, Tink.", "next": ""},
			]},
		"deal": {"text": "Three! Bring me three! Security units drop them sometimes. I'll pay. Probably.", "next": ""},
		"thanks": {"text": "PERFECT. These are perfect. You're my favourite operator. Don't tell the others.", "next": ""},
		"build": {"text": "A turret. A friendly turret. It only shoots people I don't like, which is currently nobody, so it's very relaxing.", "do": [["affection", "tink", 2]], "next": "start"},
	},
	"mox": {
		"start": {"if": {"with": "mox"}, "else": "alone",
			"text": "Ready when you are. I've already stretched. Twice.", "choices": [
				{"text": "Sit this one out.", "do": [["leave", "mox"]], "next": "bye"},
				{"text": "Soon.", "next": ""}]},
		"alone": {"text": "Slow day. Nobody wants anything delivered to a place that's on fire, apparently.", "choices": [
			{"text": "Come with me on the next job.", "do": [["join", "mox"]], "next": "in"},
			{"text": "See you around.", "next": ""}]},
		"in": {"text": "Finally! Half the pay, half the bullets. Deal.", "next": ""},
		"bye": {"text": "Fine. I'll be here. Being fast at nothing.", "next": ""},
	},
	"ida": {
		"start": {"if": {"with": "ida"}, "else": "alone",
			"text": "I'm with you. Mind the crossfire and we'll get along.", "choices": [
				{"text": "I'll handle the next one alone.", "do": [["leave", "ida"]], "next": "bye"},
				{"text": "Good.", "next": ""}]},
		"alone": {"text": "Out of my county, out of my jurisdiction. Doesn't mean I've stopped looking.", "choices": [
			{"text": "I could use somebody with a rifle.", "do": [["join", "ida"]], "next": "in"},
			{"text": "As you were, Sheriff.", "next": ""}]},
		"in": {"text": "Then you've got one.", "next": ""},
		"bye": {"text": "Suit yourself. Holler if it goes wrong.", "next": ""},
	},
	"breach_terminal": {
		"start": {"speaker": "Override Terminal", "color": "#60ffe0",
			"text": "SECTOR C OVERRIDE. Uploading will restore the security grid and alert every hostile unit on this floor. Proceed?",
			"choices": [{"text": "Upload.", "next": ""}, {"text": "Not yet.", "next": ""}]},
	},
	"breach_researcher": {
		"start": {"speaker": "Researcher", "color": "#d0e0ff",
			"text": "The relay down the east corridor turned the bots against us. If you blow it, the doors on this side unlock.",
			"choices": [{"text": "Stay here. I'll be back for you.", "next": ""}]},
	},
	"dot": {
		"start": {"if": {"flag": "americano_clear"}, "else": "busy",
			"text": "Quiet out there. You did that. Refill?", "choices": [
				{"text": "Please.", "do": [["heal", 100]], "next": "refill"},
				{"text": "I should get going.", "next": ""}]},
		"refill": {"text": "Black, no sugar. I pay attention.", "next": ""},
		"busy": {"text": "Later, sweetheart. There are men in my parking lot.", "choices": [
			{"text": "Something for the road?", "do": [["heal", 25]], "next": "pie"},
			{"text": "On it.", "next": ""}]},
		"pie": {"text": "Cherry. Eat it running.", "next": ""},
	},
	"rooster": {
		"start": {"if": {"flag": "americano_clear"}, "else": "busy",
			"text": "I fixed your car while you were busy. It wasn't broken. It is a little bit now.", "next": ""},
		"busy": {"text": "I'm not hiding. I'm flanking. From in here.", "next": ""},
	},
}
