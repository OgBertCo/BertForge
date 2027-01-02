#!/usr/bin/env bash
# The project's checks without a screen, as GitHub runs them (docs/SHIPPING.md §2):
#   GODOT=/path/to/godot bash .github/run_checks.sh [project|play|more|menus|levels|together|starter ...]     (no name: all of them)
# A check passes when it exits with 0 and no script broke on the way.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
logs="$(mktemp -d)"
failed=0

check() {                       # check <name> <seconds at most> <arguments for Godot...>
	local name="$1" limit="$2" log="$logs/$1.log" from=$SECONDS code=0
	shift 2
	timeout "$limit" "$GODOT" --headless "$@" > "$log" 2>&1 || code=$?
	if [ $code -eq 0 ] && ! grep -q "SCRIPT ERROR" "$log"; then
		printf 'ok      %-14s %3ds  %s\n' "$name" $((SECONDS - from)) "$(grep -E '[0-9]+ failed|with problems|self-test|repo check|^texts: ' "$log" | tail -1 | cut -c1-150)"
		grep "^SKIP" "$log" | sed 's/^/          /'
		return
	fi
	failed=$((failed + 1))
	[ $code -eq 124 ] && echo "        $name didn't finish in $limit seconds"
	printf 'FAILED  %-14s %3ds  exit code %s\n' "$name" $((SECONDS - from)) "$code"
	grep -E -A6 "^FAIL|SCRIPT ERROR" "$log" | head -60 | sed 's/^/        /'
	echo "        ... the end of its output:"
	tail -25 "$log" | sed 's/^/        /'
	[ -n "${GITHUB_ACTIONS:-}" ] && echo "::error title=$name::$(grep -m1 -E '^FAIL|SCRIPT ERROR' "$log" || echo "exit code $code")"
}

tool() { check "$1" "$2" --path . "res://forge/tools/$3.tscn" "${@:4}"; }

# What a player would get: the game packed by each export preset, started away from the project's folder.
packed() {
	local preset
	while read -r preset; do
		if ! "$GODOT" --headless --path . --export-pack "$preset" "$logs/$preset.pck" > "$logs/pack.log" 2>&1; then
			cat "$logs/pack.log"
		fi
		cd "$logs" || exit 1
		check "packed-$preset" 120 --main-pack "$logs/$preset.pck" -- --check-build
		cd - > /dev/null || exit 1
	done < <(sed -n 's/^name="\(.*\)"/\1/p' export_presets.cfg)
}

# Takes a newer engine into a game with the very commands engine_update prints (docs/UPDATING.md §2). In that
# engine every sample file has changed, those the game rewrote and those it doesn't have any more.
update() {                      # update <the game's folder>
	local to="$1" newer="$logs/newer" log="$logs/update.log" at
	git clone -q . "$newer"
	for at in "$to" "$newer"; do git -C "$at" config user.name checks; git -C "$at" config user.email checks@localhost; done
	(
		cd "$newer" || exit 1
		git ls-files game README.md | grep -E '\.(gd|txt|json|tscn|md)$' | while read -r f; do echo >> "$f"; done
		echo "# new" > game/defs/brand_new.gd
		sed -i 's/^const VERSION := .*/const VERSION := "99.0.0"/' forge/version.gd
		git add -A; git commit -qm "A newer engine"; git tag engine-99.0.0
	)
	(
		cd "$to" || exit 1
		git add -A; git commit -qm "A game"
		git remote remove engine; git remote add engine "$newer"
		"$GODOT" --headless --path . res://forge/tools/engine_update.tscn | tr -d '\r' | grep '^  git ' > "$logs/update.sh"
		bash -x "$logs/update.sh"
		grep -q 99.0.0 forge/version.gd && [ -z "$(git status --porcelain game README.md)" ] \
			&& [ -z "$(git diff --name-only --diff-filter=U)" ] && git commit -qm "Take in the newer engine"
	) > "$log" 2>&1
	if [ $? -eq 0 ]; then
		echo "ok      update               a newer engine goes in, and the game's own files stay as they were"
		return
	fi
	failed=$((failed + 1))
	echo "FAILED  update               taking a newer engine into a game (docs/UPDATING.md §2):"
	tail -30 "$log" | sed 's/^/        /'
}

# Can a new game still be made from the engine (forge/tools/new_game.gd), and does it pass its own checks?
starter() {
	if [ -f GAME_DESIGN.md ]; then
		echo "skipped starter        this is a game; only the engine makes new ones"
		return
	fi
	local to="$logs/new-game"
	git clone -q . "$to" && "$GODOT" --headless --path "$to" --import > "$logs/import.log" 2>&1
	check new-game 240 --path "$to" res://forge/tools/new_game.tscn -- --name="New Game"
	update "$to"
	bash "$to/.github/run_checks.sh" project play more menus together | sed "s/^/  /"
	[ "${PIPESTATUS[0]}" -eq 0 ] || failed=$((failed + 1))
}

group() {
	case "$1" in
		project)
			tool scripts 120 check_scripts
			tool repository 60 repo_check
			tool translations 90 lang
			tool procgen 300 procgen_test
			tool systems 120 systems_test
			check editor 120 --path . res://game/scenes/level_editor.tscn -- --editor-test
			packed ;;
		play)
			tool hazard 240 hazard_test
			tool gameplay 420 gameplay_test ;;
		more)
			tool fights 300 fights_test
			tool progress 240 progress_test
			tool stealth 300 stealth_test
			tool weather 240 weather_test
			tool land 240 land_test
			tool vehicles 300 vehicle_test
			tool space 300 space_test
			tool terrain 300 terrain_test -- --only=ladders,water,flooded,mission
			tool elevators 300 terrain_test -- --only=elevators,riders,tower
			tool switches 240 platform_test -- --only=wires,switches,platforms,lifts,reach ;;
		menus)
			tool settings 180 settings_test
			tool saves 120 saves_test
			tool menu 180 menu_test
			tool assist 240 assist_test
			tool languages 180 lang_test
			tool colours 120 palette_test
			tool sound 180 sound_test
			tool americano 120 americano_test
			tool cutscene 300 cutscene_test
			tool ropes 300 rope_test ;;
		levels)
			tool longlevel 480 longlevel_test
			tool platforms 420 platform_test -- --only=routes,crumbling,falls,jumps,others,mission ;;
		together)
			tool waves 300 waves_test -- --only=lineup,rounds,shop,bench,trap,points,game,music,recover,down
			tool wavemaps 300 waves_test -- --only=boards,mends,helpers,boons,goals,heap,sample
			tool matches 300 match_test
			tool royale 420 royale_test
			tool online 420 net_test ;;
		starter)
			starter ;;
		*)
			echo "No checks called '$1'"
			failed=$((failed + 1)) ;;
	esac
}

for g in "${@:-project play more menus levels together starter}"; do
	for one in $g; do group "$one"; done
done
echo
[ $failed -eq 0 ] && echo "All checks passed." || echo "$failed failed."
exit $((failed > 0))
