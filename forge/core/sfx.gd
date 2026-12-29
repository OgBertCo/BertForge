extends Node
## Sfx: pooled sound, audio buses, muffle, voice and music (BERT-FORGE §13.2).
## Every key has a synthesized fallback (no audio files needed). Drop a recorded clip in
## res://game/assets/sfx/<key>.ogg or .wav and it is used instead.

signal subtitle_requested(text: String, seconds: float)
## A sound begins that can be heard from here: `at` is null for one without a place, `db` how loud it is at the ears.
signal sounded(key: String, at: Variant, db: float)

const RATE := 22050
const SFX_DIR := "res://game/assets/sfx"
const POOL_2D := 24
const POOL_3D := 40

## Synth recipes: layers of {w: noise|sine|square|saw|tri, f0, f1 (Hz sweep), d (s), g (gain),
## a (attack s), decay (exp rate), lp / hp (one-pole cutoffs, Hz), delay (s), crush (bit steps)}.
const RECIPES := {
	"pistol": [{"w": "noise", "d": 0.2, "g": 0.9, "lp": 5200, "decay": 26}, {"w": "sine", "f0": 190, "f1": 55, "d": 0.14, "g": 0.7, "decay": 26}],
	"smg": [{"w": "noise", "d": 0.12, "g": 0.75, "lp": 6500, "decay": 38}, {"w": "square", "f0": 150, "f1": 70, "d": 0.07, "g": 0.25, "decay": 40}],
	"rifle": [{"w": "noise", "d": 0.24, "g": 0.95, "lp": 4200, "decay": 20}, {"w": "sine", "f0": 140, "f1": 45, "d": 0.2, "g": 0.8, "decay": 18}],
	"shotgun": [{"w": "noise", "d": 0.42, "g": 1.0, "lp": 2600, "decay": 11}, {"w": "sine", "f0": 110, "f1": 38, "d": 0.3, "g": 0.9, "decay": 12}],
	"rail": [{"w": "saw", "f0": 2400, "f1": 300, "d": 0.45, "g": 0.4, "decay": 7, "lp": 7000}, {"w": "noise", "d": 0.3, "g": 0.5, "hp": 2000, "decay": 12}],
	"plasma": [{"w": "square", "f0": 900, "f1": 220, "d": 0.16, "g": 0.35, "decay": 18, "lp": 4000}, {"w": "sine", "f0": 400, "f1": 120, "d": 0.16, "g": 0.4, "decay": 16}],
	"rocket_fire": [{"w": "noise", "d": 0.7, "g": 0.85, "lp": 1600, "decay": 5}, {"w": "saw", "f0": 120, "f1": 60, "d": 0.5, "g": 0.25, "decay": 6, "lp": 900}],
	"grenade_launch": [{"w": "sine", "f0": 220, "f1": 70, "d": 0.18, "g": 0.9, "decay": 18}, {"w": "noise", "d": 0.1, "g": 0.4, "lp": 2000, "decay": 30}],
	"crossbow": [{"w": "tri", "f0": 600, "f1": 180, "d": 0.12, "g": 0.6, "decay": 24}, {"w": "noise", "d": 0.08, "g": 0.4, "hp": 1500, "decay": 40}],
	"explosion": [{"w": "noise", "d": 1.4, "g": 1.0, "lp": 900, "decay": 3.2}, {"w": "sine", "f0": 70, "f1": 25, "d": 1.0, "g": 1.0, "decay": 4}],
	"punch": [{"w": "noise", "d": 0.12, "g": 0.8, "lp": 1200, "decay": 32}, {"w": "sine", "f0": 120, "f1": 50, "d": 0.1, "g": 0.8, "decay": 30}],
	"swing": [{"w": "noise", "d": 0.22, "g": 0.45, "lp": 1800, "hp": 400, "decay": 10, "a": 0.06}],
	"blade_hit": [{"w": "noise", "d": 0.18, "g": 0.6, "hp": 1800, "decay": 22}, {"w": "sine", "f0": 1700, "f1": 900, "d": 0.2, "g": 0.25, "decay": 14}],
	"hit_flesh": [{"w": "noise", "d": 0.1, "g": 0.6, "lp": 900, "decay": 35}],
	"hit_metal": [{"w": "sine", "f0": 2300, "f1": 1900, "d": 0.18, "g": 0.35, "decay": 20}, {"w": "noise", "d": 0.05, "g": 0.4, "hp": 3000, "decay": 60}],
	"ricochet": [{"w": "sine", "f0": 3000, "f1": 1200, "d": 0.22, "g": 0.25, "decay": 12}],
	"impact": [{"w": "noise", "d": 0.08, "g": 0.45, "lp": 2500, "decay": 45}],
	"reload_out": [{"w": "square", "f0": 900, "f1": 700, "d": 0.04, "g": 0.3, "decay": 70}, {"w": "noise", "d": 0.05, "g": 0.25, "hp": 2500, "decay": 60}],
	"reload_in": [{"w": "square", "f0": 600, "f1": 1100, "d": 0.05, "g": 0.35, "decay": 60}, {"w": "noise", "d": 0.06, "g": 0.3, "hp": 2000, "decay": 50, "delay": 0.03}],
	"pump": [{"w": "noise", "d": 0.08, "g": 0.4, "hp": 1200, "decay": 40}, {"w": "noise", "d": 0.08, "g": 0.45, "lp": 3000, "decay": 40, "delay": 0.14}],
	"dry_fire": [{"w": "square", "f0": 1500, "f1": 1400, "d": 0.03, "g": 0.25, "decay": 90}],
	"pickup": [{"w": "sine", "f0": 660, "f1": 660, "d": 0.08, "g": 0.4, "decay": 20}, {"w": "sine", "f0": 990, "f1": 990, "d": 0.12, "g": 0.4, "decay": 16, "delay": 0.07}],
	"pickup_health": [{"w": "sine", "f0": 520, "f1": 780, "d": 0.25, "g": 0.4, "decay": 9}],
	"footstep": [{"w": "noise", "d": 0.06, "g": 0.25, "lp": 700, "decay": 50}],
	"splash": [{"w": "noise", "d": 0.55, "g": 0.7, "lp": 2600, "hp": 250, "decay": 7, "a": 0.01}, {"w": "sine", "f0": 320, "f1": 90, "d": 0.16, "g": 0.4, "decay": 16}],
	"wade": [{"w": "noise", "d": 0.22, "g": 0.4, "lp": 1500, "hp": 300, "decay": 15, "a": 0.03}],
	"stroke": [{"w": "noise", "d": 0.4, "g": 0.3, "lp": 900, "hp": 150, "decay": 7, "a": 0.12}],
	"rung": [{"w": "sine", "f0": 420, "f1": 380, "d": 0.09, "g": 0.22, "decay": 38}, {"w": "noise", "d": 0.05, "g": 0.25, "lp": 1600, "decay": 50}],
	"zip": [{"w": "saw", "f0": 210, "f1": 230, "d": 0.24, "g": 0.1, "decay": 5, "a": 0.03, "lp": 1500}, {"w": "noise", "d": 0.24, "g": 0.3, "lp": 3200, "hp": 700, "decay": 6, "a": 0.03}],
	"hook": [{"w": "noise", "d": 0.16, "g": 0.4, "hp": 900, "decay": 18}, {"w": "sine", "f0": 520, "f1": 1300, "d": 0.14, "g": 0.25, "decay": 14}],
	"hook_bite": [{"w": "sine", "f0": 1500, "f1": 1180, "d": 0.16, "g": 0.35, "decay": 20}, {"w": "noise", "d": 0.06, "g": 0.45, "hp": 1500, "decay": 45}],
	"gasp": [{"w": "noise", "d": 0.45, "g": 0.35, "lp": 2600, "hp": 700, "decay": 5, "a": 0.16}],
	"jump": [{"w": "noise", "d": 0.08, "g": 0.18, "lp": 900, "decay": 40}],
	"land": [{"w": "noise", "d": 0.1, "g": 0.35, "lp": 500, "decay": 35}, {"w": "sine", "f0": 90, "f1": 50, "d": 0.08, "g": 0.4, "decay": 40}],
	"kick": [{"w": "noise", "d": 0.15, "g": 0.85, "lp": 900, "decay": 25}, {"w": "sine", "f0": 140, "f1": 45, "d": 0.14, "g": 0.9, "decay": 22}],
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
	"heal": [{"w": "sine", "f0": 440, "f1": 880, "d": 0.4, "g": 0.3, "decay": 6}],
	"coin": [{"w": "square", "f0": 988, "f1": 988, "d": 0.06, "g": 0.25, "decay": 30}, {"w": "square", "f0": 1319, "f1": 1319, "d": 0.2, "g": 0.25, "decay": 14, "delay": 0.06}],
	"talk": [{"w": "square", "f0": 380, "f1": 420, "d": 0.03, "g": 0.12, "decay": 60}],
	"fire_out": [{"w": "noise", "d": 0.9, "g": 0.5, "hp": 1500, "decay": 5}, {"w": "noise", "d": 0.4, "g": 0.4, "lp": 600, "decay": 9}],
	"fire_lit": [{"w": "noise", "d": 0.7, "g": 0.6, "lp": 900, "decay": 4, "a": 0.08}, {"w": "noise", "d": 0.25, "g": 0.4, "hp": 1800, "decay": 14, "delay": 0.05}],
	"thunder": [{"w": "noise", "d": 0.5, "g": 0.9, "hp": 400, "decay": 9}, {"w": "noise", "d": 3.4, "g": 1.4, "lp": 340, "decay": 1.3, "a": 0.03}, {"w": "sine", "f0": 58, "f1": 30, "d": 2.2, "g": 0.8, "decay": 1.8, "a": 0.05}, {"w": "noise", "d": 1.6, "g": 0.9, "lp": 520, "decay": 3.0, "a": 0.12, "delay": 0.45}],
	"thunder_far": [{"w": "noise", "d": 4.2, "g": 1.5, "lp": 190, "decay": 0.9, "a": 0.5}, {"w": "noise", "d": 2.4, "g": 1.1, "lp": 260, "decay": 1.6, "a": 0.35, "delay": 1.1}],
	"slam": [{"w": "noise", "d": 0.8, "g": 1.0, "lp": 700, "decay": 4.5}, {"w": "sine", "f0": 60, "f1": 28, "d": 0.6, "g": 1.0, "decay": 5}],
	"turret": [{"w": "square", "f0": 400, "f1": 300, "d": 0.08, "g": 0.3, "decay": 35}, {"w": "noise", "d": 0.08, "g": 0.4, "lp": 5000, "decay": 40}],
	"charge": [{"w": "saw", "f0": 120, "f1": 700, "d": 0.6, "g": 0.2, "decay": 1.5, "lp": 2500}],
	"spawn": [{"w": "sine", "f0": 200, "f1": 800, "d": 0.3, "g": 0.3, "decay": 6}, {"w": "noise", "d": 0.3, "g": 0.2, "hp": 3000, "decay": 8}],
	"hitmarker": [{"w": "sine", "f0": 2600, "f1": 2600, "d": 0.03, "g": 0.25, "decay": 80}],
	"killmarker": [{"w": "sine", "f0": 1800, "f1": 1800, "d": 0.05, "g": 0.3, "decay": 40}, {"w": "sine", "f0": 2700, "f1": 2700, "d": 0.08, "g": 0.3, "decay": 30, "delay": 0.05}],
}

