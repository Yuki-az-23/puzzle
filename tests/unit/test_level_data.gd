extends "res://tests/test_base.gd"
## LevelData parsing and validation (spec 11.4 + 15.8).

const SAMPLE_PATH: String = "res://src/levels/data/world_1/level_01.json"


func _errors(overrides: Dictionary) -> PackedStringArray:
	return LevelData.from_dict(level_dict(overrides)).errors


func _expect_error(overrides: Dictionary, fragment: String) -> void:
	var errors: PackedStringArray = _errors(overrides)
	assert_false(errors.is_empty(), "expected an error containing '%s'" % fragment)
	assert_any_contains(errors, fragment)


func _full_dict() -> Dictionary:
	return level_dict({
		"id": "level_35",
		"number": 35,
		"name": "The Perfect Loop",
		"world": 2,
		"intro": "Intro text",
		"hint": "Hint text",
		"grid_size": [7, 8],
		"operators_available": {"adder": 3, "subtractor": 2},
		"sources": [
			{"position": [0, 2], "type": "red", "direction": "right", "wave": [1, 1, 2]},
			{"position": [3, 0], "type": "blue", "direction": "down", "density": 4, "wave": [1, 2]},
		],
		"collection_zones": [
			{"position": [6, 4], "accepts": ["red"], "required": 5},
			{"position": [4, 7], "accepts": ["blue", "green"], "required": 4},
		],
		"obstacles": [{"position": [3, 3], "type": "wall"}, {"position": [2, 5], "type": "wall"}],
		"entropy": {
			"equilibrium_min": 35, "equilibrium_max": 65, "overload_threshold": 90,
			"stagnation_threshold": 10, "start": 40, "weights": {"emit": 5, "lost": 1.5},
		},
		"turns": 3,
		"required_combos": ["perfect_loop", "Quantum Collapse"],
		"stars": {"1_star": 500, "2_star": 1200, "3_star": 2000},
		"allow_trivial": true,
		"solution": [
			{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [2, 2], "dir": "down"}]},
			{"turn": 2, "actions": [
				{"op": "rotate", "pos": [2, 2], "dir": "left"},
				{"op": "move", "from": [2, 2], "to": [4, 2]},
				{"op": "remove", "pos": [4, 2]},
			]},
		],
	})


# --- Valid levels ------------------------------------------------------------

func test_minimal_level_is_valid_with_defaults() -> void:
	var level: LevelData = LevelData.from_dict(level_dict())
	assert_eq(level.errors, PackedStringArray())
	assert_true(level.is_valid())
	assert_eq(level.number, 1)
	assert_eq(level.world, 1, "world defaults from the number")
	assert_eq(level.id, "level_01", "id defaults from the number")
	assert_eq(level.grid_size, Vector2i(7, 7))
	assert_eq(level.turns, 1, "turns defaults to the longest wave")
	assert_eq(level.sources[0].density, 1, "density defaults to 1")
	assert_false(level.entropy_enabled)
	assert_false(level.has_solution)
	assert_false(level.allow_trivial)
	assert_eq(level.walls.size(), 0)
	assert_eq(level.required_combos.size(), 0)
	assert_eq(level.intro, "")
	assert_eq(level.hint, "")


