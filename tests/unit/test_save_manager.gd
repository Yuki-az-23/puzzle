extends "res://tests/test_base.gd"
## SaveManager: unlock logic, best results, persistence, and the level
## migrations (version 2: levels 1-10 rebuilt; version 3: 25 levels
## renumbered among 48; version 4: 48 renumbered among 55, spec 15.40;
## version 5: 55 renumbered among 64, the first stretch 2-10 added, first
## world design Part L). The unlock and record tests use small level numbers
## for the save's own logic (any numbers would do); the migration tests name
## the numbers each version gives.
## Uses a scratch save file so the real user://save.cfg is never touched.

const SaveManagerScript := preload("res://src/levels/save_manager.gd")
const TEST_PATH: String = "user://test_save_manager.cfg"

var _managers: Array[Node] = []


func before_each() -> void:
	_delete_file()


func after_each() -> void:
	for manager: Node in _managers:
		manager.free()
	_managers.clear()
	_delete_file()


func _delete_file() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)


## A SaveManager outside the scene tree, pointed at the scratch file.
## A ConfigFile already at the current levels version, so a seeded save is
## read as a save of today's numbering (no migration runs on it).
func _current_config() -> ConfigFile:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "levels_version", SaveManagerScript.LEVELS_VERSION)
	return config


func _manager() -> Node:
	var manager: Node = SaveManagerScript.new()
	manager.set("save_path", TEST_PATH)
	manager.call("load_from_disk")
	_managers.append(manager)
	return manager


func test_fresh_save_has_only_level_one_unlocked() -> void:
	var save: Node = _manager()
	assert_true(save.is_unlocked(1))
	for n: int in range(2, 65):
		assert_false(save.is_unlocked(n), "level %d" % n)
	assert_eq(save.get_stars(1), 0)
	assert_eq(save.get_best_score(1), 0)
	assert_eq(save.total_stars(), 0)
	assert_eq(save.highest_unlocked(), 1)


func test_level_unlocks_when_previous_has_a_star() -> void:
	var save: Node = _manager()
	save.record_result(1, 300, 1)
	assert_true(save.is_unlocked(2))
	assert_false(save.is_unlocked(3), "level 2 has no star yet")
	save.record_result(2, 100, 2)
	assert_true(save.is_unlocked(3))
	save.record_result(20, 100, 1)
	assert_true(save.is_unlocked(21))
	assert_false(save.is_unlocked(22), "level 21 has no star yet")
	save.record_result(21, 100, 2)
	assert_true(save.is_unlocked(22))
	assert_eq(save.highest_unlocked(), 22)


func test_failed_attempt_does_not_unlock() -> void:
	var save: Node = _manager()
	save.record_result(1, 250, 0)
	assert_false(save.is_unlocked(2), "0 stars means the level was not won")
	assert_eq(save.get_best_score(1), 250, "the score is still remembered")
	assert_eq(save.get_stars(1), 0)


func test_unlock_needs_the_directly_previous_level() -> void:
	var save: Node = _manager()
	save.record_result(1, 100, 3)
	save.record_result(3, 100, 3)
	assert_true(save.is_unlocked(2))
	assert_false(save.is_unlocked(3), "level 2 has no star")
	assert_true(save.is_unlocked(4), "level 3 has stars")


func test_out_of_range_levels() -> void:
	var save: Node = _manager()
	assert_false(save.is_unlocked(0))
	assert_false(save.is_unlocked(-3))
	assert_false(save.is_unlocked(65))
	save.record_result(0, 999, 3)
	save.record_result(65, 999, 3)
	assert_eq(save.total_stars(), 0, "results for unknown levels are ignored")
	assert_eq(save.get_stars(65), 0)


func test_record_keeps_the_best_of_each_value() -> void:
	var save: Node = _manager()
	save.record_result(4, 500, 2)
	save.record_result(4, 300, 3)
	assert_eq(save.get_stars(4), 3, "stars went up")
	assert_eq(save.get_best_score(4), 500, "a lower score does not replace the best")
	save.record_result(4, 900, 1)
	assert_eq(save.get_stars(4), 3, "stars never go down")
	assert_eq(save.get_best_score(4), 900)
	save.record_result(4, 100, 9)
	assert_eq(save.get_stars(4), 3, "stars are capped at 3")


func test_fewest_pieces_keeps_the_fewest() -> void:
	var save: Node = _manager()
	assert_eq(save.get_fewest_pieces(1), 0, "none recorded")
	save.record_pieces(1, 3)
	assert_eq(save.get_fewest_pieces(1), 3)
	save.record_pieces(1, 5)
	assert_eq(save.get_fewest_pieces(1), 3, "more pieces do not replace it")
	save.record_pieces(1, 1)
	assert_eq(save.get_fewest_pieces(1), 1, "fewer do")
	save.record_pieces(1, 0)
	assert_eq(save.get_fewest_pieces(1), 1, "a count below 1 is ignored")
	save.record_pieces(0, 2)
	save.record_pieces(65, 2)
	assert_eq(save.get_fewest_pieces(0), 0, "out of range")
	assert_eq(save.get_fewest_pieces(65), 0)
	save.flush()
	var again: Node = _manager()
	assert_eq(again.get_fewest_pieces(1), 1, "saved")
	again.reset_progress()
	assert_eq(again.get_fewest_pieces(1), 0, "Reset progress forgets it")


func test_total_stars() -> void:
	var save: Node = _manager()
	save.record_result(1, 10, 3)
	save.record_result(2, 10, 2)
	save.record_result(3, 10, 1)
	save.record_result(64, 10, 3)
	assert_eq(save.total_stars(), 9)


func test_unlock_all_debug_flag() -> void:
	var save: Node = _manager()
	save.set("unlock_all", true)
	for n: int in range(1, 65):
		assert_true(save.is_unlocked(n))
	assert_false(save.is_unlocked(65), "still only 64 levels")
	save.set("unlock_all", false)
	assert_false(save.is_unlocked(2))


