# BERT-FORGE: notes for coding agents

A Godot 4.7 / GDScript foundation for first- and third-person voxel action games. The engine is
`forge/`; the sample game is `game/`. Engine reference: `docs/ENGINE.md` (code comments cite it as
`BERT-FORGE §N`). Setup and verification steps for agents: the "For AI agents" section of
`README.md`. (`CLAUDE.md` holds the same rules for Claude Code.)

**If the user wants to make their own game from this foundation** (fork it, reskin it, "turn this
into my game"), read `FORK_WITH_CLAUDE.md` and follow it, whichever agent you are: interview first,
record decisions in `GAME_DESIGN.md`, then build in small playable steps.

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
  `FORK_WITH_CLAUDE.md` §4.6). Bigger ones need `areas` (§10.8).
- Settings and actions are rows (`forge/core/settings_table.gd`, `keys.gd`; a game's own in
  `game/defs/settings.gd`, §13.4). Never write a key into a text: `{key:interact}` shows the one the player has.
- A new menu extends `ModalPanel`, or calls `MenuNav.add(root)`, so it works with a controller (§13.6).
- GDScript is statically typed where it can be. `:=` on a Variant (dictionary lookups, `get()`)
  fails to compile: write `var x: float = d["k"]`. Don't wrap a possibly-missing property in
  `bool()`; compare with `== true`.
- After adding a script with a new `class_name`: `godot --headless --path . --import`.
- Make original names, models and text; don't reproduce content from existing games.
- Ask the user before the first commit, before pushing, and before deleting sample content.

## Checks (run before committing; each exits 0 and reports 0 failures)
```
godot --headless --path . res://forge/tools/check_scripts.tscn
godot --headless --path . res://forge/tools/procgen_test.tscn
godot --path . res://forge/tools/hazard_test.tscn
godot --path . res://forge/tools/gameplay_test.tscn
godot --path . res://forge/tools/systems_test.tscn
godot --path . res://forge/tools/cutscene_test.tscn
godot --path . res://forge/tools/americano_test.tscn
godot --path . res://forge/tools/longlevel_test.tscn
godot --path . res://forge/tools/settings_test.tscn
godot --path . res://forge/tools/menu_test.tscn
godot --path . res://game/scenes/level_editor.tscn -- --editor-test
```
`godot` stands for the Godot 4.7 executable, whatever it's called on this machine. Launch any
scene with `-- --autoshot=res://screenshots/x.png --wait=5` to capture it, and `--autoplay` to let
a bot play a mission. The full flag list is in `README.md`.
