class_name WeaponHandler
extends Node3D
## Guns, melee and dual wielding for a ForgePlayer (BERT-FORGE §6): hitscan from the camera with
## cone spread, bloom and spiral recoil; projectiles; per-hand magazines, cooldowns and auto / semi
## triggers; mag and shell-by-shell reloads; melee combos with charged finishers and blocking.
## Weapon rows come from Registry (game/defs/weapons.gd). "type": hitscan | projectile | melee.

signal weapon_changed(right: String, left: String)
signal ammo_changed

const SHELL_PUMP := 0.38
const SPIRAL_CALM := 6
const SPIRAL_STEP := 0.48
const SPIRAL_GROW := 0.2
const SPIRAL_MAX := 7.0
const SPIRAL_VIEW := 0.35
const SWITCH_TIME := 0.22
const COMBO_WINDOW := 0.55

var player: ForgePlayer
var owned := {}                # key -> copies
var right := "fists"
var left := ""
var partner := {}              # right key -> remembered left key
var mags := {}                 # "key|r" / "key|l" -> rounds
var reserve := {}              # ammo type -> rounds
var defs := {}                 # key -> row (cached copies)
var signature := ""
var grabs := false             # with bare fists they take the first gun they find straight into the hand
var belt: Belt                 # an item bar, null: they carry everything they find
var ads_t := 0.0
var bloom := 0.0
var blocking := false
var rng := RandomNumberGenerator.new()
var viewmodel: Viewmodel
var hands := {"r": {}, "l": {}}
var melee := {"step": 0, "phase": "idle", "t": 0.0, "window": 0.0, "charge": 0.0, "charged": false, "hit": false}
var _fired_t := 0.0
var _switch_t := 0.0
var holding := 0.0                # s both hands are round somebody's neck (grab), or busy with `item`
var item := {}                    # what the right hand has for a moment in place of a weapon (take)
var item_len := 1.0
var _spiral_n := 0
var _spiral_rest := 0.0
var _spiral_off := Vector2.ZERO
var _quick := false            # quick melee (F) in progress
var _body_holders := []
var _stowed := false              # out of the way while the hands are busy with a ladder or under water


func _ready() -> void:
	rng.randomize()
	for h in ["r", "l"]:
		hands[h] = {"cool": 0.0, "reloading": false, "reload_t": 0.0, "reload_len": 0.0, "pump": 0.0, "cues": [], "stagger": 0.0}
	if player.is_local and not player.puppet:
		viewmodel = Viewmodel.new()
		viewmodel.handler = self
		viewmodel.player = player
		add_child(viewmodel)


# ------------------------------------------------------------------ inventory

func def_of(key: String) -> Dictionary:
	if key == "":
		return {}
	if not defs.has(key):               # somebody with a way of boxing of their own: "fists" in their row names it
		defs[key] = Progress.tuned_weapon(Registry.weapon(str(player.profile.get("fists", key)) if key == "fists" else key), player.profile)
	return defs[key]


func wr() -> Dictionary:
	return def_of(right)


func wl() -> Dictionary:
	return def_of(left)


func give_start_kit(profile: Dictionary) -> void:
	owned.clear()
	mags.clear()
	reserve.clear()
	owned["fists"] = 1
	signature = profile.get("signature", "")
	for w in profile.get("start_weapons", ["fists"]):
		_add_owned(str(w))
	if signature != "" and not owned.has(signature):
		_add_owned(signature)
	for ammo in Registry.max_reserve:
		reserve[ammo] = int(Registry.max_reserve[ammo] * float(profile.get("start_ammo", 0.4)))
	right = profile.get("start_weapon", signature if signature != "" else "fists")
	if Game.args.has("weapon") and Registry.weapon(str(Game.args["weapon"])).size() > 0:
		right = str(Game.args["weapon"])          # test harness: --weapon=<key> starts holding it
		_add_owned(right)
	if not owned.has(right):
		right = "fists"
	left = ""
	var sp: Dictionary = profile.get("start_pair", {})
	if sp.has(right):
		left = sp[right]
		partner[right] = left
	_switch_t = 0.0
	if belt:
		belt.start()
	_refresh_models()
	weapon_changed.emit(right, left)


func reset_for_respawn(profile: Dictionary) -> void:
	defs.clear()
	give_start_kit(profile)


func save_state() -> Dictionary:
	return {"owned": owned.duplicate(), "right": right, "left": left, "partner": partner.duplicate(), "mags": mags.duplicate(), "reserve": reserve.duplicate()}


func load_state(d: Dictionary) -> void:
	if d.is_empty():
		return
	owned = (d.owned as Dictionary).duplicate()
	partner = (d.partner as Dictionary).duplicate()
	mags = (d.mags as Dictionary).duplicate()
	reserve = (d.reserve as Dictionary).duplicate()
	right = str(d.right)
	left = str(d.left)
	_switch_t = 0.0
	_refresh_models()
	weapon_changed.emit(right, left)
	ammo_changed.emit()


## Guns that came with an upgrade, for somebody who starts with what they carried before it.
func give_gifts(profile: Dictionary) -> void:
	for key: String in profile.get("gifts", []):
		if not owned.has(key):
			_add_owned(key)


