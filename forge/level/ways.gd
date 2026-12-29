class_name Ways
extends RefCounted
## Every way across a level that isn't walking or climbing (BERT-FORGE §10.12, §10.13): platforms and jumps, ziplines, and
## grapple points for somebody with a hook. For the validator and the level report.


static func all(d: LevelData, hook := true) -> Dictionary:
	var out := MovingPlatform.ways(d)
	for more: Dictionary in [Zipline.ways(d)] + ([GrapplePoint.ways(d)] if hook and hooks(d) else []):
		for c: Vector3i in more:
			var to: Array = out.get(c, [])
			for n: Vector3i in more[c]:
				if not to.has(n):
					to.append(n)
			out[c] = to
	return out


## Those that need a switch to be on: {[from, to]: the options that say which}.
static func gates(d: LevelData) -> Dictionary:
	var out := {}
	for c in d.find_all(Zipline.CHAR):
		var o := d.opts(c.x, c.y, c.z)
		if o.has("on") and Zipline.to_of(o) != Vector3.ZERO:
			var e := Zipline.end_of(c, o)
			out[[c, e]] = o
			out[[e, c]] = o
	var points := (d.meta.get("props", []) as Array).filter(func(p: Dictionary) -> bool: return p.has("grapple"))
	var gated := points.filter(func(p: Dictionary) -> bool: return p.has("on"))
	if gated.is_empty():
		return out
	var free := GrapplePoint.ways(d, points.filter(func(p: Dictionary) -> bool: return not p.has("on")))
	for p: Dictionary in gated:
		var its := GrapplePoint.ways(d, [p])
		for a: Vector3i in its:
			for b: Vector3i in its[a]:
				if not free.get(a, []).has(b):
					out[[a, b]] = p
	return out


## Has everybody who can be played in this level a hook? Only then can it be asked of them.
static func hooks(d: LevelData) -> bool:
	if (d.meta.get("props", []) as Array).all(func(p: Dictionary) -> bool: return not p.has("grapple")):
		return false
	return Registry.character_order.is_empty() or Registry.character_order.all(func(id: String) -> bool: return Grapple.of(Registry.character(id)) != "none")
