#!/usr/bin/env bash
# The project's checks without a screen, as GitHub runs them (docs/SHIPPING.md §2):
#   GODOT=/path/to/godot bash .github/run_checks.sh [project|play|menus|levels ...]     (no name: all of them)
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
		printf 'ok      %-14s %3ds  %s\n' "$name" $((SECONDS - from)) "$(grep -E '[0-9]+ failed|with problems|self-test|repo check' "$log" | tail -1 | cut -c1-150)"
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

group() {
	case "$1" in
		project)
			tool scripts 120 check_scripts
			tool repository 60 repo_check
			tool procgen 300 procgen_test
			tool systems 120 systems_test
			check editor 120 --path . res://game/scenes/level_editor.tscn -- --editor-test
			packed ;;
		play)
			tool hazard 240 hazard_test
			tool gameplay 420 gameplay_test ;;
		menus)
			tool settings 180 settings_test
			tool menu 180 menu_test
			tool americano 120 americano_test
			tool cutscene 300 cutscene_test ;;
		levels)
			tool longlevel 480 longlevel_test ;;
		*)
			echo "No checks called '$1'"
			failed=$((failed + 1)) ;;
	esac
}

for g in "${@:-project play menus levels}"; do
	for one in $g; do group "$one"; done
done
echo
[ $failed -eq 0 ] && echo "All checks passed." || echo "$failed failed."
exit $((failed > 0))
