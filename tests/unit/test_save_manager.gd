extends "res://tests/test_base.gd"
## SaveManager: unlock logic, best results, persistence.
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
func _manager() -> Node:
	var manager: Node = SaveManagerScript.new()
	manager.set("save_path", TEST_PATH)
	manager.call("load_from_disk")
	_managers.append(manager)
	return manager


func test_fresh_save_has_only_level_one_unlocked() -> void:
	var save: Node = _manager()
	assert_true(save.is_unlocked(1))
	for n: int in range(2, 26):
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
	assert_false(save.is_unlocked(26))
	save.record_result(0, 999, 3)
	save.record_result(26, 999, 3)
	assert_eq(save.total_stars(), 0, "results for unknown levels are ignored")
	assert_eq(save.get_stars(26), 0)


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
	save.record_result(25, 10, 3)
	assert_eq(save.total_stars(), 9)


func test_unlock_all_debug_flag() -> void:
	var save: Node = _manager()
	save.set("unlock_all", true)
	for n: int in range(1, 26):
		assert_true(save.is_unlocked(n))
	assert_false(save.is_unlocked(26), "still only 25 levels")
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
	var config: ConfigFile = ConfigFile.new()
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
	assert_eq(save.note_attempt(26), 0)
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
	assert_eq(first.call("note_fail", 26), 0, "out of range")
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


## A save from before spec 15.30 (attempts or stars, no tutorial section):
## a level already finished counts as seen, an unplayed one does not.
func test_older_save_counts_finished_levels_as_seen() -> void:
	var config := ConfigFile.new()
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
	var config := ConfigFile.new()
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


## A save from before levels_version 2: stars on 1-10, tutorial facts on 1-12.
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


func _has(save: Node, section: String, key: String) -> bool:
	return save.get_value(section, key, null) != null


func test_new_levels_reset_tutorial_flags_once() -> void:
	_seed_old_save()
	var save: Node = _manager()
	for n: int in range(1, 11):
		assert_false(_has(save, "tutorial", "seen_%d" % n), "seen_%d" % n)
		assert_false(_has(save, "tutorial", "popped_%d" % n), "popped_%d" % n)
		assert_false(_has(save, "progress", "fails_%d" % n), "fails_%d" % n)
	for n: int in range(11, 13):
		assert_true(_has(save, "tutorial", "seen_%d" % n), "seen_%d kept" % n)
		assert_true(_has(save, "tutorial", "popped_%d" % n), "popped_%d kept" % n)
		assert_eq(save.get_fails(n), 3, "fails_%d kept" % n)
	assert_eq(save.get_value("meta", "levels_version", 0), 2)


func test_new_levels_keep_progress() -> void:
	_seed_old_save()
	var save: Node = _manager()
	for n: int in range(1, 11):
		assert_eq(save.get_stars(n), 2, "stars %d" % n)
		assert_eq(save.get_best_score(n), 100 + n, "best %d" % n)
	for n: int in range(1, 12):
		assert_true(save.is_unlocked(n), "unlocked %d" % n)
	assert_false(save.is_unlocked(12))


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
	assert_eq(save.get_value("meta", "levels_version", 0), 2)
	save.flush()
	var config: ConfigFile = ConfigFile.new()
	assert_eq(config.load(TEST_PATH), OK, "stored")
	assert_eq(config.get_sections().size(), 1)
	assert_eq(config.get_section_keys("meta").size(), 1)