func test_progress_survives_flush_and_reload() -> void:
	var save: Node = _manager()
	save.record_result(1, 420, 3)
	save.record_result(2, 150, 1)
	save.set_value("audio", "sfx_volume", 0.25)
	assert_false(FileAccess.file_exists(TEST_PATH), "saving is debounced, nothing written yet")
	save.flush()
	assert_true(FileAccess.file_exists(TEST_PATH))

	var reloaded: Node = _manager()
	assert_eq(reloaded.get_stars(1), 3)
	assert_eq(reloaded.get_best_score(1), 420)
	assert_eq(reloaded.get_stars(2), 1)
	assert_true(reloaded.is_unlocked(3))
	assert_near(reloaded.get_value("audio", "sfx_volume", 1.0), 0.25)
	assert_eq(reloaded.total_stars(), 4)


func test_unlock_all_is_not_saved() -> void:
	var save: Node = _manager()
	save.set("unlock_all", true)
	save.record_result(1, 1, 1)
	save.flush()
	var reloaded: Node = _manager()
	assert_false(reloaded.get("unlock_all"))
	assert_false(reloaded.is_unlocked(5))


func test_reset_progress_keeps_other_sections() -> void:
	var save: Node = _manager()
	save.record_result(1, 420, 3)
	save.set_value("audio", "music_volume", 0.5)
	save.reset_progress()
	assert_eq(save.get_stars(1), 0)
	assert_eq(save.get_best_score(1), 0)
	assert_false(save.is_unlocked(2))
	assert_near(save.get_value("audio", "music_volume", 1.0), 0.5)
	save.flush()
	var reloaded: Node = _manager()
	assert_eq(reloaded.total_stars(), 0)
	assert_near(reloaded.get_value("audio", "music_volume", 1.0), 0.5)


func test_get_value_default() -> void:
	var save: Node = _manager()
	assert_eq(save.get_value("nothing", "here", 7), 7)
	assert_null(save.get_value("nothing", "here"))
	save.set_value("misc", "seen_intro", true)
	assert_eq(save.get_value("misc", "seen_intro", false), true)


func test_progress_changed_signal() -> void:
	var save: Node = _manager()
	var count: Array[int] = [0]
	save.connect("progress_changed", func() -> void: count[0] += 1)
	save.record_result(1, 100, 1)
	assert_eq(count[0], 1)
	save.record_result(1, 50, 1)
	assert_eq(count[0], 1, "nothing improved, nothing emitted")
	save.record_result(1, 150, 1)
	assert_eq(count[0], 2)
	save.reset_progress()
	assert_eq(count[0], 3)


func test_corrupt_values_read_as_zero() -> void:
	var config: ConfigFile = _current_config()
	config.set_value("progress", "stars_1", "three")
	config.set_value("progress", "best_1", [1, 2])
	config.set_value("progress", "stars_2", 99)
	config.save(TEST_PATH)
	var save: Node = _manager()
	assert_eq(save.get_stars(1), 0)
	assert_eq(save.get_best_score(1), 0)
	assert_eq(save.get_stars(2), 3, "clamped to 3")


func test_attempt_counter_counts_every_finish_and_resets() -> void:
	var save: Node = _manager()
	var emitted: Array[int] = [0]
	save.progress_changed.connect(func() -> void: emitted[0] += 1)
	assert_eq(save.get_attempts(4), 0)
	assert_eq(save.note_attempt(4), 1)
	assert_eq(save.note_attempt(4), 2)
	assert_eq(save.get_attempts(4), 2)
	assert_eq(save.get_attempts(5), 0, "per level")
	assert_eq(emitted[0], 0, "a count changes no star or unlock")
	assert_eq(save.note_attempt(0), 0)
	assert_eq(save.note_attempt(65), 0)
	save.flush()
	var reloaded: Node = _manager()
	assert_eq(reloaded.get_attempts(4), 2, "kept on disk")
	reloaded.reset_progress()
	assert_eq(reloaded.get_attempts(4), 0, "reset clears it")


func test_fails_seen_and_popped_are_saved_and_reset() -> void:
	var first: Node = _manager()
	assert_eq(first.call("get_fails", 8), 0)
	assert_eq(first.call("note_fail", 8), 1)
	assert_eq(first.call("note_fail", 8), 2)
	assert_eq(first.call("note_fail", 0), 0, "out of range")
	assert_eq(first.call("note_fail", 65), 0, "out of range")
	assert_false(first.call("tutorial_seen", 1))
	first.call("mark_tutorial_seen", 1)
	first.call("mark_tutorial_popped", 8)
	first.call("mark_tutorial_seen", 0)
	assert_false(first.call("tutorial_seen", 0), "out of range")
	first.call("flush")
	var second: Node = _manager()
	assert_eq(second.call("get_fails", 8), 2)
	assert_true(second.call("tutorial_seen", 1))
	assert_false(second.call("tutorial_seen", 2))
	assert_true(second.call("tutorial_popped", 8))
	assert_false(second.call("tutorial_popped", 1))
	assert_eq(second.call("get_attempts", 8), 0, "a fail is not an attempt by itself")
	second.call("reset_progress")
	assert_eq(second.call("get_fails", 8), 0)
	assert_false(second.call("tutorial_seen", 1))
	assert_false(second.call("tutorial_popped", 8))


func test_reset_tutorials_keeps_stars() -> void:
	var manager: Node = _manager()
	manager.call("record_result", 1, 500, 2)
	manager.call("note_fail", 1)
	manager.call("mark_tutorial_seen", 1)
	manager.call("mark_tutorial_popped", 1)
	manager.call("reset_tutorials")
	assert_eq(manager.call("get_stars", 1), 2)
	assert_eq(manager.call("get_fails", 1), 0)
	assert_false(manager.call("tutorial_seen", 1))
	assert_false(manager.call("tutorial_popped", 1))


