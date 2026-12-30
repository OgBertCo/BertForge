class_name MusicPieces
extends RefCounted
## Longer pieces of music, made in code like everything else that can be heard (BERT-FORGE §13.2): sixteen bars and more, in
## sections, in stereo, with instruments that aren't just waves. MusicSynth plays them by name ("synth:drift"), and LISTS says
## which of them go together ("list:calm").
##
## A piece: bpm, swing (0..1), loud (1 = like a fight), chords {section: [[midi notes] per bar]}, form (its sections in order), room [seconds, how much
## comes back, how loud] and layers. A layer: "i" the instrument, "g" how loud, "pan" -1..1, "oct" semitones up or down, "on"
## which parts of the form it plays in ("1011"), and what it plays:
##   hold   the chord, a bar long                                steps  "x..x": the chord on these sixteenths (o is softer)
##   arp    "0.2.1.3.": single notes of the chord, by number     line   "r..f": the root, Third, fifth, seVenth, octave, fourth (u)
##   tune   {section: [[beat, midi note, beats]...]}             beat   "x...o...": a drum
## Patterns longer than sixteen steps go on into the next bars.
##
## "rise": true makes it a build-up: it doesn't go round and round, it swells from almost nothing to its highest point at the end of the form,
## and then dies away (Sfx.rise_music). "climb" and "air" are made for that: strings that slide up an octave, and a wind that comes closer.

const RATE := 32000
const LOUD := 0.063                # what every piece is brought to (its mean), so that none stands out

const LISTS := {
	"calm": ["drift", "harbor", "dusk", "lantern"],
	"chill": ["porch", "lounge", "neon"],
	"tension": ["wire", "creep", "undertow"],
	"combat": ["assault", "brawl", "chase", "swarm"],
	"eerie": ["hollow", "creep", "crypt"],
	"dread": ["gather", "ticking"],        # build-ups
	"siege": ["stalker", "grinder"],
	"boss": ["colossus", "tyrant"],
}

const BUILD_UPS := ["dread"]                      # lists of tracks that rise to a point and end there
const STAND_INS := ["dread", "siege", "boss"]     # lists whose pieces step back as soon as there are recordings for them

