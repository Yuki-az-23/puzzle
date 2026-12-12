extends Node
## Level progress, best scores and small persistent values (autoload "SaveManager").
##
## File: user://save.cfg (ConfigFile). Saves are debounced like
## SettingsManager: changes are written half a second after the last change,
## and immediately when the window closes or loses focus. Call flush() to
## write right away. At startup a save made under the game's working name is
## copied in first, once (src/systems/legacy_user_data.gd, spec 15.20).
##
## Unlock rule: level 1 is always unlocked; level n is unlocked when level
## n - 1 has at least 1 star, or when n is at most "progress/unlocked_through"
## (written by the version 3 and 4 migrations below, so a returning player keeps
## every level they had reached; the practice levels inserted before it are
## open but unplayed).
##
## The "progress" section belongs to this class (keys "stars_<n>",
## "best_<n>", "attempts_<n>", the count of finished attempts that the play
## report sends, spec 15.21, and "fails_<n>", the finished tries that were not
## won, spec 15.30). So does the "tutorial" section (spec 15.30): "seen_<n>"
## (the tutorial was opened on level n, by any route; a save without it reads
## a finished level as seen) and "popped_<n>" (it was
## opened once after two tries that were not won); TutorialPolicy
## (src/systems/tutorial_policy.gd) reads them. reset_progress() forgets both
## sections; reset_tutorials() only the tutorial facts;
## mark_all_tutorials_seen() marks every level's tutorial seen (tests and
## tools that are not about the first visit, spec 15.40). The "meta" section
## holds "levels_version" (LEVELS_VERSION): a save below it that has any
## progress loses the tutorial facts and fail counts of levels 1-10 once, as
## those levels became new puzzles; stars, best scores, unlocks and levels
## 11-25 are kept (migrate_levels()). Version 3 (spec 15.40, 2026-12-12)
## renumbers a save from 25 levels to 48: every "<name>_<n>" key of the
## progress and tutorial sections moves from old level n to RENUMBER_V3[n],
## and "unlocked_through" keeps the player's reach. Version 4 (spec 15.40
## amended 2026-12-12) renumbers a save from 48 levels to 55 the same way
## (RENUMBER_V4); a save below 3 takes version 3 first, then version 4. The "timer" section holds "explained"
## (spec 15.36, Task 29): the first countdown of this save has said
## "Settings can give more time." (WavePacer), so later ones do not;
## timer_explained() / mark_timer_explained(); reset_progress() forgets it
## with the rest. Other code may keep its own values in other sections through
## get_value() / set_value(), e.g. set_value("audio", "sfx_volume", 0.8).

## Stars or best score of a level changed, or progress was reset.
signal progress_changed()

const LegacyUserData := preload("res://src/systems/legacy_user_data.gd")

const SAVE_PATH: String = "user://save.cfg"
const SECTION_PROGRESS: String = "progress"
const SECTION_TUTORIAL: String = "tutorial"
const SECTION_META: String = "meta"
const SECTION_TIMER: String = "timer"
## Raised when levels are rebuilt; 2 = levels 1-10 are the new boards,
## 3 = the 25 levels renumbered among 48 (spec 15.40), 4 = the 48 levels
## renumbered among 55 (spec 15.40 amended 2026-12-12).
const LEVELS_VERSION: int = 4
const REBUILT_LEVELS_LAST: int = 10
## Version 3: old level number (1-25) -> its number among 48. The 23 numbers
## not in this table are the practice levels added then.
const RENUMBER_V3: Dictionary[int, int] = {
	1: 1, 2: 4, 3: 7, 4: 10, 5: 13, 6: 16, 7: 19, 8: 22, 9: 25, 10: 28,
	11: 29, 12: 30, 13: 31, 14: 32, 15: 33, 16: 35, 17: 38, 18: 39, 19: 41,
	20: 42, 21: 44, 22: 45, 23: 46, 24: 47, 25: 48,
}
const OLD_LEVEL_COUNT: int = 25
## Version 4: level number among 48 -> its number among 55 (1-3 stay, 4-6
## +1, 7-9 +3, 10-12 +5, 13-48 +7). The 7 numbers not in this table (4, 8,
## 9, 13, 14, 18, 19) are the practice levels added then.
const RENUMBER_V4: Dictionary[int, int] = {
	1: 1, 2: 2, 3: 3, 4: 5, 5: 6, 6: 7, 7: 10, 8: 11, 9: 12, 10: 15, 11: 16,
	12: 17, 13: 20, 14: 21, 15: 22, 16: 23, 17: 24, 18: 25, 19: 26, 20: 27,
	21: 28, 22: 29, 23: 30, 24: 31, 25: 32, 26: 33, 27: 34, 28: 35, 29: 36,
	30: 37, 31: 38, 32: 39, 33: 40, 34: 41, 35: 42, 36: 43, 37: 44, 38: 45,
	39: 46, 40: 47, 41: 48, 42: 49, 43: 50, 44: 51, 45: 52, 46: 53, 47: 54,
	48: 55,
}
const V3_LEVEL_COUNT: int = 48
const UNLOCKED_THROUGH_KEY: String = "unlocked_through"
const SAVE_DEBOUNCE_SEC: float = 0.5
const LEVEL_COUNT: int = 55
const MAX_STARS: int = 3