func _add_owned(key: String) -> void:
	var d := def_of(key)
	if d.is_empty():
		push_warning("WeaponHandler: unknown weapon %s" % key)
		return
	owned[key] = int(owned.get(key, 0)) + 1
	var mag_size := int(d.get("mag", 0))
	mags[key + "|r"] = mag_size
	mags[key + "|l"] = mag_size


## Picks up a weapon. A second copy of a pairable gun lets you dual it; otherwise ammo. `rounds`: what's still in one that
## somebody has put down, -1: it's a new one, with a magazine to spare.
func give(key: String, auto_switch := true, rounds := -1) -> bool:
	if belt == null and variant(key) != "":            # the one they've had worked on (improve) is the same gun
		key = variant(key)
	var d := def_of(key)
	if d.is_empty():
		return false
	var held := right
	var copies := int(owned.get(key, 0))
	var max_copies := 2 if pairable(key) else 1
	var lesser := belt != null and belt.like(key) != "" and Tiers.rank(belt.like(key)) >= Tiers.rank(key)
	if copies >= max_copies or lesser:
		var ammo: String = d.get("ammo", "")
		return add_ammo(ammo, int(d.get("mag", 0)) if rounds < 0 else rounds) if ammo != "" else false
	if belt and copies == 0 and not belt.make_room(key):
		return false
	_add_owned(key)
	var ammo2: String = d.get("ammo", "")
	if ammo2 != "" and rounds < 0:
		add_ammo(ammo2, int(d.get("mag", 0)))
	elif rounds >= 0:
		mags[key + ("|r" if copies == 0 else "|l")] = rounds
	if right != held:                    # a better one of what they had in hand
		to_hand(key)
	if copies == 1 and right == key and left == "":
		left = key                       # second copy: pair them straight away
		partner[right] = left
		_refresh_models()
		weapon_changed.emit(right, left)
	elif auto_switch and copies == 0 and (belt == null and int(d.get("slot", 0)) > int(wr().get("slot", 0)) and not is_melee_key(right) or grabs and right == "fists"):
		_switch_to(key)
	ammo_changed.emit()
	return true


## Which one like `key` they have, whatever has been done to it: "rifle" finds "rifle@mk2". "": none.
func variant(key: String) -> String:
	if owned.has(key):
		return key
	for k: String in owned:
		if Tiers.base(k) == Tiers.base(key):
			return k
	return ""


## A workbench's work: the gun becomes the next mark of itself, with full magazines. Returns what it is now, "" if there was
## nothing to do.
func improve(key: String) -> String:
	var to := Tiers.next_mark(key)
	if to == "" or not owned.has(key):
		return ""
	_cancel_reloads()
	var copies: int = owned[key]
	owned.erase(key)
	for h: String in ["r", "l"]:
		mags.erase(key + "|" + h)
		mags[to + "|" + h] = int(def_of(to).get("mag", 0))
	owned[to] = copies
	for k: String in partner.keys():
		if partner[k] == key:
			partner[k] = to
	if partner.has(key):
		partner[to] = partner[key]
		partner.erase(key)
	right = to if right == key else right
	left = to if left == key else left
	signature = to if signature == key else signature
	_refresh_models()
	weapon_changed.emit(right, left)
	ammo_changed.emit()
	return to


## Every gun they carry loaded, and all the ammunition they can take.
func fill_all() -> void:
	_cancel_reloads()
	for key: String in owned:
		var size := int(def_of(key).get("mag", 0))
		for h: String in ["r", "l"]:
			if mags.has(key + "|" + h):
				mags[key + "|" + h] = size
		fill(key)
	ammo_changed.emit()


## Would ammunition for this one be of any use?
func wants_ammo(key: String) -> bool:
	var ammo := str(def_of(key).get("ammo", ""))
	return ammo != "" and int(reserve.get(ammo, 0)) < int(Registry.max_reserve.get(ammo, 999))


## All the ammunition for this one that can be carried.
func fill(key: String) -> void:
	add_ammo(str(def_of(key).get("ammo", "")), 9999)


func add_ammo(ammo: String, n: int) -> bool:
	if ammo == "":
		return false
	var cap := int(Registry.max_reserve.get(ammo, 999))
	var cur := int(reserve.get(ammo, 0))
	if cur >= cap:
		return false
	reserve[ammo] = mini(cur + n, cap)
	ammo_changed.emit()
	return true


func order() -> Array:
	if belt:                                 # only what's on it; bare hands when there's nothing
		var on := belt.slots.filter(func(k: String) -> bool: return k != "")
		return on if not on.is_empty() else ["fists"]
	var out := []
	for k: String in Registry.weapon_order:
		if variant(k) != "":
			out.append(variant(k))
	for k in owned:
		if not out.has(k):
			out.append(k)
	return out


func pairable(key: String) -> bool:
	var d := def_of(key)
	return not d.is_empty() and d.get("type", "hitscan") != "melee" and not bool(d.get("no_pair", false))


## Something to use, not to fight with (Belt).
func is_aid() -> bool:
	return def_of(right).get("type", "") == "aid"


func is_melee_key(key: String) -> bool:
	return def_of(key).get("type", "") == "melee"


func is_melee() -> bool:
	return is_melee_key(right)


func is_dual() -> bool:
	return left != ""


func can_aim() -> bool:
	return belt == null or not Belt.is_aid(right)


func ads_fov() -> float:
	return float(wr().get("ads_fov", ForgePlayer.ADS_FOV))


func recently_fired() -> bool:
	return _fired_t > 0.0


