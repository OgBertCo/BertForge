class_name BuySpot
extends Node3D
## Somewhere to spend the points earned in a wave game (BERT-FORGE §7.14): a row in the sidecar's "props",
##   {"sell": "weapon", "id": "shotgun", "price": 900, "pos": [x, y, z], "yaw": 0}
##   sell   weapon  "id": which. With the gun already in hand it's its ammunition, for half
##          ammo    every gun they carry, filled up           health   patched up            armor   a vest
##          random  any gun they don't have                   perk     "id": which (PERKS of the manifest's "waves" table)
##          wire    "wire": what it turns on, for everybody: a door ("on": the wire), a lift, a light. Then it's gone
##          upgrade a workbench: the gun in hand becomes the next mark of itself (Tiers.MARKS), which costs more each time
##          trap    "wire": turned on for "for" seconds (20), then it can't be had again for "rest" seconds (35). What the traps
##                  on that wire kill meanwhile pays whoever has bought it a little
## Each player pays for themselves. Where nobody earns points it's shut, and one with "needs": a wire until that's on.

const PRICES := {"weapon": 1000, "ammo": 400, "health": 250, "armor": 500, "random": 950, "perk": 1500, "wire": 750, "upgrade": 2500, "trap": 1000}
const COLORS := {"weapon": "#ffd35a", "ammo": "#e6cc59", "health": "#ff5a5a", "armor": "#4f9bff", "random": "#c87bff", "perk": "#5af0c0", "wire": "#ff9a3d",
	"upgrade": "#4fc8ff", "trap": "#ff6a4a"}
const WAIT := 0.5

static var open := false         # points are being earned: set by the mission
static var sale := 1.0           # everything costs so many times as much, for a while (WaveBoons)

var level: GridLevel
var row := {}
var sell := "weapon"
var price := 0
var runs := 0.0                  # a trap: seconds it still goes on...
var rests := 0.0                 # ...and then until it can be had again
var _wait := 0.0
var _says := ""
var _label: Label3D
var _glow: OmniLight3D
var _lamp: StandardMaterial3D
var _spin: Node3D


static func make(p: Dictionary) -> BuySpot:
	var b := BuySpot.new()
	b.row = p
	b.sell = str(p.get("sell", "weapon"))
	b.price = price_of(p)
	return b


static func price_of(p: Dictionary) -> int:
	var s := str(p.get("sell", "weapon"))
	var or_else: int = PRICES.get(s, 500)
	if s == "perk":
		or_else = int(Registry.perk(str(p.get("id", ""))).get("price", or_else))
	elif s == "weapon":
		or_else = int(Registry.weapon(str(p.get("id", ""))).get("price", or_else))
	return int(p.get("price", or_else))


## What's wrong with this one, "" for nothing.
static func problem(d: LevelData, p: Dictionary) -> String:
	var s := str(p.get("sell", ""))
	if not PRICES.has(s):
		return "This buying point sells \"%s\", which is nothing it knows." % s
	if s == "weapon" and not Registry.weapons.has(str(p.get("id", ""))):
		return "This buying point sells a weapon the game doesn't have: \"%s\"." % p.get("id", "")
	if s == "perk" and Registry.perk(str(p.get("id", ""))).is_empty():
		return "This buying point sells a perk the game doesn't have: \"%s\"." % p.get("id", "")
	if s in ["wire", "trap"] and not Wires.of(d).has(str(p.get("wire", ""))):
		return "This buying point turns on \"%s\", but nothing hangs on that wire." % p.get("wire", "")
	if str(p.get("needs", "")) != "" and (Wires.of(d)[str(p.needs)] as Dictionary).from.is_empty() and not Wires.turned_elsewhere(d, str(p.needs)):
		return "This buying point waits for \"%s\", but nothing turns that wire on." % p.needs
	if WaveGame.row_in(d).is_empty():
		return "Nobody earns points here: a buying point needs a level with a \"waves\" objective."
	return ""


