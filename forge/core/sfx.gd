extends Node
## Sfx: pooled sound, audio buses, muffle, voice and music (BERT-FORGE §13.2).
## Every key has a synthesized fallback (no audio files needed). Drop a recorded clip in
## res://game/assets/sfx/<key>.ogg or .wav and it is used instead; <key>_2, <key>_3... are more takes of the same.
## A key can say how high it's played: "smg*1.2". A game's own recipes, pieces of music and lists: its sounds table (§13.2).

signal subtitle_requested(text: String, seconds: float)
## A sound begins that can be heard from here: `at` is null for one without a place, `db` how loud it is at the ears.
signal sounded(key: String, at: Variant, db: float)

const RATE := 22050
const SFX_DIR := "res://game/assets/sfx"
const MUSIC_DIR := "res://game/assets/music"
## The same two again, for files that mustn't go into a repository others can read: git leaves this folder alone (docs/SHIPPING.md §5).
const LOCAL_SFX := "res://game/assets/local/sfx"
const LOCAL_MUSIC := "res://game/assets/local/music"
const EXTS := ["ogg", "wav", "mp3"]
const POOL_2D := 24
const POOL_3D := 40

## Synth recipes: layers, described in SoundSynth.
const RECIPES := {
	# --- guns: the crack, the body, the thump, what moves inside them, and what comes back from the walls
	"pistol": [{"w": "noise", "d": 0.05, "g": 0.9, "hp": 1800, "decay": 90}, {"w": "noise", "d": 0.24, "g": 1.0, "lp": 6500, "lp1": 900, "decay": 22, "drive": 2.0}, {"w": "sine", "f0": 215, "f1": 58, "d": 0.14, "g": 0.9, "decay": 22, "drive": 1.5}, {"w": "noise", "ring": 2900, "q": 14, "d": 0.07, "g": 0.4, "decay": 40, "delay": 0.055}, {"w": "noise", "d": 0.5, "g": 0.11, "lp": 1200, "decay": 7, "a": 0.02, "delay": 0.05}],
	"smg": [{"w": "noise", "d": 0.04, "g": 0.8, "hp": 2500, "decay": 110}, {"w": "noise", "d": 0.11, "g": 0.85, "lp": 7500, "lp1": 1500, "decay": 38, "drive": 2.0}, {"w": "sine", "f0": 260, "f1": 95, "d": 0.08, "g": 0.6, "decay": 34}, {"w": "noise", "ring": 3600, "q": 10, "d": 0.04, "g": 0.35, "decay": 60, "delay": 0.03}, {"w": "noise", "d": 0.22, "g": 0.06, "lp": 1500, "decay": 12, "a": 0.01, "delay": 0.03}],
	"rifle": [{"w": "noise", "d": 0.06, "g": 1.0, "hp": 1200, "decay": 75}, {"w": "noise", "d": 0.3, "g": 1.0, "lp": 5200, "lp1": 600, "decay": 16, "drive": 2.4}, {"w": "sine", "f0": 165, "f1": 44, "d": 0.22, "g": 1.0, "decay": 16, "drive": 1.8}, {"w": "noise", "ring": 2100, "q": 12, "d": 0.06, "g": 0.35, "decay": 45, "delay": 0.05}, {"w": "noise", "d": 0.8, "g": 0.15, "lp": 900, "decay": 5.5, "a": 0.03, "delay": 0.05}],
	"shotgun": [{"w": "noise", "d": 0.06, "g": 0.9, "hp": 700, "decay": 60}, {"w": "noise", "d": 0.5, "g": 1.1, "lp": 3600, "lp1": 350, "decay": 10, "drive": 3.0}, {"w": "sine", "f0": 120, "f1": 34, "d": 0.36, "g": 1.1, "decay": 10, "drive": 2.0}, {"w": "noise", "d": 0.9, "g": 0.2, "lp": 700, "decay": 5, "a": 0.04, "delay": 0.06}],
	"rail": [{"w": "saw", "f0": 3200, "f1": 180, "d": 0.5, "g": 0.35, "decay": 7, "lp": 8000, "lp1": 1200}, {"w": "noise", "d": 0.08, "g": 0.7, "hp": 2600, "decay": 45}, {"w": "sine", "f0": 95, "f1": 40, "d": 0.3, "g": 0.8, "decay": 9, "drive": 1.5}, {"w": "sine", "f0": 1760, "f1": 1650, "d": 0.7, "g": 0.1, "decay": 5, "delay": 0.03}, {"w": "noise", "d": 0.5, "g": 0.12, "hp": 4200, "grain": 700, "decay": 6, "delay": 0.04}],
	"plasma": [{"w": "sine", "f0": 1300, "f1": 240, "d": 0.16, "g": 0.45, "decay": 17}, {"w": "tri", "f0": 660, "f1": 130, "d": 0.18, "g": 0.4, "decay": 14, "drive": 1.6}, {"w": "noise", "d": 0.1, "g": 0.22, "lp": 5200, "lp1": 1400, "hp": 900, "decay": 28}],
	"arc_shot": [{"w": "saw", "f0": 118, "f1": 86, "d": 0.24, "g": 0.4, "decay": 11, "lp": 3400, "drive": 2.5}, {"w": "noise", "d": 0.24, "g": 0.9, "hp": 2200, "grain": 900, "decay": 12}, {"w": "sine", "f0": 2100, "f1": 520, "d": 0.12, "g": 0.25, "decay": 22}, {"w": "noise", "d": 0.04, "g": 0.5, "hp": 1500, "decay": 80}],
	"rocket_fire": [{"w": "noise", "d": 0.08, "g": 0.8, "hp": 500, "decay": 40}, {"w": "noise", "d": 1.0, "g": 0.95, "lp": 2600, "lp1": 450, "decay": 3.6, "a": 0.01, "drive": 2.0}, {"w": "sine", "f0": 110, "f1": 42, "d": 0.4, "g": 0.8, "decay": 8}, {"w": "saw", "f0": 130, "f1": 70, "d": 0.7, "g": 0.18, "decay": 4, "lp": 700}],
	"grenade_launch": [{"w": "sine", "f0": 270, "f1": 72, "d": 0.22, "g": 1.0, "decay": 15, "drive": 1.4}, {"w": "noise", "d": 0.14, "g": 0.6, "lp": 1500, "lp1": 400, "decay": 24}, {"w": "noise", "d": 0.03, "g": 0.35, "hp": 1500, "decay": 90}, {"w": "noise", "ring": 1900, "q": 12, "d": 0.07, "g": 0.4, "decay": 40, "delay": 0.12}],
	"crossbow": [{"w": "tri", "f0": 196, "f1": 168, "d": 0.34, "g": 0.4, "decay": 11, "lp": 2500}, {"w": "noise", "ring": 950, "q": 8, "d": 0.08, "g": 0.9, "decay": 38}, {"w": "noise", "d": 0.14, "g": 0.28, "hp": 2200, "decay": 18, "a": 0.01, "delay": 0.015}, {"w": "sine", "f0": 150, "f1": 80, "d": 0.08, "g": 0.5, "decay": 32}],
	"turret": [{"w": "noise", "d": 0.1, "g": 0.7, "lp": 5500, "lp1": 1600, "decay": 34, "drive": 2.0}, {"w": "square", "f0": 420, "f1": 280, "d": 0.08, "g": 0.2, "decay": 34, "lp": 3000}, {"w": "noise", "ring": 2400, "q": 9, "d": 0.05, "g": 0.3, "decay": 50, "delay": 0.03}],
	"reload_out": [{"w": "noise", "ring": 2600, "q": 10, "d": 0.06, "g": 0.8, "decay": 50}, {"w": "noise", "d": 0.1, "g": 0.3, "lp": 2200, "hp": 300, "decay": 26, "a": 0.01, "delay": 0.02}, {"w": "sine", "f0": 240, "f1": 150, "d": 0.06, "g": 0.2, "decay": 40, "delay": 0.04}],
	"reload_in": [{"w": "noise", "ring": 1500, "q": 7, "d": 0.08, "g": 0.9, "decay": 42}, {"w": "noise", "ring": 3100, "q": 14, "d": 0.06, "g": 0.5, "decay": 45, "delay": 0.035}, {"w": "sine", "f0": 170, "f1": 110, "d": 0.08, "g": 0.4, "decay": 32}],
	"bolt": [{"w": "noise", "d": 0.08, "g": 0.3, "lp": 3500, "hp": 500, "decay": 26, "a": 0.01}, {"w": "noise", "ring": 2300, "q": 12, "d": 0.06, "g": 0.7, "decay": 45, "delay": 0.075}, {"w": "noise", "ring": 1200, "q": 6, "d": 0.06, "g": 0.6, "decay": 45, "delay": 0.08}],
	"shell_in": [{"w": "noise", "ring": 1150, "q": 8, "d": 0.06, "g": 0.8, "decay": 45}, {"w": "noise", "d": 0.05, "g": 0.25, "hp": 1800, "decay": 50, "delay": 0.035}, {"w": "sine", "f0": 210, "f1": 140, "d": 0.06, "g": 0.35, "decay": 38}],
	"cell_out": [{"w": "noise", "ring": 1900, "q": 8, "d": 0.05, "g": 0.6, "decay": 50}, {"w": "sine", "f0": 720, "f1": 310, "d": 0.18, "g": 0.25, "decay": 11}, {"w": "noise", "d": 0.16, "g": 0.18, "hp": 3000, "decay": 15}],
	"cell_in": [{"w": "noise", "ring": 1400, "q": 8, "d": 0.06, "g": 0.8, "decay": 45}, {"w": "sine", "f0": 380, "f1": 920, "d": 0.24, "g": 0.25, "decay": 8, "a": 0.01, "delay": 0.04}, {"w": "sine", "f0": 1840, "d": 0.2, "g": 0.08, "decay": 12, "delay": 0.17}],
	"pump": [{"w": "noise", "ring": 780, "q": 5, "d": 0.08, "g": 0.8, "decay": 36}, {"w": "noise", "d": 0.09, "g": 0.35, "hp": 1200, "decay": 34}, {"w": "noise", "ring": 1050, "q": 6, "d": 0.09, "g": 0.9, "decay": 34, "delay": 0.15}, {"w": "noise", "d": 0.08, "g": 0.35, "lp": 3600, "hp": 600, "decay": 36, "delay": 0.14}],
	"dry_fire": [{"w": "noise", "ring": 2700, "q": 9, "d": 0.04, "g": 0.6, "decay": 70}, {"w": "sine", "f0": 420, "f1": 300, "d": 0.03, "g": 0.2, "decay": 80}],
	# --- what is picked up, by kind
	"pickup": [{"w": "noise", "d": 0.08, "g": 0.25, "lp": 2400, "hp": 300, "decay": 24, "a": 0.01}, {"w": "sine", "f0": 660, "d": 0.09, "g": 0.32, "decay": 20, "a": 0.004}, {"w": "sine", "f0": 990, "d": 0.16, "g": 0.32, "decay": 14, "a": 0.004, "delay": 0.07}],
	"pickup_health": [{"w": "noise", "d": 0.07, "g": 0.2, "lp": 1400, "decay": 24, "a": 0.01}, {"w": "sine", "f0": 523, "d": 0.16, "g": 0.32, "decay": 12, "a": 0.008}, {"w": "sine", "f0": 784, "d": 0.4, "g": 0.32, "decay": 8, "a": 0.008, "delay": 0.09}, {"w": "tri", "f0": 1047, "d": 0.36, "g": 0.1, "decay": 8, "a": 0.01, "delay": 0.17}],
	"pickup_armor": [{"w": "noise", "ring": 520, "q": 12, "d": 0.16, "g": 0.45, "decay": 18}, {"w": "noise", "ring": 1310, "q": 14, "d": 0.1, "g": 0.3, "decay": 26}, {"w": "sine", "f0": 392, "d": 0.16, "g": 0.25, "decay": 11, "a": 0.01, "delay": 0.05}, {"w": "sine", "f0": 587, "d": 0.32, "g": 0.25, "decay": 8, "a": 0.01, "delay": 0.13}],
	"pickup_ammo": [{"w": "noise", "ring": 2100, "q": 10, "d": 0.06, "g": 0.7, "decay": 46}, {"w": "noise", "ring": 2750, "q": 12, "d": 0.06, "g": 0.6, "decay": 46, "delay": 0.045}, {"w": "noise", "ring": 1800, "q": 9, "d": 0.07, "g": 0.6, "decay": 40, "delay": 0.095}, {"w": "noise", "d": 0.08, "g": 0.35, "lp": 1500, "decay": 28}],
	"pickup_gun": [{"w": "noise", "ring": 1250, "q": 8, "d": 0.08, "g": 0.9, "decay": 36}, {"w": "noise", "d": 0.11, "g": 0.4, "lp": 1800, "decay": 22, "a": 0.006}, {"w": "sine", "f0": 185, "f1": 120, "d": 0.09, "g": 0.45, "decay": 28}, {"w": "noise", "ring": 2500, "q": 12, "d": 0.06, "g": 0.6, "decay": 46, "delay": 0.08}, {"w": "noise", "ring": 1700, "q": 9, "d": 0.08, "g": 0.7, "decay": 40, "delay": 0.15}],
	"pickup_key": [{"w": "sine", "f0": 3120, "d": 0.2, "g": 0.16, "decay": 18}, {"w": "sine", "f0": 3910, "d": 0.2, "g": 0.14, "decay": 18, "delay": 0.05}, {"w": "sine", "f0": 3390, "d": 0.2, "g": 0.14, "decay": 18, "delay": 0.11}, {"w": "sine", "f0": 4310, "d": 0.3, "g": 0.14, "decay": 13, "delay": 0.17}, {"w": "noise", "d": 0.2, "g": 0.2, "hp": 3000, "grain": 160, "decay": 9}],
	"pickup_find": [{"w": "tri", "f0": 784, "d": 0.12, "g": 0.28, "decay": 14}, {"w": "tri", "f0": 988, "d": 0.12, "g": 0.28, "decay": 14, "delay": 0.07}, {"w": "tri", "f0": 1319, "d": 0.45, "g": 0.28, "decay": 7, "delay": 0.14}, {"w": "sine", "f0": 2637, "d": 0.4, "g": 0.06, "decay": 8, "delay": 0.14}],
	"pickup_item": [{"w": "noise", "d": 0.14, "g": 0.38, "lp": 2400, "hp": 300, "decay": 15, "a": 0.02}, {"w": "sine", "f0": 494, "f1": 660, "d": 0.12, "g": 0.26, "decay": 13, "delay": 0.05}],
	"pickup_rare": [{"w": "sine", "f0": 880, "d": 0.5, "g": 0.2, "decay": 7}, {"w": "sine", "f0": 1109, "d": 0.5, "g": 0.2, "decay": 7, "delay": 0.06}, {"w": "sine", "f0": 1319, "d": 0.6, "g": 0.2, "decay": 6, "delay": 0.12}, {"w": "sine", "f0": 1760, "d": 1.0, "g": 0.2, "decay": 4, "delay": 0.18}, {"w": "noise", "d": 0.9, "g": 0.1, "hp": 5000, "grain": 500, "decay": 4, "delay": 0.1}],
	# --- steps, by what is underfoot: the heel, then the ball of the foot
	"footstep": [{"w": "noise", "d": 0.06, "g": 0.6, "lp": 900, "decay": 50}, {"w": "noise", "d": 0.035, "g": 0.16, "lp": 5000, "hp": 1200, "decay": 70, "delay": 0.05}],
	"step_stone": [{"w": "noise", "d": 0.05, "g": 0.6, "lp": 1500, "hp": 120, "decay": 55}, {"w": "sine", "f0": 130, "f1": 75, "d": 0.05, "g": 0.35, "decay": 50}, {"w": "noise", "d": 0.04, "g": 0.2, "lp": 5000, "hp": 1200, "decay": 65, "delay": 0.05}],
	"step_tile": [{"w": "noise", "ring": 1250, "q": 5, "d": 0.05, "g": 0.6, "decay": 50}, {"w": "noise", "d": 0.03, "g": 0.35, "lp": 3500, "decay": 90}, {"w": "noise", "ring": 1700, "q": 7, "d": 0.04, "g": 0.35, "decay": 60, "delay": 0.055}],
	"step_wood": [{"w": "noise", "ring": 210, "q": 6, "d": 0.1, "g": 0.5, "decay": 26}, {"w": "noise", "ring": 480, "q": 7, "d": 0.06, "g": 0.3, "decay": 36}, {"w": "noise", "d": 0.025, "g": 0.2, "lp": 2000, "decay": 90}, {"w": "noise", "ring": 265, "q": 6, "d": 0.07, "g": 0.25, "decay": 32, "delay": 0.06}],
	"step_metal": [{"w": "noise", "ring": 640, "q": 16, "d": 0.18, "g": 0.8, "decay": 18}, {"w": "noise", "ring": 1430, "q": 22, "d": 0.15, "g": 0.35, "decay": 20}, {"w": "noise", "d": 0.03, "g": 0.35, "lp": 1800, "decay": 80}, {"w": "sine", "f0": 95, "f1": 70, "d": 0.07, "g": 0.35, "decay": 36}],
	"step_grate": [{"w": "noise", "ring": 980, "q": 26, "d": 0.2, "g": 0.6, "decay": 15}, {"w": "noise", "ring": 2250, "q": 30, "d": 0.18, "g": 0.35, "decay": 17}, {"w": "noise", "ring": 3400, "q": 24, "d": 0.1, "g": 0.22, "decay": 24, "delay": 0.035}, {"w": "noise", "d": 0.03, "g": 0.3, "lp": 2400, "decay": 80}],
	"step_soft": [{"w": "noise", "d": 0.09, "g": 0.9, "lp": 420, "decay": 34, "a": 0.006}, {"w": "noise", "d": 0.06, "g": 0.2, "lp": 900, "hp": 200, "decay": 34, "a": 0.01, "delay": 0.05}],
	"step_grass": [{"w": "noise", "d": 0.14, "g": 0.75, "lp": 5200, "hp": 900, "grain": 900, "decay": 16, "a": 0.012}, {"w": "noise", "d": 0.06, "g": 0.45, "lp": 500, "decay": 45}, {"w": "noise", "d": 0.1, "g": 0.4, "hp": 1800, "grain": 500, "decay": 20, "a": 0.01, "delay": 0.06}],
	"step_dirt": [{"w": "noise", "d": 0.08, "g": 0.75, "lp": 900, "decay": 36, "a": 0.003}, {"w": "noise", "d": 0.1, "g": 0.5, "lp": 3000, "hp": 600, "grain": 500, "decay": 23, "delay": 0.01}, {"w": "noise", "d": 0.06, "g": 0.2, "lp": 1800, "hp": 300, "decay": 40, "a": 0.006, "delay": 0.055}],
	"step_gravel": [{"w": "noise", "d": 0.16, "g": 1.0, "hp": 900, "lp": 7000, "grain": 420, "decay": 13, "a": 0.004}, {"w": "noise", "d": 0.06, "g": 0.45, "lp": 700, "decay": 40}, {"w": "noise", "d": 0.12, "g": 0.6, "hp": 2000, "grain": 260, "decay": 18, "delay": 0.05}],
	"step_sand": [{"w": "noise", "d": 0.16, "g": 0.4, "lp": 2200, "hp": 300, "decay": 14, "a": 0.02}, {"w": "noise", "d": 0.08, "g": 0.55, "lp": 350, "decay": 32, "a": 0.008}],
	"step_snow": [{"w": "noise", "d": 0.18, "g": 1.0, "lp": 2600, "hp": 500, "grain": 700, "decay": 11, "a": 0.025}, {"w": "noise", "d": 0.09, "g": 0.5, "lp": 320, "decay": 28, "a": 0.008}, {"w": "noise", "d": 0.12, "g": 0.45, "lp": 1500, "hp": 700, "grain": 400, "decay": 14, "a": 0.02, "delay": 0.07}],
	"step_mud": [{"w": "noise", "d": 0.11, "g": 0.7, "lp": 700, "decay": 22, "a": 0.01}, {"w": "sine", "f0": 320, "f1": 120, "d": 0.07, "g": 0.2, "decay": 28, "a": 0.01, "delay": 0.05}, {"w": "noise", "d": 0.08, "g": 0.35, "lp": 1600, "lp1": 500, "hp": 250, "decay": 26, "a": 0.02, "delay": 0.08}],
	# --- the rest
	"explosion": [{"w": "noise", "d": 0.07, "g": 0.9, "hp": 900, "decay": 55}, {"w": "noise", "d": 1.3, "g": 1.1, "lp": 2400, "lp1": 180, "decay": 3.4, "drive": 2.4}, {"w": "sine", "f0": 78, "f1": 26, "d": 0.9, "g": 1.0, "decay": 4.5, "drive": 1.6}, {"w": "noise", "d": 1.1, "g": 0.3, "lp": 5000, "hp": 700, "grain": 90, "decay": 3.0, "a": 0.05, "delay": 0.16}],
	"punch": [{"w": "noise", "d": 0.1, "g": 0.9, "lp": 1900, "lp1": 500, "decay": 34, "drive": 1.6}, {"w": "sine", "f0": 135, "f1": 48, "d": 0.12, "g": 0.9, "decay": 26}, {"w": "noise", "d": 0.03, "g": 0.35, "hp": 1400, "lp": 5000, "decay": 90}],
	"swing": [{"w": "noise", "d": 0.22, "g": 0.45, "lp": 1800, "hp": 400, "decay": 10, "a": 0.06}],
	"blade_hit": [{"w": "noise", "d": 0.18, "g": 0.6, "hp": 1800, "decay": 22}, {"w": "sine", "f0": 1700, "f1": 900, "d": 0.2, "g": 0.25, "decay": 14}],
	"hit_flesh": [{"w": "noise", "d": 0.1, "g": 0.6, "lp": 900, "decay": 35}],
	"hit_metal": [{"w": "noise", "ring": 2300, "q": 26, "d": 0.2, "g": 0.6, "decay": 16}, {"w": "noise", "ring": 3650, "q": 24, "d": 0.14, "g": 0.35, "decay": 22}, {"w": "noise", "d": 0.04, "g": 0.4, "hp": 3000, "decay": 65}],
	"ricochet": [{"w": "sine", "f0": 3000, "f1": 1200, "d": 0.22, "g": 0.25, "decay": 12}],
	"impact": [{"w": "noise", "d": 0.08, "g": 0.45, "lp": 2500, "decay": 45}],
	"splash": [{"w": "noise", "d": 0.55, "g": 0.7, "lp": 2600, "hp": 250, "decay": 7, "a": 0.01}, {"w": "sine", "f0": 320, "f1": 90, "d": 0.16, "g": 0.4, "decay": 16}],
	"wade": [{"w": "noise", "d": 0.22, "g": 0.4, "lp": 1500, "hp": 300, "decay": 15, "a": 0.03}],
	"stroke": [{"w": "noise", "d": 0.4, "g": 0.3, "lp": 900, "hp": 150, "decay": 7, "a": 0.12}],
	"rung": [{"w": "sine", "f0": 420, "f1": 380, "d": 0.09, "g": 0.22, "decay": 38}, {"w": "noise", "d": 0.05, "g": 0.25, "lp": 1600, "decay": 50}],
	"zip": [{"w": "saw", "f0": 210, "f1": 230, "d": 0.24, "g": 0.1, "decay": 5, "a": 0.03, "lp": 1500}, {"w": "noise", "d": 0.24, "g": 0.3, "lp": 3200, "hp": 700, "decay": 6, "a": 0.03}],
	"hook": [{"w": "noise", "d": 0.16, "g": 0.4, "hp": 900, "decay": 18}, {"w": "sine", "f0": 520, "f1": 1300, "d": 0.14, "g": 0.25, "decay": 14}],
	"hook_bite": [{"w": "sine", "f0": 1500, "f1": 1180, "d": 0.16, "g": 0.35, "decay": 20}, {"w": "noise", "d": 0.06, "g": 0.45, "hp": 1500, "decay": 45}],
	"gasp": [{"w": "noise", "d": 0.45, "g": 0.35, "lp": 2600, "hp": 700, "decay": 5, "a": 0.16}],
	"jump": [{"w": "noise", "d": 0.08, "g": 0.18, "lp": 900, "decay": 40}],
	"land": [{"w": "noise", "d": 0.1, "g": 0.5, "lp": 700, "decay": 32}, {"w": "sine", "f0": 95, "f1": 48, "d": 0.1, "g": 0.55, "decay": 32}, {"w": "noise", "d": 0.05, "g": 0.18, "lp": 3000, "hp": 500, "decay": 50, "delay": 0.04}],
	"kick": [{"w": "noise", "d": 0.15, "g": 0.9, "lp": 1500, "lp1": 350, "decay": 23, "drive": 1.7}, {"w": "sine", "f0": 150, "f1": 42, "d": 0.16, "g": 1.0, "decay": 19}, {"w": "noise", "d": 0.03, "g": 0.3, "hp": 1200, "decay": 85}],
	"slide": [{"w": "noise", "d": 0.5, "g": 0.25, "lp": 1400, "hp": 200, "decay": 4, "a": 0.04}],
	"hurt": [{"w": "saw", "f0": 260, "f1": 160, "d": 0.18, "g": 0.35, "decay": 14, "lp": 1800}],
	"death": [{"w": "saw", "f0": 240, "f1": 70, "d": 0.6, "g": 0.4, "decay": 5, "lp": 1500}],
	"enemy_alert": [{"w": "square", "f0": 880, "f1": 880, "d": 0.07, "g": 0.25, "decay": 20}, {"w": "square", "f0": 1320, "f1": 1320, "d": 0.1, "g": 0.25, "decay": 20, "delay": 0.08}],
	"wonder": [{"w": "tri", "f0": 520, "f1": 700, "d": 0.16, "g": 0.3, "decay": 12, "a": 0.02}],
	"pebble": [{"w": "noise", "d": 0.05, "g": 0.5, "hp": 1400, "decay": 60}, {"w": "sine", "f0": 1500, "f1": 1150, "d": 0.05, "g": 0.3, "decay": 60}, {"w": "noise", "d": 0.04, "g": 0.3, "hp": 1800, "decay": 70, "delay": 0.16}, {"w": "noise", "d": 0.03, "g": 0.18, "hp": 2000, "decay": 80, "delay": 0.27}],
	"robot_die": [{"w": "saw", "f0": 900, "f1": 60, "d": 0.6, "g": 0.35, "decay": 5, "crush": 10}, {"w": "noise", "d": 0.3, "g": 0.4, "lp": 1800, "decay": 10}],
	"ui_click": [{"w": "sine", "f0": 1200, "f1": 900, "d": 0.04, "g": 0.3, "decay": 60}],
	"ui_hover": [{"w": "sine", "f0": 1800, "f1": 1800, "d": 0.02, "g": 0.12, "decay": 90}],
	"ui_back": [{"w": "sine", "f0": 700, "f1": 500, "d": 0.06, "g": 0.3, "decay": 40}],
	"door": [{"w": "noise", "d": 0.45, "g": 0.3, "lp": 700, "decay": 6, "a": 0.05}, {"w": "sine", "f0": 80, "f1": 60, "d": 0.4, "g": 0.3, "decay": 6}],
	"lift_door": [{"w": "noise", "d": 0.6, "g": 0.3, "lp": 1100, "hp": 160, "decay": 4, "a": 0.12}, {"w": "sine", "f0": 150, "f1": 120, "d": 0.5, "g": 0.12, "decay": 5}],
	"lift_hum": [{"w": "tri", "f0": 62, "f1": 62, "d": 0.9, "g": 0.32, "decay": 1.2, "a": 0.3, "lp": 500}, {"w": "noise", "d": 0.9, "g": 0.1, "lp": 420, "decay": 1.5, "a": 0.3}],
	"lift_ding": [{"w": "sine", "f0": 880, "f1": 880, "d": 0.5, "g": 0.3, "decay": 7}, {"w": "sine", "f0": 698, "f1": 698, "d": 0.7, "g": 0.3, "decay": 6, "delay": 0.16}],
	"door_locked": [{"w": "square", "f0": 220, "f1": 220, "d": 0.12, "g": 0.3, "decay": 15}, {"w": "square", "f0": 180, "f1": 180, "d": 0.16, "g": 0.3, "decay": 15, "delay": 0.13}],
	"glass": [{"w": "noise", "d": 0.5, "g": 0.6, "hp": 3500, "decay": 7}, {"w": "sine", "f0": 4200, "f1": 3800, "d": 0.4, "g": 0.15, "decay": 9}],
	"car_door": [{"w": "noise", "d": 0.14, "g": 0.7, "lp": 800, "decay": 26}, {"w": "sine", "f0": 130, "f1": 70, "d": 0.12, "g": 0.6, "decay": 26}, {"w": "noise", "d": 0.03, "g": 0.3, "hp": 1800, "decay": 70, "delay": 0.05}],
	"engine_start": [{"w": "saw", "f0": 58, "f1": 74, "d": 0.42, "g": 0.4, "decay": 1.5, "lp": 900, "a": 0.02}, {"w": "noise", "d": 0.4, "g": 0.25, "lp": 1400, "decay": 2, "a": 0.02}, {"w": "saw", "f0": 60, "f1": 120, "d": 0.5, "g": 0.5, "decay": 5, "lp": 1100, "delay": 0.38}],
	"crash": [{"w": "noise", "d": 0.5, "g": 1.0, "lp": 1600, "decay": 9}, {"w": "sine", "f0": 95, "f1": 38, "d": 0.35, "g": 1.0, "decay": 10}, {"w": "sine", "f0": 1350, "f1": 1180, "d": 0.3, "g": 0.14, "decay": 12, "delay": 0.02}, {"w": "noise", "d": 0.5, "g": 0.35, "hp": 2800, "decay": 8, "delay": 0.05}],
	"skid": [{"w": "saw", "f0": 760, "f1": 690, "d": 0.3, "g": 0.12, "decay": 3, "lp": 2600, "a": 0.03}, {"w": "noise", "d": 0.3, "g": 0.3, "lp": 2400, "hp": 700, "decay": 4, "a": 0.03}],
	"horn": [{"w": "saw", "f0": 392, "f1": 392, "d": 0.42, "g": 0.26, "decay": 0.6, "lp": 2200, "a": 0.01}, {"w": "saw", "f0": 494, "f1": 494, "d": 0.42, "g": 0.26, "decay": 0.6, "lp": 2200, "a": 0.01}],
	"horn_bike": [{"w": "square", "f0": 587, "f1": 587, "d": 0.24, "g": 0.26, "decay": 1.0, "lp": 3000, "a": 0.01}],
	"horn_truck": [{"w": "saw", "f0": 156, "f1": 156, "d": 0.75, "g": 0.36, "decay": 0.5, "lp": 1500, "a": 0.03}, {"w": "saw", "f0": 196, "f1": 196, "d": 0.75, "g": 0.32, "decay": 0.5, "lp": 1500, "a": 0.03}, {"w": "saw", "f0": 233, "f1": 233, "d": 0.75, "g": 0.26, "decay": 0.5, "lp": 1500, "a": 0.03}],
	"slowmo_in": [{"w": "sine", "f0": 600, "f1": 140, "d": 0.45, "g": 0.35, "decay": 5}],
	"slowmo_out": [{"w": "sine", "f0": 140, "f1": 600, "d": 0.3, "g": 0.3, "decay": 8}],
	"beep": [{"w": "sine", "f0": 1000, "f1": 1000, "d": 0.08, "g": 0.3, "decay": 25}],
	"bearings": [{"w": "sine", "f0": 392, "f1": 392, "d": 0.5, "g": 0.3, "decay": 7, "a": 0.02}, {"w": "sine", "f0": 587, "f1": 587, "d": 0.8, "g": 0.25, "decay": 5, "a": 0.02, "delay": 0.12}],
	"alarm": [{"w": "square", "f0": 700, "f1": 1100, "d": 0.5, "g": 0.25, "decay": 2, "lp": 3000}],
	"objective": [{"w": "sine", "f0": 523, "f1": 523, "d": 0.12, "g": 0.35, "decay": 12}, {"w": "sine", "f0": 659, "f1": 659, "d": 0.12, "g": 0.35, "decay": 12, "delay": 0.1}, {"w": "sine", "f0": 784, "f1": 784, "d": 0.3, "g": 0.35, "decay": 7, "delay": 0.2}],
	"wave": [{"w": "saw", "f0": 110, "f1": 104, "d": 1.5, "g": 0.32, "decay": 2.2, "a": 0.06, "lp": 900}, {"w": "sine", "f0": 55, "f1": 52, "d": 1.6, "g": 0.6, "decay": 2.0, "a": 0.05}, {"w": "tri", "f0": 220, "f1": 207, "d": 1.1, "g": 0.2, "decay": 3, "a": 0.08, "delay": 0.35}],
	"buy": [{"w": "square", "f0": 1319, "f1": 1319, "d": 0.05, "g": 0.18, "decay": 30}, {"w": "noise", "d": 0.09, "g": 0.35, "lp": 2400, "decay": 34, "delay": 0.05}, {"w": "sine", "f0": 1760, "f1": 1760, "d": 0.3, "g": 0.22, "decay": 10, "delay": 0.1}],
	"boon": [{"w": "tri", "f0": 523, "f1": 523, "d": 0.1, "g": 0.35, "decay": 12}, {"w": "tri", "f0": 784, "f1": 784, "d": 0.1, "g": 0.35, "decay": 12, "delay": 0.08}, {"w": "tri", "f0": 1047, "f1": 1047, "d": 0.1, "g": 0.35, "decay": 12, "delay": 0.16}, {"w": "sine", "f0": 1568, "f1": 1568, "d": 0.6, "g": 0.3, "decay": 5, "delay": 0.24}],
	"goal": [{"w": "tri", "f0": 587, "f1": 587, "d": 0.16, "g": 0.3, "decay": 9}, {"w": "tri", "f0": 880, "f1": 880, "d": 0.45, "g": 0.3, "decay": 6, "delay": 0.15}],
	"boon_lies": [{"w": "sine", "f0": 1319, "f1": 1319, "d": 0.25, "g": 0.25, "decay": 9}, {"w": "sine", "f0": 1976, "f1": 1976, "d": 0.5, "g": 0.2, "decay": 6, "delay": 0.1}],
	"boon_over": [{"w": "tri", "f0": 784, "f1": 740, "d": 0.12, "g": 0.25, "decay": 12}, {"w": "tri", "f0": 523, "f1": 494, "d": 0.3, "g": 0.25, "decay": 8, "delay": 0.11}],
	"power_down": [{"w": "saw", "f0": 220, "f1": 28, "d": 1.4, "g": 0.35, "decay": 1.6, "lp": 1400}, {"w": "sine", "f0": 110, "f1": 30, "d": 1.4, "g": 0.5, "decay": 1.5}],
	"power_up": [{"w": "saw", "f0": 40, "f1": 220, "d": 0.9, "g": 0.25, "decay": 1.2, "lp": 1600}, {"w": "sine", "f0": 55, "f1": 110, "d": 1.1, "g": 0.4, "decay": 1.2}],
	"plank": [{"w": "noise", "d": 0.06, "g": 0.5, "lp": 1800, "decay": 40}, {"w": "sine", "f0": 210, "f1": 150, "d": 0.12, "g": 0.6, "decay": 26}, {"w": "noise", "d": 0.03, "g": 0.35, "lp": 5000, "decay": 80, "delay": 0.09}],
	"plank_off": [{"w": "noise", "d": 0.22, "g": 0.6, "lp": 2600, "decay": 14}, {"w": "saw", "f0": 170, "f1": 70, "d": 0.16, "g": 0.4, "decay": 18, "lp": 1200}],
	"arc": [{"w": "noise", "d": 0.16, "g": 0.45, "hp": 2600, "decay": 16}, {"w": "square", "f0": 100, "f1": 96, "d": 0.2, "g": 0.25, "decay": 9, "lp": 2600}],
	"improve": [{"w": "sine", "f0": 1200, "f1": 1180, "d": 0.18, "g": 0.4, "decay": 16}, {"w": "sine", "f0": 1200, "f1": 1180, "d": 0.18, "g": 0.4, "decay": 16, "delay": 0.2}, {"w": "sine", "f0": 1800, "f1": 1780, "d": 0.7, "g": 0.35, "decay": 5, "delay": 0.4}],
	"flag_taken": [{"w": "tri", "f0": 440, "f1": 440, "d": 0.14, "g": 0.35, "decay": 10}, {"w": "tri", "f0": 660, "f1": 660, "d": 0.28, "g": 0.35, "decay": 7, "delay": 0.12}],
	"flag_lost": [{"w": "tri", "f0": 494, "f1": 494, "d": 0.14, "g": 0.35, "decay": 10}, {"w": "tri", "f0": 330, "f1": 311, "d": 0.4, "g": 0.35, "decay": 5, "delay": 0.13}],
	"flag_home": [{"w": "tri", "f0": 523, "f1": 523, "d": 0.12, "g": 0.35, "decay": 10}, {"w": "tri", "f0": 659, "f1": 659, "d": 0.12, "g": 0.35, "decay": 10, "delay": 0.1}, {"w": "tri", "f0": 784, "f1": 784, "d": 0.12, "g": 0.35, "decay": 10, "delay": 0.2}, {"w": "tri", "f0": 1047, "f1": 1047, "d": 0.5, "g": 0.35, "decay": 5, "delay": 0.3}],
	"fail": [{"w": "saw", "f0": 300, "f1": 150, "d": 0.7, "g": 0.3, "decay": 4, "lp": 1200}],
	"cloak": [{"w": "sine", "f0": 300, "f1": 1400, "d": 0.4, "g": 0.25, "decay": 6}, {"w": "noise", "d": 0.3, "g": 0.15, "hp": 4000, "decay": 9}],
	"dash": [{"w": "noise", "d": 0.25, "g": 0.4, "lp": 2500, "hp": 300, "decay": 10, "a": 0.02}],
	"shield": [{"w": "sine", "f0": 220, "f1": 440, "d": 0.4, "g": 0.3, "decay": 6}, {"w": "tri", "f0": 660, "f1": 880, "d": 0.4, "g": 0.2, "decay": 6}],
	"emp": [{"w": "saw", "f0": 80, "f1": 1600, "d": 0.5, "g": 0.35, "decay": 5, "crush": 6}, {"w": "noise", "d": 0.5, "g": 0.4, "lp": 2500, "decay": 6}],
	"flame": [{"w": "noise", "d": 0.75, "g": 0.75, "lp": 1500, "decay": 3.2, "a": 0.03}, {"w": "noise", "d": 0.6, "g": 0.5, "lp": 420, "decay": 3.0, "a": 0.02}, {"w": "sine", "f0": 90, "f1": 45, "d": 0.4, "g": 0.35, "decay": 6}],
	"drink": [{"w": "sine", "f0": 210, "f1": 330, "d": 0.09, "g": 0.4, "decay": 16, "lp": 900}, {"w": "sine", "f0": 190, "f1": 310, "d": 0.09, "g": 0.4, "decay": 16, "lp": 900, "delay": 0.17}, {"w": "sine", "f0": 230, "f1": 360, "d": 0.10, "g": 0.4, "decay": 14, "lp": 900, "delay": 0.34}, {"w": "noise", "d": 0.4, "g": 0.10, "lp": 700, "decay": 5}],
	"burp": [{"w": "saw", "f0": 96, "f1": 62, "d": 0.42, "g": 0.42, "decay": 3.5, "lp": 620, "a": 0.03}, {"w": "square", "f0": 71, "f1": 48, "d": 0.38, "g": 0.2, "decay": 4, "lp": 420, "a": 0.05}, {"w": "noise", "d": 0.3, "g": 0.18, "lp": 500, "decay": 7}],
	"boing": [{"w": "sine", "f0": 170, "f1": 520, "d": 0.16, "g": 0.55, "decay": 9}, {"w": "tri", "f0": 340, "f1": 760, "d": 0.20, "g": 0.20, "decay": 11, "delay": 0.05}, {"w": "noise", "d": 0.10, "g": 0.25, "lp": 1800, "hp": 200, "decay": 22}],
	"flurry": [{"w": "noise", "d": 0.08, "g": 0.42, "lp": 2600, "hp": 350, "decay": 26, "a": 0.008}, {"w": "sine", "f0": 150, "f1": 70, "d": 0.07, "g": 0.35, "decay": 30}, {"w": "saw", "f0": 640, "f1": 900, "d": 0.05, "g": 0.09, "decay": 30, "lp": 2400}],
	"kiai": [{"w": "saw", "f0": 420, "f1": 980, "d": 0.26, "g": 0.20, "decay": 7, "lp": 2600, "a": 0.02}, {"w": "square", "f0": 424, "f1": 990, "d": 0.24, "g": 0.07, "decay": 8, "lp": 2200, "a": 0.02}, {"w": "noise", "d": 0.22, "g": 0.14, "lp": 3200, "hp": 700, "decay": 12}],
	"poof": [{"w": "noise", "d": 0.42, "g": 0.75, "lp": 1100, "decay": 8, "a": 0.01}, {"w": "sine", "f0": 260, "f1": 90, "d": 0.16, "g": 0.45, "decay": 14}, {"w": "noise", "d": 0.5, "g": 0.18, "hp": 2200, "lp": 6000, "decay": 7, "delay": 0.04}],
	"lighter": [{"w": "noise", "d": 0.05, "g": 0.5, "hp": 2600, "decay": 55}, {"w": "noise", "d": 0.06, "g": 0.55, "hp": 1900, "decay": 45, "delay": 0.13}, {"w": "noise", "d": 0.45, "g": 0.16, "lp": 900, "decay": 5, "delay": 0.18, "a": 0.04}],
	"exhale": [{"w": "noise", "d": 0.75, "g": 0.26, "lp": 1500, "hp": 260, "decay": 3.4, "a": 0.12}],
	"heal": [{"w": "sine", "f0": 440, "f1": 880, "d": 0.4, "g": 0.3, "decay": 6}],
	"coin": [{"w": "square", "f0": 988, "f1": 988, "d": 0.06, "g": 0.25, "decay": 30}, {"w": "square", "f0": 1319, "f1": 1319, "d": 0.2, "g": 0.25, "decay": 14, "delay": 0.06}],
	"talk": [{"w": "square", "f0": 380, "f1": 420, "d": 0.03, "g": 0.12, "decay": 60}],
	"fire_out": [{"w": "noise", "d": 0.9, "g": 0.5, "hp": 1500, "decay": 5}, {"w": "noise", "d": 0.4, "g": 0.4, "lp": 600, "decay": 9}],
	# --- out in space: a pod with arms, and what's out there with it
	"canopy": [{"w": "noise", "d": 0.5, "g": 0.35, "lp": 3800, "hp": 900, "decay": 7, "a": 0.05}, {"w": "noise", "ring": 310, "q": 9, "d": 0.2, "g": 0.8, "decay": 20, "delay": 0.34}, {"w": "sine", "f0": 120, "f1": 62, "d": 0.16, "g": 0.6, "decay": 22, "delay": 0.34}],
	"frame_start": [{"w": "saw", "f0": 48, "f1": 150, "d": 1.3, "g": 0.3, "decay": 1.2, "lp": 900, "a": 0.2}, {"w": "sine", "f0": 190, "f1": 560, "d": 1.2, "g": 0.16, "decay": 1.6, "a": 0.3}, {"w": "noise", "d": 1.2, "g": 0.28, "lp": 1600, "hp": 200, "decay": 2.0, "a": 0.35}, {"w": "sine", "f0": 880, "d": 0.12, "g": 0.16, "decay": 20, "delay": 0.95}, {"w": "sine", "f0": 1320, "d": 0.2, "g": 0.16, "decay": 14, "delay": 1.05}],
	"frame_cold": [{"w": "sine", "f0": 420, "f1": 70, "d": 0.9, "g": 0.3, "decay": 3.0}, {"w": "noise", "d": 0.7, "g": 0.25, "lp": 1200, "lp1": 200, "decay": 4, "a": 0.02}],
	"frame_switch": [{"w": "noise", "ring": 640, "q": 10, "d": 0.1, "g": 0.8, "decay": 32}, {"w": "saw", "f0": 130, "f1": 250, "d": 0.28, "g": 0.18, "decay": 5, "lp": 1500, "delay": 0.04}, {"w": "noise", "ring": 420, "q": 8, "d": 0.12, "g": 1.0, "decay": 28, "delay": 0.28}, {"w": "sine", "f0": 110, "f1": 60, "d": 0.12, "g": 0.6, "decay": 26, "delay": 0.28}],
	"shield_hit": [{"w": "sine", "f0": 1250, "f1": 420, "d": 0.24, "g": 0.35, "decay": 13}, {"w": "tri", "f0": 620, "f1": 260, "d": 0.22, "g": 0.25, "decay": 12, "drive": 1.4}, {"w": "noise", "d": 0.14, "g": 0.35, "hp": 2400, "grain": 900, "decay": 20}],
	"shield_gone": [{"w": "sine", "f0": 900, "f1": 90, "d": 0.7, "g": 0.4, "decay": 4.5}, {"w": "noise", "d": 0.5, "g": 0.5, "hp": 1400, "grain": 500, "decay": 7}, {"w": "square", "f0": 440, "d": 0.1, "g": 0.14, "decay": 18, "delay": 0.3, "lp": 2400}, {"w": "square", "f0": 330, "d": 0.2, "g": 0.14, "decay": 12, "delay": 0.42, "lp": 2400}],
	"frame_punch": [{"w": "noise", "d": 0.24, "g": 0.5, "lp": 2400, "hp": 250, "decay": 10, "a": 0.05}, {"w": "saw", "f0": 90, "f1": 210, "d": 0.16, "g": 0.25, "decay": 10, "lp": 1200}, {"w": "noise", "d": 0.12, "g": 0.3, "hp": 2600, "decay": 20, "delay": 0.1}],
	"frame_hit": [{"w": "noise", "d": 0.5, "g": 1.1, "lp": 1500, "lp1": 260, "decay": 10, "drive": 2.2}, {"w": "sine", "f0": 92, "f1": 32, "d": 0.42, "g": 1.1, "decay": 9, "drive": 1.5}, {"w": "noise", "ring": 430, "q": 14, "d": 0.5, "g": 0.6, "decay": 9}, {"w": "noise", "ring": 1180, "q": 18, "d": 0.3, "g": 0.3, "decay": 14}],
	"claw_out": [{"w": "noise", "d": 0.08, "g": 0.6, "hp": 700, "decay": 42}, {"w": "saw", "f0": 180, "f1": 420, "d": 0.42, "g": 0.18, "decay": 4, "lp": 2400}, {"w": "noise", "d": 0.42, "g": 0.3, "lp": 4200, "hp": 1100, "grain": 260, "decay": 4}],
	"claw_bite": [{"w": "noise", "ring": 780, "q": 12, "d": 0.16, "g": 1.0, "decay": 24}, {"w": "noise", "ring": 1900, "q": 16, "d": 0.12, "g": 0.5, "decay": 30, "delay": 0.03}, {"w": "sine", "f0": 140, "f1": 58, "d": 0.16, "g": 0.8, "decay": 22}],
	"claw_back": [{"w": "noise", "ring": 560, "q": 9, "d": 0.1, "g": 0.8, "decay": 32}, {"w": "sine", "f0": 130, "f1": 80, "d": 0.08, "g": 0.4, "decay": 34}],
	"squeeze": [{"w": "saw", "f0": 74, "f1": 58, "d": 0.2, "g": 0.3, "decay": 8, "lp": 900}, {"w": "noise", "d": 0.16, "g": 0.6, "lp": 1100, "grain": 90, "decay": 15}, {"w": "noise", "ring": 340, "q": 7, "d": 0.12, "g": 0.4, "decay": 24}],
	"tear": [{"w": "noise", "ring": 880, "q": 20, "d": 0.22, "g": 0.55, "decay": 10, "a": 0.02}, {"w": "saw", "f0": 210, "f1": 130, "d": 0.18, "g": 0.25, "decay": 9, "lp": 2200, "drive": 2.0}, {"w": "noise", "d": 0.16, "g": 0.4, "hp": 1800, "grain": 300, "decay": 13}],
	"tear_off": [{"w": "noise", "ring": 520, "q": 16, "d": 0.8, "g": 0.7, "decay": 5}, {"w": "noise", "ring": 1320, "q": 22, "d": 0.6, "g": 0.35, "decay": 7, "delay": 0.05}, {"w": "noise", "d": 0.5, "g": 1.0, "lp": 2400, "lp1": 400, "decay": 9, "drive": 2.4}, {"w": "sine", "f0": 105, "f1": 34, "d": 0.5, "g": 1.0, "decay": 7}],
	"lock_on": [{"w": "square", "f0": 1180, "d": 0.05, "g": 0.2, "decay": 30, "lp": 4200}, {"w": "sine", "f0": 1770, "d": 0.1, "g": 0.25, "decay": 22, "delay": 0.05}],
	"empty": [{"w": "square", "f0": 260, "d": 0.06, "g": 0.22, "decay": 30, "lp": 2000}, {"w": "square", "f0": 196, "d": 0.1, "g": 0.22, "decay": 22, "lp": 2000, "delay": 0.09}],
	"frame_laser": [{"w": "sine", "f0": 2400, "f1": 460, "d": 0.11, "g": 0.36, "decay": 24}, {"w": "saw", "f0": 980, "f1": 210, "d": 0.11, "g": 0.2, "decay": 24, "lp": 4200}, {"w": "noise", "d": 0.05, "g": 0.35, "hp": 1900, "decay": 60}, {"w": "sine", "f0": 170, "f1": 80, "d": 0.08, "g": 0.35, "decay": 34}],
	"frame_rocket": [{"w": "noise", "d": 0.06, "g": 0.7, "hp": 600, "decay": 48}, {"w": "sine", "f0": 130, "f1": 46, "d": 0.3, "g": 0.9, "decay": 11}, {"w": "noise", "d": 1.1, "g": 0.85, "lp": 3200, "lp1": 500, "decay": 3.4, "a": 0.02, "drive": 1.8}, {"w": "saw", "f0": 210, "f1": 90, "d": 0.8, "g": 0.14, "decay": 4, "lp": 1100}],
	"drone_shot": [{"w": "sine", "f0": 1500, "f1": 330, "d": 0.13, "g": 0.36, "decay": 20}, {"w": "square", "f0": 520, "f1": 180, "d": 0.1, "g": 0.16, "decay": 24, "lp": 2600}, {"w": "noise", "d": 0.05, "g": 0.25, "hp": 2200, "decay": 55}],
	"hull_gun": [{"w": "noise", "d": 0.06, "g": 0.9, "hp": 900, "decay": 55}, {"w": "noise", "d": 0.6, "g": 1.1, "lp": 2600, "lp1": 300, "decay": 8, "drive": 2.4}, {"w": "sine", "f0": 110, "f1": 34, "d": 0.45, "g": 1.1, "decay": 8, "drive": 1.6}, {"w": "noise", "ring": 380, "q": 10, "d": 0.3, "g": 0.35, "decay": 14, "delay": 0.05}],
	"plug_in": [{"w": "noise", "ring": 360, "q": 8, "d": 0.2, "g": 1.0, "decay": 18}, {"w": "sine", "f0": 96, "f1": 50, "d": 0.22, "g": 0.8, "decay": 16}, {"w": "sine", "f0": 220, "f1": 660, "d": 0.7, "g": 0.26, "decay": 3.5, "a": 0.05, "delay": 0.2}, {"w": "noise", "d": 0.5, "g": 0.18, "hp": 2600, "grain": 400, "decay": 6, "delay": 0.2}],
	"hack": [{"w": "square", "f0": 1046, "d": 0.03, "g": 0.16, "decay": 50, "lp": 4000}, {"w": "square", "f0": 1568, "d": 0.03, "g": 0.16, "decay": 50, "lp": 4000, "delay": 0.045}, {"w": "noise", "d": 0.05, "g": 0.2, "hp": 2600, "grain": 800, "decay": 40}],
	"hatch": [{"w": "noise", "ring": 210, "q": 9, "d": 0.5, "g": 0.9, "decay": 8}, {"w": "noise", "d": 2.4, "g": 0.5, "lp": 520, "decay": 1.3, "a": 0.25}, {"w": "saw", "f0": 52, "f1": 60, "d": 2.2, "g": 0.3, "decay": 1.1, "a": 0.2, "lp": 420}, {"w": "noise", "d": 1.0, "g": 0.35, "hp": 1800, "decay": 4, "a": 0.03, "delay": 0.08}, {"w": "noise", "ring": 170, "q": 8, "d": 0.6, "g": 1.0, "decay": 9, "delay": 2.3}],
	"engine_wind": [{"w": "sine", "f0": 46, "f1": 210, "d": 1.8, "g": 0.5, "decay": 0.4, "a": 0.7}, {"w": "noise", "d": 1.8, "g": 0.5, "lp": 420, "lp1": 2200, "decay": 0.3, "a": 1.0}],
	"engine_cough": [{"w": "noise", "d": 2.0, "g": 1.2, "lp": 1900, "lp1": 260, "decay": 1.9, "a": 0.02, "drive": 2.4}, {"w": "sine", "f0": 64, "f1": 28, "d": 1.5, "g": 1.1, "decay": 2.2, "drive": 1.6}, {"w": "noise", "d": 1.5, "g": 0.35, "hp": 1600, "grain": 120, "decay": 2.6}],
	"saw": [{"w": "saw", "f0": 130, "f1": 410, "d": 0.6, "g": 0.3, "decay": 1.2, "a": 0.06, "lp": 3600, "drive": 1.6}, {"w": "noise", "ring": 1900, "q": 9, "d": 0.6, "g": 0.4, "decay": 1.4, "a": 0.15, "grain": 210}],
	"saw_bite": [{"w": "saw", "f0": 330, "f1": 290, "d": 0.2, "g": 0.35, "decay": 5, "lp": 4200, "drive": 2.2}, {"w": "noise", "ring": 2500, "q": 12, "d": 0.22, "g": 0.7, "decay": 7, "grain": 320}, {"w": "noise", "d": 0.16, "g": 0.4, "hp": 2400, "decay": 12}],
	"beam_wind": [{"w": "saw", "f0": 70, "f1": 620, "d": 1.4, "g": 0.3, "decay": 0.3, "a": 0.7, "lp": 2600}, {"w": "sine", "f0": 220, "f1": 1240, "d": 1.4, "g": 0.25, "decay": 0.2, "a": 0.9}],
	"beam": [{"w": "noise", "d": 0.14, "g": 0.9, "hp": 500, "decay": 26}, {"w": "saw", "f0": 96, "f1": 88, "d": 2.8, "g": 0.5, "decay": 0.35, "lp": 1900, "drive": 2.2}, {"w": "noise", "d": 2.8, "g": 0.5, "lp": 3400, "hp": 700, "grain": 420, "decay": 0.4, "a": 0.03}, {"w": "sine", "f0": 48, "d": 2.8, "g": 0.7, "decay": 0.5}],
	"pulse_wind": [{"w": "sine", "f0": 90, "f1": 520, "d": 1.0, "g": 0.45, "decay": 0.2, "a": 0.6}, {"w": "noise", "d": 1.0, "g": 0.35, "lp": 700, "lp1": 4200, "decay": 0.2, "a": 0.8}],
	"pulse": [{"w": "noise", "d": 0.1, "g": 1.0, "hp": 300, "decay": 34}, {"w": "sine", "f0": 150, "f1": 28, "d": 0.9, "g": 1.2, "decay": 4.5, "drive": 1.8}, {"w": "noise", "d": 0.9, "g": 0.7, "lp": 3600, "lp1": 260, "decay": 4.5}],
	"seeker": [{"w": "square", "f0": 1480, "d": 0.05, "g": 0.25, "decay": 28, "lp": 4600}, {"w": "sine", "f0": 740, "d": 0.08, "g": 0.25, "decay": 24}],
	"fire_lit": [{"w": "noise", "d": 0.7, "g": 0.6, "lp": 900, "decay": 4, "a": 0.08}, {"w": "noise", "d": 0.25, "g": 0.4, "hp": 1800, "decay": 14, "delay": 0.05}],
	"thunder": [{"w": "noise", "d": 0.5, "g": 0.9, "hp": 400, "decay": 9}, {"w": "noise", "d": 3.4, "g": 1.4, "lp": 340, "decay": 1.3, "a": 0.03}, {"w": "sine", "f0": 58, "f1": 30, "d": 2.2, "g": 0.8, "decay": 1.8, "a": 0.05}, {"w": "noise", "d": 1.6, "g": 0.9, "lp": 520, "decay": 3.0, "a": 0.12, "delay": 0.45}],
	"thunder_far": [{"w": "noise", "d": 4.2, "g": 1.5, "lp": 190, "decay": 0.9, "a": 0.5}, {"w": "noise", "d": 2.4, "g": 1.1, "lp": 260, "decay": 1.6, "a": 0.35, "delay": 1.1}],
	"slam": [{"w": "noise", "d": 0.8, "g": 1.0, "lp": 700, "decay": 4.5}, {"w": "sine", "f0": 60, "f1": 28, "d": 0.6, "g": 1.0, "decay": 5}],
	"charge": [{"w": "saw", "f0": 120, "f1": 700, "d": 0.6, "g": 0.2, "decay": 1.5, "lp": 2500}],
	"spawn": [{"w": "sine", "f0": 200, "f1": 800, "d": 0.3, "g": 0.3, "decay": 6}, {"w": "noise", "d": 0.3, "g": 0.2, "hp": 3000, "decay": 8}],
	"hitmarker": [{"w": "sine", "f0": 2600, "f1": 2600, "d": 0.03, "g": 0.25, "decay": 80}],
	"killmarker": [{"w": "sine", "f0": 1800, "f1": 1800, "d": 0.05, "g": 0.3, "decay": 40}, {"w": "sine", "f0": 2700, "f1": 2700, "d": 0.08, "g": 0.3, "decay": 30, "delay": 0.05}],
}

