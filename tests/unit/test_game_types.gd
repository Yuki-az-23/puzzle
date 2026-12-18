extends "res://tests/test_base.gd"
## GameTypes: conversions, tables, combo matching.


func test_direction_names_round_trip() -> void:
	for key: String in ["up", "down", "left", "right"]:
		var dir: Vector2i = GameTypes.dir_from_name(key)
		assert_ne(dir, Vector2i.ZERO, key)
		assert_eq(GameTypes.dir_name(dir), key)
	assert_eq(GameTypes.dir_from_name("up"), Vector2i(0, -1), "y grows downwards")
	assert_eq(GameTypes.dir_from_name("down"), Vector2i(0, 1))
	assert_eq(GameTypes.dir_from_name("left"), Vector2i(-1, 0))
	assert_eq(GameTypes.dir_from_name("right"), Vector2i(1, 0))
	assert_eq(GameTypes.dir_from_name(" Right "), RIGHT, "case and spaces are ignored")


func test_unknown_direction_is_zero() -> void:
	assert_eq(GameTypes.dir_from_name("diagonal"), Vector2i.ZERO)
	assert_eq(GameTypes.dir_from_name(""), Vector2i.ZERO)
	assert_eq(GameTypes.dir_name(Vector2i(1, 1)), "")
	assert_false(GameTypes.is_valid_dir(Vector2i.ZERO))
	assert_true(GameTypes.is_valid_dir(LEFT))


func test_rotate_clockwise_cycle() -> void:
	assert_eq(GameTypes.rotate_cw(UP), RIGHT)
	assert_eq(GameTypes.rotate_cw(RIGHT), DOWN)
	assert_eq(GameTypes.rotate_cw(DOWN), LEFT)
	assert_eq(GameTypes.rotate_cw(LEFT), UP)
	assert_eq(GameTypes.rotate_ccw(UP), LEFT)
	assert_eq(GameTypes.rotate_ccw(GameTypes.rotate_cw(DOWN)), DOWN)


func test_particle_type_conversion() -> void:
	assert_eq(GameTypes.particle_type_from_name("red"), RED)
	assert_eq(GameTypes.particle_type_from_name("blue"), BLUE)
	assert_eq(GameTypes.particle_type_from_name("green"), GREEN)
	assert_eq(GameTypes.particle_type_from_name("Yellow"), YELLOW)
	assert_eq(GameTypes.particle_type_from_name("purple"), -1)
	assert_eq(GameTypes.particle_type_key(GREEN), "green")
	assert_eq(GameTypes.particle_type_name(GREEN), "Resonance")
	assert_eq(GameTypes.particle_type_key(9), "")


func test_op_type_conversion() -> void:
	assert_eq(GameTypes.op_type_from_name("adder"), ADDER)
	assert_eq(GameTypes.op_type_from_name("subtractor"), SUBTRACTOR)
	assert_eq(GameTypes.op_type_from_name("multiplier"), MULTIPLIER)
	assert_eq(GameTypes.op_type_from_name("divider"), DIVIDER)
	assert_eq(GameTypes.op_type_from_name("*"), MULTIPLIER, "symbols work too")
	assert_eq(GameTypes.op_type_from_name("mixer"), -1)
	assert_eq(GameTypes.op_type_key(DIVIDER), "divider")
	assert_eq(GameTypes.op_name(SUBTRACTOR), "Tide", "the name the player reads (Names)")
	assert_eq(GameTypes.op_id_name(SUBTRACTOR), "Subtractor", "the working name, for ids and the debug console")
	assert_eq(GameTypes.op_id_name(99), "?")
	assert_eq(GameTypes.op_symbol(ADDER), "+")
	assert_eq(GameTypes.op_symbol(SUBTRACTOR), "-")
	assert_eq(GameTypes.op_symbol(MULTIPLIER), "*")
	assert_eq(GameTypes.op_symbol(DIVIDER), "/")


func test_type_cycle_wraps() -> void:
	assert_eq(GameTypes.next_particle_type(RED), BLUE)
	assert_eq(GameTypes.next_particle_type(BLUE), GREEN)
	assert_eq(GameTypes.next_particle_type(GREEN), YELLOW)
	assert_eq(GameTypes.next_particle_type(YELLOW), RED)


