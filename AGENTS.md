# BERT-FORGE: notes for coding agents

A Godot 4.7 / GDScript foundation for first- and third-person voxel action games. The engine is
`forge/`; the sample game is `game/`. Engine reference: `docs/ENGINE.md` (code comments cite it as
`BERT-FORGE §N`). Setup and verification steps for agents: the "For AI agents" section of
`README.md`. (`CLAUDE.md` holds the same rules for Claude Code.)

**If the user wants to make their own game from this foundation** (fork it, reskin it, "turn this
into my game"), read `FORK_WITH_CLAUDE.md` and follow it, whichever agent you are: interview first,
record decisions in `GAME_DESIGN.md`, then build in small playable steps. A fresh copy becomes a game with
`godot --headless --path . res://forge/tools/new_game.tscn -- --name="<title>"` (clean; `--sample` keeps the sample).
For people doing it by hand: `docs/FIRST_HOUR.md`. A newer engine for an existing game: `docs/UPDATING.md`.

## Where pushes go
Find out which one this folder is before you commit, push, tag, or open an issue or pull request:
- **A game made from the engine** (it has a `GAME_DESIGN.md`, or its own `TITLE` in
  `game/game_manifest.gd`; or the user is about to start one here): only ever to **the game's own
  repository**, never to `OgBertCo/BertForge`, even if the user's account may push there. A fresh copy still
  points at the engine, so separate them before the first commit (`docs/SHIPPING.md` §1), and run
  `repo_check` before pushing. If a push is refused with `games-do-not-push-to-the-engine`, don't undo it:
  give the game its own `origin`.
- **The engine itself** (neither of those): `origin` is `OgBertCo/BertForge`, and its owner's changes are
  pushed there.

## Conventions
- Game content lives in data tables under `game/defs/`; behaviour that data can't express goes in
  small hook scripts (`game/abilities/`, objective scripts). Keep `forge/` setting-free and never
  hard-code game paths in it; add a registry table or manifest key instead.
- Three art styles: chibi and realistic voxels (`.vox` + a rig, §9.5) and **Chibi no Americano** (ink
  and flat colour, built from recipes in `game/defs/bodies.gd` and `sculpts.gd`; follow the style
  rules in §9.7 and check new bodies with `forge/tools/turnaround.tscn`).
- Cutscenes are step lists in `game/defs/cutscenes.gd` (§15.1).
- Level files are `game/levels/*.txt` + `*.json` (format in `docs/ENGINE.md` §10). Measure a new one with
  `forge/tools/level_report.tscn -- --level=<id>`: levels tend to come out far too short (pacing guide:
  `FORK_WITH_CLAUDE.md` §4.6). Bigger ones need `areas` (§10.8). Rooms to build with: `game/rooms/`, `LevelPiece` (§11.4).
- Out in space (asteroids, hulls, guards, ways in): `"space"` in the sidecar (§10.19), hulls in `game/defs/hulls.gd`, the pod that flies there §4.16.
- Settings and actions are rows (`forge/core/settings_table.gd`, `keys.gd`; a game's own in
  `game/defs/settings.gd`, §13.4). Never write a key into a text: `{key:interact}` shows the one the player has.
- A new menu extends `ModalPanel`, or calls `MenuNav.add(root)`, so it works with a controller (§13.6).
- Texts a player reads: plain on a `Label`, otherwise `Lang.t("%s is down", name)`, never glued together (§13.12). A colour that means
  something comes from `Palette` and has a sign or a word beside it (§13.13).
- GDScript is statically typed where it can be. `:=` on a Variant (dictionary lookups, `get()`)
  fails to compile: write `var x: float = d["k"]`. Don't wrap a possibly-missing property in
  `bool()`; compare with `== true`. No warnings either (`check_scripts` lists them):
  a local never takes the name of a member, a function or something built in (`name`, `seed`, `show`, `ready`).
- After adding a script with a new `class_name`: `godot --headless --path . --import`.
- Make original names, models and text; don't reproduce content from existing games.
- Ask the user before the first commit, before pushing, and before deleting sample content.

## Changing the engine itself
Something new in `forge/` raises `VERSION` in `forge/version.gd` and gets an entry in `CHANGELOG.md`, with what a game
should do about it. A new table or manifest key also goes into `forge/starter/game/`. New texts: `lang.tscn -- --update`, then fill in every language in `forge/lang/`. Tests must run in a game without
the sample: `if TestKit.lacks("the section", {"weapons": ["hammer"]}): return`. Releasing: `docs/UPDATING.md` §6.

## Checks (run before committing; each exits 0 and reports 0 failures)
```
godot --headless --path . res://forge/tools/check_scripts.tscn
godot --headless --path . res://forge/tools/repo_check.tscn
godot --headless --path . res://forge/tools/procgen_test.tscn
godot --path . res://forge/tools/hazard_test.tscn
godot --path . res://forge/tools/gameplay_test.tscn
godot --path . res://forge/tools/systems_test.tscn
godot --path . res://forge/tools/cutscene_test.tscn
godot --path . res://forge/tools/americano_test.tscn
godot --path . res://forge/tools/longlevel_test.tscn
godot --path . res://forge/tools/fights_test.tscn
godot --path . res://forge/tools/progress_test.tscn
godot --path . res://forge/tools/terrain_test.tscn
godot --path . res://forge/tools/platform_test.tscn
godot --path . res://forge/tools/rope_test.tscn
godot --path . res://forge/tools/stealth_test.tscn
godot --path . res://forge/tools/weather_test.tscn
godot --path . res://forge/tools/waves_test.tscn
godot --path . res://forge/tools/match_test.tscn
godot --path . res://forge/tools/royale_test.tscn
godot --path . res://forge/tools/land_test.tscn
godot --path . res://forge/tools/vehicle_test.tscn
godot --path . res://forge/tools/space_test.tscn
godot --path . res://forge/tools/net_test.tscn
godot --path . res://forge/tools/saves_test.tscn
godot --path . res://forge/tools/sound_test.tscn
godot --path . res://forge/tools/settings_test.tscn
godot --path . res://forge/tools/menu_test.tscn
godot --path . res://forge/tools/assist_test.tscn
godot --path . res://forge/tools/lang_test.tscn
godot --path . res://forge/tools/palette_test.tscn
godot --path . res://game/scenes/level_editor.tscn -- --editor-test
```
GitHub runs them headless on every push (`.github/run_checks.sh`; a check that needs a picture or a window calls
`seen()` instead of `check()`). A new kind of file the game reads itself goes in the filters of every preset in
`export_presets.cfg`, or it's missing from builds (`docs/SHIPPING.md` §4).

`godot` stands for the Godot 4.7 executable, whatever it's called on this machine. Launch any
scene with `-- --autoshot=res://screenshots/x.png --wait=5` to capture it, and `--autoplay` to let
a bot play a mission. The full flag list is in `README.md`.