func loadout_name() -> String:
	if left == "":
		return Tiers.title(right) if Tiers.of(right) != "" else Lang.t(str(wr().get("name", right)))
	if left == right:
		return Lang.t(str(wr().pair_name)) if wr().has("pair_name") else Lang.t("Twin %s", wr().get("name", right))
	return Lang.t("%s + %s", [wr().get("name", right), wl().get("name", left)])


func mag(h: String) -> int:
	var key := right if h == "r" else left
	return int(mags.get(key + "|" + h, 0))


func reserve_for(h: String) -> int:
	var key := right if h == "r" else left
	return int(reserve.get(def_of(key).get("ammo", ""), 0))


# ------------------------------------------------------------------ switching & pairing (§6.5)

## Puts this one in the hand, at once or (`again`) to get rid of a left one that's gone.
func to_hand(key: String, again := false) -> void:
	if again and right == key:
		right = ""
	_switch_to(key)


func _switch_to(key: String) -> void:
	if key == right:
		return
	_cancel_reloads()
	right = key
	if belt:
		belt.stop()
		if belt.slots.has(key):
			belt.at = belt.slots.find(key)
			if not Belt.is_aid(key):
				belt.gun = key
	var p: String = partner.get(right, "")
	left = p if p != "" and _can_pair(right, p) else ""
	_switch_t = SWITCH_TIME
	melee.phase = "idle"
	melee.step = 0
	Sfx.by(player, "reload_out", -10.0)
	_refresh_models()
	weapon_changed.emit(right, left)


func _can_pair(r: String, l: String) -> bool:
	if not pairable(r) or not pairable(l) or not owned.has(l):
		return false
	if r == l:
		return int(owned.get(r, 0)) >= 2
	return true


func cycle(dir: int) -> void:
	var o := order()
	if o.is_empty():
		return
	var i := o.find(right)
	_switch_to(o[posmod(i + dir, o.size())])


## Q cycles the left hand: none -> each pairable owned gun.
func pair_cycle() -> void:
	if not pairable(right):
		return
	var opts: Array = [""]
	for k in order():
		if _can_pair(right, k):
			opts.append(k)
	var i := opts.find(left)
	left = opts[(i + 1) % opts.size()]
	partner[right] = left
	_cancel_reloads()
	_switch_t = SWITCH_TIME * 0.6
	_refresh_models()
	weapon_changed.emit(right, left)


## Q + number puts the gun in that wheel slot into the left hand.
func pair_slot(n: int) -> void:
	for k in order():
		if int(def_of(k).get("slot", -1)) == n and _can_pair(right, k):
			left = k
			partner[right] = left
			_refresh_models()
			weapon_changed.emit(right, left)
			return


func _cancel_reloads() -> void:
	for h in ["r", "l"]:
		hands[h].reloading = false
		hands[h].pump = 0.0


# ------------------------------------------------------------------ per frame

func update(wdelta: float, real: float) -> void:
	var inp := player.input
	_fired_t = maxf(_fired_t - real, 0.0)
	var want_ads := 1.0 if player.aiming else 0.0
	ads_t = move_toward(ads_t, want_ads, real / 0.16)
	bloom = maxf(bloom - 7.0 * real, 0.0)
	if not inp.is_held("fire"):
		_spiral_rest += real
		if _spiral_rest > 0.25:
			_spiral_n = 0
			_spiral_off = Vector2.ZERO
	var busy := player.hands_busy()
	if busy != _stowed:
		_stowed = busy
		for holder: Variant in _body_holders:
			if is_instance_valid(holder):
				(holder as Node3D).visible = not busy
	if busy:
		if hands.r.reloading or hands.l.reloading:
			_cancel_reloads()
		blocking = false
		if belt:
			belt.stop()
		if viewmodel:
			viewmodel.update(real)
		return
	if belt and inp.just_pressed("drop"):
		belt.drop()
	if inp.just_pressed("weapon_next"):
		cycle(1)
	if inp.just_pressed("weapon_prev"):
		cycle(-1)
	if inp.just_released("pair") and not player.loose and not _pair_used_number(inp):
		pair_cycle()
	if inp.just_pressed("reload"):
		start_reload()
	if inp.just_pressed("melee") and not is_melee() and melee.phase == "idle":
		_quick = true
		_start_swing(def_of("fists"), 0)
	if holding > 0.0:
		holding -= real
		if holding <= 0.0 and not item.is_empty():
			item = {}
			_refresh_models()
		if viewmodel:
			viewmodel.update(real)
		return
	if _switch_t > 0.0:
		_switch_t -= wdelta
		if viewmodel:
			viewmodel.update(real)
		return
	if is_melee() or _quick:
		_update_melee(wdelta, real, def_of("fists") if _quick else wr())
	elif belt and Belt.is_aid(right):
		blocking = false
		belt.work(inp)
		belt.tick(real)
	else:
		blocking = false
		_update_hand("r", wdelta)
		if left != "":
			_update_hand("l", wdelta)
	if viewmodel:
		viewmodel.update(real)


func _pair_used_number(inp: ActorInput) -> bool:
	for i in 5:
		if inp.is_held("ability_%d" % (i + 1)):
			return true
	return false


# ------------------------------------------------------------------ guns