func test_full_level_parses_every_field() -> void:
	var level: LevelData = LevelData.from_dict(_full_dict())
	assert_eq(level.errors, PackedStringArray())
	assert_eq(level.id, "level_35")
	assert_eq(level.number, 35)
	assert_eq(level.name, "The Perfect Loop")
	assert_eq(level.world, 2)
	assert_eq(level.intro, "Intro text")
	assert_eq(level.hint, "Hint text")
	assert_eq(level.grid_size, Vector2i(7, 8))
	assert_eq(level.stock_of(ADDER), 3)
	assert_eq(level.stock_of(SUBTRACTOR), 2)
	assert_eq(level.stock_of(MULTIPLIER), 0, "missing keys mean 0")
	assert_eq(level.stock_of(DIVIDER), 0)
	assert_eq(level.total_stock(), 5)

	assert_eq(level.sources.size(), 2)
	assert_eq(level.sources[0].pos, Vector2i(0, 2))
	assert_eq(level.sources[0].type, RED)
	assert_eq(level.sources[0].dir, RIGHT)
	assert_eq(level.sources[0].wave, PackedInt32Array([1, 1, 2]))
	assert_eq(level.sources[1].index, 1)
	assert_eq(level.sources[1].type, BLUE)
	assert_eq(level.sources[1].dir, DOWN)
	assert_eq(level.sources[1].density, 4)
	assert_eq(level.sources[1].count_for_turn(1), 2)
	assert_eq(level.sources[1].count_for_turn(2), 0, "a short wave emits nothing afterwards")
	assert_eq(level.emitted_on_turn(0), 2)
	assert_eq(level.emitted_on_turn(2), 2)

	assert_eq(level.collectors.size(), 2)
	assert_eq(level.collectors[0].pos, Vector2i(6, 4))
	assert_eq(level.collectors[0].accepts, [RED])
	assert_eq(level.collectors[0].required, 5)
	assert_eq(level.collectors[1].accepts, [BLUE, GREEN])
	assert_true(level.collectors[1].accepts_type(GREEN))
	assert_false(level.collectors[1].accepts_type(RED))

	assert_eq(level.walls, [Vector2i(3, 3), Vector2i(2, 5)])
	assert_true(level.entropy_enabled)
	assert_near(level.equilibrium_min, 35.0)
	assert_near(level.equilibrium_max, 65.0)
	assert_near(level.overload_threshold, 90.0)
	assert_near(level.stagnation_threshold, 10.0)
	assert_near(level.entropy_start, 40.0)
	assert_near(level.entropy_weights[&"emit"], 5.0)
	assert_near(level.entropy_weights[&"lost"], 1.5)
	assert_near(level.entropy_weights[&"collect"], -2.0, "other weights keep their defaults")
	assert_eq(level.turns, 3)
	assert_eq(level.required_combos, [&"perfect_loop", &"quantum_collapse"])
	assert_eq(level.star_1, 500)
	assert_eq(level.star_2, 1200)
	assert_eq(level.star_3, 2000)
	assert_true(level.allow_trivial)
	assert_true(level.has_solution)
	assert_eq(level.solution_actions(0).size(), 1)
	assert_eq(level.solution_actions(1).size(), 0, "unlisted turns have no actions")
	assert_eq(level.solution_actions(2).size(), 3)


func test_entropy_defaults() -> void:
	var level: LevelData = LevelData.from_dict(level_dict({"entropy": {}}))
	assert_eq(level.errors, PackedStringArray())
	assert_true(level.entropy_enabled)
	assert_near(level.equilibrium_min, 30.0)
	assert_near(level.equilibrium_max, 70.0)
	assert_near(level.overload_threshold, 95.0)
	assert_near(level.stagnation_threshold, 5.0)
	assert_near(level.entropy_start, 50.0)
	assert_eq(level.entropy_weights, GameTypes.DEFAULT_ENTROPY_WEIGHTS)


func test_missing_entropy_key_means_disabled() -> void:
	var data: Dictionary = level_dict()
	data.erase("entropy")
	var level: LevelData = LevelData.from_dict(data)
	assert_true(level.is_valid())
	assert_false(level.entropy_enabled)


func test_accepts_any() -> void:
	for accepts: Variant in [[], ["any"], "any", null]:
		var zone: Dictionary = {"position": [6, 3], "required": 1}
		if accepts != null:
			zone["accepts"] = accepts
		var level: LevelData = LevelData.from_dict(level_dict({"collection_zones": [zone]}))
		assert_eq(level.errors, PackedStringArray(), str(accepts))
		assert_eq(level.collectors[0].accepts, [RED, BLUE, GREEN, YELLOW], str(accepts))


