extends RefCounted
## Main story, side quests, jobs (missions on the job board) and the free-mission list.
## Quest steps complete on Story events: talked {npc}, job_taken {job}, mission_complete
## {mission, job}, item_got {item}, bought {item}, slept, interact {id}, trigger {id},
## enemy_killed {kind, tag}, objective_done {id}, flag {flag}, or any custom event.

const QUESTS := {
	"main_01": {"name": "Orientation", "type": "main", "steps": [
		{"text": "Report to Director Hale in the atrium", "on": {"event": "talked", "npc": "director"}},
		{"text": "Take the Calibration job from the job board", "on": {"event": "job_taken", "job": "calibration"}},
		{"text": "Complete the Calibration run", "on": {"event": "mission_complete", "job": "calibration"}},
		{"text": "Report back to Director Hale", "on": {"event": "talked", "npc": "director"}},
	], "reward": {"money": 300, "flags": {"orientation_done": true}, "affection": {"director": 10}, "start": ["main_02"]}},
	"main_02": {"name": "Containment Breach", "type": "main", "steps": [
		{"text": "Take the Containment Breach job", "on": {"event": "job_taken", "job": "breach"}},
		{"text": "Resolve the breach in Sector C", "on": {"event": "mission_complete", "job": "breach"}},
		{"text": "Debrief with Director Hale", "on": {"event": "talked", "npc": "director"}},
	], "reward": {"money": 800, "flags": {"breach_done": true}, "start": ["main_03"]}},
	"main_03": {"name": "To Be Continued", "type": "main", "steps": [
		{"text": "Get some sleep. The story continues in your game.", "on": {"event": "slept"}},
	]},
	"side_parts": {"name": "Spare Parts", "type": "side", "steps": [
		{"text": "Salvage servo actuators from security units", "on": {"event": "item_got", "item": "servo"}, "count": 3},
		{"text": "Bring the servos to Tink", "on": {"event": "tink_servos"}},     # fired by handing them over in her dialogue
	], "reward": {"money": 250, "affection": {"tink": 15}}},
	"side_coffee": {"name": "Coffee Run", "type": "side", "steps": [
		{"text": "Bring Dr. Osei a coffee", "on": {"event": "osei_coffee"}},
	], "reward": {"money": 40, "affection": {"osei": 12}}},
}

const JOBS := {
	"calibration": {"name": "Calibration Run", "giver": "board", "type": "extermination", "reward": 400,
		"level": "res://game/levels/calibration.txt",
		"desc": "Security synthetics in the east test wing have slipped calibration. Put them down, then reach the exit lift."},
	"breach": {"name": "Containment Breach", "giver": "board", "type": "multi-objective", "reward": 1200,
		"level": "res://game/levels/breach.txt", "requires": {"flags": {"orientation_done": true}},
		"desc": "Sector C is locked down. Recover the red keycard, free the trapped researchers, destroy the rogue relay, upload the override and get everyone out."},
	"holdout": {"name": "Hold the Line", "giver": "board", "type": "survival", "reward": 800,
		"level": "res://game/levels/holdout.txt", "requires": {"flags": {"orientation_done": true}},
		"desc": "Hold the uplink zone while waves of synthetics try to retake it."},
	"waterworks": {"name": "Waterworks", "giver": "board", "type": "sabotage", "reward": 1100,
		"level": "res://game/levels/waterworks.txt", "requires": {"flags": {"orientation_done": true}},
		"desc": "The pump station is flooding the lower levels. Break the feed pumps, find a way into the pump hall and switch off whatever's running it. Bring somebody, and a towel."},
	"high_rise": {"name": "High Rise", "giver": "board", "type": "infiltration", "reward": 1200,
		"level": "res://game/levels/high_rise.txt", "requires": {"flags": {"orientation_done": true}},
		"desc": "Somebody on the top floor keeps two sets of books. The elevator wants a card for it, and the card is in the basement. Copy the books and bring the bookkeeper out."},
	"contract": {"name": "Freelance Contract", "giver": "board", "type": "procedural", "reward": 0,
		"procgen": {"template": "random", "size": "medium", "hazards": 0.3},
		"desc": "A fresh contract every time: a generated facility with a random job (sweep, rescue, hack and hold, sabotage). Pay scales with size and difficulty."},
	"range": {"name": "Free Practice", "giver": "board", "type": "practice", "reward": 0,
		"level": "res://game/levels/range.txt",
		"desc": "The firing range: every weapon on the racks, dummies that show damage numbers, a parkour lane."},
}

