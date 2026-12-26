class_name Companion
extends ForgePlayer
## Somebody who comes along and fights beside the player (BERT-FORGE §7.11). The body, the guns and the
## abilities are a player character's; a CompanionBrain drives it. They aren't "the player": they set off no
## triggers, pick nothing up, and the player's shots go past them (Combat.friends).
##
## Rows are the COMPANIONS of the manifest's "companions" table, {id: row}:
##   character   whose body, weapons and abilities (the id itself if left out)
##   name        what they're called, if it isn't the character's name
##   damage      0.6   how hard they hit, next to a player with the same gun
##   skill       1     how well they aim: 0, 1 or 2 (BotBrain.SKILL)
##   near        3.0   how close they stay, m         leash   14.0   how far they go for a fight, m
##   gets_up     14.0  seconds until they're back on their feet by themselves (0: only with help)
##   lines       {join, fight, down, up, wait, come, go, leave: [what they say]}
##   ...and anything of the character's row they should have differently: hp, speed, start_weapons, abilities
## A level brings them ("companions" in the sidecar), or the player meets them there: Party.

signal went_down(who: Companion)
signal got_up(who: Companion)

const OWN := ["key", "character", "name", "damage", "skill", "near", "leash", "gets_up", "lines"]
const HELPED := 0.6             # of max health, helped up
const ALONE := 0.35             # getting up by themselves
const CALM_AFTER := 6.0         # seconds without a scratch before they start to recover
const RECOVER := 0.04           # of max health a second

var id := ""
var row := {}
var leader: ForgePlayer
var waiting := false            # told to stay where `post` is
var post := Vector3.ZERO
var down_t := 0.0
var _unhurt := 0.0
var _quiet := 0.0
var _tag: Label3D


static func create(id_: String) -> Companion:
	var c := Companion.new()
	c.id = id_
	c.row = Registry.companion(id_)
	var b := CompanionBrain.new()
	b.difficulty = int(c.row.get("skill", 1))
	c.setup(str(c.row.get("character", id_)), b, false)
	for k: String in c.row:
		if not OWN.has(k):
			c.profile[k] = c.row[k]
	c.display_name = str(c.row.get("name", c.profile.get("name", id_)))
	c.name = "Companion_" + id_
	return c


func _groups() -> Array:
	return ["companion", "combatant", "interactable"]


func _ready() -> void:
	super()
	reflex_enabled = false
	damage_scale = float(row.get("damage", 0.6))
	_tag = Label3D.new()
	_tag.text = display_name
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.position.y = 2.15
	_tag.pixel_size = 0.004
	_tag.font_size = 26
	_tag.outline_size = 6
	_tag.modulate = color()
	add_child(_tag)


func _process(_delta: float) -> void:
	_tag.visible = not Cutscene.active() and is_instance_valid(leader) and leader.global_position.distance_to(global_position) < 16.0


func color() -> Color:
	return Color(str(profile.get("color", "#8fe388")))


func num(k: String, or_else: float) -> float:
	return float(row.get(k, or_else))


func _physics_process(delta: float) -> void:
	_quiet = maxf(_quiet - delta, 0.0)
	_unhurt += delta
	if not dead and _unhurt > CALM_AFTER and hp < max_hp:
		hp = minf(hp + max_hp * RECOVER * delta, max_hp)
	super(delta)


## A little quicker while catching up, so nobody has to wait for them.
func _base_speed() -> float:
	var behind := is_instance_valid(leader) and leader.global_position.distance_to(global_position) > 8.0
	return super() * (1.15 if behind else 1.0)


func say(what: String, whenever := false) -> void:
	var list: Array = (row.get("lines", {}) as Dictionary).get(what, [])
	if list.is_empty() or (_quiet > 0.0 and not whenever) or Cutscene.active():
		return
	_quiet = 6.0
	Sfx.play_at("talk", global_position + Vector3.UP * 1.6)
	Sfx.subtitle_requested.emit("%s: %s" % [display_name, Keys.fill(str(list.pick_random()))], 3.0)


# ------------------------------------------------------------------ hurt, down and up again

func take_damage(info: Dictionary) -> Dictionary:
	if info.get("kind", "") == "fall":
		return {}
	var r := super(info)
	if float(r.get("dealt", 0.0)) > 0.0:
		_unhurt = 0.0
	return r


## Nobody loses a friend for good in the middle of a level: they're out of the fight until they get up.
func die(killer: Node = null) -> void:
	if dead:
		return
	dead = true
	deaths += 1
	hp = 0.0
	down_t = num("gets_up", 14.0)
	sliding = false
	rolling = false
	charging = false
	mantling = false
	hurdling = false
	shape.disabled = false
	input.clear()
	collision_layer = 0
	if body_model:
		body_model.move_speed = 0.0
		body_model.stance = "down"
	Sfx.play_at("death", global_position)
	say("down", true)
	HUD.toast("%s is down" % display_name, UiKit.WARN)
	Story.emit_event("companion_down", {"id": id})
	if MissionDirector.current:
		MissionDirector.current.radio_event("down:" + id)
	went_down.emit(self)
	died.emit(self, killer)


func _dead_update(delta: float, _real: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0, 20.0 * delta)
	velocity.y -= gravity * delta
	move_and_slide()
	if down_t > 0.0:
		down_t -= delta
		if down_t <= 0.0:
			get_up(ALONE)


func get_up(health := HELPED) -> void:
	if not dead:
		return
	dead = false
	hp = max_hp * health
	iframe_t = 1.5
	_unhurt = 0.0
	collision_layer = Layers.PLAYER
	if body_model:
		body_model.stance = ""
	Sfx.play_at("heal", global_position)
	say("up", true)
	Story.emit_event("companion_up", {"id": id})
	got_up.emit(self)


# ------------------------------------------------------------------ talking to them

## Standing next to somebody shouldn't put their name over every door: you have to look at them.
func interact_prompt(actor: Node) -> String:
	if dead:
		return "Help %s up" % display_name
	var a := actor as ForgePlayer
	if a == null:
		return ""
	var at := a.aim_transform()
	var to := aim_point() - at.origin
	if to.length() > 2.6 or (-at.basis.z).dot(to.normalized()) < 0.93:
		return ""
	return "Ask %s to %s" % [display_name, "come along" if waiting else "wait here"]


func interact(_actor: Node) -> void:
	if dead:
		get_up(HELPED)
	elif waiting:
		come()
	else:
		stay(global_position)
		say("wait", true)


func stay(at: Vector3) -> void:
	waiting = true
	post = at


func come(quietly := false) -> void:
	waiting = false
	(brain as CompanionBrain).ordered = null
	if not quietly:
		say("come", true)


func set_facing(y: float) -> void:
	super(y)
	pitch = 0.0


func save_state() -> Dictionary:
	return {"id": id, "pos": global_position, "yaw": rotation.y, "hp": hp, "waiting": waiting, "post": post}


func load_state(d: Dictionary) -> void:
	hp = maxf(float(d.hp), max_hp * Checkpoint.MIN_HP)
	waiting = d.waiting == true
	post = d.post