## Spec 15.40: tests and tools that are not about the first visit mark
## every tutorial seen; fails and popped stay as they are.
func test_mark_all_tutorials_seen() -> void:
	var save: Node = _manager()
	save.note_fail(5)
	save.mark_all_tutorials_seen()
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		assert_true(save.tutorial_seen(n), "level %d" % n)
	assert_false(save.tutorial_seen(0))
	assert_false(save.tutorial_popped(5))
	assert_eq(save.get_fails(5), 1)
	save.reset_tutorials()
	assert_false(save.tutorial_seen(1), "reset_tutorials forgets it")


## A save from before spec 15.30 (attempts or stars, no tutorial section):
## a level already finished counts as seen, an unplayed one does not.
func test_older_save_counts_finished_levels_as_seen() -> void:
	var config: ConfigFile = _current_config()
	config.set_value("progress", "attempts_1", 3)
	config.set_value("progress", "stars_2", 1)
	assert_eq(config.save(TEST_PATH), OK)
	var manager: Node = _manager()
	assert_true(manager.call("tutorial_seen", 1), "attempts only")
	assert_true(manager.call("tutorial_seen", 2), "stars only")
	assert_false(manager.call("tutorial_seen", 3), "never played")
	assert_false(manager.call("tutorial_popped", 1))
	manager.call("reset_tutorials")
	assert_false(manager.call("tutorial_seen", 1), "reset_tutorials makes it unseen")
	assert_false(manager.call("tutorial_seen", 2), "reset_tutorials makes it unseen")
	manager.call("flush")
	var reloaded: Node = _manager()
	assert_false(reloaded.call("tutorial_seen", 1), "the reset is kept on disk")
	reloaded.call("mark_tutorial_seen", 1)
	assert_true(reloaded.call("tutorial_seen", 1))
	assert_eq(reloaded.call("get_attempts", 1), 3, "attempts stay")


## Tutorial flags of another type (a hand-edited or damaged save) read as
## false without an engine error; marking one writes a real bool.
func test_tutorial_flags_of_another_type_read_false() -> void:
	var config: ConfigFile = _current_config()
	config.set_value("tutorial", "seen_1", "yes")
	config.set_value("tutorial", "seen_2", 1)
	config.set_value("tutorial", "popped_3", "true")
	config.set_value("tutorial", "popped_4", [true])
	assert_eq(config.save(TEST_PATH), OK)
	var manager: Node = _manager()
	assert_false(manager.call("tutorial_seen", 1), "a String")
	assert_false(manager.call("tutorial_seen", 2), "an int")
	assert_false(manager.call("tutorial_popped", 3), "a String")
	assert_false(manager.call("tutorial_popped", 4), "an Array")
	manager.call("mark_tutorial_popped", 3)
	assert_true(manager.call("tutorial_popped", 3))
	assert_eq(typeof(manager.call("get_value", "tutorial", "popped_3")), TYPE_BOOL)


## A save from before levels_version 2 (no "meta" section, 25 levels):
## stars on 1-10, tutorial facts and fails on 1-12. Loading it runs every
## migration, version 2, then 3, 4 and 5.
func _seed_old_save() -> void:
	var config: ConfigFile = ConfigFile.new()
	for n: int in range(1, 11):
		config.set_value("progress", "stars_%d" % n, 2)
		config.set_value("progress", "best_%d" % n, 100 + n)
	for n: int in range(1, 13):
		config.set_value("tutorial", "seen_%d" % n, true)
		config.set_value("tutorial", "popped_%d" % n, true)
		config.set_value("progress", "fails_%d" % n, 3)
	config.save(TEST_PATH)


## A version 2 save (25 levels, levels 1-10 already rebuilt), as written.
func _seed_v2_save(progress: Dictionary, tutorial: Dictionary = {}) -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "levels_version", 2)
	for key: String in progress:
		config.set_value("progress", key, progress[key])
	for key: String in tutorial:
		config.set_value("tutorial", key, tutorial[key])
	config.set_value("audio", "music_volume", 0.4)
	assert_eq(config.save(TEST_PATH), OK)


## The number among 64 of old level `n` (1-25): versions 3, 4 and 5.
func _new(n: int) -> int:
	return _v5(SaveManagerScript.RENUMBER_V4[SaveManagerScript.RENUMBER_V3[n]])


## The number among 55 of level `n` among 48 (version 4 alone).
func _v4(n: int) -> int:
	return SaveManagerScript.RENUMBER_V4[n]


## The number among 64 of level `n` among 55 (version 5 alone).
func _v5(n: int) -> int:
	return SaveManagerScript.RENUMBER_V5[n]


## A version 3 save (48 levels), as written.
func _seed_v3_save(progress: Dictionary, tutorial: Dictionary = {}) -> void:
	_seed_save(3, progress, tutorial)


## A version 4 save (55 levels), as written.
func _seed_v4_save(progress: Dictionary, tutorial: Dictionary = {}) -> void:
	_seed_save(4, progress, tutorial)


func _seed_save(version: int, progress: Dictionary, tutorial: Dictionary) -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "levels_version", version)
	for key: String in progress:
		config.set_value("progress", key, progress[key])
	for key: String in tutorial:
		config.set_value("tutorial", key, tutorial[key])
	config.set_value("audio", "music_volume", 0.4)
	assert_eq(config.save(TEST_PATH), OK)


func _has(save: Node, section: String, key: String) -> bool:
	return save.get_value(section, key, null) != null


