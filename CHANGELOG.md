# What each engine version brought

The version you're on is in `forge/version.gd` (F3 shows it in the game). How to take in a newer one:
[`docs/UPDATING.md`](docs/UPDATING.md). Every version is a tag here, `engine-1.8.0` and so on.

In `1.8.0`, the last number goes up for fixes, the middle one for something new, and the first one only when
a game has to change something to keep working. **For your game** says what's worth doing after an update.
"New table" means one the engine can read from `game/defs/`; `engine_update -- --add` puts an empty one in
place and names it in the manifest.

## 1.23.2

- **Fixed: `fights_test` failed now and then,** because rockets from one of its levels came after somebody in the next. Nothing in the game itself has changed.
- **For your game:** nothing to do.

## 1.23.1

- **Fixed: the sign for your own pod** wrote an error to the log whenever the pod was exactly level with the camera, such as right after climbing out.
- **Fixed: four checks that didn't hold everywhere.** One wrote into a game's own table of props, which can't be done in a game without the sample;
  one didn't wait for music that still had to be made; one asked a guest before word could have reached them;
  one counted on rockets that fan out at random to stay together.
- **For your game:** nothing to do. Coming from 1.23.0 it's worth taking, or `assist_test` fails in a game without the sample.

## 1.23.0

- **Exoframes** (`docs/ENGINE.md` §4.16). A pod for one pilot that flies, turns and rolls any way it likes, with the pilot to be seen behind the glass. Two arms to begin with: a tap punches, and held down a claw goes out on its cable. What's loose is fetched, held in front as a shield and thrown; people are squeezed or thrown at a wall; guns and grilles are torn off; panels are worked; and a wall will do to swing by. One key folds the arms away for a laser and for rockets that find up to four at once.
- **Floating** (§4.17). Where nothing falls, everybody can climb out and go on in a suit with small jets, any way up, with their own weapons and abilities, and get back in again. Shot down, the pilot is thrown out alive.
- **Levels out in space** (§10.19): `"space"` in a level's sidecar. Asteroids, planets and stars, ships and stations more than a kilometre long, built from a list of parts (new table), guards who hear how loud your engines are, mines, things that drift, cells and sockets, panels, doors to fly through, screens of light with projectors to knock out, grilles to tear off, and dead engines that still cough. Decks where things fall as usual can be anywhere in it.
- **Several ways in** (§7.4, §10.19): the objective `way_in` is done by any of them, and `Campaign.kept()` tells the next mission which one it was.
- **Inside them** (§10.19): `"halls"` are carved out of a hull, rooms and tunnels to fly through with ribs, strips and lamps that come on with the power. Machines find their way through them to you, doors open for whoever comes, and a fight in one hold isn't heard in the next.
- **New machines:** cutters that hold on and saw, wardens behind a plate that an arm pulls off, and a keeper, a boss with a shell of four plates, a beam, rockets and a pulse.
- **A map that can be turned about** (§13.8), for the inside of something like that: M. Every hall you've been in, what's next to it, doors, goals and friends. The bearings name the hall.
- **Cold Approach,** a new mission in three parts: an asteroid field and a dead freighter 1,400 metres long whose guns are still awake, with four ways into it; and then her inside, nearly fifty halls of it, to bring her reactor back, open the way to the crew's decks, and get past what looks after them. Loud or quiet, alone or with friends. **And then on foot:** through the airlock and three decks of crew quarters, with a staff that has kept everything tidy for eleven years, eighty people to find, cards to fetch, a shaft to float up a hundred metres, and somebody on the bridge who hasn't been relieved. One mission from the first rock to the helm, and no loading screen in it.
- **Decks to walk on inside something in space** (§10.19): an airlock with `"inside"` takes everybody out of their pods and sets them on their feet, rooms have a light of their own, and a shaft can be without weight. From there it's an ordinary level, as high up as you like: storeys with nothing on them cost next to nothing now.
- **A boss to build on** (§7.12). The keeper's fight, for anybody on their own two feet and as keys of an enemy's row: `plates` that have to be shot off one by one, and three new moves, `beam` (hide behind something), `pulse` (get away from it) and `seekers` (shoot them down). The Duty Officer on the bridge is made of them, with a row to copy.
- **Shown the way after all** (§13.8): whoever hasn't got any closer to an objective for five minutes gets a yellow ring roughly where the next one is, on the screen and on the map. Three minutes, ten or never in Settings.
- **Six robots in uniform,** and what they wear for robots of your own (§9.5).
- **The HUD for it** (§13.14): who is about to notice you and how loud you are, what an arm could take, whom the rockets have found.
- **Nothing pokes through the roof any more** (§4.14): horns, ears and tall hair stay inside the cabin of a truck. A vehicle's row says how big its cabin is, `room`.
- **Keys** for all that are a group of their own in Settings, and share keys with what's only done on foot (§13.5). Three settings more: *Speed while flying*, *Brake by itself in space* (off: a pod drifts on until you push the other way) and *Turn upright by itself in space*. They're only there if a game has something that flies.
- **Finished objectives leave the list** in the corner once the mission is two stages further.
- **Enemies, companions and bots walk round furniture** instead of through the cell it stands in, where there's a free one beside it.
- **The level checker says when something stands right in front of a door.** In the sample's drawn diner it found the jukebox, which now leaves the kitchen door free.
- **Enemies can leave ammunition, health and armour behind** (§7.1): `"loot": [{"kind": "ammo", "item": "bullets", "count": 14, "chance": 0.5}]` in their row.
- **Smaller things:** `"storey"` in a row of `walls`; the radio's `plate:<enemy>:<left>`; `scale` and `plates` for a surface of a theme (§10.5), for something huge; `spares` in a vehicle's `boom`; `riding` for a tutorial prompt that only makes sense in one vehicle (§13.7); `Combat.blast()` can leave somebody out.
- **The level report walks the decks of a level out in space,** from the airlock that lets them in, and up and down a shaft without weight.
- **Fixed: shallow water right beside a wall on an upper storey** had two sides in the same place, which could flicker.
- **Fixed: objectives that are `optional` held a mission up** when they were alone in the last stage: it didn't end before they were done.
- **Fixed: a wrecked vehicle that was gone altogether still stood in the level's list.**

**For your game:** nothing has to change. For a level out in space, `engine_update -- --add` puts an empty `hulls` table in place; copy the sample's `exoframe` row in `game/defs/vehicles.gd` with its models, and its enemies in the group *Space*. For a vehicle with a closed
cabin of your own, add `room` to its row. If a mission of yours counts on an optional objective in its last stage having to be done, take the `optional` off.