func test_json_floats_are_accepted_as_integers() -> void:
	var parsed: Variant = JSON.parse_string(JSON.stringify(_full_dict()))
	var data: Dictionary = parsed
	var level: LevelData = LevelData.from_dict(data)
	assert_eq(level.errors, PackedStringArray())
	assert_eq(level.grid_size, Vector2i(7, 8))
	assert_eq(level.sources[1].density, 4)
	assert_eq(LevelData.to_int(3.0), 3)
	assert_null(LevelData.to_int(3.5))
	assert_null(LevelData.to_int("3"))
	assert_eq(LevelData.parse_pos([2.0, 5.0]), Vector2i(2, 5))
	assert_null(LevelData.parse_pos([2.5, 5]))
	assert_null(LevelData.parse_pos([1, 2, 3]))
	assert_null(LevelData.parse_pos("1,2"))


func test_comment_keys_ignored_and_unknown_keys_warn() -> void:
	var level: LevelData = LevelData.from_dict(level_dict({"_comment": "hello", "colour": "red"}))
	assert_true(level.is_valid(), "unknown keys are not errors")
	assert_eq(level.warnings.size(), 1)
	assert_any_contains(level.warnings, "colour")


func test_key_tokens_in_intro_and_hint() -> void:
	var good: LevelData = LevelData.from_dict(level_dict({
		"intro": "Press {key:rotate_operator} to turn it.",
		"hint": "Remove it with {keys:remove_operator}.",
	}))
	assert_true(good.is_valid())
	assert_eq(good.warnings, PackedStringArray(), "known key tokens are fine")
	assert_eq(good.intro, "Press {key:rotate_operator} to turn it.", "the token is stored as written; the board fills it in")
	var bad: LevelData = LevelData.from_dict(level_dict({"intro": "Press {key:rotate}.", "hint": "Or {keys:nothing}."}))
	assert_true(bad.is_valid(), "an unknown key token is a warning, not an error")
	assert_eq(bad.warnings.size(), 2)
	assert_any_contains(bad.warnings, "intro: '{key:rotate}'")
	assert_any_contains(bad.warnings, "hint: '{keys:nothing}'")


## Spec 15.30: the optional one-line "cue" of a level that brings something
## new. Key-free English (the board adds the key half), at most CUE_MAX_CHARS.
func test_cue_parses_and_warns() -> void:
	var plain: LevelData = LevelData.from_dict(level_dict({}))
	assert_eq(plain.cue, "")
	assert_false(plain.has_cue(), "no cue by default")
	var good: LevelData = LevelData.from_dict(level_dict({"cue": "New: Tide [-]."}))
	assert_true(good.is_valid())
	assert_eq(good.cue, "New: Tide [-].")
	assert_true(good.has_cue())
	assert_eq(good.warnings, PackedStringArray(), "a short key-free cue is fine")
	var long_cue: String = "x".repeat(LevelData.CUE_MAX_CHARS + 1)
	var long: LevelData = LevelData.from_dict(level_dict({"cue": long_cue}))
	assert_true(long.is_valid(), "a long cue is a warning, not an error")
	assert_eq(long.warnings.size(), 1)
	assert_any_contains(long.warnings, "cue:")
	var keyed: LevelData = LevelData.from_dict(level_dict({"cue": "Press {key:show_hint}."}))
	assert_true(keyed.is_valid())
	assert_eq(keyed.warnings.size(), 1, "a key token in a cue is a warning")
	assert_any_contains(keyed.warnings, "cue:")
	var blank: LevelData = LevelData.from_dict(level_dict({"cue": "   "}))
	assert_false(blank.has_cue(), "a blank cue is no cue")
	_expect_error({"cue": 7}, "cue: must be a string")