func test_new_levels_reset_tutorial_flags_once() -> void:
	_seed_old_save()
	var save: Node = _manager()
	for n: int in range(1, 11):
		# Absent, or the false that version 5 writes on 14 (old 2), which has stars.
		assert_false(save.get_value("tutorial", "seen_%d" % _new(n), false), "seen of old %d" % n)
		assert_false(_has(save, "tutorial", "popped_%d" % _new(n)), "popped of old %d" % n)
		assert_false(_has(save, "progress", "fails_%d" % _new(n)), "fails of old %d" % n)
	for n: int in range(11, 13):
		assert_true(_has(save, "tutorial", "seen_%d" % _new(n)), "seen of old %d kept" % n)
		assert_true(_has(save, "tutorial", "popped_%d" % _new(n)), "popped of old %d kept" % n)
		assert_eq(save.get_fails(_new(n)), 3, "fails of old %d kept" % n)
		assert_false(_has(save, "tutorial", "seen_%d" % n), "seen_%d moved away" % n)
	assert_eq(save.get_value("meta", "levels_version", 0), SaveManagerScript.LEVELS_VERSION)


func test_new_levels_keep_progress() -> void:
	_seed_old_save()
	var save: Node = _manager()
	for n: int in range(1, 11):
		assert_eq(save.get_stars(_new(n)), 2, "stars of old %d" % n)
		assert_eq(save.get_best_score(_new(n)), 100 + n, "best of old %d" % n)
	for n: int in range(1, _new(11) + 1):
		assert_true(save.is_unlocked(n), "unlocked %d" % n)
	assert_false(save.is_unlocked(_new(11) + 1))


func test_new_levels_reset_runs_once() -> void:
	_seed_old_save()
	var first: Node = _manager()
	first.mark_tutorial_seen(3)
	first.flush()
	var second: Node = _manager()
	assert_true(second.tutorial_seen(3), "kept on the second load")
	assert_true(_has(second, "tutorial", "seen_3"))


func test_fresh_save_is_untouched() -> void:
	var save: Node = _manager()
	assert_eq(save.get_value("meta", "levels_version", 0), SaveManagerScript.LEVELS_VERSION)
	save.flush()
	var config: ConfigFile = ConfigFile.new()
	assert_eq(config.load(TEST_PATH), OK, "stored")
	assert_eq(config.get_sections().size(), 1)
	assert_eq(config.get_section_keys("meta").size(), 1)


# ----------------------------------------------------------------------------
# Version 3 (spec 15.40): 25 levels renumbered among 48; a version 2 save
# then takes versions 4 and 5 too, so the numbers below are among 64
# ----------------------------------------------------------------------------

func test_renumber_table() -> void:
	assert_eq(SaveManagerScript.RENUMBER_V3.size(), 25)
	var previous: int = 0
	for n: int in range(1, 26):
		var v3: int = SaveManagerScript.RENUMBER_V3[n]
		assert_true(v3 > previous and v3 <= 48, "old %d -> %d" % [n, v3])
		previous = v3
	assert_eq(SaveManagerScript.RENUMBER_V3[1], 1)
	assert_eq(SaveManagerScript.RENUMBER_V3[25], 48, "the last level stays last")


func test_v3_moves_every_numbered_key() -> void:
	_seed_v2_save({"stars_2": 3, "best_2": 640, "attempts_5": 4, "fails_19": 2, "stars_26": 1, "stars_1": 1, "stars_3": 1},
			{"seen_19": true, "popped_19": true, "seen_2": true})
	var save: Node = _manager()
	assert_eq(save.get_stars(14), 3, "stars of old 2 -> 4 -> 5 -> 14")
	assert_eq(save.get_best_score(14), 640, "best of old 2 -> 14")
	assert_eq(save.get_attempts(29), 4, "attempts of old 5 -> 13 -> 20 -> 29")
	assert_eq(save.get_fails(57), 2, "fails of old 19 -> 41 -> 48 -> 57")
	assert_true(save.tutorial_seen(57), "seen of old 19 -> 57")
	assert_true(save.tutorial_popped(57), "popped of old 19 -> 57")
	assert_false(save.tutorial_seen(14), "seen of old 2 went to 14, which version 5 forgets")
	assert_eq(save.get_stars(11), 0, "level 11 is version 3's practice level 2")
	assert_false(_has(save, "progress", "stars_11"))
	assert_false(_has(save, "progress", "stars_2"), "level 2 is new in version 5")
	assert_false(_has(save, "progress", "fails_35"), "level 35 is old 7, which had none")
	assert_false(_has(save, "tutorial", "seen_11"), "version 3's practice level 2 is unseen")
	assert_false(save.tutorial_seen(11), "so its tutorial opens on its first visit")
	assert_false(_has(save, "progress", "stars_26"), "a number past 25 is dropped")
	assert_eq(save.total_stars(), 5)
	assert_near(save.get_value("audio", "music_volume", 1.0), 0.4, "other sections are kept")
	assert_eq(save.get_value("meta", "levels_version", 0), 5)


## "unlocked_through" keeps the player's reach: every level up to the new
## number of the highest old level that was open is open, the practice
## levels before it too, and the normal rule goes on from there.
func test_v3_unlocked_through_keeps_reach() -> void:
	_seed_v2_save({"stars_1": 2, "stars_2": 1, "stars_3": 1})
	var save: Node = _manager()
	assert_eq(save.get_value("progress", "unlocked_through", 0), 24, "old 4 was open -> 10 -> 15 -> 24")
	for n: int in range(1, 25):
		assert_true(save.is_unlocked(n), "level %d open" % n)
	assert_false(save.is_unlocked(25), "level 24 has no star yet")
	save.record_result(24, 100, 1)
	assert_true(save.is_unlocked(25), "the normal rule goes on")
	assert_eq(save.highest_unlocked(), 25)


