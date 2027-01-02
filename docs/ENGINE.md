# BERT-FORGE engine reference

The engine in `forge/` and how a game in `game/` plugs into it. Code comments that say
`BERT-FORGE §N` point at the numbered sections of this document. Values quoted here are the
engine defaults; games change them in data, not code.

For turning this foundation into your own game, see [`FORK_WITH_CLAUDE.md`](../FORK_WITH_CLAUDE.md).

---

## 1. What it is

A Godot 4.7 / GDScript foundation for voxel action games played in first person, third person
or both:

1. **Speed is a skill.** Boomer-shooter movement (fast run, instant acceleration, no stamina)
   with an optional parkour layer: latched sprint, slides, slide-jump momentum, wall kicks,
   kicks off enemies and doors, window hurdles, mantling. Every move can be switched off in data.
2. **Bullet time is earned by moving** (§5). Aim while sprinting, sliding or flying and the
   world slows while you don't. Optional.
3. **Every gun is one hand's worth.** One gun two-handed, or any two paired with their own
   magazines.
4. **Hits land hard.** Hitstop, ragdolls, blood or sparks by material, decals, burning props.
5. **Chunky voxels, crisp pixels.** MagicaVoxel models, level surfaces painted by a pixel shader.
6. **Levels are text.** An ASCII grid plus a JSON sidecar; the in-game editor writes the same files.
7. **Everything is data.** Weapons, characters, abilities, enemies, themes, props, items, NPCs,
   dialogue, quests, jobs: rows in tables. Behaviour that rows can't express lives in small hook
   scripts (abilities, objectives), never in branches through the player script.

---

## 2. Project layout and settings

```
res://
  forge/            the engine: never put game content here
    core/           game.gd (autoload Game), registry.gd (Registry), sfx.gd (Sfx), sound_synth.gd, music_pieces.gd, music_synth.gd,
                    fx.gd, blood.gd, combat.gd, layers.gd, settings_table.gd, keys.gd, video.gd, tiers.gd (how good a gun is),
                    save_slots.gd and safe_file.gd (saves), lang.gd (texts in the player's language), palette.gd (what colours mean)
    actor/          forge_player.gd, weapon_handler.gd, viewmodel.gd, projectile.gd,
                    ability_base.gd, character_kit.gd, brains, forge_npc.gd, companion.gd, party.gd,
                    ladder_climb.gd, swimmer.gd, zip_glide.gd and grapple.gd (ziplines and the hook),
                    body_carry.gd, survival.gd (warmth, food, water), belt.gd (the item bar), riding.gd (somebody in a vehicle), turret, shield wall
    camera/         tp_camera.gd (third-person add-on), explore_player.gd (hub controller)
    enemies/        enemy.gd, enemy_move.gd (special moves), ground_mark.gd
    level/          level_data.gd (format), level_mesher.gd, grid_level.gd, doors, windows,
                    pickups (pickup_map.gd knows where they all are), props, terminals, triggers, hazards, fire, elevators, ladders, water, procgen, music,
                    wires.gd and switch.gd (what works what), moving_platform.gd, falls.gd (who drops out of the level),
                    zipline.gd, grapple_point.gd, ways.gd (every way that isn't walking, for whoever plans a route),
                    stealth.gd (who notices whom, light, alarm, bodies), watch_camera.gd, alarm_panel.gd,
                    weather.gd, blackout.gd (lights out), open_fire.gd (campfires and the like),
                    buy_spot.gd, boards.gd, boon.gd (games of waves), arc_gate.gd (lightning),
                    vehicle.gd, drive_map.gd (where wheels can go), land.gd (hills, roads and what grows where), wilds.gd (makes whole maps),
                    seen_map.gd (what the player has seen), level_piece.gd (copying, turning and placing parts of a level),
                    emblem.gd (the sign beside every colour that means something)
    missions/       mission_scene.gd, mission_director.gd, objectives, checkpoints, campaigns,
                    progress.gd (experience and upgrades), hints.gd (tutorial prompts), wayfinder.gd (directions),
                    wave_game.gd (endless waves) with wave_rounds.gd, wave_boons.gd and wave_bot.gd, coop.gd (playing missions together)
    story/          story.gd (autoload Story), dialogue_runner.gd, cutscene.gd with its actors and overlay
    life/           life_sim.gd (autoload Life), hub_scene.gd
    match/          arena_match.gd, flag_game.gd (Capture the Flag), bot_brain.gd, royale_game.gd (battle royale) with closing_ring.gd,
                    airship.gd, royale_bots.gd, far_play.gd (bots nobody can see) and spectator.gd (watching the others), bot_driver.gd
    net/            net.gd (autoload Net: who is connected, the lobby), play_scene.gd (who decides what in a level that several
                    machines have open), foe_sync.gd (enemies and people on the guests' machines)
    editor/         level_editor.gd, editor_catalog.gd, preview_renderer.gd, editor_pieces.gd (copying, saved rooms),
                    editor_wires.gd (connecting switches, drawing routes), validator, dialogs
    ui/             hud.gd, menus, settings and key binding, controller menus, dialogue box, shop, job board, inventory,
                    match_setup.gd (what to play, where, with how many), lobby, marks_view.gd (signs for flags and teammates),
                    needs_view.gd (the rings for warmth, food and water), loading_view.gd (while a big level loads),
                    belt_view.gd and item_icon.gd (the item bar), vehicle_view.gd, new_map.gd (has a map made), score_table.gd, fit_scroll.gd
    vox/            vox_loader.gd, vox_writer.gd, vox_model.gd, voxel_character.gd, body_util.gd, still.gd (§9.9)
    shaders/        voxel, voxel_viewmodel, pixel_surface, water*, americano*
    lang/           the engine's own texts in other languages, one .po file each
    tools/          check_scripts, contact_sheet, model_viewer, sound_board, hazard_test, gameplay_test, systems_test, procgen_test,
                    cutscene_test, americano_test, longlevel_test, fights_test, progress_test, terrain_test, platform_test, rope_test,
                    stealth_test, weather_test, waves_test, match_test, royale_test, land_test, vehicle_test, space_test, net_test, saves_test, sound_test, settings_test, menu_test, assist_test, lang_test, palette_test, build_check, repo_check, lang (translations), see_as, level_report, turnaround, gun_sheet, gen_icons, gen_blood, new_map
    fx/             the blood sheets
    americano/      the Chibi no Americano style: sculpting kit, bodies, props, level look (§9.7)
  game/             one game built on the engine
    game_manifest.gd   where the engine finds this game's tables, models and scenes
    defs/           weapons, characters, abilities, ability_icons, enemies, themes, props, vehicles, hulls, level_chars, items,
                    npcs, companions, dialogue, quests, cutscenes, upgrades, hints, bodies, sculpts, settings, waves, sounds
    abilities/      AbilityBase scripts
    assets/vox/     characters/ (+ rigs), weapons/, props/
    assets/sfx/     optional recorded sounds (<key>.ogg) that replace synthesized ones; assets/music/ the same for music
    assets/local/   recordings that stay on this computer (sfx/, music/): git ignores them
    levels/         *.txt + *.json
    scenes/         main_menu, mission, hub, arena, level_editor, model_viewer, cutscene
    lang/           the game's texts in other languages, one .po file each: these are the languages it offers (§13.12)
    tools/          gen_assets.gd (models), gen_items.gd, gen_vehicles.gd and gen_frames.gd (likewise), gen_levels.gd (sample levels), gen_places.gd (places for big maps, and the land between)
```

`project.godot` essentials: autoloads `Registry`, `Game`, `Sfx`, `Story`, `Life`, `Net` (in that
order); `bert_forge/game_manifest` names the manifest; `bert_forge/ai_elevators` (§7.6);
physics at **120 Hz**; nearest texture filtering; physics layers `world`, `player`, `actor`,
`interact`, `barrier`, `corpse`, `snag` (see `forge/core/layers.gd`); render layer 2 is the
first-person viewmodel.

---

## 3. Architecture

### 3.1 Registries

`Registry` loads every table named in the manifest's `DEFS` once at startup. Engine code calls
`Registry.weapon("shotgun")`, `Registry.enemy(id)`, `Registry.theme(id)`, `Registry.prop(id)`,
`Registry.character(id)`, `Registry.ability(id)`, `Registry.item(id)`, `Registry.npc(id)`,
`Registry.quest(id)`, `Registry.job(id)`. Each returns a copy with its own `key` added, so callers
can modify it. `Registry.vox(kind, model)` resolves model paths, `Registry.rig_for()` rigs,
`Registry.path(name)` scenes, levels and the folder of saved rooms, `Registry.movement` the manifest's `MOVEMENT` table.

### 3.2 Scene tree of a mission

```
Mission (MissionScene)
├── Level (GridLevel): Geometry (merged meshes + one concave collider), Entities, environment,
│                      Music (MusicDirector)
├── HUD (CanvasLayer)
├── Foes (FoeSync), when several machines play it
├── Player (ForgePlayer): Head > Camera, Body (VoxelCharacter), Weapons (+ Viewmodel), TPCamera
└── MissionDirector
```

### 3.3 Real time vs world time

Bullet time slows `Engine.time_scale`; the player must not slow with it. Player timers use real
seconds: `real = delta / Game.world_time_scale()`. Physics integration uses `delta`. `Game.speed`
is a separate debug multiplier (F7 / F8). `Game.hitstop(sec)` freezes the world at 0.06 for that
many real seconds.

### 3.4 Signals

`ForgePlayer`: `fired(pos)`, `died(who, killer)`, `hit_confirmed(headshot, killed)`,
`damaged(amount, from_pos)`, `interact_pressed`, `respawned`, `view_changed(mode)`.
`Story`: `event_fired(name, data)`, `quest_changed`, `quest_completed`, `notice(text, color)`.
`Game`: `settings_changed` (a setting or a key). `GridLevel`: `noise(pos, radius, source)`. `TriggerZone.get_bus().fired(id, body, zone)`.

### 3.5 Brains

Bodies never read `Input`. A brain fills an `ActorInput` each tick: `LocalBrain` (keyboard, mouse,
pad), `BotBrain` (arena AI and the `--autoplay` test), or nothing for network puppets. Bots and
remote players therefore run the same movement and combat code as the local player.

---

## 4. Movement (`forge/actor/forge_player.gd`)

### 4.1 Tuning

| Key (manifest `MOVEMENT` / profile) | Default | Notes |
|---|---|---|
| `walk` | 8.0 m/s | the default run |
| `sprint` | 10.5 m/s | latched |
| `ads_speed` | 4.8 m/s | while aiming a gun |
| `jump` | 6.2 m/s | |
| `gravity` | 20 m/s² | heavier than real: snappy arcs |
| `climb` | 3.6 m/s | up and down a ladder (§4.11) |
| `swim` | 4.4 m/s | |
| `breath` | 18 s | under water; 0: nobody needs any |
| `slide`, `wall_kick`, `mantle`, `kick`, `hurdle`, `reflex` | true | switch parkour moves off |
| `ledge` | `"jumps"` | which edges you catch in mid-air (§4.7): `"jumps"`, `"all"`, `"none"` |
| `grapple` | `"points"` | what the grapple hook bites (§4.12): `"points"`, `"all"`, `"none"` |
| `grapple_reach` | 20 m | how far it goes |

Fixed: ground acceleration 70 m/s², air 22, crouch ×0.5, hip / ADS FOV from settings / weapon,
capsule 0.35 m radius, 1.8 m tall (1.2 crouched), head at 1.62 m (1.02 crouched). Profiles also
scale speed with `speed` (×1.18 etc.).

### 4.2 Latched sprint
Tap Sprint and you keep running until you stop (no input for 0.25 s) or back up. The player can ask for a held one
instead (Settings, Controls: `ActorInput.latch_sprint`).

### 4.3 Slide
Tap Crouch while sprinting above 4 m/s: up to 1.7 s, starting at `max(speed, sprint) × 1.25`,
losing 4.2 m/s per second, steerable. Ends on a wall, below 3 m/s, or off a ledge (keeping
momentum). Jumping out of it keeps the speed.

### 4.4 Momentum
After a slide-jump, wall kick or charged jump, air input only bends the path; landing clears it.

### 4.5 Wall kick
Jump into a wall you're moving at (≥ 4 m/s, ≥ 0.2 dot into it): bounce off at
`max(v × 1.05, 9.5)`, up to 3 times before landing. **Wall memory:** the wall normal and the
speed you hit it at are remembered for 0.25 s, so a jump pressed just after contact still kicks.

