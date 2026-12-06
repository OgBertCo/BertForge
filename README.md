# BERT-FORGE (Godot 4.7)

A reusable first-person / third-person voxel action engine for boomer shooters and third-person
action games, with a neutral sample game ("Test Facility 7") that exercises every system.
The engine lives in `forge/`; everything game-specific lives in `game/`. A new game copies `forge/` and replaces
`game/` (point `bert_forge/game_manifest` in `project.godot` at your own manifest).

## Make your own game

This is a foundation. To turn it into your own game (any setting, your own characters, weapons,
enemies, levels and story), open your copy in Claude Code and say:

> Read FORK_WITH_CLAUDE.md and help me turn this into my own game.

[`FORK_WITH_CLAUDE.md`](FORK_WITH_CLAUDE.md) has Claude interview you about the game, write a
`GAME_DESIGN.md`, and reshape the foundation step by step. The engine reference is
[`docs/ENGINE.md`](docs/ENGINE.md).

## Running it

Open the folder in Godot 4.7 and press Play, or run:

```
godot --path .
```

## What's in it

| Area | Where | Notes |
|---|---|---|
| Movement (§4) | `forge/actor/forge_player.gd` | 8 m/s run, latched sprint, slide, slide-jump momentum, wall kicks with wall memory, enemy / door kicks, window hurdles, mantle, charged jump and dodge-roll flags. Speeds and every parkour move are set in data (manifest `MOVEMENT`, per-character overrides) |
| Reflex Time (§5) | same | Aim while sprinting / sliding / flying: world at 30 %, player boost, gauge, hitstop, desaturation |
| Cameras (§12) | `forge/camera/` | First person, combat third person (shoulder cam with collision push-in and body dither), V toggles; `explore_player.gd` is the slower hub controller |
| Weapons (§6) | `forge/actor/weapon_handler.gd`, `projectile.gd`, `viewmodel.gd` | Hitscan from the camera (cone spread, bloom, spiral recoil, pierce/beam), projectiles (rockets, grenades with bounces/fuse, plasma, homing staff, crossbow), dual wielding with per-hand mags, mag / shell reloads with dropped mags, melee combos with charged finishers and blocking, quick melee (F) |
| Abilities (§8) | `forge/actor/ability_base.gd`, `character_kit.gd`, `game/abilities/` | Five slots, cooldown / active / toggle / passive, all player hooks (on_kill, on_damaged, on_lethal, on_enemy_kick, gauge_drain...) |
| Enemies (§7) | `forge/enemies/enemy.gd` | Sight cones, hearing by room graph, chase to last-seen, bursts, marksman lasers, melee rushers, turrets, bosses with HUD bars, shields, headshots, machine plating, ragdolls, loot |
| Levels (§10) | `forge/level/` | ASCII grid + JSON sidecar, storeys, ramps, elevators (`E` columns), doors (swing/slide/locked), windows, breakable walls, pixel-surface shader themes, path graph + room graph |
| Hazards (§6.11) | `fire_system.gd`, `burning.gd`, `liquid_puddle.gd`, `hazard_cloud.gd`, `hazard_fixture.gd`, `trap.gd` | Props burn and spread fire (metal is a firebreak), oil soaks and ignites, burning people panic, gas clouds hurt and block sight, steam blinds and puts fires out, shock boxes arc, spike plates, caltrops, tripwire mines. One cell char `:` with the variant in `opts.hazard` |
| Procedural levels (§10.7) | `forge/level/procgen.gd` | Seeded rooms + corridors + doors on 1-4 storeys linked by ramps and elevators, templates warehouse / rescue / hack_and_hold / sabotage, keycard locks, hazards; validated output, same files as hand-made levels. Menu, job board ("Freelance Contract") and editor "Generate" |
| Music (§13.2) | `music_director.gd`, `forge/core/music_synth.gd` | Base track, rectangular music zones, trigger cells that switch tracks, combat music while hunted, synthesized loops (`synth:ambient` / `chill` / `tension` / `combat`), beat-synced lights (`l` with `beat`) |
| Missions | `forge/missions/` | Staged objectives: exterminate, boss, escort, defend/hack terminal, hold zone, unlock, destroy, collect, reach, survive, talk, interact, custom events; waves; response timer; radio dialogue on events/triggers/timers |
| Story & life-sim | `forge/story/`, `forge/life/`, `forge/ui/` | Flags, main quests and side quests advanced by events, data-driven dialogue trees with conditions/actions, money, shops, inventory, needs, day/night clock, sleep, relationships, buffs into the next mission, job board launching missions, save/load |
| Arena multiplayer | `forge/match/`, `forge/net/` | FFA / TDM / duel, bots (`bot_brain.gd`), ENet listen server (host / join by IP), lobby, scoreboard, respawns |
| Level editor (§11) | `forge/editor/` | 3D view of the real geometry and models, categorised palette (folders, search, favourites, recent) with rendered 3D thumbnails, turntable brush preview, inspector for cell options and props, objectives/waves/radio editor, validation, undo/redo, F5 playtest and back |
| Voxel art (§9) | `forge/vox/`, `game/tools/` | MagicaVoxel loader / writer, rig-split procedural characters, model viewer, contact sheets |

