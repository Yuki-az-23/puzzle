extends "res://tests/test_base.gd"
## ScreenWarmer (src/main/screen_warmer.gd): the scripts of the next screens
## are loaded in small steps while the first screen stands still. The lists
## are checked against the sources, so a script that grows or a new preload
## cannot bring the long pause back without failing here. When one does,
## `$GODOT --headless --path . --script res://screens/make_warm_lists.gd --
## --write` makes the lists again.

const ScreenWarmer := preload("res://src/main/screen_warmer.gd")
const Shell := preload("res://src/main/main.gd")
const TitleStageView := preload("res://src/menus/title_stage_view.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")

## Scripts that are in memory before the first picture: Main, the autoloads
## and the creator splash.
const AT_START: Array[String] = [
	"res://src/main/main.gd", "res://src/autoload/settings_manager.gd", "res://src/autoload/game_events.gd",
	"res://src/autoload/audio_init.gd", "res://src/levels/save_manager.gd", "res://src/levels/level_manager.gd",
	"res://src/systems/audio_manager.gd", "res://src/menus/creator_splash.gd",
]

var _lines: Dictionary[String, int] = {}
var _preloads: Dictionary[String, PackedStringArray] = {}


class Host:
	extends Control
	## Stands for Main: the screen it shows says whether it is calm.
	var current_screen: Node = null


class CalmScreen:
	extends Control
	var calm: bool = true

	func calm_now() -> bool:
		return calm


## Reads a script once: its lines of code and what it preloads.
func _read(path: String) -> void:
	if _lines.has(path):
		return
	var count: int = 0
	var found: PackedStringArray = PackedStringArray()
	var pattern: RegEx = RegEx.create_from_string("preload\\(\"(res://src/[^\"]+\\.gd)\"\\)")
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		var bare: String = line.strip_edges()
		if bare.is_empty() or bare.begins_with("#"):
			continue
		count += 1
		for hit: RegExMatch in pattern.search_all(bare):
			found.append(hit.get_string(1))
	_lines[path] = count
	_preloads[path] = found


## Adds `path` and all it preloads to `known`; returns the lines that were new.
func _bring(path: String, known: Dictionary) -> int:
	if known.has(path):
		return 0
	known[path] = true
	_read(path)
	var sum: int = _lines[path]
	for next: String in _preloads[path]:
		sum += _bring(next, known)
	return sum


func _known_at_start() -> Dictionary:
	var known: Dictionary = {}
	for path: String in AT_START:
		_bring(path, known)
	return known


func test_every_step_is_small() -> void:
	for target: StringName in [Shell.SCREEN_GAME, Shell.SCREEN_TITLE]:
		var known: Dictionary = _known_at_start()
		for path: String in ScreenWarmer.scripts_for(target):
			assert_true(FileAccess.file_exists(path), "%s exists" % path)
			var brought: int = _bring(path, known)
			assert_true(brought > 0, "%s brings something new (%s first)" % [path, target])
			# A script longer than a step cannot be cut, but it comes alone.
			assert_true(brought <= ScreenWarmer.STEP_LINES or brought == _lines[path], "%s brings %d lines at once (%s first): run screens/make_warm_lists.gd -- --write" % [path, brought, target])


func test_the_lists_bring_every_screen() -> void:
	for target: StringName in [Shell.SCREEN_GAME, Shell.SCREEN_TITLE]:
		var known: Dictionary = _known_at_start()
		for path: String in ScreenWarmer.scripts_for(target):
			_bring(path, known)
		for screen: StringName in Shell.SCREEN_SCENES:
			var scene: String = FileAccess.get_file_as_string(str(Shell.SCREEN_SCENES[screen]))
			for hit: RegExMatch in RegEx.create_from_string("path=\"(res://src/[^\"]+\\.gd)\"").search_all(scene):
				assert_eq(_bring(hit.get_string(1), known), 0, "%s is ready after the lists (%s first)" % [screen, target])


func test_the_next_screen_comes_first() -> void:
	var game: Array[String] = ScreenWarmer.scripts_for(Shell.SCREEN_GAME)
	var title: Array[String] = ScreenWarmer.scripts_for(Shell.SCREEN_TITLE)
	var board_script: String = "res://src/main/game_board.gd"
	var title_script: String = "res://src/menus/title_screen.gd"
	assert_true(game.find(board_script) < game.find(title_script), "the board first when Continue leads to it")
	assert_true(title.find(title_script) < title.find(board_script), "the title first otherwise")
	assert_eq(game.size(), title.size(), "the same scripts in both orders")


func _warmer(host: Host) -> ScreenWarmer:
	var warmer: ScreenWarmer = ScreenWarmer.new()
	host.add_child(warmer)
	warmer.set_process(false)
	return warmer


func test_it_works_only_while_the_screen_is_calm() -> void:
	var host: Host = Host.new()
	var screen: CalmScreen = CalmScreen.new()
	host.add_child(screen)
	host.current_screen = screen
	var warmer: ScreenWarmer = _warmer(host)
	var done: Array[int] = [0]
	var job: Callable = func() -> void: done[0] += 1
	warmer.begin_with([job, job, job])
	screen.calm = false
	for i: int in 10:
		warmer.step()
	assert_eq(done[0], 0, "nothing while the screen moves")
	screen.calm = true
	warmer.step()
	assert_true(done[0] > 0, "it works while the screen stands still")
	host.free()