const PIECES := {
	# ---------------------------------------------------------------- for walking about
	"drift": {"bpm": 66, "loud": 0.76, "form": ["A", "A", "B", "A"], "room": [0.41, 0.5, 0.42],
		"chords": {"A": [[53, 60, 64, 67], [57, 60, 64, 71], [50, 57, 60, 65], [48, 55, 64, 67]], "B": [[46, 53, 57, 62], [48, 55, 60, 64], [45, 52, 60, 64], [43, 53, 58, 62]]},
		"layers": [
			{"i": "pad", "hold": true, "g": 0.55, "lp": 900.0},
			{"i": "sub", "line": "r...............", "len": 14, "g": 0.5, "oct": -12},
			{"i": "glass", "arp": "3.....1.......2.....0.....3.....", "g": 0.26, "oct": 12, "pan": 0.35, "on": "0111"},
			{"i": "glass", "arp": "........2...............1.......", "g": 0.18, "oct": 24, "pan": -0.5, "on": "1011"},
			{"i": "ep", "tune": {"A": [[2, 76, 2], [4.5, 74, 1], [6, 71, 2], [10, 69, 2], [12, 67, 3]], "B": [[1, 77, 2], [4, 76, 2], [8, 72, 3], [12, 74, 3]]}, "g": 0.34, "pan": -0.15, "on": "0110"},
		]},
	"harbor": {"bpm": 76, "loud": 0.76, "form": ["A", "B", "A", "C"], "room": [0.29, 0.38, 0.30],
		"chords": {"A": [[50, 57, 62, 66], [45, 57, 61, 64], [47, 54, 59, 62], [43, 55, 59, 62]], "B": [[43, 55, 59, 62], [50, 57, 62, 66], [40, 55, 59, 64], [45, 57, 61, 64]],
			"C": [[47, 54, 59, 62], [43, 55, 59, 62], [50, 57, 62, 66], [45, 57, 62, 64]]},
		"layers": [
			{"i": "pluck", "arp": "0.1.2.3.2.1.2.3.", "g": 0.50, "pan": -0.25},
			{"i": "pluck", "arp": "....3.......2.....3.......1.....", "g": 0.62, "oct": 12, "pan": 0.45, "on": "0111"},
			{"i": "pad", "hold": true, "g": 0.30, "lp": 1300.0, "on": "0101"},
			{"i": "sub", "line": "r.......r.......", "len": 6, "g": 0.42},
			{"i": "glass", "tune": {"C": [[0, 78, 2], [4, 74, 2], [6, 76, 2], [8, 78, 3], [12, 76, 3]]}, "g": 0.22, "pan": 0.1},
			{"i": "shaker", "beat": "..o...o...o...o.", "g": 0.10, "on": "0011"},
		]},
	"dusk": {"bpm": 80, "loud": 0.76, "swing": 0.25, "form": ["A", "A", "B", "A"], "room": [0.23, 0.32, 0.25],
		"chords": {"A": [[50, 60, 64, 65], [43, 59, 64, 65], [48, 59, 62, 64], [45, 55, 60, 64]], "B": [[53, 57, 60, 64], [52, 55, 59, 62], [50, 57, 60, 65], [43, 57, 59, 65]]},
		"layers": [
			{"i": "ep", "steps": "x.....o...x.....", "len": 5, "g": 0.42},
			{"i": "pad", "hold": true, "g": 0.26, "lp": 700.0},
			{"i": "sub", "line": "r.......f.....r.", "len": 5, "g": 0.5, "oct": -12},
			{"i": "kick", "beat": "x.........o.....", "g": 0.34, "on": "0111"},
			{"i": "brush", "beat": "....x.......x...", "g": 0.20, "on": "0111"},
			{"i": "hat", "beat": "..o...o...o...o.", "g": 0.06, "on": "0011"},
			{"i": "glass", "tune": {"B": [[1, 76, 1], [2.5, 74, 1], [4, 71, 2], [9, 72, 1], [10.5, 69, 1], [12, 71, 3]]}, "g": 0.20, "pan": 0.4},
		]},
	"lantern": {"bpm": 60, "loud": 0.76, "form": ["A", "B", "A", "B"], "room": [0.47, 0.52, 0.45],
		"chords": {"A": [[45, 57, 60, 64], [41, 57, 60, 65], [48, 55, 60, 64], [43, 55, 59, 62]], "B": [[50, 57, 62, 65], [45, 57, 60, 64], [41, 53, 60, 65], [40, 56, 59, 64]]},
		"layers": [
			{"i": "strings", "hold": true, "g": 0.42, "lp": 1100.0},
			{"i": "pluck", "arp": "0.......2...3...", "g": 0.62, "oct": 12, "pan": 0.3},
			{"i": "ep", "tune": {"A": [[2, 72, 1], [3, 71, 1], [4, 69, 3], [10, 67, 1], [11, 69, 1], [12, 71, 3]], "B": [[1, 74, 2], [4, 72, 3], [9, 69, 1], [10, 72, 1], [12, 71, 3]]}, "g": 0.36, "on": "0111"},
			{"i": "sub", "line": "r...............", "len": 15, "g": 0.42},
		]},
	# ---------------------------------------------------------------- for places to sit down in
	"porch": {"bpm": 92, "loud": 0.9, "swing": 0.2, "form": ["A", "B", "A", "C"], "room": [0.17, 0.25, 0.16],
		"chords": {"A": [[43, 55, 59, 62], [48, 55, 60, 64], [43, 55, 59, 62], [50, 57, 62, 66]], "B": [[40, 55, 59, 64], [48, 55, 60, 64], [43, 55, 59, 62], [50, 57, 60, 66]],
			"C": [[48, 55, 60, 64], [43, 55, 59, 62], [45, 57, 60, 64], [50, 57, 62, 66]]},
		"layers": [
			{"i": "pluck", "arp": "0.2.1.3.0.2.3.2.", "g": 0.52, "pan": -0.3},
			{"i": "pluck", "line": "r.......f.......", "g": 0.55, "oct": -12, "pan": 0.05},
			{"i": "pluck", "tune": {"B": [[0.5, 71, 1], [1.5, 74, 1], [2.5, 76, 1.5], [4.5, 76, 0.5], [5, 74, 1], [6, 72, 2], [8.5, 71, 1], [9.5, 69, 0.5], [10, 67, 2], [12, 69, 3]],
				"C": [[0, 76, 1], [1, 74, 0.5], [1.5, 72, 1.5], [4, 74, 1], [5, 71, 0.5], [5.5, 67, 1.5], [8, 72, 1], [9, 71, 0.5], [9.5, 69, 1.5], [12, 69, 1], [13, 66, 1], [14, 69, 1]]}, "g": 0.85, "pan": 0.4},
			{"i": "shaker", "beat": "o.x.o.x.o.x.o.x.", "g": 0.09, "on": "0111"},
			{"i": "kick", "beat": "x.......x.......", "g": 0.26, "on": "0111"},
			{"i": "brush", "beat": "....x.......x...", "g": 0.13, "on": "0011"},
		]},
	"lounge": {"bpm": 108, "loud": 0.9, "swing": 0.62, "form": ["A", "B", "A", "B"], "room": [0.19, 0.28, 0.18],
		"chords": {"A": [[48, 58, 63, 67], [41, 57, 63, 67], [46, 57, 62, 65], [51, 58, 62, 67]], "B": [[45, 55, 60, 63], [50, 54, 60, 63], [43, 58, 62, 65], [43, 53, 59, 63]]},
		"layers": [
			{"i": "upright", "line": "r...t...f...v...r...f...o...f...", "len": 4, "g": 0.72, "oct": -12},
			{"i": "ep", "steps": "....x.....o...........x.....o...", "len": 3, "g": 0.32, "pan": -0.2},
			{"i": "ride", "beat": "x...x.o.x...x.o.", "g": 0.13, "pan": 0.35},
			{"i": "brush", "beat": "....o.......o...", "g": 0.16},
			{"i": "glass", "tune": {"A": [[4.5, 75, 0.5], [5, 74, 1], [6.5, 72, 1], [9, 70, 0.5], [9.5, 69, 0.5], [10, 65, 2]], "B": [[0.5, 72, 1], [2, 67, 1], [4, 69, 0.5], [4.5, 66, 2], [8, 70, 1], [9.5, 74, 1], [11, 72, 2]]},
				"g": 0.20, "pan": 0.25, "on": "0110"},
		]},
	"neon": {"bpm": 82, "loud": 0.68, "swing": 0.35, "form": ["A", "A", "B", "A"], "room": [0.27, 0.35, 0.24],
		"chords": {"A": [[44, 56, 60, 63, 67], [43, 55, 58, 62, 65], [41, 53, 56, 60, 63], [39, 55, 58, 62, 65]], "B": [[49, 56, 60, 63, 65], [48, 55, 58, 63, 67], [46, 53, 56, 60, 65], [51, 55, 58, 61, 65]]},
		"layers": [
			{"i": "ep", "steps": "x......o..x.....", "len": 6, "g": 0.38},
			{"i": "sub", "line": "r......r..f.....", "len": 5, "g": 0.55, "oct": 0},
			{"i": "kick", "beat": "x......x..x.....", "g": 0.46},
			{"i": "snare", "beat": "....x.......x...", "g": 0.24},
			{"i": "hat", "beat": "x.o.x.o.x.o.x.oo", "g": 0.08},
			{"i": "glass", "arp": "......4...........3.............", "g": 0.16, "oct": 12, "pan": -0.4, "on": "0111"},
			{"i": "pad", "hold": true, "g": 0.20, "lp": 800.0, "on": "0011"},
		]},
	# ---------------------------------------------------------------- something isn't right
	"wire": {"bpm": 116, "loud": 0.74, "form": ["A", "A", "B", "B"], "room": [0.19, 0.34, 0.2],
		"chords": {"A": [[50, 57, 62, 65], [50, 57, 62, 65], [46, 58, 62, 65], [45, 57, 61, 64]], "B": [[43, 58, 62, 67], [45, 57, 60, 64], [46, 58, 61, 65], [45, 55, 61, 64]]},
		"layers": [
			{"i": "bass", "line": "r.r.r.rrr.r.o.r.", "len": 1.4, "g": 0.52, "oct": -12, "lp": 420.0},
			{"i": "strings", "hold": true, "g": 0.24, "lp": 1000.0},
			{"i": "kick", "beat": "x.......x.......", "g": 0.44},
			{"i": "hat", "beat": "..o.o.x...o.o.xo", "g": 0.08, "pan": 0.2},
			{"i": "rim", "beat": "......x.......x.", "g": 0.16, "pan": -0.4, "on": "0111"},
			{"i": "pluck", "arp": "3...2...3...1..2", "g": 0.50, "oct": 12, "pan": 0.45, "on": "0101"},
		]},
	"creep": {"bpm": 72, "loud": 0.68, "form": ["A", "B", "A", "B"], "room": [0.43, 0.5, 0.42],
		"chords": {"A": [[40, 52, 55, 58], [40, 52, 55, 59], [41, 53, 56, 60], [40, 52, 55, 58]], "B": [[36, 51, 55, 60], [38, 50, 53, 56], [40, 52, 55, 58], [35, 51, 54, 59]]},
		"layers": [
			{"i": "strings", "hold": true, "g": 0.36, "lp": 650.0},
			{"i": "tom", "beat": "x..o............", "g": 0.55, "tone": 48.0},
			{"i": "glass", "arp": "3...............2.....3.........", "g": 0.18, "oct": 24, "pan": 0.5},
			{"i": "rim", "beat": "........o.......", "g": 0.08, "pan": -0.6},
			{"i": "sub", "line": "r...............", "len": 14, "g": 0.42, "oct": -12},
			{"i": "strings", "tune": {"B": [[2, 79, 3], [6, 77, 2], [9, 76, 4], [13, 75, 3]]}, "g": 0.12, "lp": 1800.0, "pan": -0.3},
		]},
	"undertow": {"bpm": 98, "loud": 0.67, "form": ["A", "B", "A", "C"], "room": [0.31, 0.42, 0.28],
		"chords": {"A": [[48, 55, 60, 63], [48, 55, 60, 63], [44, 56, 60, 63], [43, 55, 58, 62]], "B": [[41, 56, 60, 65], [43, 55, 59, 62], [48, 55, 60, 63], [43, 55, 59, 65]],
			"C": [[44, 56, 60, 63], [46, 56, 62, 65], [41, 56, 60, 65], [43, 55, 59, 62]]},
		"layers": [
			{"i": "tom", "beat": "x..x..x...x..o..", "g": 0.44, "tone": 62.0, "pan": -0.15},
			{"i": "tom", "beat": "....o.......o.oo", "g": 0.26, "tone": 104.0, "pan": 0.35, "on": "0111"},
			{"i": "bass", "line": "r.....r...f.....", "len": 3, "g": 0.46, "oct": -12, "lp": 300.0},
			{"i": "pad", "hold": true, "g": 0.32, "lp": 700.0},
			{"i": "ep", "tune": {"B": [[0, 72, 1.5], [2, 71, 1.5], [4, 67, 3], [8, 72, 1], [9.5, 75, 1.5], [12, 74, 3]], "C": [[1, 75, 2], [4, 74, 2], [8, 72, 2], [12, 71, 3]]}, "g": 0.26, "pan": 0.2},
			{"i": "shaker", "beat": "o.o.o.o.o.o.o.o.", "g": 0.06, "on": "0011"},
		]},
	# ---------------------------------------------------------------- fights
	"assault": {"bpm": 132, "form": ["A", "B", "A", "C"], "room": [0.12, 0.22, 0.12],
		"chords": {"A": [[40, 52, 55, 59], [40, 52, 55, 59], [43, 55, 59, 62], [42, 54, 57, 60]], "B": [[36, 52, 55, 60], [38, 54, 57, 62], [40, 52, 55, 59], [40, 52, 56, 59]],
			"C": [[45, 57, 60, 64], [43, 55, 59, 62], [41, 53, 57, 60], [47, 54, 57, 63]]},
		"layers": [
			{"i": "bass", "line": "r.rr..r.r.r..uf.", "len": 1.3, "g": 0.62, "oct": -12, "lp": 700.0},
			{"i": "kick", "beat": "x..x..x...x..x..x.....x..xx.....", "g": 0.66},
			{"i": "snare", "beat": "....x..o....x.......x..o.o..x.oo", "g": 0.44},
			{"i": "hat", "beat": "x.x.x.x.x.x.x.x.", "g": 0.10, "pan": 0.25},
			{"i": "power", "steps": "x.....x...x.....", "len": 3, "g": 0.26, "on": "0101"},
			{"i": "strings", "steps": "o.o.o.o.o.o.o.o.", "len": 1, "g": 0.20, "lp": 2400.0, "attack": 0.01, "on": "0011"},
			{"i": "lead", "tune": {"C": [[0, 76, 1.5], [1.5, 72, 1], [2.5, 71, 1.5], [4, 74, 1.5], [5.5, 71, 2], [8, 72, 1.5], [9.5, 69, 1], [10.5, 67, 1.5], [12, 71, 1], [13, 75, 1], [14, 78, 2]]}, "g": 0.18},
			{"i": "crash", "beat": "x...............................................................", "g": 0.24},
		]},
	"brawl": {"bpm": 104, "form": ["A", "A", "B", "A"], "room": [0.1, 0.18, 0.1],
		"chords": {"A": [[40, 52, 55, 59], [40, 52, 55, 59], [43, 55, 59, 62], [45, 57, 60, 64]], "B": [[48, 55, 60, 64], [47, 54, 59, 62], [45, 57, 60, 64], [47, 54, 59, 63]]},
		"layers": [
			{"i": "power", "steps": "x..x.x....x.o...x..x.x...xx.x.o.", "len": 2, "g": 0.40},
			{"i": "bass", "line": "r..r.r....r.r...", "len": 1.8, "g": 0.52, "oct": -12, "lp": 520.0},
			{"i": "kick", "beat": "x..x......x.....", "g": 0.70},
			{"i": "snare", "beat": "....x.......x...", "g": 0.54},
			{"i": "hat", "beat": "x...x...x...x...", "g": 0.13, "open": true, "pan": 0.3},
			{"i": "tom", "beat": "................................................x.x.x.o.x.xxx.xx", "g": 0.50, "tone": 96.0, "on": "0101"},
			{"i": "lead", "tune": {"B": [[0, 76, 1], [1, 79, 1], [2, 76, 1.5], [4, 74, 1], [5, 78, 1], [6, 74, 1.5], [8, 72, 1], [9, 76, 1], [10, 72, 1], [11, 71, 1], [12, 71, 3.5]]}, "g": 0.20},
			{"i": "crash", "beat": "x...............................................................", "g": 0.26, "on": "1010"},
		]},
	"chase": {"bpm": 168, "form": ["A", "B", "A", "C"], "room": [0.18, 0.3, 0.16],
		"chords": {"A": [[45, 57, 60, 64], [45, 57, 60, 64], [41, 57, 60, 65], [43, 55, 59, 62]], "B": [[50, 57, 62, 65], [50, 57, 62, 65], [45, 57, 60, 64], [40, 56, 59, 64]],
			"C": [[41, 57, 60, 65], [43, 55, 59, 62], [45, 57, 60, 64], [47, 56, 59, 62]]},
		"layers": [
			{"i": "kick", "beat": "x.........x.....x.........x..x..", "g": 0.62},
			{"i": "snare", "beat": "....x..o.o..x.......x..o.o..x..o", "g": 0.42},
			{"i": "hat", "beat": "x.o.x.o.x.o.x.o.", "g": 0.10, "pan": 0.25},
			{"i": "bass", "line": "r.......r..o..r.f.......r...v...", "len": 3.4, "g": 0.55, "oct": -12, "lp": 480.0},
			{"i": "strings", "hold": true, "g": 0.22, "lp": 1500.0},
			{"i": "pluck", "arp": "0.1.2.3.1.2.3.2.", "g": 0.42, "oct": 12, "pan": -0.35, "on": "0111"},
			{"i": "lead", "tune": {"B": [[0, 77, 3], [3, 76, 1], [4, 74, 3], [8, 72, 3], [11, 74, 1], [12, 71, 3.5]], "C": [[0, 72, 2], [2, 77, 2], [4, 74, 2], [6, 79, 2], [8, 76, 4], [12, 80, 3.5]]}, "g": 0.14},
			{"i": "crash", "beat": "x...............................................................", "g": 0.2, "on": "0101"},
		]},
	"swarm": {"bpm": 144, "loud": 0.8, "form": ["A", "B", "A", "C"], "room": [0.22, 0.34, 0.2],
		"chords": {"A": [[38, 50, 53, 57], [38, 50, 53, 57], [41, 53, 57, 60], [36, 52, 55, 60]], "B": [[34, 50, 53, 58], [36, 52, 55, 60], [38, 50, 53, 57], [33, 49, 52, 57]],
			"C": [[43, 50, 55, 58], [41, 53, 57, 60], [40, 52, 55, 58], [45, 49, 52, 57]]},
		"layers": [
			{"i": "strings", "arp": "0.0.2.0.0.1.0.2.", "len": 1.2, "g": 0.42, "oct": 0, "lp": 2000.0, "attack": 0.012, "pan": -0.3},
			{"i": "strings", "arp": "..2...3...2...1.", "len": 1.2, "g": 0.28, "oct": 12, "lp": 2400.0, "attack": 0.012, "pan": 0.35, "on": "0111"},
			{"i": "tom", "beat": "x..x..x.x..x..xo", "g": 0.52, "tone": 66.0},
			{"i": "tom", "beat": "....x.......x.xx", "g": 0.32, "tone": 112.0, "pan": 0.3},
			{"i": "kick", "beat": "x.......x.......", "g": 0.55},
			{"i": "snare", "beat": "............o.oo", "g": 0.28, "on": "0101"},
			{"i": "bass", "line": "r.......r.......", "len": 7, "g": 0.42, "lp": 360.0},
			{"i": "strings", "tune": {"B": [[0, 74, 3], [3, 72, 1], [4, 76, 4], [8, 77, 3], [11, 76, 1], [12, 73, 4]], "C": [[0, 79, 3], [3, 77, 1], [4, 77, 4], [8, 76, 2], [10, 79, 2], [12, 81, 4]]}, "g": 0.26, "lp": 2600.0, "attack": 0.05},
			{"i": "crash", "beat": "x...............................................................", "g": 0.22, "on": "0101"},
		]},
	# ---------------------------------------------------------------- nights with company
	"hollow": {"bpm": 58, "loud": 0.73, "form": ["A", "B", "A", "C"], "room": [0.53, 0.55, 0.5],
		"chords": {"A": [[40, 52, 55, 59], [40, 52, 55, 59], [36, 52, 55, 60], [38, 54, 57, 62]], "B": [[45, 52, 57, 60], [40, 52, 55, 59], [41, 53, 57, 60], [47, 54, 57, 63]], "C": [[36, 52, 55, 59], [35, 51, 54, 59], [40, 52, 55, 59], [40, 52, 54, 59]]},
		"layers": [
			{"i": "pad", "hold": true, "g": 0.34, "lp": 480.0},
			{"i": "wind", "beat": "x...............................", "g": 0.20},
			{"i": "ep", "tune": {"A": [[1, 71, 2], [3, 67, 2], [6, 66, 2], [9, 67, 2], [13, 69, 3]], "B": [[0, 72, 2], [3, 71, 2], [8, 69, 2], [10, 65, 2], [13, 66, 3]], "C": [[2, 71, 3], [6, 75, 2], [9, 71, 2], [12, 66, 4]]}, "g": 0.40},
			{"i": "sub", "line": "r...............", "len": 15, "g": 0.42, "oct": 0},
			{"i": "glass", "arp": "..............3.................", "g": 0.14, "oct": 24, "pan": -0.6, "on": "0111"},
		]},
	"crypt": {"bpm": 84, "loud": 0.82, "form": ["A", "A", "B", "A"], "room": [0.36, 0.46, 0.34],
		"chords": {"A": [[45, 52, 57, 60], [44, 52, 56, 59], [43, 52, 55, 58], [42, 51, 54, 57]], "B": [[41, 53, 56, 60], [40, 52, 56, 59], [45, 52, 57, 60], [40, 50, 56, 59]]},
		"layers": [
			{"i": "pluck", "arp": "0...1...2...3...", "g": 0.44, "oct": 0, "pan": -0.2},
			{"i": "glass", "tune": {"A": [[2, 76, 1], [3, 72, 1], [6, 75, 1], [7, 71, 1], [10, 74, 1], [11, 70, 1], [14, 73, 1], [15, 69, 1]], "B": [[0, 80, 1.5], [2, 77, 1.5], [4, 76, 3], [8, 81, 1.5], [10, 76, 1.5], [12, 74, 1.5], [14, 71, 2]]}, "g": 0.22, "pan": 0.3, "on": "0111"},
			{"i": "strings", "hold": true, "g": 0.26, "lp": 800.0, "on": "0111"},
			{"i": "tom", "beat": "x.......o..o....", "g": 0.40, "tone": 54.0},
			{"i": "shaker", "beat": "....o.......o...", "g": 0.07, "pan": 0.5},
			{"i": "sub", "line": "r.......r.......", "len": 7, "g": 0.4, "oct": -12},
		]},
	# ---------------------------------------------------------------- they're coming
	"gather": {"bpm": 72, "rise": true, "loud": 0.64, "form": ["A", "B"], "room": [0.47, 0.5, 0.4],
		"chords": {"A": [[38, 50, 51, 57], [38, 50, 51, 57], [39, 51, 52, 58], [39, 51, 52, 58]], "B": [[40, 52, 53, 59], [41, 53, 54, 60], [42, 54, 55, 61], [44, 56, 57, 63]]},
		"layers": [
			{"i": "sub", "line": "r...............", "len": 15, "g": 0.5},
			{"i": "strings", "hold": true, "g": 0.42, "lp": 620.0},
			{"i": "climb", "tune": {"A": [[0, 50, 33.7], [0, 56, 33.7], [8, 63, 25.3]]}, "g": 0.40},
			{"i": "air", "tune": {"A": [[10, 60, 23.2]]}, "g": 0.42},
			{"i": "pluck", "tune": {"A": [[1, 62, 3], [1, 63, 3], [6, 57, 3], [9, 68, 3], [9, 69, 3], [13.5, 62, 2]], "B": [[1, 64, 3], [1, 65, 3], [4.5, 71, 2], [7, 70, 2], [8, 66, 2], [8, 67, 2], [11, 73, 2]]}, "g": 0.95, "pan": 0.25},
			{"i": "kick", "beat": "x..o............", "g": 0.52, "on": "10"},
			{"i": "kick", "beat": "x..o....x..o....", "g": 0.60, "on": "01"},
			{"i": "strings", "steps": "xoxoxoxoxoxoxoxo", "len": 0.9, "g": 0.13, "oct": 24, "lp": 3200.0, "attack": 0.01, "on": "01"},
			{"i": "taiko", "beat": "................................x.......x...x...x.x.x.x.xxxxxxxx", "g": 0.62, "on": "01"},
		]},
	"ticking": {"bpm": 100, "rise": true, "loud": 0.64, "form": ["A", "B", "C"], "room": [0.37, 0.45, 0.34],
		"chords": {"A": [[45, 57, 60, 63], [45, 57, 60, 63], [44, 56, 59, 63], [44, 56, 59, 62]], "B": [[45, 57, 60, 63], [46, 58, 61, 64], [47, 59, 62, 65], [48, 60, 63, 66]], "C": [[49, 61, 64, 67], [50, 62, 65, 68], [51, 63, 66, 69], [52, 64, 65, 70]]},
		"layers": [
			{"i": "rim", "beat": "x.......o.......", "g": 0.24, "pan": 0.2, "on": "100"},
			{"i": "rim", "beat": "x...o...x...o...", "g": 0.24, "pan": 0.2, "on": "010"},
			{"i": "rim", "beat": "x.o.x.o.x.o.x.o.", "g": 0.24, "pan": 0.2, "on": "001"},
			{"i": "glass", "tune": {"A": [[0, 81, 1], [1, 80.3, 1], [2.5, 76, 1.5], [6, 81, 1], [7, 80.3, 1], [8.5, 75.2, 1.5], [12, 74, 3]], "B": [[0, 81, 1], [1, 80.3, 1], [2.5, 76, 1.5], [5, 82, 1], [6, 81.3, 1], [8, 83, 1], [9, 82.3, 1], [12, 84, 1], [13, 83.3, 1]]}, "g": 0.26, "pan": -0.3},
			{"i": "strings", "hold": true, "g": 0.36, "lp": 560.0},
			{"i": "sub", "line": "r...............", "len": 15, "g": 0.42, "oct": -12},
			{"i": "climb", "tune": {"A": [[4, 45, 46.3], [4, 52, 46.3]], "B": [[8, 58, 25.3]]}, "g": 0.42},
			{"i": "air", "tune": {"B": [[8, 60, 25.3]]}, "g": 0.42},
			{"i": "bass", "line": "r.r.r.r.r.r.r.r.", "len": 1.4, "g": 0.42, "oct": -12, "lp": 260.0, "on": "001"},
			{"i": "taiko", "beat": "x...............x.......x.......x...x...x...x...x.x.x.x.xxxxxxxx", "g": 0.6, "on": "001"},
			{"i": "taiko", "beat": "x...............................x...............................", "g": 0.42, "on": "010"},
		]},
	# ---------------------------------------------------------------- they're here
	"stalker": {"bpm": 138, "loud": 0.75, "form": ["A", "A", "B", "B", "A", "C", "D", "D"], "room": [0.17, 0.3, 0.17],
		"chords": {"A": [[38, 50, 53, 57], [38, 50, 53, 57], [39, 51, 55, 58], [38, 50, 53, 56]], "B": [[34, 50, 53, 58], [33, 49, 52, 57], [38, 50, 53, 57], [36, 51, 55, 60]],
			"C": [[41, 53, 56, 60], [40, 52, 55, 58], [39, 51, 54, 58], [37, 49, 52, 55]], "D": [[38, 50, 53, 57], [39, 51, 54, 58], [41, 53, 56, 60], [42, 54, 57, 60]]},
		"layers": [
			{"i": "bass", "line": "r.rr.rr.r.rr.ruf", "len": 1.2, "g": 0.62, "oct": -12, "lp": 560.0},
			{"i": "strings", "arp": "0.0.1.0.2.0.1.0.", "len": 1.1, "g": 0.50, "lp": 1700.0, "attack": 0.012, "pan": -0.25},
			{"i": "strings", "steps": "x.....x.....x...", "len": 1.0, "g": 0.26, "oct": 12, "lp": 2800.0, "attack": 0.008, "pan": 0.3, "on": "01010011"},
			{"i": "taiko", "beat": "x..x..x...x.x...", "g": 0.62},
			{"i": "tom", "beat": "....o.oo....ooxx", "g": 0.40, "tone": 92.0, "pan": 0.3, "on": "01110111"},
			{"i": "kick", "beat": "x.......x.......", "g": 0.50, "on": "11111011"},
			{"i": "snare", "beat": "....x.......x..o", "g": 0.30, "on": "00110011"},
			{"i": "clang", "beat": "............................x...", "g": 0.20, "pan": 0.45, "on": "11101111"},
			{"i": "strings", "tune": {"B": [[0, 86, 4], [0, 87, 4], [8, 85, 4], [8, 86, 4]], "D": [[0, 86, 4], [0, 87, 4], [4, 87, 4], [4, 88, 4], [8, 89, 4], [8, 90, 4], [12, 90, 4], [12, 92, 4]]}, "g": 0.10, "lp": 4200.0, "attack": 0.2},
			{"i": "glass", "tune": {"C": [[0, 80, 1], [1.5, 77, 1], [3, 76, 1], [4, 79, 1], [5.5, 76, 1], [7, 75, 1], [8, 78, 1], [9.5, 75, 1], [11, 74, 1], [12, 76, 1], [13.5, 73, 1], [15, 72, 1]]}, "g": 0.26, "pan": 0.2},
			{"i": "crash", "beat": "x...............................................................", "g": 0.24, "on": "10101010"},
		]},
	"grinder": {"bpm": 112, "loud": 0.98, "form": ["A", "A", "B", "A", "C", "C"], "room": [0.13, 0.26, 0.15],
		"chords": {"A": [[40, 52, 55, 59], [40, 52, 55, 59], [41, 53, 57, 60], [40, 52, 55, 58]], "B": [[36, 48, 52, 55], [35, 47, 51, 54], [41, 53, 57, 60], [40, 52, 56, 59]], "C": [[43, 55, 58, 62], [42, 54, 57, 60], [41, 53, 56, 60], [40, 52, 55, 58]]},
		"layers": [
			{"i": "power", "steps": "x.xx..x...xx.o..", "len": 1.6, "g": 0.34, "on": "011111"},
			{"i": "bass", "line": "r.rr..r...rr.u..", "len": 1.5, "g": 0.62, "oct": -12, "lp": 620.0},
			{"i": "kick", "beat": "x...x...x...x.x.", "g": 0.68},
			{"i": "snare", "beat": "....x.......x..o", "g": 0.44, "on": "011111"},
			{"i": "clang", "beat": "..x.....x.....x.", "g": 0.17, "pan": -0.45},
			{"i": "clang", "beat": "......x.........", "g": 0.24, "tone": 0.62, "pan": 0.45, "on": "011011"},
			{"i": "hat", "beat": "..x...x...x...x.", "g": 0.11, "open": true, "pan": 0.2, "on": "001011"},
			{"i": "strings", "hold": true, "g": 0.26, "lp": 900.0, "on": "001011"},
			{"i": "glass", "tune": {"A": [[0, 76, 1], [1.5, 77.25, 1], [3, 76, 1], [6, 71.2, 2], [8, 77, 1], [9.5, 76.25, 1], [12, 70.2, 2]], "C": [[0, 79, 1], [2, 74.2, 1], [4, 78, 1], [6, 73.2, 1], [8, 77, 1], [10, 72.2, 1], [12, 76, 1], [14, 70.2, 1]]}, "g": 0.26, "pan": 0.15},
			{"i": "strings", "tune": {"C": [[0, 91, 8], [0, 92, 8], [8, 89, 7], [8, 90, 7]]}, "g": 0.08, "lp": 4200.0, "attack": 0.5},
			{"i": "crash", "beat": "x...............................................................", "g": 0.26, "on": "101010"},
		]},
	# ---------------------------------------------------------------- the one they're afraid of
	"colossus": {"bpm": 144, "loud": 1.0, "form": ["A", "B", "A", "B", "C", "D", "A", "B"], "room": [0.27, 0.42, 0.26],
		"chords": {"A": [[38, 50, 53, 57], [34, 50, 53, 58], [43, 50, 55, 58], [45, 49, 52, 57]], "B": [[38, 50, 57, 62], [36, 52, 55, 60], [34, 53, 58, 62], [33, 49, 57, 64]],
			"C": [[38, 50, 53, 57], [38, 50, 53, 57], [39, 51, 55, 58], [39, 51, 55, 58]], "D": [[41, 53, 57, 60], [43, 55, 58, 62], [45, 57, 61, 64], [45, 57, 61, 67]]},
		"layers": [
			{"i": "choir", "hold": true, "g": 0.46, "on": "01011111"},
			{"i": "brass", "tune": {"A": [[0, 62, 1.5], [1.5, 65, 0.5], [2, 69, 2], [4, 70, 1.5], [5.5, 69, 0.5], [6, 65, 2], [8, 67, 1.5], [9.5, 65, 0.5], [10, 62, 2], [12, 64, 1.5], [13.5, 61, 0.5], [14, 57, 2]],
				"B": [[0, 74, 3], [3, 72, 1], [4, 72, 3], [7, 70, 1], [8, 70, 2], [10, 74, 2], [12, 73, 3.6]], "D": [[0, 72, 4], [4, 74, 4], [8, 76, 4], [12, 79, 3.8]]}, "g": 0.52, "pan": -0.1},
			{"i": "brass", "line": "r.......r.......", "len": 6, "g": 0.40, "oct": 0, "pan": 0.2, "on": "11110111"},
			{"i": "strings", "arp": "0012001200120012", "len": 0.9, "g": 0.34, "oct": 12, "lp": 2400.0, "attack": 0.008, "pan": -0.3, "on": "11110111"},
			{"i": "taiko", "beat": "x..x..x.x.x.x.xx", "g": 0.66, "on": "11110111"},
			{"i": "taiko", "beat": "x...............x.......x..x....", "g": 0.60, "on": "00001000"},
			{"i": "kick", "beat": "x.......x.......", "g": 0.52},
			{"i": "snare", "beat": "....x..o....x.oo", "g": 0.32, "on": "01110111"},
			{"i": "bass", "line": "r...r...r...r.r.", "len": 2.2, "g": 0.42, "oct": -12, "lp": 420.0, "on": "11110111"},
			{"i": "power", "steps": "x.......x.......", "len": 7, "g": 0.18, "on": "00010011"},
			{"i": "clang", "beat": "x...............................", "g": 0.16, "tone": 0.5, "pan": 0.4, "on": "00001100"},
			{"i": "crash", "beat": "x...............................x...............................", "g": 0.28, "on": "11110111"},
		]},
	"tyrant": {"bpm": 92, "loud": 1.08, "form": ["A", "A", "B", "C", "A", "B"], "room": [0.24, 0.38, 0.22],
		"chords": {"A": [[36, 48, 51, 55], [36, 48, 51, 55], [32, 48, 51, 56], [31, 47, 50, 55]], "B": [[41, 53, 56, 60], [32, 51, 56, 60], [37, 53, 56, 61], [31, 50, 55, 59]], "C": [[36, 48, 51, 54], [37, 49, 52, 56], [38, 50, 53, 57], [31, 47, 53, 55]]},
		"layers": [
			{"i": "power", "steps": "x..x..x.....x.x.", "len": 2.4, "g": 0.36},
			{"i": "bass", "line": "r..r..r.....r.r.", "len": 2.2, "g": 0.50, "oct": 0, "lp": 420.0},
			{"i": "kick", "beat": "x..x..x.x.x.x.xx", "g": 0.62, "on": "110011"},
			{"i": "kick", "beat": "xxxxxxxxxxxxxxxx", "g": 0.50, "on": "001000"},
			{"i": "snare", "beat": "........x.......", "g": 0.56, "on": "111011"},
			{"i": "taiko", "beat": "x.....x.....x.xx", "g": 0.58},
			{"i": "choir", "hold": true, "g": 0.46, "on": "011111"},
			{"i": "brass", "tune": {"A": [[0, 60, 2], [2, 63, 1], [3, 62, 1], [4, 60, 3], [7, 55, 1], [8, 56, 2], [10, 60, 2], [12, 59, 3.6]], "B": [[0, 65, 2], [2, 68, 2], [4, 67, 1], [5, 65, 1], [6, 63, 2], [8, 65, 2], [10, 68, 2], [12, 67, 3.6]], "C": [[0, 66, 4], [4, 68, 4], [8, 69, 4], [12, 71, 3.8]]}, "g": 0.54},
			{"i": "strings", "arp": "2.1.0.1.2.1.0.1.", "len": 1.2, "g": 0.30, "oct": 12, "lp": 2600.0, "attack": 0.008, "pan": 0.3, "on": "011011"},
			{"i": "clang", "beat": "x...............", "g": 0.16, "tone": 0.5, "pan": -0.4, "on": "000100"},
			{"i": "crash", "beat": "x...............................x...............................", "g": 0.28},
		]},
}

