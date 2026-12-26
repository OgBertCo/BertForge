# What each engine version brought

The version you're on is in `forge/version.gd` (F3 shows it in the game). How to take in a newer one:
[`docs/UPDATING.md`](docs/UPDATING.md). Every version is a tag here, `engine-1.8.0` and so on.

In `1.8.0`, the last number goes up for fixes, the middle one for something new, and the first one only when
a game has to change something to keep working. **For your game** says what's worth doing after an update.
"New table" means one the engine can read from `game/defs/`; `engine_update -- --add` puts an empty one in
place and names it in the manifest.

## 1.8.0

- **Start a clean game with one command** (`forge/tools/new_game.tscn`): it takes the sample out, puts in a
  small working start (one character, two guns, two enemies, one level), keeps the game away from the
  engine's repository and fills in its name. `docs/FIRST_HOUR.md` goes on from there.
- **Version numbers,** this list, `docs/UPDATING.md`, and `forge/tools/engine_update.tscn`, which says whether
  there's a newer engine and what your game doesn't use yet.
- The templates for generated levels can be the game's own (`TEMPLATES` in a table named `procgen`), and the
  built-in ones only use enemies and props the game has.
- The menu leaves out pages a game has nothing for: Story, Arena, Scenes, the firing range.
- The painter behind `gen_characters.gd` is part of the engine (`FigurePainter`), so a game only keeps its
  own descriptions of people.
- The tests skip, by name, what needs the sample's people, weapons or levels.

**For your game:** if you changed the templates inside `forge/level/procgen.gd`, move them to a table of your own.

## 1.7.0

- Checks on GitHub for every push, and Windows and Linux builds at the press of a button (`.github/`,
  `export_presets.cfg`, `docs/SHIPPING.md`).
- Games go to a repository of their own; `repo_check` makes sure of it.
- Every test runs without a screen.

**For your game:** if you have export presets already, keep yours, and give each the `include_filter` of the
new ones (`game/*.vox, game/*.json, game/*.txt`): without it the levels and models are missing from a build.

## 1.6.0

- Every menu works with a controller, and with the arrow keys and Enter.

**For your game:** a menu you made yourself joins in when it extends `ModalPanel`, or calls
`MenuNav.add(root)` (`docs/ENGINE.md` §13.6).

## 1.5.0

- A settings screen in the main menu and the pause menu, rebinding for every key and controller button, and
  separate music and effects volume.
- Texts can name the key a player really has: `{key:interact}`.

**For your game:** new table `settings`, for settings and actions of your own. Texts that say "press E" are
worth changing to `{key:interact}`.

## 1.4.0

- Long levels: areas, sealed fights, checkpoints, campaigns, and a report on how long a mission is.
- Fixed: locked doors could be pushed through, and terminals ignored their `unlocks` and `dialogue` options.

**For your game:** nothing. `level_report` is worth running on the levels you have.

## 1.3.0

- Enemies take a moment to react before they shoot: about 0.8 s for minions, 0.5 s for mini-bosses, 0.28 s for
  bosses.
- Blood, with a switch in Settings, and icons for abilities.

**For your game:** fights get easier. Set `rank` or `reaction` on an enemy's row to change that. New table
`ability_icons`; without a recipe an ability keeps its letters. `const BLOOD := false` in the manifest leaves
blood out.

## 1.2.0

- Chibi no Americano: characters, props, guns and whole levels drawn in ink and flat colour, made from
  recipes.
- Nothing on a gun covers the crosshair any more.

**For your game:** new tables `bodies` and `sculpts`, only for the drawn style.

## 1.1.0

- Cutscenes: lists of steps, played in the level with its own people.
- Fixed: an NPC's opening line was picked after the talk had moved the quest on.

**For your game:** new table `cutscenes`, and the scene `cutscene_scene`. `START_CUTSCENE` in the manifest
plays one before a new game.

## 1.0.0

The first public version: movement, weapons, abilities, enemies, hazards, missions, story, life-sim, arena,
generated levels and the level editor.