func _update_hand(h: String, wdelta: float) -> void:
	var key := right if h == "r" else left
	var d := def_of(key)
	var hs: Dictionary = hands[h]
	hs.cool = maxf(hs.cool - wdelta, 0.0)
	var mk: String = key + "|" + h
	var inp := player.input
	if hs.pump > 0.0:
		hs.pump -= wdelta
		return
	if hs.reloading:
		if d.get("reload_style", "mag") == "shells":
			if inp.just_pressed("fire") and int(mags[mk]) > 0:
				hs.reloading = false
				hs.pump = SHELL_PUMP
				Sfx.by(player, "pump", -4.0)
				return
			hs.reload_t -= wdelta
			if hs.reload_t <= 0.0:
				var ammo: String = d.get("ammo", "")
				if int(reserve.get(ammo, 0)) > 0 and int(mags[mk]) < int(d.mag):
					mags[mk] = int(mags[mk]) + 1
					reserve[ammo] = int(reserve[ammo]) - 1
					Sfx.by(player, "shell_in", -6.0)
					ammo_changed.emit()
				if int(mags[mk]) >= int(d.mag) or int(reserve.get(ammo, 0)) <= 0:
					hs.reloading = false
					hs.pump = SHELL_PUMP
					Sfx.by(player, "pump", -4.0)
				else:
					hs.reload_t = float(d.get("reload", 0.45))
		else:
			hs.reload_t -= wdelta
			var frac: float = 1.0 - hs.reload_t / maxf(hs.reload_len, 0.01)
			for cue in hs.cues.duplicate():
				if frac >= float(cue[0]):
					Sfx.by(player, str(cue[1]), -4.0)
					hs.cues.erase(cue)
			if hs.reload_t <= 0.0:
				_finish_reload(h)
		return
	var auto := bool(d.get("auto", false))
	var trigger := inp.is_held("fire") if auto else inp.just_pressed("fire")
	if h == "l" and not auto and inp.just_pressed("fire") and right != "" and not bool(wr().get("auto", false)):
		hs.stagger = float(d.get("rate", 0.2)) * 0.5     # alternate semi-auto pairs
	if hs.stagger > 0.0:
		hs.stagger -= wdelta
		if hs.stagger <= 0.0 and not auto:
			trigger = true
		elif not auto:
			trigger = false
	if not trigger or hs.cool > 0.0:
		return
	if int(d.get("mag", 0)) > 0 and int(mags.get(mk, 0)) <= 0:
		if inp.just_pressed("fire"):
			Sfx.by(player, "dry_fire", -4.0)
			start_reload()
		return
	_shoot(h, key, d)


func start_reload() -> void:
	for h in ["r", "l"]:
		var key := right if h == "r" else left
		if key == "":
			continue
		var d := def_of(key)
		var hs: Dictionary = hands[h]
		var mk: String = key + "|" + h
		var ammo: String = d.get("ammo", "")
		if ammo == "" or hs.reloading or int(mags.get(mk, 0)) >= int(d.get("mag", 0)) or int(reserve.get(ammo, 0)) <= 0:
			continue
		hs.reloading = true
		if d.get("reload_style", "mag") == "shells":
			hs.reload_t = float(d.get("reload", 0.45))
		else:
			var slower := float(d.get("reload", 1.5))
			if left != "":
				slower = maxf(float(wr().get("reload", 1.5)), float(wl().get("reload", 1.5)))
			hs.reload_t = slower
			hs.reload_len = slower
			hs.cues = (d.get("reload_cues", [[0.15, "reload_out"], [0.7, "reload_in"]]) as Array).duplicate()
			if viewmodel:
				viewmodel.drop_mag(h)


func reloading() -> bool:
	return hands.r.reloading or hands.l.reloading or hands.r.pump > 0.0 or hands.l.pump > 0.0


func reload_frac(h := "r") -> float:
	var hs: Dictionary = hands[h]
	if not hs.reloading or hs.reload_len <= 0.0:
		return 0.0
	return 1.0 - hs.reload_t / hs.reload_len


func _finish_reload(h: String) -> void:
	var key := right if h == "r" else left
	var d := def_of(key)
	var mk: String = key + "|" + h
	var ammo: String = d.get("ammo", "")
	var need := int(d.get("mag", 0)) - int(mags.get(mk, 0))
	var more := mini(need, int(reserve.get(ammo, 0)))
	mags[mk] = int(mags.get(mk, 0)) + more
	reserve[ammo] = int(reserve.get(ammo, 0)) - more
	hands[h].reloading = false
	ammo_changed.emit()


func spread_now(d: Dictionary) -> float:
	var s := lerpf(float(d.get("spread", 2.0)), float(d.get("ads_spread", 0.5)), ads_t) + bloom
	var hs := player.hspeed()
	if not player.sliding:
		s += clampf(hs / 10.0, 0.0, 1.0) * float(d.get("move_spread", 1.2)) * (1.0 - ads_t * 0.6)
	if not player.is_on_floor() and not player.momentum and not player.loose:
		s += 1.0
	if left != "" and bool(d.get("long", false)):
		s += 2.5                                          # long guns held one-handed
	return s + player.tipsy.seen * Tipsy.AIM


