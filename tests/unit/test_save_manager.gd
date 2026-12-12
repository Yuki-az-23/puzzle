extends "res://tests/test_base.gd"
## SaveManager: unlock logic, best results, persistence, and the level
## migrations (version 2: levels 1-10 rebuilt; version 3: 25 levels
## renumbered among 48; version 4: 48 renumbered among 55, spec 15.40).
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
	for n: int in range(2, 56):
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
	assert_eq(save.highest_unlocked(), 3)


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
	assert_false(save.is_unlocked(56))
	save.record_result(0, 999, 3)
	save.record_result(56, 999, 3)
	assert_eq(save.total_stars(), 0, "results for unknown levels are ignored")
	assert_eq(save.get_stars(56), 0)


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


func test_total_stars() -> void:
	var save: Node = _manager()
	save.record_result(1, 10, 3)
	save.record_result(2, 10, 2)
	save.record_result(3, 10, 1)
	save.record_result(55, 10, 3)
	assert_eq(save.total_stars(), 9)


func test_unlock_all_debug_flag() -> void:
	var save: Node = _manager()
	save.set("unlock_all", true)
	for n: int in range(1, 56):
		assert_true(save.is_unlocked(n))
	assert_false(save.is_unlocked(56), "still only 55 levels")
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
	assert_eq(save.note_attempt(56), 0)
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
	assert_eq(first.call("note_fail", 56), 0, "out of range")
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
## stars on 1-10, tutorial facts and fails on 1-12. Loading it runs both
## migrations, version 2 then version 3.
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


## The number among 55 of old level `n` (1-25): version 3, then version 4.
func _new(n: int) -> int:
	return SaveManagerScript.RENUMBER_V4[SaveManagerScript.RENUMBER_V3[n]]


## The number among 55 of level `n` among 48 (version 4).
func _v4(n: int) -> int:
	return SaveManagerScript.RENUMBER_V4[n]


## A version 3 save (48 levels), as written.
func _seed_v3_save(progress: Dictionary, tutorial: Dictionary = {}) -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "levels_version", 3)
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
		assert_false(_has(save, "tutorial", "seen_%d" % _new(n)), "seen of old %d" % n)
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
# then takes version 4 too, so the numbers below are among 55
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
	assert_eq(save.get_stars(5), 3, "stars of old 2 -> 4 -> 5")
	assert_eq(save.get_best_score(5), 640, "best of old 2 -> 5")
	assert_eq(save.get_attempts(20), 4, "attempts of old 5 -> 13 -> 20")
	assert_eq(save.get_fails(48), 2, "fails of old 19 -> 41 -> 48")
	assert_true(save.tutorial_seen(48), "seen of old 19 -> 48")
	assert_true(save.tutorial_popped(48), "popped of old 19 -> 48")
	assert_true(_has(save, "tutorial", "seen_5"), "seen of old 2 -> 5")
	assert_eq(save.get_stars(2), 0, "level 2 is a practice level")
	assert_false(_has(save, "progress", "stars_2"))
	assert_false(_has(save, "progress", "fails_26"), "level 26 is old 7, which had none")
	assert_false(_has(save, "tutorial", "seen_2"), "the practice level 2 is unseen")
	assert_false(save.tutorial_seen(2), "so its tutorial opens on its first visit")
	assert_false(_has(save, "progress", "stars_26"), "a number past 25 is dropped")
	assert_eq(save.total_stars(), 5)
	assert_near(save.get_value("audio", "music_volume", 1.0), 0.4, "other sections are kept")
	assert_eq(save.get_value("meta", "levels_version", 0), 4)


## "unlocked_through" keeps the player's reach: every level up to the new
## number of the highest old level that was open is open, the practice
## levels before it too, and the normal rule goes on from there.
func test_v3_unlocked_through_keeps_reach() -> void:
	_seed_v2_save({"stars_1": 2, "stars_2": 1, "stars_3": 1})
	var save: Node = _manager()
	assert_eq(save.get_value("progress", "unlocked_through", 0), 15, "old 4 was open -> 10 -> 15")
	for n: int in range(1, 16):
		assert_true(save.is_unlocked(n), "level %d open" % n)
	assert_false(save.is_unlocked(16), "level 15 has no star yet")
	save.record_result(15, 100, 1)
	assert_true(save.is_unlocked(16), "the normal rule goes on")
	assert_eq(save.highest_unlocked(), 16)


func test_v3_a_gap_ends_the_reach() -> void:
	_seed_v2_save({"stars_1": 2, "stars_3": 3})
	var save: Node = _manager()
	assert_eq(save.get_value("progress", "unlocked_through", 0), 5, "old 2 was the highest open level -> 4 -> 5")
	assert_true(save.is_unlocked(5))
	assert_false(save.is_unlocked(6))
	assert_eq(save.get_stars(10), 3, "the stars of old 3 still move (-> 7 -> 10)")


func test_v3_with_no_star_writes_no_reach() -> void:
	_seed_v2_save({"attempts_1": 2})
	var save: Node = _manager()
	assert_false(_has(save, "progress", "unlocked_through"))
	assert_false(save.is_unlocked(2))
	assert_eq(save.get_attempts(1), 2)