## Where the save lives. Tests point this at a scratch file before load_from_disk().
var save_path: String = SAVE_PATH
## Debug: every level counts as unlocked. Not saved.
var unlock_all: bool = false

var _config: ConfigFile = ConfigFile.new()
var _save_pending: bool = false
var _save_timer: Timer = null


func _ready() -> void:
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DEBOUNCE_SEC
	_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_save_timer.timeout.connect(_write_to_disk)
	add_child(_save_timer)
	# A save made before the game was renamed lives in the old user folder.
	LegacyUserData.adopt_at_startup(SAVE_PATH.get_file())
	load_from_disk()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			flush()


## True when level `n` (1-based) may be played.
func is_unlocked(n: int) -> bool:
	if n < 1 or n > LEVEL_COUNT:
		return false
	if n == 1 or unlock_all:
		return true
	if n <= _read_int(SECTION_PROGRESS, UNLOCKED_THROUGH_KEY):
		return true
	return get_stars(n - 1) >= 1


## Best star count for level `n` (0-3; 0 when never won).
func get_stars(n: int) -> int:
	return clampi(_read_int(SECTION_PROGRESS, "stars_%d" % n), 0, MAX_STARS)


## Best score for level `n` (0 when never played).
func get_best_score(n: int) -> int:
	return maxi(0, _read_int(SECTION_PROGRESS, "best_%d" % n))


## Records a finished attempt at level `n`. Keeps the best of each value
## separately (stars never go down, the best score never goes down). Pass
## stars = 0 for a failed attempt. Ignores level numbers outside 1-55.
func record_result(n: int, score: int, stars: int) -> void:
	if n < 1 or n > LEVEL_COUNT:
		return
	var changed: bool = false
	var new_stars: int = clampi(stars, 0, MAX_STARS)
	if new_stars > get_stars(n):
		_config.set_value(SECTION_PROGRESS, "stars_%d" % n, new_stars)
		changed = true
	if score > get_best_score(n):
		_config.set_value(SECTION_PROGRESS, "best_%d" % n, score)
		changed = true
	if changed:
		_request_save()
		progress_changed.emit()


## Counts one more finished attempt at level `n` (won or not) and returns
## the new count (1 on the first). Does not emit progress_changed: the count
## changes no star or unlock. 0 for level numbers outside 1-55.
func note_attempt(n: int) -> int:
	if n < 1 or n > LEVEL_COUNT:
		return 0
	var count: int = get_attempts(n) + 1
	_config.set_value(SECTION_PROGRESS, "attempts_%d" % n, count)
	_request_save()
	return count


## Finished attempts at level `n` so far (0 when never finished).
func get_attempts(n: int) -> int:
	return maxi(0, _read_int(SECTION_PROGRESS, "attempts_%d" % n))


## One more finished try at level `n` that was not won (overload, stasis,
## goal not met; spec 15.30). Returns the new count (1 on the first); 0 for
## level numbers outside 1-55. Saved; does not emit progress_changed.
func note_fail(n: int) -> int:
	if n < 1 or n > LEVEL_COUNT:
		return 0
	var count: int = get_fails(n) + 1
	_config.set_value(SECTION_PROGRESS, "fails_%d" % n, count)
	_request_save()
	return count


## Finished tries at level `n` that were not won (0 when none).
func get_fails(n: int) -> int:
	return maxi(0, _read_int(SECTION_PROGRESS, "fails_%d" % n))


## Remembers that the tutorial of level `n` was opened (any route). Ignores
## level numbers outside 1-55.
func mark_tutorial_seen(n: int) -> void:
	_mark_tutorial("seen_%d" % n, n)


