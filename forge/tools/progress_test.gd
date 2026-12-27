extends Node
## Scripted checks for what a player learns and earns (BERT-FORGE §7.10, §13.7): experience, levels,
## upgrades and what they change, and the hints that teach the controls.
##   godot --path . res://forge/tools/progress_test.tscn [-- --only=upgrades|pay|screen|hints]
## It brings its own upgrades and hints, so it says the same in every game.

const UPGRADES := {
	"vest": {"name": "Vest", "group": "Body", "ranks": 3, "cost": [1, 1, 2], "add": {"hp": 20}},
	"boots": {"name": "Boots", "group": "Body", "ranks": 2, "mult": {"speed": 0.1, "walk": 0.1}, "level": 3},
	"roll": {"name": "Roll", "needs": "vest", "set": {"dodge_roll": true}},
	"guns": {"name": "Guns", "ranks": 2, "money": 50, "weapons": {"test_gun": {"damage": 0.25, "mag": 0.01}, "melee": {"damage": 0.5}}},
	"mind": {"name": "Mind", "abilities": {"test_power": {"cooldown": -0.5}}},
	"gift": {"name": "Gift", "give": {"weapons": ["test_gun"], "ability": ["test_power", 5]}},
	"luck": {"name": "Luck", "perk": "test_power"},
	"other": {"name": "Not yours", "who": ["nobody"]},
}
const RULES := {"first": 100, "more": 50, "max": 6, "points": 2}
const PAY := {"minion": 10, "mission": 100, "again": 0.5, "objective": 5, "optional": 7}
const GUN := {"name": "Test gun", "type": "hitscan", "ammo": "bullets", "mag": 10, "damage": 20.0, "rate": 0.2, "reload": 1.0}

var results := []
var scene: MissionScene
var who := ""


