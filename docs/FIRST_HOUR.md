# Your first hour

From nothing to a small game of your own: your character, your gun, your enemy, your level. You'll edit text
files and play. Knowing Godot or GDScript helps, but you don't need either.

1. [Make the game](#1-make-the-game)
2. [Play it, and look around](#2-play-it-and-look-around)
3. [How it moves](#3-how-it-moves)
4. [Your character](#4-your-character)
5. [A weapon](#5-a-weapon)
6. [An enemy](#6-an-enemy)
7. [A level](#7-a-level)
8. [Check it and keep it](#8-check-it-and-keep-it)

[When something doesn't work](#when-something-doesnt-work) · [The sample](#the-sample) · [Where to go next](#where-to-go-next)

---

## 1. Make the game

You need [Godot 4.7](https://godotengine.org/download) (the standard build) and [git](https://git-scm.com).
In a terminal, with a folder name of your choice in place of `my-game`:

```
git clone https://github.com/OgBertCo/BertForge.git my-game
cd my-game
godot --headless --path . --import
godot --headless --path . res://forge/tools/new_game.tscn -- --name="Tin Harbour"
```

`godot` stands for the Godot program. If your terminal doesn't know that name, write the whole path to it, or on
Windows give it the name first:

```powershell
Set-Alias godot "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"
```

The last command took out the sample game and put a small clean one in its place. It also made sure that
nothing you do here can end up in the engine's repository. Save this first state:

```
git add -A
git commit -m "Start Tin Harbour"
```

From now on, `git restore .` brings back whatever you had at your last commit.

---

## 2. Play it, and look around

Open the folder in Godot and press **F5**. Under **Missions** there's one: *First Room*. Run, slide (Ctrl while
sprinting), aim while you slide, pick up the shotgun, clear the rooms, step on the exit.

What you just played is all in `game/`:

| | |
|---|---|
| `game/game_manifest.gd` | the title, the camera, how everyone moves, and where everything is |
| `game/defs/` | tables: a weapon, a character or an enemy is a row |
| `game/levels/` | levels: a map drawn in letters, and a `.json` with the mission |
| `game/assets/vox/` | models |
| `game/abilities/` | small scripts, for what a row can't say |

`forge/` is the engine. Leave it alone, and you can take in a newer one whenever you like
([`UPDATING.md`](UPDATING.md)).

---

## 3. How it moves

Movement decides what kind of game it is. In `game/game_manifest.gd`, find `MOVEMENT` and make it slower and
heavier:

```gdscript
const MOVEMENT := {
	"walk": 5.5, "sprint": 7.5, "ads_speed": 3.2, "jump": 5.6, "gravity": 22.0,
	"slide": true, "wall_kick": false, "mantle": true, "kick": true, "hurdle": true, "reflex": false,
}
```

Save, F5, play the same room. No wall kicks, no slow motion, and every corner counts. Try `CAMERA := "tp"` a few
lines up as well. Then put in the numbers you like best; the comments say what each one is.

---

## 4. Your character

Open `game/defs/characters.gd`. The row `hero` is who you play. Change the name, what they're like, and a few
numbers:

```gdscript
		"name": "Rook", "role": "Dock inspector", "style": "realistic", "color": "#ffb03a",
		"body": "hero", "rig": "realistic.rig.json",
		"desc": "Knows every crate in the harbour, and who paid to have it lost.",
		"gauge": 100.0, "hp": 120.0, "armor": 1.0, "speed": 0.95, "melee": 1.3, "kick": 16.0,
```

Now their looks. `game/tools/gen_characters.gd` describes the model; change the colours, the hair and the clothes:

```gdscript
	"hero": {"skin": "#8a5a3c", "eyes": "#2a1c14", "lips": "#6a3a30", "hair": "#4a4a50", "hair_hi": "#6a6a72",
		"hair_style": "bun", "top": "coat", "jacket": "#6a5030", "shirt": "#3a4048", "trim": "#ffb03a",
		"pants": "#2e343e", "pockets": true, "shoes": "#201c1a", "beard": "#5a5a60", "belt": "#3a3020"},
```

and paint it:

```
godot --headless --path . --script res://game/tools/gen_assets.gd
```

F5: the menu shows them on the right. When you want more than this, open `game/assets/vox/characters/hero.vox` in
[MagicaVoxel](https://ephtracy.github.io) and draw. From then on, don't run the painter again: it would paint over
your work.

---

## 5. A weapon

A weapon is a row in `game/defs/weapons.gd`. The guards carry a rifle; here's one for you. Put it under `shotgun`:

```gdscript
	"rifle": {"name": "Dock Rifle", "slot": 3, "type": "hitscan", "ammo": "bullets", "mag": 24,
		"damage": 18.0, "rate": 0.11, "auto": true, "spread": 2.8, "ads_spread": 0.4, "reload": 1.9,
		"range": 100.0, "kick": 0.05, "bloom": 0.5, "sound": "rifle", "model": "rifle",
		"model_origin": Vector3(3, 6, 12), "sight": 18.5, "hip_r": Vector3(0.2, -0.22, -0.44),
		"ads_r": Vector3(0.0, -0.11, -0.34), "ads_fov": 50.0, "reload_style": "mag", "long": true,
		"no_pair": true, "tracer": "#fff0b0"},
```

and at the end of the file, add it to the mouse wheel's order:

```gdscript
const ORDER := ["fists", "pistol", "shotgun", "rifle"]
```

To lie in a level it needs a letter. In `game/defs/level_chars.gd`:

```gdscript
	"7": "pistol", "G": "shotgun", "Q": "rifle",
```

Put a `Q` in the first room: open `game/levels/first_room.txt` in a text editor and change one dot of the row with
the `G`:

```
#....GQ.#..........#,,,,,k,,,#
```

F5, and it's there on the floor. `damage`, `rate` (seconds between shots), `spread` and `kick` are what make a gun
feel the way it does.

---

## 6. An enemy

Also a row, in `game/defs/enemies.gd`. This one uses the guard's model, bigger and in another colour. Put it under
`runner`:

```gdscript
	"foreman": {"name": "Foreman", "group": "Guards", "model": "guard", "rig": "realistic.rig.json",
		"tint": "#ff8070", "scale": 1.2, "hp": 160.0, "speed": 3.4, "weapon": "enemy_rifle", "damage": 8.0,
		"cooldown": 1.4, "burst": 8, "accuracy": 0.4, "range": 30.0, "material": "synthetic", "rank": "miniboss"},
```

and its letter, in `game/defs/level_chars.gd`:

```gdscript
	"e": "guard", "k": "runner", "w": "foreman",
```

You'll meet them in the next step.

---

## 7. A level

A level is a map in letters. Save this as `game/levels/loading_bay.txt`:

```
########################
#......#,,,,,,,,,,,,,,,#
#.S..7.#,,b,,,,,,w,,,,,#
#......D,,,,,==,,,,,,X,#
#..h...#,,,,,,,,,0,,,,,#
#......#,,k,,,,,,,,e,,,#
########,,,,,==,,,,,,,,#
########,,e,,,,,,,,h,,,#
########################
```

Every letter is a square of 3 by 3 metres. `#` wall, `.` floor with a roof, `,` floor under the open sky, `S` where you
start, `X` the exit, `D` a door, `=` low cover, `h` health. The others are yours, from `level_chars.gd`. All the
engine's letters: `docs/ENGINE.md` §10.2.

The mission goes next to it, as `game/levels/loading_bay.json`:

```json
{
  "id": "loading_bay",
  "mode": "mission",
  "name": "Loading Bay",
  "runner": "hero",
  "themes": ["blockout"],
  "auto_lights": true,
  "objectives": [
    {"id": "clear", "type": "exterminate", "text": "Clear the loading bay"},
    {"id": "exit", "type": "reach", "stage": 1, "text": "Get to the gate"}
  ],
  "radio": [
    {"on": "start", "lines": [["Control", "The foreman's in there. He won't have the paperwork."]]},
    {"on": "objective:clear", "lines": [["Control", "Quiet now. The gate's on the east side."]]}
  ],
  "rots": {"0:2:2": 1}
}
```

An objective with `"stage": 1` waits until everything before it is done. `rots` turns things: `"0:2:2": 1` is
storey 0, column 2, row 2 (both counted from 0), facing east.

Last, put it on the Missions page, in `game/defs/quests.gd` under `first_room`:

```gdscript
	"loading_bay": {"name": "Loading Bay", "level": "res://game/levels/loading_bay.txt",
		"desc": "A yard full of crates, and a foreman who doesn't like visitors."},
```

F5 and play it.

**The same without letters:** in the menu, **Create → Level editor → Open**, and pick the file. Paint with the left
mouse button, erase with the right, turn things with Z and X, and press **F5** to play what you see; F5 there brings
you back. **Objectives** holds what's in the `.json`, **Save** writes both files, and **Report** says how long the
mission is. New levels nearly always come out shorter than they look.

**Out of whole rooms:** open **Rooms** at the top of the palette and pick one. It hangs under the mouse in 3D: Z and X turn it,
a click drops it. Press **Q** and drag a rectangle over something you built to copy it (Ctrl+C, Ctrl+V), move it (G) or save it
as a room of your own.

**A lever and a gate:** paint a **Gate** (Terrain, Openings) into a wall and a **Lever** (Gameplay, Switches) next to it. Press **Q**, click
the lever, press **N**, click the gate, Enter. A line between them says it's done; F5 to try it. A moving platform goes the same way: paint
some **Pit** and a **Moving platform** in it, click that with **Q**, press **T** and click where it should go.

---

## 8. Check it and keep it

```
godot --headless --path . --import
godot --headless --path . res://forge/tools/check_scripts.tscn
godot --headless --path . -- --check-build
```

The first must not print any errors. The second has to say `0 failed`, and so does the third, which looks for
every model, level and icon and then starts the menu and a mission. Then:

```
git add -A
git commit -m "Rook, the dock rifle, and the loading bay"
```

To have it on GitHub as well, checked on every push, and built for Windows and Linux:
[`SHIPPING.md`](SHIPPING.md). It starts with a repository of the game's own.

---

## When something doesn't work

- **The game doesn't start, or a table seems empty.** Nearly always a comma or a bracket. Godot's *Output* and
  *Debugger* panels name the file and the line, and so does `check_scripts`.
- **"Expected end of file" or odd indentation errors.** Lines start with tabs, not spaces. Copy the start of the
  line above.
- **An enemy or a weapon isn't in the level.** Is its letter in `level_chars.gd`, in the right one of the three
  tables? The same letter twice, or one the engine uses, is reported in the Output panel.
- **You want back what you had.** `git restore .` undoes everything since the last commit; `git restore <file>`
  just one file.

---

## The sample

The engine's own repository has a bigger game in it, *Test Facility 7*: thirteen weapons, twenty-seven abilities, eight
characters, a hub with a story, an arena, cutscenes, a flooded pump station and a long mission. It's the best place to see how something
is done. Clone the engine a second time, next to your game, and play it there. To read one of its tables from
inside your game:

```
git show engine/main:game/defs/weapons.gd
```

Would you rather start from all of that and change it bit by bit? In a fresh clone, add `--sample` to the
`new_game` command.

---

## Where to go next

- **Decide what the game is,** and write it down in `GAME_DESIGN.md`. With a coding agent, say: *"Read
  FORK_WITH_CLAUDE.md and help me with my game."* It asks the right questions and fills it in.
- **More of everything:** `FORK_WITH_CLAUDE.md` Part 4 has a recipe for each kind of thing: abilities, bosses, companions,
  upgrades, tutorial prompts, ladders and water, props, places, story, shops, cutscenes, sounds,
  other languages.
- **A mission that lasts:** the pacing guide, in the same file, §4.6.
- **How it all works:** `docs/ENGINE.md`.
