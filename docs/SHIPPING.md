# Shipping a game made with BERT-FORGE

From a copy of the engine to a build other people can play: a GitHub repository of the game's own,
checks that run on every push, and builds made for you.

1. [The game's own repository](#1-the-games-own-repository)
2. [Checks on every push](#2-checks-on-every-push)
3. [Builds made by GitHub](#3-builds-made-by-github)
4. [Building on your own computer](#4-building-on-your-own-computer)
5. [Before you hand it out](#5-before-you-hand-it-out)
6. [Other platforms](#6-other-platforms)
7. [Taking in a newer engine](#7-taking-in-a-newer-engine)
8. [When something goes wrong](#8-when-something-goes-wrong)

---

## 1. The game's own repository

**A game is never pushed to the engine's repository.** Everything about it, commits, branches, tags,
issues, pull requests and releases, belongs in a repository of its own.

| This folder is... | How to tell | It's pushed to |
|---|---|---|
| **a game** made with the engine | it has a `GAME_DESIGN.md`, or a `TITLE` of its own in `game/game_manifest.gd` | the game's own repository |
| **the engine** itself | neither of those | `OgBertCo/BertForge`, by its owner |

A fresh copy of the engine still points at the engine's repository, so do this **before the game's
first commit**. In the game's folder:

```
git remote rename origin engine
git remote set-url --push engine games-do-not-push-to-the-engine
```

The first line keeps the engine under the name `engine`, for updates (§7). The second swaps the
address used for pushing for one that doesn't exist, so a push there fails even for somebody who is
allowed to make one.

Then make the game's repository and send the game there. With the
[GitHub CLI](https://cli.github.com), signed in to your own account:

```
gh repo create my-game --private --source=. --remote=origin --push
gh repo set-default <you>/my-game
```

(The second line matters: `gh` chooses a repository by itself otherwise, and can send the game's issues, pull
requests and releases to the engine's.)
Or make an empty repository on github.com, with no README or licence in it, and then:

```
git remote add origin https://github.com/<you>/my-game.git
git push -u origin main
```

See that it's right, now and whenever you're in doubt:

```
godot --headless --path . res://forge/tools/repo_check.tscn
```

`repo check: PASS` means nothing here can reach the engine's repository. If something still can, it
fails and prints the commands that put it right. It's one of the checks in §2 as well.

**Good to know**

- Skip GitHub's **Fork** button for a game. A fork stays tied to the original: GitHub and `gh` offer
  to send its pull requests there, and a fork of a public repository can't be made private.
- Replace `README.md` with one about your game. Keep `LICENSE`: the MIT licence asks for its text to
  stay with the engine's code.
- A game that stays on your computer needs no repository. Run the first two commands anyway.

---

## 2. Checks on every push

`.github/workflows/checks.yml` runs the project's checks on GitHub for every push to `main` and every
pull request. A copy of the engine brings it along, and it works on whichever repository it's in.
There's nothing to set up. Results are under **Actions** on the repository's page.

| Group | What it runs |
|---|---|
| `project` | every script compiles, the repository check, generated levels, data tables and story, the editor, and **the packed game** (below) |
| `play` | hazards, movement, weapons, abilities, enemies |
| `more` | special moves and boss phases, companions, upgrades, tutorial prompts, sneaking, weather and survival, hills and maps made to order, vehicles, Exoframes and levels out in space, ladders and water, elevators, switches |
| `menus` | settings and keys, menus with a controller, directions and the map, aim help, difficulty, the drawn art style, cutscenes |
| `levels` | areas, checkpoints, campaigns, four long missions walked from start to finish |
| `together` | endless waves, matches, Capture the Flag and the battle royale, and two copies of the game playing together over the network |
| `starter` | only in the engine's own repository: makes a new game from it, takes a newer engine into that, and checks the result. In a game it does nothing |

The same on your own computer (on Windows, in Git Bash):

```
GODOT=/path/to/godot bash .github/run_checks.sh            # everything
GODOT=/path/to/godot bash .github/run_checks.sh project    # one group
```

**There's no screen on GitHub,** so nine checks that need a picture or a window (is the blood visible
on the floor, is the mouse captured...) are left out there and listed as `SKIP`. Run
`americano_test`, `cutscene_test`, `settings_test` and `menu_test` in a window before a release:
`godot --path . res://forge/tools/<name>.tscn`.

**The packed game.** A file that Godot doesn't pack is the classic way for an export to break: it
works in the editor, and levels or models are missing in the build. So the checks pack the game with
each export preset, start it away from the project's folder, and look for every table, level, model,
script and icon the tables name. Then they run the menu, a mission, the hub and an arena.

**What it costs.** GitHub doesn't charge for these machines in public repositories. Private ones have
a monthly allowance of minutes, and each group counts as a job; GitHub's billing page has the
current numbers. To use fewer, take the `push:` lines out of `checks.yml` and start it by hand.

Parts of the checks walk through the sample's levels and people. A game that doesn't have those gets a `SKIP` line
for each, and can point them at its own (`FORK_WITH_CLAUDE.md` §1.2).

---

## 3. Builds made by GitHub

`.github/workflows/build.yml` builds the game for Windows and Linux, starts each build on its own
system to see that it runs (`--check-build`, below), and packs them up.

- **A build to try:** on GitHub, **Actions → Build → Run workflow**. The files are at the bottom of
  the run's page for two weeks.
- **A release:** put a version on a commit whose checks are green, and push it:
  ```
  git tag v1.0.0
  git push origin v1.0.0
  ```
  That makes a **draft** release with both builds attached. Only people who can write to the
  repository see it until you look it over and press **Publish**.

The builds go to the repository the workflow runs in and nowhere else. They're named after
`config/name` in `project.godot`.

**Checking a build.** Any build can look itself over:

```
MyGame.exe --headless --log-file check.txt -- --check-build
```

The last line of `check.txt` says how many checks failed. It never touches the player's saves or settings.

---

## 4. Building on your own computer

1. **Once:** in Godot, **Editor → Manage Export Templates → Download and Install**. It's a download of
   more than 1 GB, and it has to match your version of Godot exactly.
2. **Project → Export**, choose **Windows** or **Linux**, then **Export Project**. For players, switch
   *Export With Debug* off. Or from a terminal (the folder has to exist):
   ```
   godot --headless --path . --export-release Windows dist/windows/MyGame.exe
   ```
3. Start the build from another folder, and run `--check-build` on it.

`dist/` is ignored by git. The presets are in `export_presets.cfg`, which belongs in the repository;
passwords and signing keys don't go in there (Godot keeps those in `.godot/`, which git ignores).

**Files the game reads itself.** Godot packs scenes, scripts, pictures and sounds by itself. Models
(`.vox`), rigs and levels (`.json`, `.txt`) are only packed because the presets name them, in
*Resources → Filters to export*: `game/*.vox, game/*.json, game/*.txt`. If your game reads another
kind of file, or you rename `game/`, change that line **in every preset**. In code, read such files
with `FileAccess` from `res://` and write only to `user://`: a build can't write to its own files.
Translations (`.po`) are packed without being named. A game in Japanese, Chinese or Thai needs `include_text_server_data` in the project settings
(it's on), or the build can't break those lines; `--check-build` looks after that.

---

## 5. Before you hand it out

- [ ] **Name:** `config/name` in `project.godot`. It's the window's title and the name of the folder
      with players' saves, so settle it before the first release: with a new name, old saves aren't found.
      Leaving it at `Bert-Forge` would share a folder with the engine's sample and every other game that did.
- [ ] **Icon:** `icon.svg`.
- [ ] **Titles:** `TITLE` and `SUBTITLE` in `game/game_manifest.gd`.
- [ ] **Languages:** `lang.tscn` finds no problems, and somebody who speaks each language has read it. Without files in
      `game/lang/` the game is in its own language only (`docs/ENGINE.md` §13.12).
- [ ] **Sample content** you've replaced is gone (`FORK_WITH_CLAUDE.md` Part 5).
- [ ] **The menu** shows what players should have. The level editor (**Create**) and **Scenes** are pages in
      `forge/ui/main_menu.gd`. In a build, the editor saves levels to the player's own folder.
- [ ] **Developer keys** work in builds too: F3 frame rate, F7 / F8 game speed, F12 screenshot
      (`forge/core/game.gd`).
- [ ] **Licences:** `LICENSE` (the engine's, MIT) and Godot's own notices come with the game. The
      workflow puts them next to it; do the same with builds you make yourself, or show them in your credits.
      Add the licences of any fonts, sounds or models you brought in.
- [ ] **All checks pass**, the four windowed ones too (§2).
- [ ] **Somebody else has played the build** on a computer that has never had Godot on it.

Windows warns about programs that aren't signed ("Windows protected your PC"). Players can go on with
*More info → Run anyway*. Signing takes a certificate that you buy; the preset has a section for it.

---

**Recordings and their licences.** Before a sound or a piece of music goes into a repository others can read, look at what its licence allows. Many shops, and
most services that generate audio, let you use a file *in a game* but not hand the file itself on, and a public repository does just that. Such files go into
`game/assets/local/sfx/` and `game/assets/local/music/`. They work like those in `game/assets/sfx/` and end up in the builds you make on this computer, but
git ignores the folder, and `repo_check` fails if one of them got into a commit after all. (GitHub's builds don't have them, for the same reason: build at home, §4, or
keep the game's repository private and put them in `game/assets/sfx/`.)

## 6. Other platforms

Only Windows and Linux builds are set up and checked. **None of these has been tried with this engine:**

- **macOS:** add a preset, turn on *Rendering → Textures → VRAM Compression → Import ETC2 ASTC* in the
  project settings, and have the macOS template installed. For other people to open the game without a
  fight, it has to be signed and notarised with an Apple developer account.
- **Web:** Godot's web builds only have the Compatibility renderer. This engine uses Forward+, and
  the look of levels, decals and ink would need work.
- **Android and iOS:** no touch controls, and the same questions about the renderer.
- **Steam Deck:** the Linux build and the controller menus are made for this kind of machine.

---

## 7. Taking in a newer engine

The game keeps the engine's history, so a newer engine is a merge that leaves `game/` as it is. Is there one?

```
godot --headless --path . res://forge/tools/engine_update.tscn
```

The steps: [`UPDATING.md`](UPDATING.md). What each version brought: [`CHANGELOG.md`](../CHANGELOG.md).

Found a bug in the engine itself? Report it at `OgBertCo/BertForge`, with nothing of your game in
it. An agent does that only when you ask for it.

---

## 8. When something goes wrong

| What you see | Why, and what to do |
|---|---|
| `'games-do-not-push-to-the-engine' does not appear to be a git repository` | The lock from §1 at work: that push would have gone to the engine. Give the game its own `origin`, then `git push -u origin main`. |
| `refusing to allow an OAuth App to create or update workflow` | Your sign-in to GitHub may not change workflows yet. Run `gh auth refresh -h github.com -s workflow`, then push again. |
| Nothing appears under **Actions** | Actions are off for the repository: **Settings → Actions → General**. |
| `No export template found` | The templates aren't installed, or are for another version (§4). |
| It works in Godot, but levels or models are missing in the build | A kind of file that isn't packed (§4). `--check-build` names what's missing. |
| A check fails on GitHub only | Read the lines under `FAILED` in its log. File names count capitals there: `Nova.vox` and `nova.vox` are two files. |
| The release already exists | A tag makes one release. Delete the draft on GitHub, or use a new version. |

**A newer Godot:** change the version and the two checksums in `.github/actions/godot/action.yml`.