const STEP := {"r": 0, "t": 4, "u": 5, "f": 7, "v": 10, "o": 12}

const KEPT := "user://made"
const HOW := 1                     # one more whenever pieces are made differently: those that are kept are made again

const SPILL := 6.0                 # seconds: room for what still sounds at the end of a build-up; Sfx.RING_OUT of it is kept

const EVEN := {"taiko": 0.95, "clang": 1.0, "kick": 0.7, "tom": 0.75, "snare": 1.35, "hat": 2.6, "shaker": 3.4, "brush": 2.2, "rim": 2.4, "ride": 1.3, "crash": 1.5}      # so that "g" means about the same for all

static var halt := false           # the game is closing: whatever is being made can be dropped

var _l := PackedFloat32Array()
var _r := PackedFloat32Array()
var _n := 0
var _rng := RandomNumberGenerator.new()
var _drums := {}


## A piece's row, the game's own before the engine's. {} = there's none of that name.
static func row(id: String) -> Dictionary:
	return Registry.music_pieces.get(id, PIECES.get(id, {}))


static func seconds(id: String) -> float:
	return _long(row(id))


static func _long(p: Dictionary) -> float:
	return (p.form as Array).size() * 16.0 * 60.0 / float(p.bpm) + (Sfx.RING_OUT if p.get("rise", false) == true else 0.0)