## True when the tutorial of level `n` was opened before. A save from a
## build before spec 15.30 has no "seen_<n>": there a level that was already
## finished once (an attempt or a star) counts as seen, so a returning player
## is not shown level 1 or 2's tutorial again. A stored "seen_<n>" (true, or
## the false that reset_tutorials() writes) always wins over that guess.
## Since spec 15.40 every level opens its tutorial on a fresh start while
## this is false (TutorialPolicy, REASON_FIRST_VISIT).
func tutorial_seen(n: int) -> bool:
	if n < 1 or n > LEVEL_COUNT:
		return false
	var key: String = "seen_%d" % n
	if _config.has_section_key(SECTION_TUTORIAL, key):
		return _read_flag(SECTION_TUTORIAL, key)
	return get_attempts(n) > 0 or get_stars(n) > 0


## Marks the tutorial of every level 1-55 seen, so no fresh start opens it
## for a first visit (spec 15.40); fails and popped are not touched. For tests
## and tools that load levels and are not about the first visit; a test of a
## first visit calls reset_tutorials() instead.
func mark_all_tutorials_seen() -> void:
	for n: int in range(1, LEVEL_COUNT + 1):
		_config.set_value(SECTION_TUTORIAL, "seen_%d" % n, true)
	_request_save()


## Remembers that level `n` opened its tutorial after two tries that were not
## won, so it does not do that again. Ignores level numbers outside 1-55.
func mark_tutorial_popped(n: int) -> void:
	_mark_tutorial("popped_%d" % n, n)


## True when level `n` already opened its tutorial after two tries.
func tutorial_popped(n: int) -> bool:
	return n >= 1 and n <= LEVEL_COUNT and _read_flag(SECTION_TUTORIAL, "popped_%d" % n)


## Forgets seen and popped of every level and every fail count; stars, best
## scores and attempt counts stay. A level with an attempt or a star gets an
## explicit "seen_<n>" = false, so tutorial_seen() does not guess "seen" from
## them. reset_progress() forgets all of it too; tests call this before
## loading a level whose first visit they check.
func reset_tutorials() -> void:
	if _config.has_section(SECTION_TUTORIAL):
		_config.erase_section(SECTION_TUTORIAL)
	for n: int in range(1, LEVEL_COUNT + 1):
		if get_attempts(n) > 0 or get_stars(n) > 0:
			_config.set_value(SECTION_TUTORIAL, "seen_%d" % n, false)
	if _config.has_section(SECTION_PROGRESS):
		for key: String in _config.get_section_keys(SECTION_PROGRESS):
			if key.begins_with("fails_"):
				_config.erase_section_key(SECTION_PROGRESS, key)
	_request_save()


## True once the first countdown of this save has named Settings (spec 15.36).
func timer_explained() -> bool:
	return _read_flag(SECTION_TIMER, "explained")


## Remembers that the first countdown of this save named Settings.
func mark_timer_explained() -> void:
	if timer_explained():
		return
	_config.set_value(SECTION_TIMER, "explained", true)
	_request_save()


## Sum of the best stars of all levels (0-75).
func total_stars() -> int:
	var total: int = 0
	for n: int in range(1, LEVEL_COUNT + 1):
		total += get_stars(n)
	return total


## Highest unlocked level number (at least 1).
func highest_unlocked() -> int:
	var highest: int = 1
	for n: int in range(1, LEVEL_COUNT + 1):
		if is_unlocked(n):
			highest = n
	return highest


## Forgets all stars, best scores, attempt and fail counts, the tutorial
## facts (seen, popped) and the timer note (timer_explained()), so the save
## is as fresh as a new one. Values in other sections are kept.
func reset_progress() -> void:
	if _config.has_section(SECTION_PROGRESS):
		_config.erase_section(SECTION_PROGRESS)
	if _config.has_section(SECTION_TUTORIAL):
		_config.erase_section(SECTION_TUTORIAL)
	if _config.has_section(SECTION_TIMER):
		_config.erase_section(SECTION_TIMER)
	_request_save()
	progress_changed.emit()


## Reads a stored value from any section; `default` when it is not there.
func get_value(section: String, key: String, default: Variant = null) -> Variant:
	if not _config.has_section_key(section, key):
		return default
	return _config.get_value(section, key)


## Stores a value in any section (do not use the "progress", "tutorial" or
## "timer" section) and
## schedules a save.
func set_value(section: String, key: String, value: Variant) -> void:
	_config.set_value(section, key, value)
	_request_save()


## Writes any pending changes to disk now.
func flush() -> void:
	if _save_pending:
		_write_to_disk()


## Replaces the in-memory state with what is stored at save_path. A missing
## file means a fresh save. Called automatically at startup.
func load_from_disk() -> void:
	_config = ConfigFile.new()
	_save_pending = false
	var err: Error = _config.load(save_path)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_warning("SaveManager: could not read %s (%s), starting fresh" % [save_path, error_string(err)])
		_config = ConfigFile.new()
	_migrate_levels()


