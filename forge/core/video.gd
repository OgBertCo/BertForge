class_name Video
extends RefCounted
## Puts the Display page of the settings on screen (BERT-FORGE §13.4): the window, how the picture is
## drawn, and each level's glow, contact shadows and brightness.

const SHADOWS := {"low": [1024, 2048, 0, 0], "medium": [2048, 4096, 1, 1]}       # size and softness: sun, lamps, sun, lamps. High = the project's own


## The window belongs to someone else: the Godot editor, or a scene or flag from the command line
## (tests, screenshots). Settings leave it alone then.
static func window_locked() -> bool:
	return DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor() or Game.is_tool or not Game.args.is_empty()


## Everything at once, when the game starts. The project's own settings are up already, so only what
## the player changed is touched.
static func start() -> void:
	for id: String in SettingsTable.on_page("display"):
		if Game.settings[id] != SettingsTable.row(id).default:
			apply(id)


static func apply(id: String) -> void:
	var v: Variant = Game.settings[id]
	var root := (Engine.get_main_loop() as SceneTree).root
	match id:
		"window_mode", "window_size":
			if not window_locked():
				_window(root, str(Game.settings.window_mode), str(Game.settings.window_size))
		"vsync":
			if not window_locked():
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v == true else DisplayServer.VSYNC_DISABLED)
		"max_fps":
			if not window_locked():
				Engine.max_fps = int(v)
		"render_scale":
			root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if float(v) < 0.995 else Viewport.SCALING_3D_MODE_BILINEAR
			root.scaling_3d_scale = float(v)
		"aa":
			root.msaa_3d = {"msaa2": Viewport.MSAA_2X, "msaa4": Viewport.MSAA_4X, "msaa8": Viewport.MSAA_8X}.get(v, Viewport.MSAA_DISABLED)
			root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if v == "fxaa" else Viewport.SCREEN_SPACE_AA_DISABLED
		"shadows":
			_shadows(root, str(v))
		"ao", "glow", "brightness":
			for w in root.get_tree().get_nodes_in_group("level_env"):
				apply_env((w as WorldEnvironment).environment)


static func _window(w: Window, mode: String, size: String) -> void:
	match mode:
		"borderless":
			w.mode = Window.MODE_FULLSCREEN
		"fullscreen":
			w.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		_:
			w.mode = Window.MODE_WINDOWED
			var px := SettingsTable.to_size(size)
			if px == Vector2i.ZERO:
				px = Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")), int(ProjectSettings.get_setting("display/window/size/viewport_height")))
			w.size = px
			w.move_to_center()


static func _shadows(root: Window, v: String) -> void:
	var s: Array = SHADOWS.get(v, [
		int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096)),
		int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size", 4096)),
		int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 2)),
		int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality", 2))])
	RenderingServer.directional_shadow_atlas_set_size(int(s[0]), true)
	root.positional_shadow_atlas_size = int(s[1])
	RenderingServer.directional_soft_shadow_filter_set_quality(int(s[2]) as RenderingServer.ShadowQuality)
	RenderingServer.positional_soft_shadow_filter_set_quality(int(s[3]) as RenderingServer.ShadowQuality)


# ------------------------------------------------------------------ the level's own light

## A level hands over its environment once it's built. What it asked for is remembered, so a setting
## can take glow away and give it back, but never adds it to a level that has none.
static func adopt(w: WorldEnvironment) -> void:
	w.environment.set_meta("wants", {"glow": w.environment.glow_enabled, "ao": w.environment.ssao_enabled})
	w.add_to_group("level_env")
	apply_env(w.environment)


static func apply_env(e: Environment) -> void:
	var wants: Dictionary = e.get_meta("wants", {})
	e.glow_enabled = wants.get("glow", false) and Game.settings.glow
	e.ssao_enabled = wants.get("ao", false) and Game.settings.ao
	e.adjustment_brightness = float(Game.settings.brightness)
