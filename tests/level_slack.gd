extends SceneTree
## Headless slack analysis of levels: fairness rules F2 (a player does not
## need the stored solution), F3 (slack around the equilibrium zone) and F4
## (winning is not mastery).
##
## Usage (from the project folder; quote the path if it contains spaces):
##   godot --headless --path . --script res://tests/level_slack.gd -- 10
##   godot --headless --path . --script res://tests/level_slack.gd -- world_2
##   godot --headless --path . --script res://tests/level_slack.gd -- 10 --samples 20000 --seconds 55
##   godot --headless --path . --script res://tests/level_slack.gd -- --no-search          (all 25, solution slack only: 1 s)
##   godot --headless --path . --script res://tests/level_slack.gd -- --file user://draft.json
##
## Arguments after "--":
##   world_N, N, level_NN, --file PATH   which levels (default: all 25; a full
##                    search of all 25 takes a few minutes, so run one world
##                    or one level at a time)
##   --samples N      layouts sampled per level (default 6000). The local
##                    search then plays half as many again, a quarter as many
##                    near the stored arrangements, and the one-move search at
##                    most N lines.
##   --seconds S      time limit per level (default 40). A search that hits
##                    it says "TIME LIMIT hit" and reports what it played.
##   --seed N         random seed (default 1): the same seed, the same report
##   --no-search      only the stored solution's slack (part a)
##   --one-move       run the one-move search even when static layouts win
##   --wins N         winning layouts printed per search (default 3)
##
## One block per level (tests/slack_analyzer.gd does the work):
##   L10 "Balance Act"  8x8, 5 turns, stock 3 (adder 2, subtractor 1), zone 30-70, start 56, fails at <=5 or >=95, 1 required combo(s)
##     solution   win, 2670 points, 3 stars | chaos after each turn 55 60 60 62 66 | delivered 26/25, 3 lost | re-plans 3 of 4 later turns
##     F3 slack   ends 36 above the zone minimum and 4 below its maximum (needs 8 each: TOO TIGHT) | closest to overload 29, to stagnation 50 (needs 10: ok)
##     F2 static  6000 sampled along the paths: 0 win (0%) | 3000 more by local search: 0 win | 1500 near the stored arrangements: 0 win | of about 6.7 million layouts
##                stored turn-1 arrangement held all level: incomplete, 1650 points, 0 stars
##                winners: best 620, median 480, lowest 310 points | final chaos 41 to 66 | stars 1/2/3: 40/12/3
##        win A   620 points, 3 stars, chaos 52, distance 2 from the stored arrangement: [{"turn":0,"actions":[...]}]
##                NO static layout wins (best attempt reached 71% of a win)
##     one move   6000 lines played (a best static layout + one action before a later wave): 14 win
##        win A   2590 points, 3 stars, chaos 68: [{"turn":0,"actions":[...]},{"turn":2,"actions":[{"op":"move",...}]}]
##     F4 stars   best known 2770 (stored 2670) | 1_star 830 = 30% (aim 35-45%) | 2_star 1660 = 60% (aim 65-70%) | 3_star 2500 = 90% (aim 88-92%) | sloppiest win found 2590 = 94%, 3 star(s)
## What the lines mean:
##   solution   the stored solution played as written.
##   F3 slack   distance of its final chaos to each edge of the equilibrium
##              zone, and the closest any end of turn comes to overload and
##              to stagnation.
##   F2 static  layouts placed once on turn 1 and never touched. "sampled
##              along the paths" are random layouts built the way a player
##              builds one (their win share says how forgiving the level
##              is); "local search" then looks hard for winners near the
##              best of them (it says whether winners exist at all); "near
##              the stored arrangements" are layouts one or two changes
##              (move, turn, swap, add, remove) away from an arrangement the
##              stored solution uses (how much an imperfect copy of the
##              solution is forgiven). On a big board with several
##              operators the first two can miss winners that exist: "none
##              found" there means "rare or none". When
##              no more than three times --samples layouts exist, all are
##              played instead ("all N layouts played"). The "win A/B/C"
##              lines are winners that differ from each other as much as
##              possible, as a ready-to-paste "solution" value; "distance"
##              counts the operators one layout has and the other lacks
##              (one operator on another cell = 2; another facing = 0.25).
##   one move   only when no static layout wins (or with --one-move): the
##              best static layouts plus one move, turn, removal or placement
##              before one later wave.
##   F4 stars   the star thresholds and the lowest winning score found, as
##              a share of the best known score (the stored solution's or a
##              better one the search found).
## After the last level a summary table repeats the key numbers, one line
## per level ("!!" marks a miss of F3; "NONE" no static winner found; "ONLY
## STORED" none but the stored arrangement itself, held all level). Static
## wins there read "wins/played" for the three parts of the search.
##
## Exit code: 0 (this is a measuring tool; bad arguments = 100).

const LevelData := preload("res://src/levels/level_data.gd")
const LevelArgs := preload("res://tests/level_args.gd")
const SlackAnalyzer := preload("res://tests/slack_analyzer.gd")

const USAGE: String = "usage: ... --script res://tests/level_slack.gd -- [world_N | N ...] [--file PATH] [--samples N] [--seconds S] [--seed N] [--no-search] [--one-move] [--wins N]"


func _initialize() -> void:
	var flag_names: Array[String] = ["--no-search", "--one-move"]
	var valued_names: Array[String] = ["--samples", "--seconds", "--seed", "--wins"]
	var parsed: Dictionary = LevelArgs.parse(OS.get_cmdline_user_args(), flag_names, valued_names)
	var options: Dictionary = {
		"samples": LevelArgs.int_value(parsed, "--samples", 6000, 1),
		"seconds": LevelArgs.int_value(parsed, "--seconds", 40, 1),
		"seed": LevelArgs.int_value(parsed, "--seed", 1),
		"wins": LevelArgs.int_value(parsed, "--wins", 3, 1),
	}
	var errors: PackedStringArray = parsed["errors"]
	if not errors.is_empty():
		for message: String in errors:
			print("level_slack: %s" % message)
		print(USAGE)
		quit(100)
		return
	var flags: Dictionary[String, bool] = parsed["flags"]
	options["search"] = not flags.has("--no-search")
	options["one_move"] = flags.has("--one-move")

	print("")
	print("=== Operator Matrix level slack (F2 other ways to win, F3 zone slack, F4 stars)%s ===" % (
		"" if bool(options["search"]) else ", solution only"))
	var table: PackedStringArray = PackedStringArray()
	for entry: Dictionary in LevelArgs.entries(parsed):
		var path: String = entry["path"]
		if not FileAccess.file_exists(path):
			print("%s  missing file %s" % [entry["label"], path])
			table.append("%s missing" % entry["label"])
			continue
		var level: LevelData = LevelData.load_from_file(path)
		if not level.is_valid():
			print("%s  invalid: %s" % [entry["label"], "; ".join(level.errors)])
			table.append("%s invalid" % entry["label"])
			continue
		var report: Dictionary = SlackAnalyzer.analyze(level, options)
		for line: String in SlackAnalyzer.report_lines(report):
			print(line)
		table.append(SlackAnalyzer.table_line(report))
	print("")
	print("=== summary ===")
	print(SlackAnalyzer.table_header())
	for line: String in table:
		print(line)
	quit(0)