## 1.22.0

- **Endless waves that differ** (`docs/ENGINE.md` §7.14). Every third wave is another kind of trouble: a rush, a firing line, a blackout, or a few elites. They take turns, and a game adds its own as rows.
- **More to spend points on.** A workbench makes the gun in your hand better, twice. Traps run for a while: walk them through a gate of lightning. And windows and doorways can be boarded up, plank by plank; enemies tear the planks off again. Between two waves there are 24 seconds for all that, and after a boss's wave everything is boarded up again by itself.
- **Power-ups** that enemies leave lying: double points, one hit is enough, everything loaded, a clean sweep, everything patched up, half price. Whoever takes one has it for everybody.
- **Goals during a run,** and a way out. Any objective beside the waves is one: it starts with a wave, pays points or a power-up, can run out and come back. Restore the power, find the parts, hold the place, and get out alive. The menu remembers your best wave, and that you got out.
- **No Vacancy,** a second map for waves, drawn in Chibi no Americano: a motel on three storeys round a pool, at night, with its staff at the windows. Three goals to the van in the garage, two bosses, and always another way round.
- **Graveyard Shift** is a new map, really: boarded windows all round, the workbench and traps, power to restore, a helicopter to call, and three bosses that take turns.
- **Lights out** (§10.18): `level.blackout(true)` for any level, with red emergency lamps and a torch for everybody.
- **Lightning gates** (§6.11), for switches and clocks as well as for traps.
- **For drawn levels:** `stars` and `cloud_color` in a theme's `env`, a pillbox hat and a cook's hat, and enemies with their melee weapon in the hand (`"model"`).
- **Orbit,** a new character in Chibi no Americano: a white rabbit who fights in the Bun-Fu style. He hops as if on the moon, springs off people instead of kicking them across the room, stops for a quick smoke when it hurts, fills the air with fists for five seconds, and when that isn't enough there are four of him.
- **Better sounds, and more of them** (§13.2). Guns, reloading, blows and explosions are made anew; every gun has its own shot and its own way to reload, and an enemy's sounds different from yours. Steps depend on what's underfoot: stone, tiles, wood, metal, gratings, carpet, grass, dirt, gravel, sand, snow, mud. Health, armour, ammunition, guns, keys, finds and items each sound different when picked up. And whatever is heard often has several takes: never the same one twice in a row.
- **Twenty-two pieces of music** instead of four short loops, in lists that take turns: `list:calm`, `list:chill`, `list:tension`, `list:combat`, `list:eerie`, `list:siege`, `list:boss`. Two fights in a row don't have the same music, and nor does a long walk.
- **Music that goes with the waves** (§7.14, §13.2). Between two waves something builds up slowly and is at its worst exactly when they come; then it's a fight, and a boss has music of their own. It's a row in the rules, `"music"`, with a track or a list for each. `Sfx.rise_music()` does the same for a countdown of yours.
- **A sound board** to hear all of it at a click (main menu, Create).
- **A game's own sounds, pieces and lists** are rows in `game/defs/sounds.gd`. Recordings: several takes (`<key>_2.ogg`), music in `game/assets/music/` named after its list (`calm_1.ogg`), and `game/assets/local/` for files that may be used but not passed on: git leaves it alone, and `repo_check` watches.
- **To build abilities from** (§8.3): copies that enemies fall for (`Decoy`), a hail of fists (`FistStorm`), smoke (`Fx.smoke`), something between the lips (`lips`), busy fists (`weapons.box`), a hit that only shoves (`shove`) or is one of many (`light`). A bot asks an ability whether it makes sense just now (`bot_would`).
- **More for drawn bodies** (§9.7): rabbit ears, a hood, sneakers with socks, half gloves, patches, tufts at the cheeks, a tail, a nose, a broader jaw.
- **Exits, zones and triggers can sit beside the middle of their cell** (`dx`, `dz` in metres, §10.2): at a door, round a vehicle.
- **A bot that can play waves:** `--autoplay` buys, boards up and goes after the goals, to try out a map or its numbers.
- **Enemies go round what's in their way.** Whoever walked straight into a planter or a barrel stayed there for good, in every mode. Now they take a few steps to the side. And those who fight up close run straight at you only where they fit through; otherwise they take the way through the door.
- **Enemies in waves come in where the way to you is short on foot,** not as the crow flies: right overhead can be a long way round.
- **Fixed: enemies who stood at exactly the same spot threw each other into the sky,** hundreds of metres up, and a wave couldn't end. They come apart to the side, and whoever comes in takes a free place.
- **Fixed: a wave of one enemy was over before the enemy was there.**
- **Fixed: a wave could end with enemies left on the map.** Those a boss sends for were nobody's: not counted, and still there in the break. They belong to the wave now, and it isn't over before the last of them is gone.
- **Fixed: big hands and guns.** In first person the sleeve of a broad arm hid the hand and half the gun; seen from outside a big fist swallowed a small gun whole. Such arms get narrower towards the wrist now, and big fists hold bigger guns.
- **Fixed: a crash when somebody's target was gone altogether,** like a copy that has gone up in smoke: a bot at the wheel still looked for it. The same went for fire and wounds whose cause was gone, a blow from behind, prompts, and the count of survivors to lead out.
- **Fixed: music that stopped for good** after two or three quick changes in a row.
- **Fixed: a wall flickered** where water on an upper storey lies right behind it, or stairs stand on top of it.
- **Fixed: water on an upper storey** was hidden where there was a wall underneath.
- **Fixed: small things that flickered,** where two parts lay in the same plane: the frames of elevator doors, seen from inside, the corners of blinking platforms, targets on a post, the grip of a zipline. `longlevel_test` looks at everything in the palette for that now.

**For your game:** nothing has to change. Levels that say `synth:ambient` or `synth:combat` still play those short loops; write `list:calm` and `list:combat` instead for music that doesn't repeat so soon. Your recordings go on replacing what they replaced, and a recording of `footstep` or `pickup` stands for all the finer ones too. New table: `sounds`, which may be missing. Waves have their own music only where `"music"` says so, in the objective's row or in `RULES` of the `waves` table: `{"rest": "list:dread", "wave": "list:siege", "boss": "list:boss"}`. If abilities or enemies of yours keep a target, ask `is_instance_valid()` before using it, and before `as`, `is` or handing it to a function too: a copy of somebody can be gone altogether. A level with `{"type": "waves"}` has different waves and power-ups from now on; `"round_every": 0` and `"drop": 0` in its row, or in `RULES` of the `waves` table, leave them out. In such a level, an objective of the same stage that has
`wave`, `after`, `pay`, `boon` or `ends` is a goal, and isn't needed to win. New tables: `ROUNDS` and `POWERUPS` in `game/defs/waves.gd`, `MARKS` in `game/defs/weapons.gd`; all three may be missing. `W` cells do best outside now, with boarded windows for the way in.

