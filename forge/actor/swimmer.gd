class_name Swimmer
extends RefCounted
## A ForgePlayer in deep water (BERT-FORGE §4.11). They float with the head out; looking down and swimming, or
## crouch, dives; jump comes up. Swimming against the side climbs out. Under water the hands are busy, and there's
## `breath` seconds of air (0 in MOVEMENT or the profile: no need of any).

const HURT := 9.0                # damage a second without air

var p: ForgePlayer
var active := false
var under := false               # the eyes are under
var speed := 4.4
var breath_max := 18.0
var breath := 18.0
var _stroke := 0.0
var _drown := 0.0


func _init(player: ForgePlayer) -> void:
	p = player


## Takes over the frame's movement while it returns true.
func tick(delta: float, real: float) -> bool:
	var w := p.wading
	if active:
		if w.depth < 0.95 or (p.is_on_floor() and w.depth < Wading.OVER - 0.05):
			_leave()
	elif w.depth > Wading.OVER:
		_enter()
	var was := under
	under = active and p.head.global_position.y < float(w.cell.surface) - 0.03
	_breathe(real, was)
	if not active:
		return false
	_swim(delta, real)
	return true


func _enter() -> void:
	active = true
	p.sliding = false
	p.rolling = false
	p.momentum = false
	p.charging = false
	p.kicks = 0
	p.kick_bonus = 0


func _leave() -> void:
	active = false
	p._was_floor = true                          # no thud: the water took the fall


func _breathe(real: float, was: bool) -> void:
	if not under or breath_max <= 0.0 or not p.is_local:
		if was and breath < breath_max * 0.5 and p.is_local:
			Sfx.play_at("gasp", p.head.global_position)
		breath = minf(breath + real * breath_max * 0.4, breath_max)
		_drown = 0.0
		return
	breath = maxf(breath - real, 0.0)
	if breath <= 0.0:
		_drown -= real
		if _drown <= 0.0:
			_drown = 1.0
			p.take_damage({"amount": HURT, "kind": "drown", "point": p.head.global_position, "dir": Vector3.UP})


func _swim(delta: float, real: float) -> void:
	var boost := p.reflex_move_boost()
	var w := p.wading.cell
	var m := p.input.move
	var flat := p._wish_dir()
	var to := flat
	var floats := float(w.surface) - Wading.FLOAT if not w.full or w.shaft else INF      # where the feet hang at the surface
	var y := p.global_position.y
	var up := 0.0
	if p.input.is_held("jump"):
		up = 1.0
	elif p.input.is_held("crouch"):
		up = -1.0
	elif p.brain.dives and absf(m.y) > 0.1 and (under or p.pitch < -0.45):
		var fwd := -p.global_basis.z * -m.y
		to = flat - fwd + fwd * cos(p.pitch)
		up = sin(p.pitch) * -m.y
	var target := Vector3(to.x, up, to.z).limit_length(1.0) * speed * (1.3 if p.sprint_on() else 1.0) * p._status_mult()
	if up == 0.0:
		# back to the surface, slowly from deep down and not at all while going somewhere there
		var rise := clampf((floats - y) * 4.0, -2.0, 2.0) if floats != INF else 0.4
		target.y = rise if floats - y < 0.5 else (0.0 if m.length() > 0.1 else 0.5)
	target.y = minf(target.y, (floats - y) * 6.0)
	target = target * boost + (w.flow as Vector3)
	var fast := p.velocity.length() > speed * 2.0
	p.velocity = p.velocity.move_toward(target, (45.0 if fast else 16.0) * boost * delta)
	var pre := p.velocity
	p.move_and_slide()
	# out over the side
	var push := flat.dot(p._facing()) > 0.5 and p.is_on_wall()
	if y > floats - 0.6 and (push or p.input.just_pressed("jump")):
		p._try_mantle(Vector3(pre.x, 0, pre.z))
	_stroke += Vector3(p.velocity - (w.flow as Vector3)).length() * real
	if _stroke > 2.6:
		_stroke = 0.0
		Sfx.play_at("stroke", p.global_position, -4.0)
		if not under:
			WaterFX.splash(p, p.global_position + p._facing() * 0.6, w, 0.1)
