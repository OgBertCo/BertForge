class_name TestKit
## The tests in forge/tools check the engine by way of the game that is there. Some sections need people,
## weapons or levels of the sample: a game without them skips those sections and says so.


## True if the game lacks one of `needs`, and then prints which: TestKit.lacks("the shop", {"shops": ["vending"]}).
## Keys are tables in Registry, or "levels" for files.
static func lacks(section: String, needs: Dictionary) -> bool:
	for table: String in needs:
		for id: String in needs[table]:
			if not (FileAccess.file_exists(id) if table == "levels" else (Registry.get(table) as Dictionary).has(id)):
				print("SKIP  %s: this game has no %s in %s" % [section, id, table])
				return true
	return false


## The first character there is.
static func hero() -> String:
	return str(Registry.character_order[0])


## An ordinary enemy on two legs, for tests that only need somebody to stand there.
static func enemy() -> String:
	for id: String in Registry.enemies:
		var e: Dictionary = Registry.enemies[id]
		if str(e.get("rank", "minion")) == "minion" and not e.get("boss", false) and not e.get("turret", false) and not e.get("armored", false):
			return id
	return str(Registry.enemies.keys()[0]) if not Registry.enemies.is_empty() else ""