## What's wrong with a piece, for the data checks.
static func problems(id: String, p: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for s: String in p.get("form", []):
		if (p.get("chords", {}) as Dictionary).get(s, []).size() != 4:
			out.append("%s: section %s needs four chords" % [id, s])
	for l: Dictionary in p.get("layers", []):
		if not ["hold", "steps", "arp", "line", "tune", "beat"].any(func(k: String) -> bool: return l.has(k)):
			out.append("%s: a %s with nothing to play" % [id, l.get("i", "?")])
		for k: String in ["steps", "arp", "line", "beat"]:
			if l.has(k) and str(l[k]).length() % 16 != 0:
				out.append("%s: a pattern of %d steps, which should be 16 or a multiple: %s" % [id, str(l[k]).length(), l[k]])
		if l.has("on") and str(l.on).length() != (p.form as Array).size():
			out.append("%s: \"on\" needs one figure for each part of the form" % id)
	return out


## `small`: packed to a fifth of its size. Not for a file: what's packed can't be saved as one.
static func render(id: String, small := true) -> AudioStreamWAV:
	return MusicPieces.new()._render(row(id), small)


## The same, but it's only worked out once on each computer: that takes a few seconds, and reading it back none. Kept in user://made,
## under a name that changes with the piece and with how pieces are made.
static func kept(id: String) -> AudioStreamWAV:
	var p := row(id)
	var file := "%s/%s_%08x.qoa" % [KEPT, id, hash([p, HOW])]
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_QOA
	out.mix_rate = RATE
	out.stereo = true
	out.loop_mode = AudioStreamWAV.LOOP_FORWARD if p.get("rise", false) != true else AudioStreamWAV.LOOP_DISABLED
	out.loop_end = int(_long(p) * RATE)
	if FileAccess.file_exists(file):
		out.data = FileAccess.get_file_as_bytes(file)
		if out.data.size() > 1000:
			return out
	out = render(id)
	if out and out.format == AudioStreamWAV.FORMAT_QOA:
		store(file, id).store_buffer(out.data)
	return out


## Opens a file of what has been made, and throws away what `id` was before. (A disk that can't be written to: a file nobody keeps.)
static func store(file: String, id: String) -> FileAccess:
	DirAccess.make_dir_recursive_absolute(KEPT)
	for f in DirAccess.get_files_at(KEPT):
		if f.begins_with(id + "_") and f.trim_prefix(id + "_").length() == 12:
			DirAccess.remove_absolute(KEPT + "/" + f)
	var to := FileAccess.open(file, FileAccess.WRITE)
	return to if to else FileAccess.create_temp(FileAccess.WRITE)


func _render(p: Dictionary, small := true) -> AudioStreamWAV:
	var beat := 60.0 / float(p.bpm)
	var form: Array = p.form
	var rise: bool = p.get("rise", false) == true
	_n = int((form.size() * 16 * beat + (SPILL if rise else 0.0)) * RATE)
	_l.resize(_n)
	_r.resize(_n)
	_rng.seed = hash(str(p.chords))
	for l: Dictionary in p.layers:
		var on := str(l.get("on", ""))
		for s in form.size():
			if halt:
				return null
			if on == "" or on[s] == "1":
				_layer(l, p, str(form[s]), s * 16, beat)
	_room(p.get("room", []))
	if rise and not halt:
		_swell(_n - int(SPILL * RATE))
	return _done(small, float(p.get("loud", 1.0)), not rise)


## From almost nothing to all there is at `top`, and then it's soon over.
func _swell(top: int) -> void:
	_n = top + int(Sfx.RING_OUT * RATE)
	for i in _n:
		var x := float(i) / top
		var g := pow(10.0, (-15.0 * maxf(1.0 - x, 0.0)) / 20.0) * minf(i * 0.0001, 1.0)
		if i > top:
			g *= pow(1.0 - float(i - top) / (_n - top), 2.0) * 0.6
		_l[i] *= g
		_r[i] *= g
	_l.resize(_n)
	_r.resize(_n)


## One layer through one section (four bars), which begins at beat `from`.
func _layer(l: Dictionary, p: Dictionary, section: String, from: int, beat: float) -> void:
	var chords: Array = p.chords[section]
	var oct := float(l.get("oct", 0))
	var swing := float(p.get("swing", 0.0))
	var long := float(l.get("len", 2.0)) * beat * 0.25
	if l.has("tune"):
		for note: Array in (l.tune as Dictionary).get(section, []):
			_play(l, (from + float(note[0])) * beat, float(note[2]) * beat * 0.95, float(note[1]) + oct, 1.0)
		return
	if l.has("hold") and l.i == "choir":
		for b in 4:
			_choir((from + b * 4) * beat, beat * 4.0, (chords[b] as Array).slice(1), float(l.get("g", 0.3)), oct)
		return
	if l.has("hold"):
		for b in 4:
			for i in (chords[b] as Array).size():
				_play(l, (from + b * 4) * beat, beat * 4.0, float(chords[b][i]) + oct, 0.62, (i - 1.5) * 0.28)
		return
	var how := "steps" if l.has("steps") else ("arp" if l.has("arp") else ("line" if l.has("line") else "beat"))
	var pat := str(l[how])
	for i in 64:
		var c := pat[i % pat.length()]
		if c == ".":
			continue
		var at := (from + i * 0.25 + (swing * 0.25 if i % 4 == 2 else 0.0)) * beat + _rng.randf_range(0.0, 0.006)
		var soft := (0.55 if how in ["steps", "beat"] and c == "o" else 1.0) * _rng.randf_range(0.9, 1.05) * (1.0 if i % 4 == 0 else 0.9)
		var ch: Array = chords[i / 16]
		match how:
			"steps":
				for k in ch.size():
					_play(l, at + k * 0.004, long, float(ch[k]) + oct, soft * 0.62, (k - 1.5) * 0.2)
			"arp":
				var k := int(c)
				_play(l, at, long, float(ch[k % ch.size()]) + 12.0 * (k / ch.size()) + oct, soft)
			"line":
				var up: int = STEP[c]
				if c == "t" and not ch.any(func(x: int) -> bool: return posmod(x - int(ch[0]), 12) == 4):
					up = 3                                 # a minor chord
				if c == "v" and ch.any(func(x: int) -> bool: return posmod(x - int(ch[0]), 12) == 11):
					up = 11
				_play(l, at, long, float(ch[0]) + up + oct, soft)
			_:
				_hit(l, at, soft)


# ------------------------------------------------------------------ instruments

func _play(l: Dictionary, at: float, long: float, note: float, soft: float, aside := 0.0) -> void:
	var f := 440.0 * pow(2.0, (note - 69.0) / 12.0)
	var g := float(l.get("g", 0.3)) * soft
	var pan := clampf(float(l.get("pan", 0.0)) + aside, -0.9, 0.9)
	match str(l.i):
		"pad": _saws(at, long * 1.02, f, g * 0.34, pan, float(l.get("lp", 900.0)), 0.9, 1.4, 0.0045)
		"strings": _saws(at, long, f, g * 0.36, pan, float(l.get("lp", 1200.0)), float(l.get("attack", 0.35)), 0.5 if float(l.get("attack", 0.35)) > 0.1 else 0.09, 0.003)
		"lead": _saws(at, long, f, g * 0.55, pan, 3000.0, 0.012, 0.12, 0.0025, 5.2)
		"glass": _glass(at, f, g * 0.8, pan)
		"ep": _ep(at, long, f, g * 0.56, pan)
		"pluck": _string(at, f, g * 0.75, pan, 0.996, 0.55)
		"upright": _string(at, f, g * 0.95, pan, 0.991, 0.30)
		"sub": _sub(at, long, f, g * 0.21)
		"bass": _bass(at, long, f, g * 0.40, float(l.get("lp", 500.0)))
		"power": _power(at, long, f, g * 0.30, pan)
		"brass": _brass(at, long, f, g * 0.42, pan)
		"choir": _choir(at, long, [note], g, 0.0)
		"climb": _climb(at, long, f, g * 0.30)
		"air": _air(at, long, g * 0.5)


## Two saws a little apart, one more to the left and one more to the right, through a filter that breathes.
func _saws(at: float, long: float, f: float, g: float, pan: float, lp: float, attack: float, release: float, apart: float, vib := 0.0) -> void:
	var from := int(at * RATE)
	var last := int((long + release) * RATE)
	var a := _rng.randf()
	var b := _rng.randf()
	var sa := f * (1.0 - apart) / RATE
	var sb := f * (1.0 + apart) / RATE
	var y1 := 0.0
	var y2 := 0.0
	var z1 := 0.0
	var z2 := 0.0
	var gl := g * (1.0 - maxf(pan, 0.0))
	var gr := g * (1.0 + minf(pan, 0.0))
	var up := 1.0 / maxf(attack * RATE, 1.0)
	var hold := long * RATE
	var down := 1.0 / maxf(release * RATE, 1.0)
	var k := 0.0
	var bend := 1.0
	for i in last:
		if i & 63 == 0:                   # what moves slowly needn't be worked out for every sample
			var t := float(i) / RATE
			k = 1.0 - exp(-TAU * lp * (1.0 + 0.25 * sin(t * 1.7 + a * 6.0)) / RATE)
			bend = 1.0 + 0.004 * sin(t * vib * TAU) * minf(t * 3.0, 1.0) if vib > 0.0 else 1.0
		a = fmod(a + sa * bend, 1.0)
		b = fmod(b + sb * bend, 1.0)
		y1 += (a * 2.0 - 1.0 - y1) * k
		z1 += (y1 - z1) * k
		y2 += (b * 2.0 - 1.0 - y2) * k
		z2 += (y2 - z2) * k
		var env := minf(i * up, 1.0)
		if i > hold:
			env *= maxf(1.0 - (i - hold) * down, 0.0)
		var j := (from + i) % _n
		_l[j] += (z1 * 0.75 + z2 * 0.25) * env * gl
		_r[j] += (z2 * 0.75 + z1 * 0.25) * env * gr


## A small bell.
func _glass(at: float, f: float, g: float, pan: float) -> void:
	var from := int(at * RATE)
	var ph := 0.0
	var step := TAU * f / RATE
	var e1 := 1.0
	var e2 := 0.45
	var e3 := 0.22
	var d1 := exp(-2.6 / RATE)
	var d2 := exp(-5.0 / RATE)
	var d3 := exp(-11.0 / RATE)
	var high := 0.0 if f * 5.4 > RATE * 0.45 else 1.0
	for i in int(2.0 * RATE):
		ph += step
		e1 *= d1
		e2 *= d2
		e3 *= d3
		var v := (sin(ph) * e1 + sin(ph * 2.756) * e2 + sin(ph * 5.404) * e3 * high) * g * minf(i * 0.01, 1.0)
		var j := (from + i) % _n
		_l[j] += v * (0.7 - pan * 0.5)
		_r[j] += v * (0.7 + pan * 0.5)


## An electric piano: soft, with a bit of bite at the start.
func _ep(at: float, long: float, f: float, g: float, pan: float) -> void:
	var from := int(at * RATE)
	var rel := int(0.28 * RATE)
	var hold := int(long * RATE)
	var ph := 0.0
	var step := TAU * f / RATE
	var e := 1.0
	var bite := 1.5
	var tine := 0.22
	var d := exp(-1.5 / RATE)
	var db := exp(-7.0 / RATE)
	var dt := exp(-16.0 / RATE)
	for i in hold + rel:
		ph += step
		e *= d
		bite *= db
		tine *= dt
		var v := (sin(ph + sin(ph) * bite) + sin(ph * 14.0) * tine * (1.0 if f < 700.0 else 0.0)) * e * g * minf(i * 0.008, 1.0)
		if i > hold:
			v *= 1.0 - float(i - hold) / rel
		var j := (from + i) % _n
		var sway := 0.12 * sin(i * 0.00098)
		_l[j] += v * (0.7 - pan * 0.5 + sway)
		_r[j] += v * (0.7 + pan * 0.5 - sway)


## A string that's plucked: noise that runs round a line as long as the string and gets duller each time.
func _string(at: float, f: float, g: float, pan: float, keep: float, bright: float) -> void:
	var from := int(at * RATE)
	var round_ := RATE / f - 0.5
	var size := int(round_) + 2
	var line := PackedFloat32Array()
	line.resize(size)
	var y := 0.0
	for i in size:
		y += (_rng.randf_range(-1.0, 1.0) - y) * bright
		line[i] = y
	var w := 0
	var whole := int(round_)
	var part := round_ - whole
	var was := 0.0
	var last := int(minf(3.2, 1.0 + 260.0 / f) * RATE)
	for i in last:
		var i0 := (w - whole + size * 2) % size
		var i1 := (i0 - 1 + size) % size
		var v := lerpf(line[i0], line[i1], part)
		var x := (v + was) * 0.5 * keep
		was = v
		line[w] = x
		w = (w + 1) % size
		v *= g * minf((last - i) * 0.0004, 1.0)
		var j := (from + i) % _n
		_l[j] += v * (0.7 - pan * 0.5)
		_r[j] += v * (0.7 + pan * 0.5)


func _sub(at: float, long: float, f: float, g: float) -> void:
	var from := int(at * RATE)
	var hold := int(long * RATE)
	var rel := int(0.2 * RATE)
	var ph := 0.0
	var step := TAU * f / RATE
	for i in hold + rel:
		ph += step
		var v := (sin(ph) + 0.18 * sin(ph * 2.0)) * g * minf(i * 0.0012, 1.0)
		if i > hold:
			v *= 1.0 - float(i - hold) / rel
		var j := (from + i) % _n
		_l[j] += v
		_r[j] += v


## A bass that opens at the start of every note and closes again.
func _bass(at: float, long: float, f: float, g: float, lp: float) -> void:
	var from := int(at * RATE)
	var hold := int(long * RATE)
	var rel := int(0.05 * RATE)
	var ph := 0.0
	var step := f / RATE
	var y := 0.0
	var z := 0.0
	var k := 0.0
	for i in hold + rel:
		if i & 31 == 0:
			k = 1.0 - exp(-TAU * lp * (1.0 + 3.2 * exp(-9.0 * i / RATE)) / RATE)
		ph = fmod(ph + step, 1.0)
		y += (ph * 2.0 - 1.0 - y) * k
		z += (y - z) * k
		var v := tanh(z * 2.2 + sin(ph * TAU) * 0.55) * g * minf(i * 0.006, 1.0)
		if i > hold:
			v *= 1.0 - float(i - hold) / rel
		var j := (from + i) % _n
		_l[j] += v
		_r[j] += v


## A guitar through an amplifier that's too small for it.
func _power(at: float, long: float, f: float, g: float, pan: float) -> void:
	var from := int(at * RATE)
	var hold := int(long * RATE)
	var rel := int(0.06 * RATE)
	var a := _rng.randf()
	var b := _rng.randf()
	var sa := f * 0.998 / RATE
	var sb := f * 1.0035 / RATE
	var ya := 0.0
	var yb := 0.0
	var za := 0.0
	var zb := 0.0
	var k := 1.0 - exp(-TAU * 2300.0 / RATE)
	for i in hold + rel:
		a = fmod(a + sa, 1.0)
		b = fmod(b + sb, 1.0)
		var e := 1.0 - 0.35 * minf(float(i) / RATE * 2.0, 1.0)
		ya += (tanh((a * 2.0 - 1.0) * 4.0 * e) - ya) * k
		yb += (tanh((b * 2.0 - 1.0) * 4.0 * e) - yb) * k
		za += (ya - za) * k
		zb += (yb - zb) * k
		var env := g * minf(i * 0.004, 1.0)
		if i > hold:
			env *= 1.0 - float(i - hold) / rel
		var j := (from + i) % _n
		_l[j] += (za * 0.85 + zb * 0.15) * env * (1.0 - maxf(pan, 0.0) * 0.5)
		_r[j] += (zb * 0.85 + za * 0.15) * env * (1.0 + minf(pan, 0.0) * 0.5)


## Horns, a few of them: they need a moment, then they open up.
func _brass(at: float, long: float, f: float, g: float, pan: float) -> void:
	var from := int(at * RATE)
	var hold := int(long * RATE)
	var rel := int(0.14 * RATE)
	var ph := [_rng.randf(), _rng.randf(), _rng.randf()]
	var a: float = ph[0]
	var b: float = ph[1]
	var c: float = ph[2]
	var sa := f * 0.9965 / RATE
	var sb := f / RATE
	var sc := f * 1.004 / RATE
	var y := 0.0
	var z := 0.0
	var k := 0.0
	for i in hold + rel:
		if i & 31 == 0:
			var t := float(i) / RATE
			var open := minf(t * 14.0, 1.0) * (0.55 + 0.45 * exp(-t * 2.6))
			k = 1.0 - exp(-TAU * (260.0 + minf(f * 6.5, 3600.0) * open) / RATE)
		a = fmod(a + sa, 1.0)
		b = fmod(b + sb, 1.0)
		c = fmod(c + sc, 1.0)
		y += ((a + b + c) * 0.667 - 1.0 - y) * k
		z += (y - z) * k
		var v := tanh(z * 2.4) * g * minf(i * 0.0011, 1.0)
		if i > hold:
			v *= 1.0 - float(i - hold) / rel
		var j := (from + i) % _n
		_l[j] += v * (0.75 - pan * 0.5)
		_r[j] += v * (0.75 + pan * 0.5)


## People who sing "ah", a whole chord at once: saws that waver, through the three notes a mouth has of its own.
func _choir(at: float, long: float, notes: Array, g: float, oct: float) -> void:
	var from := int(at * RATE)
	var last := int((long + 0.45) * RATE)
	for ear in 2:
		var buf := PackedFloat32Array()
		buf.resize(last)
		for n: float in notes:
			for who in 2:
				var step := 440.0 * pow(2.0, (n + oct - 69.0) / 12.0) * _rng.randf_range(0.994, 1.006) / RATE
				var ph := _rng.randf()
				var slow := _rng.randf_range(4.6, 5.8) * TAU / RATE
				var shift := _rng.randf() * TAU
				var bend := 1.0
				for i in last:
					if i & 63 == 0:
						bend = 1.0 + 0.0065 * sin(i * slow + shift)
					ph = fmod(ph + step * bend, 1.0)
					buf[i] += ph * 2.0 - 1.0
		var many := g * 0.62 / sqrt(notes.size() * 2.0)
		var f1 := 2.0 * sin(PI * (640.0 if ear == 0 else 670.0) / RATE)
		var f2 := 2.0 * sin(PI * (1090.0 if ear == 0 else 1050.0) / RATE)
		var f3 := 2.0 * sin(PI * 2650.0 / RATE)
		var l1 := 0.0
		var b1 := 0.0
		var l2 := 0.0
		var b2 := 0.0
		var l3 := 0.0
		var b3 := 0.0
		var hold := long * RATE
		for i in last:
			var x := buf[i]
			l1 += f1 * b1
			b1 += f1 * (x - l1 - 0.22 * b1)
			l2 += f2 * b2
			b2 += f2 * (x - l2 - 0.16 * b2)
			l3 += f3 * b3
			b3 += f3 * (x - l3 - 0.2 * b3)
			var env := minf(i * 0.00026, 1.0) * many
			if i > hold:
				env *= maxf(1.0 - (i - hold) / (last - hold), 0.0)
			var j := (from + i) % _n
			var v := (b1 * 0.32 + b2 * 0.17 + b3 * 0.07 + l1 * 0.12) * env
			if ear == 0:
				_l[j] += v
			else:
				_r[j] += v


## Strings that slide up an octave, slowly and then faster, and tremble more and more.
func _climb(at: float, long: float, f: float, g: float) -> void:
	var from := int(at * RATE)
	var last := int(long * RATE)
	var ph := PackedFloat32Array([_rng.randf(), _rng.randf(), _rng.randf()])
	var a := ph[0]
	var b := ph[1]
	var c := ph[2]
	var step := 0.0
	var k := 0.0
	var amp := 0.0
	var shake := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in last:
		if i & 63 == 0:
			var x := float(i) / last
			step = f * pow(2.0, x * x) / RATE
			k = 1.0 - exp(-TAU * (350.0 + 4200.0 * x * x) / RATE)
			shake += (5.0 + 9.0 * x) * TAU * 64.0 / RATE
			amp = g * (0.35 + 0.65 * x) * (1.0 - 0.45 * x * (0.5 + 0.5 * sin(shake))) * minf(i * 0.00003, 1.0) * minf((last - i) * 0.002, 1.0)
		a = fmod(a + step * 0.995, 1.0)
		b = fmod(b + step * 1.006, 1.0)
		c = fmod(c + step * 1.0595, 1.0)         # a half-tone off: that's what hurts
		y1 += (a * 2.0 - 1.0 + (c * 2.0 - 1.0) * 0.6 - y1) * k
		y2 += (b * 2.0 - 1.0 + (c * 2.0 - 1.0) * 0.6 - y2) * k
		var j := (from + i) % _n
		_l[j] += y1 * amp
		_r[j] += y2 * amp


## A wind that comes closer and closer.
func _air(at: float, long: float, g: float) -> void:
	var from := int(at * RATE)
	var last := int(long * RATE)
	var y1 := 0.0
	var y2 := 0.0
	var z1 := 0.0
	var z2 := 0.0
	var k := 0.0
	var amp := 0.0
	for i in last:
		if i & 63 == 0:
			var x := float(i) / last
			k = 1.0 - exp(-TAU * (300.0 + 5200.0 * x * x * x) / RATE)
			amp = g * x * x * minf((last - i) * 0.002, 1.0)
		y1 += (_rng.randf_range(-1.0, 1.0) - y1) * k
		y2 += (_rng.randf_range(-1.0, 1.0) - y2) * k
		z1 += (y1 - z1) * 0.03
		z2 += (y2 - z2) * 0.03
		var j := (from + i) % _n
		_l[j] += (y1 - z1) * amp
		_r[j] += (y2 - z2) * amp


# ------------------------------------------------------------------ drums

func _hit(l: Dictionary, at: float, soft: float) -> void:
	var what := str(l.i)
	var key := "%s %s %s" % [what, l.get("tone", ""), l.get("open", "")]
	if not _drums.has(key):
		_drums[key] = _drum(what, l)
	var d: PackedFloat32Array = _drums[key]
	var from := int(at * RATE)
	var g := float(l.get("g", 0.3)) * soft * float(EVEN.get(what, 1.0))
	var pan := float(l.get("pan", 0.0))
	var gl := g * (1.0 - maxf(pan, 0.0) * 0.8)
	var gr := g * (1.0 + minf(pan, 0.0) * 0.8)
	for i in d.size():
		var j := (from + i) % _n
		_l[j] += d[i] * gl
		_r[j] += d[i] * gr


func _drum(what: String, l: Dictionary) -> PackedFloat32Array:
	var long: float = {"kick": 0.34, "snare": 0.26, "hat": 0.30 if l.get("open") == true else 0.06, "shaker": 0.09, "brush": 0.22, "rim": 0.06, "tom": 0.5, "ride": 0.5, "crash": 2.2, "taiko": 1.1, "clang": 1.4, "wind": 14.0}.get(what, 0.2)
	var out := PackedFloat32Array()
	out.resize(int(long * RATE))
	var ph := 0.0
	var low := 0.0
	var was := 0.0
	var high := 0.0
	var tone := float(l.get("tone", 80.0))
	for i in out.size():
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match what:
			"kick":
				ph += (46.0 + 130.0 * exp(-t * 34.0)) / RATE
				v = tanh(sin(ph * TAU) * 1.6) * exp(-t * 11.0) + x * exp(-t * 220.0) * 0.35
			"snare":
				ph += (185.0 + 70.0 * exp(-t * 40.0)) / RATE
				high = 0.86 * (high + x - was)
				was = x
				low += (high - low) * 0.7
				v = sin(ph * TAU) * exp(-t * 26.0) * 0.55 + low * exp(-t * 17.0) * 0.75
			"tom":
				ph += (tone * (1.0 + 0.6 * exp(-t * 18.0))) / RATE
				low += (x - low) * 0.1
				v = sin(ph * TAU) * exp(-t * 7.5) + low * exp(-t * 30.0) * 0.8
			"hat", "ride", "crash", "shaker":
				high = 0.55 * (high + x - was)
				was = x
				var ring := 0.0
				if what != "shaker":
					ring = (signf(sin(t * TAU * 3170.0)) + signf(sin(t * TAU * 4430.0)) + signf(sin(t * TAU * 5510.0))) * (0.05 if what != "ride" else 0.11)
				var fall: float = {"hat": 70.0 if l.get("open") != true else 13.0, "ride": 9.0, "crash": 2.4, "shaker": 42.0}[what]
				v = (high * 0.9 + ring) * exp(-t * fall) * (minf(t * 90.0, 1.0) if what == "shaker" else 1.0)
			"brush":
				low += (x - low) * 0.5
				high = 0.8 * (high + low - was)
				was = low
				v = high * minf(t * 60.0, 1.0) * exp(-t * 15.0)
			"taiko":
				ph += (54.0 * (1.0 + 0.9 * exp(-t * 26.0))) / RATE
				low += (x - low) * 0.16
				v = tanh(sin(ph * TAU) * 1.5) * exp(-t * 4.6) + low * exp(-t * 38.0) * 1.6 + x * exp(-t * 260.0) * 0.4
			"clang":
				ph = t * TAU * float(l.get("tone", 1.0))
				v = (sin(ph * 431.0) * exp(-t * 3.6) + sin(ph * 893.0) * exp(-t * 5.5) * 0.8 + sin(ph * 1457.0) * exp(-t * 8.0) * 0.7 + sin(ph * 2311.0) * exp(-t * 13.0) * 0.6 + x * exp(-t * 90.0) * 0.7) * 0.45
			"rim":
				ph += 1720.0 / RATE
				v = sin(ph * TAU) * exp(-t * 95.0) + x * exp(-t * 300.0) * 0.5
			"wind":
				var swell := sin(PI * t / long)
				low += (x - low) * (0.012 + 0.03 * swell)
				high += (low - high) * 0.1
				v = high * swell * swell * 7.0
		out[i] = v * minf((out.size() - i) * 0.004, 1.0)
	return out


# ------------------------------------------------------------------ and out

## The room it's played in: four echoes that don't fit each other, two for each ear. Twice round, so that the end is heard at the start.
func _room(r: Array) -> void:
	if r.size() < 3 or halt:
		return
	var back := float(r[1])
	var wet := float(r[2])
	for ear in 2:
		var buf := _l if ear == 0 else _r
		var other := _r if ear == 0 else _l
		var d1 := int(float(r[0]) * RATE * (1.0 if ear == 0 else 1.13))
		var d2 := int(float(r[0]) * RATE * (0.37 if ear == 0 else 0.43))
		var a := PackedFloat32Array()
		a.resize(d1)
		var b := PackedFloat32Array()
		b.resize(d2)
		var y := 0.0
		var ia := 0
		var ib := 0
		var out := PackedFloat32Array()
		out.resize(_n)
		var early := maxi(_n - RATE * 4, 0)
		for go in 2:
			for i in range(early if go == 0 else 0, _n):
				var x := buf[i] * 0.75 + other[i] * 0.25
				var va := a[ia]
				var vb := b[ib]
				y += ((va + vb) * 0.5 - y) * 0.35                  # each time round it's duller
				a[ia] = x + y * back
				b[ib] = x + vb * back * 0.7
				ia += 1
				if ia == d1:
					ia = 0
				ib += 1
				if ib == d2:
					ib = 0
				if go == 1:
					out[i] = y * wet
		if ear == 0:
			_wet = out
		else:
			for i in _n:
				_l[i] += _wet[i]
				_r[i] += out[i]
	_wet = PackedFloat32Array()


var _wet := PackedFloat32Array()


## Brought to the same loudness as the others (as the ear has it: low notes count for less), or to "loud" of that, and packed
## small (a fifth of its size) where that works.
func _done(small: bool, loud: float, round_: bool) -> AudioStreamWAV:
	if halt:
		return null
	var sum := 0.0
	var k := exp(-TAU * 160.0 / RATE)
	var y1 := 0.0
	var y2 := 0.0
	var x1 := 0.0
	var x2 := 0.0
	for i in _n:
		var x := (_l[i] + _r[i]) * 0.5
		y1 = k * (y1 + x - x1)
		x1 = x
		y2 = k * (y2 + y1 - x2)
		x2 = y1
		sum += y2 * y2
	var g := LOUD * loud / maxf(sqrt(sum / _n), 0.0001)
	var bytes := PackedByteArray()
	bytes.resize(_n * 4)
	for i in _n:
		bytes.encode_s16(i * 4, int(tanh(_l[i] * g) * 32000.0))
		bytes.encode_s16(i * 4 + 2, int(tanh(_r[i] * g) * 32000.0))
	var head := PackedByteArray()
	head.resize(44)
	for s: Array in [["RIFF", 0], ["WAVE", 8], ["fmt ", 12], ["data", 36]]:
		for i in 4:
			head[int(s[1]) + i] = str(s[0]).unicode_at(i)
	head.encode_u32(4, 36 + bytes.size())
	head.encode_u32(16, 16)
	head.encode_u16(20, 1)
	head.encode_u16(22, 2)
	head.encode_u32(24, RATE)
	head.encode_u32(28, RATE * 4)
	head.encode_u16(32, 4)
	head.encode_u16(34, 16)
	head.encode_u32(40, bytes.size())
	head.append_array(bytes)
	var out := AudioStreamWAV.load_from_buffer(head, {"compress/mode": 2 if small else 0, "edit/loop_mode": 2 if round_ else 1, "edit/loop_begin": 0, "edit/loop_end": _n})
	if out == null or out.get_length() < 1.0:
		out = AudioStreamWAV.new()
		out.format = AudioStreamWAV.FORMAT_16_BITS
		out.mix_rate = RATE
		out.stereo = true
		out.data = bytes
	out.loop_mode = AudioStreamWAV.LOOP_FORWARD if round_ else AudioStreamWAV.LOOP_DISABLED
	out.loop_begin = 0
	out.loop_end = _n
	return out