## First world, fix round 1 of Task 6.3: "cue_timer_off" and
## "intro_timer_off" replace the cue and the intro while the player's
## Auto-pulse timer setting is Off (cue_for() / intro_for()); a level
## without them falls back to the normal texts. cue_timer_off keeps a cue's
## rules (the same warnings), and each warns without the text it replaces.
func test_timer_off_cue_and_intro() -> void:
	var both: LevelData = LevelData.from_dict(level_dict({
		"intro": "Each wave has a clock.", "intro_timer_off": "Your clock is off.",
		"cue": "New: a clock.", "cue_timer_off": "New: Settings can give a clock.",
	}))
	assert_true(both.is_valid(), str(both.errors))
	assert_eq(both.warnings, PackedStringArray(), "both off texts are known keys and fine")
	assert_eq(both.cue_for(false), "New: a clock.", "with a countdown: the cue")
	assert_eq(both.cue_for(true), "New: Settings can give a clock.", "at Off: cue_timer_off")
	assert_eq(both.intro_for(false), "Each wave has a clock.")
	assert_eq(both.intro_for(true), "Your clock is off.")
	assert_eq(both.cue, "New: a clock.", "the cue itself is kept as written")
	# A level without the off keys uses its normal texts at Off too.
	var plain: LevelData = LevelData.from_dict(level_dict({"intro": "Plain intro.", "cue": "New: plain."}))
	assert_eq(plain.cue_for(true), "New: plain.", "no cue_timer_off: the cue at Off")
	assert_eq(plain.intro_for(true), "Plain intro.", "no intro_timer_off: the intro at Off")
	var none: LevelData = LevelData.from_dict(level_dict({}))
	assert_eq(none.cue_for(true), "")
	assert_eq(none.intro_for(true), "")
	# A blank off text is no off text.
	var blank: LevelData = LevelData.from_dict(level_dict({"cue": "New: x.", "cue_timer_off": "  ", "intro": "I.", "intro_timer_off": " "}))
	assert_eq(blank.cue_for(true), "New: x.")
	assert_eq(blank.intro_for(true), "I.")
	# cue_timer_off keeps the cue's rules.
	var long: LevelData = LevelData.from_dict(level_dict({"cue": "New: x.", "cue_timer_off": "x".repeat(LevelData.CUE_MAX_CHARS + 1)}))
	assert_true(long.is_valid(), "a long cue_timer_off is a warning, not an error")
	assert_eq(long.warnings.size(), 1)
	assert_any_contains(long.warnings, "cue_timer_off: %d characters" % (LevelData.CUE_MAX_CHARS + 1))
	var keyed: LevelData = LevelData.from_dict(level_dict({"cue": "New: x.", "cue_timer_off": "Press {key:show_hint}."}))
	assert_eq(keyed.warnings.size(), 1, "a key token in cue_timer_off is a warning")
	assert_any_contains(keyed.warnings, "cue_timer_off: write it without keys")
	# Each replaces a text: without that text it warns and is not used.
	var orphan: LevelData = LevelData.from_dict(level_dict({"cue_timer_off": "New: alone.", "intro_timer_off": "Alone."}))
	assert_true(orphan.is_valid())
	assert_eq(orphan.warnings.size(), 2)
	assert_any_contains(orphan.warnings, "cue_timer_off: replaces the cue at Off, but the level has no \"cue\"")
	assert_any_contains(orphan.warnings, "intro_timer_off: replaces the intro at Off, but the level has no \"intro\"")
	assert_false(orphan.has_cue())
	assert_eq(orphan.cue_for(true), "")
	assert_eq(orphan.intro_for(true), "")
	_expect_error({"cue": "New: x.", "cue_timer_off": 7}, "cue_timer_off: must be a string")
	_expect_error({"intro_timer_off": []}, "intro_timer_off: must be a string")