## 1.21.0

- **An item bar for battle royales** (`docs/ENGINE.md` §6.12). Five places, gone through with the wheel, for guns and for what heals: whoever finds a sixth thing has to choose. G puts something down, interact swaps it for what lies there.
- **Healing and shields to carry:** bandages, medkits, shield cells and shield packs go on the bar and are used when it suits. Each takes its own fixed time, and then all of it works at once.
- **Guns in tiers** (§16.5): B, A and S, by letter and by colour. And guns that are one of a kind, SSS, two in a whole level: one gives shield back, one throws you through the air, one drags people together, one's lightning jumps on, one sees through walls.
- **Vehicles** (§4.14): a motorcycle, a sports car and a diesel truck, each as voxels and drawn, on every battle royale map and wherever a level puts one. Passengers shoot; bots and companions drive and ride along, online too. The menu says how many there are.
- **Hills, roads and biomes** (§10.16): `"land"` in a level gives it mountains, valleys, roads, and meadows, forest, heath, desert, sand and snow. Houses, lakes and roads get level ground by themselves.
- **Maps made to order** (§10.17): *New map* in the menu, in the editor, or `forge/tools/new_map.tscn`. It asks for how many, **in which art style**, how hilly and what country, and shows a picture first.
- **Halcyon Ridge,** a fourth battle royale map: drawn in Chibi no Americano, a square kilometre for 50, with a lake, a forest, a desert, a heath and a base on a snowy mountain.
- **Drawn fists** are new: hands with a thumb and four fingers that close, and arms that move as one.
- **Bert,** a new character in Chibi no Americano: an oni who fights like a drunken monk. His gourd holds five cups, and each makes his fists hit a fifth harder; he staggers out of the way, rolls people over like a barrel and breathes fire.
- **Being drunk** (§4.15), for any ability, item or place that likes: the picture swims and doubles, walking and aiming go astray, and faces show it. The setting *Drunken view* turns the swimming down or off.
- **More for drawn bodies** (§9.7): horns, tusks, pointed ears, coloured eyes with heavy lids, bushy brows, a bald head with a ring of hair that runs into a beard, square glasses, stray hairs, thick arms.
- **A way of boxing of one's own** (§6.7): `"fists"` in a character's row, with new moves (`flail`, `palms`, `headbutt`). A dodge roll goes head over heels in third person.
- **Fixed: fights all over the map were heard as if they were beside you.** Other people's reloading, empty guns and abilities had no place at all, so that every bot in the level was heard at full volume, and their hits shook the picture. Everything has its place now and fades
  with distance; a fight nobody could hit you from isn't heard, a shot that comes close to you is (§13.2).
- A part of a level can have houses in another theme (`"walls"`, §10.4), and a weapon can be a variation of another one (`"like"`, §6.1).
- **Fixed: bots got stuck in walls,** and players could be pushed into them. Whoever climbs through a window, is thrown or gets out of something ends up in free space, bots go round corners instead of into them, and one that is in a wall all the same is put
  beside it.
- **Fixed: beds could be slept in during a match.** Beds, shops and the like are only props there, unless their row says `"match": true` (§16.3).
- **Fixed: floors, ceilings and roofs that flickered.** Where a window stood over another one, a floor over a wall, or a roof over a door, two surfaces lay in exactly the same place and took turns to be seen. It was in nearly
  every level with more than one storey, and most of all in the battle royales. Every place has one surface now (`docs/ENGINE.md` §10.6), and `longlevel_test` and `procgen_test` look for doubles in all levels.
- **Fixed: after a match with many players there was no way out.** The list of results pushed the buttons off the bottom of the window. The buttons of an end screen are always in sight now, and whatever is above them scrolls if it has to.
- **Fixed: Esc did nothing once a match was over.** It opens the menu there as well.
- **Results and the scoreboard (Tab) are a table:** the columns line up, your own row stands out, and with more than 17 players there are two or three blocks side by side, so that all fifty can be seen at once.
- The floor of a room goes on right up to its windows, and so does the ground outside; until now there was a strip of wall lying in front of each. Ledges of windows upstairs have a front edge.
- **Fixed: every shot, puff of dust and tracer held the game up for 6 to 12 ms,** in every mode. Godot threw the shader of an effect away with its last material and built it anew for the next one. `Fx.keep()` holds on to one of each kind (§6.9).
- **Fixed: big levels stood still for a moment** when the minimap first showed a storey (0.2 s), when a wall was blown up (1 to 2 s), and when a bot first thought of driving. The first and the last are done while the level loads, and a broken wall only changes the
  ways and the map where it was.
- **Fixed: a battle royale slowed right down where many met,** on Halcyon Ridge above all round the lake, where one sees far and everybody swims. With some 25 bots about, the ring closing on the lake went from 20 pictures a second to 50 or 60 on the same
  computer. The bots closest to a player look about and decide at every step as before; the more there are, the less often the others do, in the water and in the air too, and they move as smoothly as ever (`FarPlay.FULL`, `HALVES`, §16.5).
  Shut doors sleep until somebody comes near, bodies far from the camera move their limbs 15 to 45 times a second, and a body's shape isn't built anew at every step any more.
- **How vehicles steer** (§4.14): all the way over is as tight as the tyres hold at that speed. The key brings it in within a fifth of a second instead of at once, and letting go straightens it in a tenth instead of four. The motorcycle holds better in a bend
  than the others, a stick is finer round the middle, the camera goes along with the vehicle without leaning and shaking with its driver, and from the seat of a motorcycle the picture tilts into the bend.
- **Fixed: thousands of errors about "too many instances using shader instance variables"** when Halcyon Ridge, or a map as full as that, was open in the level editor. Every tree, rock and piece of wall took a place in a buffer that has 16,384 of them, and while the editor drew the
  map anew it needed twice as many. What only stands there takes none any more (`Still`, §9.9): the map needs 460 places in play instead of 6,600, and 500 instead of 8,761 in the editor.