func test_v3_a_gap_ends_the_reach() -> void:
	_seed_v2_save({"stars_1": 2, "stars_3": 3})
	var save: Node = _manager()
	assert_eq(save.get_value("progress", "unlocked_through", 0), 14, "old 2 was the highest open level -> 4 -> 5 -> 14")
	assert_true(save.is_unlocked(14))
	assert_false(save.is_unlocked(15))
	assert_eq(save.get_stars(19), 3, "the stars of old 3 still move (-> 7 -> 10 -> 19)")


func test_v3_with_no_star_writes_no_reach() -> void:
	_seed_v2_save({"attempts_1": 2})
	var save: Node = _manager()
	assert_false(_has(save, "progress", "unlocked_through"))
	assert_false(save.is_unlocked(2))
	assert_eq(save.get_attempts(1), 2)


func test_v3_runs_once() -> void:
	_seed_v2_save({"stars_1": 1, "stars_2": 1}, {"seen_2": true})
	var first: Node = _manager()
	assert_eq(first.get_stars(14), 1)
	first.record_result(11, 50, 2)
	first.mark_tutorial_seen(15)
	first.flush()
	var second: Node = _manager()
	assert_eq(second.get_stars(14), 1, "not moved again to 23")
	assert_eq(second.get_stars(15), 0)
	assert_eq(second.get_stars(11), 2, "a result of level 11 (version 3's practice level 2) stays on 11")
	assert_true(second.tutorial_seen(15), "a new fact stays on its number")
	assert_false(second.tutorial_seen(14), "old 2's seen went to 14, which version 5 forgot once")
	assert_false(_has(second, "tutorial", "seen_24"))
	assert_eq(second.get_value("progress", "unlocked_through", 0), 19, "the reach is kept, not raised")


func test_v3_leaves_a_current_save_alone() -> void:
	var config: ConfigFile = _current_config()
	config.set_value("progress", "stars_2", 1)
	config.set_value("tutorial", "seen_2", true)
	assert_eq(config.save(TEST_PATH), OK)
	var save: Node = _manager()
	assert_eq(save.get_stars(2), 1)
	assert_true(save.tutorial_seen(2))
	assert_false(_has(save, "progress", "unlocked_through"))


## A version 1 save runs version 2 first (old 1-10 forget their tutorial
## facts and fails), then versions 3, 4 and 5 (the numbers move): so old
## 3's fact is gone, not moved to 7, 10 and 19, and old 12's moves to 30, 37
## and 46.
func test_v1_save_gets_every_migration_in_order() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("progress", "stars_1", 1)
	config.set_value("progress", "fails_5", 2)
	config.set_value("progress", "fails_15", 4)
	config.set_value("tutorial", "seen_3", true)
	config.set_value("tutorial", "seen_12", true)
	config.set_value("tutorial", "popped_7", true)
	assert_eq(config.save(TEST_PATH), OK)
	var save: Node = _manager()
	assert_false(_has(save, "tutorial", "seen_19"), "old 3's fact was forgotten by version 2, not moved")
	assert_false(_has(save, "tutorial", "seen_10"))
	assert_false(_has(save, "tutorial", "seen_7"))
	assert_false(_has(save, "tutorial", "seen_3"))
	assert_false(_has(save, "tutorial", "popped_35"), "old 7's popped was forgotten")
	assert_true(_has(save, "tutorial", "seen_46"), "old 12 -> 30 -> 37 -> 46")
	assert_false(_has(save, "tutorial", "seen_37"))
	assert_false(_has(save, "tutorial", "seen_30"))
	assert_false(_has(save, "tutorial", "seen_12"))
	assert_eq(save.get_fails(29), 0, "old 5's fails were forgotten")
	assert_eq(save.get_fails(49), 4, "old 15 -> 33 -> 40 -> 49")
	assert_eq(save.get_stars(1), 1)
	assert_eq(save.get_value("progress", "unlocked_through", 0), 14, "old 2 was open -> 4 -> 5 -> 14")
	assert_eq(save.get_value("meta", "levels_version", 0), 5)
	var on_disk: ConfigFile = ConfigFile.new()
	assert_eq(on_disk.load(TEST_PATH), OK)
	assert_eq(on_disk.get_value("meta", "levels_version", 0), 5, "a migrated save is written at once, before any flush")
	assert_true(on_disk.has_section_key("tutorial", "seen_46"))


# ----------------------------------------------------------------------------
# Version 4 (spec 15.40 amended 2026-12-12): 48 levels renumbered among 55;
# a version 3 save then takes version 5 too, so the numbers below are among
# 64 (a level among 55 that version 5 moves: 1 stays, n -> n + 9)
# ----------------------------------------------------------------------------

func test_renumber_v4_table() -> void:
	assert_eq(SaveManagerScript.RENUMBER_V4.size(), 48)
	var previous: int = 0
	var taken: Dictionary = {}
	for n: int in range(1, 49):
		assert_true(_v4(n) > previous and _v4(n) <= SaveManagerScript.V4_LEVEL_COUNT, "%d -> %d" % [n, _v4(n)])
		previous = _v4(n)
		taken[_v4(n)] = true
	assert_eq(_v4(1), 1)
	assert_eq(_v4(3), 3)
	assert_eq(_v4(4), 5, "Turn")
	assert_eq(_v4(7), 10, "Together")
	assert_eq(_v4(10), 15, "Its Own Type")
	assert_eq(_v4(13), 20, "At Most Nine")
	assert_eq(_v4(48), 55, "the last level stays last")
	var added: Array[int] = []
	for n: int in range(1, SaveManagerScript.V4_LEVEL_COUNT + 1):
		if not taken.has(n):
			added.append(n)
	assert_eq(added, [4, 8, 9, 13, 14, 18, 19] as Array[int], "the practice levels added in version 4")


