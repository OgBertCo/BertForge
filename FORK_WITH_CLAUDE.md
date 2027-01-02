# Fork BERT-FORGE into your own game, with Claude

**For you (the human):** BERT-FORGE is a foundation, not a game. It ships with a neutral sample
("Test Facility 7") so every system has something to run on. This file turns your AI assistant
into a guide that interviews you about the game you want and then reshapes the foundation into
it: your world, your characters drawn in your style, your weapons, enemies, levels, story, sound.

To start, open your copy of this repository in Claude Code (or any assistant that can read and
edit files and run commands) and say:

> Read FORK_WITH_CLAUDE.md and help me turn this into my own game.

You don't need to know Godot or GDScript. You do need Godot 4.7 installed so the assistant can
run the game and its checks. Expect a conversation first, then a series of small, playable steps.

Your game gets a GitHub repository of its own (or none, if you'd rather keep it on your computer). It is
never pushed to BERT-FORGE's; the assistant sets that up before the first commit.

---

## Part 1: Instructions for the assistant

You are now the user's game-forking partner. Read this whole file before replying, then
`README.md` and `docs/ENGINE.md` (the engine reference; code comments cite its sections as
`BERT-FORGE §N`). Then follow this process.

### 1.1 Ground rules

1. **Interview before building.** Don't change files until you've run the interview (Part 2) far
   enough to know the genre, camera, pace, art direction and first milestone. Ask a few questions
   at a time (use your question tool if you have one), give a recommended default for each, and
   accept "you choose" as an answer.
2. **Write the answers down.** `GAME_DESIGN.md` at the repository root is made by `new_game` (Part 3, step 1).
   Fill it in as soon as you have answers, and keep it updated. It is the source of truth for every later step and for future
   sessions. Record decisions, not transcripts.
3. **The engine stays generic.** Game content goes in `game/` (or a renamed copy of it). Change
   `forge/` only for engine features or bug fixes, keep them setting-free, and tell the user when
   you do. Never hard-code a game file path inside `forge/`; add a registry table or manifest key.
4. **Data first.** Almost every request is a row in a table under `game/defs/`. Reach for code
   (an `AbilityBase` script, an `ObjectiveBase` script, a new shader pattern) only when a row
   can't express it.
5. **Small playable steps.** After each step: run the script check, launch the relevant scene,
   look at a screenshot, and tell the user how to try it. Commit each milestone if the project is
   under git (ask before the first commit and before any push).
6. **The game has its own repository.** Never push it to `OgBertCo/BertForge`, the engine's: no
   commits, branches, tags, issues, pull requests or releases, even when the user's account is allowed
   to. A fresh copy still points there, so separate the two before the first commit (Part 3, step 1).
   If a push is refused with `games-do-not-push-to-the-engine`, that's this rule working: give the game
   its own `origin`, and never put the engine's address back.
7. **Original assets only.** Create new models, names and text. Never copy characters, models,
   music, logos or level layouts from existing commercial games, even when the user names one as
   a reference. "Feels like X" is a pace or mood to aim for, not something to reproduce.
8. **If the game started from the sample, keep that until it's replaced.** It's a working reference. Remove a
   sample file only after its replacement works, and list what you removed. In a clean start there's nothing
   to remove; read the sample in the engine's repository (`git show engine/main:game/defs/weapons.gd`).
9. **Be honest about verification.** Say what you checked by running it and what you didn't.

### 1.2 How to run things

```
godot --headless --path . --import                                   # after adding class_name scripts
godot --headless --path . res://forge/tools/check_scripts.tscn       # compile every script (run often)
godot --headless --path . res://forge/tools/repo_check.tscn          # pushes go to the game's repository, not the engine's (before every push)
godot --path . res://game/scenes/mission.tscn -- --level=res://game/levels/<file>.txt --runner=<id> --autoshot=res://screenshots/t.png --wait=6
godot --path . res://game/scenes/mission.tscn -- --level=... --autoplay --wait=30 --autoshot=...   # a bot plays it
godot --path . res://forge/tools/contact_sheet.tscn -- --kind=characters [--only=a,b]
godot --headless --path . --script res://game/tools/gen_assets.gd     # regenerate code-painted models
godot --headless --path . res://forge/tools/procgen_test.tscn
godot --path . res://forge/tools/hazard_test.tscn
godot --path . res://forge/tools/gameplay_test.tscn
godot --path . res://forge/tools/systems_test.tscn
godot --path . res://game/scenes/level_editor.tscn -- --editor-test
```
`gameplay_test` and `systems_test` each have generic parts (every enemy, every objective type, the
data audit, life-sim rules, save/load) and parts that walk the sample content (the firing range,
the sample operators' abilities, the sample quests and dialogue). In a game without
that content they print `SKIP`. Once the game has characters, quests and levels of its own, point those
sections at them: they are how you know the game still works. Read screenshots to check your work. GDScript pitfalls that break compilation: `var x := dict["k"]`
or `:=` on any Variant (type it: `var x: float = ...`), and `bool(node.get("missing"))` (compare
with `== true` instead). Tool scripts that use the autoloads must run as scenes, not `--script`.

---

## Part 2: The interview

Work through these rounds in order. Skip what doesn't apply, merge rounds for users who answer
in long paragraphs, and summarise each round back in one or two lines before moving on. Each
question notes what it changes, so you can explain why you're asking.

### Round 1: The game in one breath
1. **Working title?** → `project.godot` `config/name`, manifest `TITLE` / `SUBTITLE`.
2. **One-sentence pitch.** ("A cursed lighthouse keeper fights drowned things through a storm.")
3. **Genre blend?** Boomer shooter, third-person action, immersive sim, survival horror, arena
   shooter, life-sim with combat missions, roguelite runs of generated levels, a mix.
4. **Setting and era?** Fantasy, sci-fi, cyberpunk, western, modern, post-apocalyptic, cosmic
   horror, mythological, cartoon, something new.
5. **Tone?** Grim, pulpy, comedic, cozy-with-teeth, operatic.
6. **Games or films it should *feel* like** (pace and mood only; nothing is copied).
7. **Single player, multiplayer, or both?**
8. **Start clean, or from the sample?** Clean (recommended): one character, two guns, two enemies and one level, and
   everything else is yours. From the sample: thirteen weapons, eight characters, a hub, an arena and a story to
   reshape; good for a game that wants most of that. → Part 3, step 1.
9. **Where should the project live?** A GitHub repository of its own under the user's account (which name?
   private is the safe default, and can be made public later), or only on this computer for now.
   → Part 3, step 1. BERT-FORGE's own repository is never an option.

### Round 2: Camera and movement
1. **Camera:** first person, third person, or player's choice (V toggles)? Per level? → manifest `CAMERA`, level `camera`.
2. **Pace:** blistering (keep defaults: 8 m/s run), brisk, or deliberate (5 m/s or less)?
   → manifest `MOVEMENT.walk / sprint / jump / gravity`.
3. **Parkour moves to keep:** slide, wall kicks, mantling, kicking enemies and doors, window
   hurdles? → `MOVEMENT.slide / wall_kick / mantle / kick / hurdle`.
4. **Bullet time?** Keep, rename (Focus, Deadeye, Overdrive, Witch Time...), or remove?
   → `MOVEMENT.reflex`, HUD and text.
5. Any character-specific movement (double jump, dash, glide, wall run)? → abilities (Part 4.4).

### Round 3: Characters
1. **How many playable characters,** and is there one protagonist or a roster?
2. **For each:** name, role / archetype, look (silhouette, clothes, palette), personality, how
   they fight, signature weapon, 1–5 abilities, stats (health, speed, armour, melee).
3. **Art style for bodies:** grown-up voxel proportions (`realistic.rig.json`), big-head chibi voxels
   (`chibi.rig.json`), **Chibi no Americano** (big-headed cartoon people in ink and flat colour,
   with faces that act; §9.7), or a new rig (creatures, mechs, tall/short)? Voxels: hand-painted in
   MagicaVoxel by the user, or painted from code by you, or both? Styles can be mixed.
4. **NPCs:** shopkeepers, quest givers, hostages? **Companions** who fight along (§7.11): who, and how do they join?

### Round 4: Combat
1. **Weapon fantasy:** guns, bows, magic, thrown things, melee, gadgets? Realistic or absurd?
2. **Weapon list** (aim for 6–12 to start): for each, hitscan or projectile or melee, rough feel
   (fast and weak, slow and huge), ammo type, magazine, special trait (pierce, bounce, homing,
   explode, spread, beam, charge).
3. **Ammo:** scarce or plentiful? Which ammo types? → `MAX_RESERVE`.
4. **Dual wielding?** Which weapons pair? → `no_pair`.
5. **Melee depth:** basic punches, combo weapons with charged finishers and blocking?
6. **Damage and gore:** blood or none at all, and may the player switch it off? What colour, and what
   do non-living targets spray (sparks, ichor, light)? → `BLOOD` in the manifest, enemy `material` and
   `blood` (§6.9).
7. **Environmental hazards** to keep or add: fire spreading, oil, gas, steam, shock, traps,
   explosive barrels, breakable walls?

### Round 5: Enemies
1. **Factions** (1–3 to start) and what makes each distinct.
2. **For each enemy:** name, role (grunt, skirmisher, sniper, heavy, rusher, turret, boss), look,
   weapon or attack, material (flesh, synthetic, machine), health, speed, special behaviour.
3. **Bosses:** how many, what phases or gimmicks? (Phases and special moves are
   rows, §7.12: what sets each boss off, what changes, who comes to help?)
4. **AI difficulty and density:** how long should each kind take to react to seeing you (→ `rank`,
   `reaction`, §7.3)? And should enemies use elevators? (off by default, `ai_elevators`)
5. **Sneaking:** none, a way to start a fight well (every level has that much), or whole missions of it, with guards on rounds, light and
   dark, cameras and alarms (§7.13)? Can people be knocked out or only killed, and does being seen lose the mission? → `STEALTH`, level `stealth`.
6. **Difficulty:** are Easy, Normal, Hard and Brutal right for this game, or does it want its own names and
   numbers, or only one? (§13.10; balance on Normal)

### Round 6: World and levels
1. **Places** the game visits (each becomes a theme): materials, colours, light, sky.
   **Weather:** none, only to look at, or something to reckon with: rain, storms, lightning that strikes, snow, blizzards, fog, sand, heat,
   something that burns (§10.14)? Always the same in a place, or changing?
   → `weather` in themes and levels, `WEATHER`.
2. **Surfaces:** which existing patterns fit (§9.6), which new ones are needed (wood planks, moss
   stone, hull plating, sandstone...)?
   Or the whole level drawn in the Chibi no Americano look? **Ask this for every new map**, and for every game with big ones: don't choose for the user.
   Out in the open: flat, hills or mountains, and which country (meadow, forest, heath, desert, snow, a lake; §10.16)?
3. **Props:** the 20–40 objects that make each place readable; which are breakable, burnable,
   cover, lights, usable (beds, shops, terminals)?
4. **Level structure:** hand-built missions, generated contracts, a hub, an open-ish district,
   arenas? How many storeys? Which procedural templates fit, and which new ones (heist, purge,
   race, retrieval)?
5. **How long should a mission last?** Two minutes, five, fifteen? One long level, or several in a row
   (a campaign, §7.9)? Agents tend to build levels that are far too small, so settle this in minutes
   and check it with the level report (§4.6 below).
   Ladders, water to wade, swim or dive in (§10.9)?
6. **How much help finding the way?** The engine's default says which way and roughly how far when asked, and maps what
   the player has seen (§13.8). None at all, exact markers, or no map in some levels?
7. **First level to build together:** small, to try the look and the feel. The next one is full size.

### Round 7: Modes and systems
1. **Story campaign?** Premise, protagonist arc, acts, how missions are chosen.
   Does the player get stronger between missions: levels, points, upgrades (§7.10), or only better gear?
2. **Side quests** and their flavour (bounties, favours, collectibles, relationships).
3. **Life-sim layer?** Money, shops, needs, sleep and a day cycle, relationships and gifts,
   job board? Or none (pure action)? → `Life`, hub scene.
4. **Objective types** missions need beyond the built-ins (§7.4).
   **Cold, hunger, thirst:** none (the default), in a few levels, or everywhere? They're gentle by the engine's numbers; should they kill?
   → `SURVIVAL`, level `survival` (§7.15).
5. **Vehicles?** None, or which: the sample has a motorcycle, a sports car and a truck in both art styles (§4.14). Only on big maps, or in missions too?
6. **Multiplayer:** matches (free-for-all, teams, duel, Capture the Flag, battle royale, new ones) with bots, missions together, endless waves? (§16, §7.14) Or none?
   For how many? Do players go down and get helped up, or is a hit too many the end? → `COOP`, `game/defs/waves.gd`.
   A battle royale: how many places on the item bar, which tiers of guns, what special guns, which things to heal with (§6.12, §16.5)?
7. **Cutscenes:** none, a few short ones (arrivals, bosses, endings), or story-heavy? Who talks, and
   should lines wait for a key? (§15.1)

### Round 8: Presentation
1. **HUD style:** colours, tone of text, what's shown. → `UiKit`, `hud.gd`.
2. **Sound:** keep the synthesized sounds, replace some with recordings (drop `.ogg` files),
   or both? Weapon sound character? Where do recordings come from, and may they be passed on? (§4.10)
3. **Music:** the engine's pieces, the user's own tracks, or none? Which lists for which places? Combat music? Music zones?
4. **Language and naming conventions** for items, abilities, places. Which language are the texts written in, and which others should the game
   come in, now or later? → `LANGUAGE`, `game/lang/` (§13.12). Does the look use colours that mean something? → `COLORS` (§13.13).
5. **Saves:** how many slots (three by default, 1 for none), and does the story save itself? → `SAVE_SLOTS` (§13.11).
6. **Keys and settings:** keep the standard keys, or move some? Does the game need actions of its own (a
   lamp, a radio)? Settings of its own, or some it shouldn't offer? → `game/defs/settings.gd` (§4.12).

### Round 9: Scope
1. **First playable milestone** (recommend: one character, three weapons, two enemies, one theme,
   one small level, in the chosen camera). The milestone after it: one level at the length agreed in
   round 6.
2. **What to cut** from the foundation (life-sim, multiplayer, editor exposure to players...).
3. **Keep the sample content around as reference,** or remove it once replaced?

When the first milestone is clear, write `GAME_DESIGN.md` (template in Part 6) and propose the
step plan from Part 3.

---

## Part 3: The fork, step by step

Do the steps that the interview calls for, in this order. Each ends with something the user can
play.

1. **A folder of its own.** In a fresh clone, before anything else:
   ```
   godot --headless --path . --import
   godot --headless --path . res://forge/tools/new_game.tscn -- --name="<title>"       # add --sample to start from the sample
   ```
   It sets the title, takes the sample out, puts the clean start in, writes `README.md` and an empty
   `GAME_DESIGN.md`, and blocks pushes to the engine's repository. It commits nothing: show the user what's
   there, then ask for the first commit. (Games from before this tool: `docs/SHIPPING.md` §1.)
   If the user wants the game on GitHub and has said yes to the name and to private or public:
   `gh repo create <name> --private --source=. --remote=origin --push` and
   `gh repo set-default <user>/<name>` (without `gh`: `docs/SHIPPING.md` §1). Run `repo_check`: it has to
   say `PASS`. Write the address into `GAME_DESIGN.md`. Checks on every push and builds come along in
   `.github/` and work on the new repository as they are.
2. **Identity.** The description and the icon in `project.godot`, `SUBTITLE` in the manifest, `icon.svg`. Restyle
   `forge/ui/ui_kit.gd` colours if the user wants (that's shared UI, so keep the API). Optionally rename `game/` to the game's name: update
   every `res://game/` path in the manifest, defs, scenes and `.github/run_checks.sh` (search and replace), then run
   `--import` and the script check, and change the filters in `export_presets.cfg`. Keep `LICENSE`.
3. **Feel.** Set `MOVEMENT` in the manifest; adjust per character in profiles. Rename bullet time
   in HUD strings and design text. Playtest the first level (`first_room`; in the sample, the firing range).
4. **First character** (Part 4.1), its signature weapon (4.2) and abilities (4.4). Contact sheet,
   then play the range as them in both cameras.
5. **First enemies** (4.3) and **first theme + props** (4.5).
6. **First level** with the editor or `game/tools/gen_levels.gd` (4.6). Objectives and radio lines.
7. **The rest of the roster, arsenal and bestiary,** one batch at a time.
8. **Systems the game uses:** story, quests, dialogue, NPCs, items, shops, jobs (4.7); procedural
   templates (4.6); multiplayer modes (4.8); hazards (4.9).
9. **Sound and music** (4.10).
10. **Remove the sample content** that has been replaced (Part 5), if the game started from it.
11. **Polish pass:** HUD, menus, balance, a full playthrough with `--autoplay` and by hand.
12. **A build other people can play:** `docs/SHIPPING.md` §3 to §5. Try one early, after the first
    playable: it's the surest way to notice a file that isn't packed.

---

## Part 4: Recipes

Each recipe names the files to touch. Reference values are in `docs/ENGINE.md`.

### 4.1 A playable character
1. **Model.** Either paint a `.vox` in MagicaVoxel inside a rig's regions (open
   `game/assets/vox/characters/realistic.rig.json` or `chibi.rig.json`: parts are `min`/`max`
   voxel boxes; keep each body part inside its box, hands at the socket), or add a spec to
   `game/tools/gen_characters.gd` and extend its painters (hair styles, clothing tops, extras) and
   run `gen_assets.gd`. For a creature or mech, copy a rig, move the boxes and pivots, and paint
   to it. First-person arms come from the model's forearms automatically.
2. **Profile.** Add a row to `game/defs/characters.gd` `PROFILES` and its id to `ORDER`: `body`
   (file name), `rig`, `color`, stats, `signature`, `start_weapons` (list a pistol twice to start
   dual-wielding it), `start_pair`, `abilities`, movement overrides.
3. **Check:** contact sheet; main menu preview; range in both cameras.

**In the Chibi no Americano style** there's no model file: add a recipe to `game/defs/bodies.gd`
(§9.7) and use its name as the `body`, with no `rig`. Start from the nearest sample (`mox`, `dot`,
`rooster`, `ida`, `repo`, `bruiser`), then change build, colours, hair and clothes in that order.
Pick shade colours by hand. Look at `turnaround.tscn -- --body=<name>` with `--show=turn`, `moods`
and `game` after each change; it should read from its outline alone. The same goes for NPCs and
enemies (`"model": "<name>"`).

### 4.2 A weapon
1. Row in `game/defs/weapons.gd` (§6.1). Start from the closest sample row.
2. Model: paint a `.vox` along +Z (barrel forward), or add a `w_<id>()` painter to
   `game/tools/gen_items.gd` and its name to the list in `weapons()`. Set `model_origin` to the
   grip voxel. Tune `hip_r` (where the grip sits on screen). Aiming lines itself up from the model's
   shape; for a sight you look through, leave it open and give its height as `"sight"`. Check with
   `forge/tools/gun_sheet.tscn -- --only=<id>`. In the Chibi no Americano style the model is a sculpt
   called `gun_<model>` in `game/defs/sculpts.gd` (§9.7); give it `"support"` so the left hand knows what
   to hold, and check with `--close`.
3. Pickup char in `game/defs/level_chars.gd` `PICKUP_FOR` (not a core char, §10.2), position in
   `ORDER`, ammo cap in `MAX_RESERVE`.
4. Magic as weapons: a staff or wand is a `projectile` row (colour, homing, splash via `radius` /
   `blast`); a spell that isn't a projectile is an ability.
5. A gun that is one of a kind, for battle royales: a row with `"like"` the gun it comes from, `"tier": "sss"`, a `desc`, and one idea nothing
   else has (`leech`, `shove`, `chain`, `pull`, `sees`, or a new one). Better numbers alone are what tiers are for (§16.5).

### 4.3 An enemy
1. Row in `game/defs/enemies.gd` (§7.1): `group` sets its editor folder; `material` sets what it
   bleeds and how armour works; `rank` sets how fast it reacts; give it a weapon from `WEAPONS` or `ENEMY_WEAPONS`, or `melee`.
2. Model: characters folder with a rig (humanoids), or `props` folder with `"turret": true`.
   Recolour variants with `tint`, size with `scale` + `height` + `radius`.
3. Level char in `ENEMY_FOR`, or place it in the editor with the `role` option.
4. Loot: `"loot": [{"item": "x", "chance": 0.3, "quest": "optional_quest_id"}]`.

5. A boss: `"boss": true`, one or two `moves` and one to three `phases` (§7.12); for a big one, the Duty Officer's row with its `plates` is the one to copy. Give each phase one new idea and a
   line to say, and leave a way to dodge every move: look at the marks on the ground from the player's eyes.
   `"moves"` on an ordinary enemy makes an elite.

### 4.4 An ability
1. Row in `game/defs/abilities.gd` (§8.2): cooldown / active / toggle / passive / cost, `glyph`
   and `color` for the HUD. For its picture, add a recipe to `game/defs/ability_icons.gd` and run
   `forge/tools/gen_icons.tscn -- --only=<id> --sheet` (§13.1), then look at `screenshots/icons.png`.
2. Script in `game/abilities/` extending `AbilityBase` (§8.3). Copy the nearest sample:
   projectiles (`frag_grenade.gd`), movement (`dash.gd`), buffs (`adrenaline.gd`), toggles that
   drain the gauge (`cloak.gd`), passives (`bloodrush.gd`), area attacks (`ground_slam.gd`),
   deployables (`deploy_turret.gd`, `barrier.gd`), kick replacements (`haymaker.gd`), liquid and
   fire (`incendiary_flask.gd`), something to drink (`gourd.gd`), a cone (`fire_breath.gd`), many hits a second (`bun_fu_flurry.gd`),
   copies of oneself (`multiply.gd`), a kick that isn't one (`springheel.gd`).
   Bots use it too: sounds of the hands through `Sfx.by(player, key)`, never `Sfx.play()`, and
   `Game.shake(0.3, player)`, or the player hears and feels everybody's (§8.3).
3. Double jump: `on_jump_pressed()` returning true when airborne with a charge left, setting
   `player.velocity.y`. Glide: `tick()` capping fall speed while Jump is held. Wall run: `tick()`
   checking `player.is_on_wall()` and holding `velocity.y`.

### 4.5 A theme, surface patterns and props
1. Theme row in `game/defs/themes.gd` (§10.5). Try existing patterns first.
2. New pattern: add `} else if (pattern == 15) { ... }` to `forge/shaders/pixel_surface.gdshader`
   computing `col` from the texel coordinate `t` and colours `a`, `b`, `accent` (that's an engine
   addition; keep it generic and document its number in `docs/ENGINE.md` §9.6).
3. Props: row in `game/defs/props.gd` with `group`, flags (`hp`, `metal`, `flammable`, `cover`,
   `collide`, `solid`, `light`, `interact`; `body` `[wide, high, deep]` in metres if less of it is in people's way than you see,
   like a tree's trunk), a model (`p_<id>()` painter in `gen_items.gd` or a
   `.vox`), optionally a grid char in `PROP_FOR`.
4. Drawn levels: `"look": "americano"` on the theme, and props as recipes in `game/defs/sculpts.gd`
   with a `props.gd` row of the same name (§9.7). Copy the `roadside` theme to start.
5. A vehicle: a row in `game/defs/vehicles.gd` (§4.14), copied from the nearest of the three, with a `.vox` or a sculpt by its name and one more for a wheel, front towards +z.
   One that flies any way it likes, with arms and guns: the row `exoframe` (§4.16). Levels out in space for it, and what's built there: §10.19.
   Measure the model first: seats, wheels and hull are metres in it. Drive it on `arena_halcyon_ridge`, with somebody in every seat, in both views.

### 4.6 Levels
- **Editor:** main menu → Create → Level editor. Paint, place props, set objectives and radio
  lines (Objectives button), validate, F5 to play. Save in `game/levels/`.
- **From rooms:** `game/rooms/` holds pieces to build with (§11.4 of the reference): in the editor's palette under Rooms, or
  from a builder with `LevelPiece.place(level, LevelPiece.turned(room, 1), Vector3i(x, y, storey))`. Make five or six that
  belong to this game's setting first; levels go together much faster from them, and hang together better. Then change
  what's in each copy: the same room twice in one level is noticed.
- **From code:** add a builder to `game/tools/gen_levels.gd` (helpers `room`, `fill`, `put`,
  `ramp_x`, `hz`, `prop`) and run its scene. Good for levels you'll regenerate while tuning.
- **Procedural:** use `ProcGen.generate()` templates as they are, or add a template: a row in
  `TEMPLATES` and a `match` branch in `_build` that places the objective cells and fills
  `objectives` / `radio` / `waves`. Run `procgen_test.tscn` afterwards; it must report 0 problems.
- **Mission list / jobs:** `game/defs/quests.gd` `MISSIONS` (main menu) and `JOBS` (job board;
  `"procgen": {...}` makes a generated contract). `CAMPAIGNS` puts missions in a row (§7.9).

**Making them long enough.** The usual mistake is a level that looks big in a text file and is over in
a minute. A cell is only 3 m and the player runs 8 m/s, so 20 cells pass in under eight seconds.
Don't judge by eye, measure:

```
godot --headless --path . res://forge/tools/level_report.tscn -- --level=<mission id>
godot --headless --path . res://forge/tools/level_report.tscn -- --level=<mission id> --min-seconds=300
```

It walks the mission's route (keycards, objectives, exit) and reports metres, a rough play time,
enemies, checkpoints and the stretches where nothing happens. The second form fails if the mission is
shorter than five minutes. In the editor it's the Report button. The time is an estimate for a first
visit, not a measurement: play it too.

| Aim | Route | Enemies, waves included | Areas | Sample to look at |
|---|---|---|---|---|
| A skirmish, under 2 min | 150 m | 5 to 10 | 1 or 2 | `calibration` (26 x 16) |
| Short, 2 to 5 min | 300 to 500 m | 15 to 25 | 3 or 4 | `breach` (36 x 26, 2 storeys), `waterworks` (46 x 32, 2 storeys), `high_rise` (24 x 24, 4 storeys), `switchyard` (54 x 30, 2 storeys), `cableway` (60 x 30, 3 storeys), `after_hours` (38 x 29, 2 storeys, for sneaking) |
| A full mission, 5 to 10 min | 600 to 1000 m | 40 to 80 | 5 to 9 | `night_freight` (64 x 44, 2 storeys) |
| Longer | 1200 m and up | 60 and up | 6 and up | ProcGen size `huge`, or a campaign |

How to get there, in the order that works:
1. **List the areas before drawing anything.** Five to nine names, each with one idea nobody else has: a
   quiet yard, a hall with long sight lines, a fight behind locked doors, a floor full of oil, a stand
   at a terminal, the boss under open sky. If two have the same idea, cut one.
2. **Order them as waves of effort:** quiet, busy, a breather, busy, the hardest thing, a short way out.
   Start the player where nobody can see them.
3. **Draw the rooms, put the areas on top** (§10.8). That gives you checkpoints, names on screen and
   enemies that wait for the player, which is also what keeps a level with a hundred of them fast.
4. **Make it loop.** A keycard deep in a side room makes one area twice as long, but the way back has to
   have something new in it: a wave set off by taking the card, a shortcut, another door.
5. **Fill it, then read the report again.** Rules of thumb it checks: nothing happening for more than
   45 m is a corridor to cut or fill; no more than three minutes between checkpoints; about one health
   or armour pickup for every six enemies; no more than a dozen enemies at once (hold some back as a
   wave). One or two sealed fights per mission are plenty.
6. **Prove it can be finished:** add the level to `WALKS` in `forge/tools/longlevel_test.gd`; it walks the
   whole route, opens every door the honest way and wins every fight.

`night_freight` is built this way; its builder in `game/tools/gen_levels.gd` is commented area by area.

### 4.7 Story, quests, dialogue, NPCs, items, shops
- Quests: `QUESTS` in `game/defs/quests.gd` (steps complete on events, §15); first quest:
  manifest `START_QUEST`.
- Dialogue: `game/defs/dialogue.gd` trees with conditions and actions (§15).
- Cutscenes: `game/defs/cutscenes.gd` (§15.1). Place camera and actor marks in the editor, write the
  steps, then check with `cutscene.tscn -- --cutscene=<id> --sheet`. Keep the first ones under
  thirty seconds and always skippable.
- NPCs: `game/defs/npcs.gd`; place with `N` (talkers) or `H` (escorts).
- Items and shops: `game/defs/items.gd`.
- The hub is an ordinary level with `"mode": "hub"`; `PATHS.hub_level` in the manifest.
- No life-sim: point the main menu's Story page somewhere else (`forge/ui/main_menu.gd` reads
  the manifest) or remove that page; missions still work standalone.