const VOICE_LIFT := 6.0       # voices sit this far above the rest

## How many metres a sound carries, unless whoever plays it says so. Beyond that there's nothing at all.
const CARRY := {"footstep": 22.0, "wade": 20.0, "stroke": 16.0, "splash": 30.0, "jump": 12.0, "land": 20.0, "slide": 20.0, "rung": 14.0, "gasp": 14.0, "swing": 14.0, "punch": 24.0,
	"kick": 26.0, "hit_flesh": 22.0, "blade_hit": 26.0, "hit_metal": 26.0, "ricochet": 22.0, "impact": 22.0, "hurt": 18.0, "death": 30.0, "reload_out": 12.0, "reload_in": 12.0, "pump": 14.0,
	"dry_fire": 10.0, "pickup": 12.0, "pickup_health": 12.0, "coin": 14.0, "buy": 14.0, "heal": 14.0, "cloak": 14.0, "dash": 24.0, "shield": 26.0, "hook": 26.0, "hook_bite": 26.0, "talk": 20.0,
	"door": 22.0, "door_locked": 18.0, "glass": 35.0, "charge": 35.0, "car_door": 25.0, "drink": 14.0, "burp": 24.0, "flame": 40.0, "turret": 45.0, "slam": 45.0, "emp": 45.0, "explosion": 75.0}
