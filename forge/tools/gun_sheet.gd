extends Node3D
## Photographs every gun in first person, held at the hip and aimed, onto one sheet: the quickest
## way to see that a new gun's sights line up and nothing covers the crosshair (BERT-FORGE §6.5).
##   godot --path . res://forge/tools/gun_sheet.tscn -- [--level=res://game/levels/x.txt] [--runner=id] [--only=a,b]
## Also --at=x,y,z, --yaw=degrees and --close (just the hands). Saves screenshots/guns_<level>.png and
## quits. Two pictures a gun: hip, then aimed; up to three guns come out large.

const PAIRS := 3                   # guns to a row


class Aimer:
	extends ActorBrain
	var aim := false

	func think(input: ActorInput, _real: float) -> void:
		for b in ActorInput.BUTTONS:
			input.set_held(b, b == "aim" and aim)
		input.move = Vector2.ZERO
		input.look = Vector2.ZERO
		input.commit()


func _ready() -> void:
	var path := str(Game.args.get("level", "res://game/levels/range.txt"))
	var d := LevelData.load_file(path)
	d.meta.erase("cutscenes")
	d.meta["objectives"] = [{"type": "event", "event": "never"}]
	var level := GridLevel.create(d)
	add_child(level)
	for i in 3:
		await get_tree().physics_frame
	for e in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	var p := ForgePlayer.new()
	var b := Aimer.new()
	p.setup(str(Game.args.get("runner", Registry.character_order[0])), b, true)
	level.entities.add_child(p)
	var starts := level.spawn_points("S")
	p.global_position = (starts[0].pos if not starts.is_empty() else Vector3(4.5, 0, 4.5)) + Vector3.UP * 0.05
	if Game.args.has("at"):
		var q := str(Game.args.at).split(",")
		p.global_position = Vector3(float(q[0]), float(q[1]) + 0.05, float(q[2]))
	p.yaw = deg_to_rad(float(Game.args.get("yaw", 0.0)))
	p.rotation.y = p.yaw
	var only := str(Game.args.get("only", "")).split(",", false)
	var ids := Registry.weapons.keys().filter(func(k: String) -> bool:
		var w: Dictionary = Registry.weapon(k)
		return only.has(k) if not only.is_empty() else w.has("hip_r"))
	var shots: Array[Image] = []
	var wide := 480 if ids.size() > 3 else 960
	for id: String in ids:
		for aim in [false, true]:
			b.aim = aim
			p.weapons.owned[id] = 1
			p.weapons.right = id
			p.weapons.left = ""
			if not aim:
				p.weapons._refresh_models()
			await get_tree().create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			if aim and p.weapons.viewmodel.blocks_aim() != "":
				print("%s: %s covers the crosshair" % [id, p.weapons.viewmodel.blocks_aim()])
			var mid := img.get_size() / 2          # the point being aimed at
			for k in range(-14, 15):
				if absi(k) > 4:
					img.fill_rect(Rect2i(mid + Vector2i(k, -1), Vector2i(1, 2)), Color.GREEN)
					img.fill_rect(Rect2i(mid + Vector2i(-1, k), Vector2i(2, 1)), Color.GREEN)
			if Game.args.has("close"):
				img = img.get_region(Rect2i(img.get_width() * 3 / 8, img.get_height() / 2, img.get_width() / 2, img.get_height() / 2))
			img.resize(wide, wide * img.get_height() / img.get_width(), Image.INTERPOLATE_LANCZOS)
			shots.append(img)
	var s := shots[0].get_size()
	var cols := mini(PAIRS * 2, shots.size()) if ids.size() > 3 else 2
	var sheet := Image.create_empty(s.x * cols, s.y * ceili(shots.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % cols * s.x, i / cols * s.y))
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var out := "res://screenshots/guns_%s%s.png" % [path.get_file().get_basename(), "_" + "_".join(ids) if not only.is_empty() else ""]
	sheet.save_png(out)
	print("saved %s: %s" % [out, ", ".join(ids)])
	get_tree().quit()