## How many takes there are of each, so that it isn't the same one every time. One of the rest, whose pitch wavers a little.
const TAKES := {"pistol": 4, "smg": 5, "rifle": 5, "shotgun": 4, "plasma": 4, "arc_shot": 4, "turret": 4, "rail": 2, "rocket_fire": 2, "grenade_launch": 3, "crossbow": 3,
	"footstep": 4, "step_stone": 5, "step_tile": 5, "step_wood": 5, "step_metal": 5, "step_grate": 5, "step_soft": 4, "step_grass": 5, "step_dirt": 5, "step_gravel": 5,
	"step_sand": 4, "step_snow": 5, "step_mud": 4, "wade": 3, "land": 3, "jump": 2, "rung": 3, "punch": 4, "kick": 3, "swing": 3, "blade_hit": 3, "hit_flesh": 4, "hit_metal": 3,
	"ricochet": 4, "impact": 4, "explosion": 3, "hurt": 3, "death": 3, "robot_die": 2, "glass": 2, "plank": 3, "plank_off": 2, "flurry": 4, "pickup_ammo": 2, "pickup_gun": 2,
	"shell_in": 3, "reload_in": 2, "reload_out": 2, "bolt": 2, "coin": 2, "splash": 2, "stroke": 3, "talk": 3, "arc": 3, "frame_laser": 4, "frame_punch": 2, "frame_hit": 3, "claw_bite": 2, "squeeze": 3, "tear": 4, "shield_hit": 3, "drone_shot": 3, "hull_gun": 3, "frame_rocket": 2, "saw_bite": 3}