### Sample content (`game/`)

- **Operators**: Nova Reyes (Vanguard) and Silas Crane (Phantom) in the realistic neon style
  (`realistic.rig.json`, 36x66x20 @ 0.03 m); Pip Thistle (Striker) and Juniper Vale (Engineer)
  in the big-head chibi style (`chibi.rig.json`, 34x64x22 @ 0.031 m). Each has a signature
  weapon and a kit of abilities.
- **Weapons**: fists, sidearm, SMG, shotgun, rifle, rail lance (hitscan); plasma caster, bolt
  thrower, grenade launcher, rocket launcher, arc staff (projectile); monoblade and pile driver
  (melee).
- **Levels**: `range` (all weapons, dummies, parkour), `calibration` (short extermination),
  `breach` (every objective type, dialogue, a boss), `holdout` (survival), `arena_foundry`
  (multiplayer), `hub` (life-sim atrium with NPCs, shop, job board, bed), `refinery` (fire, oil, gas,
  steam, shock boxes, traps, an elevator, music zones).

All models are painted from code: edit the specs and run the generator, or edit the `.vox` files
in MagicaVoxel.

```
godot --headless --path . --script res://game/tools/gen_assets.gd     # models
godot --headless --path . res://game/tools/gen_levels.tscn            # sample levels (overwrites them)
```

## Adding content

Everything is a row in a table under `game/defs/`; the editor palette and HUD pick new rows up
automatically.

- **Weapon**: add a row to `weapons.gd` (`type` hitscan / projectile / melee) and a pickup char in
  `level_chars.gd`.
- **Character**: a row in `characters.gd` (+ `ORDER`), a body model drawn to one of the rigs.
- **Ability**: a row in `abilities.gd` and a script extending `AbilityBase` in `game/abilities/`.
- **Enemy**: a row in `enemies.gd`; give it a level char in `level_chars.gd` or place it with the
  `role` cell option.
- **Prop**: a row in `props.gd` (+ a model). `interact` rows make beds, fridges, shops.
- **Quest / job / dialogue / NPC / item / shop**: `quests.gd`, `dialogue.gd`, `npcs.gd`, `items.gd`.
- **Objective type**: subclass `ObjectiveBase` and either add it to `Objectives.TYPES` or set
  `"script": "res://..."` on the objective row.

## Controls

WASD move · Mouse look · Space jump (into walls: wall kick; at enemies: kick) · Shift sprint
(latched) · Ctrl crouch / slide · LMB fire · RMB aim / block · R reload · E interact · F quick
melee · Q cycle the left-hand gun (Q + 1-5 picks one) · 1-5 abilities · wheel weapons · V
first / third person · B swap shoulder · Tab scoreboard · J quest log · I inventory · Esc pause ·
F3 fps · F7 / F8 debug slow / fast · F12 screenshot. Editor controls: F1 in the editor.

## Tests and tools (§14)

```
godot --headless --path . res://forge/tools/check_scripts.tscn         # compile every script
godot --path . res://game/scenes/mission.tscn -- --level=res://game/levels/breach.txt --runner=pip --autoplay --autoshot=res://screenshots/t.png --wait=30
godot --path . res://game/scenes/level_editor.tscn -- --editor-test     # paint / undo / save / reload round trip
godot --path . res://forge/tools/contact_sheet.tscn -- --kind=characters
godot --path . -- --host --bots=2                                       # host a match (second window: -- --join=127.0.0.1)
godot --path . res://forge/tools/hazard_test.tscn                       # fire / gas / shock / traps / elevator / music checks
godot --path . res://forge/tools/gameplay_test.tscn                     # movement, Reflex, weapons, melee, every ability and enemy, ragdolls
godot --path . res://forge/tools/systems_test.tscn                      # data audit, story, dialogue, life-sim, shop, save, every objective type
godot --headless --path . res://forge/tools/procgen_test.tscn          # generate and validate 120 levels
godot --path . res://game/scenes/mission.tscn -- --procgen=rescue --seed=42
```

Flags: `--level=`, `--runner=`, `--mode=`, `--bots=`, `--time-scale=`, `--autoplay` (a bot drives
the player), `--weapon=<key>` (start holding a weapon), `--tab=<page>` (open a main menu page),
`--at=x,y[,rot]` (start on a cell),
`--autoshot=<png> --wait=<s> [--view=tp]`.

## Known gaps

- Enemies don't ride elevators unless a level sets `"ai_elevators": true` (or the project setting
  `bert_forge/ai_elevators`); then they call the car and ride it.
- Editor walk mode playtests with enemies frozen; it doesn't place things from inside the level.
- Online play is a baseline: each machine owns its own player's health, the host owns bots and
  scores. Pickups aren't synchronised and there is no lag compensation. Tested on one machine
  with one client.
- All sound is synthesised (`forge/core/sfx.gd`); drop recordings in `game/assets/sfx/<key>.ogg`
  to replace any of them.