static func name_of(p: Dictionary) -> String:
	if str(p.get("name", "")) != "":
		return str(p.name)
	match str(p.get("sell", "weapon")):
		"weapon":
			return str(Registry.weapon(str(p.get("id", ""))).get("name", "Weapon"))
		"ammo":
			return Lang.later("Ammunition")
		"health":
			return Lang.later("First aid")
		"armor":
			return Lang.later("Armour")
		"random":
			return Lang.later("Lucky dip")
		"perk":
			return str(Registry.perk(str(p.get("id", ""))).get("name", "Perk"))
		"upgrade":
			return Lang.later("Workbench")
		"trap":
			return Lang.later("Trap")
	return Lang.later("Open the way")


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("buy_spot")
	_lamp = Elevator._lamp(tint(row), 1.6)
	_spin = model(self, row, _lamp)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.0042
	_label.font_size = 34
	_label.outline_size = 8
	_label.position = Vector3(0, {"upgrade": 2.35, "trap": 2.15}.get(sell, 2.0), -0.2)
	_label.modulate = tint(row).lerp(Color.WHITE, 0.4)
	add_child(_label)
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0, 1.6, -0.9)
	_glow.light_color = tint(row).lerp(Color.WHITE, 0.5)
	_glow.light_energy = 1.1
	_glow.omni_range = 3.6
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 26.0
	_glow.distance_fade_length = 6.0
	add_child(_glow)
	_check()


static func tint(p: Dictionary) -> Color:
	if p.get("sell", "") == "perk":
		return Color(str(Registry.perk(str(p.get("id", ""))).get("color", COLORS.perk)))
	return Color(str(COLORS.get(p.get("sell", ""), "#ffffff")))


func _process(delta: float) -> void:
	_wait = maxf(_wait - delta, 0.0)
	if _spin:
		_spin.rotation.y += delta * 0.9
	if runs > 0.0:
		runs = maxf(runs - delta, 0.0)
		if runs <= 0.0 and not PlayScene.guest():
			level.wires.turn(str(row.get("wire", "")), false)
	elif rests > 0.0:
		rests = maxf(rests - delta, 0.0)
	_check()


func _check() -> void:
	var on := open and not (sell == "wire" and level and level.wires.is_on(str(row.get("wire", ""))))
	var live := on and powered() and rests <= 0.0
	_label.visible = on
	_glow.visible = live
	_lamp.emission_enabled = live
	if not on:
		return
	var says := str(roundi(price * sale))
	if not powered():
		says = "- - -"
	elif runs > 0.0:
		says = "! %d !" % ceili(runs)
	elif rests > 0.0:
		says = "(%d)" % ceili(rests)
	if says != _says:                          # a Label3D that's told the same again draws itself anew
		_says = says
		_label.text = "%s\n%s" % [Lang.t(name_of(row)), says]


## Is there power for it?
func powered() -> bool:
	return str(row.get("needs", "")) == "" or level == null or level.wires.is_on(str(row.needs))


func works() -> bool:
	return _label != null and _label.visible


## What it would cost this one now.
func price_for(p: ForgePlayer) -> int:
	var k := sale
	if sell == "weapon" and _has(p) != "":
		k *= 0.5 if Tiers.next_mark(_has(p)) != "" or Tiers.of(_has(p)) == "" else 1.0
	elif sell == "upgrade":                   # the bench's own price is that of the first mark
		var all := Tiers.marks()
		var to := Tiers.of(Tiers.next_mark(p.weapons.right))
		if to != "":
			k *= float(all[to].get("price", PRICES.upgrade)) / maxf(float(all.values()[0].get("price", PRICES.upgrade)), 1.0)
	return roundi(price * k)


## The gun this one sells, if they have it, whatever a workbench has made of it.
func _has(p: ForgePlayer) -> String:
	return p.weapons.variant(str(row.get("id", "")))


## Why not, "" if they can have it.
func refusal(p: ForgePlayer) -> String:
	if not powered():
		return Lang.t("no power yet")
	if sell == "upgrade" and Tiers.next_mark(p.weapons.right) == "":
		return Lang.t("nothing more can be done with it")
	if runs > 0.0:
		return Lang.t("it's running")
	if rests > 0.0:
		return Lang.t("ready in %d s", ceili(rests))
	if p.score < price_for(p):
		return Lang.t("you have %d", p.score)
	match sell:
		"weapon":
			if _has(p) != "" and not p.weapons.wants_ammo(_has(p)):
				return Lang.t("you have it, and it's full")
		"ammo":
			if not p.weapons.owned.keys().any(func(k: String) -> bool: return p.weapons.wants_ammo(k)):
				return Lang.t("you're full")
		"health":
			if p.hp >= p.max_hp:
				return Lang.t("you're fine")
		"armor":
			if p.armor >= 100.0:
				return Lang.t("you're wearing one")
		"random":
			if _unowned(p).is_empty():
				return Lang.t("you have them all")
		"perk":
			if p.perks.has(str(row.get("id", ""))):
				return Lang.t("you have it")
	return ""