## What a game's recording of an older, more general sound still stands for, if it has none of these.
const INSTEAD := {"step_stone": "footstep", "step_tile": "footstep", "step_wood": "footstep", "step_metal": "footstep", "step_grate": "footstep", "step_soft": "footstep",
	"step_grass": "footstep", "step_dirt": "footstep", "step_gravel": "footstep", "step_sand": "footstep", "step_snow": "footstep", "step_mud": "footstep",
	"pickup_armor": "pickup", "pickup_ammo": "pickup", "pickup_gun": "pickup", "pickup_key": "pickup", "pickup_find": "pickup", "pickup_item": "pickup",
	"shell_in": "reload_in", "cell_in": "reload_in", "cell_out": "reload_out", "arc_shot": "plasma"}

const VOICE_LIFT := 6.0       # voices sit this far above the rest

## How many metres a sound carries, unless whoever plays it says so. Beyond that there's nothing at all.
const CARRY := {"footstep": 22.0, "step_stone": 22.0, "step_tile": 22.0, "step_wood": 24.0, "step_metal": 26.0, "step_grate": 26.0, "step_soft": 14.0, "step_grass": 16.0,
	"step_dirt": 18.0, "step_gravel": 24.0, "step_sand": 14.0, "step_snow": 18.0, "step_mud": 18.0, "pickup_armor": 12.0, "pickup_ammo": 12.0, "pickup_gun": 14.0, "pickup_key": 14.0,
	"pickup_find": 14.0, "pickup_item": 12.0, "pickup_rare": 20.0, "bolt": 12.0, "shell_in": 12.0, "cell_out": 12.0, "cell_in": 12.0, "wade": 20.0, "stroke": 16.0, "splash": 30.0, "jump": 12.0, "land": 20.0, "slide": 20.0, "rung": 14.0, "gasp": 14.0, "swing": 14.0, "punch": 24.0,
	"kick": 26.0, "hit_flesh": 22.0, "blade_hit": 26.0, "hit_metal": 26.0, "ricochet": 22.0, "impact": 22.0, "hurt": 18.0, "death": 30.0, "reload_out": 12.0, "reload_in": 12.0, "pump": 14.0,
	"dry_fire": 10.0, "pickup": 12.0, "pickup_health": 12.0, "coin": 14.0, "buy": 14.0, "heal": 14.0, "cloak": 14.0, "dash": 24.0, "shield": 26.0, "hook": 26.0, "hook_bite": 26.0, "talk": 20.0,
	"door": 22.0, "door_locked": 18.0, "glass": 35.0, "charge": 35.0, "car_door": 25.0, "drink": 14.0, "burp": 24.0, "boing": 24.0, "flurry": 26.0, "kiai": 40.0, "poof": 32.0, "lighter": 12.0, "exhale": 14.0, "flame": 40.0, "turret": 45.0, "slam": 45.0, "emp": 45.0, "explosion": 75.0}