const CARRIES := 40.0         # the rest
const EARSHOT := 60.0         # metres: from this far a gunfight between others is heard, or as far as the gun shoots if that's less...
const LEAST := 30.0           # ...but no less than this
const WHIZZ := 8.0            # a shot that comes this close to your ears is heard from as far as the gun shoots: that one means you

## Per-key gain trims (dB) and pitch variation overrides.
const GAIN := {"footstep": -8.0, "ui_hover": -6.0, "talk": -8.0}
const VARY := {"reload_out": 0.02, "reload_in": 0.02, "pump": 0.02, "ui_click": 0.0, "objective": 0.0, "bearings": 0.0, "lift_ding": 0.0, "lift_hum": 0.0, "wave": 0.0, "flag_taken": 0.0, "flag_lost": 0.0, "flag_home": 0.0}

var _cache := {}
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
	var s := stream(key)
	if s == null:
		return
	var p := _free_2d()
	p.stream = s
	p.bus = bus
	p.volume_db = db + GAIN.get(key, 0.0) + _fatigue(key) + randf_range(-1.2, 1.2)
	p.pitch_scale = _pitch(key, jitter)
	p.play()
	sounded.emit(key, null, p.volume_db)


func ui(key := "ui_click") -> void:
	play(key, -2.0, 0.0, "UI")