func interact_prompt(actor: Node) -> String:
	var p := actor as ForgePlayer
	if not works() or p == null:
		return ""
	var what := name_of(row)
	if sell == "weapon" and _has(p) != "":
		what = Lang.t("Ammunition for the %s", what)
	elif sell == "perk":
		what = Lang.t("%s (%s)", [what, Registry.perk(str(row.get("id", ""))).get("desc", "")])
	elif sell == "upgrade" and Tiers.next_mark(p.weapons.right) != "":
		what = Lang.t("Make it a %s", Tiers.title(Tiers.next_mark(p.weapons.right)))
	elif sell == "upgrade":
		what = Lang.t("Workbench: %s", Tiers.title(p.weapons.right))
	elif sell == "trap":
		what = Lang.t("%s, %d s", [what, roundi(float(row.get("for", 20.0)))])
	var no := refusal(p)
	if not powered() or sell == "upgrade" and Tiers.next_mark(p.weapons.right) == "":
		return Lang.t("%s (%s)", [what, no])
	what = Lang.n("%s: %d point", "%s: %d points", price_for(p), [what, price_for(p)])
	return Lang.t("%s (%s)", [what, no]) if no != "" else what


func interact(actor: Node) -> void:
	var p := actor as ForgePlayer
	if p == null or not works() or _wait > 0.0:
		return
	_wait = WAIT
	if refusal(p) != "":
		Sfx.play_at("door_locked", global_position + Vector3.UP)
		return
	var cost := price_for(p)
	match sell:
		"weapon":
			var id := str(row.get("id", ""))
			if _has(p) != "":
				p.weapons.fill(_has(p))
			else:
				p.weapons.give(id, true)
		"ammo":
			for k: String in p.weapons.owned:
				p.weapons.fill(k)
		"health":
			p.heal(p.max_hp)
		"armor":
			p.armor = 100.0
		"random":
			var id: String = _unowned(p).pick_random()
			p.weapons.give(id, true)
			HUD.toast(str(Registry.weapon(id).get("name", id)), UiKit.GOLD)
		"perk":
			p.give_perk(str(row.get("id", "")))
		"wire":
			level.wires.turn(str(row.get("wire", "")), true)
		"upgrade":
			var now := p.weapons.improve(p.weapons.right)
			HUD.banner(Tiers.title(now), "", Tiers.color(Tiers.of(now)), 1.8)
			Sfx.play_at("improve", global_position + Vector3.UP, 2.0)
		"trap":
			spring(p)
	p.earn(-cost)
	Sfx.play_at("buy", global_position + Vector3.UP, 0.0)
	Fx.burst(self, global_position + Vector3.UP * 1.3, Vector3.UP, tint(row), 12, 2.5, 0.05, 2.0, 4.0, 0.5)


## A trap goes off for a while. `by`: who has paid; the host keeps the time.
func spring(by: Node) -> void:
	if PlayScene.guest():
		PlayScene.here.send_touch(self, &"spring", [by])
		return
	if runs > 0.0 or rests > 0.0:
		return
	var w := str(row.get("wire", ""))
	runs = maxf(float(row.get("for", 20.0)), 0.5)
	rests = maxf(float(row.get("rest", 35.0)), 0.0)
	level.wires.paid_by[w] = by
	level.wires.turn(w, true, true)


## Traps go on and off on every machine; the seconds are counted there.
func net_state() -> Dictionary:
	return {"runs": runs > 0.0, "rests": rests > 0.0} if sell == "trap" else {}


func net_load(d: Dictionary) -> void:
	if sell != "trap":
		return
	if d.get("runs", false) == true and runs <= 0.0:
		runs = maxf(float(row.get("for", 20.0)), 0.5)
		rests = maxf(float(row.get("rest", 35.0)), 0.0)
	elif d.get("runs", false) != true:
		runs = 0.0
		if d.get("rests", false) != true:
			rests = 0.0


static func _unowned(p: ForgePlayer) -> Array:
	return Registry.weapon_order.filter(func(k: String) -> bool:
		return p.weapons.variant(k) == "" and Registry.weapons.has(k) and not p.weapons.is_melee_key(k) and Registry.weapons[k].get("lucky", true) == true)


