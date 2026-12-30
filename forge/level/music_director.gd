class_name MusicDirector
extends Node
## Music zones (BERT-FORGE §13.2): the level's base track, rectangular zones that crossfade to
## their own track while the player is inside, trigger cells (";" with opts.music) that switch
## the base track, and an optional combat track while enemies are hunting the player.
## Sidecar: music, combat_music, music_zones [{rect [x0, y0, x1, y1], storey (-1 = all), track}].
## In a game of waves (§7.14) "music" in its rules has tracks of its own: "rest" between two waves, a build-up that's at its highest just
## when the next one comes, "wave", and "boss". What isn't there is left to the rest of this.
## Tracks are res:// paths, "synth:<piece>", or better "list:calm" / "list:tension" / "list:combat"...: several that take turns.

var level: GridLevel
var base := ""
var combat := ""
var zones: Array = []
var waves := {}                  # {rest, wave, boss}
var _rules := {}
var _part := ""                  # which of them it is just now, "" if none
var _risen := false              # the build-up is on
var _current := ""
var _check := 0.0
var _calm := 0.0


func setup(lv: GridLevel) -> void:
	level = lv
	base = lv.data.meta.get("music", "")
	combat = lv.data.meta.get("combat_music", "")
	zones = lv.data.meta.get("music_zones", [])
	TriggerZone.get_bus().fired.connect(_on_trigger)
	Sfx.prepare_music.call_deferred(base)
	Sfx.prepare_music.call_deferred(combat)
	for z: Dictionary in zones:
		Sfx.prepare_music.call_deferred(str(z.get("track", "")))
	if not WaveGame.row_in(lv.data).is_empty():
		_rules = WaveGame.rules_of(WaveGame.row_in(lv.data))
		waves = _rules.get("music", {})
		for k: String in ["wave", "rest", "boss"]:
			Sfx.prepare_music.call_deferred(str(waves.get(k, "")))


func _on_trigger(id: String, _b: Node, z: TriggerZone) -> void:
	if not z.has_meta("cell"):         # made in code, not by the level
		return
	var c: Vector3i = z.get_meta("cell")
	var o := level.data.opts(c.x, c.y, c.z)
	if o.has("music"):
		base = str(o.music)
		_check = 0.0


## The music that goes with a game of waves. False if there's none for just now.
func _with_the_waves() -> bool:
	var d := MissionDirector.current
	var how: Dictionary = d.wave_stands() if d and not d.finished else {}
	var part := ""
	if not how.is_empty():
		part = "rest" if how.rest > 0.0 else ("boss" if WaveGame.has_boss(_rules, d.wave) and str(waves.get("boss", "")) != "" else "wave")
	if part != _part:
		_part = part
		_risen = false
		_check = 0.0
	var track := str(waves.get(part, ""))
	if track == "":
		return false
	if part == "rest":
		if _risen:
			Sfx.rise_on(how.rest)
		else:
			_risen = Sfx.rise_music(track, how.rest)
		if not _risen:
			return false
	elif track != _current:
		Sfx.play_music(track, 0.35)            # right on the highest point of what led up to it
	_current = track
	return true


func _process(delta: float) -> void:
	if not waves.is_empty() and _with_the_waves():
		return
	_check -= Game.real_delta(delta)
	if _check > 0.0:
		return
	_check = 0.5
	var want := base
	var p: Node3D = null
	for pl in get_tree().get_nodes_in_group("player"):
		if pl.get("is_local") != false:
			p = pl
			break
	if p:
		var c := LevelData.world_to_cell(p.global_position)
		for z: Dictionary in zones:
			var r: Array = z.get("rect", [0, 0, -1, -1])
			var f := int(z.get("storey", -1))
			if (f < 0 or f == c.z) and c.x >= int(r[0]) and c.x <= int(r[2]) and c.y >= int(r[1]) and c.y <= int(r[3]):
				want = str(z.get("track", base))
				break
	if combat != "":
		var hunted := false
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.get("state") == "chase":
				hunted = true
				break
		_calm = 10.0 if hunted else _calm - 0.5
		if _calm > 0.0:
			want = combat
	if want != _current:
		_current = want
		Sfx.play_music(want, 2.0)


func _exit_tree() -> void:
	Sfx.stop_music(1.0)