## A sound with a place. It gets quieter with distance and stops at `max_dist` metres (0: what CARRY says).
func play_at(key: String, pos: Vector3, db := 0.0, max_dist := 0.0, jitter := -1.0) -> void:
	if max_dist <= 0.0:
		max_dist = CARRY.get(key, CARRIES)
	if from_ears(pos) >= max_dist:
		return                                 # and it takes nobody else's turn
	var s := stream(key)
	if s == null:
		return
	var p := _free_3d()
	p.stream = s
	p.global_position = pos
	p.max_distance = max_dist
	p.volume_db = db + GAIN.get(key, 0.0) + _fatigue(key) + randf_range(-1.2, 1.2)
	p.pitch_scale = _pitch(key, jitter)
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
var _synth_cache := {}
var _synth_pending := {}
var music_bpm := {}           # res:// path -> bpm, for beat sync of recorded tracks


## What play_music() was last asked for ("" when stopped).
func music_id() -> String:
	return _music_id


## Plays a track with a crossfade: a res:// path or "synth:<style>" (see MusicSynth).
func play_music(path: String, fade := 1.5) -> void:
	if path == _music_id and _music.playing:
		return
	_music_id = path
	if path.begins_with("synth:"):
		var style := path.substr(6)
		if _synth_cache.has(style):
			_start_music(_synth_cache[style], fade, MusicSynth.bpm(style))
		elif not _synth_pending.has(style):
			# Every pool task must be collected with wait_for_task_completion, or quitting crashes.
			_synth_pending[style] = WorkerThreadPool.add_task(func() -> void:
				var s := MusicSynth.render(style)
				_synth_done.call_deferred(style, s, path))
		return
	if path == "" or not ResourceLoader.exists(path):
		stop_music(fade)
		return
	_start_music(load(path), fade, float(music_bpm.get(path, 0.0)))


func _synth_done(style: String, s: AudioStreamWAV, path: String) -> void:
	_synth_cache[style] = s
	if _synth_pending.has(style):
		WorkerThreadPool.wait_for_task_completion(int(_synth_pending[style]))
		_synth_pending.erase(style)
	if _music_id == path:
		_start_music(s, 1.5, MusicSynth.bpm(style))


## 0..1 through the current beat of the playing music, or -1 with no beat-synced track.
func beat_phase() -> float:
	if _music_bpm <= 0.0 or not _music.playing:
		return -1.0
	var t := _music.get_playback_position() + AudioServer.get_time_since_last_mix()
	return fmod(t * _music_bpm / 60.0, 1.0)


func _start_music(s: AudioStream, fade: float, bpm: float) -> void:
	_music_bpm = bpm
	var old := _music
	_music = _music_b
	_music_b = old
	_music.stream = s
	_music.volume_db = -40.0
	_music.play()
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_music, "volume_db", 0.0, fade)
	tw.parallel().tween_property(_music_b, "volume_db", -40.0, fade)
	tw.tween_callback(_music_b.stop)