func test_sample_level_file_loads() -> void:
	var level: LevelData = LevelData.load_from_file(SAMPLE_PATH)
	assert_eq(level.errors, PackedStringArray())
	assert_eq(level.number, 1)
	assert_eq(level.world, 1)
	assert_eq(level.source_path, SAMPLE_PATH)
	assert_true(level.has_solution)
	assert_false(level.entropy_enabled, "levels 1-6 have no entropy")


func test_missing_file_reports_error() -> void:
	var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_1/nope.json")
	assert_false(level.is_valid())
	assert_any_contains(level.errors, "file not found")


func test_invalid_json_reports_error() -> void:
	var path: String = "user://test_broken_level.json"
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{ \"number\": 1, ")
	file.close()
	var broken: LevelData = LevelData.load_from_file(path)
	assert_any_contains(broken.errors, "invalid JSON")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[1, 2, 3]")
	file.close()
	var wrong: LevelData = LevelData.load_from_file(path)
	assert_any_contains(wrong.errors, "JSON object")
	DirAccess.remove_absolute(path)


# --- Header / grid -----------------------------------------------------------

func test_number_is_required_and_bounded() -> void:
	var data: Dictionary = level_dict()
	data.erase("number")
	assert_any_contains(LevelData.from_dict(data).errors, "number")
	_expect_error({"number": 0}, "number")
	_expect_error({"number": 65}, "number")
	assert_true(LevelData.from_dict(level_dict({"number": 64, "world": 5})).is_valid(), "64 is the last level")
	_expect_error({"number": 2.5}, "number")


func test_world_must_match_number() -> void:
	_expect_error({"number": 35, "world": 1}, "world")
	_expect_error({"world": 9}, "world")
	assert_true(LevelData.from_dict(level_dict({"number": 35, "world": 2})).is_valid())


func test_name_is_required() -> void:
	_expect_error({"name": ""}, "name")
	_expect_error({"name": 5}, "name")
	_expect_error({"intro": 5}, "intro")
	_expect_error({"hint": []}, "hint")


func test_grid_size_validation() -> void:
	_expect_error({"grid_size": [7]}, "grid_size")
	_expect_error({"grid_size": [2, 7]}, "grid_size")
	_expect_error({"grid_size": [7, 99]}, "grid_size")
	_expect_error({"grid_size": "7x7"}, "grid_size")


# --- Operators stock ---------------------------------------------------------

func test_operators_available_keys() -> void:
	_expect_error({"operators_available": {"adder": 1, "mixer": 2}}, "unknown operator 'mixer'")
	_expect_error({"operators_available": {"adder": -1}}, "operators_available.adder")
	_expect_error({"operators_available": {"adder": 1.5}}, "operators_available.adder")
	_expect_error({"operators_available": [1, 2]}, "operators_available")
	var data: Dictionary = level_dict()
	data.erase("operators_available")
	assert_any_contains(LevelData.from_dict(data).errors, "operators_available")


# --- Sources / collectors / obstacles ---------------------------------------

func test_positions_must_be_in_bounds() -> void:
	_expect_error({"sources": [source([7, 3], "red", "right", [1])]}, "outside the 7x7 grid")
	_expect_error({"sources": [source([0, -1], "red", "right", [1])]}, "outside")
	_expect_error({"collection_zones": [collector([3, 7], ["red"])]}, "outside the 7x7 grid")
	_expect_error({"obstacles": [{"position": [9, 9], "type": "wall"}]}, "outside the 7x7 grid")
	_expect_error({"sources": [{"type": "red", "direction": "right", "wave": [1]}]}, "sources[0].position")


func test_cells_must_not_overlap() -> void:
	_expect_error({"collection_zones": [collector([0, 3], ["red"])]}, "overlaps sources[0]")
	_expect_error({"obstacles": [{"position": [6, 3], "type": "wall"}]}, "overlaps collection_zones[0]")
	_expect_error({"obstacles": [{"position": [2, 2]}, {"position": [2, 2]}]}, "overlaps obstacles[0]")
	_expect_error({"sources": [source([0, 3], "red", "right", [1]), source([0, 3], "blue", "down", [1])]}, "overlaps sources[0]")