const CARRIES := 40.0         # the rest
const EARSHOT := 60.0         # metres: from this far a gunfight between others is heard, or as far as the gun shoots if that's less...
const LEAST := 30.0           # ...but no less than this
const WHIZZ := 8.0            # a shot that comes this close to your ears is heard from as far as the gun shoots: that one means you

## Per-key gain trims (dB) and pitch variation overrides.
const GAIN := {"footstep": -7.0, "step_stone": -10.0, "step_tile": -10.0, "step_wood": -17.0, "step_metal": -13.0, "step_grate": -17.0, "step_soft": -8.0, "step_grass": -15.0,
	"step_dirt": -12.0, "step_gravel": -17.0, "step_sand": -10.0, "step_snow": -14.0, "step_mud": -9.0, "pistol": -2.5, "smg": -3.0, "rifle": -3.0, "shotgun": -3.5, "rocket_fire": -3.0,
	"turret": -1.5, "explosion": -4.0, "punch": -2.0, "kick": -2.0, "land": -3.0, "hit_metal": 3.0, "crossbow": 1.0, "rail": 1.0, "pump": -2.0, "pickup_gun": -1.0, "pickup_ammo": 2.0, "pickup_key": 2.0, "ui_hover": -6.0, "talk": -8.0}
const VARY := {"pickup": 0.02, "pickup_health": 0.0, "pickup_armor": 0.02, "pickup_key": 0.03, "pickup_find": 0.0, "pickup_rare": 0.0, "cell_in": 0.02, "reload_out": 0.02, "reload_in": 0.02, "pump": 0.02, "ui_click": 0.0, "objective": 0.0, "bearings": 0.0, "lift_ding": 0.0, "lift_hum": 0.0, "wave": 0.0, "flag_taken": 0.0, "flag_lost": 0.0, "flag_home": 0.0, "goal": 0.0, "boon": 0.0, "boon_lies": 0.0, "boon_over": 0.0, "power_down": 0.0, "power_up": 0.0, "improve": 0.0}

