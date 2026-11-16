extends "res://tests/test_base.gd"
## EntropyManager (15.6) and ScoreManager (15.5) on their own.

const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const ScoreManager := preload("res://src/systems/score_manager.gd")


func _entropy(overrides: Dictionary = {}) -> EntropyManager:
	return EntropyManager.from_level(make_level({"entropy": entropy_dict(overrides)}))


# --- Entropy -----------------------------------------------------------------

func test_starts_at_level_start_value() -> void:
	assert_near(_entropy().chaos, 50.0)
	assert_near(_entropy({"start": 42}).chaos, 42.0)
	assert_near(_entropy({"start": 42}).order(), 58.0, "order is 100 - chaos")
	var defaults: EntropyManager = EntropyManager.from_level(make_level({"entropy": {}}))
	assert_near(defaults.chaos, 50.0, "start defaults to 50")
	assert_true(defaults.enabled)


func test_each_event_weight() -> void:
	var expected: Dictionary = {
		&"emit": 3.0, &"collect": -2.0, &"lost": 2.0, &"adder_absorb": -2.0,
		&"subtractor_shatter": -3.0, &"subtractor_refine": -2.0, &"subtractor_collapse": -6.0,
		&"multiplier_extra": 4.0, &"divider_extra": 3.0,
	}
	for key: StringName in expected:
		var manager: EntropyManager = _entropy()
		var delta: float = expected[key]
		assert_near(manager.apply(key), 50.0 + delta, str(key))
		assert_near(manager.chaos, 50.0 + delta, str(key))
		assert_near(manager.weight(key), delta)


func test_apply_with_count_and_events() -> void:
	var manager: EntropyManager = _entropy()
	manager.apply(&"emit", 4)
	assert_near(manager.chaos, 62.0)
	manager.apply_events({&"adder_absorb": 3, &"multiplier_extra": 2})
	assert_near(manager.chaos, 64.0)
	manager.apply(&"emit", 0)
	manager.apply(&"unknown_key", 5)
	assert_near(manager.chaos, 64.0, "unknown keys and zero counts change nothing")


func test_chaos_is_clamped() -> void:
	var manager: EntropyManager = _entropy()
	manager.apply(&"emit", 100)
	assert_near(manager.chaos, 100.0)
	manager.apply(&"subtractor_collapse", 100)
	assert_near(manager.chaos, 0.0)
	manager.set_chaos(250.0)
	assert_near(manager.chaos, 100.0)
	manager.set_chaos(-3.0)
	assert_near(manager.chaos, 0.0)


func test_weight_overrides() -> void:
	var manager: EntropyManager = _entropy({"weights": {"emit": 10, "collect": -0.5}})
	manager.apply(&"emit")
	assert_near(manager.chaos, 60.0)
	manager.apply(&"collect")
	assert_near(manager.chaos, 59.5)
	manager.apply(&"lost")
	assert_near(manager.chaos, 61.5, "weights that are not overridden keep the default")


func test_disabled_entropy_never_changes() -> void:
	var manager: EntropyManager = EntropyManager.from_level(make_level())
	assert_false(manager.enabled)
	manager.apply(&"emit", 20)
	manager.apply_events({&"lost": 9})
	assert_near(manager.chaos, 50.0)
	assert_true(manager.in_equilibrium(), "disabled counts as in equilibrium")
	assert_eq(manager.check_end_of_turn(), &"")
	assert_false(manager.is_near_miss())
	assert_false(manager.is_overloaded())
	assert_false(manager.is_stagnant())


func test_equilibrium_zone_is_inclusive() -> void:
	var manager: EntropyManager = _entropy()
	for value: float in [30.0, 50.0, 70.0]:
		manager.set_chaos(value)
		assert_true(manager.in_equilibrium(), str(value))
	for value: float in [29.9, 70.1, 0.0, 100.0]:
		manager.set_chaos(value)
		assert_false(manager.in_equilibrium(), str(value))


func test_overload_at_or_above_threshold() -> void:
	var manager: EntropyManager = _entropy()
	manager.set_chaos(94.9)
	assert_eq(manager.check_end_of_turn(), &"")
	manager.set_chaos(95.0)
	assert_eq(manager.check_end_of_turn(), &"overload", "chaos >= overload_threshold")
	manager.set_chaos(100.0)
	assert_eq(manager.check_end_of_turn(), &"overload")


