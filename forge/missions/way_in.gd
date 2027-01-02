class_name WayIn
extends ObjectiveBase
## Get inside, by any of the ways a level in space has (BERT-FORGE §10.19, its "ways"). With others it's done once everybody who
## can still fly is inside one, or WAIT seconds after the first. Which one that was is kept for the mission after this one:
##   Campaign.kept("<mission>:way_in"), and the flag way_in_<id> of the story
## Row: {"type": "way_in", "text": ...}

const WAIT := 25.0

var way := {}                      # the one they took
var _left := WAIT


func default_text() -> String:
	return Lang.later("Find a way inside")


func spots() -> Array:
	if Space.here == null:
		return []
	return Space.here.ways.map(func(w: Dictionary) -> Dictionary: return {"pos": w.mark, "exact": true, "text": w.name})


func _inside() -> int:
	var n := 0
	for p: ForgePlayer in director.crowd():
		var w: Dictionary = Space.here.way_at(p.global_position + p.global_basis.y * 0.9) if Space.here else {}
		if w.is_empty():
			continue
		n += 1
		if way.is_empty():
			way = w
			Sfx.play("objective", -2.0, 0.0)
			HUD.toast(Lang.t("Inside: %s", [Lang.t(str(w.name))]), UiKit.GOLD)
	return n


func tick(real: float) -> void:
	var n := _inside()
	if way.is_empty():
		return
	_left -= real
	if n >= director.crowd().size() or _left <= 0.0:
		_keep()
		complete()


func _keep() -> void:
	Campaign.remember(Campaign.key_of(Game.params, director.level) + ":way_in", str(way.id))
	Story.set_flag("way_in_" + str(way.id))
	Story.emit_event("way_in", {"id": way.id})


func progress_text() -> String:
	if way.is_empty() or director.crowd().size() < 2:
		return text
	return Lang.later("%s (waiting for the others: %d)", [text, ceili(_left)])


## For the results: how they got in.
func result() -> String:
	return "" if way.is_empty() else Lang.t("You got in by the %s.", [Lang.t(str(way.name))])


func save_state() -> Dictionary:
	return {}