## Runs once per save: below version 2, a save with progress forgets the
## tutorial facts and fail counts of levels 1-REBUILT_LEVELS_LAST; below
## version 3 its level numbers move to RENUMBER_V3, below version 4 (after
## that) to RENUMBER_V4 (_renumber()); then the version is stored so none
## runs again (written at once after a migration, debounced on a fresh save).
func _migrate_levels() -> void:
	var stored: Variant = get_value(SECTION_META, "levels_version", 0)
	var version: int = stored if typeof(stored) == TYPE_INT else 0
	if version >= LEVELS_VERSION:
		return
	var has_progress: bool = _config.has_section(SECTION_PROGRESS) \
			and not _config.get_section_keys(SECTION_PROGRESS).is_empty()
	if has_progress and version < 2:
		for n: int in range(1, REBUILT_LEVELS_LAST + 1):
			for key: String in ["seen_%d" % n, "popped_%d" % n]:
				if _config.has_section_key(SECTION_TUTORIAL, key):
					_config.erase_section_key(SECTION_TUTORIAL, key)
			if _config.has_section_key(SECTION_PROGRESS, "fails_%d" % n):
				_config.erase_section_key(SECTION_PROGRESS, "fails_%d" % n)
	if has_progress and version < 3:
		_renumber(RENUMBER_V3, OLD_LEVEL_COUNT)
	if has_progress and version < 4:
		_renumber(RENUMBER_V4, V3_LEVEL_COUNT)
	_config.set_value(SECTION_META, "levels_version", LEVELS_VERSION)
	if has_progress:
		_write_to_disk()
	else:
		_request_save()


## Versions 3 and 4: moves every "<name>_<old>" key of the progress and
## tutorial sections to "<name>_<new>" (`table`, old number -> new; a key
## for a number not in it is dropped), and stores the new number of the
## highest level the old save had unlocked (unlocked 1 to it without a gap,
## by stars or by an earlier "unlocked_through"; `old_count` levels then) as
## "unlocked_through".
func _renumber(table: Dictionary[int, int], old_count: int) -> void:
	var reach_old: int = _read_int(SECTION_PROGRESS, UNLOCKED_THROUGH_KEY)
	var highest_old: int = 1
	for n: int in range(2, old_count + 1):
		if n <= reach_old or clampi(_read_int(SECTION_PROGRESS, "stars_%d" % (n - 1)), 0, MAX_STARS) >= 1:
			highest_old = n
		else:
			break
	for section: String in [SECTION_PROGRESS, SECTION_TUTORIAL]:
		if not _config.has_section(section):
			continue
		var moved: Dictionary = {}
		for key: String in _config.get_section_keys(section):
			var cut: int = key.rfind("_")
			var tail: String = key.substr(cut + 1) if cut > 0 else ""
			if not tail.is_valid_int():
				moved[key] = _config.get_value(section, key)
				continue
			var old_n: int = tail.to_int()
			if table.has(old_n):
				moved["%s_%d" % [key.substr(0, cut), table[old_n]]] = _config.get_value(section, key)
		_config.erase_section(section)
		for key: String in moved:
			_config.set_value(section, key, moved[key])
	if highest_old > 1:
		_config.set_value(SECTION_PROGRESS, UNLOCKED_THROUGH_KEY, table[highest_old])


func _request_save() -> void:
	_save_pending = true
	# Without the scene tree (unit tests) there is no timer: call flush().
	if _save_timer != null and _save_timer.is_inside_tree():
		_save_timer.start()


func _write_to_disk() -> void:
	if _save_timer != null:
		_save_timer.stop()
	_save_pending = false
	var err: Error = _config.save(save_path)
	if err != OK:
		push_warning("SaveManager: could not save %s (%s)" % [save_path, error_string(err)])


func _mark_tutorial(key: String, n: int) -> void:
	if n < 1 or n > LEVEL_COUNT:
		return
	if _read_flag(SECTION_TUTORIAL, key):
		return
	_config.set_value(SECTION_TUTORIAL, key, true)
	_request_save()


## Stored flag: true only for a stored bool true; false when missing or of
## any other type (a hand-edited or damaged save), without comparing types.
func _read_flag(section: String, key: String) -> bool:
	var value: Variant = get_value(section, key, false)
	return typeof(value) == TYPE_BOOL and value == true


## Stored int, or 0 when missing or not a number.
func _read_int(section: String, key: String) -> int:
	var value: Variant = get_value(section, key, 0)
	if typeof(value) == TYPE_INT:
		return value
	if typeof(value) == TYPE_FLOAT:
		return int(value)
	return 0
