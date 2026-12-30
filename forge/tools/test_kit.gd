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


## Where two boxes of a model show a face in the same place, looking the same way: those two would flicker. What's inside another box
## or lies on the ground doesn't count, nobody sees it, and neither do two of one material. A model that stands in the tree, as lines to print.
static func flickers(model: Node3D) -> Array[String]:
	var out: Array[String] = []
	var boxes: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is BoxMesh and mi.is_visible_in_tree():
			boxes.append(mi)
	var faces := []                      # [box, middle, way, [corners]]
	for mi in boxes:
		var s := (mi.mesh as BoxMesh).size * 0.5
		for i in 6:
			var way := Vector3.ZERO
			way[i % 3] = 1.0 if i < 3 else -1.0
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(i + 1) % 3] = s[(i + 1) % 3]
			v[(i + 2) % 3] = s[(i + 2) % 3]
			var at := way * s
			var x := mi.global_transform
			faces.append([mi, x * at, (x.basis * way).normalized(), [x * (at - u - v), x * (at + u - v), x * (at + u + v), x * (at - u + v)]])
	for i in faces.size():
		var n: Vector3 = faces[i][2]
		if n.y < -0.99 and absf((faces[i][1] as Vector3).y - model.global_position.y) < 0.01:
			continue
		var a := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var b := n.cross(a)
		var flat := func(q: Array) -> PackedVector2Array:
			return PackedVector2Array(q.map(func(p: Vector3) -> Vector2: return Vector2(p.dot(a), p.dot(b))))
		for j in range(i + 1, faces.size()):
			if (faces[j][0] as MeshInstance3D).material_override == (faces[i][0] as MeshInstance3D).material_override or n.dot(faces[j][2]) < 0.9999 or absf(n.dot((faces[j][1] as Vector3) - (faces[i][1] as Vector3))) > 0.002:
				continue
			for both: PackedVector2Array in Geometry2D.intersect_polygons(flat.call(faces[i][3]), flat.call(faces[j][3])):
				var mid := Vector2.ZERO
				var r := Rect2(both[0], Vector2.ZERO)
				for p in both:
					mid += p / both.size()
					r = r.expand(p)
				if minf(r.size.x, r.size.y) < 0.015:
					continue
				var p3: Vector3 = a * mid.x + b * mid.y + n * (n.dot(faces[i][1]) + 0.003)
				if boxes.any(func(o: MeshInstance3D) -> bool: return AABB((o.mesh as BoxMesh).size * -0.5, (o.mesh as BoxMesh).size).has_point(o.global_transform.affine_inverse() * p3)):
					continue
				out.append("%s, %.2f by %.2f" % [model.to_local(p3).snapped(Vector3.ONE * 0.01), r.size.x, r.size.y])
	return out