func _shoot(h: String, key: String, d: Dictionary) -> void:
	var mk: String = key + "|" + h
	if int(d.get("mag", 0)) > 0:
		mags[mk] = int(mags[mk]) - 1
	hands[h].cool = float(d.get("rate", 0.2))
	_fired_t = 0.3
	_spiral_rest = 0.0
	var at := player.aim_transform()
	var turn := at.basis
	if bool(d.get("spiral", false)):
		turn = _spiral_basis(turn)
	var spread := spread_now(d)
	var muzzle := muzzle_pos(h)
	var origin := at.origin
	var tp := player.camera_mode == "tp" and player.tp_cam != null
	var mult := 0.5 if ads_t > 0.5 and bool(d.get("spiral", false)) else 1.0
	var kick := float(d.get("kick", 0.05))
	# recoil: pitch up, a little sideways shake
	player.pitch = clampf(player.pitch + kick * 0.22 * (1.0 - ads_t * 0.4), -1.5, 1.5)
	player.yaw += rng.randf_range(-1.0, 1.0) * kick * 0.04
	bloom = minf(bloom + float(d.get("bloom", 0.9)) * mult, 8.0)
	var space := player.get_world_3d().direct_space_state
	var past := [player] + Combat.friends(player) + player.ride.skip()
	var pellets := int(d.get("pellets", 1))
	var typ: String = d.get("type", "hitscan")
	var tracer_col := Color(d.get("tracer", "#ffd890"))
	for i in pellets:
		var dir := Combat.spread_dir(turn, spread, rng)
		if typ == "projectile":
			var target := origin + dir * float(d.get("range", 200.0))
			var hit := Combat.ray(space, origin, target, past)
			if not hit.is_empty():
				target = hit.position
			var from := muzzle
			if not Combat.line_clear(space, origin, muzzle, [player]):
				from = origin + dir * 0.3
			var pr := Projectile.spawn(player, from, (target - from).normalized(), d.get("projectile", {}), player, float(d.get("damage", 20.0)))
			pr.weapon = key
		else:
			_hitscan(space, origin, dir, d, key, muzzle, tracer_col, pellets, tp, past)
	if not player.is_local:
		Sfx.shot(d.get("sound", "pistol"), muzzle, -at.basis.z, float(d.get("range", 100.0)), -2.0)
	else:
		Sfx.play_at(d.get("sound", "pistol"), muzzle)
		Sfx.play(d.get("sound", "pistol"), -8.0)
		Rumble.play(0.1 + kick * 3.0, 0.25 + kick * 2.0, 0.06 + kick * 0.6)
	if PlayScene.here and PlayScene.here.online:
		PlayScene.here.local_shot(player, muzzle, -at.basis.z, key)
	if d.has("shove"):                       # as hard on whoever holds it: down at the ground, and up they go
		player.velocity += at.basis.z * float(d.shove)
		player.momentum = true
	if viewmodel and not tp:
		viewmodel.on_shot(h, kick)
	elif player.body_model:
		Fx.muzzle_flash(_body_muzzle_node(h), Color(d.get("flash", "#ffc060")), 0.2, true)
	if not bool(d.get("silent", false)) and not player.kit.hides_player():
		player.fired.emit(muzzle)
		if player.level:
			player.level.alert_near(muzzle, float(d.get("noise", 40.0)) * float(player.profile.get("noise", 1.0)), player)
	ammo_changed.emit()


func _hitscan(space: PhysicsDirectSpaceState3D, origin: Vector3, dir: Vector3, d: Dictionary, key: String,
		muzzle: Vector3, col: Color, pellets: int, tp: bool, past: Array) -> void:
	var rng_m := float(d.get("range", 90.0))
	var from := origin
	var to := origin + dir * rng_m
	var excl := past.duplicate()
	if tp:
		# third person: find the aim point from the camera, then fire from the muzzle at it (§12.3)
		var aim_hit := Combat.ray(space, origin, to, excl)
		var aim_pt: Vector3 = aim_hit.position if not aim_hit.is_empty() else to
		from = muzzle
		to = from + (aim_pt - from).normalized() * rng_m
	var pierce := int(d.get("pierce", 0))
	var end := to
	var mask := Layers.SHOT_MASK if not d.has("through") else Layers.PLAYER | Layers.ACTOR | Layers.CORPSE
	for p in pierce + 1:
		var hit := Combat.ray(space, from, to, excl, mask)
		if hit.is_empty():
			end = to
			break
		end = hit.position
		var target := Combat.damageable_of(hit.collider)
		if target != null and target != player:
			var info := {"amount": float(d.get("damage", 10.0)) * player.damage_mult_vs(target), "point": hit.position,
				"dir": dir, "source": player, "kind": "pellet" if pellets > 1 else d.get("kind", "bullet"),
				"weapon": key, "headshot_ok": true, "launch": dir * float(d.get("push", 1.5))}
			if d.has("stun"):
				info["stun"] = d.stun
			if d.has("through") and not Combat.line_clear(space, from, hit.position, [player, target]):
				info["amount"] = float(info.amount) * float(d.through)
			var r := Combat.apply(target, info)
			player.report_hit(target, r)
			_more(d, key, target, float(r.get("dealt", 0.0)), hit.position)
			excl.append(hit.collider)
			if pierce <= 0:
				break
		elif Blood.corpse_hit(hit.collider, hit.position, dir, "shotgun" if pellets > 1 else "bullet", float(d.get("push", 1.5))):
			break
		else:
			_more(d, key, null, 0.0, hit.position + hit.normal * 0.2)
			Fx.sparks(player, hit.position, hit.normal)
			FireSystem.on_impact(player, hit.position, d.get("kind", "bullet"), player)
			if rng.randf() < 0.3:
				Sfx.play_at("ricochet" if rng.randf() < 0.3 else "impact", hit.position, -6.0)
			Fx.splat(player, hit.position, hit.normal, Color(0.05, 0.05, 0.06, 0.8), 0.12)
			break
	if pellets == 1 or rng.randf() < 0.6:
		if player.level and player.level.water:
			var wet := player.level.water.crossing(muzzle, end)
			if wet != Vector3.INF:
				WaterFX.splash(player, wet, player.level.water.at(wet + Vector3.DOWN * 0.05), 0.3)
		if d.get("kind", "bullet") == "energy" or bool(d.get("beam", false)):
			Fx.beam(player, muzzle, end, col, float(d.get("beam_width", 0.06)), 0.25)
		else:
			Fx.tracer(player, muzzle, end, col)