func test_v4_moves_every_numbered_key() -> void:
	_seed_v3_save({"stars_4": 3, "best_4": 230, "attempts_7": 2, "fails_10": 1, "stars_48": 2, "stars_49": 1, "stars_1": 1},
			{"seen_4": true, "popped_13": true, "seen_3": true})
	var save: Node = _manager()
	assert_eq(save.get_stars(14), 3, "stars of 4 -> 5 -> 14")
	assert_eq(save.get_best_score(14), 230, "best of 4 -> 5 -> 14")
	assert_eq(save.get_attempts(19), 2, "attempts of 7 -> 10 -> 19")
	assert_eq(save.get_fails(24), 1, "fails of 10 -> 15 -> 24")
	assert_eq(save.get_stars(64), 2, "stars of 48 -> 55 -> 64")
	assert_false(save.tutorial_seen(14), "seen of 4 went to 14, which version 5 forgets")
	assert_true(save.tutorial_popped(29), "popped of 13 -> 20 -> 29")
	assert_true(save.tutorial_seen(12), "1-3 keep their numbers in version 4: 3 -> 3 -> 12")
	assert_eq(save.get_stars(13), 0, "level 13 is version 4's new practice level 4")
	assert_false(_has(save, "tutorial", "seen_13"), "so its tutorial opens on its first visit")
	assert_false(_has(save, "progress", "stars_49"), "a number past 48 is dropped")
	assert_false(_has(save, "progress", "stars_58"))
	assert_eq(save.total_stars(), 6)
	assert_near(save.get_value("audio", "music_volume", 1.0), 0.4, "other sections are kept")
	assert_eq(save.get_value("meta", "levels_version", 0), 5)


## "fewest_<n>" (the fewest pieces of a win, Task 5.3) follows its level
## through the renumbers like every other numbered progress key.
func test_fewest_pieces_follows_its_level_through_a_renumber() -> void:
	_seed_v3_save({"stars_4": 3, "fewest_4": 2, "fewest_48": 5, "fewest_49": 9, "stars_1": 1, "fewest_1": 1})
	var save: Node = _manager()
	assert_eq(save.get_fewest_pieces(14), 2, "fewest of 4 -> 5 -> 14")
	assert_eq(save.get_fewest_pieces(64), 5, "fewest of 48 -> 55 -> 64")
	assert_eq(save.get_fewest_pieces(1), 1, "level 1 keeps its number")
	assert_eq(save.get_fewest_pieces(13), 0, "level 13 is version 4's new practice level 4")
	assert_false(_has(save, "progress", "fewest_49"), "a number past 48 is dropped")
	assert_false(_has(save, "progress", "fewest_58"))


## A version 3 "unlocked_through" moves to the new number of that level,
## and the stars chain past it counts too.
func test_v4_unlocked_through_moves_with_its_level() -> void:
	_seed_v3_save({"unlocked_through": 28, "stars_1": 1, "stars_28": 2, "stars_29": 1})
	var save: Node = _manager()
	assert_eq(save.get_value("progress", "unlocked_through", 0), _v5(_v4(30)), "28 open, 29 and 30 by stars -> 37 -> 46")
	for n: int in range(1, 47):
		assert_true(save.is_unlocked(n), "level %d open" % n)
	assert_false(save.is_unlocked(47))


func test_v4_stars_chain_reach() -> void:
	_seed_v3_save({"stars_1": 1, "stars_2": 1, "stars_3": 2, "stars_4": 1})
	var save: Node = _manager()
	assert_eq(save.get_value("progress", "unlocked_through", 0), 15, "5 was open -> 6 -> 15")
	assert_true(save.is_unlocked(13), "version 4's new practice level 4 (now 13) is open, unplayed")
	assert_true(save.is_unlocked(15))
	assert_false(save.is_unlocked(16), "level 15 (5 -> 6 -> 15) has no star yet")


func test_v4_runs_once() -> void:
	_seed_v3_save({"stars_1": 1, "stars_4": 1})
	var first: Node = _manager()
	first.record_result(13, 80, 1)
	first.flush()
	var second: Node = _manager()
	assert_eq(second.get_stars(14), 1, "not moved again")
	assert_eq(second.get_stars(15), 0)
	assert_eq(second.get_stars(13), 1, "a result of level 13 (version 4's new 4) stays on 13")


# ----------------------------------------------------------------------------
# Version 5 (first world design Part L, 2026-12-17): 55 levels renumbered
# among 64. Level 1 stays, every later level moves up by 9, and the nine
# levels 2-10 (the first stretch) are new.
# ----------------------------------------------------------------------------

func test_renumber_v5_table() -> void:
	assert_eq(SaveManagerScript.LEVELS_VERSION, 5)
	assert_eq(SaveManagerScript.RENUMBER_V5.size(), SaveManagerScript.V4_LEVEL_COUNT)
	assert_eq(_v5(1), 1, "level 1 stays")
	var taken: Dictionary = {}
	taken[1] = true
	for n: int in range(2, SaveManagerScript.V4_LEVEL_COUNT + 1):
		assert_eq(_v5(n), n + GameTypes.LEVEL_OFFSET_V5, "%d moves up by the offset" % n)
		taken[_v5(n)] = true
	assert_eq(_v5(55), 64, "the last level stays last")
	assert_eq(_v5(55), GameTypes.LEVEL_COUNT)
	var added: Array[int] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if not taken.has(n):
			added.append(n)
	var stretch: Array[int] = []
	for n: int in range(2, GameTypes.FIRST_STRETCH_LAST + 1):
		stretch.append(n)
	assert_eq(added, stretch, "the first stretch is what version 5 adds")
	assert_eq(added, [2, 3, 4, 5, 6, 7, 8, 9, 10] as Array[int])


