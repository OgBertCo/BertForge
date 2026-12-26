class_name Rumble
extends RefCounted
## The motors in a controller (BERT-FORGE §13.9): Rumble.play(heavy, light, seconds), each 0 to 1. The setting "rumble"
## scales it. Everything that shakes the camera is felt by itself (Game.shake), so are the player's own shots.

static var last := {}              # the one playing: {heavy, light, until (ms)}


static func play(heavy: float, light: float, sec: float) -> void:
	var k := float(Game.settings.get("rumble", 1.0))
	if not Keys.using_pad or k <= 0.0:
		return
	var now := Time.get_ticks_msec()
	# a shot doesn't cut off the explosion next to you
	if not last.is_empty() and now < int(last.until) and heavy + light < float(last.heavy) + float(last.light):
		return
	last = {"heavy": heavy, "light": light, "until": now + int(sec * 1000.0)}
	Input.start_joy_vibration(Keys.pad, clampf(light * k, 0.0, 1.0), clampf(heavy * k, 0.0, 1.0), sec)