func stop_music(fade := 1.0) -> void:
	_music_id = ""
	_music_bpm = 0.0
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_music, "volume_db", -40.0, fade)
	tw.tween_callback(_music.stop)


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
	for ext in ["ogg", "wav", "mp3"]:
		var path := "%s/%s.%s" % [SFX_DIR, key, ext]
		if ResourceLoader.exists(path):
			var s: AudioStream = (load(path) as AudioStream).duplicate()
			if s is AudioStreamWAV:
				(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
				(s as AudioStreamWAV).loop_end = int(s.get_length() * (s as AudioStreamWAV).mix_rate)
			else:
				s.set("loop", true)
			_bed_cache[key] = s
			return s
	if (key in ["rain", "rain_roof", "wind"] or ENGINES.has(key)) and not _synth_pending.has("bed:" + key):
		_synth_pending["bed:" + key] = WorkerThreadPool.add_task(func() -> void:
			var made := synth_engine(ENGINES[key]) if ENGINES.has(key) else synth_bed(key)
			_bed_done.call_deferred(key, made))
	return null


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


## Seven seconds of rain or wind whose end runs into its beginning.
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


## The AudioStream for a key: a recorded clip if present, else the synthesized recipe.
func stream(key: String) -> AudioStream:
	if _cache.has(key):
		return _cache[key]
	var s: AudioStream = null
	for ext in ["ogg", "wav", "mp3"]:
		var p := "%s/%s.%s" % [SFX_DIR, key, ext]
		if ResourceLoader.exists(p):
			s = load(p)
			break
	if s == null and RECIPES.has(key):
		s = synth(RECIPES[key])
	_cache[key] = s
	return s


## Working out a sound takes up to 25 ms, too long for the moment somebody fires. So another thread makes them all, one
## after the other, as soon as the game runs. Whatever is wanted before its turn is made on the spot (stream).
func _make_early() -> void:
	var those := RECIPES.keys().filter(func(key: String) -> bool:
		return not ["ogg", "wav", "mp3"].any(func(ext: String) -> bool: return ResourceLoader.exists("%s/%s.%s" % [SFX_DIR, key, ext])))
	_synth_pending["sounds"] = WorkerThreadPool.add_task(func() -> void:
		for key: String in those:
			if _quitting:
				break
			var made := synth(RECIPES[key])
			_sound_done.call_deferred(key, made)
		_sound_done.call_deferred("", null))


func _sound_done(key: String, s: AudioStreamWAV) -> void:
	if key == "":
		if _synth_pending.has("sounds"):
			WorkerThreadPool.wait_for_task_completion(int(_synth_pending.sounds))
			_synth_pending.erase("sounds")
	elif not _cache.has(key):
		_cache[key] = s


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


# ------------------------------------------------------------------ synthesis

static func synth(layers: Array) -> AudioStreamWAV:
	var total := 0.0
	for l: Dictionary in layers:
		total = maxf(total, float(l.get("d", 0.2)) + float(l.get("delay", 0.0)))
	var n := int(total * RATE) + 1
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(layers))
	for l: Dictionary in layers:
		var w: String = l.get("w", "noise")
		var d: float = l.get("d", 0.2)
		var g: float = l.get("g", 0.5)
		var a: float = l.get("a", 0.002)
		var decay: float = l.get("decay", 0.0)
		var f0: float = l.get("f0", 440.0)
		var f1: float = l.get("f1", f0)
		var lp: float = l.get("lp", 0.0)
		var hp: float = l.get("hp", 0.0)
		var crush: float = l.get("crush", 0.0)
		var off := int(float(l.get("delay", 0.0)) * RATE)
		var ln := int(d * RATE)
		var phase := 0.0
		var lp_y := 0.0
		var hp_y := 0.0
		var hp_x := 0.0
		var lp_k := 1.0 - exp(-TAU * lp / RATE) if lp > 0.0 else 1.0
		var hp_k := exp(-TAU * hp / RATE) if hp > 0.0 else 0.0
		for i in ln:
			var t := float(i) / RATE
			var u := t / d
			var f := f0 * pow(f1 / f0, u) if f0 > 0.0 and f1 > 0.0 else f0
			phase = fmod(phase + f / RATE, 1.0)
			var s := 0.0
			match w:
				"noise": s = rng.randf_range(-1.0, 1.0)
				"sine": s = sin(phase * TAU)
				"square": s = 1.0 if phase < 0.5 else -1.0
				"saw": s = phase * 2.0 - 1.0
				"tri": s = 1.0 - 4.0 * absf(phase - 0.5)
			if crush > 0.0:
				s = round(s * crush) / crush
			if lp > 0.0:
				lp_y += (s - lp_y) * lp_k
				s = lp_y
			if hp > 0.0:
				var y := hp_k * (hp_y + s - hp_x)
				hp_x = s
				hp_y = y
				s = y
			var env := minf(t / maxf(a, 0.0001), 1.0)
			if decay > 0.0:
				env *= exp(-decay * t)
			else:
				env *= 1.0 - u
			env *= minf((d - t) / 0.01, 1.0)   # no click at the tail
			var idx := off + i
			if idx < n:
				buf[idx] += s * env * g
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var v := clampi(int(tanh(buf[i] * 1.1) * 30000.0), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = bytes
	return st
