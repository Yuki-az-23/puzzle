extends SceneTree
## Headless level verifier.
##
## Usage (from the project folder; quote the path if it contains spaces):
##   godot --headless --path . --script res://tests/verify_levels.gd
##   godot --headless --path . --script res://tests/verify_levels.gd -- world_2
##   godot --headless --path . --script res://tests/verify_levels.gd -- 7 8 12
##   godot --headless --path . --script res://tests/verify_levels.gd -- --trace 7
##   godot --headless --path . --script res://tests/verify_levels.gd -- --strict world_2
##   godot --headless --path . --script res://tests/verify_levels.gd -- --file user://draft.json
##
## Arguments after "--":
##   world_N            check the levels of world N (1-5)
##   N                  check level N (1-64; "level_07" is accepted too)
##   --trace N          check level N and print the full event log of its solution
##   --strict           a missing level file always counts as a failure
##   --file PATH        check a level file anywhere (res://, user:// or absolute)
##   --trace-file PATH  the same, and print the full event log of its solution
## With no level arguments all 64 levels are checked.
##
## For every level file it checks (see tests/level_verifier.gd):
##   1. the file validates with zero errors (and says the right level number);
##   2. playing the stored "solution" wins the level, every action being legal
##      (empty cell, operator in stock);
##   3. the solution's score reaches the level's 3_star threshold (not on a
##      level with "stars_by": "pieces", whose stars follow the pieces);
##   4. playing with NO operators at all does not win
##      (unless the level sets "allow_trivial": true);
##   5. ESCALATION (spec 15.12): keeping the solution's round-1 arrangement for
##      every round does not reach 3 stars (unless "allow_static": true,
##      level 1 only); skipped on a one-wave level, where that arrangement is
##      the solution ("static play: skipped (one wave)");
##   6. EVERY WAVE ASKS FOR A MOVE (spec 15.12, amended 2026-12-02): skipping
##      the solution's move before any one round (holding the round before's
##      arrangement for it) does not reach 3 stars. Printed as "every wave
##      asks for a move: yes" or "no, idle r2, r3"; "idle N" in the summary;
##   7. FEWEST PIECES (first-world design Part G): on a level with
##      "stars_by": "pieces", an exhaustive search (tests/piece_prover.gd,
##      at most 60 s a level) finds no win with fewer pieces than the stored
##      solution uses. Printed as "fewest pieces: best N proven (...)"; a
##      winner (printed as place actions), a time-out, more than one wave or
##      no stored solution is a FAILURE.
## It prints outcome, score, stars, per-turn scores and final chaos, every
## warning, every note ("note: ...", information only, such as a waiting
## Observer the stored solution never leaves with a mark, spec 15.29; a note
## never changes the exit code), and the exact reason for every failure
## ("FAILED: ...").
##
## Two escalation lines per level:
##   demand per round (particles/density/sources/colours[/chaos after pulse]):
##       r1 3/3/1/1 | r2 5/5/1/1 more | r3 4/4/2/2 new: blue, source 1 | r4 4/4/2/2 FLAT
##     each round after the first is tagged "new: ..." (a source or colour
##     emits for the first time), "more" (no total lower, one higher),
##     "shifted" (same totals, some source emits more), "tighter" (same wave,
##     higher chaos after the pulse in the solution's run) or FLAT (asks no
##     more than the round before: a warning). See tests/level_verifier.gd.
##   static play (round-1 arrangement kept): incomplete, score 230, 0 stars   re-planned rounds: 2 of 2
##     3 stars there is a FAILURE; a static win below 3 stars is a warning.
##     A one-wave level prints "static play: skipped (one wave: ...)".
## After all levels an "escalation summary" table repeats this, one line each.
##
## Exit code = number of failing levels (capped at 100; bad arguments = 100).
## A missing level file is reported as "missing". It counts as a failure when
## no level arguments were given (checking the whole game) or with --strict;
## otherwise it is only listed, so one world can be checked while the others
## are still being written.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const LevelVerifier := preload("res://tests/level_verifier.gd")