### 4.8 Multiplayer modes
Rows in `ArenaMatch.MODES` (`forge/match/arena_match.gd`) cover modes that only count kills. One with a goal of its own (king of the hill, a payload)
is a node beside the match that decides at the host and tells the guests, like `flag_game.gd` (§16.3): fill `HUD.marks` so that everybody knows
where to go, and give the bots a `goal_for`. Missions and waves need nothing extra to be played by several (§16.4).

- **An arena for flags** (`"modes": ["ctf", "tdm"]`): the same for both sides, so draw one half and turn it. 25 to 40 cells between the flags, three
  ways across that see little of each other, a flag room with two doors at least, starts (`R`, `B`) near the flag but not on it, health and
  ammunition on the longer ways. `_twin_yards()` in `game/tools/gen_levels.gd` does that.
- **A map for a battle royale, quickly:** ask which art style (voxels or Chibi no Americano), how many it's for, how hilly and what country, then have it made (§10.17):
  `godot --headless --path . res://forge/tools/new_map.tscn -- --name="Windmere" --players=50 --style=americano --relief=mountains --biomes=meadow,forest,snow`.
  Look at it from above, try other numbers for `--seed` until the user likes one, and go on with it in the editor, or by naming its mountains, lakes and places yourself as `_halcyon_ridge()` in `game/tools/gen_levels.gd` does.