func test_colours_from_spec() -> void:
	# Spec 15.31 / look port design section 10, answer 1: the page's set,
	# moved to the nearest value that passes test_ui_style.
	assert_eq(GameTypes.op_color(ADDER), Color("#ff901f"))
	assert_eq(GameTypes.op_color(SUBTRACTOR), Color("#13c788"))
	assert_eq(GameTypes.op_color(MULTIPLIER), Color("#5a76fe"))
	assert_eq(GameTypes.op_color(DIVIDER), Color("#f64ca0"))
	# Each colour-blind mode moves only the operators that its particles
	# would hide (test_ui_style: dE 15 in that colour vision).
	assert_eq(GameTypes.op_color(ADDER, &"deuteranopia"), Color("#ffa24e"))
	assert_eq(GameTypes.op_color(MULTIPLIER, &"deuteranopia"), Color("#998afc"))
	assert_eq(GameTypes.op_color(ADDER, &"protanopia"), Color("#ff7851"))
	assert_eq(GameTypes.op_color(MULTIPLIER, &"protanopia"), Color("#9f99ff"))
	assert_eq(GameTypes.op_color(SUBTRACTOR, &"tritanopia"), Color("#21e4a5"))
	assert_eq(GameTypes.op_color(DIVIDER, &"tritanopia"), GameTypes.op_color(DIVIDER))
	assert_eq(GameTypes.op_color(SUBTRACTOR, &"unknown"), GameTypes.op_color(SUBTRACTOR))
	assert_eq(GameTypes.particle_color(RED), Color("#ef4444"))
	assert_eq(GameTypes.particle_color(BLUE), Color("#3b82f6"))
	assert_eq(GameTypes.particle_color(GREEN), Color("#22c55e"))
	assert_eq(GameTypes.particle_color(YELLOW), Color("#eab308"))
	assert_eq(GameTypes.COLOR_BACKGROUND, Color("#0a0a1a"))
	assert_eq(GameTypes.COLOR_GRID_LINES, Color("#1a1a3a"))


func test_colour_blind_palettes() -> void:
	assert_eq(GameTypes.particle_color(RED, &"deuteranopia"), Color("#e6a800"))
	assert_eq(GameTypes.particle_color(GREEN, &"deuteranopia"), Color("#3b82f6"))
	assert_eq(GameTypes.particle_color(RED, &"protanopia"), Color("#e6a800"))
	assert_eq(GameTypes.particle_color(YELLOW, &"protanopia"), Color("#eab308"))
	assert_eq(GameTypes.particle_color(RED, &"off"), Color("#ef4444"))
	# Tritanopia: all four must be distinct colours.
	var seen: Array[Color] = []
	for type: int in 4:
		var colour: Color = GameTypes.particle_color(type, &"tritanopia")
		assert_false(seen.has(colour), "tritanopia colours are distinct")
		seen.append(colour)


func test_shapes_are_distinct_per_type() -> void:
	assert_eq(GameTypes.particle_shape(RED), &"circle")
	assert_eq(GameTypes.particle_shape(BLUE), &"square")
	assert_eq(GameTypes.particle_shape(GREEN), &"triangle")
	assert_eq(GameTypes.particle_shape(YELLOW), &"diamond")
	assert_eq(GameTypes.describe_particle(RED, 5, DRIFTING), "Amplitude circle particle, density 5, drifting")


func test_speed_for_state() -> void:
	assert_eq(GameTypes.speed_for_state(EXCITED), 2)
	for state: int in [DRIFTING, DENSE, REFINED, FRAGMENTED]:
		assert_eq(GameTypes.speed_for_state(state), 1)


