# BERT-FORGE

[![Checks](https://github.com/OgBertCo/BertForge/actions/workflows/checks.yml/badge.svg)](https://github.com/OgBertCo/BertForge/actions/workflows/checks.yml)

**A Godot 4 foundation for voxel and cartoon action games: first-person boomer shooters, third-person action,
and everything between.** Movement, gunplay, melee, abilities, enemy AI, hazards, missions,
story, cutscenes and life-sim systems, procedural levels, co-op, endless waves, matches with bots, a battle royale, vehicles, zero gravity, and a 3D
level editor, all driven by data tables so a new game is mostly a matter of filling in rows.

It ships with a small neutral sample game, *Test Facility 7*, so every system has something to
run on. You can play it today, then reshape it into your own game by hand or with an AI agent.

![First person in the firing range](docs/images/first_person.jpg)

| | | |
|---|---|---|
| ![Main menu with the operator preview](docs/images/menu.jpg) | ![Third-person hub with life-sim HUD](docs/images/hub.jpg) | ![Arena match against bots](docs/images/arena.jpg) |
| Main menu, eight playable characters in three art styles | Third-person hub: shop, NPCs, needs, day clock | Arena vs bots, free-for-all / teams / duel |
| ![Level editor with a ramp shown under the cursor before it's placed](docs/images/editor.jpg) | ![Fire spreading across oil and crates](docs/images/hazards.jpg) | ![The Americano, a level drawn in ink and flat colour](docs/images/americano.jpg) |
| 3D level editor that shows what you're about to place | Systemic hazards: oil, fire, gas, shock, traps | Chibi no Americano: ink lines, flat colour, faces that act |
| ![Eight Chibi no Americano characters side by side, among them a red oni and a white rabbit](docs/images/americano_cast.jpg) | ![A cutscene close-up with subtitles](docs/images/cutscene.jpg) | ![Holding a drawn tommy gun outside the diner](docs/images/americano_fp.jpg) |
| The sample cast, built from recipes in a data table | In-engine cutscenes from a list of steps | Guns drawn in the style, in first person |
| ![Climbing out of a basin onto an island with a pump](docs/images/waterworks.jpg) | ![A boss leaping, with a red ring on the floor where it will land](docs/images/boss.jpg) | ![The screen where points are spent](docs/images/upgrades.jpg) |
| Water to wade, swim and dive in | Bosses with phases, and attacks you can see coming | Experience and upgrades between missions |
| ![Platforms over a glowing drop, some of them there only for a moment](docs/images/switchyard.jpg) | ![The level editor with a line from a lever to the gate it opens](docs/images/wires.jpg) | ![A map with the rooms seen so far](docs/images/map.jpg) |
| Moving, blinking and crumbling platforms over a long drop | Two clicks connect a lever with what it works | A map of what you've seen, and no more |
| ![Riding a cable down to an island over a sea of mist](docs/images/cableway.jpg) | ![Swinging on a rope under a broken bridge](docs/images/swing.jpg) | ![The level editor with a grapple point over a ledge](docs/images/ropes.jpg) |
| Ziplines, for you and for whoever is after you | A grapple hook to climb and swing with | Hang up a point and the editor shows where it leads |
| ![A guard in a dark office, and an arc over the crosshair that points at them](docs/images/after_hours.jpg) | ![Standing behind a guard who hasn't noticed](docs/images/takedown.jpg) | ![The level editor with the guards' rounds and what a camera sees](docs/images/guards.jpg) |
| Guards who take a moment to notice you | Takedowns from behind | Rounds and cameras, drawn into the level |
| ![Enemies coming at a player whose gun rack and points are in the picture](docs/images/waves.jpg) | ![Running home with the blue flag on the back](docs/images/capture_the_flag.jpg) | ![The lobby with three players and what the host has chosen](docs/images/lobby.jpg) |
| Endless waves, with points to spend on guns, perks, traps and doors | Capture the Flag, with bots who know the game | Matches, waves and missions with friends |
| ![A drawn motel at night: a pool, umbrellas, and a gallery that runs round the yard](docs/images/motel.jpg) | ![A guest in pyjamas beside the pool and a bellhop in mid-leap](docs/images/motel_waves.jpg) | ![A bellhop behind a boarded-up window, in the light of a torch](docs/images/blackout.jpg) |
| No Vacancy, a second map for waves, on three storeys | Its staff would like you to stay | Some waves are different: in this one the lights are out |
| ![A camp in the snow with smoke over its fire](docs/images/whiteout.jpg) | ![A thunderstorm over the drawn diner, with puddles](docs/images/storm.jpg) | ![A fire just lit in a hut, with frost at the edges of the screen](docs/images/frost.jpg) |
| Snow, and rings for how cold, hungry and thirsty you are | Weather in the drawn style | Warmth, if a game wants survival |
| ![Falling towards a valley with houses, roads and a clay pit](docs/images/royale_drop.jpg) | ![Somebody gliding down from an airship under a striped canopy](docs/images/royale_canopy.jpg) | ![A glowing ring that closes in on a lake and a brickworks](docs/images/royale_ring.jpg) |
| A battle royale for 16, 30 or 50, with a bot in every empty place | From the airship to wherever you like | The ring closes in until one is left |
| ![Fifty people hanging under a red airship over a wide dry country](docs/images/royale_fifty.jpg) | ![A square kilometre of fields, towns and a lake from above](docs/images/tarrow_reach.jpg) | ![The map, with more than twenty named places, a river, the next circle and the airship's way](docs/images/royale_map.jpg) |
| Fifty of them on one airship | A square kilometre to land on | Every place has a name |
| ![Two people in a red open sports car with white stripes, drawn in ink and flat colour](docs/images/vehicles.jpg) | ![Drawn cabins below a snowy mountain, a road up to it, and a lake](docs/images/halcyon_ridge.jpg) | ![Guns and first aid on the grass, each gun with a letter over it, and five places at the lower edge of the screen](docs/images/item_bar.jpg) |
| Three vehicles, in both art styles | Hills, biomes and roads, or a whole map made to order | Five places on the item bar, guns in tiers |
| ![A white pod with two yellow arms tearing a gun off the hull of a freighter](docs/images/exoframe.jpg) | ![A white pod flying towards a dead freighter as big as a town, in front of a ringed planet, with an orange screen across its hangar](docs/images/freighter.jpg) | ![Somebody floating in a glass helmet, working a panel on the hull by hand, with an empty pod waiting above among the containers](docs/images/afloat.jpg) |
| The Exoframe: arms to grab, throw and tear with, or a laser and rockets | Up and down are up to you, and so is which way in | Climb out whenever you like, and back in |
| ![Shelves of white berths, four people asleep in each, in a blue room](docs/images/berths.jpg) | ![A garden with ponds, trees and a yellow-flowered lawn under a low lit ceiling](docs/images/garden_deck.jpg) | ![An officer in heavy dark armour with gold edges, inside a glowing blue sphere, on a ship's bridge](docs/images/duty_officer.jpg) |
| Then on through the same ship on foot, without a loading screen | Three decks, two cards and a shaft without any weight | A boss to build your own on: armour, a beam, a pulse and rockets you can shoot down |
| ![Bert, a red oni with a white beard and black glasses, drinking from a gourd in the diner](docs/images/gourd.jpg) | ![Bert breathing a cloud of drawn fire across the diner](docs/images/fire_breath.jpg) | ![The same diner after five cups: bent, doubled and warm at the edges](docs/images/drunk.jpg) |
| Bert, who fights better the more he drinks | Abilities are small scripts and a row of numbers | What five cups do to the picture, as far as the player's settings let them |
| ![Orbit, a white rabbit in a red jacket, throwing a hail of fists at three men in waistcoats](docs/images/flurry.jpg) | ![Four of the same rabbit in a diner, three of them in mid-hop](docs/images/multiply.jpg) | ![The rabbit lighting a cigarette](docs/images/quick_smoke.jpg) |
| Orbit, five seconds of fists in a cone | Three of these four aren't him | A quick smoke, for the nerves and the health |

---

## Contents

- [Who this is for](#who-this-is-for)
- [Play the sample in five minutes](#play-the-sample-in-five-minutes)
- [What the engine solves](#what-the-engine-solves)
- [How it fits together](#how-it-fits-together)
- [Make your own game](#make-your-own-game)
- [Take in a newer engine](#take-in-a-newer-engine)
- [Ship it](#ship-it)
- [Hooking it into other subgenres](#hooking-it-into-other-subgenres)
- [For AI agents: automated setup](#for-ai-agents-automated-setup)
- [Tests and the test harness](#tests-and-the-test-harness)
- [Status and known limits](#status-and-known-limits)
- [Project layout](#project-layout)
- [Licence](#licence)

---

## Who this is for

- **Players and the curious:** run the sample, try the firing range, the story hub, the arena
  and the level editor.
- **Game makers:** use it as the base of a new game. You add characters, weapons, enemies,
  levels and story as rows in data tables and small hook scripts; the engine already handles
  the systems underneath.
- **AI agents:** the repository is built to be driven by a coding agent (Claude Code, Hermes
  Agent or any agent that can edit files and run commands). There's a step-by-step procedure
  below and a full interview-and-build guide in [`FORK_WITH_CLAUDE.md`](FORK_WITH_CLAUDE.md).

You don't need to know Godot to play it or to make a game with an agent's help. To work on it by
hand, basic Godot and GDScript help.

---

## Play the sample in five minutes

1. **Install Godot 4.7** from [godotengine.org](https://godotengine.org/download). The standard
   build is enough; the project is pure GDScript (no C#).
2. **Get the code:**
   ```
   git clone https://github.com/OgBertCo/BertForge.git
   ```
3. **Run it:** open the folder in Godot and press Play (F5), or from a terminal:
   ```
   godot --path BertForge
   ```
   (`godot` is the Godot executable; on Windows it's named like `Godot_v4.7.2-stable_win64.exe`.)

### What to try first

| Menu tab | What you get |
|---|---|
| **Missions → Firing Range** | Every weapon on the racks, damage-number dummies, a parkour yard with a wall-kick shaft and a mantle ledge. The best place to learn the movement. |
| **Missions → Containment Breach** | A mission using every objective type: keycards, an escort, a destroy target, hack-and-defend, radio dialogue, a boss and the exit. |
| **Missions → Night Freight** | The long one: a freight depot at night in nine areas over two storeys, with checkpoints, fights behind locked doors, a boss and a train to catch. Also the last mission of the **Facility 7** campaign, which starts at the top of the same page. |
| **Missions → Waterworks** | A flooded pump station: wade, swim, dive under a wall nobody can open, climb ladders, with a companion at your side and a boss that changes halfway. |
| **Missions → High Rise** | Four floors and two elevators: down to the basement for a keycard, up to the locked top floor, and out through the lobby with a companion and a bookkeeper in tow. |
| **Missions → Switchyard** | An old lift works with hardly any floors left: levers, gates, spikes that keep time, platforms that move, blink and crumble over a very long drop, and a main breaker at the far end. |
| **Missions → Cableway** | An old cable station over a gorge: ride the lines, hook yourself up the ledges, swing where the bridge used to be, and get the winch going for the long way down. |
| **Missions → After Hours** | An office at night, and nobody should know you were there: guards on their rounds, light and dark, cameras, an alarm, and a ledger in the vault upstairs. It can be done loud as well. |
| **Missions → Whiteout** | A weather station in the mountains, far below zero. From fire to fire on the way up, and back down through the blizzard you've just called in. With cold, hunger and thirst, which a setting turns down or off. |
| **Missions → Cold Approach** | Out in space in an Exoframe, a pod with two arms: across an asteroid field to a dead freighter, 1,400 metres long, whose guns are still awake. Loud or quiet, and by one of four ways in. Then through her, hold by hold: get the reactor going, let go of the two locks, and dock at the crew's decks, if the Custodian lets you. From there on foot and with your own guns: find eighty people, two cards and the way up to the bridge, where somebody has been on duty for eleven years. M is a map you can turn about. Get shot down and you carry on in your suit. |
| **Missions → The Americano** | A diner, a sunset and a repo crew, drawn in the *Chibi no Americano* style: opening and closing cutscenes, a stand-off in the lot, waves and a boss. Play it as **Mox**. |
| **Missions → Procedural contract** | A freshly generated facility (1 to 4 storeys) with a random job. Pick a template, size and seed. |
| **Story → New game** | The third-person hub: talk to NPCs, shop, eat, sleep, take jobs from the board, follow the main quest into first-person missions and back. |
| **Missions → Graveyard Shift** | Wave after wave in a depot at night. Hits and kills pay points, and points buy guns, ammunition, perks, traps, a better gun from the workbench and the way into the next room. Board up the windows, get the power back, and call the helicopter if you want to leave. How far do you get? Bring a companion, or friends from the Multiplayer tab. |
| **Missions → No Vacancy** | The same game in a motel in the desert, drawn in the *Chibi no Americano* style: three storeys round a pool, the night staff at every window, and a van in the garage that would run if somebody found the parts. |
| **Multiplayer → Battle royale** | Jump from an airship with nothing in your hands, find a gun before somebody finds you, choose what to carry in five places, and stay inside the ring; alone or in pairs. Four maps: **Harrow Vale** (330 metres across, 16 fighters, about four minutes), **Larkmoor** (660 metres, 30), **Tarrow Reach** (a square kilometre, 50, up to nine minutes) and **Halcyon Ridge** (the same size, drawn in ink: a lake, a forest, a desert and a base on a mountain). Or press **New map** and have one made: how many it's for, which art style, how hilly, what country. |
| **Multiplayer** | Capture the Flag, free-for-all, team deathmatch or duel against bots; or host / join over a LAN or the internet (direct IP), and play those, the waves or a whole mission with others. |
| **Scenes** | Every cutscene in the game, ready to watch again without touching your save. |
| **Save slot** (the button beside Quit) | Three games side by side, to play, copy, rename or empty. |
| **Create** | The level editor: paint levels in 3D, place enemies and props, set objectives, playtest with F5. |

Pick an operator on the right of the menu first. **Nova** is the all-rounder; **Silas** is a
stealthy blade user; **Pip** is a hammer brawler; **Juniper** is an engineer with a turret and a
barrier; **Mox** is a quick courier with throwing knives; **Ida** is a sheriff with a rifle and a
barrier; **Bert** is an oni with a gourd, who hits harder the more he drinks and sees less and less straight; **Orbit** is a rabbit who bounces off
everything, people included, and throws a few hundred punches at once. The first four are voxel models, the last four
are Chibi no Americano, and they can share a level.

### Controls

| | |
|---|---|
| Move / look | WASD, mouse |
| Jump | Space (into a wall mid-air: wall kick; at an enemy: kick; hold as Pip: charged jump) |
| Sprint | Shift (tap to latch) |
| Crouch / slide | Ctrl (while sprinting: slide) |
| Fire / aim | Left / right mouse (right mouse with a blade: block) |
| Reload, interact, quick melee | R, E, F |
| Climb / swim | walk into a ladder; in deep water look down and swim (or Ctrl) to dive, Space to come up |
| Companions | G sends them where you look or at whom, held down it calls them back |
| Finding your way | T gets your bearings, M opens the map |
| Abilities | 1 to 5 |
| Weapons | Mouse wheel; Q cycles the left-hand gun (Q + 1-5 picks one) |
| Item bar (battle royale) | Mouse wheel; fire uses a bandage, medkit or shield; E swaps with what lies there, G puts down |
| Vehicles | E in and out, WASD, Space handbrake, F horn, V view; passengers shoot |
| Exoframe | WASD, Space up, Ctrl down, Q and E roll, Shift afterburner; left and right mouse are its arms (tap to punch, hold to grab, let go to throw); F or the wheel for the laser and rockets; Z engines off, R upright, X climb out, E back in |
| Camera | V first / third person, B swap shoulder |
| Menus | Esc pause, Tab scoreboard, J quest log, I inventory; mouse, or arrow keys and Enter |
| Debug | F3 fps, F7 / F8 slow / fast time, F12 screenshot |

Every key can be changed in **Settings → Keys**, including the mouse wheel and a controller's buttons.
On a controller: sticks to move and look, triggers to aim and fire, A jump, B crouch, X reload, Y use,
the D-pad for abilities 1 to 4, the bumpers for weapons, View to get your bearings. In menus: D-pad or left stick to move, A to
choose, B to go back, the bumpers for tabs.

**Reflex Time:** aim while sprinting, sliding or flying through the air and the world slows to
30 % while you keep most of your speed. It runs on a gauge that refills when you stop.

---

## What the engine solves

Each row is a system you don't have to build. The last column says how it's verified: an
automated check (see [Tests](#tests-and-the-test-harness)) or a manual launch.

| System | What it does | Verified by |
|---|---|---|
| **Movement** | 8 m/s run, latched sprint, slides, slide-jump momentum, wall kicks with wall memory, kicking off enemies and doors, window hurdles, mantling, catching the edge of a jump you nearly made, charged jump and dodge roll. Every speed and every move can be switched or tuned per game and per character. | `gameplay_test` |
| **Reflex Time** | Bullet time from movement plus aiming, with a gauge, hitstop and screen effects. | `gameplay_test` |
| **Cameras** | First person, an over-the-shoulder third person with collision push-in, a V toggle, and a slower exploration controller for hubs. Set per game, per character or per level. | manual |
| **Weapons** | Hitscan from the camera (spread, bloom, recoil, pierce), projectiles (rockets that can be shot down, bouncing grenades, homing, plasma, bolts), dual wielding with separate magazines, magazine and shell reloads, first-person viewmodels. | `gameplay_test` |
| **Melee** | Combos, charged finishers, blocking, quick melee, cleave, marks. | `gameplay_test` |
| **Abilities** | Five slots per character: cooldowns, active timers, toggles, passives, charges, and hooks into kills, hits, damage taken, lethal hits, jumps and kicks. Twenty-seven sample abilities, each with an icon in pixel art and in ink. | `gameplay_test` |
| **Enemies and AI** | Reaction times by rank (minions slowest, bosses about as quick as a good player), sight cones, hearing that travels by room, chase to last seen, burst fire, marksman lasers, melee rushers, turrets, mortars that lob, bosses with health bars, armour, headshots, ragdolls, loot, optional elevator riding. | `gameplay_test`, `hazard_test` |
| **Boss fights** | Bosses with phases: as their health goes down they change name, colour, weapon, speed and attacks, call for help and hide behind it. Nine special moves you can see coming (slam, charge, leap, barrage, volley, summon, a beam, a pulse, seekers) that any enemy can have, armour that has to be shot off piece by piece, and a hook for your own. | `fights_test` |
| **Companions** | Any playable character can come along and fight: brought by a level, or asked in the story. They keep up, climb and swim, take orders, go down and get helped back up. | `fights_test` |
| **Experience and upgrades** | Kills, objectives and missions earn experience, levels give points, and points buy what your table says: stats, weapon and ability numbers, new weapons, perks. Each character has their own, and a game without the table has none of it. | `progress_test` |
| **Tutorial prompts** | A line with the player's own keys, shown in the right place or situation until they've done it once, on the keyboard or the controller. | `progress_test` |
| **Blood** | Splats on walls and floors that depend on what did it, drops, pools under bodies, bodies that react to being hit again. Pixel art in voxel levels, ink in drawn ones, any colour per creature, and a switch in Settings (or none at all, set by the game). | `gameplay_test`, `americano_test` |
| **Levels** | Text-grid levels with a JSON sidecar: storeys, ramps, swing / sliding / locked doors, windows, breakable walls, pixel-art surface themes, path and room graphs. | `hazard_test`, editor test |
| **Elevators** | A closed car with doors on every storey, a floor panel, basements and named floors, floors that want a keycard, express and goods lifts. Companions and escorts step in with you, bots and (if the level says so) enemies ride them, and online everybody sees the same car. | `terrain_test`, `hazard_test` |
| **Ladders and water** | Ladders over any number of storeys that everybody can use; shallow water to wade, deep water to swim and dive in, with breath, currents, flooded tunnels, banks that slope, and enemies that drown. Drawn as pixel water or in ink, with fountains and running pipes for props. | `terrain_test` |
| **Switches** | Levers, buttons with a time, pressure plates and targets to shoot, and terminals, triggers, fights and clocks as well. They work doors, gates, platforms, elevators, lights, spikes, jump pads, pickups and the exit, on any storey. What belongs together wears one colour, and checkpoints remember how it stands. | `platform_test` |
| **Platforms and pits** | Platforms that go to and fro, round and round, when a switch says so or when you step on; floor that crumbles, platforms that come and go. Companions ride along. Whoever falls into a pit starts again from where they last stood; enemies you kick in are gone. | `platform_test` |
| **Ziplines and the grapple hook** | Cables to ride one way or both, shooting as you go and feet first into whoever's in the way; points that pull you up a ledge or let you swing over a gap; or a hook that bites into any wall and fetches light enemies. Set per game, per character or as an upgrade. Enemies, bots and companions ride too. | `rope_test` |
| **Sneaking** | Guards who take a moment to notice you, less in the light and more in the dark, hear you walk, walk rounds of their own, look into noises, tell each other and run for the alarm. Takedowns from behind, bodies to hide, lamps to shoot out, pebbles, cameras, alarms. Every number can be changed, per game, level or character. | `stealth_test` |
| **Weather** | Drizzle, rain, thunderstorms, lightning that strikes, snow, blizzards, fog, sandstorms, heat and acid rain, falling only where there's no roof. The ground gets wet or white, everybody sees and hears less, wind pushes, fires go out. One word in a level, a list to go through, or called in by a switch, a place or the story. A game adds its own kinds as rows. | `weather_test` |
| **Warmth, food and water** | Optional survival needs, per level or for the whole game: three small rings, fires and stoves to warm up at or to light, things to eat and drink. Slow, and felt before they hurt; the player can turn them down or off. | `weather_test` |
| **Hazards** | Fire that spreads through flammable props, oil that soaks and ignites, gas that hurts and blocks sight, steam, shock boxes, spike plates, caltrops, tripwires, explosive barrels. | `hazard_test` |
| **Long levels** | Named areas whose enemies wait until you arrive, fights behind locked doors, checkpoints that remember the whole level, campaigns that carry your weapons along and save progress, and a report that measures a mission's route, rough play time and empty stretches. | `longlevel_test` |
| **Big levels** | Up to a square kilometre, seen from end to end: drawn in pieces, with simpler models far away, things on the ground that rest until somebody is near, and the plan of the level while it loads. | `longlevel_test`, `royale_test` |
| **Procedural levels** | Seeded facilities on 1 to 4 storeys joined by ramps and elevators, in five sizes up to six linked sections, four mission templates, keycard locks, hazards. Output is validated and uses the same format as hand-made levels. | `procgen_test` |
| **Hills, and maps made to order** | Mountains, valleys, roads and biomes under any level out in the open; houses, lakes and roads get level ground by themselves. And a whole map for 16, 30 or 50 in a second or two: choose the art style, how hilly it is and what country, from the menu, the editor or the command line. | `land_test` |
| **Vehicles** | A motorcycle, a sports car and a diesel truck in both art styles: seats for passengers who shoot, slides, jumps over hilltops, damage, fire, horns. Bots and companions drive and ride along. A new one is a row and a model. | `vehicle_test`, `net_test` |
| **Exoframes and zero gravity** | A pod for one that flies and turns any way it likes, with two arms on cables that grab, squeeze, throw, tear things off and work panels, and a laser and homing rockets instead at the press of a key. Climb out and float in a suit, with your own guns. Levels out in space: asteroids, hulls built from a list of parts, guards who hear engines, mines, things that drift, locks to power and hack, and several ways into the same place. And the inside of them: halls and tunnels carved out of a hull, lamps that come on with the power, machines that find their way to you, a boss with a shell to tear off, and a map in three dimensions. And decks high up in them, to go on through on foot without a loading screen. | `space_test`, `net_test` |
| **Missions** | Staged objectives (exterminate, boss, escort, defend / hack, hold a zone, unlock, destroy, collect, reach, survive, talk, interact, custom events), enemy waves, response squads, radio dialogue on events, triggers and timers. | `systems_test` |
| **Story** | Flags, main and side quests advanced by game events, data-driven dialogue trees with conditions and actions. | `systems_test` |
| **Cutscenes** | Scenes as a list of steps, played with the real level and characters: cuts and camera moves, shots framed on people, walking, poses, moods, spoken lines with subtitles, fades, sound, choices and story actions. Triggered by story events, dialogue or missions, or placed with camera and actor marks in the editor. Skippable, replayable, and checked for mistakes. | `cutscene_test` |
| **Life-sim** | Money, shops, inventory, needs (hunger, energy, mood), a day / night clock, sleep, relationships with tiers, buffs that carry into the next mission, a job board that launches missions, save and load. | `systems_test` |
| **Endless waves** | An objective that turns any level into a game of survival: waves that grow, rushes, firing lines, blackouts and elites in between, bosses, and points for hits and kills. Points buy guns, ammunition, first aid, perks, doors, traps, and a better gun from the workbench. Windows to board up, power-ups that enemies leave, goals to go after during a run, and a way out. The music builds up until a wave comes, and a boss has their own. Whoever falls is down first, and a friend or companion can help them up. Every number is a row. | `waves_test`, `net_test` |
| **Matches** | Capture the Flag, free-for-all, team deathmatch and duel; bots with three skill levels who guard, steal, escort and give chase; scoreboard and respawns. | `match_test`, `gameplay_test` |
| **Battle royale** | Sixteen, thirty or fifty, people or bots, one by one or in pairs: a jump from an airship with a canopy, loot that lies somewhere else every time, an item bar with five places, guns in the tiers B, A and S and a couple that are one of a kind, bandages, medkits and shields that take their time, a ring that closes in stage by stage, the map with the next circle on it, watching the others when you're out; bots who land, loot, fight, drive, flee from the ring and help each other up. Bots far from everybody's eyes are played by numbers, and are real again before anybody could see them: that's how one computer manages fifty. | `royale_test`, `net_test` |
| **Playing together** | One player hosts, the others join by address: a lobby, matches, waves, and any mission for up to four, with the same enemies, doors, objectives and checkpoints for everybody. Levels from the host's editor are sent along. | `net_test`, two copies of the game on one computer |
| **Level editor** | 3D view of the real geometry and models, a see-through 3D preview of whatever you're about to place, copy, move, turn and mirror whole parts of a level, a library of saved rooms, two clicks to connect a switch and a line of clicks for a platform's route or a zipline's end, a categorised palette with 3D thumbnails, search, favourites, facing arrows and a compass for everything that faces a way, an inspector, objective / wave / radio editors, validation, undo / redo, one-click procedural generation, F5 playtest and back. | editor self-test |
| **Voxel art** | MagicaVoxel `.vox` loading and writing, rigged characters split into parts from one model, two character rigs (realistic and big-head chibi), models painted from code, a model viewer and contact sheets. | manual (contact sheets) |
| **Chibi no Americano** | A third art style with no model files: big-headed characters with ink outlines, two flat tones, expressive faces, and hair and cloth that trail, built from recipes in a data table (proportions, colours, hair, a wardrobe of clothes). Props and guns work the same way, and a level can be drawn in the style too. Mixes freely with voxel characters. | `americano_test` |
| **Directions and map** | The game says what to do and roughly where, never how to get there: a key gives the direction, the floor and a rough distance, then needs a rest. The minimap and the big map draw only what the player has seen. From no help at all to exact markers, by a setting, and each level can have its say. Whoever is stuck for five minutes is shown roughly where to go. | `assist_test` |
| **Difficulty** | Easy to Brutal for missions, or seven sliders: damage, enemy health, aim, reactions, how fast they notice you, wave sizes, ammunition. Changeable in the middle of a mission and after a defeat; a game can bring its own levels. | `assist_test` |
| **Aiming with a controller** | The stick slows and settles over a body and raising your sights turns you to somebody close by; headshots stay up to the player, and shots go where the crosshair is. Four strengths, never on the mouse. Rumble. | `assist_test` |
| **Save slots** | Three games side by side, each with its own story, campaigns, experience and checkpoint, to copy, rename and empty. Saves survive a crash in the middle of writing, a damaged one falls back on the one before, and the story saves itself if the player wants. | `saves_test` |
| **Settings and keys** | Six pages in the main menu and in the pause menu: camera and comfort (field of view, shake, bob, drunken view, HUD and subtitle size), difficulty, controls (speeds, hold or press once), keys and controller buttons, display, sound. Prompts and texts name the key the player has. A game adds its own settings and actions as table rows. | `settings_test` |
| **Other languages** | The engine speaks English, German, Spanish, French, Brazilian Portuguese and Japanese, and so does the sample. A game gets a language by filling in one file; a tool collects its texts, keeps the files up to date and finds mistakes. | `lang_test` |
| **Colour-blind players** | No colour is the only sign of anything: keycards, doors, switches, gates and teams wear shapes too, on the map as well. Two more sets of colours, for red-green and blue-yellow colour blindness, measured through those eyes, and a switch for developers to see the game that way. | `palette_test` |
| **Controller menus** | Every menu works without a mouse: controller, or arrow keys and Enter. Tabs on the bumpers, sliders and lists, letters to pick for text fields, a line that says what the buttons do. New panels get it by themselves. | `menu_test` |
| **Audio** | Every sound effect made in code, in several takes: steps by what's underfoot, a sound for each gun, reload and kind of pickup. Twenty-two pieces of music in lists that take turns, music zones, combat music, build-ups that peak just when a wave comes, boss music, beat-synced lights. Drop in recordings to replace any of it. A sound board to hear it all. | `sound_test` |

---

## How it fits together

```
forge/   the engine: generic systems, no game content, no setting
game/    the game: data tables, hook scripts, models, levels, scenes
```

- **The engine never names game content.** It reads everything through a registry that loads the
  tables listed in [`game/game_manifest.gd`](game/game_manifest.gd). Point the project setting
  `bert_forge/game_manifest` at a different manifest and the engine runs a different game.
- **Content is data.** A weapon, character, enemy, ability, prop, item, shop, NPC, dialogue,
  cutscene, quest, job, theme or Chibi no Americano body is a row in a table under [`game/defs/`](game/defs/). The editor palette,
  HUD and menus pick up new rows automatically.
- **Behaviour that data can't express is a small hook script.** An ability extends `AbilityBase`
  and overrides the hooks it needs; a custom objective extends `ObjectiveBase`.
- **One input path.** Players, bots and network players all drive the same body through an
  `ActorInput`, so bots and tests exercise exactly what a human does.
- **Levels are text.** A grid of characters per storey plus a JSON sidecar for options,
  objectives, waves and radio. Diff-friendly, hand-editable, and what the editor and the
  generator both write.

The full reference is [`docs/ENGINE.md`](docs/ENGINE.md); code comments cite it as `BERT-FORGE §N`.

---

## Make your own game

```
git clone https://github.com/OgBertCo/BertForge.git my-game
cd my-game
godot --headless --path . --import
godot --headless --path . res://forge/tools/new_game.tscn -- --name="My Game"
```

That turns the copy into a new game: the sample is out, and in its place is a small clean start that runs
(one character, two guns, two enemies, one level). To start from the whole sample and change it bit by bit,
add `--sample`.

**Never made a game with it before? [`docs/FIRST_HOUR.md`](docs/FIRST_HOUR.md)** goes from here to a character,
a gun, an enemy and a level of your own.

> **Your game gets its own GitHub repository.** The last command made sure of the first half: pushing to the
> engine's repository is blocked, and updates from it still work. How to create the game's own, with a check
> that nothing can go astray: [`docs/SHIPPING.md`](docs/SHIPPING.md#1-the-games-own-repository).

### Option A: with an AI agent (recommended)

Open your copy of the repository in a coding agent and say:

> Read FORK_WITH_CLAUDE.md and help me turn this into my own game.

The guide works with any capable agent, not only Claude. It has the agent interview you
(genre, camera, pace, art style, characters, combat, enemies, world, modes, scope), record the
answers in a `GAME_DESIGN.md`, then build your game in small playable steps, running the checks and
showing you screenshots after each one. It includes recipes for every kind of content and starting
points for eight genres.

### Option B: by hand

Everything is a row in a table under `game/defs/`:

| To add | Edit |
|---|---|
| A weapon | `weapons.gd` (type `hitscan`, `projectile` or `melee`), plus a pickup character in `level_chars.gd` |
| A playable character | `characters.gd` (and its `ORDER`), plus a body model drawn to one of the two rigs |
| An ability | `abilities.gd`, plus a script extending `AbilityBase` in `game/abilities/`, and a recipe for its icon in `ability_icons.gd` |
| An enemy | `enemies.gd`, plus a level character in `level_chars.gd` (or place it with the `role` cell option) |
| A prop | `props.gd` and a model; an `interact` row makes beds, fridges and shops |
| Quests, jobs, dialogue, NPCs, items, shops | `quests.gd`, `dialogue.gd`, `npcs.gd`, `items.gd` |
| A setting, a key, other defaults | `settings.gd` |
| A level theme | `themes.gd` (surface patterns, colours, sky, fog, lights) |
| A level | the editor (**Create**), or a `.txt` + `.json` pair in `game/levels/` |
| A room to use again and again | select it in the editor, *Save as a room*; the files are in `game/rooms/` |
| An objective type | a script extending `ObjectiveBase`, referenced by `"script"` on the objective row |

Models are painted from code (`game/tools/gen_characters.gd`, and in the sample `gen_items.gd`); edit a spec and
regenerate, or edit the `.vox` files in MagicaVoxel and stop regenerating them:

```
godot --headless --path . --script res://game/tools/gen_assets.gd     # regenerate models
godot --headless --path . res://game/tools/gen_levels.tscn            # regenerate the sample levels
```

### Option C: start from the editor

Design levels in **Create**, out of the rooms in the palette or your own, set their objectives, waves and radio lines in the editor's dialogs,
playtest with F5, and add them to the mission list in `game/defs/quests.gd`.

---

## Take in a newer engine

A game keeps the engine's history, so updates come in with a git merge, and `game/` stays as you made it:

```
godot --headless --path . res://forge/tools/engine_update.tscn     # is there a newer one, and what don't I use yet?
```

[`CHANGELOG.md`](CHANGELOG.md) lists what each version brought and what's worth doing afterwards;
[`docs/UPDATING.md`](docs/UPDATING.md) has the steps. They work for games from before there were version
numbers as well.

---

## Ship it

[`docs/SHIPPING.md`](docs/SHIPPING.md) covers the way from your copy to a build that other people can play:

- **The game's own repository,** and a lock that keeps it out of the engine's.
- **Checks on every push:** GitHub runs the tests and starts the packed game. It's set up already.
- **Builds for Windows and Linux,** made and started by GitHub: at the press of a button, or as a draft
  release when you push a version such as `v1.0.0`.
- **Building on your own computer,** and what to look at before you hand the game out.

---

## Hooking it into other subgenres

The same systems cover a wide range of games. These are the knobs that move it between them.

### The main dials

- **Camera** (`CAMERA` in the manifest, or `"camera"` per character or level): `"fp"`, `"tp"`,
  `"toggle"`, or `""` to let the player choose.
- **Movement** (`MOVEMENT` in the manifest, overridable per character): walk, sprint, aim speed,
  jump, gravity, and switches for slide, wall kick, mantle, kicks, hurdles and Reflex Time.
  ```gdscript
  # a slow, grounded horror game: no parkour, no bullet time
  const MOVEMENT := {"walk": 4.5, "sprint": 6.0, "jump": 5.0, "gravity": 22.0,
  	"slide": false, "wall_kick": false, "mantle": false, "kick": false, "reflex": false}
  ```
- **Character profiles** (`characters.gd`): health, armour, speed, melee strength, kick power,
  damage taken while meleeing, bonus against machines, flags such as `dodge_roll` and
  `charge_jump`, a signature weapon, a starting kit and five ability slots.
- **Blood** (`BLOOD` in the manifest): `true` gives the player a switch in Settings, `false` leaves it out.
- **Enemy reactions** (`rank` and `reaction` in `enemies.gd`): how long you have before they shoot.
- **Ammo economy** (`MAX_RESERVE` in `weapons.gd`): generous for a shooter, scarce for survival.
- **Difficulty** (`DIFFICULTIES` in `settings.gd`): your own levels of it for missions, from enemy aim to ammunition.
- **Bot difficulty** and **damage scaling**: any attacker's `damage_scale` multiplies what it
  deals, for difficulty levels or handicaps.

### Subgenre recipes

| Subgenre | Start from | Turn up | Turn down |
|---|---|---|---|
| **Boomer shooter** | the sample as is | hitscan arsenal, rockets, wall kicks, Reflex Time, arenas | story |
| **Arena shooter** | the Multiplayer tab, `arena_foundry` and `arena_twin_yards` | bots, team modes, Capture the Flag, jump pads, pickups with respawn | missions, life-sim |
| **Battle royale** | a map made to order (`forge/tools/new_map.tscn`), or `arena_harrow_vale` and `_harrow_vale()` in `game/tools/gen_levels.gd` | `ROYALE`: the item bar, tiers, loot, vehicles, the ring; one big level full of places with names; a few guns that are one of a kind | missions, wall kicks |
| **Flight in six directions** | Cold Approach (`game/levels/derelict.json`, `game/defs/hulls.gd`) | the `exoframe` row, guards in space, loose things to throw, ways in, halls, power cells and locks, the keeper; the decks inside it, for what comes after | |
| **Horde survival** | the `graveyard_shift` or `no_vacancy` level | the `waves` objective and its goals, rounds, power-ups and perks (`game/defs/waves.gd`), buying points, boards and traps, doors to open, companions, co-op | story |
| **Co-op missions** | any sample mission, hosted from the Multiplayer tab | wide rooms, two ways in, enemies in groups, `COOP` numbers | cutscenes, sneaking |
| **Third-person action adventure** | `CAMERA = "tp"`, the hub | melee combos, charged finishers, dodge roll, story quests, cutscenes | hitscan, wall kicks |
| **Immersive-sim lite** | Containment Breach | keycards, terminals, alternate routes through ramps, stairwells and windows, hazards, cloak, dialogue | arena |
| **Stealth** | Silas's kit | cloak, enemy sight cones and hearing, `fail_on_death`, melee takedowns | Reflex Time |
| **Wilderness survival** | `whiteout` level | `SURVIVAL` everywhere, blizzards, fires to light, food to find, long ways between shelters | ammo, bullet time |
| **Survival horror** | the horror movement above | scarce ammo, fog, darkness via themes, gas and fire, radio dialogue | parkour, bot count |
| **Mission-based life-sim** | Story mode | job board, needs, relationships, shops, buffs into missions | arena |
| **Roguelite runs** | Procedural contract | procgen templates, seeds, storeys, a hub between runs | hand-made levels |
| **Party / cartoon brawler** | the chibi rig, or Chibi no Americano bodies and look | fists, hammers, knockback, bots, jump pads | realistic models |

### Where the hooks are

| Hook | Where | Use it for |
|---|---|---|
| Ability hooks | `forge/actor/ability_base.gd` | `use`, `release`, `tick`, `move_mult`, `damage_mult_vs`, `damage_taken_mult`, `on_kill`, `on_hit`, `on_damaged`, `on_lethal`, `on_enemy_kick`, `on_jump_pressed`, `gauge_drain`, `wants_reflex`, `hides_player`: new powers, passives, perks, stances |
| Custom objectives | `forge/missions/objective_base.gd` | any mission goal: `start`, `tick`, `complete`, `fail` |
| Story events | `Story.emit_event(name, data)` | anything can advance a quest step, fire a radio line or complete an objective |
| Dialogue actions | `forge/story/dialogue_runner.gd` | conditions and actions in dialogue trees (flags, quests, money, items, affection, shops, jobs, sleep, heal, events, scene changes) |
| Cutscene steps | `game/defs/cutscenes.gd`, `["script", "res://my_step.gd"]` | scenes in data, and your own step when the built-in ones can't express it |
| Bodies and sculpts | `game/defs/bodies.gd`, `game/defs/sculpts.gd` | new Chibi no Americano characters and props; add a `wear_` function in `forge/americano/americano_body.gd` for a new garment |
| Interact actions | `Life.do_action` | beds, fridges, shops, save points, custom events from props and spots |
| Procedural templates | a table named `procgen` in the manifest, with `TEMPLATES` (`docs/ENGINE.md` §10.7) | generated missions with your places, enemies and bosses |
| Match modes | `MODES` in `forge/match/arena_match.gd` | new multiplayer rules; `flag_game.gd` beside it shows how one with a goal of its own is made |
| Waves and perks | `game/defs/waves.gd` | how fast a game of waves grows, which waves are different, what hits pay, what points buy, what enemies leave lying |
| Playing together | `COOP` in `game/game_manifest.gd` | how many players, how much tougher enemies get, how long somebody can lie on the floor |
| Level characters | `game/defs/level_chars.gd` | map your own enemies, pickups and props onto grid characters |
| Sounds and music | `game/defs/sounds.gd`, `game/assets/sfx/`, `game/assets/music/` | recipes, pieces and lists of your own, or recordings |

---

## For AI agents: automated setup

This section is written for a coding agent (Claude Code, Hermes Agent or similar) asked to set
the project up or start a new game from it. Follow it in order and report what you verified.

**Context files.** Read [`AGENTS.md`](AGENTS.md) (project rules, also in `CLAUDE.md`), then this
README, then [`docs/ENGINE.md`](docs/ENGINE.md). To build a new game, follow
[`FORK_WITH_CLAUDE.md`](FORK_WITH_CLAUDE.md); despite the name, it's written for any agent.

**Step 1: locate Godot.** You need Godot 4.7. Find the executable (it may not be called `godot`;
check `PATH`, common install folders, or ask the user) and use it in place of `godot` below.

**Step 2: import and verify the checkout.** Run these from the repository root. Each must exit
with code 0, and its last summary line must report 0 failures.

```
godot --headless --path . --import
godot --headless --path . res://forge/tools/check_scripts.tscn     # "Checked N scripts, 0 failed"
godot --headless --path . res://forge/tools/procgen_test.tscn      # "procgen: N levels, 0 with problems"
godot --path . res://forge/tools/hazard_test.tscn                  # "hazard test: N checks, 0 failed"
godot --path . res://forge/tools/gameplay_test.tscn                # "gameplay test: N checks, 0 failed"
godot --path . res://forge/tools/systems_test.tscn                 # "systems test: N checks, 0 failed"
godot --path . res://forge/tools/cutscene_test.tscn                # "cutscene test: N checks, 0 failed"
godot --path . res://forge/tools/americano_test.tscn               # "americano test: N checks, 0 failed"
godot --path . res://forge/tools/longlevel_test.tscn               # "long level test: N checks, 0 failed"
godot --path . res://forge/tools/fights_test.tscn                  # "fights test: N checks, 0 failed"
godot --path . res://forge/tools/progress_test.tscn                # "progress test: N checks, 0 failed"
godot --path . res://forge/tools/terrain_test.tscn                 # "terrain test: N checks, 0 failed"
godot --path . res://forge/tools/platform_test.tscn                # "platform test: N checks, 0 failed"
godot --path . res://forge/tools/rope_test.tscn                    # "rope test: N checks, 0 failed"
godot --path . res://forge/tools/stealth_test.tscn                 # "stealth test: N checks, 0 failed"
godot --path . res://forge/tools/weather_test.tscn                 # "weather test: N checks, 0 failed"
godot --path . res://forge/tools/waves_test.tscn                   # "waves test: N checks, 0 failed"
godot --path . res://forge/tools/match_test.tscn                   # "match test: N checks, 0 failed"
godot --path . res://forge/tools/royale_test.tscn                  # "royale test: N checks, 0 failed"
godot --path . res://forge/tools/land_test.tscn                    # "land test: N checks, 0 failed"
godot --path . res://forge/tools/vehicle_test.tscn                 # "vehicle test: N checks, 0 failed"
godot --path . res://forge/tools/space_test.tscn                   # "space test: N checks, 0 failed"
godot --path . res://forge/tools/net_test.tscn                     # "net test: N checks, 0 failed" (starts a second copy of the game by itself)
godot --path . res://forge/tools/saves_test.tscn                   # "saves test: N checks, 0 failed"
godot --path . res://forge/tools/sound_test.tscn                   # "sound test: N checks, 0 failed"
godot --path . res://forge/tools/settings_test.tscn                # "settings test: N checks, 0 failed"
godot --path . res://forge/tools/menu_test.tscn                    # "menu test: N checks, 0 failed"
godot --path . res://forge/tools/assist_test.tscn                  # "assist test: N checks, 0 failed"
godot --path . res://forge/tools/lang_test.tscn                    # "lang test: N checks, 0 failed"
godot --path . res://forge/tools/palette_test.tscn                 # "palette test: N checks, 0 failed"
godot --headless --path . res://forge/tools/lang.tscn              # "texts: ..., 0 problems"
godot --path . res://game/scenes/level_editor.tscn -- --editor-test   # "editor self-test: PASS"
```

Run like this, all of them from `hazard_test` on open a window (they render). With `--headless` they run too, and leave out
the few checks that need a picture or a window (`SKIP`). A failing check prints `FAIL  <what>` lines
above the summary. All of it in one go, headless: `GODOT=<godot> bash .github/run_checks.sh`.

**Step 3: see it running.** Capture screenshots and look at them:

```
godot --path . -- --autoshot=res://screenshots/menu.png --wait=3
godot --path . res://game/scenes/mission.tscn -- --level=res://game/levels/range.txt --autoshot=res://screenshots/range.png --wait=3
godot --path . res://game/scenes/mission.tscn -- --level=res://game/levels/breach.txt --autoplay --autoshot=res://screenshots/auto.png --wait=30
```

`--autoplay` has a bot play the mission. `screenshots/` is ignored by git.

**Step 4: turn the copy into the user's game.** Skip this only when the user is working on
BERT-FORGE itself. Ask what the game is called (a working title will do) and whether to start clean or from
the whole sample; recommend clean. Then, in a fresh clone with nothing uncommitted:

```
godot --headless --path . res://forge/tools/new_game.tscn -- --name="<title>"       # add --sample to keep the sample
```

It also blocks pushes to the engine's repository. A game is **never** pushed to `OgBertCo/BertForge`, whoever the
user is and even if their account is allowed to. (By hand, before the first commit:
`git remote rename origin engine` and `git remote set-url --push engine games-do-not-push-to-the-engine`.)

Then ask what the game's repository should be called and whether it's private (recommended), or whether
it stays on this computer for now. Create it only after the user says yes, under **their** account:
`gh repo create <name> --private --source=. --remote=origin --push`, then
`gh repo set-default <user>/<name>`. Verify with `repo_check`, which must print `PASS` once
`GAME_DESIGN.md` exists:

```
godot --headless --path . res://forge/tools/repo_check.tscn
```

Details, and what to do without `gh`: [`docs/SHIPPING.md`](docs/SHIPPING.md) §1.

**Step 5: start the user's game.** Don't start building yet. Run the interview in
`FORK_WITH_CLAUDE.md` Part 2 (a few questions at a time, each with a recommended default),
fill in `GAME_DESIGN.md`, agree a first milestone, then work in small playable steps. Safe first
edits once the basics are decided:

1. `game/game_manifest.gd`: `TITLE`, `SUBTITLE`, `CAMERA`, `MOVEMENT`.
2. `game/defs/themes.gd`: a theme for the game's first place.
3. `game/defs/characters.gd`: the first playable character (start from the closest sample profile).
4. One level in the editor or as a `.txt` + `.json` pair, and a mission entry for it. Measure it with
   `level_report` (below): levels made by agents tend to come out far too short. The pacing guide is in
   `FORK_WITH_CLAUDE.md` §4.6.

After each step, rerun `check_scripts` and the relevant test, take a screenshot, and tell the
user how to try it.

**Rules that keep the project healthy:**

- Game content goes in `game/`. Change `forge/` only for engine features or fixes, keep them
  setting-free, and never hard-code a game path in it (add a registry table or manifest key).
- Prefer a data row over code; use a hook script only when a row can't express it.
- After adding a script with a new `class_name`, run the `--import` command once.
- GDScript pitfalls: `:=` on a Variant (a dictionary lookup, `get()`) doesn't compile, so type it
  (`var x: float = d["k"]`); don't wrap a possibly missing property in `bool()`, compare with
  `== true`.
- Create original names, models and text. Don't reproduce characters, art, music or levels from
  existing games.
- Push a game to its own repository only, never to `OgBertCo/BertForge`: no commits, tags, issues, pull
  requests or releases there (step 4).
- Ask before the first commit, before pushing, and before deleting sample content.
- The tests skip sections about sample content the game doesn't have, and say so (`SKIP`). Point those of
  `gameplay_test` and `systems_test` at the game's own content once there is some.

**Harness flags** (after `--` on any scene):

| Flag | Effect |
|---|---|
| `--autoshot=<png> --wait=<s>` | screenshot `s` seconds after the first picture, then quit |
| `--autoplay` | a bot plays the mission |
| `--level=<path>` / `--procgen=<template> --seed=<n> --size=<s> --storeys=<n>` | which level to load or generate |
| `--runner=<id>` | which character to play |
| `--weapon=<key>` | start holding a weapon |
| `--at=x,y[,rot[,storey]]` | start on a grid cell, facing north / east / south / west |
| `--press=<codes>` | with `--autoshot`: press these before the picture, one after the other, e.g. `joy:6,joy:12,joy:0` or `key:Down`. Settings aren't saved. |
| `--view=tp` | third-person camera |
| `--tab=<page>`, `--settings=<page>` | open a main menu page, and with `--tab=settings` a page of the settings (`game`, `controls`, `keys`, `display`, `sound`) |
| `--host [--play=<mode, waves or mission>] [--bots=n] [--start-after=<s>]` / `--join=<ip>`, `--port=<n>` | host or join online, on `game/scenes/main_menu.tscn` |
| `--own-saves` | for scenes of your own that take pictures or test something: the player's saves are left alone (`--autoshot` does that by itself) |
| `--time-scale=<k>` | run faster or slower |
| `--lang=<code>`, `--lang=strange` | in this language; in one nobody speaks, which shows and prints every text that can't be translated yet or has no room |
| `--see-as=<deutan, protan, tritan, grey>`, `--colors=<red_green, blue_yellow>` | the game through a colour-blind player's eyes; with the colours for them |
| `--cutscene=<id>` with `--sheet[=<s>]`, `--no-cutscenes` | on `game/scenes/cutscene.tscn`: play a scene, or save a contact sheet of it; on missions: start without scenes |
| `--body=<name> --show=<view>` | on `forge/tools/turnaround.tscn`: photograph a character (`turn`, `poses`, `moods`, `walk`, `game`, `close`, `head`, `lineup`) |
| `--only=<guns> --runner=<id> --level=<path>`, `--close` | on `forge/tools/gun_sheet.tscn`: photograph guns at the hip and aimed, or just the hands on them |
| `--level=<id or path>`, `--procgen=<template> --size=<s> --seed=<n>`, `--min-seconds=<n>` | on `forge/tools/level_report.tscn` (headless): how long a mission is and where nothing happens; with the last one it fails if it's shorter |
| `--editor-test`, `--top`, `--brush=<id>`, `--hover=x,y`, `--near=<m>`, `--rot=<n>`, `--storey=<n>`, `--box=x,y,x2,y2` with `--lift` or `--paste`, `--turn=<n>`, `--select=x,y` with `--connect` or `--route`, `--select-prop=<n>` | editor self-test and screenshot helpers |
| `--only=<section>` | run one section of `gameplay_test` (movement, weapons, abilities, drink, bunfu, sounds, enemies, reactions, blood), `cutscene_test` (play, cameras), `longlevel_test` (areas, checkpoints, campaigns, report, wide, faces, things, walk), `fights_test` (moves, phases, companions), `progress_test` (upgrades, pay, screen, hints), `terrain_test` (ladders, elevators, riders, tower, water, flooded, mission; several with commas), `platform_test` (wires, switches, platforms, routes, lifts, reach, crumbling, falls, jumps, others, mission; likewise), `rope_test` (zipline, slopes, pull, swing, free, foes, friends, reach, mission; likewise), `stealth_test` (plain, notice, dark, noise, takedown, bodies, camera, alarm, rounds, mission; likewise), `weather_test` (kinds, turns, out, storm, fire, needs, food, looks, mission; likewise), `waves_test` (lineup, rounds, shop, bench, trap, boards, mends, helpers, boons, goals, points, game, recover, down, heap, sample; likewise), `match_test` (modes, flag, places, bots, sample; likewise), `royale_test` (rules, ring, drop, loot, hurt, out, pairs, bots, far, numbers, many, wheels, sample, and bar, aid, tiers, special, walls; likewise), `land_test` (shape, looks, walk, wilds, ways, new; likewise), `vehicle_test` (seats, drive, land, hurt, keep, maps, view, sample, bots, friends; likewise), `space_test` (fly, arms, people, guns, suit, senses, doors, keep, hull, sample, way; likewise), `net_test` (mission, waves, rounds, flags, loading, far, royale, ride, space; likewise), `saves_test` (files, slots, menu, story), `settings_test` (tables, file, sound, display, play, screen), `menu_test` (reach, use, keys, play, talk) or `assist_test` (map, guide, aim, difficulty) |

---

## Tests and the test harness

| Check | What it covers |
|---|---|
| `check_scripts` | every script compiles without a warning, and no static function hides behind one that scripts have themselves |
| `procgen_test` | 448 generated levels in five sizes on 1 to 4 storeys validate, with every objective reachable, every keycard before its door and no surface laid twice |
| `hazard_test` (33 checks) | oil, fire spread, burning, gas, shock, traps, elevators and enemies riding them, synth music, rockets, doors that never trap anyone, locked ones that hold and shut ones that sleep, Bull Rush |
| `gameplay_test` (142 checks) | movement and every parkour move, Reflex Time, hitscan, dual wield, headshots, reloads, a clear view when aiming every gun, shotgun, projectiles, melee combo, blocking, ragdolls, all 27 abilities, what being drunk does, who hears what from how far, every enemy type finding and hurting a target, reaction times by rank, blood and switching it off, team rules |
| `systems_test` (46 checks) | a cross-reference audit of every data table, quests, dialogue trees, life-sim rules, the shop, save / load, a mission with all 11 objective types completed in order, mission failure |
| `cutscene_test` (59 checks) | every scene's steps, marks, actors and moods; every scene played through with no camera going through a wall; opening a level from black; cameras, walking, talking, choices, skipping, replays and handing control back, in the hub and in first person |
| `americano_test` (46 checks) | every body, prop and gun recipe builds; heights, soles, arms and grips; first-person hands closing on every gun; moods, talking, planted feet, arm swing; hair at 60, 144 and 240 fps; ragdolls; the drawn look switching on and off, and blood showing on it |
| `longlevel_test` (115 checks) | areas and sealed doors, sleeping enemies, checkpoints put back piece by piece, campaigns, the level report; wide levels: their ground without holes or doubles, what rests far away, the picture while they load; no two surfaces in the same place, in any level of the game or in anything from the palette; four long missions walked from start to finish, one of them again from a checkpoint |
| `fights_test` (73 checks) | every special move's warning, reach and damage, calling them off, boss phases one by one and what they change, guards; plates that come off, a beam, a pulse and rockets to shoot down; companions following, fighting, taking orders, going down and getting up, joining and leaving |
| `progress_test` (61 checks) | experience and levels, every kind of upgrade and what it does to a running game, points, both books and saving, the screen; tutorial prompts by event and situation, what makes them go, what's remembered |
| `terrain_test` (123 checks) | climbing up, down and off, wading, swimming, diving, breath, currents, water that hurts, climbing out; who drowns; enemies, companions and bots finding their way over ladders and round or through water; elevators: doors, floors, locks, calls, blocked doors, checkpoints, and everybody who rides them; the waterworks and the high rise to the exit |
| `platform_test` (122 checks) | every kind of switch and everything it can work, clocks, two switches on one thing, checkpoints; platforms on every kind of route and who rides them, lifts, crumbling and blinking ones; what a jump reaches and which edges are caught; falls of players, companions, enemies and bosses; what the level report makes of it; the switchyard from the first lever to the exit |
| `rope_test` (102 checks) | riding cables level, steep, up and with a switch, jumping off, kicks, being shot off; hooks up to ledges, past them and over them, swinging and never going round, a hook in bare walls, enemies fetched and enemies too heavy; who else rides, one after the other; bots with a hook; what the level report and the validator make of it; what other players see; the cableway from the first cable to the exit |
| `stealth_test` (95 checks) | what gives you away and how fast, light and lamps shot out, steps and pebbles, takedowns, bodies found and carried, cameras, the alarm, guards on their rounds; the sample's office from the back door to the car, and back at its checkpoint |
| `weather_test` (116 checks) | every kind of weather there is and what it does to people, enemies, fire and noise, but only under open sky; going from one to the next, by a list, a switch, a place or a story; lightning and its warning; fires put out and lit again; cold, heat, hunger and thirst step by step, on every setting; what's remembered; the sample's mission in the snow, from the first fire to the landing pad |
| `waves_test` (152 checks) | who comes in which wave, and tougher; the waves that differ; every kind of buying point, the workbench and traps; boards torn off and put back, that the biggest fit through a window, and that everything is mended after a boss; that whoever a boss sends for counts; power-ups; goals and the way out; points; perks; music that builds up to a wave and changes for a boss; health coming back; going down, being helped up, and the end when nobody stands; enemies who start at one spot or run into a box; both of the sample's maps, every buying point within reach |
| `match_test` (31 checks) | what each mode is about, which levels suit it; taking, dropping, returning and bringing home a flag; flags without stands; bots that guard, steal and score; a whole match on the sample's level |
| `royale_test` (183 checks) | the rules and what's wrong with them; a ring that is the same for everybody, and always ends somewhere people can stand; hanging, falling, gliding and landing; loot, and what somebody leaves; the item bar, swapping, healing and calling it off; tiers; what each gun of its kind does; nobody left standing in a wall; health lost outside; places, watching the others, the end; pairs; a whole one played by bots; who is real and who is numbers, their fights, loot and mates, a whole match of them; fifty at once; mates in one car; every place of the sample's four maps within reach |
| `land_test` (54 checks) | hills and level ground under houses, lakes and roads; who walks up what, and where it's a cliff; grounds, trees and the map; maps made to order, the same for the same number, in both styles, every place of them within reach; the panel that makes them |
| `space_test` (238 checks) | flying, turning, drifting and stopping; what each arm does to loose things, people, guns, grilles and panels; the laser and rockets that find somebody; getting out, floating and getting back in; who is noticed from how far; sockets, panels, screens and hatches; checkpoints; hulls and rocks, and what makes a hull huge; halls, doors that open by themselves, lamps, the map; cutters, plates, a keeper and its shell, an airlock; the sample's freighter, all of her halls, her power and her locks, the Custodian and the dock, and a way into it from start to finish; decks up in the air, a shaft without weight; her crew's decks on foot, card by card, to the bridge and the helm |
| `vehicle_test` (82 checks) | getting in and out, who sits where, driving, steering, sliding and braking, hills and water; people run over, shots, fire, wrecks, checkpoints; first and third person; where vehicles are left on a map; the sample's three; bots who drive round a wall, seen and unseen; companions |
| `net_test` (206 checks) | a second copy of the game joins this one: a mission with its enemies, doors, pickups, hits, things thrown, weather and fires, going down and helping up; waves with points and buying, boards, traps, power-ups, a blackout and goals; flags; a battle royale alone and in pairs, with the same ring, loot and places on both sides; two in one car; two in Exoframes, and through an airlock together to a boss on foot; bots far from both; a guest who loads for a long time; back to the lobby and on to the next |
| `saves_test` (48 checks) | saves cut off in the middle, damaged and lost ones, files from before there were slots; every slot by itself, copies, emptying; the menu; the story saving itself |
| `settings_test` (93 checks) | every setting and action row; saving, loading and repairing the settings file; what each setting does to a running game; rebound keys, the wheel, mouse buttons and controller input sent as real events; hold and press once; the settings screen and key capture |
| `menu_test` (84 checks) | every control of every menu reached with a controller; sliders, lists, tabs, text fields, key boxes; another language or other colours without losing your place; the arrow keys; the mouse taking over; the buttons of an end screen in sight however much it says; nothing pressed in a menu reaching the game; end screens and choices that can't be clicked away by accident |
| `assist_test` (75 checks) | what counts as seen, doors that hide a room, enemies coming and going on the map, checkpoints keeping it; rings that give nothing away, words, markers, objectives told where they are, every sample mission's; aim help over a body, flicks to the head, recoil, raising the sights, walls, hands off, none for the mouse, rumble; every part of the difficulty, a game's own levels, changing it after a defeat |
| `lang_test` (88 checks) | looking texts up, words in another order, several of something, texts sent to somebody with another language; every translation file read and compared with its source; the tool that makes them; switching while the game runs; every menu in a language nobody speaks, with nothing forgotten and room for longer words |
| `sound_test` (37 checks) | every sound made in code, its takes, never the same twice in a row; steps on every floor there is; a sound for each kind of pickup; pieces of music, how they're kept, build-ups, lists that take turns, quick changes |
| `palette_test` (34 checks) | every pair of colours seen side by side, through the eyes each set is for; signs that can't be mistaken for each other; doors, keycards, levers and gates wearing the same one; a change of setting repainting what's there |
| `lang` | every translation file against the texts there are: what's missing, and what's wrong |
| editor self-test | painting, storeys, ramps, props, undo / redo, save and reload round trip, elevators, a preview for every brush that never touches the level, copying, turning, moving and saved rooms, connecting switches and drawing routes, areas and music zones, the report, generation |
| `build_check` (16 checks) | run by an exported game itself (`--check-build`): every table, level, model, script, icon and translation was packed; the menu, a mission, the hub and an arena start without an error |
| `repo_check` | a game made from the engine can't be pushed to the engine's repository |
| the `starter` group (`.github/run_checks.sh`) | only in the engine's own repository: a new game can be made from it, can take in a newer engine, and passes these checks itself |

Every check prints `PASS` / `FAIL` per item and exits non-zero on failure. GitHub runs them on every push
([`docs/SHIPPING.md`](docs/SHIPPING.md) §2).

---

## Status and known limits

**Solid:** everything in the *Verified by* column above that names an automated check. Those run
on every change.

**Works, lightly tested:** cameras, the third-person combat camera, bot behaviour
in long matches, the sample story beyond its first quest, and online play. The battle royale has been played through many
times by bots, but hardly by people: how long it takes and how hard it is are numbers to try out (`ROYALE`), and so are how the
vehicles handle (`game/defs/vehicles.gd`) and how strong the special guns are. The large maps were
measured on one fast computer only (GeForce RTX 4070).

**Known limits:**

- **The Exoframe comes in voxels only,** and what a level out in space is made of is written in its sidecar: the editor shows its decks, not its rocks and hulls.
- **Online play is for friends.** Each machine decides about its own player, the host about everything else. There's no lag
  compensation, no protection against cheats and no list of open games. Up to sixteen people can be in one game, the rest are bots. It has been tested with two copies on one computer, not yet
  between two houses. Sneaking missions and the story are for one player.
- **Enemies stay off elevators** unless a level sets `"ai_elevators": true` (or the project
  setting `bert_forge/ai_elevators`).
- **Builds are checked for Windows and Linux.** macOS, web and mobile haven't been tried
  ([`docs/SHIPPING.md`](docs/SHIPPING.md) §6).
- **Controllers are tested with simulated events,** not on real hardware; how the aim help feels in the hand is
  yours to judge, and its numbers are in one table (`AimHelp.LEVELS`). The level editor needs a mouse
  and a keyboard.
- **The translations were written by an AI** and checked by tools for mistakes of form. No native speaker has read them yet; corrections
  are welcome, one line in a file in `forge/lang/` or `game/lang/`.
- **The colours for colour-blind players come out of a calculation** that models their eyes. Nobody they're for has played with them yet.
- **Editor walk mode** playtests with enemies frozen.
- **Match modes** are a table inside the engine (`forge/`) rather than game data.
- **Chibi no Americano bodies are heavier than voxel ones** (22,000 to 33,000 triangles each) and
  have no distance versions yet. Ink on walls needs the Forward+
  renderer (the default).
- **All sound and music is made in code.** Hear it on the sound board (main menu, Create). Put recordings in
  `game/assets/sfx/<key>.ogg` and `game/assets/music/` to replace any of it.

---

## Project layout

```
forge/                engine
  americano/          the Chibi no Americano style: bodies, props, level look
  actor/              player, weapons, viewmodel, projectiles, abilities, NPCs, companions, climbing and swimming, brains
  camera/             third-person camera, hub explorer
  core/               registry, game state, saves, combat rules, sound and music synth, effects, blood
  editor/             level editor, palette catalogue, previews, validation
  enemies/            enemy AI
  level/              level format, mesher, doors, hazards, elevators, ladders, water, sneaking, vehicles, Exoframes, space, hills, procedural generator, maps made to order
  match/  net/        match modes, Capture the Flag, battle royale, bots, ENet networking
  missions/           mission director, objective types, checkpoints, experience and upgrades, tutorial prompts
  story/  life/       quests, dialogue, cutscenes, life-sim
  ui/                 HUD, menus, shop, inventory, dialogue box, lobby
  tools/              checks, art tools, new_game, engine_update
  starter/            what a new game starts with
  version.gd          which engine this is
game/                 the sample game
  game_manifest.gd    tells the engine where everything is
  defs/               data tables (weapons, characters, enemies, abilities, props, items, quests...)
  abilities/          ability hook scripts
  levels/             .txt + .json level pairs
  assets/             models (.vox), rigs and ability icons
  scenes/             menu, mission, hub, arena, editor, viewer, cutscene
  tools/              model and level generators
docs/FIRST_HOUR.md    from nothing to a small game of your own
docs/ENGINE.md        engine reference
docs/UPDATING.md      taking in a newer engine
CHANGELOG.md          what each engine version brought
docs/SHIPPING.md      your own repository, checks on GitHub, builds and releases
.github/              the workflows that check and build the game
export_presets.cfg    what goes into a Windows and a Linux build
FORK_WITH_CLAUDE.md   guide for turning this into your own game (any agent)
AGENTS.md / CLAUDE.md project rules for coding agents
LICENSE               MIT licence
```

---

## Licence

BERT-FORGE is released under the [MIT licence](LICENSE). You can use, change and ship it,
including in commercial games, as long as the licence and copyright notice stay with the code.
This covers the sample game's generated models and levels as well.
