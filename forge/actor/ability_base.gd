class_name AbilityBase
extends RefCounted
## One ability in a character's slot (BERT-FORGE §8.3). The player calls these hooks; abilities
## never patch the player script. Row keys: name, icon, cooldown, active, toggle, passive, hold,
## cost (gauge), script, plus anything the ability reads itself.

var player: Node3D             # ForgePlayer (typed loosely so bots / other bodies can host kits)
var row: Dictionary
var slot := 0
var cooldown_left := 0.0
var active_left := 0.0
var on := false                # toggles
var held := false              # hold abilities


func setup(p: Node3D, r: Dictionary, s: int) -> void:
	player = p
	row = r
	slot = s
	_setup()


## Override for one-time initialisation.
func _setup() -> void:
	pass


# ------------------------------------------------------------------ input hooks
func use() -> void: pass                                 # key pressed
func release() -> void: pass                             # key released (hold abilities)
func tick(real: float) -> void: pass                     # every physics frame
func info() -> Dictionary: return {}                     # HUD: fill (0..1), stacks, label, ready

# ------------------------------------------------------------------ optional overrides
func move_mult() -> float: return 1.0
func damage_mult_vs(target: Node) -> float: return 1.0
func damage_taken_mult() -> float: return 1.0
func on_kill(enemy: Node) -> void: pass
func on_hit(enemy: Node, result: Dictionary) -> void: pass
func on_damaged(amount: float, from_pos: Vector3) -> float: return amount   # can reduce / negate
func on_lethal(amount: float, from_pos: Vector3) -> bool: return false       # true = saved
func on_enemy_kick(enemy: Node) -> bool: return false   # true = replaced the kick
func on_jump_pressed() -> bool: return false             # true = consumed
func gauge_drain() -> float: return 0.0                  # per second while on
func wants_reflex() -> bool: return false                # forces Reflex Time on (guided shots, volleys)
func bot_would(_far: float) -> bool: return true         # would a bot use it now, with somebody that many metres away?
func hides_player() -> bool: return false                # cloak: enemies can't see past ~1.3 m
func pose_fp() -> String: return ""                      # first-person presentation cue
func pose_tp() -> String: return ""                      # third-person presentation cue


# ------------------------------------------------------------------ helpers

func is_passive() -> bool:
	return bool(row.get("passive", false))


func is_toggle() -> bool:
	return bool(row.get("toggle", false))


func ready_to_use() -> bool:
	return cooldown_left <= 0.0 and active_left <= 0.0


func cost() -> float:
	return float(row.get("cost", 0.0))


## Spends gauge if there is enough. Returns false (and plays a dry click) otherwise.
func pay() -> bool:
	var c := cost()
	if c <= 0.0:
		return true
	if float(player.get("gauge")) < c:
		Sfx.by(player, "dry_fire")
		return false
	player.set("gauge", float(player.get("gauge")) - c)
	return true


func start_cooldown(mult := 1.0) -> void:
	cooldown_left = float(row.get("cooldown", 0.0)) * mult


func start_active() -> void:
	active_left = float(row.get("active", 0.0))


## Ticks the cooldown and active timers; call from the kit every frame.
func _tick_timers(real: float) -> void:
	if active_left > 0.0:
		active_left = maxf(active_left - real, 0.0)
		if active_left <= 0.0:
			_on_active_end()
	elif cooldown_left > 0.0:
		cooldown_left = maxf(cooldown_left - real, 0.0)


func _on_active_end() -> void:
	start_cooldown()


## Default HUD info built from the timers; abilities can extend it.
func base_info() -> Dictionary:
	var cd: float = row.get("cooldown", 0.0)
	var out := {"name": row.get("name", ""), "icon": row.get("icon", ""), "ready": ready_to_use(), "on": on,
		"active": active_left > 0.0, "passive": is_passive(), "cooldown": cooldown_left,
		"fill": 1.0 - (cooldown_left / cd if cd > 0.0 else 0.0), "stacks": 0, "label": ""}
	out.merge(info(), true)
	return out


func world() -> Node3D:
	return player.get_tree().current_scene as Node3D if player and player.is_inside_tree() else null