var _cache := {}                 # key -> [takes]
var _last_take := {}
var _pool2d: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _last_pitch := {}
var _last_time := {}
var _repeat := {}
var _music: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _muffle_tween: Tween
var _lowpass: AudioEffectLowPassFilter
var _under := false               # the camera is under water
var _quitting := false


func _exit_tree() -> void:
	_quitting = true
	MusicPieces.halt = true
	for id in _synth_pending.values():  # a track still rendering when the game quits
		WorkerThreadPool.wait_for_task_completion(int(id))
	_synth_pending.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = "World"
		add_child(p)
		_pool2d.append(p)
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = "World"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = 6.0
		p.max_distance = 60.0
		p.panning_strength = 0.8
		add_child(p)
		_pool3d.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_music_b = AudioStreamPlayer.new()
	_music_b.bus = "Music"
	add_child(_music_b)
	_make_early()


## World and UI play through Effects, which has the player's volume: World's own is what muffle() ducks.
func _setup_buses() -> void:
	for n in ["Effects", "World", "Voice", "Music", "UI"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, n)
			AudioServer.set_bus_send(i, "Effects" if n in ["World", "UI"] else "Master")
	var w := AudioServer.get_bus_index("World")
	if AudioServer.get_bus_effect_count(w) == 0:
		_lowpass = AudioEffectLowPassFilter.new()
		_lowpass.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(w, _lowpass)
	else:
		_lowpass = AudioServer.get_bus_effect(w, 0) as AudioEffectLowPassFilter
	Game.apply_audio()