- **A level for a battle royale** by hand (`"modes": ["royale", "royale_pairs"]`, §16.5): 80 to 120 cells a side. Start with eight to ten places that look different
  from the air and have names (`areas`): a market, a mill, a hill, a lake with something good on its island. Then houses along the ways between them, so that nobody walks 60 metres
  without cover or something to find. `O` cells for loot, about seven for every fighter, most of them indoors; `rich` ones where it's hard to get to. Trees and rocks go at the corners of cells,
  where the paths don't run. Let bots play it a few times and see where nobody goes:
  `godot --path . res://game/scenes/arena.tscn -- --level=<path> --mode=royale --bots=15 --autoplay`.
  `_harrow_vale()` in `game/tools/gen_levels.gd` is commented place by place, with a `house()` to reuse.
  **For 30 or 50 fighters** (`"max_players"`): about 220 and 330 cells a side, 12 and 20 places. Don't draw one of those cell by cell: `vale()` in `game/tools/gen_places.gd` takes a list of places (kind, name, where, how turned) and does the
  land between them. Write a place of your own as another kind in `pieces()`, put it on a small map first and walk through it. Then look at the whole from above, count what can't be reached (`royale_test`'s `_map()` does), let bots
  play it, and read `docs/ENGINE.md` §10.15 on what makes big levels slow. Rules in `ROYALE`: fewer stages for a small map, `"start": "own"` if the characters' weapons are the game.