- **Fixed: a vehicle whose speed or heading was no number any more** (from a mistake in a row or a script) stopped the whole game for good. It's put back to where it last was right, with a line in the log.
- **Fixed: triangles without a surface** in the ground at the corners of some banks.
- In the level editor the trees of a big drawn map are no longer black dots from high up.
- **Fixed: some 130 warnings in the debugger as soon as the menu was there,** 187 in all scripts together. None of them did any harm (names used twice, variables nobody used), but a warning that mattered would have drowned in them.
  `check_scripts` lists warnings now: one in `forge/` counts as a failure, one in your game's own scripts is only shown.
- In a battle royale it only says that somebody was too late for the ring if it was the ring.
- New: `Belt`, `Tiers`, `Tipsy`, `Still`, `Vehicle`, `Riding`, `DriveMap`, `BotDriver`, `Land`, `Wilds`, `NewMap`, `ItemIcon`, `ScoreTable`, `FitScroll`, `LevelData.rise()`, `LevelMesher.doubled()`, `Registry.add_vehicles()`, a last argument for `HUD.end_screen()` (a
  control to show under the words), the action `drop`, the new table `vehicles`, `TIERS` in the weapons table, `GROUNDS` and `BIOMES` in the themes table, `carry` in items, and the tests `land_test` and `vehicle_test`.