### 4.6 Kicks off enemies and doors
Jump at a hostile within 1.8 m in front: they take the profile's `kick` damage and are launched;
you bounce like a wall kick. Abilities can replace it (`on_enemy_kick`; the sample's Springheel makes a trampoline of them). A closed swing door
within 2 m bursts open.

### 4.7 Mantle
From the second wall kick of a chain on, a reachable ledge (≤ 2.7 m) with headroom is climbed in
0.5 s. Window sills between 0.45 and 1.7 m are hurdled the same way.

**An edge you nearly made** is caught without a wall kick or a key: whoever falls short of it and still pushes towards it pulls
themselves up. It has to be about as high as the one they jumped from, or a platform (§10.12) up to 2.3 m higher, so it
rescues jumps and opens no new ways. `"ledge": "all"` catches anything up to 2.3 m, `"none"` nothing. Jumping off something
that moves takes its speed along.

### 4.8 Contextual jump order
Ability (`on_jump_pressed`) → charged jump (profile flag) → enemy kick → door kick → window →
wall kick → normal jump (coyote time 0.12 s, jump buffer 0.12 s).

### 4.9 Physics step order
brain → look → (mantle / hurdle) → status → aim → sprint → bullet time → slide / crouch / roll →
move → abilities → contextual jump → gravity → window crash → `move_and_slide` → wall memory →
mantle → landing → camera → footsteps → weapons (faster in bullet time) → interaction → body pose.

### 4.10 Status effects
`stun(sec)` (×0.35 speed), `slow(sec, k)`, `flashbang(sec)`, `iframe_t`. Profile flags:
`charge_jump` (hold Jump, launch the way you look), `dodge_roll` (double-tap a direction).

### 4.11 Climbing and swimming
**Ladders** (`LadderClimb`): walk into one to climb it, forwards is up, looking down and forwards is down.
At the top you step off by yourself; walking onto the hole from above takes you down it. Jump lets go
with a push away from the wall, crouch slides. The hands are busy: no shooting, and the gun is put away.

**Water** (`Swimmer`, `Wading`): shallow water slows you a little, more the deeper it is, and puts out fire. In deep
water you float with your head out and can still shoot; look down and swim, or crouch, to dive, jump to
come up, and swim against the side to climb out. Under water the hands are busy, sound is muffled and
`breath` runs down (a bar appears); after that it hurts. Falling into deep water never does.

### 4.12 Ziplines and the grapple hook
**Ziplines** (`ZipGlide`, §10.13): Interact takes hold of a cable over your head, also in mid-air. One hand holds on, so you can shoot and
aim. Jump leaps off and keeps all the speed, crouch lets go. Whoever is in the way gets both feet: 1.5 times the profile's
`kick`, and they fly. An armoured one stops you. A hard blow throws you off.

**The hook** (`Grapple`): `grapple` in `MOVEMENT`, in a profile or in an upgrade's `set` says what it bites.

| | |
|---|---|
| `"points"` | the grapple points of a level: look at one, Interact. They light up when they're near enough and in sight |
| `"all"` | any wall, ceiling or enemy as well, with a key of its own (`grapple`: X, or a side button of the mouse) |
| `"none"` | they have none, and points show nothing |

A pull point near a ledge puts you down on the ledge, any other flings you on past it. On a swing point the rope shortens by itself so that
your feet clear the ground: hold forwards to build up speed, and jump on the way up to fly on. With `"all"`, a hook in a wall near its top
takes you over the edge. A light enemy comes to you, stunned; to an armoured one or a boss, you go. The key is
only listed in Settings once a character or an upgrade has `"all"`; in the sample that's the upgrade *Barbed hook*.

Online, the others see you hang there, and the rope.

### 4.13 Jumping from the air (`forge/actor/sky_dive.gd`)
`player.dive` is how somebody comes down on a level from high above it:

| | |
|---|---|
| `dive.board(ride, place)` | they hang under something that moves, at `place` from its middle, until they jump. While `ride.closed` is true they can't |
| `dive.fall()` | they fall, at 26 m/s, and steer |
| `dive.open()` | the canopy: 5.5 m/s, 11 with crouch held. Jump does it, and 30 m over the ground it opens by itself |
| `dive.stop()` | out of it at once |

Falling and gliding need no height to be safe from: the landing never hurts. Hands are busy until they're down. Online the others see all of it. The battle royale (§16.5) starts
with this; a mission can too: `PlayScene.here.body_of(id).dive.fall()` after putting them up there.

### 4.14 Vehicles (`forge/level/vehicle.gd`, `forge/actor/riding.gd`)
Rows of the game's `vehicles` table (`game/defs/vehicles.gd`). A vehicle is placed like a prop, by its id: in a level's `props`, or in the editor under *Decor > Vehicles*. The sample has three, each in both art
styles:

| | Top speed | Places | Good at |
|---|---|---|---|
| `motorcycle` | 130 km/h | 2 | getting away, gaps between trees, any ground. Nothing protects you on it |
| `sports_car` | 150 km/h | 2 | roads. On grass it's little more than half as fast |
| `diesel_truck` | 95 km/h | 4, two of them on its bed | taking a lot of lead, hills, and whatever stands in its way |

**Playing.** Interact gets you in, at the wheel if it's free, and out again at the speed it has: from 40 km/h on that hurts. Move steers, jump is the handbrake (which starts a slide), the quick strike key is the horn, and the
view can be changed as on foot. With a controller the triggers are gas and brake. Everybody but the driver has their hands free and shoots; jump takes the wheel if nobody has it. A character's abilities wait
until they're out.

**What it does.** It always stands on its wheels: no suspension to tune and nothing to tip over. It climbs what somebody can walk up, rolls down again if nobody brakes, leaves the ground over a hilltop, slides out of a
bend taken too fast, wades through shallow water and drives into deep water only once. It runs people over from 16 km/h on, breaks what can be broken, and a hard crash costs it health. Shots at
the bodywork hurt the vehicle; whoever sits in the open can be hit past it. Below 40 % it smokes, below 16 % it burns by itself and goes up some seconds later, with everybody who's still in it.

**How it steers.** All the way over means as tight as it can go at that speed: by its front wheels up to some 25 km/h, by its tyres (`corner`) above that, and never quicker than 100 degrees a second. A key knows only all or nothing, so the vehicle brings it
in within a fifth of a second and lets go of it in half of that; heavy ones take longer. A tap is a small correction. A hard bend costs a little speed, and the handbrake lets it turn tighter and slide. For one that feels sluggish raise `corner`, for one that drifts
wide raise `bite`. The camera behind it goes along with the vehicle, not with whoever sits in it: it doesn't lean, and bumps come out soft. From the seat of one that leans the picture tilts with it, less for whoever has turned *View bob* down.

**A row**, in metres with the front towards +z, as models are drawn:

| Key | |
|---|---|
| `name`, `hp`, `color`, `common` | `common`: how often it is among those that are left on a map (§10.17) |
| `model`, `size` | the `.vox` and/or the sculpt of that name (without it: the row's id), and metres per voxel. `<model>_wheel` is one wheel, seen from the outside |
| `top`, `back`, `accel`, `brake` | m/s forwards and backwards, m/s² |
| `steer`, `corner`, `bite` | degrees the front wheels turn, which counts when it's slow; m/s² sideways that the tyres hold, which counts when it's fast; how quickly a slide ends |
| `rough`, `wade`, `weight` | the share of its speed it has off the road, metres of water, and how heavy it is (1: a car) |
| `wheels` | `[{"at": [x, y, z], "r": 0.37, "steers": true}, ...]` |
| `seats` | `[{"at": where they sit, "eye": where they look from, "pose": "sit", "ride" or "stand", "drives": true, "shoots": true, "open": true}, ...]`, the driver's first. `open`: they can be hit there |
| `hull`, `glass`, `roll` | boxes `[[middle, size], ...]` that shots hit; the height from which they go through to whoever sits there; `[radius, length]` of what touches the ground |
| `lean`, `camera` | radians into a bend (a motorcycle: 0.75), `[distance, height]` |
| `sound`, `horn`, `noise` | sounds, and how far off enemies hear it (metres) |
| `boom` | `{"radius": 6, "damage": 85, "riders": 75}`; with `"spares": true` its blast leaves out whoever was in it, and `riders` is all it costs them |
| `room` | `[middle, size]` of the cabin. Nothing of whoever sits in there is drawn outside of it: horns, ears and tall hair don't come through the roof. Seats that are `open` are left alone |
| `flies` | true: an Exoframe, with keys of its own (§4.16) |
| `closed`, `road`, `group` | `road`: it's only left beside a road. `group`: where it is in the editor |

**In a level** it wants open ground and gates two cells wide. `DriveMap` (`level.drive_map()`) knows where wheels can go: `can(x, y)`, `gets_away(x, y)`, `way(from, to)` along the roads where that's quicker, `parking(rng, count)`.
The level check says if a vehicle couldn't get away from where it stands. A checkpoint puts all of them back as they were.

**Bots and companions** (`BotDriver`) take one that stands within 40 m when they have more than 90 m to go, wait five seconds for whoever is on their side, drive by the `DriveMap`, back up when they're stuck, swerve for an enemy in front of
them (not on Easy), get out near where they wanted to go, and leave it when it's about to go up. Companions get in with the player. Bots nobody can see drive by numbers (§16.5).

**Online** the driver's machine says where it is, the host who sits in it and how much is left of it. In code: `v.interact(player)`, `v.put_in(seat, player)`, `v.driver()`, `v.aboard()`, `v.place(at, heading)`, `player.ride.on`, `player.ride.leave()`.

### 4.15 A few drinks too many (`forge/actor/tipsy.gd`)
Every player and bot has `tipsy`: how drunk they are, 0 to 1. `tipsy.drink(0.2)` adds to it, from an ability, an item, a cloud of something; after 7 seconds it begins to wear off, and from the limit it takes 50 to be sober again. A new life starts sober.
`tipsy.keep(3.0)` holds it up for a while, `tipsy.sober()` ends it.

- *What it does by itself:* the picture swims, doubles, blurs and glows at the edges, but stays put round the crosshair (`tipsy.gdshader`, `hud.gd`); the camera leans; they walk in slight curves; shots go up to 2.2 degrees wider; the body sways and a drawn face shows it.
  Other machines see that too.
- *What it's good for* is up to your abilities, which read `player.tipsy.level`. The sample's Bert lives off it (§8.4): copy `game/abilities/gourd.gd` and `drunken_fist.gd`.
- *Drinking:* `player.weapons.take(row, seconds)` puts something in the right hand in place of the weapon and raises it to the mouth. `row` needs a `model`, as a weapon does; other machines know it from there. `tip` is how far it's tipped up (1, to drink),
  `body_scale` how much bigger it's shown from outside, and `lips` the model of something between their lips, which the hand only sees to: a cigarette and its lighter. `drink` in an ability's row puts the setting on the page.
- *The setting* **Drunken view** turns the swimming, doubling and leaning down; at 0 only the colours change. It's there once an ability has `drink`.

A roll (`dodge_roll`, or `player.start_roll(way, seconds, speed, safe)` from an ability) now goes head over heels in third person.

### 4.16 Exoframes (`forge/level/exoframe.gd`, `frame_arm.gd`, `frame_guns.gd`)
A pod for one pilot that flies any way it likes: along and round all three axes, whatever is up or down. It's a row of the `vehicles` table with `"flies": true`, placed like any vehicle, and its pilot sits behind
glass, visible and completely inside (`room`, §4.14). It has two arms and two kinds of guns, and one key goes from the one to the other.

**Playing.** Move flies, jump goes up and crouch down, sprint is the afterburner, the mouse turns it and Q and E roll. **It drifts on** when you let go of everything,
with the nose wherever you turn it, until you push the other way: S is the brake. A ring on the screen shows where you're really going while that isn't where you look. *Brake by itself in space* in Settings stops it as soon as you let go. The keys are rows of their own under *In an Exoframe, or weightless* in Settings:

| | Arms out (how it starts) | Guns out |
|---|---|---|
| fire | left arm | laser: lives on a charge that comes back by itself |
| aim | right arm | rockets: hold it on somebody and they lock on, up to four; let go and they leave. A tap sends one straight ahead |
| F, or the wheel | bring the guns out | fold them away, bring the arms out |

Z shuts the engines off (it drifts on and hardly anybody hears it; a push only corrects a little then, and Z again or sprint starts them), R turns it the right way up, X climbs out. By itself it comes back to level slowly, unless it has been rolled right over; *Turn upright by itself in space* switches that off.

**What an arm does** is up to what's in front of it. A tap punches. Held down, the claw goes out on its cable, and:

- *something loose* comes to the hand and stays in front of the pod, where it stops shots. Let go of the button and it's thrown: a crate, a rock, a fuel drum, somebody.
- *somebody* is squeezed for as long as they're held. Thrown at a wall, that's most likely the end of them. Bosses, armoured ones and machines that stand still are too much for it.
- *something built on* is bitten, and the cable winds the pod up to it. What can come off comes off after a moment, sooner if the pilot pulls away: a hull gun, a grille, a projector.
- *a panel* is worked on until it's open.
- *a wall* holds: a way to swing round a corner.

A claw that comes back empty goes out again for as long as its button is down and there's something to have.

**A row**, on top of `name`, `hp`, `model`, `size`, `seats`, `camera`, `boom`, `room` and the like (§4.14):

| Key | |
|---|---|
| `hull`, `base`, `radius` | boxes `[[middle, size], ...]` that shots hit, from the middle of the pod; how deep below that it stands; how much room it needs all round |
| `top`, `fast`, `eager`, `turn`, `weight` | m/s, and with the afterburner; how soon it has that speed; rad/s at most; 1 is a car's |
| `shield`, `mend` | what goes before `hp`, and how much of it comes back in a second once nothing has hit it for a while |
| `loud` | `{"idle": 0.35, "thrust": 1.0, "boost": 1.7, "cold": 0.12}`: how far off it's noticed, 1 being as far as somebody can see (§10.19) |
| `jets`, `glow` | `[[x, y, z, how wide], ...]` and their colour |
| `glass`, `glass_color`, `cage` | the model of the canopy, and one of the ribs that hold it. Whoever sits inside sees neither in first person: nothing is in their way |
| `lamp` | `{"at", "color", "energy", "far", "wide"}`: shines ahead while its engines run, and goes out with them |
| `arms` | `model` (`<model>_upper`, `_fore`, `_palm`, `_finger`), `at` the left shoulder, `long` [upper, lower], `reach` of the cable, `punch`, `squeeze` a second, `throw` m/s, `hold`: how far in front of it |
| `laser` | `at` the left barrel, `every`, `cost` of a charge of 100, `refill` a second, `damage`, and the keys of a `Projectile` |
| `rockets` | `at`, `count`, `locks`, `lock_time`, `sight`, `cone` in degrees, `every`, `damage`, `blast`, `radius`, `homing` |

**Something of your own for a claw** answers `grip_kind()` with `"haul"`, `"tear"` or `"work"` and has a few functions more, listed at the top of `frame_arm.gd`. Rockets find whoever lives and isn't on your side, and what's in the
group `lockable`.

**When it's shot down** the pilot is thrown out alive, with a scratch, and goes on in a suit (§4.17). In code it's a vehicle like any other (`frame.interact(player)`, `frame.driver()`, `player.ride.on`); on top of that `frame.armed`, `frame.cold`, `frame.shield`, `frame.holds(thing)`, `frame.switch(true)`.

### 4.17 Floating (`forge/actor/afloat.gd`, `space_suit.gd`)
Where a level says that nothing falls (§10.19), everybody on foot floats instead: in a suit with small jets and a glass helmet, whoever they are. It begins and ends by itself, at the edge of wherever things have weight again.

Move, jump and crouch push them along, Q and E roll, sprint is faster. They can be any way up, drift on when they let go, as a pod does (§4.16), and push off walls. Weapons, abilities and the interact key are as ever: panels are worked by hand, a shot or a blast gets most of the rest done, and
beside an Exoframe the same key gets them in. Somebody who floats is noticed from nearer than somebody with engines.

A character's or the manifest's `MOVEMENT` has `float` (7.5 m/s; `false`: no jets, they only drift) and `float_fast` (12). A level where the ways are long makes everybody quicker, `"suit"` in its sidecar (§10.19). In code `player.afloat.on`. Whatever should know which way up they are asks `player.global_basis.y`, not `Vector3.UP`.

---

## 5. Bullet time ("Reflex Time")

Rename it per game (it's only text). On while aiming and sprinting / sliding / flying with
momentum, or while an ability wants it, and the gauge is above 1. World speed 0.3, ramping at 4
per real second; gauge drains 16/s and refills 4/s; the player moves at ~55 % of full speed in
world terms; guns cycle a little faster; audio pitches down; the screen desaturates. Off in
online matches, per level (`"reflex": false`), per game (`MOVEMENT.reflex`) or in settings.

---

## 6. Combat

### 6.1 Weapon rows (`game/defs/weapons.gd`)

```gdscript
"shotgun": {"name": "Breaker", "slot": 3, "type": "hitscan",   # hitscan | projectile | melee
	"ammo": "shells", "mag": 6, "damage": 11.0, "pellets": 9, "rate": 0.85, "auto": false,
	"spread": 6.5, "ads_spread": 4.0, "reload": 0.45, "reload_style": "shells",   # or "mag"
	"range": 40.0, "kick": 0.11, "push": 3.0, "sound": "shotgun", "model": "shotgun",
	"model_origin": Vector3(3, 6, 10),         # grip point in voxels (0.012 m)
	"hip_r": Vector3(0.2, -0.22, -0.42),       # grip position in camera space, hip
	"ads_r": Vector3(0.0, -0.105, -0.34),      # the same when aimed; see below
	"long": true}                               # one-handed spread penalty
```
Optional: `pierce`, `beam`, `spiral`, `no_pair`, `pair_name`, `ads_fov`, `bloom`, `tracer`,
`flash`, `noise`, `silent`, `stun`, `kind` ("energy"), `like` (another row's id: everything this one doesn't say is
as it is there), `tier`, `tiers` and `desc` (§16.5). And what makes a gun a special one: `leech` (this share of the damage
comes back as shield), `shove` (m/s that throw the shooter back), `chain` (`{most, reach, share}`: jumps on to others), `through`
(the share of the damage left behind a wall), `sees` (metres: whoever is behind walls shows while aiming), and for projectiles `pull`
(m/s towards where it bursts). Projectile weapons add
`"projectile": {speed, gravity, radius, blast, bounces, fuse, homing, drag, pierce, color, size,
life, kind, shootable}`. Melee weapons add `combo` (steps with `damage, reach, windup, active,
recover, launch, lift, stun, anim`), `charge {time, mult}`, `block`, `block_mult`, `organic`,
`synthetic`, `cleave`, `heavy`, `mark`. `MAX_RESERVE` caps ammo; `ORDER` is the wheel order;
`ENEMY_WEAPONS` holds enemy-only guns.

**Aiming.** Nothing on a gun may cover the crosshair, so the engine works out the aimed position from
the model itself: it centres the gun and lowers it until its top is just under the crosshair,
whatever `ads_r.y` says (a lower `ads_r.y` is kept, and an `ads_r.x` other than 0 keeps the gun off
to the side, for a rocket tube). For a sight you look *through*, give its height as `"sight"`, in
voxels, and leave that part of the model open. `gun_sheet.tscn` (§9.8) photographs every gun at the
hip and aimed, and says so if one is in the way.

### 6.2 Sample arsenal
Fists, sidearm, SMG, shotgun, rifle (spiral recoil), rail lance (piercing beam), plasma caster,
bolt thrower, grenade launcher, rocket launcher, arc staff (homing), monoblade, pile driver.

### 6.3 Hitscan from the camera
Rounds come from the camera so the crosshair is the truth; tracers are drawn from the muzzle.
Spread fills a cone evenly (`sqrt` of a random); spread = hip/ADS blend + bloom (decays 7°/s) +
movement + airborne + one-handed long gun. In third person the camera finds the aim point and the
shot is fired from the muzzle toward it, so cover between the character and target counts.

### 6.4 Spiral recoil
`"spiral": true`: six calm rounds, then the aim walks a widening spiral (0.48 rad per round,
+0.2° per round, max 7°, halved when aiming), 35 % of it applied to the view.

### 6.5 Dual wielding
Pairable guns (not melee, not `no_pair`) go in either hand. Q cycles the left hand; Q + 1-5 picks
by slot. Each hand has its own magazine, cooldown and auto / semi trigger; semi pairs alternate.
A second pickup of the same gun pairs it.

### 6.6 Reloads
`mag`: timed, sound cues at fractions, the magazine drops into the world. `shells`: one at a
time, interruptible by firing, then a pump.

### 6.7 Melee
Combos with per-step timing; holding Fire on step 2+ charges a finisher (where `charge` is
set); Aim blocks from the front. F is a quick fist strike with any gun out. The moves (`anim`) there are:
`jab, cross, hook, hook_l, uppercut, flail, flail_l, palms, headbutt` for hands, `slash_r, slash_l, backhand, thrust, overhead, slam`
for what's in them. Somebody who boxes in a way of their own has `"fists": "<weapon row>"` in their profile, a melee row without a model:
the sample's `drunken_fist`. `player.weapons.strikes()` is true while what hits is melee or fists, for abilities that only help those.
An enemy whose melee weapon has a `model` has it in the hand: the sample's cook and `enemy_cleaver`.

### 6.8 Damage pipeline
Every damageable implements `take_damage(info: Dictionary) -> Dictionary` (returns
`headshot`, `killed`, `dealt`). `info`: `amount, point, dir, source, kind (bullet | pellet |
melee | blast | kick | fire | energy | heavy | gas | fall), launch, shove, weapon, stun, mark, bleed,
headshot_ok, light`. A `launch` of more than 9 throws an enemy, a smaller one does nothing to them; `shove` (m/s) only
moves them aside. `light` is for ten hits a second: a fainter flash and less blood. `Combat.apply()` enforces teams. Enemies: shield from the front → headshot ×2 →
marks → armour → machine plating (×0.25 bullets, ×2.4 blasts) → react → ragdoll. Players:
profile armour × ability multipliers → block → `on_damaged` → armour points → `on_lethal` saves.

### 6.9 Feedback (`Fx`)
`tracer`, `beam`, `muzzle_flash` (an inked star in drawn levels), `burst` (voxel particles), `flames` (a tongue of fire from a mouth
or a nozzle), `sparks`, `blood`, `coolant`, `explosion`, `ring`, `damage_number`, persistent `splat` decals (budget 2400).

`Game.shake(amount, from)` and `Game.hitstop(seconds, who)` say whose doing it is: the player's own is felt in full, a blow or a blast by anybody else
less the further away it is, up to 25 m or a third number, and only their own hits stop the picture. Without the second argument everybody's counts as the player's.

An effect of your own that makes a `StandardMaterial3D` passes it through `Fx.keep(m)` once it's set up. Godot throws a shader away
with the last material that uses it and takes 6 ms to build it again for the next one, so something that comes and goes makes the
picture stutter each time. `keep` holds on to the first of every kind and gives yours back unchanged.

**Blood** (`forge/core/blood.gd`) sticks to whatever is behind and under whoever was hit, and what hit
them decides how: a bullet sprays along the shot, a shotgun leaves its pattern on the wall, a blade or
a hammer flings curved swipes, a blast covers everything nearby, fists leave a few drops. Drops land
where the flying ones come down. A body bleeds out into a pool, and three more times if it's hit again;
blood on a crate or a door rides along with it. Decals never climb the legs of people walking through
(bodies are on render layer `Layers.R_ACTOR`).
- *Switching it off.* The player has **Blood** in Settings (`Game.settings.blood`); off, hits puff
  instead and what is already on the walls goes too. `BLOOD = false` in the manifest leaves it out of
  the game altogether, option and all.
- *Two styles*, chosen by the level: square pixels in voxel levels, ink and flat colour in Chibi no
  Americano ones. Both sheets are in `forge/fx/`, painted by `forge/tools/gen_blood.tscn`.
- *Who bleeds what.* `organic` enemies, NPCs and players bleed red, `synthetic` ones leak coolant,
  `machine`s only spark. `"blood": "#5fae3a"` in an enemy, NPC or character row changes the colour.
- *Using it.* `Blood.hit(self, info, amount, heavy, color)` in a `take_damage()` does everything;
  `splatter`, `spray` and `pool` are there for scenes. `info.blood` picks a pattern by name (`fists,
  bullet, shotgun, swing, blast`, or `""` for none).

### 6.10 Ragdolls
Voxel bodies split into jointed rigid bodies by their rig on death; dropped guns become pickups.

### 6.11 Hazards and fire
- **Fire** (`FireSystem`, `Burning`): non-metal props with health burn 14 s at 4 hp/s and spread to
  flammable things within 1.8 m after 1.6 s, never more than 6 m from where the fire started;
  metal is a firebreak (`"flammable"` overrides). Burning people panic 6 s at 10 dps; bosses and
  machines burn at 2 % max hp/s without panicking. Sliding or rolling helps a burning player.
- **Liquid**: soaks targets for 15 s; puddles last 45 s (level ones forever). Bullets, blasts or
  fire into a soaked target or puddle ignite it; fire spreads puddle to puddle and person to person.
- **Rain** puts fires out sooner, and lets electrical boxes reach 8 m where the ground is wet (§10.14).
- **Clouds**: gas (6 dps, blinds enemies, blocks their sight lines), steam (blinds once, puts
  fires out).
- **Fixtures** (shoot to trigger): gas pipe, steam valve, electrical box (arcs within 5 m:
  25 damage, knockback, 1.5 s stun, re-arms).
- **Traps**: spike plate (28 + slow, re-arms), caltrops (slow + cuts), tripwire mine (4 m blast). A switch or a clock
  can work spikes, tripwires and fixtures (§10.11).
- **Lightning gates** (`forge/level/arc_gate.gd`): two posts with lightning between them while a wire is on, `{"arc": true, "on": "zap", "pos": [x, y, z], "yaw": 0, "width": 2.6}` in the sidecar's `props`. Each
  shock takes 55 % of an enemy's health and stuns (2 % of a boss's, 22 from a player), so it's as good in the thirtieth wave as in the third.
- **Explosive barrels** chain; **breakable walls** fall to blasts; **windows** shatter.
- Level cell `:` with `opts.hazard` = `oil | gas_pipe | steam_valve | shock_box | spike_trap |
  caltrops | tripwire`.

### 6.12 The item bar (`forge/actor/belt.gd`)
In a mission the player carries every gun they find. Where people should have to choose, a `Belt` gives them so many places for guns and for what heals them, and no more. Battle royales have one with five
(the rule `slots`, §16.5); for a mode of your own: `player.weapons.belt = Belt.new(player.weapons, 5)`.

- **The wheel** goes from one to the next. **G** (which has no button on a controller until the player gives it one) puts down what's in hand; interact beside something there's no place for swaps it for that.
- **A gun** takes one place. A better one of the same kind takes the place of the one they have, and rounds go to the reserve as ever.
- **What heals** is an item whose row says how: `"carry": {"hp": 100, "armor": 0, "time": 6.0, "stack": 2, "found": 1, "common": 3, "model": "medkit"}`. In hand, one press of fire starts it. It takes `time` seconds, always the same, in which
  they walk at half speed; then all of it works at once. Taking something else in hand, or aiming, calls it off and costs nothing. `stack` is how many go on one place, `found` how many lie together.
  The sample has bandages, medkits, shield cells and shield packs.

`BeltView` draws it: a picture of each thing, taken of its own model (`ItemIcon`: nothing to paint for a new gun), its tier's letter and colour, how many are left, and in the middle of the screen how long it still takes. Bots use
all of it as well.

---

## 7. Enemies, missions and NPCs

### 7.1 Enemy rows (`game/defs/enemies.gd`)
`name, group (editor folder), model, rig, tint, scale, height, radius, hp, speed, weapon, damage,
cooldown, burst, accuracy, range, material (organic | synthetic | machine)`. Flags: `melee`,
`marksman` (+ `telegraph`), `turret` (+ `traverse`), `boss`, `armored`, `dazable`, `patrol`,
`shield_hp`, `armor`, `drop_chance`, `climbs: false` (won't use ladders or ziplines), `swims: true` (at home in deep
water), `moves` and `phases` (§7.12), `loot [{item, chance, quest, count}]` (with `"kind": "ammo"` the `item` is a kind of ammunition, and `"health"` and `"armor"` need none: whoever fights a lot of them should get some of their bullets back), `rank` (`minion`, the default, or
`miniboss`; `boss: true` is its own), `reaction` (seconds, instead of the rank's), `blood` (colour).

### 7.2 Roles
Build factions from: grunt, skirmisher, marksman, heavy, melee rusher, turret, boss.

### 7.3 Behaviour
idle / patrol → alert (sight cone + line of sight, or hearing) → chase along the level's path
graph → strafe and shoot in bursts → search the last known position → return to post. Hearing
travels by **room** (doors, ramps and holes split rooms): the same room or the next one hears a
shot, not the whole building. Enemies who see a body drop come looking. Impairments: `stun`,
`blind`, `emp`, `slow`, `panic`, bleed, marks.

**Reactions.** Nobody shoots on sight. When a target comes into view an enemy has to turn to it and
take it in before the first shot, laser or swing: about 0.8 s for a minion, 0.5 s for a mini-boss and
0.28 s, a good player's reaction, for a boss (`Enemy.REACTION`). Its gun comes up a moment before it
fires. Losing sight for more than a quarter of a second, behind a door or round a corner, starts it
again, sooner over if it was only a glimpse. One caught off guard stops where it is while it reacts.

How they notice somebody who creeps, look into noises, walk their rounds and run for the alarm is in §7.13.

### 7.4 Objectives and the mission director
Sidecar `objectives` run in **stages** (same stage = together; next stage when the required ones
are done). Types: `exterminate` (all, a `tag`, or a `count`), `boss`, `escort`, `defend` / `hack`
(terminal + `time`, `waves`, `wave_every`, `presence`), `hold` (zone + `time`), `unlock`
(`color`), `destroy` (`tag`), `collect`, `reach` (exit or `trigger`), `survive` (`time`), `talk`
(`npc`), `interact` (`spot`), `switch` (`wire`, or several `wires`, §10.11), `event` (any Story event, `match`, `count`), `way_in` (inside by any of a level's ways, §10.19),
`unseen` (nobody finds you out, or with `"what": "alarm"` the alarm never rings; `most` times; settled when the mission ends, §7.13). `optional`, `watch`
(run from the start, count at its stage), `waves` (wave after wave without an end, §7.14), `script` (your own ObjectiveBase), and where it is, if the
game can't tell by itself: `at`, `area`, `guide` (§13.8). Also `waves`,
`response_eta`, and `radio`: lines, dialogues, waves, flags or a piece of the `map` (§13.8) fired on `start`,
`objective:<id>`, `stage:<n>`, `trigger:<id>`, `area:<id>` (walked in), `cleared:<id>` (everyone there
is down), `switch:<wire>` (turned on), `time:<s>`, `enemies_left:<n>`, `phase:<enemy>:<n>` and `plate:<enemy>:<left>` (§7.12), `down:<companion>`, `alarm` and `quiet` (§7.13), `wave:<n>` and `cleared_wave:<n>` (§7.14), `hack_start`, `complete`, `fail`. Waves arrive at the `W`
markers of the area the player is in, if it has any, and wait while a cutscene plays. `"wire": "gate"` on a radio row turns
that wire on, `"!gate"` off; on an objective it does so once that is done.

### 7.5 NPCs and escorts
`N` cells talk (dialogue trees), sit or wander; `H` cells are escorts that follow once freed,
cower under fire and must reach the exit. Rows in `game/defs/npcs.gd`.

### 7.6 Elevators and AI (optional hook)
Companions, escorts and arena bots use elevators (§10.10) by themselves. **Enemies don't** unless the
level sidecar sets `"ai_elevators": true` or the project setting `bert_forge/ai_elevators` is on;
then they come after you by elevator too: they call the car, wait beside its doors, and ride it.

### 7.7 Many enemies at once
An enemy is asleep while the player hasn't reached its area (§10.8), or while it's idle and more than
60 m away: no senses, no path finding, just a look a few times a second at whether to wake up. So a
level can hold a couple of hundred enemies as long as they aren't all after you at once; dozens
hunting together is what costs frames.

### 7.8 Checkpoints (`forge/missions/checkpoint.gd`)
Dying offers "Back to the checkpoint" as well as a restart. One is saved when a new stage begins, on
entering an area (unless it says `"checkpoint": false`) and on a `;` cell with `"checkpoint": true`.
Sidecar `"checkpoints": false` turns them off for a level. It remembers where you stood, your weapons,
ammo, armour, keys and at least half your health; which enemies are down, doors unlocked, terminals,
targets and windows broken, triggers and radio lines used, escorts freed, and how far each objective
is, and in a level for sneaking which lamps are out and how quiet you've been. Something of your own joins in by having `save_state() -> Dictionary` and `load_state(d)`; return
`{}` when there's nothing to remember. The last one is also kept on disk: "Continue" on the Missions page.

### 7.9 Campaigns (`forge/missions/campaign.gd`)
`CAMPAIGNS` in `game/defs/quests.gd` puts missions in a row: `{name, missions [ids], carry, free, desc}`.
Each opens the next, the end screen offers "Next: ...", and the Missions page shows how far you are, best
times and "Start over". `carry` brings weapons, ammo and armour along; `free` opens them all at once.
Progress is in the slot's `campaign.dat` (§13.11), apart from the story's save. `Campaign.is_done(campaign, mission)`,
`upcoming(campaign)` and `best(mission)` are there for your own screens.

### 7.10 Experience and upgrades (`forge/missions/progress.gd`)
A game whose `upgrades` table has rows has them; without rows there's no experience, no bar and no menu.
Kills, objectives and won missions earn experience (`XP`), levels give points (`LEVELS`), and points buy
upgrades: on the end screen, on the main menu, or wherever the story opens the screen (`UpgradesUI.open()`,
the dialogue action `["upgrades"]`, a `?` cell with `"action": "upgrades"`).

```gdscript
const LEVELS := {"first": 100, "more": 60, "max": 20, "points": 1, "shared": false, "respec": true}
const XP := {"minion": 8, "miniboss": 35, "boss": 120, "objective": 30, "optional": 50, "mission": 80, "again": 0.5}
const UPGRADES := {
	"vest": {"name": "Plated vest", "group": "Body", "ranks": 3, "cost": [1, 1, 2], "add": {"hp": 15}, "desc": "..."},
	"reload": {"name": "Quick hands", "group": "Guns", "ranks": 3, "weapons": {"*": {"reload": -0.1}}, "desc": "..."},
}
```

| Key | Does, once per rank |
|---|---|
| `add` / `mult` / `set` | changes the character's row (§8.1) or its movement (§4.1): an amount, a share, a new value |
| `weapons` | shares on weapon rows, by weapon, by type (`hitscan`), by ammo (`shells`) or `"*"` for all |
| `abilities` | the same for ability rows |
| `give` | `{"weapons": [ids], "ability": [id, slot]}` in the starting kit |
| `perk` | an ability script that runs without a slot (`game/abilities/second_wind.gd`) |
| `ranks`, `cost`, `money` | how often, and the price in points (one number, or one per rank) and in story money |
| `level`, `needs`, `who` | from which level, after which other upgrade, for which characters |

`first` is the experience for the second level and `more` what each one after takes on top; `shared` gives
everybody one level together; `again` is the share for a mission won before. The story keeps its own book in
its save; everything played from the Missions page shares the slot's `progress.dat`. Quests can reward `xp` and
`points`, and so can dialogue (`["xp", 50]`, `["points", 1]`).

### 7.11 Companions (`forge/actor/companion.gd`)
`game/defs/companions.gd`: `COMPANIONS {id: row}` and `MAX`. An id is a character's: their body, weapons and
abilities, driven by a `CompanionBrain`. They keep close, fight what fights you, climb, swim, and catch up by
themselves when they've lost you. They set off no triggers, take no pickups, and nobody's shots hit a friend.
Down, they get up after a while (`gets_up`), sooner if you go and help.

- *Row:* `character` (if the id isn't one), `name, damage` (0.6 of a player's), `skill` (0 to 2), `near`,
  `leash, gets_up, lines` `{join, fight, down, up, wait, come, go, leave: [...]}`, and anything of the
  character's row to have differently.
- *On a mission:* `"companions": ["mox", ["ida", "juniper"]]` in the sidecar; of a list in the list the first who
  isn't the one being played comes. `false`: nobody may. In the story the ones who joined come as well.
- *Joining:* dialogue actions `["join", id]` and `["leave", id]`, conditions `with` and `without`. An NPC with
  `"companion": id` in its row (or its cell's `opts`) isn't standing there while they're with you; joining in a
  mission, they get up and come along.
- *Orders:* the `command` key sends them where you look or at whom, held down it calls them back. Off for a
  game without companions.
- Story events `companion_joined`, `companion_down`, `companion_up` `{id}`; the radio's `down:<id>`.

### 7.12 Special moves and boss phases (`forge/enemies/enemy_move.gd`)
`moves` in any enemy's row are attacks bigger than its gun that you can see coming: the enemy rears up, the
ground shows where it will hit, and stunning it in time calls it off (`"steady": true`: it doesn't).

| Move | Is |
|---|---|
| `slam` | the ground around it: `damage, radius` |
| `charge` | a run in a straight line, stunned if it ends at a wall: `length, speed, width, stun` |
| `leap` | a jump to where you are: `radius, air` |
| `barrage` | shells on and around you: `count, gap, fuse, spread` |
| `volley` | rings or fans of shots: `count, arc, times, gap` |
| `summon` | a wave: `count, kinds` |
| `beam` | a beam that turns after you, slower than you can run round it, and ends at walls: `damage` (a second), `lasts, turn` (rad/s), `wide, color` |
| `pulse` | a shell of light that throws everybody near it away: `radius, damage, throws` (m/s) |
| `seekers` | rockets that come after you and can be shot down: `count, gap, projectile` (what's different from `EnemyMove.SEEKER`) |

Every one has `every` (seconds between), `first` (seconds into the fight), `range [near, far]`, `windup` and
`recover`; the standard numbers are in `EnemyMove.NUMBERS`. One of your own is `{"script": path}`, a script that
extends `EnemyMove` and overrides `wind_up()`, `act()` and `strike()`.

`phases` change a boss as its health goes down, each at a share of it:
```gdscript
"phases": [
	{"at": 0.66, "name": "The Warden, off its leash", "say": "I have found the switch.", "speed": 4.6,
		"moves": [{"move": "charge", "first": 1.5}, {"move": "slam"}], "wave": {"count": 2, "kinds": ["skitter"]}},
	{"at": 0.33, "tint": "#ff7090", "guard": true, "wave": {"count": 3, "kinds": ["trooper"]}, "event": "warden_last"}]
```
Any key of an enemy's row can be in a phase and counts from then on. Besides: `pause` (seconds it stands there,
untouchable, 1.2), `say` (over the radio), `shove` (how hard it pushes you away), `wave` (a name from the sidecar,
or `{count, kinds}`), `guard` (it can't be hurt while that wave lives) and `event`. One hit never skips a phase.
The boss bar has a mark at each. Others hear of it by the story event `boss_phase {kind, tag, phase}`, the radio's
`phase:<kind>:<n>` and `Enemy.phase_changed`; the phase it starts in is 1.

**A boss to build on.** `plates` cover any enemy on its feet with pieces that have health of their own (`BossPlate`). While one is on,
hardly anything gets through to the one behind them, and its bar stays grey; shot through, they fall off, one by one, each with a moment in
which it's stunned. With the last of them it changes, as in a phase. Together with `beam`, `pulse` and `seekers` that is the whole of the
Custodian's fight out in space (`SpaceKeeper`, §10.19), on the ground: something to shoot off, something to hide from, something to get
away from, something to shoot down. The Duty Officer (`game/defs/enemies.gd`) is made of nothing else; copy its row and change it:
```gdscript
"moves": [{"move": "seekers", "first": 3.0}, {"move": "beam", "first": 7.0}, {"move": "pulse", "first": 2.0}],
"plates": {"prop": "officer_plate", "hp": 220.0, "shelled": 0.06, "stun": 1.2,
	"at": [[0, 1.72, -0.66, 0], [-0.8, 1.95, -0.2, 40, 0.8], [0.8, 1.95, -0.2, -40, 0.8]],
	"bare": {"say": "You will be invoiced for that.", "speed": 4.8, "moves": [{"move": "beam", "first": 5.0, "turn": 0.55}, {"move": "pulse"}], "wave": {"count": 2, "kinds": ["usher"]}}},
```
- `at`: where each of them sits, `[x, y, z, turned by, times as big]` in metres from the enemy's feet; it faces -z, and a positive angle turns to the left.
- `prop` is what one looks like, with its front towards +z like every prop; without one it's a plain `box [w, h, d]` in `color`.
- `shelled`: the share that gets through while one is on (0.1). `hp` is for each of them, and follows the difficulty.
- `bare`: any key of the row, from then on, and `say` and `wave` as in a phase. It counts after the last plate; `phases` go by its own health, so they come later.
- Others hear of it by the story event `boss_plate {kind, tag, left}` and the radio's `plate:<kind>:<left>`.

Give such a fight pillars to hide behind, 15 m and more to run, and something to pick up at the edges.

### 7.13 Sneaking (`forge/level/stealth.gd`)
**In every level** an enemy who doesn't know you're there needs a moment to notice you if you crouch, longer from far away and out
of the corner of an eye, and can be taken down from behind with the key for using things. **A level made for it** has
`"stealth": true` in its sidecar (a tick in the editor's Settings), and there everything counts:

- *Sight:* it takes time to be noticed standing up as well. An arc round the crosshair points at whoever is noticing you and fills up;
  half full, they come and look. Losing sight of you empties it.
- *Light:* in the dark they see less far and take longer. The eye at the bottom of the screen shows how well lit you are. Hanging lamps (`l`)
  can be shot out, and a wire can switch them off (§10.11).
- *Noise:* walking is heard a room away, running twice as far, creeping not at all. A pebble (`{key:throw}`) lands where you like, and whoever
  hears it goes to see. Shots are heard as they always are.
- *Telling the others* takes them a moment (`shout`). Whoever is stopped before that has told nobody. If there is an alarm in reach,
  one of them runs for it.
- *Bodies* stay. A guard who sees one looks for you, and rings the alarm. You can pick one up, slowly, without your weapons, and put it
  down where nobody looks.
- The first shot at somebody who doesn't know you're there does twice the damage. Guards without a route look about at their post.

| Number | Everywhere | For sneaking | |
|---|---|---|---|
| `notice` | 0 | 1.0 | seconds to notice somebody standing in the light 15 m away |
| `crouched` | 1.0 | 0.9 | as many more if they crouch |
| `sight` | 1.0 | 0.62 | share of the enemy's own `sight` |
| `low_sight` | 1.0 | 0.75 | and of that, for somebody who crouches |
| `dark` | 1.0 | 0.3 | and of that, in complete darkness |
| `steps` | 0 | 7.0 | metres from which walking is heard |
| `surprise` | 1.0 | 2.0 | damage to somebody who doesn't know |
| `shout` | 0 | 1.4 | seconds until they've told the others |
| `takedown` | true | true | from behind |
| `bodies`, `lamps`, `pebbles` | false | true | found and carried; shot out; thrown |
| `search` | 14 | 20 | seconds they look for you |
| `alarm` | 45 | 45 | seconds it rings |

*To change them:* for one level, `"stealth": {"dark": 0.2, "shout": 2.0}`; for the whole game, `STEALTH` in the manifest, with
`"sneaking": {...}` for the second column, `"everywhere": true` to make every mission one of these, and `"lines"` for what guards say
(`wonder, lost, shout, body, alarm`). *Characters:* `steps` and `noise` multiply how far their steps and guns are heard; the sample sells
both as upgrades (*Soft soles*, *Silencer*). *Enemies:* `"takedown"` in a row is `true`, `false` or the share of health it takes. By itself it
works on minions that aren't machines or armoured. *Difficulty* has a part for it, `foe_notice` (§13.10).

**Rounds.** Options of an enemy cell, drawn with T in the editor (§11.5): `"stops": [[4, 0], [4, 3]]` (cells from its own, a third number
is storeys up), `wait` (seconds at each, 2), `travel` `"back"` (there and back) or `"round"`, `pace` (share of its speed, 0.4). `"still": true`
stands and never turns. Called away, they take it up again afterwards.

**Cameras** (`watch_camera.gd`) are rows in the sidecar's `props`, on a wall or a ceiling:
`{"camera": "sweep", "pos": [40, 3.3, 16], "yaw": 90, "sweep": 40, "period": 9, "range": 13, "fov": 40, "tilt": 24, "time": 1.3, "on": "!cut", "wire": "seen"}`.
`"still"` doesn't turn. It shines on what it sees: green, yellow while it makes sure, red when it has. Being low or dark is no help,
being out of its light is. Then the alarm rings, and its `wire` is on for as long. It breaks when it's shot, sleeps after a pulse, and works
while `on` says so.

**Alarms** (`alarm_panel.gd`): `{"alarm": "panel", "pos": [27, 1.4, 56], "wire": "bells"}` on a wall. While it rings everybody looks for you, the
countdown is on the HUD, its `wire` is on (gates that shut, lamps, a door that opens somewhere), the radio plays `alarm` and at the end `quiet`,
and a level with `response_eta` sends its squad. In these levels shots alone don't. The player can turn it off at any panel, cut one beforehand, or shoot it.

*In code:* `level.stealth` has `seen, takedowns, bodies_found, alarms, alarm`, the signals `noticed`, `alarm_changed` and `body_found`, and
`ring(at)`, `stop_alarm()`, `light(point)`, `put_out(lamp)`. Story events: `takedown {kind, tag}` and `body_found`. The results
screen says how it went.

The sample's `after_hours` has all of it, and `stealth_test` plays it from the back door to the car. Two rooms to take from: *Camera hall* and
*Office at night*.

### 7.14 Waves, points and what they buy (`forge/missions/wave_game.gd`, `forge/level/buy_spot.gd`)
A level with the objective `{"type": "waves"}` is a game of its own: wave after wave, each bigger and tougher than the last, until everybody
is on the floor, or they've found the way out. The wave they got to is the score, and the best one is kept. Alone, with companions or online (§16.4) it's the same level.

```json
"objectives": [{"type": "waves", "bosses": ["warden"], "kinds": ["skitter", {"kind": "gunner", "from": 4, "share": 1.5}]}]
```

`kinds` says who comes: an enemy's id, or a row with the first wave they're in (`from`) and how many of them there are beside the others
(`share`). Without it every ordinary enemy of the game may come. `bosses` take turns. Enemies step out at `W` cells: one from where the
players are a short way off on foot (`GridLevel.way_length()`), not too near, and round a corner if there is one. So a `W` in a part of the level that is still shut
sends nobody until its door is open. A boarded window counts as a detour of five cells. Whoever gets lost comes in again somewhere better.

The numbers are `WaveGame.RULES`. An objective can have its own of any of them, and `RULES` in the manifest's **`waves`** table changes them
for the whole game:

| | |
|---|---|
| `first`, `break` | seconds before the first wave (10) and between two (24) |
| `count`, `grow`, `most`, `at_once` | how many come first (6), how many more each time (1.7), and at most in a wave (60) or on their feet together (14) |
| `every`, `hurry` | seconds between two of them (1.3), and how much shorter that gets (0.06) |
| `health` | tougher by this share each wave (0.05) |
| `players` | a wave is bigger by this share for every other player (0.55) |
| `boss_every`, `until` | a boss every so many waves (5); the last wave, or 0 for no end |
| `round_from`, `round_every`, `rounds` | the first wave that's different (3), then every so many (3; 0: none), and which of them there are (all) |
| `drop`, `drops` | how likely somebody leaves a power-up (0.025, more so the longer nobody has), and how many there may be in a wave (3) |
| `recover`, `recover_after` | health a second that comes back by itself (9), and after how many seconds without being hurt (5) |
| `start`, `hit`, `kill`, `headshot`, `melee`, `help`, `cleared` | points: to begin with (500), and for what they do (10, 50, 30 and 30 on top, 100, 50) |
| `trap`, `plank`, `planks` | points for each one a trap of theirs gets (25), for a plank put back (10), and how many of those a wave pays for (12) |
| `boss_mends` | once a boss's wave is over, every window and doorway is boarded up again by itself, and nobody is paid for it (true) |
| `music` | tracks of its own: `{"rest": "list:dread", "wave": "list:siege", "boss": "list:boss"}`. `rest` is a build-up that reaches its highest point exactly when the next wave comes. What isn't there is the level's music as anywhere else ({}) |

The difficulty's wave sizes and enemy health count as well (§13.10). The radio can wait for `wave:<n>`, `cleared_wave:<n>`, `round:<id>` and `goal:<id>` (a goal has begun).

**Waves that are different** (`forge/missions/wave_rounds.gd`) take turns, and never fall on a boss's wave:

| `rounds` | |
|---|---|
| `rush` | only those who bite and hit: half as many again, quicker, weaker, and all at once |
| `line` | only those who shoot, from wave 4 on |
| `blackout` | the lights are out until it's over (§10.18), and points are worth half as much again |
| `elite` | a third as many, and every one an elite, from wave 6 on: 2.6 times the health, hits harder, wears a crown. Points as in the dark |

`ROUNDS` in the `waves` table changes a row or adds one: `who` (`"melee"`, `"ranged"` or a list of ids), `count`, `health`, `at_once`, `every`, `speed`, `elite` (the share of them), `dark`, `weather`, `pay`, `from`,
with a `name` and a `hint` for the banner; `"off": true` takes one away. A round nobody of the level's `kinds` fits isn't played. Whoever falls last in one leaves a power-up. An elite anywhere else: `"elite": true` in an enemy's options.

**Power-ups** (`forge/missions/wave_boons.gd`) lie where somebody fell, for 26 seconds. Whoever walks over one has it for everybody: `double` (points, 30 s), `fury` (one hit is enough, 20 s; bosses and elites take twice as much),
`full` (every gun loaded), `clear` (everybody who's up drops), `mend` (boards and health), `sale` (half price, 30 s). They're rows too, a game's own in `POWERUPS`: `time`, `points`, `damage`, `price`, `fill`, `heal`, `armor`, `mend`, `clear`, `bounty`, `share`, `glyph`, `color`.

**Goals.** Other objectives (§7.4) beside the waves are things to do meanwhile. Nobody has to, they stand on the screen in grey, and there's something in it for whoever does:

```json
{"type": "switch", "id": "power", "text": "Restore the power", "wire": "power", "wave": 2, "pay": 1000},
{"type": "hold", "id": "pool", "text": "Hold the pool", "zone": "pool", "time": 20, "after": "power", "within": 2, "again": 4, "pay": 750, "boon": "double"},
{"type": "reach", "id": "out", "text": "Get out", "after": "van", "ends": true}
```

`wave`: not before that one. `after`: when that goal is done. `within`: so many waves, then it's gone, and `again`: back so many later. `pay`: points for each player, `boon`: a power-up. **`ends`**: the way out. The game is over and won, and
the menu remembers that they got out. Discs of zones and exits only show while there's something to do there. The van in `no_vacancy` is a chain of four: power, three things to find, a place to hold, and off they go.

**Buying points** are rows in the sidecar's `props`, with their back to a wall:

```json
{"sell": "weapon", "id": "shotgun", "price": 1200, "pos": [16.5, 0, 3.1], "yaw": 180}
```

| `sell` | What they get | Price if the row has none |
|---|---|---|
| `weapon` | the gun `id`; whoever holds it already gets its ammunition for half | the weapon's `price`, or 1000 |
| `ammo`, `health`, `armor` | every gun filled up; patched up; a vest | 400, 250, 500 |
| `random` | a gun they don't have; they find out which | 950 |
| `perk` | the perk `id`, until the game is over | the perk's `price`, or 1500 |
| `wire` | turns on `wire` for everybody (§10.11): a door, a lift, a light. Then the point is gone | 750 |
| `upgrade` | a workbench: the gun in hand becomes its next mark, II and then III | 2500, then 5000 |
| `trap` | turns `wire` on for `for` seconds (20), then has to rest for `rest` (35). What's killed on that wire meanwhile pays a little | 1000 |

`name` is what stands on it, and with `"needs": "power"` it's dead until that wire is on. Everybody pays from their own points (`ForgePlayer.score`, `earn(points)`). In a level without waves the points are shut.

**Marks** are the workbench's tiers (§16.5): `"rifle@mk2"` hits 1.9 times as hard and holds more, `"rifle@mk3"` 3.2 times, and both glow. `Tiers.MARKS` are the numbers, a game's own go into `MARKS` of its weapons table,
`"marks": false` in a weapon's row leaves it as it is. Whoever sells the gun knows it by any mark.

**Boards** (`forge/level/boards.gd`) go across a gap one cell wide: `{"boards": 6, "pos": [4.5, 0, 12], "yaw": 0}`. Enemies who want through pull the planks off one by one, shots go between them, and whoever holds the use key puts them back for a few points.
With `"window": true` there's a sill: enemies climb in over it, players never get out that way. In a doorway a player's punch or blade takes a plank off, so nobody shuts themselves in. The way to build a level for this: `W` cells in a
ring outside, and windows all round. The opening is 2.8 m high: an enemy with more `height` than that doesn't fit. Keep furniture out of the straight way from a window into the room. A trap needs something on its wire: a **lightning gate** (§6.11), spikes, anything that hurts.

**Perks** are `PERKS` in the `waves` table: `name`, `price`, `desc`, `glyph` and `color` of its cabinet, and what it does, in the words of an upgrade
(§7.10): `add`, `mult`, `set`, `weapons`, `abilities`, `perk`.

**Down, and helped up.** In waves with somebody at your side, and always online, whoever runs out of health goes down first: they can look about and crawl
a little while their time runs out. A friend who holds the key for using things beside them gets them up again. Companions do that by themselves, and can be helped
the same way. When nobody is left standing it's over. `"downs": true` in a level's sidecar has it in any mission with companions; the times are in `Coop.RULES` (§16.4).

The sample has two. `graveyard_shift` (voxels) starts in one room of a depot with four more to open up; `no_vacancy` (Chibi no Americano) is a motel on three storeys round a pool, with the night staff at the windows. Both have the power to restore and a
way out. `waves_test` plays a small level of its own, and checks that every buying point and every window in the sample can be got at. With `--autoplay` a bot plays that knows what waves are about (`forge/missions/wave_bot.gd`): it buys, boards up and goes after the goals.

### 7.15 Warmth, food and water (`forge/actor/survival.gd`)
Optional, and off unless somebody asks: `"survival": true` in a level's sidecar, or `const SURVIVAL := {"everywhere": true}` in the manifest for
every mission. Then three small rings over the health bar say how cold, hungry and thirsty the player is, with the degrees where they stand.

**It should be felt, and not nag.** Each of the three goes through two stages. First they're a little slower, and health that comes back by itself (§7.14) stops doing so;
that's a line on the screen, and frost or a haze of heat at its edges. Only at the very end does it cost health, and never the last of it.

- **Cold and heat** build up while it's colder or warmer than comfortable where they are, and go again in a place that's comfortable. How warm it is: the weather's
  degrees outside, the level's indoors (§10.14), a fire close by, minus wet clothes. Rain and water make them wet, and a fire dries them.
- **Food and water** run down by themselves; heat makes thirsty.
- **What helps:** a fire, a stove, a roof, and items with the effects `hunger`, `thirst` and `warmth`. Whoever needs what they find eats it on the spot, and keeps it
  otherwise: the inventory opens in missions that have this. A prop with `"interact": {"prompt": "Drink", "action": "drink"}` is a tap: it fills the water up.

`Survival.RULES` are the numbers. The manifest's `SURVIVAL` changes them for the game and `"survival": {...}` for a level:

| | |
|---|---|
| `warmth`, `food`, `water` | which of the three there are (all) |
| `comfort` | the degrees between which nobody minds ([5, 32]) |
| `chill`, `thaw` | seconds from fine to freezing at 20 degrees less than that (110), and back by a fire (14) |
| `food_lasts`, `water_lasts` | seconds from full to empty (1500, 1000) |
| `start` | what they begin a level with (`{"food": 80, "water": 80}`) |
| `low` | under this, food and water are felt (25) |
| `hurts`, `least` | health a second at the very end (1.2), and what is always left of it (15). `"least": 0` kills |
| `wet` | how many degrees colder wet clothes are (9) |

**Fires** are props. In a prop's row, `"warm": {"range": 5, "degrees": 45}` makes it one to stand by, and `fire` gives it flames:
`{"lit": true, "y": 0.3, "wide": 0.28, "high": 0.8, "range": 9, "color": "#ff8c33", "smoke": true}` (`range` is how far its light goes, and the smoke is
seen from far away). `"lit": false` where one stands, a tick in the editor's inspector, leaves it for the player to light. A downpour puts out what burns in the open.
The sample has a campfire, a burn barrel and a heater.

**People differ:** `cold`, `heat` and `appetite` in a character's row or an upgrade (1 is like everybody, 0 doesn't feel it).

**The player has the last word.** *Settings → Difficulty → Cold, hunger and thirst*: off, gentle (slower, and never costs health), normal, hard. It's
offered in levels that have any of this, and in the main menu if the game sets `"offer": true` or anything else in `SURVIVAL`.

In a story (§15) they arrive as hungry and thirsty as they were in the hub, and go back as they are. Checkpoints keep all of it, but whoever comes back to one isn't on
their last legs. Online everybody has their own. The Story event `need` (`{"what", "stage"}`) says when one of them gets better or worse.

---

## 8. Characters and abilities

### 8.1 Profiles (`game/defs/characters.gd`)
`name, role, style, color, body (model), rig, desc, gauge, hp, armor (× damage taken), speed,
melee, kick, steps and noise (how far their steps and guns are heard, §7.13), signature, start_weapons, start_weapon, start_pair, abilities [5 ids]`, movement
overrides (§4.1), flags `charge_jump, dodge_roll, kick_push, melee_armor, synth_bonus, camera`, and `fists` (§6.7).
Each character keeps its own state (`Game.state_for(id)`).

### 8.2 Ability rows (`game/defs/abilities.gd`)
`name, glyph, color, cooldown, active, toggle, passive, cost, charges, script`. Its picture is a recipe
in `ability_icons.gd` (§13.1); `glyph` letters stand in until there is one.

### 8.3 Hooks (`AbilityBase`)
`use()`, `release()`, `tick(real)`, `info()`; overrides `move_mult`, `damage_mult_vs`,
`damage_taken_mult`, `on_kill`, `on_hit`, `on_damaged`, `on_lethal`, `on_enemy_kick`,
`on_jump_pressed`, `gauge_drain`, `wants_reflex`, `hides_player`, `pose_fp`, `pose_tp`, `bot_would(metres)`
(would a bot use it now, with somebody that far away?); helpers `ready_to_use`, `pay`, `start_cooldown`, `start_active`.

To build abilities from, all of them online too:

| | |
|---|---|
| `Decoy.put(player, count, seconds, damage)` | copies of somebody, who hop round the spot where they stood. Enemies and bots take them for the real one; the first hit sends one up in smoke, which hurts and knocks over whoever is close by |
| `FistStorm.start(player, reach, seconds)`, `.finish(player, reach)` | a cone full of fists, and one as big as a door. Only the picture and the sound; hitting is up to you. Tell the others with `send_built("fists", [id, reach, seconds])` and `"last_fist"` |
| `Fx.smoke(node, pos, dir, amount, size, speed)` | smoke in balls: more than ten go off in all directions, fewer are breathed out. `send_built("smoke", [pos, dir, amount, size, speed])` |
| `player.weapons.box(seconds)`, `.take(row, seconds)`, `.let_go()` | both hands busy as bare fists, or with something at the mouth (§4.15); and before the time is up |

`send_built` is `PlayScene.here.send_built(what, [...])`, where there is a `PlayScene.here`; `id` is `PlayScene.id_of(player)`. `Decoy.put` does it by itself.

`player` can be a bot fifty metres away. So sounds of the hands go through `Sfx.by(player, key)`, never `Sfx.play()`, and shaking and
stopping the picture through `Game.shake(0.3, player)` and `Game.hitstop(0.05, player)` (§13.2, §6.9).

`Sensed.mark(who, seconds, color)` shows somebody through walls as a coloured figure: only while
they're out of sight, never in a cutscene. The sample's Instinct uses it.

### 8.4 Sample roster
Vanguard (twin sidearms, frag, dash, adrenaline, incendiary flask, overwatch), Phantom (blade,
knives, cloak, deflection, dodge roll), Striker (hammer, charged jump, ground slam, bloodrush,
instinct), Engineer (arc staff, EMP, sentry, barrier, haymaker, anti-machine bonus), Courier (SMG, knives, dash, dodge roll),
Marshal (rifle, scattergun, overwatch, barrier) and Drunken Master, who is Bert, an oni who boxes: a gourd (up to five cups, each worth a fifth more to his fists;
it wears off), a stagger step with a harder blow after it, fire breath that costs a cup, a barrel roll that bowls people over, and the fists themselves.
Bun-Fu Master, who is Orbit, a rabbit: a quick smoke that heals, a hop as if on the moon (twice, and on for as long as the key is down), five seconds of fists in a cone, three more of himself,
and people as something to jump off: a shove for them, higher for him, and a hop back.

---

## 9. Voxel art

### 9.1 Authoring
MagicaVoxel `.vox` files (first model; MATL emission / roughness / metal carry over). Paint them by
hand, or from code with `VoxWriter` (`game/tools/gen_items.gd` in the sample). People and robots are painted by
`FigurePainter` from descriptions (`game/tools/gen_characters.gd`).

### 9.2 Scale
Characters 0.03 m (realistic rig) or 0.031 m (chibi rig) per voxel; weapons 0.012; props 0.05.

### 9.3 Loader
Face-culled meshes with baked per-vertex AO; one shared material; cached per path / size / origin.

### 9.4 Shader
`voxel.gdshader`: vertex colour × AO, emission / roughness / metal from UVs, per-instance
`hit_flash`, `tint`, `fade` (dithered see-through for the third-person camera).

### 9.5 Rigs
A rig JSON splits one `.vox` into 10 parts by region boxes (`head, torso, arm_l/r, forearm_l/r,
leg_l/r, shin_l/r`) with pivots and parents, plus sockets (`hand_r`, `hand_l`). First matching
region wins. Any model drawn inside a rig's regions animates (procedural idle, walk, run, aim,
crouch, sit, talk, slash, cast, flinch, death) and ragdolls for free. First-person arms are cut
from the same model automatically. Two rigs ship: `realistic.rig.json` (36×66×20) and
`chibi.rig.json` (34×64×22). Add your own by copying one.

Robots painted with `FigurePainter` (`game/defs/gen_characters.gd`) can wear something: `bow`, `waistcoat`, `sash`, `epaulettes`, `cap` and `peaked` (an officer's), each a colour, and `badge`.

### 9.6 Level surfaces
`pixel_surface.gdshader` paints walls / floors / ceilings at 16 texels per metre with procedural
patterns: 0 concrete, 1 tiles, 2 planks, 3 brick, 4 lab panels, 5 tread plate, 6 grate, 7 carpet,
8 hazard stripes, 9 padding, 10 checker, 11 corrugated, 12 ceiling panels, 13 grass, 14 dirt,
15 clapboard (drawn look only, §9.7).
Add a pattern as a new `if pattern == N` branch.

### 9.7 Chibi no Americano
The third art style next to the two voxel ones: big heads, small faces that act, thick warm ink
lines and two flat tones per colour, like a hand-coloured cartoon that got up and walked. Models
aren't files; they're **recipes** in data tables, built into smooth inked meshes at load. No
modelling tool, no add-on, no textures.

**Style rules.** Keep to these and new characters sit next to the sample cast:
- *Proportions.* Head and hair are about a third of the height. Boxy-round head, large ears,
  narrow shoulders, chunky mitten hands, big boots with the trousers bagging over them.
- *Ink.* One warm near-black outline (never pure black), thick outside, thin tapered strokes
  inside. A few folds at elbows, knees and waist; no texture, no hatching.
- *Colour.* Two flat tones per material, lit and shade, both picked by hand. Shade shifts hue
  (yellow to brown, red to plum), it doesn't just darken. Three or four colours per character plus
  skin and hair, one of them loud.
- *Faces.* Tall oval eyes with no whites, flat brows, a one-stroke mouth, no nose. The brows do
  the acting.
- *Hair and clothes* are single volumes with a few big points, not strands. Every character should
  read from their outline alone.
- *Movement.* Feet land flat, arms swing against the legs and rest clear of the body, hair and cloth
  trail a moment behind.

**Bodies** (`game/defs/bodies.gd`, registry `bodies`). One recipe per body:

| Key | What it sets |
|---|---|
| `build` | `height, head, shoulders, girth, torso, legs, arms, arm_width, fore_width, hands, feet, stance` (how far apart the feet are), `jaw` (how broad the lower half of the head is), all 1.0. Hands far bigger than others' hold bigger guns (`BodyUtil.gun_for`) |
| `colors` | name -> `"#lit"` or `["#lit", "#shade"]` |
| `face` | `eye_x/y/w/h, brow_len/thick/gap/tilt, mouth_x/y/w/thick, lash, blush, stubble, freckles`; `iris` (a coloured eye with a pupil instead of a plain one), `lid` (how far the upper lid hangs, 0 to 1), `lid_tilt` (its outer end lower or higher), `pupil`, `brow_color` (bushy brows in that colour), `nose`, `nose_y` (a small one, for animals) |
| `ears` | for others than round ones: `{"kind": "pointed", "length", "lift", "back", "inner"}`, or `{"kind": "rabbit", "length", "width", "lean", "back", "apart", "turn": [right, left], "inner", "sway"}` |
| `hair` | `color, volume, top, edge` (hairline, `[[degrees, height, point]...]`), `locks`, `puffs` (balls `[degrees, height, radius, how far out]`, or eggs with combed lines `{at, size, turn, lines}`), `braids`, `hang`, `sway`. With `from` (where it begins, like `edge`) it's a ring of hair round a bald head that runs into a beard: `bulge`, `taper`, `strokes` |
| `wear` | `[[piece, {options}]...]` from the inside out |
| `ink, sway, arm_out, moods` | optional: outline colour, how much cloth trails, arm rest angle, changed expressions |

Pieces: `shirt, trousers, legs, skirt, jacket, boots, gloves, collar, belt, panel` (aprons, bibs),
`strap, bag, scarf, buttons, badge, bow, tie, hat` (`cap, beanie, helmet, brim, paper, pillbox, toque`), `glasses` (round or `square`), `moustache, beard, horns, tusks, strays` (single hairs), `sneakers` (with socks), `patch` (on a sleeve or a trouser leg), `tufts` (at the cheeks), `tail`, `line, raw`. A `collar` can be a `hood`, and `gloves` with `tips_color` have no fingers (`hem_color`: their edges, in first person). Each is a
`wear_` function in `americano_body.gd`; add one there for a new kind of garment. Angles go round
the body: 0 front, 90 its own left, 180 back.

Use a body by its name wherever a model name goes: `"body": "mox"` in `characters.gd`,
`"model": "dot"` in `npcs.gd` or `enemies.gd`. No rig is needed. `AmericanoCharacter` extends
`VoxelCharacter`, so animation, sockets, ragdolls, first-person arms, fades and flashes all work, in
any level, next to voxel characters.

**Moods.** `set_mood(name)`: `happy, laugh, smug, angry, determined, sad, worried, surprised,
scared, hurt, tired, asleep, bored, tipsy`, or `""`. Cutscenes use `["mood", ACTOR, name]` or a line's
`mood`. Blinking and talking are automatic, fighters look determined and drunk ones drunk (§4.15).

**Props** (`game/defs/sculpts.gd`, registry `sculpts`): colours plus parts (`box, pillow, loft, tube,
line, text, row`; listed in `americano_prop.gd`). A `props.gd` row with the same name makes it
placeable.

**Guns** are sculpts too. One called `gun_` + a weapon's `model` is that weapon's drawn version, used
for drawn characters and in drawn levels: in first person, in hands, in scenes and as pickups. Point
the barrel along +z with the grip at the origin, and add `"muzzle": [x, y, z]` and, for sights to
look along or through, `"sight": height` in metres. A weapon without one keeps its voxel model.

**First-person hands** are sculpted round what they hold (`americano_hands.gd`), so tell them its shape:
`"support": {"kind", "at": [x, y, z], "half": [half x, half y, half z], "pitch"}` for the left hand, and
`"grip"` for the right if it isn't an ordinary pistol grip. Kinds: `under` a fore-end from below, `post`
or `grip` an upright handle, `cup` round the other hand (pistols), `bar` a round handle, `fist`. A gun
without `support` is held in one hand. Look with `gun_sheet.tscn -- --only=<id> --close`.

**Filling in.** Ink sits just behind what it outlines. Where something rests on a surface (hair on a
skull, a moustache, a belt) the ink would sink into it and leave a bare strip, so a garment function
passes `pen(color, ink, glow, lies)` a small `lies` distance to bring its ink forward. Sleeves never
end on the elbow, where the arm would poke out of the cuff: 0.40 and under is short, 0.72 and over is
long, and anything between goes to the nearer one. Hair rolls down to the skin along its whole edge
and carries its own line there (`AmericanoSculpt.cord`), so keep `edge` clear of the ears, and give it
points of at least 3.5 cm or none.

**The look for a level.** `"look": "americano"` in a theme or a level's sidecar draws the whole
level this way: flat two-tone walls, ink on every edge, a banded sky with flat clouds. Levels
that don't ask for it are untouched. Voxel models inside a drawn level are toned to match. The edge
ink needs the Forward+ renderer; on the others, characters and props keep their outlines and walls
go without. Theme `env` takes `drawn_sky` (true), `clouds` (0 to 1), `cloud_color`, and `stars` (0 to 1) for a night. The sky of a level is that of the first of its `themes`.

Check new work with `turnaround.tscn` (§9.8). Sample: theme `roadside`, level `americano`, bodies
`mox, bert, orbit, dot, rooster, ida, repo, bruiser`.

### 9.8 Tools
- **Model viewer:** every `.vox`, body and sculpt on a turntable, with buttons for animations and
  moods; F5 reloads files and tables. `--show=<name>` opens on a body or sculpt.
- **Contact sheets** (`contact_sheet.tscn`): `--kind=characters | weapons | props | bodies | sculpts`,
  `--only=a,b`, `--turn=<degrees>`.
- **Turnaround** (`turnaround.tscn`): `--body=<name> --show=turn | poses | moods | walk | game | close | head`,
  or `--body=a,b,c --show=lineup`; `--dark` for night.
- **Gun sheet** (`gun_sheet.tscn`): every gun in first person, at the hip and aimed, with a cross on the
  aim point: `--level=<path> --runner=<id> --only=a,b --at=x,y,z --yaw=<degrees>`; `--close` crops to the
  hands.
- **Icons** (`gen_icons.tscn`, §13.1) and **blood** (`gen_blood.tscn`, §6.9) paint their pictures again after
  a change; run `--import` afterwards.
- `gen_assets.gd` paints the sample `.vox` files.

### 9.9 Things that only stand there (`forge/vox/still.gd`)
The shaders of models have values each thing drawn may set for itself (`instance uniform`: `hit_flash`, `tint`, `fade`). Godot keeps a place in a buffer for every single thing drawn with such a shader, whether it uses them or not.
There are 16,384 places (`rendering/limits/global_shader_variables/buffer_size` / 16), and past that the output fills with *Too many instances using shader instance variables* and what comes after is drawn wrong.

So props, vehicles and what lies about are drawn with a twin of their material in which those values are fixed, and take no place: `Still.make(node)`. The biggest sample map needs 460 places for that instead of 6,600, bodies included.
Do the same with scenery your own code puts up by the hundred; it works with any shader. `set_instance_shader_parameter()` does nothing to a thing that is still: if a prop or a pickup of yours is to flash or fade after all, call `Still.wake(node)` first. Level surfaces have no such values.

---

## 10. Level format

### 10.1 Grid
`.txt`, one character per 3 m × 3 m cell, north up; storeys 4.5 m tall, separated by lines
starting with `---`; all rows and storeys the same size. Cell centre:
`((x + 0.5) × 3, f × 4.5, (y + 0.5) × 3)`.

### 10.2 Core characters (engine-owned)

| Char | Meaning | Char | Meaning |
|---|---|---|---|
| `#` | wall | `.` | floor with ceiling |
| `,` | open-air floor | `~` | open air (no floor) |
| `=` | low wall (cover) | `&` | breakable wall |
| `_` | stairwell hole | `> < V ^` | ramp up toward +x / −x / +z / −z (two cells; holes above; landing after) |
| `E` | elevator (the same cell on several storeys, §10.10) | `J` | jump pad |
| `D` | door (`opts.door` swing / slide) | `1 2 3` | locked doors red / blue / gold |
| `! @ $` | keycards | `( [ {` | windows: full / ¾ / half sill |
| `S` | player start / FFA spawn | `R B` | team spawns |
| `W` | wave spawn | `P` | response / boss spawn |
| `X` | exit (it, `Z` and `;` take `dx`, `dz`: metres off the middle of the cell) | `;` | trigger volume (`trigger`, `once`, `w`, `d`, `music`) |
| `?` | interact spot (`prompt`, `dialogue`, `action`) | `N` | NPC (`npc`, `dialogue`) |
| `H` | escort | `%` | terminal (`tag`, `unlocks`, `dialogue`) |
| `K` | destroy target (`hp`, `tag`) | `Z` | hold zone (`zone`, `w`, `d`) |
| `L` | collectible (`item`), or an item to find (`give`: its id in `ITEMS`) | `T` | training dummy |
| `O` | a place for loot in a battle royale (`loot`: rich, guns, supplies; §16.5) | `l` | hanging light (`color`, `energy`, `range`, `beat`) |
| `x` | explosive barrel | `:` | hazard (`hazard`, §6.11) |
| `|` | ladder (§10.9; a hole above it) | `'` `/` | shallow / deep water (`flow`, `hurts`, §10.9) |
| `)` | switch: lever, button, plate, target (`switch`, `wire`, §10.11) | `"` | platform: moving, crumbling, blinking, still (`platform`, §10.12) |
| `` ` `` | pit (lowest storey; further up a hole) | `\` | zipline (`to`, `both`, §10.13) |
| `h +` | health / armour | `a s * c` | bullets / shells / rockets / cells |

### 10.3 Game characters
`game/defs/level_chars.gd`: `ENEMY_FOR`, `PICKUP_FOR`, `PROP_FOR`. The engine refuses any that
collide with a core character. Prefer one character per role and the variant in `opts`. Any letter will do, also one that isn't
on an English keyboard (`é`, `ß`, `ж`).

### 10.4 Sidecar (`<level>.json`)
`name, id, mode (mission | arena | hub; room for a saved room, §11.4), themes [per storey], walls, land, runner, camera, reward, reflex,
look, env, ground, fence, marks, cutscenes, areas, checkpoints, companions, water, hints, guide, map,
clocks, wires, pit, falls, auto_lights, pickup_respawn, music, combat_music, music_zones, objectives, waves, radio,
response_eta, ai_elevators, elevators, basements, storey_names, rots {"f:x:y": n}, opts {"f:x:y": {...}}, props [{prop, pos, yaw,
collide, destructible, lit} | {light, pos, energy, range} | {grapple, pos, range, on} | {camera, pos, yaw...} | {alarm, pos, wire} |
{sell, id, price, pos, yaw} | {flag, pos}]`, stealth (§7.13), downs (§7.14), coop (§16.4), modes (§16.3), royale (§16.5), weather (§10.14), survival (§7.15).

`ground` (true or a theme id) carries the floor out to the horizon around an outdoor level, and
`fence` (true) keeps people, but not bullets, inside the map without a visible wall. In `walls`, `"storey": 2` in a row keeps it to one storey. `walls` gives the houses of a
part of the level another theme: `[{"rect": [x0, y0, x1, y1], "theme": "timber"}, ...]`, the last one that fits a cell. `land` is in §10.16. `env` changes single
values of the theme's light and sky (§10.5) for this level: `night_freight` uses it to make it night.
`areas` are in §10.8, `checkpoints` in §7.8, `companions` in §7.11, `water` in §10.9, `elevators`, `basements` and
`storey_names` in §10.10, `clocks` and `wires` in §10.11, `pit` and `falls` in §10.12, grapple points in §10.13, `hints` in §13.7, `guide` and `map` in §13.8. `look` is in §9.7; `marks` and `cutscenes` are in §15.1.

**Facing.** Everything that faces a way (spawns, enemies, NPCs, props, terminals, dummies)
faces north (-z, the top of the map) at `rot` 0, turning clockwise: 1 east, 2 south, 3 west.
Free props use `yaw` in degrees, counter-clockwise from above (yaw 90 faces west). Voxel art is
drawn facing +z, so every placeable turns its model 180° to match. The editor draws a floor
arrow for each facing placeable, also under the preview of the brush (§11.2), and shows
a compass dial in the Brush panel and the Inspector.

### 10.5 Themes (`game/defs/themes.gd`)
Per surface (`wall, floor, ceiling, roof, low_wall`): `pattern, a, b, accent, glow, grime, rough,
metal, band_h, stripes`, `scale`: how many times larger its pattern is drawn, for something seen from far off, and `plates`: over all that, plates so many metres high, no two of them quite the same, which is what one sees of it from a kilometre away; optional `ground` (a surface for floors under open sky), `pool` (one for the ground under water),
`ladder` (a colour), `water` (colours, §10.9), `elevator` (`frame, color, inside, lamp`, colours), `door`
(`color, strip, glow`), `pit` (a surface for its walls, plus `deep`, the colour it fades into, and `glow`), `platform`
(`color, planks`), `weather` (§10.14) and `look` (§9.7); `env` (sky, ambient, sun, fog, and `fog_sky`: how much of the sky the fog takes, 1 all of it); `light` (hanging-light colour). Each
storey can have its own theme.

### 10.6 Building (`GridLevel`)
Parse → mesh with one list of faces per material (`LevelMesher`; walls cull hidden faces, and of two cells that touch only one makes the surface
between them, because two in the same place flicker: between storeys it's the upper one, if it has a floor there. `mesher.doubled()` lists mistakes; for what's built of boxes, `TestKit.flickers()` does, and `longlevel_test -- --only=things` looks at all there is in the palette) → environment → entities
(doors, glass, lamps, hazards and pickups by `GridLevel.fitting`, which the editor uses too)
→ props → lights → elevators → path graph (A*, ramps link storeys) → room graph → music director. What is different when a level is wide: §10.15.

`level.pickups.near(pos, metres)` gives what lies around a place without going through all of it (`PickupMap`); null in the editor.

### 10.7 Procedural levels (`ProcGen`)
`ProcGen.generate(template, seed, size, {storeys, difficulty, hazards})`. Templates:
`warehouse` (sweep + exit), `rescue` (escort hostages back out), `hack_and_hold` (terminal +
waves), `sabotage` (destroy targets). Sizes small / medium / large / long / huge; 1–4 storeys. The
last two are made of 4 and 6 **sections**: each has its own rooms and is an area (§10.8) with a name
from the template's `places`, one door leads to the next, and some of those are locked with the card
deep in the section before, where taking it brings a wave. By the level report `long` takes about
6 minutes and `huge` about 9, more or less by half. Rooms per
storey, spanning-tree corridors, doors at wall breaks; storeys linked by ramps (entry cell, two
ramp cells and the landing cell in one room with a free lane beside; holes and landing carved
above; the corridor leaves the landing sideways) and elevator columns (extended across storeys
when possible); never sinking a hole or shaft into a corridor. Every level passes the validator
and a reachability check (exit, hostages, terminals, targets, wave spawns, and every keycard before
its door) or another seed is tried. Same seed, same level. Add a template as a new `match` branch in `_build`.

### 10.8 Areas (`forge/level/level_areas.gd`)
What makes a long level work. Sidecar `areas`, a list; where two overlap, the first one counts:
```
{"id": "cold", "name": "Cold Store", "rect": [22, 16, 42, 28], "storey": 0, "seal": true, "wave": "cold"}
```
`rect` is the first and last cell, x and y, both included; `storey` counts from 0, -1 is all of them.
- The **name** shows when you walk in, and a **checkpoint** is saved (`"checkpoint": false` for not).
- Its enemies **sleep** until you're two cells away or hurt one of them: they don't hear the fight next door
  and cost next to nothing (`"sleep": false` for not).
- `"seal": true` **locks the doors** once you're inside and clear of them, until everyone in there is down.
  Doors that still want a keycard stay as they are. An area with nobody in it and no wave doesn't seal.
- `"wave"` sends that wave the first time you walk in; give the area `W` markers so it arrives there.
- `"wire"` turns that wire on (§10.11) once everyone in it is down: a gate that opens after the fight.
- `"weather"` brings that kind of weather when you walk in (§10.14).

Radio events `area:<id>` and `cleared:<id>`; signals `entered` and `cleared` on `GridLevel.areas`.

### 10.9 Ladders and water
**A ladder** is a `|` cell with a hole (`_`) above it and floor beside the hole; more `|` on top of each other
make a longer one. It hangs on the wall below the floor it leads to; where there are several, `rot` picks. Enemies,
NPCs, companions and bots climb them, one at a time (`"climbs": false` in an enemy's row: not that one).

**Water** is a level character like any floor. `'` is shallow: you wade. `/` is deep: you swim, and enemies
drown unless they're bosses or their row says `"swims": true`, so kicking someone in counts. They keep out of it by
themselves and walk round. Banks slope into shallow water and shallow into deep; next to a wall, and where
deep water meets dry floor, the side drops straight, and you climb out over it.

- *A current:* `"flow": 1.6` (m/s) in the cell's `opts`, running the way its `rot` points. It carries bodies and foam.
- *Bad water:* `"hurts": 10` (damage a second).
- *A tunnel to dive through:* deep water with deep water on the storey above it is a shaft, and the deep cells
  joined to its foot are full to the ceiling. Two shafts with a row between them go under a wall. Companions
  can't dive and catch up on the other side; `terrain_test` plays one.
- *For a whole level,* sidecar `water`: `deep, shallow, foam` (colours), `murk` (0 clear to 1 thick), `glow`, `surface`
  (0.15 m below the floor), `wade` (0.55), `depth` (2.4, at most 3.4), `flow, hurts`. A theme's `water` sets the
  colours for every level that uses it. Both art styles draw it their own way.
- *Moving water on a prop:* its row's `water` `{pool, shape, fountain, pour, wide, push}` makes basins, fountains and
  pipes that run (`outlet` in `game/defs/props.gd`; the arguments are in `forge/level/water_fx.gd`).
- *In code:* `GridLevel.water.at(pos)` is the cell's water or `{}`, `WaterFX.splash(...)` a splash.

`level.find_path(a, b, GridLevel.CLIMB | GridLevel.SWIM)` says which ways count. The validator finds ladders that lead
nowhere, and deep water over a room; the level report counts both as ways through.

### 10.10 Elevators
A column of `E` cells is an elevator: one car, and on every storey a landing with doors of its own, so nobody walks into
an empty shaft. **Interact** at a landing calls it. In the car it goes to the other floor, or with three or more
opens a panel (the number keys work there too). The doors open for whoever comes near, never shut on anybody, and wait a
moment for those who follow the player: companions, freed escorts, other players.

It works out which **sides** open from the floor beside it: one door, facing the most room, for each part of the storey you
couldn't walk to otherwise, so a shaft between two rooms becomes a way through. Options of an `E` cell, each for its own storey:

| Option | |
|---|---|
| `"doors": "n"` | the side it opens to: `n e s w`, or several (`ns`). Without it the level decides |
| `"stop": false` | it passes this storey by |
| `"lock": "red"` | wants the keycard before it goes there; a terminal with `unlocks` opens it too, and so counts for `unlock` objectives |
| `"speed": 3.2` | metres a second (on any of its storeys) |
| `"elevator": "platform"` | a bare platform with no walls or doors, for a yard or an arena (on any of its storeys) |

For a whole level, in the sidecar: `"elevators": "platform"`; `"basements": 1` makes the lowest storey B1 and puts the
street (the ground outside, the sky's floor) one storey up; `"storey_names": ["Boiler room", "Lobby"]`, lowest first, are on
the panel. A theme's `elevator` sets its colours.

Arriving somewhere with a player in it sends the story event `elevator` with `{"storey": "B1"}`, which objectives, quests
and hints can wait for: `{"type": "event", "event": "elevator", "match": {"storey": "B1"}}`. In code: `GridLevel.elevators` by
cell, `go_to(i)`, `call_to(i)`, `holds(node)`, the signal `arrived`; `Elevator.waiting_for(level, node)` says whether one should
wait for somebody. Paths take them with `GridLevel.RIDE`. In an arena the host moves the cars.

Building one: leave a free cell in front of each door, and somewhere else to go up or down if the fight could end up
in the doorway. The validator finds floors nobody can get out at and locks without a card; the sample's `high_rise` has a
passenger lift through four storeys, a goods lift for three, a basement and a locked top floor.

### 10.11 Switches, and what they work (`forge/level/wires.gd`, `switch.gd`)
A **wire** is a name that is on or off. The cell option `"wire": "gate"` turns it, the cell option `"on": "gate"` is worked by it.
Any number of either can share a name, on any storey. In the editor you connect them with N (§11.5).

```json
"opts": {"0:8:9": {"switch": "lever", "wire": "gate"}, "0:9:11": {"door": "gate", "on": "gate"}}
```

**Switches** are `)` cells, `"switch"` says which kind. They hang on the wall behind them, or stand on a post:

| Kind | |
|---|---|
| `lever` | E throws it, E again throws it back |
| `button` | E presses it; with `"time": 9` it lets go after 9 seconds |
| `plate` | on while somebody stands on it: player, companion or enemy. `time` keeps it down a little longer |
| `target` | shoot it; with a `time` it swings back |

All of them: `once` (it stays thrown), `lock` (`"red"`: takes that keycard), `prompt`, `height` (metres).

**What else turns a wire on:** a terminal that's been hacked, a target or wall that's blown up, a pickup that's taken, an enemy
who dies, an interact spot (over and back), a trigger (`once`: for good; otherwise while somebody's in it), an area once it's
cleared, an objective once it's done, a radio row, and `["wire", "gate"]` as a dialogue action or in a cutscene's `do`. `"!gate"`
turns it off in those last three. `"action": "wire:gate"` on a spot works too.

**What `on` does:**

| | While it's on | While it's off |
|---|---|---|
| door, or `"door": "gate"` (bars: bullets and looks go through) | open | shut to everybody |
| platform (§10.12) | goes, or is at its last stop | stops, or goes home |
| elevator stop | in use | no power: it neither comes nor goes there |
| lamp, prop with a light | lit | dark |
| spikes, laser tripwire | out, lit | gone |
| gas pipe, steam valve, shock box, breakable wall | goes off, once | |
| jump pad, terminal, interact spot | works | no power |
| pickup, exit, trigger | there | not there |

`"on": "!gate"` turns it round, `"on": ["a", "b"]` wants both, and `"any": true` with that wants one of them. A lever and what
it works wear the same colour and the same sign (§13.13): the game deals them out, `"wires": {"gate": "#ff7a9c"}` in the sidecar picks a colour.

**Clocks:** sidecar `"clocks": {"steam": [2.0, 1.5, 0.5]}` is a wire that turns itself: 2 seconds on, 1.5 off, half a second ahead.
Two rows of spikes with different head starts make a corridor to time.

A checkpoint remembers how the wires stand, except those that are only on for a moment. Turning one sends the story event `switch`
with `{"id": "gate", "on": true}` and the radio event `switch:gate`. Enemies and companions walk through whatever stands open
and don't throw switches themselves.

In code: `level.wires.turn("gate", true)`, `is_on()`, `toggle()`, the signal `changed`; `Wires.here(get_tree())` finds them. A thing of
your own can be worked if it has `func set_power(on: bool)`; `level.wires.link(node, "gate")` connects one you've made in a
script. `Wires.of(data)` lists a level's wires with what turns each and what it works. In an arena the host decides.

The validator names switches that work nothing, and things nothing works. The level report throws the switches it needs on its
way. Give a timed gate a second button behind it if the player could be shut in.

### 10.12 Platforms, pits and falls (`forge/level/moving_platform.gd`, `falls.gd`)
**A pit** is a `` ` `` cell on the lowest storey: no floor, and a long way down. Its walls fade into the dark, or into something that glows:
the theme's `pit` row, or `"pit": {"deep": "#ff6a1e", "glow": 0.8}` in the sidecar. On the upper storeys open air (`~`), holes (`_`) and `` ` ``
drop you into the room below, as always.

**A platform** is a `"` cell; the cell has no other floor. In the middle of a floor it lies in a shallow dip. `"platform"` says which kind:

| Kind | Options (default) |
|---|---|
| `moving` | `stops`: `[[dx, dy, up], ...]`, cells from its own cell and metres up; `speed` (2.6 m/s), `wait` (1 s at each), `travel` |
| `crumbling` | holds for `time` (0.8 s) once somebody's on it, and is `back` after 3 s (0: never) |
| `blinking` | there for `time` (2 s), then `gone` for 2 s; it flickers before it goes |
| `still` | stays put: steps up, with `height` |

All of them: `w` and `d` (size in cells), `height` (metres above the floor), `delay` (a head start), `on` (a wire). `travel` of a moving one:

| | |
|---|---|
| `back` (default) | there and back, by itself |
| `round` | from the last stop straight on to the first |
| `switch` | to the last stop while its wire is on, home while it's off: a bridge you call |
| `step` | it goes when somebody steps on, and comes for whoever waits at one of its stops: a lift without a shaft |

`"stops": [[0, 0, 4.5]]` goes up one storey; put a hole (`_`) over it. Nobody is crushed by a platform, it passes through whoever
is in its way. Companions step on beside the player and ride along, and where they can't follow they come after.

**Falling** out of the level puts the player back where they last stood on firm ground, for 20 health, never the last of it. The sidecar's
`falls` changes that: a number, `"free"` or `"deadly"`. Companions and NPCs come back unhurt. An enemy is gone for good and counts for
whoever pushed it, a boss climbs back out. In an arena a fall is deadly, and counts for whoever hit you in the last six
seconds. Enemies, bots and companions look where they step.

**What a jump is good for**, at the default speeds: two empty cells (6 m) from a run, or a platform 2 m higher one cell away. Three cells
don't work. The validator and the level report count with the same numbers (`MovingPlatform.ways()`). Keep to these:
- The first jump of a level is one cell wide, and safe or cheap to miss.
- Show a platform's whole way before the player has to step on.
- Something to do at each end: waiting for a platform twice in a row is dull.
- A crumbling walkway needs a rest halfway if it's longer than about eight cells.

The sample's `switchyard` has all of it in one mission, and `platform_test` plays it from the first lever to the exit.

### 10.13 Ziplines and grapple points (`forge/level/zipline.gd`, `grapple_point.gd`)
**A zipline** is a `\` cell. It starts over that cell, and its options say the rest:

| Option | Default | |
|---|---|---|
| `to` | | `[dx, dy, up]`: where it ends, in cells from here and metres up. `[15, 0, -9]` goes down two storeys |
| `both` | false | it takes you back as well |
| `speed` | 13 m/s | downhill it gets faster by itself |
| `height` | 2.9 m | the cable over the floor, at both ends |
| `on` | | a wire (§10.11): without power nobody can ride |

Enemies, bots, NPCs and companions ride them when it's their way, one after the other (`"climbs": false` in an enemy's row: not that one).
Nothing may stand in the way, not even a wall it only grazes; the editor draws such a line red, and the validator says what it is.
In a level builder write `Zipline.CHAR`.

**Grapple points** hang freely, as rows in the sidecar's `props`: `{"grapple": "pull", "pos": [x, y, z]}`, in metres. `range` limits
from how far (the hook's own 20 m otherwise), `on` is a wire. They come with a chain, an arm or a post, whatever is near enough to hold them.

| | |
|---|---|
| `pull` | a floor within 3 m to the side, and from 0.8 m above to 2.7 m below it, is its ledge: you're put down there |
| `swing` | hang it 7 m or more over the floor they come from, at most 15 m to the side of where they stand. It carries you over 27 m |

Whatever is out of sight is out of reach: a ceiling between the player and the point counts, so a swing needs open sky (`,` and `~`) or a
second storey of air.

**What counts as a way.** The validator, the level report, bots and enemies all know both. A hook only counts for the first two if every
character that can be played there has one, so nobody gets stuck who hasn't. Mind the way back: a zipline down to an island needs something
that leads off it. A level where nobody should use hooks just has no points; for one where they're the reward, put the points
on a wire, or give `"none"` in the profile and `"points"` in an upgrade.

The sample's `cableway` has all of it, and `rope_test` plays it from the first cable to the exit. Three rooms to take from:
*Cable hall*, *Hook ledge*, *Swing gap*.

### 10.14 Weather (`forge/level/weather.gd`)
`"weather"` in the sidecar, or in a theme's row for every level that has it (`"weather": ""` in a level: not there):

```json
"weather": "rain"
"weather": {"cycle": ["clear", "drizzle", "rain"], "hold": 90, "shift": 20}
"weather": {"kind": "snow", "degrees": -5, "inside": 3, "when": {"beacon": "blizzard"}}
```

It falls where a cell is open to the sky (`,` and `~`), and what it does counts there: whoever stands under a roof is dry, sees as usual and only hears it.

| Kind | What it does |
|---|---|
| `clear`, `overcast` | nothing |
| `drizzle`, `rain` | the ground gets wet, noise carries less far, fires go out sooner, shock boxes reach 8 m over wet ground |
| `storm` | the same and more, with thunder; the wind pushes |
| `lightning` | strikes the ground near the players, always with a ring to run out of first (55 damage, to anybody) |
| `snow` | covers the ground, slippery and a little slow |
| `blizzard`, `sandstorm`, `fog` | nobody sees far, neither the player nor enemies, cameras, bots and turrets; the first two push and muffle |
| `heat` | only warm (§7.15) |
| `acid` | hurts whoever is out in it |

| Key | Default | |
|---|---|---|
| `kind` | `clear` | the weather there is |
| `cycle` | | kinds to take in turn, each for about `hold` seconds (90) and changing over `shift` (20). `order`: `back` goes along the list and back again, so it never jumps from sun to storm, `round` starts over, `any` picks. `start` is the first one |
| `degrees` | 16 | how warm it is outside without any weather; a kind adds its own |
| `inside` | 18 | and under a roof |
| `when` | | `{wire: kind}`: weather that comes while a wire is on (§10.11), and goes with it |
| `plays` | true | false: only to look at |
| `wind_from` | | degrees like a compass, 0 is north |
| `shared` | false | levels that say so have the same sky: it's saved with the story, and still raining when you come back |

An **area** (§10.8) with `"weather": "fog"` brings that when the player walks in. A dialogue's action `["weather", "rain"]`, a cutscene's step
`["weather", "storm", 6]` and `level.weather.change("storm", 6.0)` do it from a story or a script. The Story event `weather` (`{"kind"}`) says that it turns, and the
signals `turned` and `struck` are there for your own scripts. Checkpoints keep it, and online the host's goes for everybody.

**Kinds of your own** go into the manifest: `const WEATHER := {"ash": {"name": "Ash", "falls": "snow", "amount": 0.4, "color": "#4a4a4a", "sees": 0.7}}`. A row with the name of
one of the engine's changes only the numbers it has. They are:

| | |
|---|---|
| `falls`, `amount`, `color` | `rain`, `snow` or `sand`, how much (0 to 1), and its colour |
| `dim`, `grey`, `tint`, `fog` | how much sun is lost, how much of the sky is cloud and in what colour, how thick the air is |
| `wet`, `cover`, `cover_color` | what becomes of the ground: wet, or under snow or sand |
| `wind` | m/s; from about 5 it's felt |
| `sees`, `hears` | how far everybody sees and hears out there (1 is as usual) |
| `grip`, `pace` | how well feet hold and how fast they go |
| `douse`, `hurts`, `degrees` | how fast fires go out, health a second, warmer or colder |
| `thunder`, `strikes` | about so many seconds between two |
| `say` | what the player is told when it's coming |

**For something of your own** in a level: `Weather.here(get_tree())` is the weather there is, or null. `open_at(pos)` and `rains_on(pos)` say whether a place is under the sky,
`sees(a, b)`, `hears(pos)`, `pace(pos)`, `grip(pos)`, `push(pos, on_floor)`, `douses(pos)` and `degrees(pos)` what it does there.

**Looks.** Both styles have it: wet floors with rings of drops, snow on top of walls, crates and trees, clouds over the sky, and in ink lines that fade in the fog. Drawing it costs
little (all the drops are one or two draw calls), and *Settings → Display → Rain and snow* halves it. *Lightning flashes* can be turned off for eyes that can't take them.
`Game.params.weather` starts a level in another weather than its own, for a look or for the same mission on a worse day.

The sample's `whiteout` has snow, a blizzard a lever brings on, and fires on the way; its hub has a sky that changes. Two rooms to take from: *Camp in the open*, *Storm shelter*.

### 10.15 Big levels
A level more than 96 cells (288 m) wide or deep is a wide one (`GridLevel.wide()`), and some things are done differently there. None of it has to be turned on. The sample's largest, `arena_tarrow_reach`, has
330 x 330 cells, a square kilometre: with fifty fighters on it a picture takes 5 to 13 ms on a good desktop computer (1080p, GeForce RTX 4070), up to 40 at times in the first half minute after all of them have landed, and it loads in seven seconds.

- **Drawn in pieces** of 48 x 48 cells, so that only what's in sight has to be. Open ground (`,` cells) is laid in sheets of 16 x 16 instead of cell by cell if the sidecar says `"ground": true`: always say it for a level
  out in the open, it's the difference between 50,000 and 6,000 faces.
- **The camera sees as far as the level is wide**, up to 1000 m, in place of 400 (`GridLevel.sight()`). How much of it is to be seen is up to the theme's `fog_density`; `fog_sky` keeps the sky clear behind it.
- **Props far away are simpler.** From 55 m on a voxel model with a lot of faces is drawn from voxels three times the size (`VoxLoader.get_far_mesh`), and small things aren't drawn beyond 260 m. A tree has 25,000 triangles and a
  map a thousand trees: without this nothing else helps.
- **Pickups rest** when the camera is more than 90 m away (`PickupMap`): not drawn, no glow, no turning.
- **Shut doors sleep** (`Door.Watch`): one node looks out for whoever comes near, for all of them together.
- **Bodies far from the camera move their limbs less often:** from 22 m on 45 times a second, from 66 m on 25, and behind the camera 15 (`VoxelCharacter`). A scope brings them closer.
- **Ways are looked for bit by bit** (`GridLevel.leg()`): somebody who asks again every second needs the next 110 m and not all the way to the other end. Use it in brains of your own: `level.find_path(from, level.leg(from, goal))`.
- **While it loads** its name and its plan are on the screen (`LoadingView`), for levels of 100 cells and more. `Game.goto()` puts it up. Nothing can move meanwhile.
- **The editor** draws only what an edit has changed: on the sample's largest a wall takes a fifth of a second instead of eight. Its *Settings* have *how many it holds* for arenas.
- **On the map** the whole level always fits, and the names on it keep out of each other's way. The minimap shows more around the player.

What slows a big level down, by experience: many voxel props with fine detail close together (a wood of 60 trees is fine, 300 in one place aren't), lights with shadows, and hundreds of bodies that think. For the last one there are
areas that sleep (§10.8), and `FarPlay` in the battle royale (§16.5). To build one from places that can be turned and put anywhere, see `game/tools/gen_places.gd`, or have it made (§10.17).

### 10.16 Hills, roads and what grows where (`forge/level/land.gd`)
`"land"` in the sidecar gives a level out in the open mountains, valleys and roads. It stays a grid of cells and storeys: the land only says how high the ground is under each of them, and everything that stands there goes up with it.
Whatever needs level ground gets it by itself: a house, a lake or a ramp and the cells around it are all as high as each other, and the slope begins outside.

```json
"land": {"seed": 7, "rough": [1.5, 24], "steep": 0.5, "edge": 8,
	"shapes": [{"kind": "mountain", "at": [80, 60], "r": 40, "up": 38}, {"kind": "ridge", "line": [[10, 20], [60, 34]], "r": 9, "up": 16}],
	"flat": [[70, 52, 98, 74]],
	"looks": ["grass", {"look": "forest", "at": [40, 90], "r": 22}, {"look": "sand", "shore": 3}, {"look": "rock", "above": 18}, {"look": "snow", "above": 28}],
	"roads": [{"line": [[10, 40], [60, 44], [72, 56]], "wide": 2, "look": "asphalt"}]}
```

| Key | |
|---|---|
| `rough` | `[metres, cells]`: the lie of the land in general, how high its waves are and how long |
| `shapes` | one after the other, each on top of the last. `hill` (with an `up` below 0 a hollow), `mountain` (crags and gullies), `ridge` (mountains along a `line`), `plateau` (flat on top, down over the next `rim` cells) and `level` (takes the land to the height `to`). `at` in cells, `r` cells, `up` metres |
| `flat` | rectangles of level ground in one piece, for a camp or an airfield |
| `steep`, `edge` | metres up per metre next to level ground, at the most; cells at the rim over which it comes down to the plain around the level |
| `looks` | what the ground is; the last one that fits a place wins: `at` and `r`, `rect`, `above`, `below` (metres), `shore` (cells from the water), `steep` (metres up within a cell), `patches` (0 to 1) |
| `roads` | lines, `wide` in cells. They go up and down with the land, never steeply, and level from side to side |

The ground can be `grass`, `forest`, `heath`, `dry`, `sand`, `snow`, `rock`, `mud`, `dirt`, `gravel` or `asphalt`. A game adds its own, or changes these, with `GROUNDS` in its themes table: a surface like those of a theme (§10.5), plus `cliff` (what it is where nobody walks up) and `grip` (how well wheels hold on it). It works in both art
styles. People walk up to 2.3 m from one cell to the next; steeper is a cliff, for bots and for the map as well. The map shows heights, roads and grounds. In the editor the land's colours and roads lie on a level plane, so that
houses can be put down where they belong; F5 shows the hills.

*In code:* `level.land` (null on level ground) with `at(x, z)`, `look_at(x, z)`, `on_road(x, z)`; anywhere: `LevelData.rise(x, z)`, how high the ground is there, 0 without hills.

### 10.17 Having a map made (`forge/level/wilds.gd`)
`Wilds` makes a whole map for a battle royale: hills or mountains, lakes, a few biomes, hamlets, farms, depots, camps and a base with roads between them, loot, places to start, cover and vehicles. It comes out as an ordinary level, to play as it is
or to go on with in the editor. The same choices with the same number make the same map, on every machine. Three ways:

- **In the menu:** *Multiplayer*, a battle royale, *New map* beside the arena. It asks for how many it is (16, 30 or 50), **in which art style**, how hilly and of what country, and shows a picture of it first. The map goes to the player's own levels.
- **In the editor:** *Generate*, then *A battle royale map instead*.
- **From the command line,** for the game itself and for coding agents, who should ask whose game it is about the style (the tool won't start without one):
  `godot --headless --path . res://forge/tools/new_map.tscn -- --name="Windmere" --players=50 --style=americano --relief=mountains`

*In code:* `Wilds.make({"players": 50, "style": "americano", "relief": "mountains", "seed": 7})`. Whoever wants more say names what they know and leaves the rest to it: `shapes`, `rough`, `lakes`, `looks`, `places` (with a `kind` of its own, or a `piece` of
yours: a `LevelPiece`), `roads`, `huts`, `crates`, `thick`, `vehicles`. The sample's Halcyon Ridge is made like that: `_halcyon_ridge()` in `game/tools/gen_levels.gd`.

**Biomes** are rows, a game's own go into `BIOMES` in its themes table: `"forest": {"name": "Forest", "look": "forest", "grows": {"tree": 5, "fir": 6, "bush": 2}, "thick": 24.0, "walls": ["timber"]}`: the ground, what stands there and how
common each is, how many to a hundred cells, and the themes its houses can have. Props and themes your game doesn't have are left out.

`Wilds.park(level_data, seed, count)` leaves vehicles on any level that has room for them: beside the places people go to and along the roads. Its houses (`house()`, `tower()`, `container()`, `blueprint(kind, rng)`) can be used by themselves too.

### 10.18 Lights out (`forge/level/blackout.gd`)
`level.blackout(true)` puts every lamp of a level out, with a flicker, and takes most of the sky's light. One lamp in four turns to a dim red so there's something to go by, buying points keep their glow, and
every player has a torch. `level.blackout(false)` brings it all back, `level.is_dark()` says how it is. Waves use it for a round (§7.14); a mission can from its scripts. Online each
machine does it for itself, so call it on all of them.

### 10.19 Out in space (`forge/level/space.gd`)
A level whose sidecar has `"space": {...}` is out in the open: stars instead of a sky, rocks and wrecks instead of ground, and nothing falls. The sample's is *Cold Approach* (`game/levels/derelict.json`). The grid is only there for decks that somebody can
walk on, and the cells round it are `~`. Everything else is in metres, like the props:

| Key | |
|---|---|
| `middle`, `radius` | how far out there's anything. Beyond it everybody is pushed back, gently |
| `weight` | where things fall all the same: `true` for everywhere, or boxes `[[middle, size], ...]`: a deck with enemies on foot. `[middle, size, {"ambient": "#efe9de", "energy": 0.95}]` lights it like a room, and not like the dark outside |
| `weightless` | boxes in there where nothing falls after all: a shaft to float up |
| `aboard` | true: everybody begins in an Exoframe of their own, out of the level's props. `"crew": 2` on one (or on a foe) means it's only there for two players or more |
| `hulls` | `[{"hull": "freighter", "pos", "yaw"}]`, what's built out there |
| `rocks` | `{"seed", "count", "sizes": [metres], "from", "to"}` or `"box": [middle, size]`, and `"clear": [[x, y, z, radius], ...]` where none should be; or a list of such fields |
| `loose` | `{"count", "near": [[x, y, z, radius], ...]}`: rocks small enough for an arm |
| `sky` | `{"stars", "glow": [colour, colour], "sun", "planet": {"at", "size", "color", "rings"}}` |
| `foes` | `[{"kind", "at", "up", "yaw", "patrol": [[x, y, z], ...], "tag", "wire", "crew"}]`; `up` is the way out of the hull for what's mounted on one |
| `ways` | `[{"id", "name", "at", "size", "mark"}]`, the ways in: volumes, with the place to show from outside |
| `zones` | `[{"trigger", "at", "size", "once", "checkpoint"}]`, for radio lines and checkpoints |
| `suit` | `[1.3, 2.2]`: so many times as fast as usual somebody floats here in nothing but their suit, steady and in a hurry. For long ways |
| `dust` | how much drifts past the window, 1 is usual |

Rocks keep clear of hulls, guards, props and `clear`, and a hull's own bits and pieces do of whatever the level puts on it.

**Hulls** are rows of a game's `hulls` table (`game/defs/hulls.gd`): boxes, rooms with holes in them, tapered ends, tubes, ribs, stacks of containers, torn floors, rows of windows, a name painted on, lamps, and bits and pieces strewn over the outside, all solid and painted
with the surfaces of a theme. Every kind of part is listed at the top of `forge/level/hull_kit.gd`.

**How big?** Bigger than one thinks: a pod does 40 m/s, so 200 metres are gone in five seconds, and a ship that has rooms to fly through and decks to walk on has to look as if they fit. The sample's freighter is 1,400 metres long, out of about 7,000 boxes; it builds in an eighth of a
second and is drawn in about 300 pieces, since a hull is cut up by itself, and what's small isn't drawn from far off. Size only shows beside something one knows the size of: windows (1.6 m), containers (14 m), floors every seven metres. Give the surfaces `scale` and `plates` (§10.5) and
the sky some fog (`density` 0.00035). Leave room in it for what comes next: a hangar, a spine, an engine hall that are empty today cost nothing.

**Halls: the inside of it.** `"halls": [...]` in a hull's row are boxes that are carved out of everything else in it: rooms and tunnels to fly through, with cut-off edges, ribs, strips of light and lamps (`{"hall": [middle, size], "id", "name", "like"}`; what several have in
common is a row of the hull's `"kinds"`). Where two run into each other there's a gap, and that's all there is to it: the map (§13.8), the machines that look for somebody, and the bearings all go by those gaps, and nothing else has to be drawn or baked. `"inside": [...]` are parts like any others for what stands in them: pillars,
frames, signs. Lamps and glows with `"on": "a wire"` are dark until then, and come on one after the other. The sample's has nearly fifty halls in `game/defs/hulls.gd`. What makes them pleasant to find one's way in: a colour for each part of the ship, its name on the wall, loops instead of dead ends, and nothing narrower than three times
the pod (10 m). `space_test` checks that every hall can be reached.

**And then on foot.** A mission can go on inside without a loading screen: the decks are ordinary storeys of the same grid, high up in the level, with air (`~`) round them, `weight` over them and a `dock` whose `inside` is on them. Everything of an ordinary level works there: areas, doors,
cards, lifts, waves, checkpoints, music zones, and enemies on foot, who sleep until somebody is near. What to know:
- The world's zero is the grid's corner, so put the hull where its decks should be, not the other way round. A storey is 4.5 m, and the storeys between two decks can be empty: `LevelData.used()` skips them, they cost next to nothing.
- Leave room for them in the hull: a hall with `"decks": true`, a little bigger than they are. That one is only carved out: no lamps, nothing on the map to turn about, and no machine looks for a way through it.
- A shaft is a hole `_` through the decks and a `weightless` box in it. People float up by themselves, weapons in hand.
- On decks the small map, the big one and the bearings are those of a level on the ground (§13.8).
- The level report (§11.3) measures this part, from the airlock on.
- Whoever fights that many on foot needs ammunition: let some of them leave it behind (`loot`, §7.1).

The sample's are in `derelict`, objectives 5 to 11: three decks and, a hundred metres further up, the bridge. That's about 1,600 m on foot.

**Guards** are enemies whose row has `"space"`. They need no path and no floor. Their keys are at the top of `forge/enemies/space_foe.gd`, `space_cutter.gd` and `space_keeper.gd`:

| `"acts"` | |
|---|---|
| `"gun"` | mounted on something; an arm tears it off |
| `"drone"` | flies about and shoots. With a `"plate"` its front is covered: get round it, use rockets, or pull the plate off |
| `"mine"` | waits, and then comes after you |
| `"cutter"` | has a saw and no gun: it warns, darts at you, holds on and saws until it's hit |
| `"keeper"` | a boss that looks after a hall. Four plates cover it, props of the sidecar with `"rides": its tag`; with the last of them off it can be hurt. It has rockets that can be shot down, a beam to hide from, and a pulse that throws off whoever is close |

In the sidecar a guard can have `"on": "a wire"` (it hangs there without power until that's on) and `"hunts": true` (then it comes for you, wherever you are, from hall to hall and through the doors). Only so many start on the same player at once, fewer on Easy. What one of them has seen the others hear of
as far as sound would get, round the corners: a fight in one hold doesn't wake the one behind the next deck.

**Loud or quiet.** A guard sees as far as its `sight`, times how loud you are: an Exoframe under thrust is noticed from all of that, one that idles from a third, one with its engines off from an eighth, one that shoots or burns from further. Whatever is in between
hides you. Being noticed takes a moment, which the HUD shows (§13.14), and whoever has noticed you tells the others nearby.

**Things in the sidecar's `props`**, besides ordinary ones:

| | |
|---|---|
| a prop whose row has `"drift"` | loose: it floats, can be taken and thrown, and hurts whom it hits. `{"mass", "hurts", "spin", "plug", "boom", "give"}`; `give` (`rockets`, `charge`, `shield`, `heal`) is for whoever takes it |
| `{"socket": "cell", "wire"}` | where something with that `plug` belongs: brought, or thrown |
| `{"panel": "lock", "time": 4, "on", "wire", "says"}` | a claw works it, or somebody by hand |
| `{"rip": "<prop>", "time", "wire"}` | can be torn off. With `"hp"` blasts do it too, with `"shoots": true` any shot, and rockets lock on to it |
| `{"hatch": [wide, high], "on"}` | a door to fly through. With `"near": 24` it opens for whoever comes that close, and shuts behind them; with `on` as well it's locked until then, and `"says": "No power"` stands on it. With `"field": true` a screen of light that gets thinner with every wire of `on`, and is gone with the last |
| `{"cough": [wide, long], "every", "lasts", "damage", "on", "burner"}` | an engine that isn't quite dead. It gives a warning. `"burner": {"count": 12, "r": 6.6}` is the ring of jets the fire comes out of |
| `{"dock": 12, "on", "wire", "inside": [x, y, z], "facing"}` | an airlock: it draws in whoever comes that close, and turns its wire on once everybody is there. With `inside` it then goes dark for a moment and everybody stands there, on their own feet, side by side; their pods stay outside |

All of them have `pos`, `yaw` and `pitch`, and their front is +z. Wires are those of §10.11.

**The objective `way_in`** is done once somebody is inside one of the `ways`; with others, once everybody is, or 25 seconds after the first. Which one it was is kept: `Campaign.kept("<mission>:way_in")`, and the Story flag `way_in_<id>`. So the next mission can begin there.

**In code:** `Space.adrift(pos)` says whether nothing falls there, `Space.pull(pos)` how much of the usual weight there is (for a thing of your own that falls), `Space.here` is the level's, or null. Checkpoints keep where everything drifts. `Space.here.halls.route(from, to)` is the way from hall to hall, `name_at(pos)` what the one there is called. In the editor these things
aren't shown: they're edited in the sidecar.

---

## 11. Level editor (`forge/editor/`)

### 11.1 Controls
LMB paint, Shift-drag fill, RMB erase, Alt-LMB eyedropper, MMB orbit (Shift pan), wheel zoom, WASD
pan, Tab top-down, Z / X turn, [ ] prop height, G snap / move, B R E I Q tools, PgUp / PgDn
storeys, C hide roofs, U upper storeys, L labels, Ctrl+Z / Y, Ctrl+S, Ctrl+O, Ctrl+F search,
F5 playtest, F walk (enemies frozen), F1 help. Ctrl+C / X / V / D and the select tool's rectangle: §11.4.

### 11.2 Palette and panels
Categories → folders → entries, each with a rendered 3D thumbnail, built from your saved rooms (§11.4), the core characters
and every registry, so new content appears automatically; search; favourites (right-click);
recent. **What the brush holds stands see-through under the cursor before you click** (`forge/editor/editor_ghost.gd`):
the brush is really used, in a copy of the level, and what comes out different is built the way the game builds
it, with everything that belongs to it: a ramp's hole and landing, an elevator's floors, the whole of a dragged
rectangle. What has to go for it is left out of the picture meanwhile. New content gets a preview by itself.
Right panel: turning 3D brush preview and details; inspector for cell options and props.
Dialogs: settings, objectives / waves / radio, validation, resize, new, generate, report.

**Areas & zones** in the palette: drag a rectangle to lay down an area (§10.8) or a music zone (§13.2);
with the select tool, click one to rename it, seal it, give it a wave, or draw it again. **Report**
measures the mission (`forge/editor/level_report.gd`): the route by way of every objective, drawn in the
view; rough play time; enemies; checkpoints and the time between them; and what to do about the
stretches where nothing happens. The same from the command line is in §14.

### 11.3 Round trip
F5 plays the level in its real rules (mission, arena or hub) and F5 there returns with the same
data. Ramps place both halves, holes and landing; `E` places the whole column, with its doors on the side Z / X picked.

### 11.4 Copying, moving, and saved rooms (`editor_pieces.gd`, `forge/level/level_piece.gd`)
**Select** with the select tool (Q): drag a rectangle. It takes as many storeys as the ramps, ladders and elevators in it
need; Shift+PgUp / PgDn, or - and + in the inspector, take more or fewer. Ctrl+A is the whole level. One cell, prop or
mark works too: click it.

| | |
|---|---|
| Ctrl+C, Ctrl+X, Ctrl+V, Ctrl+D | copy, cut, paste, duplicate. What's copied can be pasted in another level |
| G | pick the selection up and move it. Z, X or M turns or mirrors it where it is |
| Delete | empty it: bare floor below, open air above |

**Placing.** A piece in hand stands in the level in 3D, see-through, in a frame that shows how far it reaches, with the level
round it as it would be. **Nothing changes until you drop it.** It follows the mouse; Z / X turn it and M mirrors it; PgUp / PgDn
put it on another storey. Space holds it still (the frame turns gold): walk round it with the camera, nudge it with the
arrows or drag it, let go with Space again. A click or Enter drops it, Shift+click keeps another in hand, Esc or a right click
puts it away. A drop, or a whole move, is one Ctrl+Z.

What comes along: cells with their options, facing and own dialogue, props, lights, cutscene marks, clocks, and areas and music zones
that lie wholly inside. A switch copied together with what it works makes a pair of its own; copied alone it works the same thing as before. Turning takes ramps, elevator doors and ladders with it. Open air (`~`) in a piece leaves what's there,
unless you tick *Its open air too* (N). Props standing where it lands make way. A mission keeps the player start it has, a
second area or mark of the same name gets a new one (`fight_2`), and the level grows, or gets another storey, if the piece needs it.

**Rooms.** *Save as a room...* puts a piece in the palette under Rooms, with a name, a folder and a line about it, with or
without the furniture and the enemies, people, pickups and markers. It's a brush like any other from then on. Rooms are level
files in `game/rooms/` (`PATHS` `"rooms"` in the manifest for another folder; `user://rooms` in a finished game) with
`"mode": "room"` in the sidecar, and `group` and `about` for the palette. So *Open to edit* opens one as a level, saving it
updates the palette, and a room can be written by hand. Levels keep their own copy: changing a room later doesn't change
where it was pasted. The editor's self-test walks into every room, turned all four ways.

From code, in a level builder:

```gdscript
var office := LevelData.load_file("res://game/rooms/office.txt")
LevelPiece.place(level, LevelPiece.turned(office, 1), Vector3i(12, 4, 0))      # x, y, storey
```

`LevelPiece.take(level, from, to)` copies a box, `mirrored()` flips one, `clear()` empties one, `without(piece, furniture, play)`
strips it, `about()` says what's in it.

### 11.5 Connecting switches and drawing routes (`editor_wires.gd`)
Switches are in the palette under Gameplay, platforms and pits under Terrain, and the gate is with the doors. Lines in the wire's
colour show what works what, also from storey to storey, and a platform's way with its stops.

- **N** with a switch selected (Q, then click it): click everything it works, again to let go. With a gate, a platform, a lamp
  or a trap selected it's the other way round: click the switch. Something with two switches wants both on, or either: the
  inspector asks which.
- **T** with a moving platform selected: click where it goes next, one stop after the other. PgUp / PgDn first for a stop on another
  storey; Backspace or a right click takes the last one back.
- **T** with a zipline selected: one click says where it ends. The line is red while something is in its way.
- **T** with an enemy selected: click where it goes next on its round, stop after stop. The way they'll really walk is drawn between them.
- Enter or Esc ends any of them. Ctrl+Z takes back one click.

Ziplines and grapple points are in the palette under Terrain, *Ropes & hooks*. A grapple point goes where the mouse is, `[` and `]` set its height;
a marker shows the ledge it puts you on. Click one with Q for its reach, its kind and a switch.

Cameras and alarms are under Gameplay, *Guards*. They go on the nearest wall by themselves; what a camera sees is drawn on the floor, through
its whole turn. N connects them like anything else: a switch that works a camera, a camera or an alarm that works a gate.

Boards, windows and lightning gates are under *Waves: to hold*, in the middle of their cell and across the gap by themselves; the validator says if one stands in a wall, or there's no wall beside it.
Flags and buying points are under Gameplay as well, *Capture the Flag* and *Waves: to buy*. There's one flag for each team, so putting a second one down moves it;
buying points go against the nearest wall. Q and a click for whose flag it is, or what is sold, for how much and what stands on it. A *Way to open* is a switch: N, then the door.
Places for loot (§16.5) are under Gameplay, *Logic*, one for each kind. Which modes an arena is made for is in the level's Settings, and F5 plays the first of them.
The validator says when something stands right in front of a door, when a team has no flag or nowhere to start, a battle royale has too little loot, a buying point sells something the game doesn't have, or waves have nowhere to come from.

The inspector has the rest: the stops with their height, whether something works while the wire is on or off, *Give it a clock*, the
wire's name (changed everywhere at once: objectives, radio, prompts, scenes) and its colour.

---

## 12. Third person

### 12.1 Enabling
Settings / profile / level `camera`: `fp`, `tp` or `toggle` (V). A change in Settings counts at once. Movement, combat and abilities
are identical in both.

### 12.2 Camera
Shoulder camera 3.7 m back, 0.75 m right (B swaps), sphere probe pushes in instantly and eases out
after 0.45 s; the body dithers see-through up close.

### 12.3 Aiming
Shots resolve from the camera's aim point, fired from the muzzle. ADS pulls the boom to 1.6 m.

### 12.4 What's drawn
First person: viewmodel in its own SubViewport (never clips walls), body casts shadows only.
Third person: the body with weapons in its hand sockets.

### 12.5 Exploration controller
Hubs: 2.8 m/s walk, 6.2 run, 0.36 m step-up, E to interact, `await walk_to(pos)` for cutscenes,
sit.

---

## 13. HUD, audio, music

### 13.1 HUD
Portrait, health / armour / gauge / meter, ammo per hand and loadout, ability slots, spread-aware
crosshair with hit markers, damage arcs, interact prompt, objectives and timer, boss bars, toasts,
subtitles, story lead line, hub clock / money / needs, minimap and bearings (§13.8), keycards carried, item bar (§6.12), speed and state of
a vehicle (§4.14), end screen. Colours are asked for by what they mean (`Palette`, §13.13).
Big levels show their plan while they load (§10.15).

**Ability icons** are recipes too: `game/defs/ability_icons.gd` holds a short list of shapes and colours
per ability, and `godot --headless --path . res://forge/tools/gen_icons.tscn` paints each one twice, into
`ICON_DIR`. `<ability>.png` is 48-pixel art for voxel characters; `<ability>_drawn.png` is ink and flat
colour, shown on a paper card when the character is a Chibi no Americano one. The HUD and character
select pick by the character's body. To use your own art, save it under those names and leave the
recipe out. `-- --sheet` writes them all to `screenshots/icons.png` to look over. Cooldowns run out
clockwise with the seconds left, charging passives fill with colour from the bottom, active ones get a
bright frame.

### 13.2 Audio and music
`Sfx.play(key)`, `Sfx.play_at(key, pos)`: every key has a recipe and is made in code (`SoundSynth`); a file at
`game/assets/sfx/<key>.ogg|wav|mp3` replaces it. Buses World / Voice / Music / UI; World and
UI play through Effects, which has the player's volume. `Sfx.muffle()` ducks World.
**`forge/tools/sound_board.tscn`** (in the main menu under Create) plays everything there is: each gun the way it shoots and reloads,
steps, pickups, every piece of music.

- *Takes.* What is heard often has several (`Sfx.TAKES`), and never the same one twice in a row. Recordings: `<key>_2.ogg`, `<key>_3.ogg`...
- *Higher, lower.* A key can carry its pitch: `"sound": "smg*0.85"` in a weapon's row is the same gun, but not yours.
- *Steps* depend on what's underfoot (`GridLevel.underfoot`): `step_` stone, tile, wood, metal, grate, soft, grass, dirt, gravel, sand, snow, mud.
  It follows from a surface's pattern; `"steps": "wood"` in a theme's `floor` or `ground`, or in a ground's row (§10.16), says otherwise. Lying snow counts.
- *Pickups* have one each: `pickup_health`, `_armor`, `_ammo`, `_gun`, `_key`, `_find` (collectibles), `_item`; `"sound"` in an item's row; `pickup_rare`
  on top for a gun of tier S or better.
- *Reloading.* `reload_cues` in a weapon's row: `[[share of the time, key]...]`. There are `reload_out`, `reload_in`, `bolt`, `shell_in`, `cell_out`, `cell_in`, `pump`.
- A game with a recording of `footstep`, `pickup`, `reload_in`... but none of the newer, finer keys keeps hearing its own (`Sfx.INSTEAD`).
- *When they're made.* On another thread as soon as the game runs, the first time on each computer; then they're kept in `user://made` and only read back.

**Music.** `Sfx.play_music(what)` crossfades to a `res://` file, to a piece made in code, `"synth:drift"` (`MusicPieces.PIECES`: twenty-two, of half a minute to a
minute, in sections; the four short loops of old, `ambient`, `chill`, `tension` and `combat`, are still there), or best to a **list**, `"list:calm"`: its pieces
take turns in no particular order, each for a minute and a half or so, and the next time it goes on with one that hasn't been heard. Lists: `calm`, `chill`, `tension`,
`combat`, `eerie`, and for nights that get worse `siege` (fights in a horror game), `boss` and `dread`. `Sfx.beat_phase()` drives beat-synced lights; for recordings, say how fast they are: `Sfx.music_bpm[path] = 120`.
Per level, the `MusicDirector` plays `music`, switches inside `music_zones` and on `;` cells with `music`, and
plays `combat_music` while enemies hunt the player. A game in waves can have music of its own for the time between two waves, for a wave and for a boss (`music`, §7.14).

**Build-ups** (`list:dread`) rise from almost nothing to one point and end there. `Sfx.rise_music(what, seconds)` starts one so that it gets there in so many seconds,
from somewhere in the middle if there's no time for all of it; it says `false` while it's still too early, so ask again. A piece is one with `"rise": true`. A recording
has its highest point two seconds before its end (`Sfx.RING_OUT`), and about half a minute is a good length. In the lists `dread`, `siege` and `boss` the pieces made in
code step back as soon as there's a recording (`dread_1.ogg`); in the others both take turns.

**A game's own** go into its `sounds` table (`game/defs/sounds.gd`): `RECIPES` (new keys, or others for the engine's), `PIECES`, and `LISTS`, which may mix pieces and
files. A file in `game/assets/music/` also joins the list its name begins with, without a row anywhere: `calm_forest.ogg`, `combat_2.ogg`.
**Recordings you may use but not pass on** (bought, or made by a service whose terms say so) go into `game/assets/local/sfx/` and `game/assets/local/music/`:
they're heard and end up in builds, but git leaves them alone (`docs/SHIPPING.md` §5).

**Who hears what.** A sound with a place gets quieter with distance and then stops: small ones within 10 to 25 metres, the rest within 40, an explosion within 75 (`Sfx.CARRY`, or the fourth argument of `play_at`).

| | |
|---|---|
| `Sfx.play(key)` | right at the ears, at full volume: the interface, and what the player at this computer does |
| `Sfx.by(who, key)` | what a fighter does with their own hands: reloading, drinking, an empty gun. At the ears if it's this player, over there and quietly if it's anybody else. **Use it for weapons and abilities,** or every bot in the level is heard as if it stood in the player's head |
| `Sfx.play_at(key, pos)` | something that happens in a place |
| `Sfx.shot(key, from, dir, reach)` | somebody else's gun. A fight between others is heard within the range of the gun, and 60 metres at most (`EARSHOT`); a shot that passes within 8 metres of you is heard from as far as the gun shoots |

`Sfx.sounded` tells of every sound that can be heard, from where and how loud: `gameplay_test -- --only=sounds` listens to it.

### 13.3 Developer keys
F3 fps, F7 / F8 debug speed, F12 screenshot, F5 editor ↔ playtest. These, Esc and the level editor's
keys are fixed; everything else is the player's to change (§13.5).

### 13.4 Settings (`forge/core/settings_table.gd`)
Every setting is a row: `page, name, kind, default, hint` and what its kind needs. The screen
(`SettingsView`, in the main menu and behind **Settings** in the pause menu) builds itself from the rows.

| Kind | Needs | Value |
|---|---|---|
| `toggle` | | `true` / `false` |
| `slider` | `min, max, step`, `show`: `"%"` or `"x"` (of 1), `"ratio"` (of the default), or a unit | a number |
| `choice` | `options` `[[value, text], ...]` | one of the values |
| `volume` | | decibels, shown as 0 to 100 % |

- *Pages:* Game (language, camera, field of view, Reflex Time, blood, shake, bob, drunken view, crosshair, colours, HUD and subtitle
  size, directions and minimap), Difficulty (§13.10), Controls (speeds, invert, hold or press once for aim, crouch
  and sprint, sticks, aim help, rumble), Keys (§13.5),
  Display (window, VSync, frame rate limit, render scale, smooth edges, shadows, contact shadows, glow,
  brightness) and Sound.
- *Reading one:* `Game.settings.fov`. *Changing one:* `Game.set_setting("fov", 90.0)`, which puts
  impossible values right, takes effect at once, emits `Game.settings_changed` and saves half a second later.
- *The file* is `user://settings.cfg`. It holds only what the player changed, so a new default still
  reaches everyone who never touched that setting. Values and keys that make no sense are dropped.
- *A game's own* go in `game/defs/settings.gd` (the manifest's `settings` table): `SETTINGS` (more rows),
  `PAGES` (`[["extra", "Extra"]]`), `DEFAULTS` (`{"fov": 95.0}`), `DIFFICULTIES` (§13.10) and `HIDDEN` (rows it doesn't
  offer; they stay at the default). Rows with `needs` leave by themselves: no `reflex` in `MOVEMENT`, no
  Reflex Time switch; one language, no question which (§13.12).
- *Display* is applied by `Video`. It starts from what `project.godot` says. Levels hand it their
  environment (`Video.adopt`): glow and contact shadows can be taken away and given back, never added to
  a level without them. The window, VSync and the frame rate limit are left alone while the game runs
  inside the Godot editor or with `--flags`.
- Scenes in `forge/tools/` run on the standard settings and keys, whatever the player has, and on saves of their own (§13.11).

### 13.5 Keys (`forge/core/keys.gd`)
`Keys.ACTIONS` lists every action with its standard keys. The player has two boxes for keys or mouse
buttons (the wheel counts) and one for a controller, per action. Giving a key to one action takes it
from another, and the page says so; `in` lists the places an action is used, and two that never meet
(`["hub"]`, `["arena"]`) may share. What's `["flight"]` (an Exoframe, §4.16) may share with anything that's only done on foot; `Keys.FLYING` lists
what a pilot uses as well. Esc always opens the menu.

- *Codes:* `"key:W"` (tables may say `KEY_W`), `"mouse:1"`, `"mouse:4"` (wheel up), `"joy:0"`, `"jaxis:5+"`.
  Keys go by their place on the keyboard, so WASD is ZQSD on a French one, and the page shows what's printed there.
- *A game's own* go in the same `game/defs/settings.gd`: `ACTIONS` (new ones, or other standard keys for
  the engine's), `HIDDEN_ACTIONS` (unbound and not listed), `GROUPS` (headings). Read one with
  `Input.is_action_just_pressed("lamp")`; for something a character does, add it to
  `ActorInput.BUTTONS`, so bots and other players can do it too.
- *Never write a key into a text.* `{key:interact}` becomes the key the player has, on the keyboard or the
  controller, whichever they touched last; `{key:move}` is all four directions. It works in objectives,
  radio lines, toasts, dialogue, cutscenes and character descriptions. In code: `Keys.fill(text)`,
  `Keys.label("interact")`, `Keys.prompt("interact", "Open")`.

### 13.6 Menus without a mouse (`forge/ui/menu_nav.gd`)
Every menu works with a controller, and with the arrow keys and Enter. `MenuNav` looks after the menu
that opened last: the first press picks a control and draws a ring round it, a line in the corner says
what the buttons do, and a move of the mouse takes over again.

| Button | Does |
|---|---|
| D-pad, left stick | next control that way; on a slider or a number, left and right change it. Held down, it repeats. |
| A / B | choose / back |
| LB RB, LT RT | turn the tabs, and the tabs inside them |
| X | an extra action, where there is one (empty a key's box, delete a letter) |

- An end screen is `hud.end_screen(title, words, success, [[text, callable], ...], table)`. Its buttons are always in sight: what's above them scrolls if there's too
  much of it (`FitScroll`, for panels of your own as well; the wheel, Page up and down, or the right stick).
- *Panels* (`ModalPanel`) and end screens are looked after by themselves. For a menu of another kind:
  `MenuNav.add(root)` once it's in the tree, and close it on `ui_cancel`. `wait` (seconds) keeps a panel that
  appears in the middle of a fight from being clicked away; `MenuNav.rest(0.3)` does the same for new choices.
- *Controls:* anything Godot has works as it is, and a control of your own does with
  `focus_mode = FOCUS_ALL`. The next one is found by where things are on screen; set Godot's
  `focus_neighbor_*` where that picks the wrong one. Lists in a `ScrollContainer` scroll along.
- *Tabs:* use a `TabRow` (`add(id, text)`, `turned`). *X:* `control.set_meta("pad_x", ["Empty", callable])`,
  or on the menu's root for all of it.
- *Text fields* open `TypePad`, letters to pick with a controller; number fields get digits.
- A press that closes a menu isn't seen by the game (`LocalBrain.let_go_first`): B doesn't also crouch.
- The level editor needs a mouse and a keyboard. It says so, and B goes back to the menu.

### 13.7 Tutorial prompts (`forge/missions/hints.gd`)
A line with the player's own keys in it, shown when it's of use and gone as soon as they've done what it says.
What somebody has done once, they aren't told again (the slot's `hints.dat`, §13.11; the setting, off and on again, starts over).

```json
"hints": [
	{"on": "start", "text": "{key:move} to walk, and look around", "do": ["move", "look"], "late": 4},
	{"on": "trigger:yard", "text": "Hold {key:sprint} to run", "do": "sprint"}
]
```

- *Where:* a level's sidecar; a `;` cell with `hint` and `hint_do`; the dialogue action `["hint", text, do]`;
  `Hints.tell({...})`; and `game/defs/hints.gd` for the ones that go with a situation anywhere in the game.
- `on`: any radio event (§7.4). `when`: a situation instead: `hurt, empty` (the magazine), `dry` (no ammunition left),
  `hunted, lost` (§13.8)`, ladder, zipline, hook` (one is near, or in reach)`, water, under_water, companion, companion_down`,
  `cold, hot, hungry, thirsty` (§7.15), `noticed` (somebody is beginning to), `behind` (somebody can be taken down), `body` (in reach), `alarm` or `flag:<x>`.
- `do`: an action of §13.5, or `move, look, sprint, aim, swim, climb, zipline, hook, slide, mantle, hurdle, roll, wall_kick, reflex, dive,
  takedown, carry, kill, trigger:<id>, objective:<id>, switch:<wire>, event:<story event>`; a list wants all of them. Without it, the line goes by itself.
- `late` seconds pass first, so nobody is told what they were about to do anyway; `time` limits how long it stays,
  `count` how often it has to be done, `again` shows it every time. `riding` is a vehicle's id: the line waits until they sit in one.

One is on screen at a time, never during a cutscene or a menu. `systems_test` and the validator check the rows.

### 13.8 Directions and the map (`forge/missions/wayfinder.gd`, `forge/level/seen_map.gd`)
The game says **what** to do and **roughly where**, never **how to get there**: no trail on the floor, no arrow round
the next corner. Finding the way is the player's part, and how much help they want with it is their choice (`guide`):

| Setting | What they get |
|---|---|
| Off | the words of the objective |
| Hints (default) | *Get your bearings* (T, or View on a controller): which way, which floor, about how far, a soft arc round the crosshair, and on the map a wide ring that isn't centred on the place. It fades, and needs a rest before the next one. The same place always gets the same ring, so asking again gives nothing more away |
| Markers | the exact place, always |

What they've **laid eyes on** is on the map for good, as an exact point: a hint takes you to the right part of the level, and
from there you look. Whoever has seen nothing new, done nothing and fought nobody for 75 seconds counts as `lost`, and a
tutorial prompt (§13.7) reminds them of the key.

**Whoever is really stuck** is shown the way after all. Five minutes without getting any closer to an objective, and a yellow ring stands roughly where the next one is, on the screen (at its edge with an arrow, if it's behind you) and on the maps, with the distance to the nearest ten metres,
until they get somewhere. Every bit of progress begins it afresh, and time in a fight doesn't count. *Show me the way when I'm stuck* makes it three minutes, ten or never; a level that gives no directions doesn't do it either. In code `Wayfinder.current.stuck`, in seconds.

**The map** (in the corner, and M for the big one, a storey at a time) shows the rooms the player has seen. Walls, shut
doors and elevators hide what's behind them, glass doesn't. Enemies are on it while in sight and 3 seconds after: triangles, full when they're after you, with a
dark middle while they search, hollow when they haven't noticed anything. Friends are round, and a locked door wears its keycard's sign (§13.13).
The big map has symbols for stairs, ladders, switches, platforms and elevators, as its legend does.
Settings: what I've seen / the whole floor / off, enemies on it or not, north up or turning along. A checkpoint
remembers all of it. Arenas show the whole floor, and only the enemies you've seen; M works there too. A mode can have circles and ways drawn on both maps: `HUD.rings`,
a list of `{at, r, color, shade}` and `{from, to, color}` in metres.
Inside something big out in space (§10.19) M is a map to turn about (`forge/ui/hall_map.gd`): a cage of lines for every hall somebody has been in, dashes for those next to them, doors, locked doors, goals, everybody who plays. The bearings name the hall then.

*Where an objective is*, it mostly knows by itself (`ObjectiveBase.spots()`): the targets, the terminal, the card and then its door, the
nearest three of those left. An `event` of the game's own can't know. In the sidecar, on any objective:

| Key | |
|---|---|
| `"at": [x, y, storey]` | it's at this cell |
| `"area": "vault"` | somewhere in this area (§10.8); it stays a ring as big as the area |
| `"guide": "exact"` | they know the place: on the map from the start |
| `"guide": "none"` | they'll have to look for it, and the bearings say so |

*For the level:* `"guide": false` gives no directions at all, `"map"` is `"seen"`, `"whole"` or `"off"` whatever the player prefers.
A radio row with `"map": "all"`, a storey (`"1"`) or an area's id puts that part on the map: a plan on a wall, a hacked camera.
In code: `Wayfinder.current.seen.reveal("vault")`, `Wayfinder.current.ask()`. Your own objective script says
where it is by overriding `spots()`: a list of `{"pos": Vector3, "node": Node3D}`, the node if there is one. The validator names
objectives nobody could give directions to.

### 13.9 Playing with a controller (`forge/actor/aim_help.gd`, `forge/core/rumble.gd`)
**Aim help** (Off, A little, Normal, A lot) steadies the stick. It never touches the mouse, and never bends a shot: bullets go
where the crosshair is.
- *Slow:* the stick turns more slowly over a body, so you don't shoot past it.
- *Follow:* the view keeps up with part of the way somebody moves. The rest is yours to track.
- *Settle:* it drifts to the middle of the body, between hip and chest and no higher.
- *Snap:* raising your sights within 7 degrees of somebody (Normal) turns you to them, once.

**Heads are left to the player.** Pushing the stick up lets go of the settling, and a crosshair they put on a head stays theirs until it leaves.
Recoil that climbs there doesn't count. There's no help towards anybody behind a wall, in smoke or cloaked, or
with your hands off the controller. The numbers are in `AimHelp.LEVELS`. Something else worth aiming at (it needs a `team`)
joins the group `aim_target`, as the training dummies do.

**Rumble:** whatever shakes the camera is felt too, so are the player's own shots and kills. `Rumble.play(heavy, light, seconds)` for
more. The stick also turns faster once it's been held all the way over for a moment, except while aiming.

### 13.10 Difficulty (`forge/core/difficulty.gd`)
For missions; arena bots have their own skill. Easy, Normal, Hard and Brutal are names for a set of seven settings, all of
them on a page of their own. Moving any one makes it "Your own". It can be changed on the menu's Missions and Story pages, in the middle of a mission
(whoever is there already changes too), and on the screen after a defeat.

| Part | Scales |
|---|---|
| `foe_damage` | everything enemies do to the player and whoever is with them |
| `foe_hp` | their health |
| `foe_aim` | how often they hit (never above 97 %) |
| `foe_react` | the time from seeing you to the first shot |
| `foe_notice` | the time it takes to be noticed, sneaking (§7.13) |
| `wave_size` | how many a wave brings; never fewer while an objective counts kills |
| `ammo_found` | ammunition in pickups |

Normal is 1 everywhere: the game as its tables say. **Balance your game on Normal.** Levels of your own go in `game/defs/settings.gd` and replace
the four, each part left out being 1; which one a new player starts on is `DEFAULTS`:
```gdscript
const DIFFICULTIES := {
	"story": {"name": "Story", "hint": "For the story.", "values": {"foe_damage": 0.4, "foe_aim": 0.6}},
	"normal": {"name": "As intended", "values": {}},
}
const DEFAULTS := {"difficulty": "story"}
```
Keep one called `normal`, or name another in `DEFAULTS`. To make something of your own harder or easier, read a part: `Difficulty.of("foe_damage")`.
`"HIDDEN": ["difficulty", ...]` takes it out of a game that shouldn't have it. A game with a setting called `difficulty`
of its own keeps that, and the levels stay out of the way.

### 13.11 Saves and save slots (`forge/core/save_slots.gd`, `safe_file.gd`)
Every slot is a game of its own: the story, campaigns with their checkpoint, best times, experience, and which prompts somebody knows.
Settings and keys belong to the computer. The main menu shows the slot and opens the page for them: play with another, copy, rename, empty.
New game asks before it takes a story's place, and offers an empty slot.

- *How many:* `SAVE_SLOTS` in the manifest, 3 unless you say so. With 1 there are none, and nothing about them shows.
- *Where:* the first slot is the files a game always had, `user://save.json`, `campaign.dat`, `progress.dat` and `hints.dat`, so nobody loses
  anything to an update. The others are the same in `user://slot_2/` and so on. `user://slots.cfg` has names, time played and which one is in use.
- *Something of your own per slot:* small things are story flags. A file goes into `SAVE_FILES` (`["codex.json"]`), so that copying and
  emptying take it along; `SaveSlots.path("codex.json")` says where it is. Read it afresh when `Story.started` is false.
- *The story saves itself* when the player comes back from a mission, goes to the menu from the hub or closes the window there. That's a setting
  (`autosave`); saving by hand is where it always was. `Story.save_game()`, `Story.autosave()`.
- *Writing one:* `SafeFile.write(path, dictionary)` and `SafeFile.read(path)`. What's new goes beside the old file and takes its place only when
  it's complete, and the one before stays as `.bak`. If the newest is damaged, that one is read and the menu says so; if both are,
  the story isn't offered, so nothing gets saved over it by accident.
- *Tests and pictures* use a folder of their own in `user://tools_saves/`, gone when they're done: scenes in `forge/tools/`, `--autoshot`, and any scene started with `--own-saves`. Nothing of
  the player's is read or written then.

### 13.12 Other languages (`forge/core/lang.gd`, `forge/lang/`, `game/lang/`)
A text in the code or in a table is what its translation is looked up by, so a game in one language has nothing to do. Translations are
`.po` files, a format every translation program reads. The engine's own menus and messages come in German, Spanish, French, Brazilian
Portuguese and Japanese (`forge/lang/`). A game is offered in the language it's written in (`LANGUAGE` in the manifest) and in each it has a file for
in `game/lang/`; with none, the player isn't asked. Texts without a translation are shown as they are.

```
godot --headless --path . res://forge/tools/lang.tscn                     # how far every language is, and what's wrong
godot --headless --path . res://forge/tools/lang.tscn -- --new=it         # starts one
godot --headless --path . res://forge/tools/lang.tscn -- --update         # after changes: puts new texts into every file
godot --headless --path . res://forge/tools/lang.tscn -- --lang=it --missing          # what's still to do
godot --headless --path . res://forge/tools/lang.tscn -- --lang=it --fill=<file>      # takes it from a list: text, tab, translation
```
The tool finds the texts by itself: names, descriptions and lines in the tables, objectives, radio and signs in the levels, dialogue, cutscenes, and what
scripts hand to `Lang`, a label, a button or a message. It notices a missing `%s`, a lost `{key:jump}`, a wrong number of plural forms and texts that are
put together so that nobody could translate them. When a text has changed a little, its translation stays but is marked `fuzzy`, and isn't
shown until somebody has read it and taken the mark away.

**In a script** a text on a `Label` or a `Button` needs nothing. What's put together does:

| | |
|---|---|
| `Lang.t("%s is down", name)` | words that are texts themselves are looked up as well |
| `Lang.n("%d point", "%d points", left)` | some languages have three forms, some have one |
| `Lang.c("door", "red")` | one word in English, two in others: the first part says where it's used |
| `Lang.later("%s has the %s keycard", [who, color])` | for what is shown somewhere else or later: messages to other players, objectives. Whoever reads it gets it in their own language |
| `# not translated` at the end of a line | keeps the tool off it |

Never build a sentence out of pieces (`"Find " + what`): other languages put the words in another order. A translator can too, with `{0}` and `{1}` in place of `%s`. Listen to
`Game.language_changed` if you keep something put together on the screen.

- *Forgotten something?* `-- --lang=strange` on any scene shows the game in a language nobody speaks: every text the tool found is between ⟦ and ⟧ and a third
  longer. What isn't was never looked up, what doesn't fit wouldn't in German either, and both are printed while you play. `lang_test` does this with every menu.
- *Trying one out:* `-- --lang=de`.
- *Other words for the engine's texts,* in any language: put them in the game's file, which goes first. `lang.tscn` leaves them there.
- *Letters:* the standard font has Latin, Greek and Cyrillic ones. Everything else comes from the fonts of the player's computer, or from one you bring: `FONTS` in the manifest, `{"ja": "res://game/fonts/x.ttf"}`.
  Languages written without spaces (Japanese, Chinese, Thai) need `internationalization/locale/include_text_server_data` in the project settings to break their lines in a build; it's on.
- *Painted on:* signs built into a level stay as they are, like in a film, and so does the level editor.
- Arabic and Hebrew haven't been tried: the menus would have to run the other way round.

### 13.13 Colours for everybody (`forge/core/palette.gd`, `forge/level/emblem.gd`)
One man in twelve and one woman in two hundred can't tell some colours apart, mostly red and green. So no colour is ever the only thing that tells you something, and
the setting *Colours* has two more sets of them, for red-green and for blue-yellow colour blindness.

**Signs.** Red keycards, their doors and locks wear a triangle, blue ones a disc, gold ones a star, in the level, on the HUD and on the map. A switch and what it works share one of eight others
(`Wires.emblem_of()`). The red team has the triangle and the blue one the disc, on flags, markers and names. `Emblem.plate()` puts one on something in a level, `Emblem.draw()` on the screen.

**Colours** are asked for by what they mean: `Palette.of("foe")`, `UiKit.DANGER`, `Door.LOCK_COLORS`. The roles are in `Palette.STANDARD`. A game's own go in the manifest, for everybody or for one kind of eyes:
```gdscript
const COLORS := {"standard": {"goal": "#ff9d00"}, "red_green": {"goal": "#ffd000"}}
```
`palette_test` works out how each pair in `Palette.TOGETHER` (what is seen side by side) looks to the people a set is for, and fails when two are too much alike; your own are measured too. Whoever has
painted something keeps an ear on `Game.colors_changed`.

- *Looking for yourself:* `-- --see-as=deutan` (`protan`, `tritan`, `grey`) on any scene shows the game the way somebody sees it who lacks one kind of cone, `-- --colors=red_green` tries out a set. Both together show what the setting does for them.
  `grey` is the hardest exam: can you still play?
- *Your own things:* if a colour means something, give it a shape, a word or a place as well.

### 13.14 What a pilot sees (`forge/ui/frame_view.gd`)
Out in space the HUD has something of its own; the small map is off there, and the big one is for the inside of things (§13.8). On top, how loud you are and how close somebody is to noticing you, as an eye and in words. In an Exoframe also its speed, shield, hull, charge and rockets, whether the
arms or the guns are out, which way it drifts, what an arm could take and what that would do, and a ring round whom the rockets are finding. Whoever hunts you is marked round the crosshair, so that nobody is shot at from nowhere. The ways in are named at their
places with the distance (*Directions* switches that off), and near an empty socket the nearest thing that fits is marked, or the socket when you carry one.

---

## 14. Tests and tools

```
godot --headless --path . res://forge/tools/check_scripts.tscn     # compile every script; list warnings
godot --headless --path . res://forge/tools/procgen_test.tscn      # generate + validate levels
godot --path . res://forge/tools/hazard_test.tscn                  # fire, gas, shock, traps, elevator, music
godot --path . res://forge/tools/gameplay_test.tscn                # movement, Reflex, weapons, melee, abilities, enemies, reactions, blood, ragdolls
godot --path . res://forge/tools/systems_test.tscn                 # data audit, story, dialogue, life-sim, shop, save, objectives
godot --path . res://forge/tools/cutscene_test.tscn                # every scene is sound; playing, skipping, replaying
godot --path . res://forge/tools/americano_test.tscn               # every body and sculpt builds; moods, feet, hair, hands, the level look
godot --path . res://forge/tools/longlevel_test.tscn               # areas, sealed doors, checkpoints, campaigns, the report, what wide levels do; whole long missions walked start to finish
godot --path . res://forge/tools/fights_test.tscn                  # special moves, boss phases, companions
godot --path . res://forge/tools/progress_test.tscn                # experience, upgrades and their screen, tutorial prompts
godot --path . res://forge/tools/terrain_test.tscn                 # ladders, water, swimming, who drowns, elevators and who rides them; the waterworks and the high rise to the end
godot --path . res://forge/tools/platform_test.tscn                # switches and what they work, platforms and who rides them, falls, edges caught; the switchyard to the end
godot --path . res://forge/tools/rope_test.tscn                    # ziplines and the grapple hook, who else uses them, what counts as a way; the cableway to the end
godot --path . res://forge/tools/stealth_test.tscn                 # being noticed, light, noise, takedowns, bodies, cameras, the alarm, rounds; after hours to the end
godot --path . res://forge/tools/weather_test.tscn                 # kinds of weather and what they do, lightning, fires, warmth, food and water; whiteout to the end
godot --path . res://forge/tools/waves_test.tscn                   # who comes in a wave, points, buying, perks, going down and helped up; the graveyard shift
godot --path . res://forge/tools/match_test.tscn                   # match modes, Capture the Flag, bots that play it; twin yards
godot --path . res://forge/tools/royale_test.tscn                  # battle royale: the rules, the ring, the jump, loot, the item bar, tiers, guns that are one of a kind, being out, pairs, a whole one played by bots, bots nobody can see, fifty at once; the sample's four maps
godot --path . res://forge/tools/land_test.tscn                    # hills and what stands on them, roads, grounds, who walks up where; maps made to order, in both art styles
godot --path . res://forge/tools/vehicle_test.tscn                 # getting in and out, driving, hills and water, who gets run over, damage; bots at the wheel; where vehicles stand
godot --path . res://forge/tools/space_test.tscn                   # flying an Exoframe, its arms and guns, floating in a suit, who notices whom out there, what the arms can work on, checkpoints; halls, their doors, lamps and map; cutters, plates, a keeper, an airlock; decks to walk on high up in it; the freighter from outside to the crew's airlock, and on foot from there to the bridge
godot --path . res://forge/tools/net_test.tscn                     # two copies of the game over the network: a mission, waves, flags, a battle royale, two in one car, two out in space and aboard, slow loading. Starts the second one by itself
godot --path . res://forge/tools/saves_test.tscn                   # files that survive a crash, save slots and their menu, the story saving itself
godot --path . res://forge/tools/sound_test.tscn                   # sounds and music made in code, takes, steps by what's underfoot, lists that take turns
godot --path . res://forge/tools/settings_test.tscn                # settings, the file they're kept in, key binding with real key and controller events, the screen
godot --path . res://forge/tools/menu_test.tscn                    # every control of every menu reached with a controller; using them; nothing leaking into the game
godot --path . res://forge/tools/assist_test.tscn                  # the map of what you've seen, directions, aim help and rumble, difficulty
godot --path . res://forge/tools/lang_test.tscn                    # looking texts up, every translation file, switching, every menu in a language nobody speaks
godot --path . res://forge/tools/palette_test.tscn                 # colours seen side by side through colour-blind eyes, the signs beside them, repainting
godot --path . res://game/scenes/level_editor.tscn -- --editor-test
godot --headless --path . res://forge/tools/lang.tscn              # how far every translation is, and what's wrong with it (§13.12)
godot --headless --path . res://forge/tools/repo_check.tscn        # a game can't be pushed to the engine's repository
godot --headless --path . res://forge/tools/new_map.tscn -- --name=<name> --players=<16, 30, 50> --style=<voxel, americano>     # makes a map for a battle royale (§10.17)
godot --headless --path . -- --check-build                         # is every file there, and does it start? For exported games: <game> --headless -- --check-build
godot --headless --path . res://forge/tools/level_report.tscn      # how long is every mission? --level=<id or path>, --procgen=<template> --size=<s> --seed=<n>, --min-seconds=<n>
godot --path . res://game/scenes/mission.tscn -- --level=<path> --runner=<id> --autoplay --autoshot=<png> --wait=<s>
```
Flags: `--level`, `--runner`, `--mode`, `--bots`, `--procgen=<template> --seed --size --storeys`,
`--time-scale`, `--autoplay`, `--autoshot` (the player's own saves are left alone), `--own-saves` (likewise, for a scene of your own that takes pictures or tests something), `--wait` (seconds from the first picture), `--press=joy:12,joy:0` (pressed one after the other
before the screenshot, codes as in §13.5; settings aren't saved then), `--view=tp`, `--weapon=<key>` (start holding it),
`--lang=<code>` (`strange`: §13.12), `--colors=<set>`, `--see-as=<eyes>` (§13.13), `--tab=<page>` (main menu page), `--settings=<page>` (with `--tab=settings`), `--at=x,y[,rot[,storey]]` (start on a cell), `--host`, `--join=<ip>`, `--port=<n>`; with `--host`: `--play=<ffa, ctf, waves, mission...>`, `--bots=<n>`, `--start-after=<s>`.
Scenes: `--cutscene=<id>`, `--sheet[=<seconds>]`, `--no-cutscenes` (missions start without them).
Editor: `--level=<path>`, `--top` (top-down, north up), `--brush=<catalog id>`, `--rot=<0-3>`,
`--storey=<n>`, `--hover=x,y[,x2,y2]` (the cursor on a cell, or a rectangle being dragged), `--near=<metres>` (the camera
on that cell), `--look=<camera mark>`, `--scenes[=<id>]`, `--report`, `--select=x,y` (a cell), `--select-prop=<n>` (a free prop, light or grapple point), with `--connect` or `--route` as if by N or T (§11.5).
After adding a script with a new `class_name`, run `godot --headless --path . --import` once so
the class is registered.

Every test also runs with `--headless`, and GitHub runs them that way on every push
(`.github/run_checks.sh`, `docs/SHIPPING.md`). Nothing is drawn then (`Game.no_screen`): a check that needs a
picture or a window calls `seen()` in place of `check()`, and is left out. Never wait for
`RenderingServer.frame_post_draw` without looking at `no_screen` first: it doesn't come.

---

## 15. Story, quests, dialogue, life-sim

- **Story** (`Story`): flags; quests with steps that complete on events
  (`{"event": "mission_complete", "job": "x"}`, optional `count`); rewards (money, items, flags,
  affection, experience, follow-up quests); `Story.emit_event(name, data)` from anywhere; save / load (§13.11).
- **Dialogue** (`DialogueRunner`): node trees with `speaker, text, choices, next, if, do`;
  conditions (`flag, quest, step, money, affection, item, time, tier, with, without`); actions (`flag,
  quest_start, money, item, affection, shop, jobs, job, sleep, heal, event, upgrades, xp, points, join, leave,
  hint, wire, weather, goto, end`).
  `DialogueRunner.radio()` for non-blocking mission chatter.
- **Life** (`Life`): money, clock (sleep, rest), needs (hunger / energy / mood), inventory,
  items with effects and next-mission buffs, shops, relationships, job board launching missions
  (fixed levels or procedural contracts).

### 15.1 Cutscenes (`game/defs/cutscenes.gd`)
In-engine scenes with the real level and the real characters, written as a list of steps. While one
runs the player can't move or be hurt, enemies hold still and the HUD hides; afterwards everything
is handed back. Esc skips, and skipping still runs every story step.

```gdscript
"bram_hello": {"name": "Bram's counter", "level": "res://game/levels/hub.txt",
	"on": {"event": "entered", "scene": "hub"}, "if": {"not_flag": "met_bram"},
	"steps": [
		["cut", "cam_counter"],                       # a camera placed in the editor
		["walk", "player", "at_counter"],             # a mark placed in the editor
		["cut", {"on": "bram", "size": "close"}],     # or framed on someone, no mark needed
		["say", "bram", "You're new.", {"mood": "smug"}],
		["do", [["flag", "met_bram", true]]],         # any dialogue action
	]},
```

- **Starting one:** `on` (a Story event) with `if` (dialogue conditions); a dialogue action
  `["cutscene", id]`; `"cutscene": id` on a mission's radio row; or `Cutscene.play(id)`.
- **Scene keys:** `steps, on, if, once, level, runner, skip, manual, bars, hud, freeze, enemies,
  restore, handheld, keep_music`.
- **Steps:** camera `cut, move, zoom, look, shake, bars`; words `say, caption, title, dialogue`;
  people `walk, run, place, face, gaze, pose, anim, mood, emote, hold, drop, show, hide, spawn,
  remove`; screen and sound `fade, flash, sound, music, weather`; flow `wait, together, if, do, script,
  mission, goto, end`. Arguments are in the header of `forge/story/cutscene.gd`.
- **Camera on the move:** `look` on a cut turns the camera to keep someone in the picture; `follow`
  carries it along with them, through walls if they're in the way, so give it a clear run.
- **Opening a place:** a scene that starts as its level loads (`"on": {"event": "entered", ...}`)
  holds the screen black until its first shot is ready, so the level never flashes up first.
- **Marks** are named spots and cameras in a level (`marks` in the sidecar). Place them from
  the editor's palette; a camera mark shows its picture and can be looked through. The Cutscenes
  button lists, edits and plays the scenes, including a level's own (`cutscenes` in the sidecar).
- **Watching:** main menu → Scenes lists them all. A replay doesn't touch the save.
- **Checking:** `Cutscene.problems()` finds unknown steps, marks, actors and moods; the level
  validator and `cutscene_test` run it over every scene. `cutscene.tscn -- --cutscene=<id> --sheet`
  saves a contact sheet of the scene.

## 16. Multiplayer

Matches with bots or people, missions and waves together. One player hosts, the others join by IP address: in the same network that's all, over the internet
the host has to open the port (24680 UDP) in their router. There is no server of yours to run, and none that finds games for players.

### 16.1 The menu page and the lobby (`forge/ui/match_setup.gd`, `lobby_ui.gd`, `forge/net/net.gd`)
`MatchSetup` has the rows that say what is played: which mode, waves or a mission; where; bots and their skill, or companions; the score to win. It's on the menu's *Multiplayer* page and in
the host's lobby, so what you can play alone you can play with others. It offers every level that fits:

- an arena (`"mode": "arena"`), for the modes in its `modes` or, without that, for all of them but the battle royale, which has to be named;
- a mission in the game's missions table, or one of the player's own from the editor. With a `waves` objective it's under *Waves*.

In the lobby everybody picks their character and, in team modes, their side. Guests read what the host has chosen. A level the guests don't have, from the host's editor, is sent to them. When it's over,
the host can play again, go on to the next or take everybody back to the lobby.

Up to sixteen people can be in one game (`Net.MAX_PEERS` is how many can join); a level for more is filled up with bots. A machine that loads a big level says nothing for seconds, and the others wait for it: up to 90 seconds
while a level loads (`Net.PATIENCE`), a few once everybody plays.

Whoever joins with another game (`TITLE`) or another version is told so and not let in: levels and tables have to be the same on every machine. The engine's version is compared, and your game's own,
`application/config/version` in the Project Settings. Raise that one with every build you give to people.

*In code:* `Net.host(port)`, `Net.join(ip, port)`, `Net.roster` (peer id → name, char, team), `Net.start_match(params)`, `Net.to_lobby()`.

### 16.2 Who decides what (`forge/net/play_scene.gd`, `foe_sync.gd`)
`PlayScene` is what a mission and a match have in common. Each player's own machine decides about that player: where they are, what they shoot, their health. The host decides everything else: enemies, bots,
companions, what's broken, open, burning or switched on, the score. A guest's level is a copy that is told, and what a guest's player does to it goes to the host: a hit, a hand on something, a noise.

So content needs nothing for it: enemies, weapons, abilities and level files are the same, and what an ability throws with
`Projectile.spawn()` is seen by everybody. For something of your own in `forge/level/` or the like:

| | |
|---|---|
| it has `save_state()` and `load_state(d)` | then the guests see it too: what a checkpoint can remember can also be sent |
| `net_state() -> Dictionary`, `net_load(d)` | if the guests have to know something else, or more often |
| `net_gone()` | how it goes when the host's copy is gone. Without it, it's just removed |
| `var net_use := true` | using it is up to the host, who runs its `interact()` for the guest's player |
| `PlayScene.guest()` | true on a guest's machine: don't decide anything there |
| `PlayScene.mine(node)` | is this body ours to decide about? |

`PlayScene.here` is the scene being played. Online nothing pauses, there is no Reflex Time and no cutscene plays. A dialogue the radio
starts is read out as lines, and talking to somebody opens the box for whoever talks while the others play on.

**What it doesn't do:** lag compensation (a hit counts where the shooter saw it), protection against cheats, and joining a match from outside: friends type the host's address.

### 16.3 Matches, and Capture the Flag (`forge/match/arena_match.gd`, `flag_game.gd`)
`ArenaMatch`: free-for-all, team deathmatch, duel, Capture the Flag; bots that even out the teams; respawns at the safest spawn; score and time limits; scoreboard (Tab) and results, both a `ScoreTable`. Modes are rows of `MODES`:
`name`, `teams`, `max_bots`, `respawn` (seconds), `time` (seconds, 0 without a limit), `score` and `most` (what it takes to win: suggested and at most), `flags` (true for Capture the Flag), `royale` (true for a battle royale, §16.5), `squad` (how many are on one side there), `bots` (how many the menu starts at, and the most there are unless a level says otherwise) and `listed`
(true: only levels that name this mode in `modes` are offered for it). For a mode with `bots`, a level's `"max_players": 30` is how many it holds: the menu then starts at 29 bots, and `max_bots` (49) is the end of it.

Bots notice who they can see, and shoot by their skill. Close up they put away what would blow them up as well.

Beds, shops and other props to use are only props in a match: nobody sleeps or buys coffee there. A prop that should work all the same says so in its row: `"interact": {"type": "...", "match": true}`.

**Capture the Flag.** Walk into the other team's flag to take it, and bring it to your own, which has to be at home. Whoever falls drops it; its own team sends it back by touching it, anybody of the
others can pick it up again, and after 20 seconds it goes home by itself. Everybody sees where both flags are, on the picture and on the map. A third of a team's bots stay at home, the others go for the
flag, and all of them drop that to bring one home, to go after a thief or to walk with whoever carries.

In a level each flag is a row in `props`: `{"flag": "red", "pos": [7.5, 0, 34.5]}` and `"blue"`. Without them they stand in the middle of where the teams start (`R` and `B` cells), so every arena with
teams can be played. A good one has two ways home at least, one short and open, one longer and covered: `arena_twin_yards` has three.

**Signs.** `HUD.marks` is a list a mode can fill as often as it likes: `{pos, color, shape ("flag", "help" or "spot"), text, k}`. They're drawn over the picture with the distance, at its edge if it's behind you, and on the map.

### 16.4 Missions together (`forge/missions/coop.gd`)
Any mission can be played by up to four, except those a level keeps for one player with `"coop": false`, and sneaking ones (`"stealth": true`): guards only know one player to notice. The host's
checkpoints are everybody's: whoever is out is back at the next one, and after a defeat all of them start from the last. Objectives, doors, keycards and what the radio says are shared; health, ammunition
and guns lie there for each player. Experience and points are each player's own. In a level out in space (§10.19) everybody gets an Exoframe, and `"crew": 2` on a thing or a guard keeps it for two players and more. A mission won together counts as done in everybody's own save; the jobs
of the story are for one player. In waves, whoever is out comes back when the wave is over.

`COOP` in the manifest changes the numbers (`Coop.RULES`): `on` (false: no missions together), `most` (4 players), `wait` (seconds for the others to load, 20), `foes` (tougher by this share for every other player, 0.25),
`down` (seconds on the floor, 30), `help` (seconds to get somebody up, 1.6), `health` (what they get up with, 0.4), `back` (seconds until somebody nobody helped is back beside the others, 40; 0: never).

`net_test` starts a second copy of the game and plays a mission, waves and matches with it over the network of this one computer.

### 16.5 Battle royale (`forge/match/royale_game.gd`, `closing_ring.gd`, `airship.gd`, `royale_bots.gd`, `far_play.gd`, `spectator.gd`)
Sixteen, thirty or fifty, people or bots, jump from an airship over one big level with nothing but their fists, look for guns, choose what to carry in the five places of their item bar (§6.12), and a ring closes in on them until one is left, or one pair (`royale_pairs`). Whoever
falls is out for good, leaves what they carried, and can watch the others: fire for the next one, aim for the one before. A pair helps each other up like in a mission; online, the lobby's order says who
is with whom. Players keep their character's abilities.

**A level for it** says `"modes": ["royale", "royale_pairs"]` and has places for loot, the cell `O`. What lies there is another thing every time. The option `loot` says a little: `rich` (two guns, and the rare ones
are likelier), `guns` (always one) or `supplies` (never one). What it takes besides:

- room, and `"max_players"` to say for how many. Without it a level is for 16. The sample has one of each size:

  | Level | Cells | | Fighters | Places with a name | Loot | A match takes about |
  |---|---|---|---|---|---|---|
  | `arena_harrow_vale` | 110 x 110 | 330 m | 16 | 10 | 127 | 4 minutes |
  | `arena_larkmoor` | 220 x 220 | 660 m | 30 | 12 | 297 | 6 to 7 minutes |
  | `arena_tarrow_reach` | 330 x 330 | 990 m | 50 | 23 | 535 | 7 to 9 minutes |
  | `arena_halcyon_ridge` | 330 x 330 | 990 m | 50 | 24 | 538 | 7 to 9 minutes |

  Harrow Vale, Larkmoor and Tarrow Reach are voxels on one level: farmland, a cold heath, dry country. Halcyon Ridge is drawn, and has all of that in one: meadows, heath and desert round a lake and a forest, and a base on a mountain
  with snow on it (§10.16);

- seven to ten places for loot for every fighter, three (and 24 in all) at the very least; the good ones where it's hard to get to, or where everybody goes;
- places with names (`areas`, §10.8): they're written on the map, and people say "the mill" and not "left of the third house";
- cover on the ways between them, `"fence": true`, `"ground": true` and `"no_fall_damage": true`; and nothing higher than the airship flies (92 m);
- for more than sixteen: rules of its own. Longer stages for a longer way, a higher and longer flight (Larkmoor: 120 m and 38 seconds, Tarrow Reach: 160 m and 54), and a smaller `spare`, or half of them are gone before the first
  circle has closed. The airship grows with `max_players` by itself. Read §10.15 as well.

**The quickest way to one is to have it made** (§10.17): any size, either art style, hills or none, a choice of biomes. By hand:
`_harrow_vale()` in `game/tools/gen_levels.gd` builds the sample's smallest, with a `house()` that can be used again: a row for each house, with its doors, furniture and loot.
`game/tools/gen_places.gd` builds the two large ones: nineteen kinds of places as pieces that can be turned, and `vale()`, which puts them down where a list says and does everything between them: a river, lakes, roads, knolls, huts, crates, hedges,
woods and places to start. A map like that is a list of names and numbers (`_larkmoor()`, `_tarrow_reach()` in `gen_levels.gd`). The validator counts the places and reads the rules.

**The rules** are the manifest's `ROYALE`, and a level can change them again with `"royale": {...}`. Everything left out is as it is in `RoyaleGame.RULES`:

| Key | |
|---|---|
| `start` | `"fists"`, or `"own"`: with their character's own weapons |
| `from` | `"air"`, or `"ground"`: at the level's `S` cells |
| `height`, `flight` | how high the airship flies (metres), and how long it takes across (seconds) |
| `share` | of the places that have something, 0.88 |
| `loot` | `{"pistol": 10, "rocket": 1}`: which guns there are, and how common each is. Empty: all that lie in levels, alike |
| `slots` | places on the item bar, 5. With 0 everybody carries all they find |
| `tiers` | `{"b": 60, "a": 29, "s": 11}`: how common each tier of a gun is. Empty: guns are what they are |
| `uniques` | how many guns that are one of a kind lie in the whole level, 2 |
| `aid` | `{"bandage": 10, "medkit": 3}`: what heals and shields, and how common each is. Empty: every item that can be carried (§6.12) |
| `vehicles` | the share of the level's vehicles (§4.14) that is there, 0.7: others every time. The menu offers none, some and many |
| `spill` | false: whoever falls leaves nothing |
| `spare` | the share of their damage that bots do to each other, 0.5. With 1 it's over in two minutes |
| `far` | false: every bot is real all the time, wherever it is (see below) |
| `stages` | the ring: `[{"wait": 85, "close": 45, "size": 0.62, "hurt": 2}, ...]`. Seconds it waits and closes, how large it is then (1: half the level's longer side), and the health it costs a second to be outside |

Every circle lies inside the one before, and the last spot is always somewhere that can be stood on and walked to. The ring, the airship's way, the loot and the vehicles all follow from one number, so online the host only
sends that number and the time.

**Tiers** (`forge/core/tiers.gd`). A gun that's found is a B, an A or an S: a letter as well as a colour, on the item bar, over the gun and on its glow. An A does a tenth more damage, an S a fifth, and both reload quicker, are steadier and more precise; an S
holds a quarter more rounds. In code it's a key with a tier behind it, `"rifle@s"`, that works wherever a weapon's id does. A game changes the numbers, or adds a tier, with `TIERS` in its weapons table: `{"s": {"damage": 1.3}}`,
shares and not sums. A row with `"tiers": false` is always found as it is.

**One of a kind.** Rows that say `"tier": "sss"` aren't better versions of anything but guns with an idea of their own, and a `desc` that is read out when they're picked up. Only `uniques` of them lie in a whole level, at `rich` places if there are any. The sample's:

| | |
|---|---|
| Magpie | an SMG that gives part of every hit back as shield (`leech`) |
| Mule Kick | a shotgun that throws over whoever it hits, and whoever fires it: shoot at the ground and fly (`push`, `shove`) |
| Undertow | a launcher whose shell drags everybody near to where it lands, and then bursts (`pull`) |
| Stormcaller | lightning that jumps on from one to the next (`chain`) |
| Long Look | a rail rifle that sees and shoots through walls (`sees`, `through`) |

A new one is a row with `"like": "<the gun it comes from>"`, what's different about it, and a model (§6.1).

**Bots** choose somewhere to come down that isn't where everybody goes, look for a gun first and then for what they lack, swap for better ones, patch themselves up when nobody's near, take a vehicle when it's far, leave for the next circle in good time, and help their mate up. At first they notice only
who is near, later from further off (`RoyaleBots.SIGHT`), and never who is behind them. A match for sixteen on Normal lasts three to four minutes with bots alone.

**Bots nobody can see are played by numbers** (`FarPlay`). Fifty bodies that walk, look, aim and shoot are too much for one computer, and most of them are half a kilometre away. So whoever is far from everybody's eyes is only a row of
numbers: their body is switched off, and four times a second they get on along their path, pick up what lies there, and shoot at each other by the chance of a hit, with the gun, the rounds and the skill they have. They want the same things
as the real ones (`RoyaleBots` decides for both), the ring hurts them the same, mates help each other up, they drive, and what they leave lies where they fell.

- *Who is real:* everybody within 110 m of a player, 240 m where they look, and up to 430 m through a scope; everybody within 45 m of a real one, so that no fight is half and half; and everybody in the air. On a map of 660 or 990 m
  that's 10 to 25 of them. They turn real where they are, with what they have, long before anybody could make them out, and turn into numbers again only 15 % further out.
- *Whose eyes:* those of every player online too, and of whoever watches after being out. Then it's the one they watch that counts.
- *Real, but not the closest:* how often somebody looks about and decides goes by their place in the queue. The three closest to anybody's eyes do at every step (120 times a second), the next seven at every other one, and everybody after that at every
  fifth; further off than 45 m it's every other one at most. In between they go on moving and falling as they were (`ForgePlayer.light`: how many steps). So a crowd costs little more than ten of them, wherever it meets.
  `FarPlay.FULL` and `HALVES` are the two numbers.
- *What it can't do:* no jumps, abilities, explosions or wounded walls out there, and shots nobody could see aren't heard. If a mode needs every bot to be real, say `"far": false`, and keep to 16 or so.

`scene.royale.far.real_ones` says how many are real right now. For numbers of your own (a war at the horizon, a herd), `ForgePlayer.set_away(true)` is the switch.

`ClosingRing`, `Airship` and `Spectator` work by themselves too: a ring that closes in on the last wave, a way in for a mission.