func test_combo_table_matches_spec() -> void:
	var loop: Dictionary = GameTypes.combo_by_id(&"perfect_loop")
	assert_eq(loop["name"], "Perfect Loop")
	assert_eq(loop["sequence"], [ADDER, SUBTRACTOR])
	assert_eq(loop["multiplier"], 2)
	assert_eq(loop["bonus"], 50)
	var quantum: Dictionary = GameTypes.combo_by_id(&"quantum_collapse")
	assert_eq(quantum["sequence"], [MULTIPLIER, SUBTRACTOR])
	assert_eq(quantum["multiplier"], 2)
	assert_eq(quantum["bonus"], 75)
	var gather: Dictionary = GameTypes.combo_by_id(&"fragment_gather_resolve")
	assert_eq(gather["sequence"], [DIVIDER, ADDER, SUBTRACTOR])
	assert_eq(gather["multiplier"], 3)
	assert_eq(gather["bonus"], 150)
	var spectrum: Dictionary = GameTypes.combo_by_id(&"full_spectrum")
	assert_eq(spectrum["sequence"], [DIVIDER, ADDER, MULTIPLIER, SUBTRACTOR])
	assert_eq(spectrum["multiplier"], 5)
	assert_eq(spectrum["bonus"], 400)
	assert_true(GameTypes.combo_by_id(&"nope").is_empty())


func test_match_combo_exact_sequences() -> void:
	assert_eq(_match([ADDER, SUBTRACTOR]), &"perfect_loop")
	assert_eq(_match([MULTIPLIER, SUBTRACTOR]), &"quantum_collapse")
	assert_eq(_match([DIVIDER, ADDER, SUBTRACTOR]), &"fragment_gather_resolve")
	assert_eq(_match([DIVIDER, ADDER, MULTIPLIER, SUBTRACTOR]), &"full_spectrum")


func test_match_combo_prefers_longest_suffix() -> void:
	# "/ + -" ends with "+ -" too; the longer combo wins.
	assert_eq(_match([DIVIDER, ADDER, SUBTRACTOR]), &"fragment_gather_resolve")
	# "/ + * -" ends with "* -" too.
	assert_eq(_match([DIVIDER, ADDER, MULTIPLIER, SUBTRACTOR]), &"full_spectrum")
	# Extra history in front does not matter: only the suffix counts.
	assert_eq(_match([MULTIPLIER, MULTIPLIER, ADDER, SUBTRACTOR]), &"perfect_loop")
	assert_eq(_match([ADDER, DIVIDER, ADDER, SUBTRACTOR]), &"fragment_gather_resolve")
	# "* + -" is only a Perfect Loop.
	assert_eq(_match([MULTIPLIER, ADDER, SUBTRACTOR]), &"perfect_loop")


func test_match_combo_none() -> void:
	assert_eq(_match([SUBTRACTOR]), &"")
	assert_eq(_match([ADDER]), &"")
	assert_eq(_match([DIVIDER, SUBTRACTOR]), &"")
	assert_eq(_match([ADDER, SUBTRACTOR, ADDER]), &"", "a combo must END with the acting operator")
	assert_eq(_match([]), &"")


func test_combo_progress() -> void:
	assert_eq(GameTypes.combo_progress(PackedInt32Array([])), 0)
	assert_eq(GameTypes.combo_progress(PackedInt32Array([ADDER])), 1)
	assert_eq(GameTypes.combo_progress(PackedInt32Array([DIVIDER, ADDER])), 2)
	assert_eq(GameTypes.combo_progress(PackedInt32Array([DIVIDER, ADDER, MULTIPLIER])), 3)
	assert_eq(GameTypes.combo_progress(PackedInt32Array([SUBTRACTOR])), 0)
	assert_eq(GameTypes.combo_progress(PackedInt32Array([MULTIPLIER, MULTIPLIER, ADDER])), 1)


func test_normalize_combo_id() -> void:
	assert_eq(GameTypes.normalize_combo_id("Perfect Loop"), &"perfect_loop")
	assert_eq(GameTypes.normalize_combo_id("Fragment-Gather-Resolve"), &"fragment_gather_resolve")
	assert_eq(GameTypes.normalize_combo_id("full_spectrum"), &"full_spectrum")
	assert_eq(GameTypes.combo_name(&"quantum_collapse"), "Quantum Collapse")


func test_default_entropy_weights_match_spec() -> void:
	var weights: Dictionary = GameTypes.default_entropy_weights()
	assert_eq(weights[&"emit"], 3)
	assert_eq(weights[&"collect"], -2)
	assert_eq(weights[&"lost"], 2)
	assert_eq(weights[&"adder_absorb"], -2)
	assert_eq(weights[&"subtractor_shatter"], -3)
	assert_eq(weights[&"subtractor_refine"], -2)
	assert_eq(weights[&"subtractor_collapse"], -6)
	assert_eq(weights[&"multiplier_extra"], 4)
	assert_eq(weights[&"divider_extra"], 3)
	assert_eq(weights.size(), 9)
	weights[&"emit"] = 99
	assert_eq(GameTypes.DEFAULT_ENTROPY_WEIGHTS[&"emit"], 3, "the copy is independent")