func _ready() -> void:
	Progress.save_path = "user://progress_test.dat"
	Campaign.save_path = "user://campaign_progress_test.dat"
	Hints.save_path = "user://hints_progress_test.dat"
	_forget()
	who = TestKit.hero()
	Registry.upgrades = UPGRADES
	Registry.upgrade_levels = RULES
	Registry.upgrade_xp = PAY
	Registry.upgrade_groups = ["Body"]
	Registry.weapons = Registry.weapons.merged({"test_gun": GUN})
	Registry.abilities = Registry.abilities.merged({"test_power": {"name": "Test power", "cooldown": 10.0}})
	var only := str(Game.args.get("only", ""))
	if only == "" or only == "upgrades":
		_levels()
		_buying()
		await _effects()
		_books()
	if only == "" or only == "pay":
		await _pay()
	if only == "" or only == "screen":
		await _screen()
	if only == "" or only == "hints":
		await _hints()
	_forget()
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("progress test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(name: String, ok: bool) -> void:
	results.append([name, ok])


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _forget() -> void:
	Progress.read_again()
	Campaign.read_again()
	Progress.story_book = {}
	Hints.forget_all()
	for p: String in [Progress.save_path, Campaign.save_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# ================================================================== upgrades

func _levels() -> void:
	check("everybody starts at level 1 with nothing to spend", Progress.level(who) == 1 and Progress.points(who) == 0)
	check("99 experience isn't a level", Progress.add_xp(who, 99) == 0 and Progress.level(who) == 1)
	check("100 is, and it brings its points", Progress.add_xp(who, 1) == 1 and Progress.points(who) == 2)
	Progress.add_xp(who, 60)
	var s := Progress.standing(who)
	check("the next level takes more (%s)" % s, s.level == 2 and s.have == 60 and s.need == 150)
	check("a lot at once is several levels, and there is a top", Progress.add_xp(who, 100000) == 4 and Progress.standing(who).need == 0)
	check("levels belong to a character", Registry.character_order.size() < 2 or Progress.level(Registry.character_order[1]) == 1)
	Registry.upgrade_levels = RULES.merged({"shared": true})
	check("unless the game shares them", Progress.level(who) == Progress.level("anybody"))
	Registry.upgrade_levels = RULES
	Progress.reset()


func _buying() -> void:
	check("nothing without points", Progress.refusal(who, "vest").begins_with("Takes") and not Progress.buy(who, "vest"))
	Progress.add_xp(who, 250)
	check("one that needs a level says so", Progress.refusal(who, "guns") == "" and Progress.refusal(who, "boots") == "" and Progress.level(who) == 3)
	Progress.reset()
	Progress.add_xp(who, 100)
	check("... until it's reached", Progress.refusal(who, "boots") == "From level 3")
	check("one that needs another first says which", Progress.refusal(who, "roll") == "First: Vest")
	check("buying takes the points", Progress.buy(who, "vest") and Progress.points(who) == 1 and Progress.rank(who, "vest") == 1)
	check("and opens what needed it", Progress.buy(who, "roll") and Progress.points(who) == 0)
	check("somebody else's isn't offered", not Progress.offered(who).has("other") and Progress.refusal(who, "other") != "")
	Progress.add_xp(who, 100000)
	Progress.buy(who, "vest")
	var left := Progress.points(who)
	check("ranks can cost more as they go", Progress.buy(who, "vest") and Progress.points(who) == left - 2)
	check("and end", Progress.refusal(who, "vest") == "You have all of it" and not Progress.buy(who, "vest"))
	Progress.give_back(who)
	check("every point can be taken back", Progress.points(who) == 10 and Progress.rank(who, "vest") == 0)
	Progress.read_again()
	check("the file remembers", Progress.level(who) == 6)
	Progress.reset()


func _effects() -> void:
	var plain := Registry.character(who)
	Progress.add_xp(who, 100000)
	for id: String in ["vest", "vest", "boots", "roll", "guns", "mind", "gift", "luck"]:
		Progress.buy(who, id)
	var p := ForgePlayer.new()
	p.setup(who, ActorBrain.new(), true)
	Progress.equip(p.profile, who)
	add_child(p)
	await frames(2)
	check("two vests are 40 health", is_equal_approx(p.max_hp, float(plain.get("hp", 100.0)) + 40.0) and p.hp == p.max_hp)
	check("Progress.full_hp says the same", is_equal_approx(Progress.full_hp(who), p.max_hp))
	check("boots work on the character and on the movement", is_equal_approx(float(p.profile.speed), float(plain.get("speed", 1.0)) * 1.1)
		and is_equal_approx(p.walk, float(plain.get("walk", Registry.movement.get("walk", ForgePlayer.WALK))) * 1.1))
	check("a switch is on", p.profile.dodge_roll == true)
	var g := p.weapons.def_of("test_gun")
	check("a gun hits harder and holds at least one more (%s, %s)" % [g.damage, g.mag], is_equal_approx(float(g.damage), 25.0) and int(g.mag) == 11)
	check("so do fists, move by move", is_equal_approx(float(p.weapons.def_of("fists").combo[0].damage), float(Registry.weapon("fists").combo[0].damage) * 1.5))
	check("the table itself didn't change", float(Registry.weapon("test_gun").damage) == 20.0)
	check("a gift is in the start kit", p.weapons.owned.has("test_gun"))
	check("an ability comes in its slot, tuned", p.kit.slots[4] != null and is_equal_approx(float(p.kit.slots[4].row.cooldown), 5.0))
	check("a perk runs without a slot", p.kit.perks.size() == 1 and p.kit.each().has(p.kit.perks[0]))
	p.free()
	var bare := ForgePlayer.new()
	bare.setup(who, ActorBrain.new(), true)
	add_child(bare)
	check("a player nobody equipped is as in the table", is_equal_approx(bare.max_hp, float(plain.get("hp", 100.0))) and bare.kit.perks.is_empty())
	bare.free()
	Progress.reset()


func _books() -> void:
	Progress.add_xp(who, 100)
	Progress.in_story = true
	check("the story has a book of its own", Progress.level(who) == 1)
	Progress.add_xp(who, 100)
	Life.money = 60
	check("there, an upgrade can cost money too", Progress.price("guns", 0) == 50 and Progress.buy(who, "guns") and Life.money == 10)
	check("and wait for it", Progress.refusal(who, "guns") == "Costs 50")
	Story.save_path = "user://progress_test_story.json"
	Story.save_game()
	Progress.add_xp(who, 100000)
	Story.load_game()
	check("it's saved with the story, and goes back with it", Progress.level(who) == 2 and Progress.rank(who, "guns") == 1)
	Story.new_game()
	check("a new game starts a new one", Progress.level(who) == 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Story.save_path))
	Progress.in_story = false
	check("the other one never noticed", Progress.level(who) == 2 and Progress.price("guns", 0) == 0)
	Life.reset()
	Progress.reset()


# ================================================================== missions

func _play(params: Dictionary) -> void:
	if scene:
		scene.queue_free()
		await scene.tree_exited
	Game.params = params
	scene = (load(Registry.path("mission_scene", "res://game/scenes/mission.tscn")) as PackedScene).instantiate()
	add_child(scene)
	await frames(3)


func _pay() -> void:
	var d := LevelData.parse("##########\n#S......X#\n#........#\n##########")
	d.meta = {"name": "Pay day", "mode": "mission", "objectives": [{"type": "reach", "id": "out"}]}
	var p := {"level_data": d, "mission": "test_pay", "runner": who}
	await _play(p)
	for i in 2:
		var e := Enemy.create(TestKit.enemy())
		e.frozen = true
		scene.level.entities.add_child(e)
		e.global_position = Vector3(12, 0.1, 7.5)
		e._die(scene.player, Vector3.ZERO)
	var each := Progress.bounty(TestKit.enemy())
	check("two enemies are worth what the table says (%d)" % scene.earned, scene.earned == 2 * each and each > 0)
	check("nothing counts before the end", Progress.standing(who).have == 0)
	scene.player.global_position = LevelData.cell_center(8, 1, 0) + Vector3.UP * 0.1
	await frames(20)
	var all := 2 * each + 5 + 100
	check("winning pays for the lot (%s of %d)" % [Progress.standing(who), all], scene.director.finished and Progress.page(who).xp == all)
	check("the results lead to the upgrades", scene.hud._end != null and scene.hud._end.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.begins_with("Upgrades")))
	await _play(p)
	scene.player.global_position = LevelData.cell_center(8, 1, 0) + Vector3.UP * 0.1
	await frames(20)
	check("a second time pays half (%d)" % (int(Progress.page(who).xp) - all), int(Progress.page(who).xp) - all == roundi(105 * 0.5))
	var had := int(Progress.page(who).xp)
	await _play(p.merged({"from_editor": true}))
	scene.player.global_position = LevelData.cell_center(8, 1, 0) + Vector3.UP * 0.1
	await frames(20)
	check("trying it from the editor pays nothing", int(Progress.page(who).xp) == had)
	await _play(p)
	scene.earned = 33
	scene._save_checkpoint("here", "")
	await _play(p.merged({"checkpoint": scene.checkpoint}))
	check("a checkpoint keeps what was earned before it", scene.earned == 33)
	scene.queue_free()
	await scene.tree_exited
	scene = null
	Progress.reset()


