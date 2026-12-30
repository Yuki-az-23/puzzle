extends "res://tests/test_base.gd"
## Where the creator splash's Continue leads (spec 15.37, first run):
## level 1 on a save with no star and a level 1 file, the first stretch
## lead's level when the save has one (first world design Part L:
## SaveManager.first_stretch_lead() above 0 wins), else the title. The save
## shapes below go through a real SaveManager on a scratch file, never the
## player's save. What Continue says about itself (its description and its
## tooltip) follows the same route: route_level() and continue_hint().

const CreatorSplash := preload("res://src/menus/creator_splash.gd")
const SaveManagerScript := preload("res://src/levels/save_manager.gd")
const TEST_PATH: String = "user://test_splash_route.cfg"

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


## A save written by an older build at `version`, with these progress keys.
func _seed_save(version: int, progress: Dictionary) -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "levels_version", version)
	for key: String in progress:
		config.set_value("progress", key, progress[key])
	assert_eq(config.save(TEST_PATH), OK)


## Every level of the first stretch counts as playable (each has a board
## file); `none` plays none of them (as if the files were missing).
func _all(_n: int) -> bool:
	return true


func _none(_n: int) -> bool:
	return false


## What continue_on() asks: route_target() fed by the save.
func _route(save: Node, playable: Callable) -> StringName:
	var lead: int = save.first_stretch_lead(playable)
	return CreatorSplash.route_target(save.total_stars(), true, lead)


func test_route() -> void:
	assert_eq(CreatorSplash.route_target(0, true), &"game", "no star and a level 1 file: the board")
	assert_eq(CreatorSplash.route_target(1, true), &"title", "one star: the title")
	assert_eq(CreatorSplash.route_target(0, false), &"title", "no level 1 file: the title")
	assert_eq(CreatorSplash.route_target(5, false), &"title", "stars and no file: the title")


## The level Continue opens, 0 for the title: the one number that the
## route, the navigation and the button's description are all read from.
func test_route_level() -> void:
	assert_eq(CreatorSplash.route_level(0, true), 1, "no star and a level 1 file: level 1")
	assert_eq(CreatorSplash.route_level(1, true), 0, "one star: the title")
	assert_eq(CreatorSplash.route_level(0, false), 0, "no level 1 file: the title")
	assert_eq(CreatorSplash.route_level(7, true, 4), 4, "a lead wins over the stars")
	assert_eq(CreatorSplash.route_level(0, true, 2), 2, "and over level 1")
	assert_eq(CreatorSplash.route_level(3, false, 2), 2)
	assert_eq(CreatorSplash.route_level(3, true, -1), 0, "a lead below 0 is none")
	for stars: int in [0, 1, 9]:
		for has_one: bool in [true, false]:
			for lead: int in [-1, 0, 2, GameTypes.FIRST_STRETCH_LAST]:
				var level: int = CreatorSplash.route_level(stars, has_one, lead)
				assert_eq(CreatorSplash.route_target(stars, has_one, lead), &"game" if level > 0 else &"title",
					"stars %d, level 1 %s, lead %d: the screen is the level's board or the title" % [stars, has_one, lead])


## Continue said "Opens the title screen." wherever it led. It says where it
## leads, in the words of the title's Play button.
func test_continue_says_where_it_leads() -> void:
	assert_eq(CreatorSplash.continue_hint(1, "First Pulse"), "Starts level 1, First Pulse.")
	assert_eq(CreatorSplash.continue_hint(2, "Downstream"), "Starts level 2, Downstream.")
	assert_eq(CreatorSplash.continue_hint(0, ""), "Opens the title screen.")
	assert_eq(CreatorSplash.continue_hint(0, "First Pulse"), "Opens the title screen.", "no level: the name is not read")


## The saves of test_migrated_save... and test_saves_without_a_lead...: the
## hint names the level the route opens.
func test_the_hint_follows_the_save() -> void:
	var fresh: Node = _manager()
	var level: int = CreatorSplash.route_level(fresh.total_stars(), true, fresh.first_stretch_lead(Callable(self, "_all")))
	assert_eq(CreatorSplash.continue_hint(level, "First Pulse"), "Starts level 1, First Pulse.", "a fresh save")
	fresh.record_result(1, 100, 1)
	level = CreatorSplash.route_level(fresh.total_stars(), true, fresh.first_stretch_lead(Callable(self, "_all")))
	assert_eq(CreatorSplash.continue_hint(level, "First Pulse"), "Opens the title screen.", "a save with a star")
	_managers.erase(fresh)
	fresh.free()
	_delete_file()
	_seed_save(4, {"stars_1": 2, "stars_5": 1, "best_5": 400})
	var returning: Node = _manager()
	level = CreatorSplash.route_level(returning.total_stars(), true, returning.first_stretch_lead(Callable(self, "_all")))
	assert_eq(level, 2)
	assert_eq(CreatorSplash.continue_hint(level, "Downstream"), "Starts level 2, Downstream.", "a returning save with a lead")