## What only some guns do: "leech" (that share of what it did to them is ours as shield) and "chain" (it jumps on to whoever
## is near: {most, reach, share}).
func _more(d: Dictionary, key: String, target: Node, dealt: float, at: Vector3) -> void:
	if d.has("leech") and dealt > 0.0:
		player.armor = maxf(player.armor, minf(player.armor + dealt * float(d.leech), 100.0))
	if not d.has("chain"):
		return
	var c: Dictionary = d.chain
	var been := [target]
	var space := player.get_world_3d().direct_space_state
	for i in int(c.get("most", 3)):
		var next: Node3D = null
		var bd := float(c.get("reach", 12.0))
		for n: Node3D in player.get_tree().get_nodes_in_group("combatant"):
			if n == player or been.has(n) or not n.has_method("is_alive") or not n.is_alive() or not Combat.hostile(player, n) or n is ForgePlayer and (n as ForgePlayer).away:
				continue
			var to := n.global_position + Vector3.UP * 1.1
			if to.distance_to(at) < bd and Combat.line_clear(space, at, to, [player, n]):
				bd = to.distance_to(at)
				next = n
		if next == null:
			return
		var there := next.global_position + Vector3.UP * 1.1
		Fx.beam(player, at, there, Color(d.get("tracer", "#ffe66a")), 0.07, 0.3)
		var r := Combat.apply(next, {"amount": float(d.get("damage", 10.0)) * float(c.get("share", 0.5)) * player.damage_mult_vs(next), "point": there, "dir": (there - at).normalized(),
			"source": player, "kind": "energy", "weapon": key, "headshot_ok": false, "launch": Vector3.ZERO})
		player.report_hit(next, r)
		been.append(next)
		at = there


## Whoever stands in front of somebody who aims with a gun that "sees" so many metres, walls or not.
func seen_through() -> Array:
	var far := float(wr().get("sees", 0.0))
	if far <= 0.0 or ads_t < 0.6:
		return []
	var eye := player.aim_transform()
	return player.get_tree().get_nodes_in_group("combatant").filter(func(n: Node3D) -> bool:
		if n == player or not n.has_method("is_alive") or not n.is_alive() or not Combat.hostile(player, n):
			return false
		var to := n.global_position + Vector3.UP - eye.origin
		return to.length() < far and to.normalized().dot(-eye.basis.z) > 0.93)


## Spiral recoil (§6.4): calm for the first rounds, then the aim walks round a widening spiral.
func _spiral_basis(b: Basis) -> Basis:
	_spiral_n += 1
	if _spiral_n <= SPIRAL_CALM:
		return b
	var k := _spiral_n - SPIRAL_CALM
	var r := deg_to_rad(minf(k * SPIRAL_GROW, SPIRAL_MAX)) * (0.5 if ads_t > 0.5 else 1.0)
	var a := k * SPIRAL_STEP
	var off := Vector2(cos(a), sin(a)) * r
	var view := off * SPIRAL_VIEW
	player.yaw -= (view.x - _spiral_off.x)
	player.pitch += (view.y - _spiral_off.y)
	_spiral_off = view
	var land := off * (1.0 - SPIRAL_VIEW)
	return b.rotated(b.y, -land.x).rotated(b.x, land.y)


func muzzle_pos(h: String) -> Vector3:
	if viewmodel and player.camera_mode == "fp":
		return viewmodel.muzzle_pos(h)
	var n := _body_muzzle_node(h)
	if n:
		return n.global_position
	var t := player.head.global_transform
	return t.origin + t.basis * Vector3(0.2 if h == "r" else -0.2, -0.2, -0.5)


func _body_muzzle_node(h: String) -> Node3D:
	var idx := 0 if h == "r" else 1
	if idx < _body_holders.size() and is_instance_valid(_body_holders[idx]):
		var m: Node3D = (_body_holders[idx] as Node3D).get_node_or_null("Muzzle")
		return m if m else _body_holders[idx]
	return null


# ------------------------------------------------------------------ melee (§6.7)

func _start_swing(d: Dictionary, step: int) -> void:
	var combo: Array = d.get("combo", [])
	if combo.is_empty():
		return
	step = step % combo.size()
	var mv: Dictionary = combo[step]
	melee.step = step
	melee.phase = "windup"
	melee.t = float(mv.get("windup", 0.08))
	melee.charged = false
	melee.charge = 0.0
	melee.hit = false
	Sfx.play_at("swing", player.global_position + Vector3.UP * 1.4, -4.0)
	if viewmodel:
		viewmodel.melee_anim(mv.get("anim", "jab"), step, float(mv.get("windup", 0.08)) + float(mv.get("active", 0.1)) + float(mv.get("recover", 0.2)))
	if player.body_model:
		var a: String = mv.get("anim", "jab")
		player.body_model.slash("slash_r" if a.begins_with("slash") or a in ["hook", "flail"] else ("slash_l" if a in ["backhand", "flail_l"] else "stab"))