func test_unknown_types_and_directions() -> void:
	_expect_error({"sources": [source([0, 3], "purple", "right", [1])]}, "unknown particle type 'purple'")
	_expect_error({"sources": [source([0, 3], "red", "diagonal", [1])]}, "unknown direction 'diagonal'")
	_expect_error({"sources": [source([0, 3], "red", "radial", [1])]}, "unknown direction")
	_expect_error({"collection_zones": [collector([6, 3], ["red", "pink"])]}, "unknown particle type 'pink'")
	_expect_error({"obstacles": [{"position": [2, 2], "type": "redirect"}]}, "unknown obstacle type")


func test_source_density_range() -> void:
	_expect_error({"sources": [source([0, 3], "red", "right", [1], 0)]}, "density")
	_expect_error({"sources": [source([0, 3], "red", "right", [1], 10)]}, "density")
	assert_true(LevelData.from_dict(level_dict({"sources": [source([0, 3], "red", "right", [1], 9)]})).is_valid())


func test_wave_validation() -> void:
	_expect_error({"sources": [source([0, 3], "red", "right", [])]}, "wave")
	_expect_error({"sources": [source([0, 3], "red", "right", [1, -1])]}, "wave[1]")
	_expect_error({"sources": [source([0, 3], "red", "right", [1.5])]}, "wave[0]")
	_expect_error({"sources": [source([0, 3], "red", "right", [99])]}, "wave[0]")
	_expect_error({"sources": [{"position": [0, 3], "type": "red", "direction": "right"}]}, "wave")


func test_wave_lengths_against_turns() -> void:
	# A wave longer than the level.
	_expect_error({"turns": 2, "sources": [source([0, 3], "red", "right", [1, 1, 1])]}, "only 2 turns")
	# Turns longer than every wave.
	_expect_error({"turns": 5, "sources": [source([0, 3], "red", "right", [1, 1])]}, "longest wave")
	_expect_error({"turns": 0}, "turns")
	# Shorter waves next to the longest one are fine.
	var level: LevelData = LevelData.from_dict(level_dict({
		"turns": 3,
		"sources": [source([0, 3], "red", "right", [1, 1, 1]), source([0, 5], "blue", "right", [2])],
	}))
	assert_eq(level.errors, PackedStringArray())
	assert_eq(level.turns, 3)


func test_sources_and_collectors_are_required() -> void:
	_expect_error({"sources": []}, "sources")
	_expect_error({"collection_zones": []}, "collection_zones")
	_expect_error({"sources": "none"}, "sources")
	_expect_error({"sources": [5]}, "sources[0]")


func test_required_must_be_positive() -> void:
	_expect_error({"collection_zones": [collector([6, 3], ["red"], 0)]}, "required")
	_expect_error({"collection_zones": [collector([6, 3], ["red"], -3)]}, "required")
	_expect_error({"collection_zones": [{"position": [6, 3], "accepts": ["red"]}]}, "required")


# --- Entropy -----------------------------------------------------------------

func test_entropy_threshold_ordering() -> void:
	_expect_error({"entropy": entropy_dict({"equilibrium_min": 80})}, "equilibrium_min <= equilibrium_max")
	_expect_error({"entropy": entropy_dict({"stagnation_threshold": 40})}, "stagnation_threshold < equilibrium_min")
	_expect_error({"entropy": entropy_dict({"overload_threshold": 60})}, "overload_threshold")
	_expect_error({"entropy": entropy_dict({"overload_threshold": 120})}, "0-100")
	_expect_error({"entropy": entropy_dict({"start": 99})}, "entropy.start")
	_expect_error({"entropy": entropy_dict({"start": 5})}, "entropy.start")
	_expect_error({"entropy": entropy_dict({"equilibrium_min": "low"})}, "equilibrium_min")
	_expect_error({"entropy": 5}, "entropy")
	assert_eq(_errors({"entropy": entropy_dict()}), PackedStringArray())