## The brief's case: stars on 1, 2 and 55 end on 1, 11 and 64, and the reach
## 55 becomes 64. Every numbered key moves with its level.
func test_v5_moves_every_numbered_key() -> void:
	_seed_v4_save({"stars_1": 2, "stars_2": 3, "best_2": 640, "stars_55": 1, "fewest_1": 1, "fewest_55": 4,
			"attempts_20": 2, "fails_30": 1, "stars_56": 1, "unlocked_through": 55},
			{"seen_20": true, "popped_30": true, "seen_1": true})
	var save: Node = _manager()
	assert_eq(save.get_stars(1), 2, "level 1 keeps its stars")
	assert_eq(save.get_stars(11), 3, "stars of 2 -> 11")
	assert_eq(save.get_best_score(11), 640, "best of 2 -> 11")
	assert_eq(save.get_stars(64), 1, "stars of 55 -> 64")
	assert_eq(save.get_fewest_pieces(1), 1)
	assert_eq(save.get_fewest_pieces(64), 4, "fewest of 55 -> 64")
	assert_eq(save.get_attempts(29), 2, "attempts of 20 -> 29")
	assert_eq(save.get_fails(39), 1, "fails of 30 -> 39")
	assert_true(save.tutorial_seen(29), "seen of 20 -> 29")
	assert_true(save.tutorial_popped(39), "popped of 30 -> 39")
	assert_true(save.tutorial_seen(1), "level 1 keeps its tutorial facts")
	for n: int in range(2, GameTypes.FIRST_STRETCH_LAST + 1):
		assert_eq(save.get_stars(n), 0, "level %d is new" % n)
		assert_false(_has(save, "tutorial", "seen_%d" % n), "level %d's tutorial is unseen" % n)
	assert_false(_has(save, "progress", "stars_65"), "a number past 55 is dropped")
	assert_eq(save.total_stars(), 6)
	assert_eq(save.get_value("progress", "unlocked_through", 0), 64, "the reach 55 -> 64")
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		assert_true(save.is_unlocked(n), "level %d open" % n)
	assert_near(save.get_value("audio", "music_volume", 1.0), 0.4, "other sections are kept")
	assert_eq(save.get_value("meta", "levels_version", 0), 5)


## A corrupt version 4 save renumbers without an error and leaves no level
## key outside 1-64: a reach past the last level (99) becomes 64, numbers
## the 55-level table does not know (0, -1, 60, 99) are dropped, a key with
## no number keeps its name, and a value of the wrong type reads as zero.
func test_v5_corrupt_save_stays_in_range() -> void:
	_seed_v4_save({"unlocked_through": 99, "stars_60": 3, "stars_-1": 2, "stars_0": 1, "best_99": 500,
			"stars_1": 1, "stars_3": "three", "best_55": 900, "stars_": 2},
			{"seen_60": true, "popped_-5": true, "seen_0": true, "seen_4": true})
	var save: Node = _manager()
	var numbered: int = 0
	for section: String in ["progress", "tutorial"]:
		var config: ConfigFile = save.get("_config")
		for key: String in (config.get_section_keys(section) if config.has_section(section) else PackedStringArray()):
			var tail: String = key.substr(key.rfind("_") + 1)
			if tail.is_valid_int():
				var n: int = tail.to_int()
				numbered += 1
				assert_true(n >= 1 and n <= GameTypes.LEVEL_COUNT, "%s/%s is a level of 1-%d" % [section, key, GameTypes.LEVEL_COUNT])
	assert_eq(numbered, 4, "the numbered keys left: stars_1, stars_12, best_64 and seen_13")
	assert_eq(save.get_value("progress", "unlocked_through", 0), GameTypes.LEVEL_COUNT, "a reach of 99 -> 64")
	assert_eq(save.highest_unlocked(), GameTypes.LEVEL_COUNT)
	assert_false(save.is_unlocked(GameTypes.LEVEL_COUNT + 1), "nothing past the last level")
	assert_eq(save.get_stars(GameTypes.LEVEL_COUNT + 1), 0)
	assert_eq(save.get_stars(1), 1, "level 1 keeps its star")
	assert_eq(save.get_stars(12), 0, "a corrupt value (3 -> 12) reads as zero")
	assert_eq(save.get_best_score(64), 900, "best of 55 -> 64")
	assert_true(save.tutorial_seen(13), "seen of 4 -> 13 (11 and 14 forget theirs)")
	assert_eq(save.get_value("progress", "stars_", 0), 2, "a key with no number keeps its name")
	assert_eq(save.get_value("meta", "levels_version", 0), SaveManagerScript.LEVELS_VERSION)
	save.flush()
	var reloaded: Node = _manager()
	assert_eq(reloaded.get_value("progress", "unlocked_through", 0), GameTypes.LEVEL_COUNT, "kept on disk, not moved again")


## The reach of a version 4 save moves with its level; the new levels 2-10
## sit below it and are open, unplayed.
func test_v5_reach_opens_the_first_stretch() -> void:
	_seed_v4_save({"stars_1": 1, "stars_2": 1, "stars_3": 1})
	var save: Node = _manager()
	assert_eq(save.get_value("progress", "unlocked_through", 0), 13, "4 was open -> 13")
	for n: int in range(1, 14):
		assert_true(save.is_unlocked(n), "level %d open" % n)
	assert_false(save.is_unlocked(14), "level 13 (old 4) has no star yet")


