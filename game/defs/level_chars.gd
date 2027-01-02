extends RefCounted
## Game-owned level characters (BERT-FORGE §10.3). The engine refuses any that collide with a
## core character (see LevelData.CORE). Pick variants per cell in the sidecar "opts".

const ENEMY_FOR := {
	"e": "trooper", "g": "gunner", "m": "marksman", "u": "brute",
	"k": "skitter", "w": "warden", "t": "sentry", "i": "mortar",
	"4": "repo_man", "5": "repo_shot", "6": "bruiser", "]": "pumpkeeper",
	"ß": "steward", "ü": "usher", "þ": "porter", "π": "purser", "æ": "tender", "ð": "duty_officer",
}

const PICKUP_FOR := {
	"7": "pistol", "M": "smg", "G": "shotgun", "Q": "rifle", "Y": "rail",
	"A": "plasma", "C": "crossbow", "F": "grenade_launcher", "U": "rocket",
	"8": "hammer", "9": "arc_staff", "I": "blade",
}

const PROP_FOR := {
	"b": "crate", "q": "server_rack", "d": "desk", "v": "vending_machine", "o": "planter",
	"r": "locker", "f": "fridge", "n": "bed", "j": "job_board", "y": "counter", "p": "couch",
	"z": "table", "0": "crate_stack",
}