func test_entropy_weights_validation() -> void:
	_expect_error({"entropy": entropy_dict({"weights": {"explode": 3}})}, "unknown weight 'explode'")
	_expect_error({"entropy": entropy_dict({"weights": {"emit": "lots"}})}, "entropy.weights.emit")
	_expect_error({"entropy": entropy_dict({"weights": [1]})}, "entropy.weights")


# --- Stars / combos ----------------------------------------------------------

func test_stars_ordering() -> void:
	_expect_error({"stars": {"1_star": 500, "2_star": 400, "3_star": 600}}, "1_star <= 2_star <= 3_star")
	_expect_error({"stars": {"1_star": 100, "2_star": 400, "3_star": 300}}, "1_star <= 2_star <= 3_star")
	_expect_error({"stars": {"1_star": 100, "2_star": 400}}, "stars.3_star")
	_expect_error({"stars": {"1_star": -1, "2_star": 400, "3_star": 500}}, "stars.1_star")
	_expect_error({"stars": 3}, "stars")
	assert_eq(_errors({"stars": {"1_star": 5, "2_star": 5, "3_star": 5}}), PackedStringArray(), "equal thresholds are allowed")


func test_required_combos_validation() -> void:
	_expect_error({"required_combos": ["mega_combo"]}, "unknown combo 'mega_combo'")
	_expect_error({"required_combos": "perfect_loop"}, "required_combos")
	var level: LevelData = LevelData.from_dict(level_dict({"required_combos": ["full_spectrum", "Full Spectrum"]}))
	assert_eq(level.required_combos, [&"full_spectrum"], "duplicates collapse")


# --- Solution ----------------------------------------------------------------

func _solution_error(actions: Array, fragment: String, turn: Variant = 0) -> void:
	_expect_error({"solution": [{"turn": turn, "actions": actions}]}, fragment)


func test_solution_action_shapes() -> void:
	_solution_error([{"op": "teleport", "pos": [1, 1]}], "unknown action 'teleport'")
	_solution_error([{"type": "adder", "pos": [1, 1], "dir": "up"}], "unknown action")
	_solution_error([{"op": "place", "type": "mixer", "pos": [1, 1], "dir": "up"}], "unknown operator 'mixer'")
	_solution_error([{"op": "place", "type": "adder", "dir": "up"}], ".pos")
	_solution_error([{"op": "place", "type": "adder", "pos": [1, 1]}], ".dir")
	_solution_error([{"op": "place", "type": "adder", "pos": [1, 1], "dir": "north"}], "unknown direction 'north'")
	_solution_error([{"op": "place", "type": "adder", "pos": [9, 1], "dir": "up"}], "outside the 7x7 grid")
	_solution_error([{"op": "remove"}], ".pos")
	_solution_error([{"op": "rotate", "pos": [1, 1], "dir": "sideways"}], "unknown direction")
	_solution_error([{"op": "move", "from": [1, 1]}], ".to")
	_solution_error([{"op": "move", "to": [1, 1]}], ".from")
	_solution_error(["place adder"], "must be an object")


func test_solution_place_and_move_targets_must_be_empty_cells() -> void:
	_solution_error([{"op": "place", "type": "adder", "pos": [0, 3], "dir": "up"}], "not an empty cell")
	_solution_error([{"op": "place", "type": "adder", "pos": [6, 3], "dir": "up"}], "not an empty cell")
	_solution_error([{"op": "move", "from": [1, 1], "to": [6, 3]}], "not an empty cell")
	_expect_error({
		"obstacles": [{"position": [2, 2], "type": "wall"}],
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [2, 2], "dir": "up"}]}],
	}, "not an empty cell")