## The waves step (11, old 2) and the countdown step (14, old 5) get new cues
## and tutorials: their tutorial facts and fails are forgotten once, also
## where stars or attempts would make an old save read them as seen. Their
## stars, best scores and attempts stay; other levels keep their facts.
func test_v5_forgets_the_tutorial_facts_of_11_and_14() -> void:
	_seed_v4_save({"stars_1": 1, "stars_2": 2, "best_2": 300, "attempts_2": 3, "fails_2": 2,
			"attempts_5": 1, "fails_5": 4, "fails_3": 5},
			{"seen_2": true, "popped_2": true, "seen_5": true, "popped_5": true, "seen_3": true, "popped_3": true})
	var save: Node = _manager()
	for n: int in [11, 14]:
		assert_false(save.tutorial_seen(n), "level %d opens its tutorial again" % n)
		assert_false(save.tutorial_popped(n), "level %d may pop it again" % n)
		assert_eq(save.get_fails(n), 0, "level %d's fails are forgotten" % n)
	assert_eq(save.get_stars(11), 2, "the stars stay")
	assert_eq(save.get_best_score(11), 300)
	assert_eq(save.get_attempts(11), 3, "the attempts stay")
	assert_eq(save.get_attempts(14), 1)
	assert_true(save.tutorial_seen(12), "level 12 (old 3) keeps its facts")
	assert_true(save.tutorial_popped(12))
	assert_eq(save.get_fails(12), 5)
	save.flush()
	var reloaded: Node = _manager()
	assert_false(reloaded.tutorial_seen(11), "kept on disk")
	reloaded.mark_tutorial_seen(14)
	reloaded.flush()
	var again: Node = _manager()
	assert_true(again.tutorial_seen(14), "forgotten once, not on every load")


## Returning testers meet the new stretch (design Part L): a migrated save
## with stars on 1 and 5 leads Play to level 2, then to the lowest level of
## 2-10 with no star, and back to the reach once all of 2-10 have one.
func test_v5_leads_to_the_first_stretch() -> void:
	_seed_v4_save({"stars_1": 1, "stars_5": 1})
	var save: Node = _manager()
	assert_eq(save.get_stars(14), 1, "stars of 5 -> 14")
	assert_true(save.get_value("progress", SaveManagerScript.FIRST_STRETCH_LEAD_KEY, false), "the lead flag is set")
	assert_eq(save.first_stretch_lead(), 2)
	save.record_result(2, 100, 1)
	assert_eq(save.first_stretch_lead(), 3, "the lowest level of 2-10 with no star")
	save.record_result(4, 100, 2)
	assert_eq(save.first_stretch_lead(), 3)
	for n: int in range(3, GameTypes.FIRST_STRETCH_LAST + 1):
		save.record_result(n, 100, 1)
	assert_eq(save.first_stretch_lead(), 0, "all of 2-10 have a star")
	assert_false(_has(save, "progress", SaveManagerScript.FIRST_STRETCH_LEAD_KEY), "the flag is cleared")
	assert_eq(save.highest_unlocked(), 15, "Play leads to the highest open level again (level 14 has a star)")
	save.flush()
	var reloaded: Node = _manager()
	assert_eq(reloaded.first_stretch_lead(), 0)


## The lead skips a level the caller cannot play (`playable`, e.g. a level
## with no file) and ends at 0 when none is left.
func test_lead_skips_levels_the_caller_cannot_play() -> void:
	_seed_v4_save({"stars_1": 1, "stars_2": 1})
	var save: Node = _manager()
	assert_eq(save.first_stretch_lead(), 2)
	assert_eq(save.first_stretch_lead(func(n: int) -> bool: return n >= 5), 5)
	assert_eq(save.first_stretch_lead(func(_n: int) -> bool: return false), 0)


## A pick in level select clears the lead for good.
func test_picking_a_level_clears_the_lead() -> void:
	_seed_v4_save({"stars_1": 1, "stars_2": 1})
	var save: Node = _manager()
	assert_eq(save.first_stretch_lead(), 2)
	save.clear_first_stretch_lead()
	assert_eq(save.first_stretch_lead(), 0)
	save.flush()
	var reloaded: Node = _manager()
	assert_eq(reloaded.first_stretch_lead(), 0, "not set again on the next load")


## Only a migrated save with progress gets the lead; a fresh save, a save
## with no progress and a current save do not.
func test_lead_only_on_a_migrated_save_with_progress() -> void:
	var fresh: Node = _manager()
	assert_eq(fresh.first_stretch_lead(), 0, "a fresh save")
	fresh.record_result(1, 100, 1)
	assert_eq(fresh.first_stretch_lead(), 0)
	_managers.erase(fresh)
	fresh.free()
	_delete_file()
	_seed_v4_save({})
	var empty: Node = _manager()
	assert_eq(empty.first_stretch_lead(), 0, "a version 4 save with no progress")
	assert_false(_has(empty, "progress", SaveManagerScript.FIRST_STRETCH_LEAD_KEY))
	_delete_file()
	var config: ConfigFile = _current_config()
	config.set_value("progress", "stars_1", 1)
	assert_eq(config.save(TEST_PATH), OK)
	var current: Node = _manager()
	assert_eq(current.first_stretch_lead(), 0, "a current save")


## The lead never points at a locked level: a migrated save whose level 1
## has no star leads nowhere.
func test_lead_needs_an_open_level() -> void:
	_seed_v4_save({"attempts_1": 2})
	var save: Node = _manager()
	assert_false(save.is_unlocked(2))
	assert_eq(save.first_stretch_lead(), 0)
	save.record_result(1, 100, 1)
	assert_eq(save.first_stretch_lead(), 2, "once level 1 has a star, level 2 is open")


## Reset progress forgets the lead with the rest.
func test_reset_progress_forgets_the_lead() -> void:
	_seed_v4_save({"stars_1": 1})
	var save: Node = _manager()
	assert_eq(save.first_stretch_lead(), 2)
	save.reset_progress()
	assert_eq(save.first_stretch_lead(), 0)


## The first stretch is played in order: a star on level 1 opens level 2,
## not level 11 (the first world's levels 2-10 all have files).
func test_level_1_opens_level_2_not_11() -> void:
	var save: Node = _manager()
	save.record_result(1, 100, 1)
	assert_true(save.is_unlocked(2))
	assert_false(save.is_unlocked(11), "level 10 has no star")
	assert_eq(save.highest_unlocked(), 2)
	for n: int in range(2, GameTypes.FIRST_STRETCH_LAST + 1):
		save.record_result(n, 100, 1)
	assert_true(save.is_unlocked(11), "level 10 has a star")