func test_v3_runs_once() -> void:
	_seed_v2_save({"stars_1": 1, "stars_2": 1}, {"seen_2": true})
	var first: Node = _manager()
	assert_eq(first.get_stars(5), 1)
	first.record_result(2, 50, 2)
	first.mark_tutorial_seen(6)
	first.flush()
	var second: Node = _manager()
	assert_eq(second.get_stars(5), 1, "not moved again to 6")
	assert_eq(second.get_stars(6), 0)
	assert_eq(second.get_stars(2), 2, "a result of the practice level 2 stays on 2")
	assert_true(second.tutorial_seen(6), "a new fact stays on its number")
	assert_true(second.tutorial_seen(5))
	assert_false(_has(second, "tutorial", "seen_7"))
	assert_eq(second.get_value("progress", "unlocked_through", 0), 10, "the reach is kept, not raised")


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
## facts and fails), then version 3 and version 4 (the numbers move): so old
## 3's fact is gone, not moved to 7 and 10, and old 12's moves to 30 and 37.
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
	assert_false(_has(save, "tutorial", "seen_10"), "old 3's fact was forgotten by version 2, not moved")
	assert_false(_has(save, "tutorial", "seen_7"))
	assert_false(_has(save, "tutorial", "seen_3"))
	assert_false(_has(save, "tutorial", "popped_26"), "old 7's popped was forgotten")
	assert_true(_has(save, "tutorial", "seen_37"), "old 12 -> 30 -> 37")
	assert_false(_has(save, "tutorial", "seen_30"))
	assert_false(_has(save, "tutorial", "seen_12"))
	assert_eq(save.get_fails(20), 0, "old 5's fails were forgotten")
	assert_eq(save.get_fails(40), 4, "old 15 -> 33 -> 40")
	assert_eq(save.get_stars(1), 1)
	assert_eq(save.get_value("progress", "unlocked_through", 0), 5, "old 2 was open -> 4 -> 5")
	assert_eq(save.get_value("meta", "levels_version", 0), 4)
	var on_disk: ConfigFile = ConfigFile.new()
	assert_eq(on_disk.load(TEST_PATH), OK)
	assert_eq(on_disk.get_value("meta", "levels_version", 0), 4, "a migrated save is written at once, before any flush")
	assert_true(on_disk.has_section_key("tutorial", "seen_37"))


# ----------------------------------------------------------------------------
# Version 4 (spec 15.40 amended 2026-12-12): 48 levels renumbered among 55
# ----------------------------------------------------------------------------

func test_renumber_v4_table() -> void:
	assert_eq(SaveManagerScript.LEVELS_VERSION, 4)
	assert_eq(SaveManagerScript.RENUMBER_V4.size(), 48)
	var previous: int = 0
	var taken: Dictionary = {}
	for n: int in range(1, 49):
		assert_true(_v4(n) > previous and _v4(n) <= GameTypes.LEVEL_COUNT, "%d -> %d" % [n, _v4(n)])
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
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if not taken.has(n):
			added.append(n)
	assert_eq(added, [4, 8, 9, 13, 14, 18, 19] as Array[int], "the practice levels added in version 4")


func test_v4_moves_every_numbered_key() -> void:
	_seed_v3_save({"stars_4": 3, "best_4": 230, "attempts_7": 2, "fails_10": 1, "stars_48": 2, "stars_49": 1, "stars_1": 1},
			{"seen_4": true, "popped_13": true, "seen_3": true})
	var save: Node = _manager()
	assert_eq(save.get_stars(5), 3, "stars of 4 -> 5")
	assert_eq(save.get_best_score(5), 230, "best of 4 -> 5")
	assert_eq(save.get_attempts(10), 2, "attempts of 7 -> 10")
	assert_eq(save.get_fails(15), 1, "fails of 10 -> 15")
	assert_eq(save.get_stars(55), 2, "stars of 48 -> 55")
	assert_true(save.tutorial_seen(5), "seen of 4 -> 5")
	assert_true(save.tutorial_popped(20), "popped of 13 -> 20")
	assert_true(save.tutorial_seen(3), "1-3 keep their numbers")
	assert_eq(save.get_stars(4), 0, "level 4 is a new practice level")
	assert_false(_has(save, "tutorial", "seen_4"), "so its tutorial opens on its first visit")
	assert_false(_has(save, "progress", "stars_49"), "a number past 48 is dropped")
	assert_eq(save.total_stars(), 6)
	assert_near(save.get_value("audio", "music_volume", 1.0), 0.4, "other sections are kept")
	assert_eq(save.get_value("meta", "levels_version", 0), 4)


## A version 3 "unlocked_through" moves to the new number of that level,
## and the stars chain past it counts too.
func test_v4_unlocked_through_moves_with_its_level() -> void:
	_seed_v3_save({"unlocked_through": 28, "stars_1": 1, "stars_28": 2, "stars_29": 1})
	var save: Node = _manager()
	assert_eq(save.get_value("progress", "unlocked_through", 0), _v4(30), "28 open, 29 and 30 by stars -> 37")
	for n: int in range(1, 38):
		assert_true(save.is_unlocked(n), "level %d open" % n)
	assert_false(save.is_unlocked(38))


func test_v4_stars_chain_reach() -> void:
	_seed_v3_save({"stars_1": 1, "stars_2": 1, "stars_3": 2, "stars_4": 1})
	var save: Node = _manager()
	assert_eq(save.get_value("progress", "unlocked_through", 0), 6, "5 was open -> 6")
	assert_true(save.is_unlocked(4), "the new practice level 4 is open, unplayed")
	assert_true(save.is_unlocked(6))
	assert_false(save.is_unlocked(7), "level 6 (old 5) has no star yet")


func test_v4_runs_once() -> void:
	_seed_v3_save({"stars_1": 1, "stars_4": 1})
	var first: Node = _manager()
	first.record_result(4, 80, 1)
	first.flush()
	var second: Node = _manager()
	assert_eq(second.get_stars(5), 1, "not moved again to 6")
	assert_eq(second.get_stars(6), 0)
	assert_eq(second.get_stars(4), 1, "a result of the new level 4 stays on 4")