# ------------------------------------------------------------------ how it looks

## Builds it on `on`; the editor shows the same. Returns what turns, if anything does.
static func model(on: Node3D, p: Dictionary, lamp: Material, solid := true) -> Node3D:
	var dark := Elevator._metal(Color("#2a2e38"))
	var grey := Elevator._metal(Color("#59606e"))
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	on.add_child(body)
	match str(p.get("sell", "weapon")):
		"weapon":                    # a rack: the gun hangs in front of it
			Elevator._box(body, Vector3(1.5, 0.9, 0.08), Vector3(0, 1.35, 0.02), Elevator._metal(Color("#a7adba")), solid)
			Elevator._box(body, Vector3(1.5, 0.06, 0.16), Vector3(0, 0.92, -0.04), lamp)
			for k: float in [-1.0, 1.0]:
				Elevator._box(body, Vector3(0.08, 0.96, 0.15), Vector3(k * 0.74, 1.35, 0), grey)
			var w: Dictionary = Registry.weapon(str(p.get("id", "")))
			if not w.is_empty():
				var g := BodyUtil.weapon_model(w, 0.03)
				if g:
					g.rotation.y = PI / 2.0
					g.position = Vector3(0, 1.32, -0.14)
					on.add_child(g)
			return null
		"random":
			Elevator._box(body, Vector3(1.3, 0.62, 0.75), Vector3(0, 0.31, 0), dark, solid)
			Elevator._box(body, Vector3(1.36, 0.16, 0.8), Vector3(0, 0.7, 0), grey)
			Elevator._box(body, Vector3(0.12, 0.8, 0.82), Vector3(-0.4, 0.4, 0), lamp)
			Elevator._box(body, Vector3(0.12, 0.8, 0.82), Vector3(0.4, 0.4, 0), lamp)
			var turn := Node3D.new()
			turn.position.y = 1.25
			on.add_child(turn)
			_sign(turn, "?", Color(str(COLORS.random)))
			return turn
		"upgrade":                   # a bench with a vice, a lamp over it and tools on the wall behind
			var wood := Elevator._metal(Color("#7a5636"))
			Elevator._box(body, Vector3(1.9, 0.12, 0.8), Vector3(0, 0.92, 0), wood, solid)
			for k: float in [-1.0, 1.0]:
				Elevator._box(body, Vector3(0.12, 0.88, 0.7), Vector3(k * 0.82, 0.44, 0), dark, solid)
			Elevator._box(body, Vector3(1.6, 0.4, 0.55), Vector3(0, 0.3, 0.05), grey, solid)
			Elevator._box(body, Vector3(1.9, 0.85, 0.06), Vector3(0, 1.5, 0.37), Elevator._metal(Color("#a7adba")), solid)
			for t: Array in [[-0.7, 0.5, 0.09], [-0.48, 0.38, 0.06], [-0.28, 0.44, 0.07], [0.5, 0.3, 0.16], [0.74, 0.46, 0.08]]:
				Elevator._box(body, Vector3(t[2], t[1], 0.05), Vector3(t[0], 1.5, 0.31), dark)
			Elevator._box(body, Vector3(0.24, 0.2, 0.3), Vector3(0.6, 1.08, -0.1), grey)
			Elevator._box(body, Vector3(0.08, 0.26, 0.34), Vector3(0.51, 1.13, -0.1), dark)
			Elevator._box(body, Vector3(0.08, 0.26, 0.34), Vector3(0.69, 1.13, -0.1), dark)
			Elevator._box(body, Vector3(1.7, 0.07, 0.12), Vector3(0, 1.98, 0.2), lamp)
			Elevator._box(body, Vector3(0.9, 0.03, 0.5), Vector3(-0.25, 0.99, -0.08), lamp)
			return null
		"trap":                      # a switch box with a big handle and two stripes
			Elevator._box(body, Vector3(0.62, 0.95, 0.24), Vector3(0, 1.3, 0.06), dark, solid)
			Elevator._box(body, Vector3(0.7, 0.08, 0.3), Vector3(0, 1.8, 0.05), grey)
			for y: float in [1.0, 1.62]:
				Elevator._box(body, Vector3(0.56, 0.1, 0.03), Vector3(0, y, -0.07), lamp)
			Elevator._box(body, Vector3(0.1, 0.44, 0.1), Vector3(0.17, 1.34, -0.14), grey)
			Elevator._box(body, Vector3(0.18, 0.12, 0.16), Vector3(0.17, 1.55, -0.16), lamp)
			Elevator._box(body, Vector3(0.12, 0.84, 0.12), Vector3(0, 0.42, 0.1), grey)
			return null
		"wire":
			Elevator._box(body, Vector3(0.5, 1.0, 0.35), Vector3(0, 0.5, 0), dark, solid)
			var top := Elevator._box(body, Vector3(0.56, 0.08, 0.5), Vector3(0, 1.05, -0.03), grey)
			top.rotation.x = 0.35
			var lit := Elevator._box(body, Vector3(0.4, 0.04, 0.3), Vector3(0, 1.1, -0.05), lamp)
			lit.rotation.x = 0.35
			return null
	# a cabinet with a lit front: ammunition, first aid, a vest, a perk
	var tall := 1.75 if p.get("sell", "") == "perk" else 1.45
	Elevator._box(body, Vector3(0.95, tall, 0.55), Vector3(0, tall * 0.5, 0), dark, solid)
	Elevator._box(body, Vector3(1.02, 0.1, 0.62), Vector3(0, tall, 0), grey)
	Elevator._box(body, Vector3(0.75, 0.5, 0.05), Vector3(0, tall - 0.4, -0.28), lamp)
	Elevator._box(body, Vector3(0.6, 0.16, 0.06), Vector3(0, 0.42, -0.28), grey)
	var mark := {"ammo": "|||", "health": "+", "armor": "[ ]"}.get(p.get("sell", ""), str(Registry.perk(str(p.get("id", ""))).get("glyph", "*"))) as String
	var l := _sign(on, mark, Color(0.08, 0.09, 0.12))
	l.position = Vector3(0, tall - 0.4, -0.315)
	l.rotation.y = PI
	l.double_sided = false
	l.font_size = 72
	l.outline_size = 0
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return null