func test_solution_turn_validation() -> void:
	_solution_error([], "outside 0-0", 1)
	_solution_error([], "outside", -1)
	_solution_error([], "turn", "first")
	_expect_error({"solution": [{"turn": 0, "actions": []}, {"turn": 0, "actions": []}]}, "more than once")
	_expect_error({"solution": [{"turn": 0}]}, "actions")
	_expect_error({"solution": {"turn": 0}}, "solution")
	_expect_error({"solution": ["x"]}, "solution[0]")


func test_valid_solution_shapes_are_accepted() -> void:
	var level: LevelData = LevelData.from_dict(level_dict({"solution": [{"turn": 0, "actions": [
		{"op": "place", "type": "adder", "pos": [1, 1], "dir": "up"},
		{"op": "rotate", "pos": [1, 1]},
		{"op": "rotate", "pos": [1, 1], "dir": "left"},
		{"op": "move", "from": [1, 1], "to": [2, 2]},
		{"op": "remove", "pos": [2, 2]},
	]}]}))
	assert_eq(level.errors, PackedStringArray())
	assert_true(level.has_solution)
	assert_eq(level.solution_actions(0).size(), 5)


func test_all_errors_are_collected() -> void:
	var errors: PackedStringArray = _errors({
		"name": "",
		"grid_size": [1, 1],
		"stars": {"1_star": 9, "2_star": 1, "3_star": 0},
		"operators_available": {"mixer": 1},
	})
	assert_true(errors.size() >= 4, "every problem is reported, not just the first: %s" % str(errors))


# --- Waiting Observers (spec 15.29) -------------------------------------------

func _waiting_dict(zones: Array, wave: Array) -> Dictionary:
	return level_dict({
		"sources": [
			{"position": [0, 3], "type": "red", "direction": "right", "wave": wave},
		],
		"collection_zones": zones,
	})


func test_waiting_key_parses() -> void:
	var level: LevelData = LevelData.from_dict(_waiting_dict([
		{"position": [6, 3], "accepts": ["red"], "required": 1},
		{"position": [6, 5], "accepts": ["red"], "required": 1, "waiting": true},
	], [1, 1, 1]))
	assert_eq(level.errors, PackedStringArray())
	assert_true(level.is_valid())
	assert_eq(level.turns, 3)
	assert_eq(level.collectors.size(), 2)
	assert_false(level.collectors[0].waiting, "waiting defaults to false")
	assert_true(level.collectors[1].waiting)
	assert_true(level.has_waiting())
	for warning: String in level.warnings:
		assert_false(warning.contains("unknown key 'waiting'"), "waiting is a known key: %s" % warning)
	assert_false(LevelData.from_dict(level_dict()).has_waiting(), "no waiting zone, no waiting")


func test_waiting_must_be_bool() -> void:
	var errors: PackedStringArray = _errors({
		"sources": [{"position": [0, 3], "type": "red", "direction": "right", "wave": [1, 1, 1]}],
		"collection_zones": [
			{"position": [6, 3], "accepts": ["red"], "required": 1},
			{"position": [6, 5], "accepts": ["red"], "required": 1, "waiting": 1},
		],
	})
	assert_true(errors.has("collection_zones[1].waiting: must be true or false"), str(errors))


func test_waiting_needs_two_observers() -> void:
	var errors: PackedStringArray = LevelData.from_dict(_waiting_dict([
		{"position": [6, 3], "accepts": ["red"], "required": 1, "waiting": true},
	], [1, 1, 1])).errors
	assert_true(errors.has("waiting Observers need at least 2 collection zones"), str(errors))


func test_waiting_needs_three_turns() -> void:
	var errors: PackedStringArray = LevelData.from_dict(_waiting_dict([
		{"position": [6, 3], "accepts": ["red"], "required": 1},
		{"position": [6, 5], "accepts": ["red"], "required": 1, "waiting": true},
	], [1, 1])).errors
	assert_true(errors.has("waiting Observers need at least 3 turns"), str(errors))