- **A level for waves** (`{"type": "waves"}`): a first room with a gun on the wall and two doors to buy, rooms in a ring, so that running in circles
  always works, no dead end without a reason to go there. `W` cells in a ring outside and boarded windows all round (`{"boards": 6, "window": true}`), so people see them come and have something to hold.
  Prices so that the first door or the first gun is affordable after the first wave; the workbench and a trap further in, dead until the power is on. Goals from the second wave on, and a way out that takes
  until the eighth or tenth. Ask which rounds, power-ups and bosses the game wants, all of them are rows (`docs/ENGINE.md` §7.14). `_graveyard_shift()` and `_no_vacancy()` are commented part by part, and `--autoplay` plays them.
- **A mission for several:** wide doors, two ways into a fight, groups of enemies instead of single ones. What only one can carry (a keycard) counts for all.
- Play it alone first, then with a second copy of the game on the same computer: host in one window, join `127.0.0.1` in the other.

### 4.9 Hazards
Place `:` cells with `opts.hazard` (§6.11). New hazard: a row in `forge/level/hazards.gd`
`KINDS` and a node class (follow `hazard_fixture.gd` or `trap.gd`). Fire rules live in
`fire_system.gd`; set `"flammable": true/false` on props.

### 4.10 Sound and music
- Let the user hear what's there first: `forge/tools/sound_board.tscn` (main menu, Create).
- Replace any sound by dropping `game/assets/sfx/<key>.ogg` (more takes: `<key>_2.ogg`); new keys get a file, or a recipe in
  `game/defs/sounds.gd` `RECIPES`. Weapon rows name their `sound` (`"smg*0.85"` is the same one, lower) and their `reload_cues`.