func test_stasis_at_or_below_threshold() -> void:
	var manager: EntropyManager = _entropy()
	manager.set_chaos(5.1)
	assert_eq(manager.check_end_of_turn(), &"")
	manager.set_chaos(5.0)
	assert_eq(manager.check_end_of_turn(), &"stasis", "chaos <= stagnation_threshold")
	manager.set_chaos(0.0)
	assert_eq(manager.check_end_of_turn(), &"stasis")


func test_near_miss_within_five_of_an_edge() -> void:
	var manager: EntropyManager = _entropy()
	var near: Array[float] = [30.0, 33.0, 35.0, 65.0, 68.0, 70.0]
	var far: Array[float] = [35.1, 50.0, 64.9]
	var outside: Array[float] = [29.0, 71.0, 25.0, 75.0]
	for value: float in near:
		manager.set_chaos(value)
		assert_true(manager.is_near_miss(), str(value))
	for value: float in far:
		manager.set_chaos(value)
		assert_false(manager.is_near_miss(), str(value))
	for value: float in outside:
		manager.set_chaos(value)
		assert_false(manager.is_near_miss(), "%s is outside the zone" % str(value))


func test_clone_is_independent() -> void:
	var manager: EntropyManager = _entropy({"weights": {"emit": 7}})
	var copy: EntropyManager = manager.clone()
	copy.apply(&"emit")
	copy.weights[&"emit"] = 1.0
	assert_near(copy.chaos, 57.0)
	assert_near(manager.chaos, 50.0)
	assert_near(manager.weight(&"emit"), 7.0)
	assert_near(copy.overload_threshold, manager.overload_threshold)
	assert_true(copy.enabled)


func test_describe_for_screen_readers() -> void:
	var manager: EntropyManager = _entropy({"start": 45})
	assert_eq(manager.describe(), "Chaos 45 percent, Order 55 percent. Equilibrium zone 30 to 70.")


# --- Score -------------------------------------------------------------------

func test_particle_points() -> void:
	for density: int in [1, 2, 3, 4, 5, 8, 9]:
		assert_eq(ScoreManager.particle_points(density, false), density * 10)
		assert_eq(ScoreManager.particle_points(density, true), density * 30, "Refined is tripled")


func test_turn_score_formula() -> void:
	assert_eq(ScoreManager.turn_score(0, 1, 0, false), 0)
	assert_eq(ScoreManager.turn_score(90, 1, 0, false), 90)
	assert_eq(ScoreManager.turn_score(90, 2, 50, false), 230, "points x multiplier + bonus")
	assert_eq(ScoreManager.turn_score(90, 2, 50, true), 330, "+100 for a perfect turn")
	assert_eq(ScoreManager.turn_score(450, 5, 400, true), 2750)
	assert_eq(ScoreManager.turn_score(0, 3, 150, false), 150, "bonuses are not multiplied")


func test_efficiency_bonus() -> void:
	assert_eq(ScoreManager.efficiency_bonus(0), 0)
	assert_eq(ScoreManager.efficiency_bonus(3), 150)
	assert_eq(ScoreManager.efficiency_bonus(-2), 0)


func test_stars() -> void:
	assert_eq(ScoreManager.stars_for_score(5000, false, 100, 200), 0, "no stars without a win")
	assert_eq(ScoreManager.stars_for_score(0, true, 100, 200), 1, "a win is always at least 1 star")
	assert_eq(ScoreManager.stars_for_score(99, true, 100, 200), 1)
	assert_eq(ScoreManager.stars_for_score(100, true, 100, 200), 2)
	assert_eq(ScoreManager.stars_for_score(199, true, 100, 200), 2)
	assert_eq(ScoreManager.stars_for_score(200, true, 100, 200), 3)
	assert_eq(ScoreManager.stars_for_score(9999, true, 100, 200), 3)


func test_running_score() -> void:
	var manager: ScoreManager = ScoreManager.from_level(make_level({"stars": {"1_star": 10, "2_star": 150, "3_star": 300}}))
	assert_eq(manager.score, 0)
	manager.add_turn(120)
	manager.add_turn(40)
	assert_eq(manager.score, 160)
	assert_eq(manager.turn_scores, [120, 40])
	assert_eq(manager.stars(true), 2)
	assert_eq(manager.stars(false), 0)
	manager.add_turn(140)
	assert_eq(manager.stars(true), 3)