## The hand that goes for somebody's neck; nothing else for `sec` seconds.
func grab(sec: float) -> void:
	_cancel_reloads()
	holding = maxf(holding, sec)
	if viewmodel:
		viewmodel.melee_anim("grab", 1, sec)
	if player.body_model:
		player.body_model.slash("stab")


## True while what they hit with is a melee weapon or their fists.
func strikes() -> bool:
	return is_melee() or _quick


## Something in the right hand for `sec` seconds in place of the weapon, raised to the mouth: {"model"} as on a weapon's row, "tip" (how
## far it's tipped up, 1 to drink from), "body_scale" (how much bigger it's shown from outside) and "lips" (the model of something they
## have between their lips meanwhile, which the hand only sees to at first).
func take(what: Dictionary, sec: float) -> void:
	_cancel_reloads()
	melee.phase = "idle"
	_quick = false
	holding = sec
	item_len = sec
	item = what
	_refresh_models()


## Nothing in either hand for `sec` seconds: they're fists, and busy (an ability that hits by itself).
func box(sec: float) -> void:
	take({"type": "melee"}, sec)


## Is there something at their mouth?
func at_mouth() -> bool:
	return str(item.get("model", "")) != ""


## Before the time is up: they have their weapon back.
func let_go() -> void:
	holding = 0.0
	if not item.is_empty():
		item = {}
		_refresh_models()


func _update_melee(wdelta: float, real: float, d: Dictionary) -> void:
	var inp := player.input
	var combo: Array = d.get("combo", [])
	if combo.is_empty():
		return
	blocking = bool(d.get("block", false)) and inp.is_held("aim") and melee.phase == "idle" and not _quick
	melee.window = maxf(melee.window - real, 0.0)
	match melee.phase:
		"idle":
			if melee.window <= 0.0:
				melee.step = 0
			if inp.just_pressed("fire") and not blocking:
				_start_swing(d, melee.step if melee.window > 0.0 else 0)
		"windup":
			melee.t -= wdelta
			var mv: Dictionary = combo[melee.step]
			var can_charge: bool = d.has("charge") and melee.step >= 1 and not _quick
			if melee.t <= 0.0:
				if can_charge and inp.is_held("fire"):
					melee.phase = "charging"
					melee.charge = 0.0
					Sfx.by(player, "charge", -8.0)
				else:
					melee.phase = "active"
					melee.t = float(mv.get("active", 0.1))
		"charging":
			var ch: Dictionary = d.charge
			melee.charge = minf(melee.charge + real / float(ch.get("time", 0.8)), 1.0)
			if viewmodel:
				viewmodel.charge_pose(melee.charge)
			if not inp.is_held("fire"):
				melee.charged = melee.charge >= 0.35
				melee.phase = "active"
				melee.t = float(combo[melee.step].get("active", 0.1))
		"active":
			if not melee.hit:
				melee.hit = true
				_melee_hit(d, combo[melee.step])
			melee.t -= wdelta
			if melee.t <= 0.0:
				melee.phase = "recover"
				melee.t = float(combo[melee.step].get("recover", 0.2))
		"recover":
			melee.t -= wdelta
			if melee.t <= 0.0:
				melee.phase = "idle"
				if melee.charged:
					melee.step = 0               # a charged finisher ends the combo
					melee.window = 0.0
				else:
					melee.step = (melee.step + 1) % combo.size()
					melee.window = COMBO_WINDOW
				_quick = false