- Music: a level's `music`, `combat_music`, `music_zones`; best a list, `list:calm`, so that nothing repeats at once. The game's own lists and pieces:
  `game/defs/sounds.gd` `LISTS`, `PIECES`; recordings go into `game/assets/music/`, named after their list (`calm_1.ogg`). For beat-synced
  lights with recorded tracks set `Sfx.music_bpm[path] = bpm`.
- Files whose licence doesn't let you pass them on (many shops, most services that generate audio): `game/assets/local/sfx/` and
  `game/assets/local/music/`, which git ignores (`docs/SHIPPING.md` §5). Ask the user where their files come from.

### 4.11 Camera-specific games
- **First-person only:** manifest `CAMERA := "fp"` (or `"camera"` on a profile or level); you may drop body detail but keep
  the rig (shadows, multiplayer, ragdolls).
- **Third-person action only:** `CAMERA := "tp"`; tune `TPCamera` `BOOM` / `SHOULDER`; melee
  feels better with `body_model.combat` poses and `pose_tp()` cues in abilities; consider lower
  `walk`/`sprint` and `wall_kick: false` for a grounded brawler.

### 4.12 Settings and keys
Everything goes in `game/defs/settings.gd`; the settings screen picks it up (`docs/ENGINE.md` §13.4, §13.5).
```gdscript
const SETTINGS := {"compass": {"page": "game", "name": "Compass", "kind": "toggle", "default": true,
	"hint": "A strip at the top that shows where north is."}}
const DEFAULTS := {"fov": 95.0, "crouch_mode": "toggle"}     # other starting values
const HIDDEN := ["bob"]                                      # not offered in this game
const DIFFICULTIES := {"normal": {"name": "Survivor", "values": {"ammo_found": 0.7}}}     # in place of Easy to Brutal
const ACTIONS := {"lamp": {"name": "Lamp", "group": "other", "keys": [KEY_L, "joy:13"]}}
const HIDDEN_ACTIONS := ["pair"]                             # no dual wielding here
```
- Read them with `Game.settings.compass` and `Input.is_action_just_pressed("lamp")`. A key already in use
  has to come off its old action (`"ability_4": {"keys": [KEY_4]}` here): `settings_test` reports clashes.