**For your game:** missions and other matches stay as they are. A battle royale of yours gets the item bar and the tiers; to keep what it had, say `const ROYALE := {"slots": 0, "tiers": {}, "uniques": 0}` in the manifest. For something to heal with on the bar, give an item a
`carry` (copy `bandage`, `medkit`, `shield_cell` and `shield_pack` from the sample's `game/defs/items.gd`, with their models from `game/assets/vox/weapons/`). Vehicles need the new table: `engine_update -- --add` puts an empty one in place; the
sample's three are in `game/defs/vehicles.gd`, `game/assets/vox/props/` and `game/defs/sculpts.gd`. A prop with an `interact` that should work in matches needs `"match": true` in it.
If your code makes a `StandardMaterial3D` for something that comes and goes (a spark, a beam, a cloud), pass it through `Fx.keep(m)` once it's set up.
Code of your own that called `ArenaMatch._board_text()` or `RoyaleGame.board()` gets rows for a `ScoreTable` now (`_board_rows()`, `board()`) instead of one text.
A brain of yours can begin its tick with `input.let_go()` instead of setting every button to false; `input.held` holds only the buttons that are down now. Vehicles of your own steer the new way with the numbers they have.
**Look through your own abilities and weapons for `Sfx.play(`, `Game.shake(` and `Game.hitstop(`:** if a bot can do it too, write `Sfx.by(player, "key")`, `Game.shake(0.3, player)` and `Game.hitstop(0.05, player)`, or everybody hears and feels it wherever they are.
`Sfx.play_at()` without a distance now stops where that sound would (`Sfx.CARRY`), 40 metres for a key of yours, instead of 60; the fourth argument says otherwise.
Code of yours that calls `set_instance_shader_parameter()` on a prop, a pickup or a vehicle has to call `Still.wake(node)` on it first (§9.9). Level surfaces have no `hit_flash` any more.

## 1.20.0

- **Other languages** (`docs/ENGINE.md` §13.12). The engine comes in English, German, Spanish, French, Brazilian Portuguese and Japanese, and so does the sample. The language is a setting that takes effect at once;
  a new player gets the computer's. Online, everybody reads messages in their own.
- **A tool for translations,** `forge/tools/lang.tscn`: collects the texts of a game from its tables, levels, dialogue, scenes and scripts, makes and updates one `.po` file per language, and finds mistakes in them.
  `-- --lang=strange` shows the game in a language nobody speaks, so that whatever was forgotten or has no room stands out.
- **Colours for everybody** (§13.13). Keycards, their doors, switches, what they work, and teams wear a shape as well as a colour, in the level, on the HUD and on the map. Enemies on the map are triangles that show whether they've noticed you,
  friends are round, and the big map has symbols for stairs, ladders and the like. The HUD shows the keycards you carry. The new setting *Colours* has a set for red-green and one for blue-yellow colour blindness.
- `-- --see-as=deutan` (`protan`, `tritan`, `grey`) shows any scene through a colour-blind player's eyes.
- Names of abilities in the menu can take two lines, tabs go into a second row when there's no room, and messages on the right of the screen grow inwards.
- **Fixed:** on the map, some colours of the usual set were hard to tell apart for anybody: optional goals, stairs and calm enemies have new ones.
- New: `Lang`, `Palette`, `Emblem`, `Game.language_changed`, `Game.colors_changed`; the manifest keys `LANGUAGE`, `FONTS`, `COLORS`; the tests `lang_test` and `palette_test`.

**For your game:** nothing has to change. It stays in one language, and doesn't ask the player, until there's a file in `game/lang/`; if that language isn't English, say which in the manifest (`const LANGUAGE := "de"`): the engine's own
menus are then in it as well, if it's one of the six. Texts your scripts put together need `Lang.t()` before they can be translated.
For Japanese, Chinese or Thai, `project.godot` needs `locale/include_text_server_data=true` under `[internationalization]`. `Door.LOCK_COLORS`, `UiKit.ACCENT` and the like are no constants any more but follow the setting: a `const` of yours made
from one has to become a `static var` or be asked for when it's used.

## 1.19.0

- **Battle royales for thirty and for fifty** (`docs/ENGINE.md` §16.5). A level says for how many it is with `"max_players"`; the menu then starts at that many bots, and the airship grows with it. The sample has two new
  maps: **Larkmoor**, 660 metres across for 30, and **Tarrow Reach**, a square kilometre for 50.
- **Bots nobody can see are played by numbers** (`FarPlay`): they walk, loot, shoot, help each other up and die without a body, and are real again long before anybody could see them, online and through a scope as well. With fifty of them 10 to 25
  are real at a time. The rule `"far": false` turns it off.
- **Big levels** (§10.15), up to a square kilometre and seen from end to end: drawn in pieces, open ground in large sheets, simpler models far away, pickups that rest until somebody is near. A map with fifty fighters went from 33 ms a
  picture to 5 to 13, and loads in 7 seconds instead of 13, with its plan on the screen meanwhile (`LoadingView`).
- **Building one:** `game/tools/gen_places.gd` puts places (villages, an airfield, a castle, a harbour and fifteen more) where a list says and lays out rivers, lakes, roads, woods and cover between them.
- **Up to sixteen people online**, and a machine that takes long to load is waited for. Until now a guest who was busy loading for more than a few seconds could be thrown out.
- **Fewer hitches, everywhere:** every sound is worked out on another thread when the game starts, not at the moment it's first heard (that cost up to 25 ms), and a match builds the models of all its guns while it loads.
- **In the editor:** an edit draws only what it has changed, so big levels can be worked on (0.2 seconds instead of 8 on the largest, and quicker on all of them), levels can be up to 400 cells wide (200 until now), and an
  arena's Settings say for how many it is. F5 starts it with that many.
- **Fixed:** where windows are above one another, whoever jumped or climbed through one upstairs could be stopped by the glass, because the one below was found instead. Looking for it is also
  much quicker: on a big map with fifty fighters that was a third of all the work.
- The map (M) shows all of a big level, with names that keep out of each other's way.
- New: `GridLevel.wide()`, `sight()`, `leg()` and `pickups` (`PickupMap.near()`), `ForgePlayer.set_away()`, `BodyUtil.warm_guns()`, `VoxLoader.get_far_mesh()`, `Prop.seen_from_afar()`, `Net.be_patient()`; the theme and `env` key
  `fog_sky`; the themes `moorland` and `drylands` and the prop `fir`.

**For your game:** nothing changes in your missions and arenas, apart from the hitches that are gone. An outdoor level more than 96 cells wide should have `"ground": true`, and may want less fog now that the camera sees all of it
(`"env": {"fog_density": ...}`). `WaterMap.surface()` is `surfaces()` now and gives a list, and `LevelMesher.tools` holds `Faces` instead of `SurfaceTool`s: that only matters if a script of yours called them.
If you added modes of your own with `"bots"`: that number is now also the most, unless the level has `"max_players"`. To take the sample's maps:
`git checkout engine-1.19.0 -- game/levels/arena_larkmoor.txt game/levels/arena_larkmoor.json game/levels/arena_tarrow_reach.txt game/levels/arena_tarrow_reach.json game/assets/vox/props/fir.vox`, with their themes from
`game/defs/themes.gd` and the row `fir` from `game/defs/props.gd`.

## 1.18.0

- **Battle royale** (`docs/ENGINE.md` §16.5): up to sixteen, one by one or in pairs, jump from an airship over one big level with nothing in their hands, look for guns, and a ring closes in
  until one is left. Bots fill every empty place: they choose where to land, loot, fight, get inside in time and help their mate up. Whoever is out can watch the others. Offline, or online with friends.
- **A level can have it** with `"modes": ["royale"]` and places for loot, the cell `O`, which did nothing until now. What lies there is another thing every time. Rules (loot, ring, airship) in the new manifest key
  `ROYALE`, and in a level's `royale`.
- **Jumping from the air** (§4.13) for anything else that wants it: `player.dive`, with falling, a canopy and a soft landing.
- **The map in matches:** M opens it there too, and it's in the pause menu. A mode can draw circles and ways on it (`HUD.rings`). On a roof or in the air both maps show the storey below.
- **In the editor:** three kinds of loot under Gameplay, *Made for these modes* in the level's Settings, F5 plays the first of those, and the validator counts loot and reads the rules.
- The sample has the arena **Harrow Vale**, 330 metres across with ten places to land, and the theme `countryside`.
- **Fixed:** bots lost most of their weapon changes, in every mode: a key tapped in the same tick was forgotten. They also fired rockets at their own feet and now put explosives away close up,
  and bots who couldn't get somewhere no longer search the whole map for a way in every tick.
- **Fixed:** bots and companions who came to a zipline from behind its post stood there for a while before they took it.
- **Fixed:** an error seconds after somebody died who didn't come back; walls and grass that shimmered far away.
- New: `RoyaleGame`, `RoyaleBots`, `ClosingRing`, `Airship`, `Spectator`, `SkyDive`; mode keys `royale`, `squad`, `bots` and `listed`; the prop key `body` (what of it is in people's way);
  `GridLevel.open_near()`, `LevelData.plan_at()`; `--autoplay` in arenas; `royale_test`.

**For your game:** nothing changes in the modes you have, but bots are a little better, because they now change weapons when they mean to: try your arenas on the difficulty you like. If you don't want the new mode, leave it:
the menu only offers it when a level names it. To have it, build a big level (`FORK_WITH_CLAUDE.md` §4.6) or take the sample's:
`git checkout engine-1.18.0 -- game/levels/arena_harrow_vale.txt game/levels/arena_harrow_vale.json`, with its theme from `game/defs/themes.gd`. A game that used `O` cells for something of its own should look
at what the editor calls them now. If M is a key of your own in arenas, it's the map's now (`game/defs/settings.gd` can move either).

## 1.17.0

- **Weather** (`docs/ENGINE.md` §10.14): `"weather": "rain"` in a level or a theme. Drizzle, rain, thunderstorms, lightning that strikes, snow, blizzards, fog, sandstorms, heat and
  acid rain, in both art styles, and only where there's no roof. The ground gets wet or white, wind pushes, fires go out, and everybody sees and hears less in it: enemies, cameras
  and bots as well.
- **It changes** by a list, by a switch, in an area, from a dialogue or a cutscene, or from a script. Levels can share one sky that is saved with the story. A game adds kinds of its own as rows.
- **Warmth, food and water** (§7.15), for games that want them: off until a level says `"survival": true`. Fires and stoves warm, some have to be lit first, and things to eat and drink
  help at once. They're felt long before they hurt, and the player can have them gentler, harder or not at all.
- **In the editor:** weather and survival in the level's Settings, weather for an area, a tick for a fire that isn't lit yet, and `give` for an `L` cell that holds an item. The validator knows
  the kinds and the rules, and says so when a level is cold and has nowhere to warm up.
- The sample has the mission **Whiteout**, a hub where it rains now and then, eight props (campfire, burn barrel, heater, pine, water tap, thermos, ration, bottle), the theme `snowfield` and two rooms
  (camp in the open, storm shelter).
- New settings: *Rain and snow* (all of it or half), *Lightning flashes* (off for eyes that can't take them), *Cold, hunger and thirst*.
- New: manifest keys `WEATHER` and `SURVIVAL`; sidecar keys `weather` and `survival`; the theme and area key `weather`; prop row keys `warm` and `fire`; the item effects `thirst` and `warmth`; character
  keys `cold`, `heat` and `appetite`; the dialogue action and cutscene step `weather`; `"action": "drink"` for a prop's `interact`; Story events `weather`, `need` and `fire`; situations for prompts `cold`, `hot`, `hungry` and `thirsty`; sounds
  `thunder`, `thunder_far`, `fire_lit` and `fire_out`, and `Sfx.bed()` for sounds that go on; `Weather`, `Survival`, `OpenFire`; `weather_test`.

**For your game:** nothing changes until a level or a theme asks for weather, and there's no hunger in a mission unless you turn it on. To have it: a word in a sidecar, or the editor's Settings. For somewhere to get
warm, a prop row needs `"warm"` (and `"fire"` for flames). Look through `game/defs/settings.gd` for a setting called `weather`, `flashes` or `survival`: those are the engine's now. Shaders of your own for walls and floors
don't get wet or white; `pixel_surface.gdshader` shows how it's done (`sky_top` and what goes with it). Own enemies or turrets that look for people themselves can multiply their reach with
`Weather.sees()`. To take the sample's pieces: `git checkout engine-1.17.0 -- game/rooms/snow_camp.txt game/rooms/snow_camp.json game/rooms/shelter.txt game/rooms/shelter.json game/assets/vox/props`, and their rows
from `game/defs/props.gd` and `items.gd`.

## 1.16.0

- **Missions together** (`docs/ENGINE.md` §16.4): any mission for up to four, with the same enemies, doors, objectives and checkpoints for everybody. One
  player hosts from the menu's Multiplayer page, the others join by address. Levels from the host's own editor are sent along.
- **Endless waves** (§7.14): the objective `{"type": "waves"}`. Hits and kills pay points, and buying points on the walls take them for guns, ammunition, first aid,
  perks or the door to the next room. Alone, with companions or online.
- **Capture the Flag** (§16.3), with bots who guard, steal, walk with whoever carries and go after thieves. Any arena with two teams can be played; two flags in the editor say where they stand.
- **Down, and helped up.** Online and in waves with company, whoever runs out of health lies on the floor first, and a friend who holds the key gets them up again.
- **One menu page for all of it**, *Multiplayer* (it was *Arena*): what to play, where, with how many bots or companions, alone or with others. In the lobby everybody picks a character and a side.
- **In the editor** (§11.5): flags and seven kinds of buying points under Gameplay, seen in place before you click; N connects one with the door it opens. The validator checks them.
- The sample has the mission **Graveyard Shift**, the arena **Twin Yards** and five perks.
- Online, matches got better as well: pickups, doors, broken things and fire are the same for everybody, grenades and knives are seen by all, bots even out the teams, and whoever has another version of the game is told so instead of
  getting into a match that can't work.
- Fixed: `saves_test` failed on Linux, and with it the checks on GitHub, because of a folder name only Windows refuses. The saves were fine.
- **Fixed: enemies who only fight up close stood still when they were alerted without having seen anybody**, as those of a wave often are. They go and look now.
- New: the table `waves` (`RULES`, `PERKS`), the manifest key `COOP`, sidecar keys `coop`, `downs` and `modes`, `props` rows with `sell` and `flag`, radio events `wave:<n>` and `cleared_wave:<n>`,
  `HUD.marks`, `PlayScene`, `FoeSync`, `MatchSetup`, sounds `wave`, `buy`, `flag_taken`, `flag_lost` and `flag_home`, the flags `--play`, `--port` and `--start-after`, `waves_test`, `match_test` and `net_test`.

**For your game:** all your missions can be played together now. If they shouldn't be, put `const COOP := {"on": false}` into the manifest; for a single one,
`"coop": false` into its sidecar. Sneaking levels are left out by themselves. Give your game a version of its own (Project Settings, Application, Config) and raise it
with every build: players with different ones can't join each other. The new table `waves` is only needed for perks; `engine_update -- --add` puts it in place. Own code: `MissionScene` and
`ArenaMatch` extend `PlayScene` now, `Net.lobby_params` is gone (the host's choice is `MatchSetup.choice`), and `ForgePlayer.score` holds the points of a game in waves. A node of your own that decides something in
a level should ask `PlayScene.guest()` first (§16.2). To take the sample's levels: `git checkout engine-1.16.0 -- game/levels/graveyard_shift.txt game/levels/graveyard_shift.json game/levels/arena_twin_yards.txt game/levels/arena_twin_yards.json`.

## 1.15.0

- **Sneaking** (`docs/ENGINE.md` §7.13). `"stealth": true` in a level, or a tick in the editor's Settings, and guards need a moment to notice you,
  see worse in the dark, hear you walk, tell each other and run for the alarm. Take them down from behind, carry bodies out of sight, shoot out
  lamps, throw pebbles (H). Arcs round the crosshair show who is noticing you, an eye how well lit you are.
- **Cameras and alarms** on the walls, worked by switches or working them, and **guards who walk rounds**. All of it is in the editor: *Guards* in the
  palette, T draws a round, what a camera sees is on the floor. The validator checks them.
- **In every level** an enemy who doesn't know you're there can be taken down from behind with the key for using things, and needs a moment to
  notice you if you crouch.
- **Save slots** (§13.11): three, each with its own story, campaigns, experience and checkpoint. Copy, rename and empty them from the main menu. New
  game asks before it takes a story's place.
- **Saves that survive a crash.** They're written beside the old file and swapped in when they're complete, and the one before is kept and read if the
  newest is damaged. The story saves itself on the way back to the hub and on leaving (a setting).
- The sample has a mission of it, **After Hours**, two more rooms (camera hall, office at night) and the upgrades *Soft soles* and *Silencer*.
- Fixed: a `collect` objective with an `item` counted every collectible in the level, so with two kinds it could never be finished.
- Fixed: with a controller, going up from the menu's last tabs stopped at the bottom of the page instead of the buttons under it.
- New: the objective `unseen`; radio events `alarm` and `quiet`; enemy options `stops`, `wait`, `travel`, `pace`, `still`; the enemy row key `takedown`; the
  character keys `steps` and `noise`; manifest keys `STEALTH`, `SAVE_SLOTS` and `SAVE_FILES`; the action and button `throw`; settings `stealth_marks`, `autosave`
  and `foe_notice` (also a part of `DIFFICULTIES`); prompts `noticed`, `behind`, `body`, `alarm`, `takedown` and `carry`; sounds `wonder` and `pebble`;
  the flag `--own-saves`; `SafeFile`; `stealth_test` and `saves_test`.

**For your game:** players keep what they have: the first slot is the files they always had. If your game shouldn't have slots, put `const SAVE_SLOTS := 1`
into the manifest; if it writes a file of its own that belongs to a playthrough, name it in `SAVE_FILES` (§13.11). A game without takedowns says
`const STEALTH := {"takedown": false, "crouched": 0.0}`; that also turns off the moment they need to notice you when you creep. Look through `game/defs/settings.gd` for an action called
`throw`, a setting called `autosave`, `stealth_marks` or `foe_notice`: those are the engine's now. Own code that writes `Campaign`, `Progress` or story files
itself should use `SafeFile`. Tests and pictures keep to `user://tools_saves/` now; a scene of your own that takes pictures needs `--own-saves`, or it plays
with your real saves. To take the sample's rooms: `git checkout engine-1.15.0 -- game/rooms`.

## 1.14.0

- **Ziplines** (`docs/ENGINE.md` §4.12, §10.13): a cable from here to there, on any storey, one way or both. Shoot while you ride, kick
  whoever's in the way, leap off with all your speed. A switch can give it power. Enemies, bots, NPCs and companions ride along.
- **A grapple hook.** Points in a level pull you up to a ledge or let you swing over a gap; they light up when you can reach them. With
  `"grapple": "all"` it bites into any wall as well, and pulls light enemies to you. By game, by character or as an upgrade.
- **In the editor** (§11.5): both under Terrain, *Ropes & hooks*. T and one click say where a zipline ends, and the line is red while
  something's in its way. The validator names points nobody can use and says why, and the level report rides and swings on its way.
- The sample has a mission of it, **Cableway**, three more rooms (cable hall, hook ledge, swing gap) and the upgrade *Barbed hook*.
- **Fixed: `progress_test`, `longlevel_test` and `--check-build` wrote to the player's own `campaign.dat` and `progress.dat` and deleted them**
  (since 1.8.0). `Campaign.reload()` and `Progress.reload()` never ran: every script has a `reload()` of its own, and that one put
  the path back to the real file. They're called `read_again()` now, and `check_scripts` refuses such names. Tests and
  `--autoshot` pictures keep to files of their own from the start, `user://tools_*.dat`.
- Fixed: enemies who came running let go of a ladder a few times before they climbed it. Online, somebody on a ladder was shown standing. What glows at the bottom of a pit no longer takes shadows, so mist looks like mist.
- New: the character `\`, sidecar `props` rows with `grapple`, `MOVEMENT` values `grapple` and `grapple_reach`, the action and button
  `grapple`, sounds `zip`, `hook` and `hook_bite`, `zipline` and `hook` for tutorial prompts, the editor flag `--select-prop`, `rope_test`.

**For your game:** check `game/defs/level_chars.gd` for a `\`, and `game/defs/settings.gd` for an action called `grapple`: both are the
engine's now, so give yours another one. Every character can use grapple points from the start, and there are none until you hang some up;
`"grapple": "none"` in `MOVEMENT` rules them out. Code of your own that calls `Campaign.reload()` or `Progress.reload()` has to call
`read_again()`: do this one, the old name still runs and does the wrong thing. `LevelEditor.light_height()` is now `hang_height()`. If you ran the
tests of 1.8.0 to 1.13.0 on the computer you play your game on, finished campaign missions, experience and upgrades of missions played
outside the story may be gone there. Players who only have your exported game never ran them. To take the sample's rooms: `git checkout engine-1.14.0 -- game/rooms`.

## 1.13.0

- **Switches** (`docs/ENGINE.md` §10.11): levers, buttons, pressure plates and targets to shoot. They work doors, platforms, elevators,
  lights, spikes, tripwires, jump pads, terminals, pickups and the exit, on any storey, for good or for a few seconds. Terminals, triggers,
  enemies who die and areas that are cleared can work things as well, and a clock can do it by itself.
- **Moving platforms** (§10.12): there and back, round and round, called by a switch, or a lift that goes when you step on. Also
  floor that crumbles, platforms that come and go, and steps that float. Companions ride along.
- **Pits**, and falls that are fair: whoever falls is back where they last stood, for a little health. Enemies you kick over the edge
  are gone. Enemies, bots and companions look where they step.
- **Jumps you nearly make**: a player who falls just short of an edge pulls themselves up (§4.7).
- **Gates**: bars that lift, which you can see and shoot through.
- **In the editor** (§11.5): N connects a switch to what it works with two clicks, T draws a platform's route. Lines in the
  wire's colour show what belongs together. The validator finds switches that work nothing and gates nothing opens, and the
  level report rides platforms and throws switches on its way.
- The sample has a mission of it, **Switchyard**, and five more rooms: lever and gate, chasm, crumbling bridge, lift platform, timed run.
- Fixed: bots and companions no longer dodge-roll by accident when they stop and start, which took them over edges; what stands
  in a room you're about to paste no longer disappears behind its own see-through walls; the level report counts a
  radio row's wave as something happening.
- New: the characters `` ` ``, `"` and `)`, cell options `wire`, `on` and `any`, sidecar `clocks`, `wires`, `pit` and `falls`, the objective
  `switch`, `wire` on radio rows, objectives and areas, the radio event `switch:<wire>`, the dialogue action `wire`, theme rows `pit` and
  `platform`, the movement value `ledge`, `GridLevel.wires` and `falls`, `platform_test`.

**For your game:** check `game/defs/level_chars.gd`: if one of your own letters is `` ` ``, `"` or `)`, the engine now refuses it, so give
that thing another one, in the table and in your levels. Any letter works, also `é` or `ж`. Players catch edges they nearly made now, in
every level; `"ledge": "none"` in `MOVEMENT` brings the old way back. Whoever falls out of a level is put back; before, they fell
for ever. To take the sample's rooms: `git checkout engine-1.13.0 -- game/rooms`.

## 1.12.0

- **Copy, move and paste in the level editor** (`docs/ENGINE.md` §11.4): drag a rectangle with the select tool, then Ctrl+C,
  Ctrl+X, Ctrl+V, Ctrl+D, or G to move it. Everything in it comes along: storeys, options, props, lights, areas, marks. It pastes into
  other levels too.
- **You see it in 3D before it lands.** What's in your hand stands in the level, see-through, and you can turn, mirror, nudge
  and walk round it. Nothing changes until you drop it, and one undo takes it back.
- **Saved rooms** (§11.4): any piece can be saved as a room and is then in the palette with a picture of itself. The sample
  brings seven: guard post, locked-in fight, storeroom, office, bunk room, stairwell, elevator hall. A new game starts with three.
- Copying, turning and placing also work from scripts: `LevelPiece`.
- Fixed: in the editor, letting go of the mouse over a panel no longer leaves a rectangle hanging, Ctrl with a letter no longer
  moves the camera, and the arrow and label of somebody a preview replaces go with them. `gameplay_test` no longer fails now
  and then on a busy computer.
- New: `"mode": "room"`, `group` and `about` in a sidecar, `PATHS` `"rooms"`, `LevelData.storey_on_top()`, the editor flags `--box`,
  `--lift`, `--paste`, `--held`, `--turn` and `--save-room`.

**For your game:** nothing has to change. Rooms you save go to `game/rooms/`, which is made when you save the first one; builds
include it as long as the presets still have `game/*.txt` and `game/*.json` in their filters. To take the sample's rooms:
`git checkout engine-1.12.0 -- game/rooms`; those with enemies and furniture use the sample's letters, so look through them
if you've changed `level_chars.gd`. Engine code of your own that calls `LevelEditor.pan_keys()` now has to say whether the
arrows count.

## 1.11.0

- **Directions that don't play the game for you** (`docs/ENGINE.md` §13.8): a key to get your bearings says which way, which
  floor and about how far, and puts a wide ring on the map for a while. What you've laid eyes on stays on it. The setting
  goes from none to exact markers. No trail on the floor in any of them.
- **A map of what you've seen** (§13.8): the minimap draws only the rooms you've looked into, walls and shut doors hide the rest.
  New: a big map (M) with every storey, enemies while you see them, a setting for the whole floor or none.
- **Help with aiming on a controller** (§13.9): the stick slows and settles over a body, raising your sights turns you to
  somebody close by, and heads stay up to you. Four strengths, never on the mouse, and no shot is ever bent. The stick
  turns faster when held all the way over, and controllers rumble.
- **Difficulty for missions** (§13.10): Easy, Normal, Hard, Brutal, or six sliders of your own: damage, health, aim, reactions,
  wave sizes and ammunition. In the menu, in the settings, in the middle of a mission and after a defeat.
- **Fixed: the editor's Level settings** ran off the bottom of the window, with the Apply button out of reach. It scrolls now,
  and has the level's map and directions.
- The minimap used to show the whole floor and every enemy on it. It's now what you've seen; the setting brings the floor back.
- Keys: T gets your bearings and M opens the map in missions. The controller's View button does the bearings in missions
  and the inventory in the hub; the map and the quest log are in the pause menu too.
- New: `at`, `area` and `guide` on objectives, `guide` and `map` in a level's sidecar, `map` on radio rows, `"when": "lost"` for
  tutorial prompts, `ObjectiveBase.spots()`, `DIFFICULTIES` in `game/defs/settings.gd`, `Difficulty.of(part)`, `Rumble.play()`,
  the group `aim_target`, `assist_test`.

**For your game:** nothing has to change; Normal plays as before. Validate your levels once in the editor: it names each `event`
objective the game can't give directions to, and `"at": [x, y, storey]` or `"guide": "none"` settles it. An objective script
of your own can override `spots()`. If you use T or M for an action of your own in missions, `settings_test` reports the clash:
move yours, or put `bearings` or `map` in `HIDDEN_ACTIONS`. To remind players who get lost of the key, add the
row `lost` from `game/defs/hints.gd` to yours. A `difficulty` setting of your own stays as it is.

## 1.10.0

- **Elevators are elevators** (`docs/ENGINE.md` §10.10): a closed car with doors on every storey it stops at, a panel to
  pick the floor, a sign that says where it is, basements, named floors, floors that want a keycard, express lifts that pass
  some by. Companions, escorts and followers step in with you, enemies ride them if the level lets them, bots always,
  and online everybody sees the same car. New sample mission: the High Rise.
- **The level editor shows what you're about to place** (§11.2): everything in the palette stands see-through under the
  cursor first, built the way the game builds it. A ramp shows its hole and landing, a dragged rectangle all of itself,
  and when a door or window goes into a wall, that wall steps out of the picture meanwhile.
- The editor draws doors, windows, breakable walls, jump pads, pickups, lamps, hazards and elevators as they are in the
  game. Until now most of them were a post with a letter, or nothing at all. The palette's pictures too.
- Enemies, companions and bots find elevators by the same paths as stairs and ladders (`GridLevel.RIDE`).
- **Fixed: messages piling up.** After every new scene, notices such as a quest's next step were shown once more than
  before, and a mission's `collect` objective went on counting in the missions after it.
- New: `basements`, `storey_names` and `elevators` in a level's sidecar, `doors`, `stop`, `lock`, `speed` and `elevator`
  as options of an `E` cell, `elevator` colours in a theme, the story event `elevator`, `terrain_test --only=<parts>`.

**For your game:** every `E` column is a car with doors now. It works out by itself which sides open, from where there's
floor beside it, so most levels need nothing; look at yours once. If one should stay the bare platform it was, give any of
its cells the option `"elevator": "platform"`, or the whole level `"elevators": "platform"`. If you connected your own code
to `Story`, `Life`, `Game` or `Net` with a `func()` written in place, use a method instead: those stay connected after the
node is gone, which was the bug above.

## 1.9.0

- **Experience and upgrades** (`docs/ENGINE.md` §7.10): kills, objectives and missions earn experience, levels give
  points, and points buy whatever your table says: health, speed, weapon and ability numbers, new weapons, perks.
- **Boss phases and special moves** (§7.12): slam, charge, leap, barrage, volley and summon, each with a warning on
  the ground, for any enemy; bosses that change name, colour, weapon, speed and moves as they lose health, call a
  wave and hide behind it.
- **Companions who fight** (§7.11): any playable character can come along, by the level or by joining in the story.
  They take orders, go down, and get helped up.
- **Tutorial prompts** (§13.7): shown in the right place or situation, with the player's own keys, until they've
  done it once. A setting turns them off.
- **Ladders and water** (§4.11, §10.9): new level characters `|` (ladder), `'` (shallow) and `/` (deep). Wading, swimming,
  diving, breath, currents, flooded tunnels, enemies that drown, and water in both art styles. Enemies, companions
  and bots use ladders.
- New tests: `fights_test`, `progress_test`, `terrain_test`. New sample mission: the Waterworks, with all of it.
- `--wait` counts from the first picture, so a slow start no longer gives a black screenshot.
- **Fixed: taking in an update** could stop with *path is unmerged* and leave conflict marks in `game/`, whenever the
  engine had changed a sample file that the game no longer has. `docs/UPDATING.md` §2 and `engine_update` have new
  commands for it. **The tool in 1.8.0 still prints the old one,** so follow the guide for this update; if you're stuck
  halfway, its last two commands get you out.

**New tables:** `upgrades`, `companions`, `hints`. `engine_update -- --add` puts empty ones in place; empty, they
change nothing.

**For your game:** if your own `level_chars.gd` uses `|`, `'` or `/`, pick other characters (the engine
says so when it starts, and leaves yours out) and replace them in your levels. The key G is now `command`, listed
only when you have companions; if you use G for something of your own, give `command` another key in
`game/defs/settings.gd`. Bosses are as they were until their rows have `moves` or `phases`.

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