func _screen() -> void:
	Progress.reset()
	Progress.add_xp(who, 100)
	get_tree().current_scene = self
	var ui := UpgradesUI.open(who)
	await frames(2)
	check("the screen lists what's on offer", ui._rows.size() == Progress.offered(who).size() and not ui._rows.has("other"))
	(ui._rows.boots.button as Button).pressed.emit()
	check("pressing one out of reach says why (%s)" % ui._why.text, ui._why.text.contains("From level 3") and Progress.rank(who, "boots") == 0)
	(ui._rows.vest.button as Button).pressed.emit()
	check("pressing one in reach buys it", Progress.rank(who, "vest") == 1 and ui._rows.vest.pips.text == "●○○" and ui._points.text.begins_with("1 point "))
	ui.close()
	Progress.reset()


# ================================================================== hints

func _press(id: String, ticks := 3) -> void:
	Input.action_press(id)
	await frames(ticks)
	Input.action_release(id)
	await frames(2)


func _up() -> String:
	return str(scene.hints.now.get("id", ""))


## Waits until this prompt (or none, "") is up.
func _shows(id: String, sec := 2.0) -> bool:
	for i in int(sec * Engine.physics_ticks_per_second):
		if _up() == id:
			return true
		await get_tree().physics_frame
	return false


