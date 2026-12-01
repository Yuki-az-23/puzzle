extends "res://tests/test_base.gd"
## Where the creator splash's Continue leads (spec 15.37 draft, first run):
## level 1 on a save with no star and a level 1 file, else the title.

const CreatorSplash := preload("res://src/menus/creator_splash.gd")


func test_route() -> void:
	assert_eq(CreatorSplash.route_target(0, true), &"game", "no star and a level 1 file: the board")
	assert_eq(CreatorSplash.route_target(1, true), &"title", "one star: the title")
	assert_eq(CreatorSplash.route_target(0, false), &"title", "no level 1 file: the title")
	assert_eq(CreatorSplash.route_target(5, false), &"title", "stars and no file: the title")