## A text that glides on after the finger has left it is not a still screen
## (a ScrollContainer processes internally exactly while it is dragged or
## glides).
func test_it_waits_for_a_text_that_glides() -> void:
	var host: Host = Host.new()
	var screen: CalmScreen = CalmScreen.new()
	host.add_child(screen)
	host.current_screen = screen
	var scroll: ScrollContainer = ScrollContainer.new()
	screen.add_child(scroll)
	var warmer: ScreenWarmer = _warmer(host)
	var done: Array[int] = [0]
	var job: Callable = func() -> void: done[0] += 1
	warmer.begin_with([job, job, job])
	scroll.set_process_internal(true)
	for i: int in 10:
		warmer.step()
	assert_eq(done[0], 0, "nothing while the text glides")
	scroll.set_process_internal(false)
	warmer.step()
	assert_eq(done[0], 0, "nor right after it")
	warmer.set(&"_glided_msec", Time.get_ticks_msec() - ScreenWarmer.STILL_MSEC - 1)
	warmer.step()
	assert_true(done[0] > 0, "it goes on once the text has stood still")
	host.free()


func test_a_long_job_is_followed_by_free_frames() -> void:
	var host: Host = Host.new()
	var screen: CalmScreen = CalmScreen.new()
	host.add_child(screen)
	host.current_screen = screen
	var warmer: ScreenWarmer = _warmer(host)
	var done: Array[int] = [0]
	var long_job: Callable = func() -> void:
		done[0] += 1
		OS.delay_usec(ScreenWarmer.STEP_USEC + 1000)
	warmer.begin_with([long_job, long_job])
	warmer.step()
	assert_eq(done[0], 1, "one long job a step")
	for i: int in ScreenWarmer.REST_FRAMES:
		warmer.step()
		assert_eq(done[0], 1, "frame %d after it is free, so a tap is answered" % (i + 1))
	warmer.step()
	assert_eq(done[0], 2, "then the next")
	assert_true(warmer.is_done(), "and that was all")
	host.free()


func test_short_jobs_share_a_step() -> void:
	var host: Host = Host.new()
	var screen: CalmScreen = CalmScreen.new()
	host.add_child(screen)
	host.current_screen = screen
	var warmer: ScreenWarmer = _warmer(host)
	var done: Array[int] = [0]
	var jobs: Array[Callable] = []
	for i: int in 5:
		jobs.append(func() -> void: done[0] += 1)
	warmer.begin_with(jobs)
	warmer.step()
	assert_eq(done[0], 5, "five tiny jobs in one step")
	host.free()


func test_a_screen_that_does_not_say_is_never_calm() -> void:
	var host: Host = Host.new()
	var screen: Control = Control.new()
	host.add_child(screen)
	host.current_screen = screen
	var warmer: ScreenWarmer = _warmer(host)
	var done: Array[int] = [0]
	warmer.begin_with([func() -> void: done[0] += 1])
	for i: int in 5:
		warmer.step()
	assert_eq(done[0], 0, "a board or a menu without calm_now() is left alone")
	host.free()


func test_an_effect_is_drawn_once_out_of_sight() -> void:
	var host: Host = Host.new()
	var ground: ColorRect = ColorRect.new()
	host.add_child(ground)
	var warmer: ScreenWarmer = _warmer(host)
	warmer.draw_once(ShaderMaterial.new())
	var quad: Node = host.get_child(0)
	assert_eq(quad.name, ScreenWarmer.QUAD_NAME, "under the ground, so nobody sees it")
	assert_true(quad is CanvasItem and (quad as CanvasItem).visible, "but it is drawn")
	warmer.draw_once(ShaderMaterial.new())
	assert_eq(host.get_child(0), quad, "one quad serves them all")
	warmer.finish()
	assert_true(quad.is_queued_for_deletion(), "and it leaves at the end")
	assert_true(warmer.is_queued_for_deletion(), "so does the warmer")
	host.free()


func test_the_lights_use_the_games_own_materials() -> void:
	# A material made only for warming would be freed, and its program with it.
	var host: Host = Host.new()
	host.add_child(ColorRect.new())
	var warmer: ScreenWarmer = _warmer(host)
	var seen: Array[Material] = []
	for job: Callable in warmer.light_jobs(LookLevel.FULL):
		job.call()
		seen.append((host.get_child(0) as CanvasItem).material)
	for op: int in 4:
		assert_true(seen.has(OperatorView.aura_material(op)), "the aura of operator %d is drawn with its own material" % op)
	assert_true(seen.has(LightTextures.additive_material()), "the halos' material too")
	assert_true(warmer.light_jobs(LookLevel.CONTRAST).size() < warmer.light_jobs(LookLevel.FULL).size(), "high contrast has no lights to prepare")
	host.free()


func test_busy_is_false_without_a_warmer() -> void:
	assert_false(ScreenWarmer.busy(null), "a screen on its own never waits")


func test_the_title_stage_waits_in_its_dark() -> void:
	var view: TitleStageView = TitleStageView.new()
	var loading: Array[bool] = [true]
	view.wait_check = func() -> bool: return loading[0]
	view.start(0, LookLevel.TITLE_LIVING)
	for i: int in 180:
		view.step(1.0 / 60.0)
	assert_false(view.model().running(), "no cycle starts while the next screens load")
	assert_true(view.calm_now(), "so there is time to load them")
	assert_false(view.settled(), "and the stage goes on asking")
	loading[0] = false
	assert_false(view.calm_now(), "nothing more is loaded once it may start")
	for i: int in 90:
		view.step(1.0 / 60.0)
	assert_true(view.model().running(), "then it plays as always")
	view.free()