## A lead of 0 (or below, never written) routes exactly as before the lead.
func test_no_lead_keeps_the_routing() -> void:
	for lead: int in [0, -1]:
		assert_eq(CreatorSplash.route_target(0, true, lead), &"game", "lead %d, no star and a level 1 file: the board" % lead)
		assert_eq(CreatorSplash.route_target(1, true, lead), &"title", "lead %d, one star: the title" % lead)
		assert_eq(CreatorSplash.route_target(0, false, lead), &"title", "lead %d, no level 1 file: the title" % lead)
		assert_eq(CreatorSplash.route_target(5, false, lead), &"title", "lead %d, stars and no file: the title" % lead)


## A lead above 0 wins over the stars: a returning tester with stars goes to
## the board (its level is the lead, continue_on()), not the title.
func test_a_lead_wins() -> void:
	for lead: int in [2, 5, GameTypes.FIRST_STRETCH_LAST]:
		assert_eq(CreatorSplash.route_target(7, true, lead), &"game", "lead %d with stars: the board" % lead)
		assert_eq(CreatorSplash.route_target(0, true, lead), &"game", "lead %d with no star: the board" % lead)
	assert_eq(CreatorSplash.route_target(3, false, 2), &"game", "the lead names a level with a file, so level 1's file does not matter")


## The save shape that sets the lead: a version 4 save (55 levels) with
## stars past level 1. Migrated, it leads Continue to level 2 of the new
## first stretch; with no first stretch level to play (`_none`) the lead
## is 0 and Continue goes to the title as before.
func test_migrated_save_with_progress_leads_to_the_board() -> void:
	_seed_save(4, {"stars_1": 2, "stars_5": 1, "best_5": 400})
	var save: Node = _manager()
	assert_eq(save.total_stars(), 3)
	assert_eq(save.first_stretch_lead(Callable(self, "_all")), 2, "the lowest level of the new stretch")
	assert_eq(_route(save, Callable(self, "_all")), &"game", "Continue opens the lead's board")
	assert_eq(_route(save, Callable(self, "_none")), &"title", "no stretch level to play: the title, as before")
	save.record_result(2, 100, 1)
	assert_eq(save.first_stretch_lead(Callable(self, "_all")), 3)
	assert_eq(_route(save, Callable(self, "_all")), &"game", "still the board, now level 3")
	save.clear_first_stretch_lead()
	assert_eq(_route(save, Callable(self, "_all")), &"title", "a level select pick ended the lead: the title")


## Save shapes that never get a lead keep today's routing: a fresh save goes
## to level 1, a current save with stars to the title, and a migrated save
## whose level 1 has no star (the stretch is locked) to level 1.
func test_saves_without_a_lead_keep_the_routing() -> void:
	var fresh: Node = _manager()
	assert_eq(fresh.first_stretch_lead(Callable(self, "_all")), 0, "a fresh save has no lead")
	assert_eq(_route(fresh, Callable(self, "_all")), &"game", "a fresh save: level 1's board")
	_managers.erase(fresh)
	fresh.free()
	_delete_file()

	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "levels_version", SaveManagerScript.LEVELS_VERSION)
	config.set_value("progress", "stars_1", 1)
	config.set_value("progress", "stars_11", 2)
	assert_eq(config.save(TEST_PATH), OK)
	var current: Node = _manager()
	assert_eq(current.first_stretch_lead(Callable(self, "_all")), 0, "a current save has no lead")
	assert_eq(_route(current, Callable(self, "_all")), &"title", "a current save with stars: the title")
	_managers.erase(current)
	current.free()
	_delete_file()

	_seed_save(4, {"attempts_1": 2, "fails_1": 2})
	var unstarred: Node = _manager()
	assert_eq(unstarred.first_stretch_lead(Callable(self, "_all")), 0, "level 2 is locked: no lead")
	assert_eq(_route(unstarred, Callable(self, "_all")), &"game", "no star yet: level 1's board")