func test_scoring_constants_match_spec() -> void:
	assert_eq(GameTypes.POINTS_PER_DENSITY, 10)
	assert_eq(GameTypes.REFINED_MULTIPLIER, 3)
	assert_eq(GameTypes.PERFECT_TURN_BONUS, 100)
	assert_eq(GameTypes.UNUSED_OPERATOR_BONUS, 50)
	assert_eq(GameTypes.NEAR_MISS_BONUS, 200)
	assert_eq(GameTypes.NEAR_MISS_MARGIN, 5)
	assert_eq(GameTypes.MAX_CASCADE_STEPS, 200)
	assert_eq(GameTypes.MAX_DENSITY, 9)


func test_world_of() -> void:
	assert_eq(GameTypes.world_of(1), 1)
	assert_eq(GameTypes.world_of(31), 1)
	assert_eq(GameTypes.world_of(32), 2)
	assert_eq(GameTypes.world_of(44), 2)
	assert_eq(GameTypes.world_of(45), 3)
	assert_eq(GameTypes.world_of(50), 3)
	assert_eq(GameTypes.world_of(51), 4)
	assert_eq(GameTypes.world_of(59), 4)
	assert_eq(GameTypes.world_of(60), 5)
	assert_eq(GameTypes.world_of(64), 5)


## Spec 15.40 (amended 2026-12-12) and the first world design (Part A): five worlds of 31, 13, 6, 9 and 5 levels.
func test_worlds_of_uneven_size() -> void:
	assert_eq(GameTypes.LEVEL_COUNT, 64)
	var total: int = 0
	for size: int in GameTypes.WORLD_SIZES:
		total += size
	assert_eq(total, GameTypes.LEVEL_COUNT, "the worlds hold every level")
	assert_eq([GameTypes.first_of_world(1), GameTypes.first_of_world(2), GameTypes.first_of_world(3), GameTypes.first_of_world(4), GameTypes.first_of_world(5)], [1, 32, 45, 51, 60])
	assert_eq(GameTypes.first_of_world(0), 0)
	assert_eq(GameTypes.first_of_world(6), 0)
	assert_eq(GameTypes.levels_of_world(3), [45, 46, 47, 48, 49, 50])
	assert_eq(GameTypes.levels_of_world(6), [])
	for w: int in range(1, GameTypes.WORLD_COUNT + 1):
		for n: int in GameTypes.levels_of_world(w):
			assert_eq(GameTypes.world_of(n), w, "level %d" % n)


func test_chain_to_string() -> void:
	assert_eq(GameTypes.chain_to_string(PackedInt32Array([DIVIDER, ADDER, SUBTRACTOR])), "/ + -")
	assert_eq(GameTypes.chain_to_string(PackedInt32Array()), "")


func _match(sequence: Array) -> StringName:
	var combo: Dictionary = GameTypes.match_combo(PackedInt32Array(sequence))
	if combo.is_empty():
		return &""
	var id: StringName = combo["id"]
	return id


func test_celebrates_truth_table() -> void:
	assert_true(GameTypes.celebrates(true, GameTypes.OUTCOME_NONE), "perfect, goes on")
	assert_true(GameTypes.celebrates(true, GameTypes.OUTCOME_WIN), "perfect win")
	assert_false(GameTypes.celebrates(true, GameTypes.OUTCOME_INCOMPLETE), "perfect miss")
	assert_false(GameTypes.celebrates(true, GameTypes.OUTCOME_OVERLOAD), "perfect overload")
	assert_false(GameTypes.celebrates(true, GameTypes.OUTCOME_STASIS), "perfect stasis")
	assert_false(GameTypes.celebrates(false, GameTypes.OUTCOME_NONE), "not perfect")
	assert_false(GameTypes.celebrates(false, GameTypes.OUTCOME_WIN), "not perfect win")
