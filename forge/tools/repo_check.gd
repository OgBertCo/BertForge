extends Node
## Would a push from here land in the right place? A game made with BERT-FORGE lives in its own
## repository: nothing of it may be pushed to the engine's (docs/SHIPPING.md §1). Run it before a push:
##   godot --headless --path . res://forge/tools/repo_check.tscn
## The project counts as a game once it has a GAME_DESIGN.md or a title of its own in the manifest.
## Exits with 1, and the commands that put it right, if a game could still be pushed to the engine.
## Or if git has files from game/assets/local, which are there because they mustn't be passed on (§5).

const ENGINE := "OgBertCo/BertForge"
const ENGINE_TITLE := "BERT-FORGE Sandbox"
const BLOCKED := "games-do-not-push-to-the-engine"
const LOCAL := "game/assets/local"


func _ready() -> void:
	var game := is_game()
	var urls := push_urls()
	var bad := []
	for remote: String in urls:
		if (urls[remote] as Array).any(is_engine):
			bad.append(remote)
	if not game:
		print("repo check: this is the engine itself (no GAME_DESIGN.md, and the sample's title). Pushes go to: %s" % [urls])
	elif bad.is_empty():
		print("repo check: PASS  \"%s\" is a game, and can't be pushed to the engine's repository. Pushes go to: %s" % [Registry.title, urls])
		if gh_may_pick_engine(urls):
			print("NOTE  gh (GitHub's command line tool) may still pick the engine's repository for issues, pull requests")
			print("      and releases. To settle it:  gh repo set-default <you>/<your-game>")
	else:
		print("FAIL  \"%s\" is a game, but pushing to %s would send it to %s, the engine's own repository." % [Registry.title, bad, ENGINE])
		print("Give the game a repository of its own, then run (with its address in the last line):")
		for remote: String in bad:
			var to := remote
			if remote == "origin":
				to = "engine"
				print("  git remote rename origin engine")
			print("  git remote set-url --push %s %s" % [to, BLOCKED])
		if bad.has("origin"):
			print("  git remote add origin https://github.com/<you>/<your-game>.git")
	var kept := not_to_share()
	if not kept.is_empty():
		print("FAIL  git has %d files from %s, which are only for this computer: %s" % [kept.size(), LOCAL, ", ".join(kept.slice(0, 3))])
		print("To take them out of the next commit (they stay where they are):")
		print("  git rm -r --cached %s" % LOCAL)
	get_tree().quit(1 if game and not bad.is_empty() or not kept.is_empty() else 0)


## Files under game/assets/local that would be pushed all the same.
static func not_to_share() -> PackedStringArray:
	var text := []
	if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "ls-files", LOCAL], text) != 0:
		return []
	return str(text[0]).strip_edges().split("\n", false)


static func is_game() -> bool:
	return FileAccess.file_exists("res://GAME_DESIGN.md") or Registry.title != ENGINE_TITLE


## {remote: [every address a push to it goes to]}, {} when there's no git here.
static func push_urls() -> Dictionary:
	var out := {}
	var root := ProjectSettings.globalize_path("res://")
	var text := []
	if OS.execute("git", ["-C", root, "remote"], text) != 0:
		return out
	for remote: String in str(text[0]).split("\n", false):
		var called := remote.strip_edges()
		var u := []
		OS.execute("git", ["-C", root, "remote", "get-url", "--push", "--all", called], u)
		out[called] = Array(str(u[0]).strip_edges().split("\n", false)).map(func(s: String) -> String: return s.strip_edges())
	return out


## gh chooses among the remotes' addresses for fetching, unless it has been told which one to use.
static func gh_may_pick_engine(urls: Dictionary) -> bool:
	var root := ProjectSettings.globalize_path("res://")
	var text := []
	if urls.size() < 2 or OS.execute("git", ["-C", root, "config", "--get-regexp", "^remote\\..*\\.gh-resolved$"], text) == 0:
		return false
	return urls.keys().any(func(r: String) -> bool:
		var u := []
		OS.execute("git", ["-C", root, "remote", "get-url", r], u)
		return is_engine(str(u[0])))


## The engine's repository, however its address is written. An address of a kind that git can't push to
## (no-push://...) is a lock, whatever it names.
static func is_engine(url: String) -> bool:
	var u := url.strip_edges().to_lower().trim_suffix("/").trim_suffix(".git")
	if u.contains("://") and not u.get_slice("://", 0) in ["https", "http", "ssh", "git", "git+ssh", "ssh+git"]:
		return false
	return u.ends_with("/" + ENGINE.to_lower()) or u.ends_with(":" + ENGINE.to_lower())