# ------------------------------------------------------------------ public API

func play(key: String, db := 0.0, jitter := -1.0, bus := "World") -> void:
	var tone := _tone(key)
	key = key.get_slice("*", 0)
	var s := _another(key)
	if s == null:
		return
	var p := _free_2d()
	p.stream = s
	p.bus = bus
	p.volume_db = db + GAIN.get(key, 0.0) + _fatigue(key) + randf_range(-1.2, 1.2)
	p.pitch_scale = _pitch(key, jitter) * tone
	p.play()
	sounded.emit(key, null, p.volume_db)


## The sound of a step on this kind of ground ("wood", "grass"... GridLevel.underfoot).
func step(ground: String) -> String:
	return "step_" + ground if not recipe("step_" + ground).is_empty() or not recorded("step_" + ground).is_empty() else "footstep"


func ui(key := "ui_click") -> void:
	play(key, -2.0, 0.0, "UI")


## A sound with a place. It gets quieter with distance and stops at `max_dist` metres (0: what CARRY says).
func play_at(key: String, pos: Vector3, db := 0.0, max_dist := 0.0, jitter := -1.0) -> void:
	var tone := _tone(key)
	key = key.get_slice("*", 0)
	if max_dist <= 0.0:
		max_dist = CARRY.get(key, CARRIES)
	if from_ears(pos) >= max_dist:
		return                                 # and it takes nobody else's turn
	var s := _another(key)
	if s == null:
		return
	var p := _free_3d()
	p.stream = s
	p.global_position = pos
	p.max_distance = max_dist
	p.volume_db = db + GAIN.get(key, 0.0) + _fatigue(key) + randf_range(-1.2, 1.2)
	p.pitch_scale = _pitch(key, jitter) * tone
	p.play()
	sounded.emit(key, pos, minf(p.volume_db - linear_to_db(maxf(from_ears(pos) / p.unit_size, 0.01)), p.max_db) + linear_to_db(1.0 - from_ears(pos) / max_dist))


## Something a fighter does with their own hands (reloading, drinking): right at the ears if it's you, and quietly over there if it's
## somebody else. Never play() for that: everybody on the map would be heard as if they were you.
func by(who: Node3D, key: String, db := 0.0, jitter := -1.0) -> void:
	if who == null or who.get("is_local") == true:
		play(key, db, jitter)
	elif who.is_inside_tree():
		play_at(key, who.global_position + Vector3.UP * 1.3, db, 0.0, jitter)


## Somebody else's shot, from a gun that carries `reach` metres. One that isn't meant for you is heard from EARSHOT away at most.
func shot(key: String, from: Vector3, dir: Vector3, reach: float, db := 0.0) -> void:
	var far := from_ears(from)
	var near := clampf(reach, LEAST, EARSHOT)
	if far > 6.0:
		var ears := get_viewport().get_camera_3d().global_position
		var on := clampf((ears - from).dot(dir), 0.0, reach)
		if ears.distance_to(from + dir * on) < WHIZZ:
			db += clampf(far * 0.1, 0.0, 8.0)
			near = maxf(near, reach * 1.5)
	play_at(key, from, db, near)


## Metres from the camera, which is where the ears are. 0 where there is none.
func from_ears(pos: Vector3) -> float:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position.distance_to(pos) if cam else 0.0


## A line that must cut through, with a subtitle for as long as it runs.
func play_voice(key: String, subtitle := "", seconds := 0.0) -> void:
	var s := stream(key) if key != "" else null
	var t := seconds
	if s != null:
		play(key, 0.0, 0.0, "Voice")
		if t <= 0.0:
			t = s.get_length() + 0.4
	if subtitle != "":
		subtitle_requested.emit(subtitle, maxf(t, 2.0))


