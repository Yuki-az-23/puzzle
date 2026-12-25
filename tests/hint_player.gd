extends SceneTree
## Headless check of fairness rule F1: "following the in-game hints, turn
## after turn, wins the level", and does it with no more pieces than the
## stored line, so that a hint never costs a star or the "best".
##
## Usage (from the project folder; quote the path if it contains spaces):
##   godot --headless --path . --script res://tests/hint_player.gd
##   godot --headless --path . --script res://tests/hint_player.gd -- world_2
##   godot --headless --path . --script res://tests/hint_player.gd -- 10 --verbose
##   godot --headless --path . --script res://tests/hint_player.gd -- --scramble
##   godot --headless --path . --script res://tests/hint_player.gd -- --file user://draft.json
##
## Arguments after "--":
##   world_N, N, level_NN, --file PATH   which levels (default: all 64)
##   --verbose        print every hint, change and pulse of every level
##                    (a failing level always prints them)
##   --scramble       also spoil the board at the start of every turn (move,
##                    turn, remove and add operators at random) before asking
##                    for the first hint: the hints must still lead to a win
##   --seed N         the seed of that mess (default 1)
##   --late N         the player first pulses N waves with an untouched board
##                    (with --scramble: a randomly spoilt one each wave) and
##                    only then starts to follow the hints. Shows how
##                    much a level forgives. The hint may then say, truly,
##                    that no way to win is known: such a level is listed as
##                    LOST and is NOT counted as a failure. FAIL (counted) is
##                    only a hint that was followed and did not win.
##
## For every level a player that only follows hints plays it
## (tests/hint_follower.gd): it asks the hint, makes the one change shown,
## asks again, and pulses when the hint says nothing is left to change.
##
## Output, one line per level, then a summary:
##   L10 Balance Act   WIN   3 stars  score 2670  chaos 66.0 [30-70]  hints 10  changes 6  pieces 3 (best 3)
##   L10 Balance Act   FAIL  incomplete  0 stars  score 2380  chaos 74.0 [30-70]  wrong at turn 3: <why>
##   L10 Balance Act   LOST  incomplete  ...  (the hint itself said: no known way to win)
##       turn 1: Hint: row 8, column 6, a Kin facing right.  [place, route solution]
##       turn 1: pulse with Kin [5,5] down, ...: +330 points, 5 collected, 1 lost, chaos 55.0
##   === hint player: 64 won, 0 failed ===
## "chaos 66.0 [30-70]" is the final chaos and the equilibrium zone; "hints"
## counts the times the hint was asked, "changes" the changes made, "pieces"
## the most pieces on the board at a pulse, "best" the stored line's.
##
## Exit code = number of levels the hint-follower does not win (capped at
## 100; bad arguments = 100). A missing level file counts as a failure, and so
## does a level won with more pieces than the best (not with --scramble or
## --late, which spoil the board themselves). With --late, levels listed as
## LOST are not counted.

const LevelData := preload("res://src/levels/level_data.gd")
const LevelArgs := preload("res://tests/level_args.gd")
const HintFollower := preload("res://tests/hint_follower.gd")

const MAX_EXIT_CODE: int = 100
const USAGE: String = "usage: ... --script res://tests/hint_player.gd -- [world_N | N ...] [--file PATH] [--verbose] [--scramble] [--seed N] [--late N]"


func _initialize() -> void:
	var flag_names: Array[String] = ["--verbose", "--scramble"]
	var valued_names: Array[String] = ["--seed", "--late"]
	var parsed: Dictionary = LevelArgs.parse(OS.get_cmdline_user_args(), flag_names, valued_names)
	var seed_value: int = LevelArgs.int_value(parsed, "--seed", 1)
	var late: int = LevelArgs.int_value(parsed, "--late", 0)
	var errors: PackedStringArray = parsed["errors"]
	if not errors.is_empty():
		for message: String in errors:
			print("hint_player: %s" % message)
		print(USAGE)
		quit(MAX_EXIT_CODE)
		return
	var flags: Dictionary[String, bool] = parsed["flags"]
	var verbose: bool = flags.has("--verbose")
	var scramble: bool = flags.has("--scramble")

	print("")
	print("=== Equilibrium hint player (F1: following the hints wins)%s%s ===" % [
		" with a scrambled board every turn, seed %d" % seed_value if scramble else "",
		", hints followed from wave %d on" % (late + 1) if late > 0 else ""])
	var won: int = 0
	var lost: int = 0
	var failed: PackedStringArray = PackedStringArray()
	for entry: Dictionary in LevelArgs.entries(parsed):
		var label: String = entry["label"]
		var path: String = entry["path"]
		if not FileAccess.file_exists(path):
			failed.append(label)
			print("%s FAIL  missing file %s" % [label, path])
			continue
		var level: LevelData = LevelData.load_from_file(path)
		var report: Dictionary = HintFollower.play(level, {"scramble": scramble, "seed": seed_value, "late": late})
		for line: String in HintFollower.report_lines(report, verbose):
			print(line)
		if bool(report["won"]) and not scramble and late == 0 and int(report["pieces"]) > int(report["best"]):
			failed.append("%s (%d pieces, the best is %d)" % [label, int(report["pieces"]), int(report["best"])])
		elif bool(report["won"]):
			won += 1
		elif late > 0 and bool(report["told_lost"]):
			lost += 1
		else:
			failed.append(label)
	print("")
	print("=== hint player: %d won, %d failed%s ===" % [
		won, failed.size(), ", %d lost after the late start (the hint said so)" % lost if late > 0 else ""])
	if not failed.is_empty():
		print("Failing: %s" % ", ".join(failed))
	quit(mini(failed.size(), MAX_EXIT_CODE))