const DATA_DIR: String = "res://src/levels/data"
const MAX_EXIT_CODE: int = 100
const USAGE: String = "usage: ... --script res://tests/verify_levels.gd -- [--strict] [world_N | N ...] [--trace N] [--file PATH] [--trace-file PATH]"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var selected: Array[int] = []
	var trace_levels: Array[int] = []
	var files: PackedStringArray = PackedStringArray()
	var trace_files: PackedStringArray = PackedStringArray()
	var bad_args: PackedStringArray = PackedStringArray()
	var strict: bool = false

	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		if arg == "--strict":
			strict = true
		elif arg == "--trace":
			i += 1
			var trace_number: int = _level_number_from(args[i]) if i < args.size() else 0
			if trace_number == 0:
				bad_args.append("--trace needs a level number 1-%d" % GameTypes.LEVEL_COUNT)
			else:
				trace_levels.append(trace_number)
				if not selected.has(trace_number):
					selected.append(trace_number)
		elif arg == "--file" or arg == "--trace-file":
			i += 1
			if i >= args.size():
				bad_args.append("%s needs a file path" % arg)
			else:
				if not files.has(args[i]):
					files.append(args[i])
				if arg == "--trace-file":
					trace_files.append(args[i])
		elif arg.begins_with("world_"):
			var world_text: String = arg.trim_prefix("world_")
			var world: int = world_text.to_int() if world_text.is_valid_int() else 0
			if world < 1 or world > GameTypes.WORLD_COUNT:
				bad_args.append("unknown world '%s' (use world_1 ... world_%d)" % [arg, GameTypes.WORLD_COUNT])
			else:
				for n: int in GameTypes.levels_of_world(world):
					if not selected.has(n):
						selected.append(n)
		else:
			var number: int = _level_number_from(arg)
			if number == 0:
				bad_args.append("unknown argument '%s'" % arg)
			elif not selected.has(number):
				selected.append(number)
		i += 1

	if not bad_args.is_empty():
		for message: String in bad_args:
			print("verify_levels: %s" % message)
		print(USAGE)
		quit(MAX_EXIT_CODE)
		return

	var filtered: bool = not selected.is_empty() or not files.is_empty()
	if not filtered:
		for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
			selected.append(n)
	selected.sort()
	var missing_fails: bool = strict or not filtered

	print("")
	print("=== Equilibrium level verifier ===")
	var passed: int = 0
	var failed: int = 0
	var missing: int = 0
	var missing_ignored: int = 0
	var failed_levels: PackedStringArray = PackedStringArray()
	var summary: PackedStringArray = PackedStringArray()

	for n: int in selected:
		var path: String = level_path(n)
		if not FileAccess.file_exists(path):
			missing += 1
			if missing_fails:
				failed += 1
				failed_levels.append("level %02d (missing)" % n)
				print("level %02d  MISSING   (%s)" % [n, path])
			else:
				missing_ignored += 1
				print("level %02d  missing   (%s)" % [n, path])
			continue
		var level: LevelData = LevelData.load_from_file(path)
		var report: Dictionary = LevelVerifier.verify_level(level, n)
		var report_problems: PackedStringArray = report["problems"]
		report_problems.append_array(LevelVerifier.right_only_problems(level))
		summary.append(LevelVerifier.escalation_summary_line("level %02d" % n, report))
		if _print_report("level %02d" % n, report):
			passed += 1
		else:
			failed += 1
			failed_levels.append("level %02d" % n)
		if trace_levels.has(n):
			_print_lines(LevelVerifier.trace_lines(level))

	for path: String in files:
		if not FileAccess.file_exists(path):
			missing += 1
			failed += 1
			failed_levels.append("%s (missing)" % path)
			print("file %s  MISSING" % path)
			continue
		var level: LevelData = LevelData.load_from_file(path)
		var file_report: Dictionary = LevelVerifier.verify_level(level, 0)
		summary.append(LevelVerifier.escalation_summary_line("file %s" % path, file_report))
		if _print_report("file %s" % path, file_report):
			passed += 1
		else:
			failed += 1
			failed_levels.append(path)
		if trace_files.has(path):
			_print_lines(LevelVerifier.trace_lines(level))

	_report_stray_files()

	if not summary.is_empty():
		print("")
		print("=== escalation summary (spec 15.12) ===")
		_print_lines(summary)

	print("")
	print("=== %d passed, %d failed, %d missing%s ===" % [
		passed, failed, missing,
		"" if missing_ignored == 0 else " (%d missing level file(s) not counted as failures; add --strict to count them)" % missing_ignored,
	])
	if failed > 0:
		print("Failing: %s" % ", ".join(failed_levels))
	quit(mini(failed, MAX_EXIT_CODE))


## Prints one level's result. Returns true when it passed.
func _print_report(label: String, report: Dictionary) -> bool:
	var problems: PackedStringArray = report["problems"]
	var ok: bool = problems.is_empty()
	print("%s  %s  \"%s\"" % [label, "PASS" if ok else "FAIL", str(report["name"])])
	_print_lines(LevelVerifier.report_lines(report))
	return ok


func _print_lines(lines: PackedStringArray) -> void:
	for line: String in lines:
		print(line)


## "7", "07", "level_07" -> 7. Returns 0 when it is not a level number 1-64.
func _level_number_from(text: String) -> int:
	var digits: String = text.trim_prefix("level_")
	if not digits.is_valid_int():
		return 0
	var number: int = digits.to_int()
	if number < 1 or number > GameTypes.LEVEL_COUNT:
		return 0
	return number


## Same layout as LevelManager.get_level_path().
func level_path(n: int) -> String:
	return "%s/world_%d/level_%02d.json" % [DATA_DIR, GameTypes.world_of(n), n]


## Warns about JSON files in the data folders that are not level files.
func _report_stray_files() -> void:
	for world: int in range(1, GameTypes.WORLD_COUNT + 1):
		var dir_path: String = "%s/world_%d" % [DATA_DIR, world]
		var dir: DirAccess = DirAccess.open(dir_path)
		if dir == null:
			continue
		for file: String in dir.get_files():
			if not file.ends_with(".json"):
				continue
			var number: int = _level_number_from(file.get_basename())
			if number == 0 or level_path(number) != "%s/%s" % [dir_path, file]:
				print("warning: %s/%s is not a level file the game will load (expected %s)" % [
					dir_path, file,
					"a name like level_07.json" if number == 0 else level_path(number),
				])
