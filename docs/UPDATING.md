# Taking in a newer engine

Your game keeps the engine's history, so a newer engine is a git merge. What you made stays as it is: the
engine lives in `forge/`, your game in `game/`.

1. [Is there a newer one?](#1-is-there-a-newer-one)
2. [Take it in](#2-take-it-in)
3. [Finish and check](#3-finish-and-check)
4. [Getting new sample content](#4-getting-new-sample-content)
5. [If the merge says the histories are unrelated](#5-if-the-merge-says-the-histories-are-unrelated)
6. [For whoever looks after the engine: a new version](#6-for-whoever-looks-after-the-engine-a-new-version)

**With a coding agent,** say: *"Read https://github.com/OgBertCo/BertForge/blob/main/docs/UPDATING.md and take the
newest engine into my game."* It's a good job for one, above all when you changed engine files yourself.

---

## 1. Is there a newer one?

```
godot --headless --path . res://forge/tools/engine_update.tscn
```

It only looks. It says which version you're on, whether there's a newer one, which engine files you changed
yourself (the only places in `forge/` where an update can clash), and what the engine can do that your
manifest doesn't use.

What each version brought, and what's worth doing afterwards: [`CHANGELOG.md`](../CHANGELOG.md).

**No such tool?** Then your game is from before 1.8.0. Go straight to §2; it comes with the update.

---

## 2. Take it in

Commit your own work first. `git status` has to say there's nothing to commit.

Does `git remote` list `engine`? If not, add it once, for updates only:

```
git remote add engine https://github.com/OgBertCo/BertForge.git
git remote set-url --push engine games-do-not-push-to-the-engine
```

Then, with the version you want in place of `1.8.0`:

```
git fetch engine --tags
git merge --no-commit --no-ff engine-1.8.0
git rm -rfq game README.md
git checkout HEAD -- game README.md
```

- The **merge** brings the changes in and stops before committing. It will probably talk about conflicts;
  that's expected.
- The **rm** takes out `game/` and the README as the merge left them, with every conflict about sample files.
  The **checkout** puts yours back exactly as they were in your last commit. Run them right after each other.

(The tool in 1.8.0 prints a `git restore` line instead of these two. It can stop with *path is unmerged*;
then just run these two.)

See what's left:

```
git diff --name-only --diff-filter=U
```

**Nothing listed:** go on to §3. **A file is listed:** you and the engine both changed it.

- You never meant to change it, or don't need your change any more: take the engine's version.
  ```
  git checkout --theirs -- docs/ENGINE.md
  git add docs/ENGINE.md
  ```
- You did: open it, look for `<<<<<<<`, keep what you need of both sides, remove the markers, then
  `git add` it. If both sides wrote the same function anew, only one of the two can stay. In `project.godot`
  keep your name and icon, and every line of the engine's.

To drop the whole thing and be back where you were: `git merge --abort`.

---

## 3. Finish and check

```
git commit -m "Take in BERT-FORGE 1.8.0"
godot --headless --path . --import
godot --headless --path . res://forge/tools/engine_update.tscn -- --add
godot --headless --path . --import
```

`--add` gives the game an empty table for everything new, and names it in the manifest. It doesn't touch a
table you have. Leave it out if you'd rather add them one by one: the game runs without them.

Then the checks. The first two take seconds and find most problems:

```
godot --headless --path . res://forge/tools/check_scripts.tscn
godot --headless --path . -- --check-build
```

All of them: `docs/SHIPPING.md` §2. Read **For your game** in the changelog for every version you skipped, play
a level, commit, and push to your own repository as always.

---

## 4. Getting new sample content

§2 leaves the engine's new sample levels, characters and tables out. To look at one, read it on GitHub, or
keep a second clone of the engine next to your game and play it there. To take a file into your game:

```
git checkout engine-1.8.0 -- game/levels/night_freight.txt game/levels/night_freight.json
```

Don't do that with a table you have rows in (`game/defs/weapons.gd` and so on): it replaces the whole file. Copy
the rows you want by hand:

```
git show engine-1.8.0:game/defs/weapons.gd
```

---

## 5. If the merge says the histories are unrelated

The game was started from a ZIP file or a copy without git history, so git can't tell your changes from the
engine's. Take the engine's files over whole. **Your own changes inside `forge/` are lost this way,** so look
for them first (`git log -- forge`):

```
git checkout engine-1.8.0 -- forge docs .github CHANGELOG.md CLAUDE.md AGENTS.md FORK_WITH_CLAUDE.md
```

Compare `project.godot` and `export_presets.cfg` by hand (`git show engine-1.8.0:project.godot`), then go on with §3.

---

## 6. For whoever looks after the engine: a new version

1. Raise `VERSION` in `forge/version.gd`: the last number for fixes, the middle one for something new, the
   first when a game has to change something.
2. Add it to the top of `CHANGELOG.md`, with **For your game** whenever there's something to do. Changes to
   `game/scenes/` belong there too: a game keeps its own copies of those.
3. If the engine reads a new table or path, add it to `forge/starter/game/` (the table with an example in a
   comment, the manifest with its line): that's where `new_game` and `engine_update` get them.
4. New or changed texts: `godot --headless --path . res://forge/tools/lang.tscn -- --update`, then translate what's empty or marked
   `fuzzy` in `forge/lang/` and `game/lang/` (`--missing` lists it, §13.12 in `docs/ENGINE.md`).
5. Run the checks, commit, then tag it and push both:
   ```
   git tag engine-1.8.0
   git push origin main engine-1.8.0
   ```
   The tags start with `engine-`, not `v`: a tag like `v1.0.0` is a release of a game, and starts a build.