## Sweeps a low-pass over the World bus down to 650 Hz and ducks 7 dB, then opens back up.
func muffle(duration := 1.5) -> void:
	if _lowpass == null:
		return
	if _muffle_tween:
		_muffle_tween.kill()
	var w := AudioServer.get_bus_index("World")
	_muffle_tween = create_tween()
	_muffle_tween.set_ignore_time_scale(true)
	_muffle_tween.tween_property(_lowpass, "cutoff_hz", 650.0, 0.2)
	_muffle_tween.parallel().tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(w, v), 0.0, -7.0, 0.2)
	_muffle_tween.tween_interval(duration)
	_muffle_tween.tween_property(_lowpass, "cutoff_hz", 520.0 if _under else 20000.0, 0.8)
	_muffle_tween.parallel().tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(w, v), -7.0, -3.0 if _under else 0.0, 0.8)


## The world as it sounds from under water, for as long as you're there (UnderWater).
func under_water(on: bool) -> void:
	_under = on
	if _lowpass == null:
		return
	if _muffle_tween:
		_muffle_tween.kill()
	_lowpass.cutoff_hz = 520.0 if on else 20000.0
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("World"), -3.0 if on else 0.0)


var _music_id := ""
var _music_bpm := 0.0
var _music_fade: Tween
var _track := ""              # the one that's on, or will be as soon as it's made
var _list := ""               # the list it comes from, "" for one that was asked for by itself
var _bags := {}               # list -> what hasn't had its turn yet
var _last_track := {}         # list -> what came last
var _next_at := INF           # when it's the next one's turn (seconds, _clock)
var _clock := 0.0
var _made := {}               # piece -> its AudioStream
var _to_make: Array[String] = []
var _making := ""
var _synth_pending := {}       # what other threads are at: every one of them has to be waited for before the game closes
var music_bpm := {}           # res:// path -> bpm, for beat sync of recorded tracks

const A_TURN := 80.0          # seconds a track of a list is on at least, in whole rounds, before the next one comes
const OVERLAP := 3.0
const RING_OUT := 2.0         # what a build-up has left after its highest point, to die away


## What play_music() was last asked for ("" when stopped).
func music_id() -> String:
	return _music_id


## The track that's on: the same, unless that's a list.
func music_track() -> String:
	return _track


## Is it there yet, or still being made?
func music_ready() -> bool:
	return _track != "" and _next_at < INF


## How far into the track it is, 0..1.
func music_at() -> float:
	return _music.get_playback_position() / maxf(_music.stream.get_length(), 0.1) if _music.playing and music_ready() else 0.0


## On to the next one of the list that's on.
func skip_music() -> void:
	if _list != "":
		_play_track(_next_of(_list), 1.0)


## Plays a track with a crossfade, round and round: a res:// path, "synth:<piece>" (MusicPieces, MusicSynth), or "list:<name>": a whole
## list, one after the other in no particular order. A list goes on where it was left the last time, not from the start.
func play_music(path: String, fade := 1.5) -> void:
	if path == _music_id and (_music.playing or _track != "" and _making == _piece(_track)):
		return
	_music_id = path
	_list = path.substr(5) if path.begins_with("list:") else ""
	_play_track(_next_of(_list) if _list != "" else path, fade)


## Plays a build-up (MusicPieces.BUILD_UPS) so that it's at its highest in `seconds`: from somewhere in the middle if there's no time for all of
## it. False as long as it's too early, or it's still being made: ask again. Its last RING_OUT seconds come after the highest point.
func rise_music(path: String, seconds: float) -> bool:
	var list := path.substr(5) if path.begins_with("list:") else ""
	var track := _peek(list) if list != "" else path
	var piece := _piece(track)
	var s: AudioStream = null
	if piece != "":
		s = _piece_stream(piece, true)
	elif track != "" and ResourceLoader.exists(track):
		s = load(track)
	if s == null:
		return false
	var from := s.get_length() - RING_OUT - seconds
	if from < 0.0:
		return false
	if list != "":
		_next_of(list)
	_music_id = path
	_list = ""                        # nothing comes after it by itself
	_track = track
	_start_music(s, clampf(seconds * 0.3, 0.2, 2.5), _piece_bpm(piece) if piece != "" else float(music_bpm.get(track, 0.0)), from)
	prepare_music(path)               # the one for the next time
	return true


## Keeps the build-up that's on in step: the game may have stood still for a while.
func rise_on(seconds: float) -> void:
	if _music.stream == null:
		return
	var at := _music.stream.get_length() - RING_OUT - seconds
	if at < 0.0 or _music.playing and absf(_music.get_playback_position() - at) < 1.2:
		return
	_music.play(at)


## Makes a track ready before it's needed, so that it's there at once: what a level plays when a fight begins.
func prepare_music(path: String) -> void:
	if path.begins_with("list:"):
		path = _peek(path.substr(5))
	if _piece(path) != "":
		_piece_stream(_piece(path))


## The tracks of a list: the game's (its sounds table, LISTS) or the engine's, and every recording in the music folders whose name begins
## with the list's: calm.ogg, calm_rain.ogg. In some lists the recordings are the only ones then (MusicPieces.STAND_INS).
func music_list(id: String) -> Array:
	var out: Array = (Registry.music_lists.get(id, MusicPieces.LISTS.get(id, [])) as Array).map(func(t: String) -> String:
		return t if t.contains(":") else "synth:" + t)
	var own := out.size()
	for dir: String in [MUSIC_DIR, LOCAL_MUSIC]:
		for f in ResourceLoader.list_directory(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
			var stem := f.get_basename()
			if EXTS.has(f.get_extension()) and (stem == id or stem.begins_with(id + "_")) and not out.has("%s/%s" % [dir, f]):
				out.append("%s/%s" % [dir, f])
	return out.slice(own) if out.size() > own and MusicPieces.STAND_INS.has(id) and not Registry.music_lists.has(id) else out


## What of a list comes next, without taking it.
func _peek(list: String) -> String:
	var bag: Array = _bags.get(list, [])
	if bag.is_empty():
		bag = music_list(list)
		bag.shuffle()
		if bag.size() > 1 and bag[0] == _last_track.get(list, ""):
			bag.push_back(bag.pop_front())
		_bags[list] = bag
	return str(bag[0]) if not bag.is_empty() else ""


func _next_of(list: String) -> String:
	var out := _peek(list)
	if out != "":
		(_bags[list] as Array).pop_front()
		_last_track[list] = out
	return out


func _play_track(track: String, fade: float) -> void:
	_track = track
	_next_at = INF
	var piece := _piece(track)
	if piece != "":
		var s := _piece_stream(piece, true)
		if s:
			_start_music(s, fade, _piece_bpm(piece))
		return                                                    # or it begins when it's done (_piece_done)
	if track == "" or not ResourceLoader.exists(track):
		stop_music(fade)
		return
	_start_music(_round_and_round(load(track)), fade, float(music_bpm.get(track, 0.0)))


static func _piece(track: String) -> String:
	return track.substr(6) if track.begins_with("synth:") else ""


static func _piece_bpm(id: String) -> float:
	return float(MusicPieces.row(id).bpm) if not MusicPieces.row(id).is_empty() else MusicSynth.bpm(id)


## null while it's being made. One is made at a time, on another thread; `now` = before all that wait.
func _piece_stream(id: String, now := false) -> AudioStream:
	if _made.has(id):
		return _made[id]
	if _making != id:
		_to_make.erase(id)
		if now:
			_to_make.push_front(id)
		else:
			_to_make.push_back(id)
		_make_next()
	return null


func _make_next() -> void:
	if _making != "" or _to_make.is_empty() or _quitting:
		return
	var id: String = _to_make.pop_front()
	_making = id
	# Every pool task must be collected with wait_for_task_completion, or quitting crashes.
	_synth_pending["music"] = WorkerThreadPool.add_task(func() -> void:
		var s := MusicPieces.kept(id) if not MusicPieces.row(id).is_empty() else MusicSynth.render(id)
		_piece_done.call_deferred(id, s))


func _piece_done(id: String, s: AudioStream) -> void:
	if _synth_pending.has("music"):
		WorkerThreadPool.wait_for_task_completion(int(_synth_pending.music))
		_synth_pending.erase("music")
	_making = ""
	_made[id] = s
	if s and _track == "synth:" + id and _next_at == INF:
		_start_music(s, 1.5, _piece_bpm(id))
	_make_next()


## A copy that has no end, whatever its import settings say.
func _round_and_round(s: AudioStream) -> AudioStream:
	var out: AudioStream = s.duplicate()
	if out is AudioStreamWAV:
		(out as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(out as AudioStreamWAV).loop_end = int(s.get_length() * (out as AudioStreamWAV).mix_rate)
	else:
		out.set("loop", true)
	return out


## 0..1 through the current beat of the playing music, or -1 with no beat-synced track.
func beat_phase() -> float:
	if _music_bpm <= 0.0 or not _music.playing:
		return -1.0
	var t := _music.get_playback_position() + AudioServer.get_time_since_last_mix()
	return fmod(t * _music_bpm / 60.0, 1.0)


func _start_music(s: AudioStream, fade: float, bpm: float, from := 0.0) -> void:
	_music_bpm = bpm
	var old := _music
	_music = _music_b
	_music_b = old
	if _music_fade:
		_music_fade.kill()                  # or the last change would stop this one when it's through
	_music.stream = s
	_music.volume_db = -40.0
	_music.play(from)
	_music_fade = create_tween().set_ignore_time_scale(true)
	_music_fade.tween_property(_music, "volume_db", 0.0, fade)
	_music_fade.parallel().tween_property(_music_b, "volume_db", -40.0, fade).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_music_fade.tween_callback(_music_b.stop)
	var long := maxf(s.get_length(), 1.0)
	var turn := ceilf(A_TURN / long) * long if not MusicPieces.BUILD_UPS.has(_list) else long      # those don't go round and round
	_next_at = _clock + turn - OVERLAP if _list != "" and music_list(_list).size() > 1 else 1e9
	if _next_at < 1e9:
		prepare_music("list:" + _list)


func stop_music(fade := 1.0) -> void:
	_music_id = ""
	_track = ""
	_list = ""
	_next_at = INF
	_music_bpm = 0.0
	if _music_fade:
		_music_fade.kill()
		_music_b.stop()
	_music_fade = create_tween().set_ignore_time_scale(true)
	_music_fade.tween_property(_music, "volume_db", -40.0, fade)
	_music_fade.tween_callback(_music.stop)


# ------------------------------------------------------------------ what goes on and on: rain, wind

var _beds := {}               # key -> AudioStreamPlayer
var _bed_want := {}           # key -> how loud it should be, 0..1
var _bed_cache := {}


## Keeps a sound going at `loud` (0 = off, 1 = all there is) until it's told otherwise. "rain", "rain_roof" (heard from inside)
## and "wind" are made up like the rest; res://game/assets/sfx/<key>.ogg or .wav replaces any, and any other key is one too.
func bed(key: String, loud: float) -> void:
	if loud > 0.01 or _beds.has(key):
		_bed_want[key] = clampf(loud, 0.0, 1.0)


## How loud each of them is on its way to be.
func beds() -> Dictionary:
	return _bed_want


func _process(delta: float) -> void:
	_clock += Game.real_delta(delta)
	if _list != "" and _clock >= _next_at:
		_play_track(_next_of(_list), OVERLAP)
	for key: String in _bed_want.keys():
		var p: AudioStreamPlayer = _beds.get(key)
		var loud: float = _bed_want[key]
		if loud <= 0.01:
			if p == null or not p.playing:
				_bed_want.erase(key)
				continue
			p.volume_db -= 40.0 * delta
			if p.volume_db < -48.0:
				p.stop()
			continue
		var s := _bed_stream(key)
		if s == null:
			continue
		if p == null:
			p = AudioStreamPlayer.new()
			p.bus = "World"
			add_child(p)
			_beds[key] = p
		if not p.playing:
			p.stream = s
			p.volume_db = -48.0
			p.play(randf() * s.get_length() * 0.9)
		p.volume_db = move_toward(p.volume_db, linear_to_db(loud) - 7.0, 30.0 * delta)


## null while it's still being made: the next call has it.
func _bed_stream(key: String) -> AudioStream:
	if _bed_cache.has(key):
		return _bed_cache[key]
	for path in recorded(key):
		var s := _round_and_round(load(path))
		_bed_cache[key] = s
		return s
	if (key in BEDS or ENGINES.has(key)) and not _synth_pending.has("bed:" + key):
		_synth_pending["bed:" + key] = WorkerThreadPool.add_task(func() -> void:
			var made := synth_engine(ENGINES[key]) if ENGINES.has(key) else synth_bed(key)
			_bed_done.call_deferred(key, made))
	return null


const BEDS: Array[String] = ["rain", "rain_roof", "wind", "engine_frame", "suit_jets"]


## Something that goes on and on, for whoever has a player of its own for it: an engine. null while it's being made.
func loop(key: String) -> AudioStream:
	return _bed_stream(key)


## Engines at a middling speed; what drives them changes the pitch. fire: bangs a second. body: how much of each bang is
## a low thump. rasp: how sharp it is. rattle: what shakes along. odd: how uneven one bang is to the next.
const ENGINES := {
	"engine_bike": {"fire": 46.0, "body": 0.55, "rasp": 0.75, "rattle": 0.10, "odd": 0.35, "lp": 2600.0},
	"engine_car": {"fire": 74.0, "body": 0.5, "rasp": 0.5, "rattle": 0.06, "odd": 0.12, "lp": 1900.0},
	"engine_diesel": {"fire": 30.0, "body": 0.9, "rasp": 0.35, "rattle": 0.32, "odd": 0.22, "lp": 1300.0},
}


## A second and a bit of an engine, whose end runs into its beginning: a row of bangs, one like the other or nearly.
static func synth_engine(e: Dictionary) -> AudioStreamWAV:
	var bangs := 48
	var each := int(RATE / float(e.fire))
	var n := bangs * each
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(e))
	for b in bangs:
		var loud := 1.0 + rng.randf_range(-1.0, 1.0) * float(e.odd) + (0.25 * float(e.odd) if b % 2 == 0 else 0.0)
		var tone := 1.0 + rng.randf_range(-0.05, 0.05)
		for i in each * 3:                               # each rings on under the next two
			var t := float(i) / RATE
			var u := float(i) / each
			var s := sin(TAU * float(e.fire) * tone * t) * exp(-1.6 * u) * float(e.body)
			s += (fmod(t * float(e.fire) * 2.0 * tone, 1.0) * 2.0 - 1.0) * exp(-3.0 * u) * float(e.rasp) * 0.5
			s += rng.randf_range(-1.0, 1.0) * exp(-5.0 * u) * float(e.rattle)
			buf[(b * each + i) % n] += s * loud * 0.5
	# twice through the filter, so that it has settled where the loop starts
	var k := 1.0 - exp(-TAU * float(e.lp) / RATE)
	var y := 0.0
	for round_ in 2:
		for i in n:
			y += (buf[i] - y) * k
			if round_ == 1:
				buf[i] = y
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, clampi(int(tanh(buf[i]) * 27000.0), -32768, 32767))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.data = bytes
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_end = n
	return st