func _melee_hit(d: Dictionary, mv: Dictionary) -> void:
	var at := player.aim_transform()
	var origin := player.head.global_position
	var dir := -at.basis.z
	var reach := float(mv.get("reach", d.get("reach", 2.2)))
	var targets := Combat.sweep(player, origin, dir, reach, float(mv.get("radius", 0.55)), [player] + Combat.friends(player) + player.ride.skip() + ([player.ride.on] if player.ride.on else []))
	var cleave := int(d.get("cleave", 1))
	var dmg := float(mv.get("damage", 15.0)) * float(player.profile.get("melee", 1.0))
	var charged: bool = melee.charged
	if charged:
		var ch: Dictionary = d.get("charge", {})
		dmg *= lerpf(1.0, float(ch.get("mult", 2.5)), melee.charge)
	var landed := 0
	for t in targets:
		if landed >= cleave:
			break
		if t is TrainingDummy or t.has_method("take_damage"):
			var mat: Variant = t.get("material")
			var m := 1.0
			if mat == "organic":
				m = float(d.get("organic", 1.0))
			elif mat == "synthetic" or mat == "machine":
				m = float(d.get("synthetic", 1.0))
			var launch := dir * float(mv.get("launch", 2.0)) * (2.0 if charged else 1.0) + Vector3.UP * float(mv.get("lift", 1.0))
			var info := {"amount": dmg * m * player.damage_mult_vs(t), "point": (t as Node3D).global_position + Vector3.UP * 1.2,
				"dir": dir, "source": player, "kind": "heavy" if charged and bool(d.get("heavy", false)) else "melee",
				"weapon": d.get("key", ""), "headshot_ok": false, "launch": launch}
			info["swing"] = _swing_way(mv.get("anim", "jab"))
			if mv.has("stun"):
				info["stun"] = mv.stun
			if d.has("mark"):
				info["mark"] = d.mark
			var r := Combat.apply(t, info)
			player.report_hit(t, r)
			landed += 1
	if landed == 0:
		for b: Boards in get_tree().get_nodes_in_group("boards"):
			if b.up > 0 and b.in_reach(origin, dir, reach):
				b.struck(player)
				break
	if landed > 0:
		Sfx.play_at(d.get("hit_sound", "punch"), origin + dir, 2.0)
		if dmg >= 35.0 or charged:
			Game.hitstop(0.06 if charged else 0.04, player)
			Game.shake(0.3 if charged else 0.15, player)
	else:
		var hit := Combat.ray(player.get_world_3d().direct_space_state, origin, origin + dir * reach, [player], Layers.WORLD | Layers.CORPSE)
		if not hit.is_empty() and Blood.corpse_hit(hit.collider, hit.position, dir, Blood.style_of({"kind": "melee", "weapon": d.get("key", "")}), 3.0):
			Sfx.play_at(d.get("hit_sound", "punch"), hit.position, -2.0)
		elif not hit.is_empty():
			Fx.sparks(player, hit.position, hit.normal)
			Sfx.play_at("impact", hit.position, -2.0)
	if player.level:
		player.level.alert_near(origin, 8.0, player)


## Which way the weapon travels in a move, for what it flings off.
func _swing_way(anim: String) -> Vector3:
	if anim == "backhand":
		return player.global_basis.x
	return Vector3.DOWN if anim in ["overhead", "slam", "uppercut"] else -player.global_basis.x


## Melee guard (§6.7) and blade blocking: reduces hits from the front.
func block(amount: float, info: Dictionary) -> float:
	if not blocking or info.get("kind", "") == "blast" or info.get("kind", "") == "fall":
		return amount
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	var fwd := -player.global_basis.z
	if dir.length() > 0.1 and fwd.dot(-dir) > 0.3:
		Sfx.play_at("blade_hit", player.global_position + Vector3.UP * 1.3, -2.0)
		Fx.sparks(player, player.head.global_position + fwd * 0.5, fwd)
		return amount * float(wr().get("block_mult", 0.35))
	return amount


func melee_phase() -> String:
	return melee.phase


# ------------------------------------------------------------------ presentation

func on_view_changed(tp: bool) -> void:
	if viewmodel:
		viewmodel.visible_fp = not tp
	_refresh_models()


## A copy of somebody who plays on another machine has something at their mouth: what, their abilities know.
func copy_drink(on: bool) -> void:
	if on == not item.is_empty():
		return
	item = {}
	if on:
		for a: AbilityBase in player.kit.each():
			if str(a.row.get("model", "")) != "":
				item = a.row
	_refresh_models()


func on_death() -> void:
	holding = 0.0
	item = {}
	if viewmodel:
		viewmodel.visible_fp = false
	# arena rules: drop the right-hand gun if it isn't the signature
	if player.level and bool(player.level.data.meta.get("drop_weapons", false)) and right != signature and not is_melee():
		var p := Pickup.new()
		p.kind = "weapon"
		p.id = right
		player.get_tree().current_scene.add_child(p)
		p.global_position = player.global_position + Vector3.UP * 0.2
		var tw := p.create_tween()           # the pickup's own, so it ends when someone takes it
		tw.tween_interval(20.0)
		tw.tween_callback(p.queue_free)


var stale := false             # what they hold changed while nobody could see it

func _refresh_models() -> void:
	stale = player.away
	if stale:
		return
	if viewmodel:
		viewmodel.rebuild()
	var bm := player.body_model
	if bm == null or bm.parts.is_empty():
		return
	bm.detach_all()
	_body_holders.clear()
	for h in ["r", "l"]:
		var key := right if h == "r" else left
		if h == "l" and key == "":
			continue
		var d := item if h == "r" and not item.is_empty() else def_of(key)
		if d.is_empty() or (d.get("type", "") == "melee" and d.get("model", "") == ""):
			_body_holders.append(null)
			continue
		var holder := Node3D.new()
		var model := BodyUtil.gun_for(bm, d)
		model.rotation.y = 0.0
		if d == item:                        # big enough to see what it is from outside, and the neck to the mouth
			model.scale *= float(d.get("body_scale", 1.6))
			model.rotation.x = 0.35 * float(d.get("tip", 1.0))
		holder.add_child(model)
		var mz := Node3D.new()
		mz.name = "Muzzle"
		mz.position = model.transform * (BodyUtil.gun_points(model, d).muzzle as Vector3)
		holder.add_child(mz)
		bm.attach("hand_r" if h == "r" else "hand_l", holder)
		_body_holders.append(holder)
	if item.has("lips"):
		var stick := BodyUtil.weapon_model({"model": item.lips}, 0.012, AmericanoLook.active or bm is AmericanoCharacter)
		stick.scale *= float(item.get("body_scale", 1.0))
		bm.put_in_mouth(stick)
	player._set_body_visible(player.camera_mode == "tp" or not player.is_local)
