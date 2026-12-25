class_name MusicDirector
extends Node
## Music zones (BERT-FORGE §13.2): the level's base track, rectangular zones that crossfade to
## their own track while the player is inside, trigger cells (";" with opts.music) that switch
## the base track, and an optional combat track while enemies are hunting the player.
## Sidecar: music, combat_music, music_zones [{rect [x0, y0, x1, y1], storey (-1 = all), track}].
## Tracks are res:// paths or "synth:ambient" / "synth:tension" / "synth:combat" / "synth:chill".

var level: GridLevel
var base := ""
var combat := ""
var zones: Array = []
var _current := ""
var _check := 0.0
var _calm := 0.0


func setup(lv: GridLevel) -> void:
	level = lv
	base = lv.data.meta.get("music", "")
	combat = lv.data.meta.get("combat_music", "")
	zones = lv.data.meta.get("music_zones", [])
	TriggerZone.get_bus().fired.connect(_on_trigger)


func _on_trigger(id: String, _b: Node, z: TriggerZone) -> void:
	if not z.has_meta("cell"):         # made in code, not by the level
		return
	var c: Vector3i = z.get_meta("cell")
	var o := level.data.opts(c.x, c.y, c.z)
	if o.has("music"):
		base = str(o.music)
		_check = 0.0


func _process(delta: float) -> void:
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