static func _sign(on: Node3D, t: String, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = 120
	l.pixel_size = 0.005
	l.outline_size = 12
	l.modulate = c
	on.add_child(l)
	return l


## For the editor.
static func palette() -> Array:
	var gun := ""
	for id: String in Registry.weapon_order:
		if gun == "" and str(Registry.weapon(id).get("ammo", "")) != "" and int(Registry.weapon(id).get("slot", 0)) > 1:
			gun = id
	var out := []
	for r: Array in [["weapon", "Gun on the wall", "Sells one gun, and ammunition for it for half.", {"id": gun}], ["ammo", "Ammunition", "Fills up every gun they carry.", {}],
			["health", "First aid", "Patches them up.", {}], ["armor", "Armour", "A vest.", {}], ["random", "Lucky dip", "A gun they don't have yet; they find out which.", {}],
			["perk", "Perk", "Something that lasts until the game is over. What there is stands in the game's \"waves\" table.", {"id": "" if Registry.perks.is_empty() else Registry.perks.keys()[0]}],
			["wire", "Way to open", "Turns on a wire for everybody. Select it, press N and click the door, the lift or the light it's for.", {}],
			["upgrade", "Workbench", "Makes the gun in hand better, twice at most.", {}],
			["trap", "Trap", "Turns on a wire for a while, then has to cool down. Select it, press N and click the lightning gate or the spikes it's for.", {}]]:
		if r[0] == "weapon" and gun == "" or r[0] == "perk" and Registry.perks.is_empty():
			continue
		out.append({"id": "sell:" + r[0], "label": r[1], "sub": "Waves: to buy", "row": ({"sell": r[0]} as Dictionary).merged(r[3]), "color": COLORS[r[0]],
			"desc": r[2] + " For points, in a level with a \"waves\" objective. Goes against the nearest wall by itself."})
	return out


## The row for the sidecar when one is put at `at`: with its back to the wall beside it.
static func put(d: LevelData, row_: Dictionary, at: Vector3, yaw: float) -> Dictionary:
	var spot := WatchCamera.place(d, at + Vector3.UP * 0.1, yaw, 0.12 if row_.get("sell", "") == "weapon" else 0.42)
	var p: Vector3 = spot.pos
	return row_.merged({"pos": [snappedf(p.x, 0.01), snappedf(at.y, 0.01), snappedf(p.z, 0.01)], "yaw": snappedf(fposmod(float(spot.yaw), 360.0), 0.1)})


static func stand_in(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	model(root, p, Elevator._lamp(tint(p), 1.6), false)
	return root