func _bed_done(key: String, s: AudioStreamWAV) -> void:
	_bed_cache[key] = s
	if _synth_pending.has("bed:" + key):
		WorkerThreadPool.wait_for_task_completion(int(_synth_pending["bed:" + key]))
		_synth_pending.erase("bed:" + key)


## Seven seconds of rain, wind or a jet whose end runs into its beginning.
func synth_bed(key: String) -> AudioStreamWAV:
	var n := RATE * 7
	var over := RATE / 2                     # the last half second is mixed into the first
	var buf := PackedFloat32Array()
	buf.resize(n + over)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var low := 0.0
	var low2 := 0.0
	var high := 0.0
	var was := 0.0
	var tick := 0.0
	var tick_f := 0.0
	var ph := 0.0
	for i in n + over:
		var u := float(i) / n
		var x := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		match key:
			"rain":
				high = 0.82 * (high + x - was)
				was = x
				low += (high - low) * 0.75
				s = low * 0.42
				if rng.randf() < 0.004:                  # single drops, close by
					tick = rng.randf_range(0.15, 0.5)
					tick_f = rng.randf_range(0.06, 0.17)
			"rain_roof":
				low += (x - low) * 0.09
				low2 += (low - low2) * 0.2
				s = low2 * 2.2
				if rng.randf() < 0.0025:
					tick = rng.randf_range(0.1, 0.35)
					tick_f = rng.randf_range(0.015, 0.04)
			"engine_frame":                                  # a hum with a breath of fire over it; whole numbers of waves, so it loops
				low += (x - low) * 0.16
				low2 += (low - low2) * 0.2
				var w := u * TAU * 7.0
				s = low2 * 1.5 + (low - low2) * 0.35
				s += sin(w * 58.0) * 0.34 + sin(w * 116.0 + sin(w * 3.0) * 0.6) * 0.16 + sin(w * 174.0) * 0.06 + sin(w * 59.0) * 0.16
			"suit_jets":
				high = 0.7 * (high + x - was)
				was = x
				low += (high - low) * 0.35
				s = low * 0.75
			_:
				var swell := 0.55 + 0.3 * sin(u * TAU * 2.0) + 0.15 * sin(u * TAU * 5.0 + 1.0)
				low += (x - low) * (0.03 + 0.07 * swell)
				low2 += (low - low2) * 0.12
				s = low2 * (1.6 + 2.6 * swell) + (low - low2) * 0.35 * swell
		if tick > 0.004:
			ph += tick_f
			s += sin(ph * TAU) * tick * 0.5
			tick *= 0.985 if key == "rain" else 0.99
		buf[i] = s
	for i in over:
		var k := float(i) / over
		buf[i] = buf[i] * sqrt(k) + buf[n + i] * sqrt(1.0 - k)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, clampi(int(tanh(buf[i]) * 28000.0), -32768, 32767))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.data = bytes
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_end = n
	return st


## The recordings of a key that are there: <key>.ogg, <key>_2.ogg... Those that stay on this computer come before the game's.
func recorded(key: String) -> Array[String]:
	var out: Array[String] = []
	for dir: String in [LOCAL_SFX, SFX_DIR]:
		for i in range(1, 10):
			var found := ""
			for ext: String in EXTS:
				var p := "%s/%s%s.%s" % [dir, key, "" if i == 1 else "_%d" % i, ext]
				if ResourceLoader.exists(p):
					found = p
					break
			if found == "":
				break
			out.append(found)
		if not out.is_empty():
			break
	return out


## How it's made if nobody has recorded it: the game's own recipe, or the engine's. [] = there's no such sound.
func recipe(key: String) -> Array:
	return Registry.sound_recipes.get(key, RECIPES.get(key, []))


## Every take of a sound there is by now: recordings, or what's made from its recipe.
func takes(key: String) -> Array:
	if not _cache.has(key):
		var files := recorded(key)
		if files.is_empty() and not Registry.sound_recipes.has(key) and INSTEAD.has(key):
			files = recorded(INSTEAD[key])
		var out := files.map(func(p: String) -> AudioStream: return load(p))
		if out.is_empty() and not recipe(key).is_empty():
			out.append(SoundSynth.render(recipe(key)))
		_cache[key] = out
	return _cache[key]


## The AudioStream for a key (its first take), null if there's no such sound.
func stream(key: String) -> AudioStream:
	var all := takes(key.get_slice("*", 0))
	return all[0] if not all.is_empty() else null


## One of its takes, but not the last one again.
func _another(key: String) -> AudioStream:
	var all := takes(key)
	if all.size() < 2:
		return all[0] if not all.is_empty() else null
	var i := (int(_last_take.get(key, 0)) + randi_range(1, all.size() - 1)) % all.size()
	_last_take[key] = i
	return all[i]


## "smg*1.2" -> 1.2
static func _tone(key: String) -> float:
	return clampf(float(key.get_slice("*", 1)), 0.25, 4.0) if key.contains("*") else 1.0


## Working out a sound takes up to 40 ms, too long for the moment somebody fires. So another thread makes them all, one
## after the other, as soon as the game runs, and then the other takes. Whatever is wanted before its turn is made on the spot.
## The next time the game starts they're only read back.
func _make_early() -> void:
	var rows := {}
	for key: String in RECIPES.keys() + Registry.sound_recipes.keys():
		if recorded(key).is_empty() and (Registry.sound_recipes.has(key) or not INSTEAD.has(key) or recorded(INSTEAD[key]).is_empty()):
			rows[key] = recipe(key)
	var file := "%s/sounds_%08x.bin" % [MusicPieces.KEPT, hash([rows, TAKES, SoundSynth.HOW])]
	_synth_pending["sounds"] = WorkerThreadPool.add_task(func() -> void:
		var was := FileAccess.open(file, FileAccess.READ) if FileAccess.file_exists(file) else null
		var kept: Variant = was.get_var() if was else null
		var all: Dictionary = kept if kept is Dictionary else {}
		for i in 9:
			for key: String in rows:
				if _quitting:
					return
				if i < int(TAKES.get(key, 1)):
					var id := "%s %d" % [key, i]
					var made := SoundSynth.of(all[id]) if all.has(id) else SoundSynth.render(SoundSynth.take(rows[key], i))
					all[id] = made.data
					_sound_done.call_deferred(key, i, made)
		if not kept is Dictionary:
			MusicPieces.store(file, "sounds").store_var(all)
		_sound_done.call_deferred("", 0, null))


func _sound_done(key: String, i: int, s: AudioStreamWAV) -> void:
	if key == "":
		if _synth_pending.has("sounds"):
			WorkerThreadPool.wait_for_task_completion(int(_synth_pending.sounds))
			_synth_pending.erase("sounds")
	elif not _cache.has(key):
		_cache[key] = [s]
	elif (_cache[key] as Array).size() == i:
		(_cache[key] as Array).append(s)


# ------------------------------------------------------------------ pools

func _free_2d() -> AudioStreamPlayer:
	for p in _pool2d:
		if not p.playing:
			return p
	var p: AudioStreamPlayer = _pool2d.pop_front()
	_pool2d.append(p)
	return p


func _free_3d() -> AudioStreamPlayer3D:
	for p in _pool3d:
		if not p.playing:
			return p
	var p: AudioStreamPlayer3D = _pool3d.pop_front()
	_pool3d.append(p)
	return p


func _pitch(key: String, jitter: float) -> float:
	var j: float = VARY.get(key, 0.065) if jitter < 0.0 else jitter
	var p: float = 1.0 + randf_range(-j, j) * (1.0 + float(_repeat.get(key, 0)) * 0.2)
	var last: float = _last_pitch.get(key, 0.0)
	if j > 0.0 and absf(p - last) < j * 0.3:
		p += j * 0.5 * (1.0 if p < 1.0 else -1.0)
	_last_pitch[key] = p
	return p


func _fatigue(key: String) -> float:
	var now := Time.get_ticks_msec()
	var last: int = _last_time.get(key, -10000)
	_last_time[key] = now
	if now - last < 700:
		_repeat[key] = mini(_repeat.get(key, 0) + 1, 5)
	else:
		_repeat[key] = 0
	return -minf(_repeat[key] * 0.7, 3.5)