func _hints() -> void:
	Game.settings.hints = true
	Registry.hints = [{"id": "g_reload", "when": "empty", "text": "{key:reload}", "do": "reload"}, {"id": "g_hurt", "when": "hurt", "text": "Ow", "time": 0.4},
		{"id": "g_hub", "in": "hub", "when": "hurt", "text": "Only in the hub"}]
	var d := LevelData.parse("##############\n#S..;....;..X#\n#............#\n##############")
	d.meta = {"id": "school", "name": "School", "mode": "mission", "objectives": [{"type": "reach", "id": "out"}],
		"opts": {"0:4:1": {"trigger": "door", "hint": "Hold {key:crouch}", "hint_do": "crouch"}, "0:9:1": {"trigger": "far"}},
		"hints": [
			{"id": "h_move", "on": "start", "text": "{key:move} walks", "do": "move"},
			{"id": "h_jump", "on": "start", "text": "{key:jump} jumps\nTwice.", "do": "jump", "count": 2},
			{"id": "h_late", "on": "trigger:far", "text": "Too late to matter", "do": "melee", "late": 0.6},
			{"id": "h_time", "on": "trigger:far", "text": "Goes by itself", "time": 0.4, "late": 0.7}]}
	check("nothing is wrong with these rows", Hints.of_level(d).all(func(r: Dictionary) -> bool: return Hints.problem(r) == ""))
	check("and mistakes are found", Hints.problem({"text": "x", "on": "start", "do": "fly"}) != "" and Hints.problem({"text": "{key:nope}", "on": "start"}) != ""
		and Hints.problem({"text": "x"}) != "" and Hints.problem({"text": "x", "when": "raining"}) != "")
	var p := {"level_data": d, "mission": "test_hints", "runner": who}
	await _play(p)
	check("the first prompt is there at the start", await _shows("h_move") and scene.hints.card.visible)
	var caps := HintCard.parts("Press {key:jump} to jump")
	check("with the key the player has", caps.size() == 3 and caps[1] == ["key", Keys.label("jump")])
	scene.player.set_facing(-PI / 2.0)
	Input.action_press("move_forward")
	check("walking a few steps is enough", await _shows("", 3.0))
	Input.action_release("move_forward")
	check("then comes the next", await _shows("h_jump"))
	await _press("jump")
	check("once isn't twice", _up() == "h_jump")
	await frames(120)
	await _press("jump")
	check("twice is", await _shows("", 1.0) and Hints.known("h_jump"))
	scene.player.global_position = LevelData.cell_center(4, 1, 0) + Vector3.UP * 0.1
	check("a trigger cell brings its own", await _shows("school@0:4:1") and scene.hints.card._text == "Hold {key:crouch}")
	await _press("crouch")
	await _shows("")
	scene.player.global_position = LevelData.cell_center(9, 1, 0) + Vector3.UP * 0.1
	await frames(10)
	await _press("melee")
	check("one that's done in time never shows", await _shows("h_time") and Hints.known("h_late"))
	check("one with nothing to do goes by itself", await _shows("", 1.5))
	scene.player.hp = 5.0
	check("a situation brings a general one", await _shows("g_hurt"))
	scene._save_checkpoint("here", "")
	await _shows("", 1.5)
	scene.player.hp = scene.player.max_hp
	await _play(p)
	await frames(200)
	check("nobody is told twice", _up() == "" and scene.hints.rows.all(func(h: Dictionary) -> bool: return h.state == "over" or h.id == "g_reload"))
	Game.set_setting("hints", false)
	Game.set_setting("hints", true)
	check("unless they switch the prompts off and on again", not Hints.known("h_jump"))
	await _play(p)
	Game.settings.hints = false
	await frames(60)
	check("switched off, there are none", not scene.hints.card.visible)
	Game.settings.hints = true
	scene.hints.save_state()
	await _play(p.merged({"checkpoint": Checkpoint.take(scene).merged({"hints": ["h_move"]}, true)}))
	check("a checkpoint doesn't start the lesson again", scene.hints.rows[0].state == "over")
	scene.queue_free()
	await scene.tree_exited
	scene = null