## Missions listed on the main menu (free play outside the story).
const MISSIONS := {
	"range": {"name": "Firing Range", "level": "res://game/levels/range.txt", "desc": "Every weapon, dummies, a parkour lane, wall-kick shafts and a mantle course."},
	"calibration": {"name": "Calibration Run", "level": "res://game/levels/calibration.txt", "desc": "Short extermination mission with a radio handler."},
	"breach": {"name": "Containment Breach", "level": "res://game/levels/breach.txt", "desc": "Every objective type in one mission: keycards, escort, destroy, hack-and-defend, dialogue, a boss and the exit."},
	"holdout": {"name": "Hold the Line", "level": "res://game/levels/holdout.txt", "desc": "Survival: hold the zone against waves."},
	"refinery": {"name": "Refinery", "level": "res://game/levels/refinery.txt", "desc": "Fire and hazards: oil puddles, gas pipes, steam, shock boxes, traps, burning crates, an elevator and music zones."},
	"waterworks": {"name": "Waterworks", "level": "res://game/levels/waterworks.txt", "desc": "A flooded pump station: wade, swim and dive, climb ladders, fight with a companion at your side, and meet a boss that changes its mind halfway."},
	"high_rise": {"name": "High Rise", "level": "res://game/levels/high_rise.txt", "desc": "Four floors and two elevators: down to the basement for a keycard, up to the locked top floor, and out through the lobby with company."},
	"switchyard": {"name": "Switchyard", "level": "res://game/levels/switchyard.txt", "desc": "The old lift works, whose floors are long gone: levers and gates, spikes that keep time, platforms over a very long drop, and a main breaker at the end of it."},
	"cableway": {"name": "Cableway", "level": "res://game/levels/cableway.txt", "desc": "An old cable station over a gorge: ride the lines, hook yourself up the ledges, swing where the bridge used to be, and get the winch going for the long way down."},
	"after_hours": {"name": "After Hours", "level": "res://game/levels/after_hours.txt", "desc": "Sneaking: an office at night, ten guards, four cameras and one ledger. Creep, put out the lights, take them from behind, hide who you leave lying, and be gone before anybody rings the alarm."},
	"whiteout": {"name": "Whiteout", "level": "res://game/levels/whiteout.txt", "desc": "A weather station in the snow has gone quiet. Cold, hunger and thirst count here: go from fire to fire, get the beacon going, and walk back out through what it brings down on you."},
	"night_freight": {"name": "Night Freight", "level": "res://game/levels/night_freight.txt", "desc": "The long one: a freight depot in nine areas over two storeys, with checkpoints, fights behind locked doors, a boss and a train to catch."},
	"derelict": {"name": "Cold Approach", "level": "res://game/levels/derelict.txt", "desc": "Out in space, in an Exoframe: cross an asteroid field to a dead freighter whose guns are still awake, choose one of four ways in, find a way through her to the crew's decks, and go on from there on foot. Loud or quiet is up to you."},
	"graveyard_shift": {"name": "Graveyard Shift", "level": "res://game/levels/graveyard_shift.txt", "desc": "Wave after wave, for as long as you last: board up the windows, earn points, spend them on guns, traps and the doors to the next room, get the power back, and leave by helicopter if you can. Better with company."},
	"no_vacancy": {"name": "No Vacancy", "level": "res://game/levels/no_vacancy.txt", "desc": "Waves again, in the drawn look: a motel over three storeys whose guests never checked out. Board up the windows, start the generator, get the van going, and leave when you've had enough."},
	"americano": {"name": "The Americano", "level": "res://game/levels/americano.txt", "desc": "A diner, a sunset and a repo crew, in the drawn Chibi no Americano look: ink lines, two flat tones and people who act with their faces."},
}

## Missions in a row, on the Missions page above the single ones. "carry": weapons, ammo and armour come
## along to the next. "free": play them in any order.
const CAMPAIGNS := {
	"facility": {"name": "Facility 7", "missions": ["calibration", "breach", "waterworks", "refinery", "night_freight"], "carry": true,
		"desc": "One shift that goes wrong: a drill, a breach, a flood, a fire and the last train out. What you carry at the end of a mission is what you start the next one with."},
}