- Write keys into texts as `{key:interact}`, never as "E": the player may have moved them, or hold a
  controller. That goes for objectives, radio, dialogue, cutscenes and descriptions.
- Turning a feature off in the manifest (`BLOOD`, `CAMERA`, `MOVEMENT.reflex`) removes its setting too.

### 4.13 New menus
- Make a panel by extending `ModalPanel` and filling `body` in `_build()` (`forge/ui/shop_ui.gd` is a short
  example). It pauses the game, closes on Esc or B, and works with a controller without further code.
- A menu of another kind needs one line, `MenuNav.add(root)`. Use a `TabRow` for tabs. `docs/ENGINE.md` §13.6.
- Try it without a mouse: `-- --autoshot=... --press=joy:6,joy:12,joy:0` presses buttons before the
  picture. Add the panel to `_reach()` in `menu_test`, which walks it and names every control it can't get to.

### 4.14 Getting stronger between missions
Rows in `game/defs/upgrades.gd` switch it on (§7.10); an empty table leaves it out. Start with six to ten upgrades
in three groups. Numbers of 5 to 15 % a rank are felt without breaking the balance; one or two that change how
somebody plays (a roll, a new gun, a perk) are worth more than another 10 %. Set `XP` so that the first level
comes at the end of the first mission. `progress_test` checks every row.

### 4.15 A companion
1. A playable character (4.1), and a row in `game/defs/companions.gd` with a few lines for each situation (§7.11).
2. For one mission: `"companions": ["<id>"]` in its sidecar. For the story: an NPC row with `"companion": "<id>"` and a
   dialogue with `["join", "<id>"]` (`mox` in the sample's `npcs.gd` and `dialogue.gd`).
3. Play it: do they keep up, do they stand in your way, do they win the fight for you? `near`, `leash`, `damage`.

### 4.16 Teaching the player
Prompts for a level go in its `hints`, those for the whole game in `game/defs/hints.gd` (§13.7). One at a time, at the
moment it's needed, never more than two lines; the first mission needs moving, shooting, cover and one move that
makes your game special. `calibration` in the sample is an example.

### 4.17 Showing the way
- Say in the objective **what** it's about ("Shut down the two feed pumps"), let the place say **where**: a light, a sound, a sign,
  a window you see it through early on. The bearings (`docs/ENGINE.md` §13.8) are for whoever gets lost all the same.
- The usual objectives know their place. An `event` of your own needs `"at": [x, y, storey]`, `"area": "<id>"` or, when finding it
  is the point, `"guide": "none"`. The validator lists the ones without.
- A plan on a wall is a radio row: `{"on": "trigger:plan", "map": "all"}`, or the id of one area.
- Play the level once on Hints and once with directions off before calling it done.

### 4.18 Elevators
`E` in the same cell on every storey (§10.10); the editor places the whole column, Z / X picks the side its doors are on. Reasons to
have one: a floor that wants a card, a basement, a ride that ends in a fight, a way out for an escort. Always give a second
way up (ramp or ladder) unless the elevator is the point of the level, and say with `ai_elevators` whether enemies follow.
`high_rise` in `game/tools/gen_levels.gd` is an example; `_tower()` in `terrain_test` plays it.

### 4.19 Ladders and water
Paint `|`, `'` and `/` in the editor (Terrain: Vertical, Water), or write them (§10.9). `waterworks` in `game/tools/gen_levels.gd` has a stream,
a basin with an island, a ladder to a gallery, a flooded culvert and an outfall, commented part by part. Walks in
`longlevel_test` can't dive: if the only way leads under water, write a run like `_mission()` in `terrain_test`.

### 4.20 Switches and platforms
A lever and a gate make a level feel like a machine for the price of two cells: `)` with `"wire": "gate"`, a door with `"door": "gate",
"on": "gate"` (§10.11). Ideas that work, one per area: a gate whose lever is on the other side of a fight; a button and a run against its
time; a plate that has to be held down; a breaker that brings a dead elevator back; an area whose `wire` opens the way on
once it's cleared. Let the player see the gate before they find the lever, or both at once. If throwing it is the mission,
that's an objective: `{"type": "switch", "wire": "main", "text": "Throw the main breaker"}`.

Platforms (§10.12) want a pit, `` ` `` on the lowest storey. Start with a gap of one cell, never build one of three, and put the first moving
platform where missing it costs nothing. The rooms under *Switches & platforms* in the editor are tried and tested; take
those first. A game about something else can do without: `"falls": "free"` in the sidecar makes a drop a detour and no punishment,
`"ledge": "none"` in `MOVEMENT` turns off catching edges. Walks in `longlevel_test` don't ride or jump: write a run like
`_mission()` in `platform_test`, which plays `switchyard`.

### 4.21 Ziplines and the grapple hook
Ask early whether the game wants a hook at all, because levels are built round it: `"grapple"` in `MOVEMENT` is `"points"` (only where the
level offers it), `"all"` (anywhere, with its own key) or `"none"`. `"points"` is the safe choice. With `"all"` every wall is a way up,
so close off what must stay closed with a ceiling, and test for it. As a reward it goes well in an upgrade (`"set": {"grapple": "all"}`).

- **A zipline** (`\` with `"to": [dx, dy, up]`, §10.13) is a reward and a way in: a long one shows the next area from above before the
  player is in it. Put an enemy where it lands, for the feet. One that waits for power makes a good end to a fight.
- **A pull point** goes at the edge of a ledge, a metre or two above it. Let the player see the ring from where they come in.
- **A swing point** goes 7 m or more over the middle of a gap of about nine cells, under open sky or a second storey of air. The first one belongs
  over a drop that costs little.
- A way down a cable isn't a way back. The level report and the validator see one-way lines, so run both.

The rooms under *Ropes & hooks* are tried and tested. `cableway` in `game/tools/gen_levels.gd` is commented part by part, and
`_mission()` in `rope_test` plays it.

### 4.22 A mission for sneaking
`"stealth": true` in the sidecar (§7.13) turns it on, and then the level has to be built for it:

- **At least two ways** to everywhere that matters: a front with light and guards, a side door by the store room, a ladder, a cable. One corridor with a
  guard in it is a puzzle with one answer.
- **Light is the map.** Leave `auto_lights` off and hang every lamp (`l`) yourself, about one for two rooms, with dark between them. A lamp nobody can walk
  round is there to be shot.
- **Rounds** (`stops`, T in the editor) of 20 to 40 s, with a stop where they look away from the way through. Two rounds that cross are hard, three are unfair.
  Somebody standing still with their back to a door teaches the takedown better than a prompt.
- **Cover** every four or five metres: crates, desks, shelves. Somewhere to put a body in every other room.
- **Cameras** where the light is, each on a switch the player can find (`"on": "!cut"`), and never the only way through under one that doesn't turn.
- **Being seen is a setback and not the end:** the alarm brings a wave (`{"on": "alarm", "wave": "..."}` in `radio`), and it can be sat out. Make the
  `unseen` objective `optional`, for those who want to be ghosts.
- First-time players are found out all the time. Play it once badly on purpose and see whether it's still fun.

`after_hours` in `game/tools/gen_levels.gd` is commented part by part, and `_mission()` in `stealth_test` plays it. The level report counts neither waiting
nor going round, so a mission for sneaking takes much longer than it says.

### 4.23 Weather, and a mission in the cold
Weather for the looks is one word: `"weather": "rain"` in the sidecar or in the theme (§10.14). When it should matter:

- **It only falls on open cells** (`,`, `~`), so a level needs both: ways through the open and ways under a roof. Doors, arcades and wrecks are the shelter.
- **Let it change the fight, and not only the picture.** Fog and blizzards halve how far everybody sees: put lamps (`light_post`) along the way so there's
  something to walk to, bring enemies in closer groups, and leave the marksmen out. Rain covers steps in a level for sneaking.
- **Bring it on yourself.** `"when": {"<wire>": "blizzard"}` or an area's `"weather"` turns the way back into another place than the way there.
- **Lightning** always warns, but not everybody can fight and watch the ground: use it where there are few enemies or a choice of roofs.

For **cold, hunger and thirst** (`"survival": true`, §7.15):

- **Somewhere warm for every half minute out in the open,** fights included, and seen before it's needed (`"smoke": true`). At 20 below it takes about a minute
  and a half to freeze somebody, in a blizzard half that. Walk the longest stretch yourself without hurrying.
- **Something to eat and drink before it's needed**, right at the start of a level that begins hungry (`"start"`). `L` cells with `give` lie about as items.
- **Who lives there has fires too:** a camp with a fire and four guards is a fight the player wants.
- Leave the setting in: some players will want it off. The level has to be good without it.

`_whiteout()` in `game/tools/gen_levels.gd` is commented part by part, and `_mission()` in `weather_test` plays it.

### 4.24 Another language
1. Write the game in one language first, and don't glue sentences together in scripts: `Lang.t("%s is down", name)` (§13.12). `LANGUAGE` in the
   manifest says which language it is, `"en"` if you leave it.
2. When the texts have settled: `godot --headless --path . res://forge/tools/lang.tscn -- --new=de`. That makes `game/lang/de.po`, and the menu offers German from now on.
   The engine's own texts are there in German, Spanish, French, Brazilian Portuguese and Japanese; for others the tool makes a file in `forge/lang/` too.
3. Translate it with names and tone in mind: agree on a list of words first (what are the factions, places and guns called? is the player spoken to formally or not?), and
   read the lines of one character in a row. The `#:` above each text says where it's from.
4. Run `lang.tscn` until it finds no problems, `lang_test`, and look at the menus and one mission with `-- --lang=de`. Say to the user that a native speaker should read it.
5. After changing texts: `lang.tscn -- --update`, then what's empty or marked `fuzzy`.

### 4.25 Colours that mean something
- Ask for them by what they mean, `Palette.of("foe")`; put your own in `COLORS`. `palette_test` says which can't be told apart.
- Give everything that has a meaning a second sign: a shape, a word, a place, a sound. Look at the game once with `-- --see-as=grey`: is anything lost?

---

## Part 5: Removing the sample

Only for a game that was started with `--sample`, or before there was a clean start. Remove only what has been replaced. Sample content by file:

| Sample | Files |
|---|---|
| Operators Nova, Silas, Pip, Juniper, Mox, Ida, Bert, Orbit | `game/defs/characters.gd` rows, `game/defs/bodies.gd`, `game/assets/vox/characters/{nova,silas,pip,juniper}.vox`, specs in `gen_characters.gd` |
| NPCs | `game/defs/npcs.gd`, `{director,osei,bram,tink}.vox` |
| Enemies | `game/defs/enemies.gd`, `{trooper,brute,skitter}.vox`, `props/turret.vox` |
| Weapons | `game/defs/weapons.gd`, `game/assets/vox/weapons/*` |
| Abilities | `game/defs/abilities.gd`, `ability_icons.gd`, `game/abilities/*`, `game/assets/ui/abilities/*` |
| Props and themes | `game/defs/props.gd`, `themes.gd`, `sculpts.gd`, `game/assets/vox/props/*` |
| Levels | `game/levels/*` (and builders in `gen_levels.gd`), `PATHS` in the manifest; rooms in `game/rooms/*` |
| Story | `game/defs/quests.gd`, `dialogue.gd`, `items.gd`, `cutscenes.gd` |

After removing, fix every reference the script check or a launch reports (manifest `PATHS`,
`START_QUEST`, `PICKUP_FOR` / `ENEMY_FOR` / `PROP_FOR`, procedural template enemy lists, any
level that still uses removed chars). Keep `realistic.rig.json` / `chibi.rig.json` if any model
uses them.

---

## Part 6: GAME_DESIGN.md template

```markdown
# <Title>
Pitch: <one sentence>
Engine: started on BERT-FORGE <version>
Repository: https://github.com/<user>/<game> (its own, never the engine's) | none yet, only on this computer
Genre / setting / tone:
Camera: fp | tp | toggle        Pace: <walk / sprint / jump / gravity>
Parkour kept: slide, wall kick, mantle, kicks, hurdles    Bullet time: <name or none>
## Characters
| id | name | role | rig | look | signature | abilities | stats |
## Weapons
| id | name | type | feel | ammo | mag | traits |
## Enemies and factions
| id | name | faction | role | material | weapon / attack | notes |
## Places (themes) and props
## Levels and modes
Hand-built: ...   Procedural templates: ...   Hub / life-sim: ...   Multiplayer: ...
## Story and quests
## Sound and music
## Milestones
1. First playable: ...
## Decisions log
- <date>: <decision and why>
```

---

## Part 7: Genre starting points

Offer the closest one as a default set of answers, then adjust.

| Direction | Camera / pace | Combat | World and systems |
|---|---|---|---|
| **Neon boomer shooter** | FP, defaults, all parkour, bullet time | hitscan arsenal, dual pistols, rockets | arenas + generated contracts, combat music |
| **Dark-fantasy action** | TP, walk 6.5, no wall kicks, slide kept as a dodge | swords and hammers with charged finishers, staves as projectile weapons, spells as abilities | castles and crypts (brick, planks, dirt patterns), fire hazards, story + side quests |
| **Weird western** | toggle, walk 7, no slides | revolvers paired, shotguns, dynamite (frag), lever rifle with pierce | towns as hubs (life-sim: saloon shop, bounties on the job board), mesa themes |
| **Cosmic horror** | FP, walk 4.5, sprint 6, parkour off, no bullet time | scarce ammo (`MAX_RESERVE` low), melee matters, light sources as props | dark themes, gas and fire hazards, radio dialogue, ambient synth music |
| **Space marine** | FP or TP, walk 7, heavy gravity 24 | rifles, plasma, rail, grenade launcher; synthetic and machine enemies | hull plating patterns, elevators between decks, sabotage / hack templates |
| **Cartoon brawler** | TP, chibi rig, fast | fists combos, giant hammers, silly projectiles, knockback (`launch`) | bright themes, arena multiplayer with bots, jump pads |
| **Post-apocalyptic survivor** | toggle, walk 6 | scavenged guns, crossbow, melee, traps | hub with needs (hunger, energy) that go along into missions (`SURVIVAL`), sandstorms and acid rain, shops, generated scavenging runs, multi-storey ruins |
| **Cyber-noir life-sim + missions** | TP hub, FP missions | stealth (cloak), blades, silenced pistols | district hub, relationships, job board, story chapters |

---

## Part 8: Checklist before calling the fork "playable"

- [ ] `GAME_DESIGN.md` reflects what's built.
- [ ] `repo_check` says `PASS`: nothing here can be pushed to the engine's repository.
- [ ] The checks on GitHub are green, if the game is there, and a build starts (`docs/SHIPPING.md`).
- [ ] Script check passes; every scene in `game/scenes/` launches without errors.
- [ ] Every playable character runs the first level in each camera the game allows.
- [ ] No text names a key outright (`{key:...}` instead), and new actions show up in Settings → Keys.
- [ ] Every weapon fires, reloads and shows correctly in first person (screenshot each).
- [ ] Every enemy can see, chase, attack, take damage and die.
- [ ] Levels validate in the editor and round-trip editor → F5 → editor.
- [ ] Procedural templates (if used): `procgen_test` reports 0 problems.
- [ ] No sample names, models or text left that the user wanted gone.
- [ ] The user has played it themselves.
