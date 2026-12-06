extends "res://tests/test_base.gd"
## SettingsManager.graphics (look port design section 5): Full / Light in
## settings.cfg section "accessibility", and GraphicsGuard's one automatic
## switch to Light (src/main/graphics_guard.gd). Every test uses a scratch
## settings file, never the player's.

const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const GraphicsGuard := preload("res://src/main/graphics_guard.gd")
const FrameBudget := preload("res://src/systems/frame_budget.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")

const SETTINGS_PATH: String = "user://test_settings_graphics.cfg"

var _nodes: Array[Node] = []


func before_each() -> void:
	_delete_file()


func after_each() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	_delete_file()


func _delete_file() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		DirAccess.remove_absolute(SETTINGS_PATH)


func _settings() -> SettingsScript:
	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = SETTINGS_PATH
	settings.load_from_disk()
	_nodes.append(settings)
	return settings


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_default_is_full() -> void:
	var settings: SettingsScript = _settings()
	assert_eq(settings.graphics, LookLevel.FULL)
	assert_false(settings.graphics_chosen_full_this_launch)


func test_round_trip() -> void:
	var settings: SettingsScript = _settings()
	var heard: Array = []
	settings.setting_changed.connect(func(key: StringName, value: Variant) -> void: heard.append([key, value]))
	settings.set_graphics(LookLevel.LIGHT)
	assert_eq(heard, [[&"graphics", &"light"]], "setting_changed once")
	settings.flush()
	var config: ConfigFile = ConfigFile.new()
	assert_eq(config.load(SETTINGS_PATH), OK)
	assert_eq(str(config.get_value("accessibility", "graphics", "")), "light", "stored in section accessibility")
	assert_eq(_settings().graphics, LookLevel.LIGHT, "read back")
	settings.set_graphics(LookLevel.FULL)
	settings.flush()
	assert_eq(_settings().graphics, LookLevel.FULL, "and back to Full")


func test_unknown_value_reads_full() -> void:
	_write("[accessibility]\n\ngraphics=\"ultra\"\n")
	assert_eq(_settings().graphics, LookLevel.FULL, "unknown text")
	_write("[accessibility]\n\ngraphics=3\n")
	assert_eq(_settings().graphics, LookLevel.FULL, "wrong type")
	var settings: SettingsScript = _settings()
	settings.set_graphics(&"ultra")
	assert_eq(settings.graphics, LookLevel.FULL, "set_graphics refuses an unknown level")


func test_reset_gives_full() -> void:
	_write("[accessibility]\n\ngraphics=\"light\"\n")
	var settings: SettingsScript = _settings()
	assert_eq(settings.graphics, LookLevel.LIGHT)
	_delete_file()
	settings.load_from_disk()
	assert_eq(settings.graphics, LookLevel.FULL, "a reload with no file goes back to Full")


func test_automatic_switch_is_not_the_players_full() -> void:
	var settings: SettingsScript = _settings()
	settings.set_graphics(LookLevel.LIGHT, false)
	assert_eq(settings.graphics, LookLevel.LIGHT)
	assert_false(settings.graphics_chosen_full_this_launch, "an automatic switch is no choice of Full")
	settings.set_graphics(LookLevel.LIGHT)
	assert_false(settings.graphics_chosen_full_this_launch, "the player's Light is no choice of Full")
	settings.set_graphics(LookLevel.FULL)
	assert_true(settings.graphics_chosen_full_this_launch, "the player's Full is")


## A guard on the board screen (one of the screens it counts on).
func _guard() -> GraphicsGuard:
	var guard: GraphicsGuard = GraphicsGuard.new()
	guard.screen = GraphicsGuard.BOARD_SCREEN
	_nodes.append(guard)
	return guard


## A guard outside the tree reads no settings: it drives the budget alone.
func _feed(guard: GraphicsGuard, start: float, seconds: float, delta: float) -> int:
	var switches: int = 0
	var now: float = start
	while now < start + seconds:
		now += delta
		if guard.step(delta, now, true):
			switches += 1
	return switches


func test_guard_switches_once_on_slow_frames() -> void:
	var guard: GraphicsGuard = _guard()
	var heard: Array[String] = []
	guard.switched_to_light.connect(func(text: String) -> void: heard.append(text))
	guard.budget.settle(0.0)
	assert_eq(_feed(guard, 0.0, 4.0, 0.016), 0, "fast frames: no switch")
	assert_eq(_feed(guard, 4.0, 12.0, 0.045), 1, "slow frames: one switch")
	assert_true(guard.has_switched())
	assert_eq(heard.size(), 1, "switched_to_light once")
	assert_eq(heard[0], "Graphics set to Light: the game was running slowly. You can change this in Settings.")
	assert_eq(_feed(guard, 16.0, 12.0, 0.045), 0, "never a second time")


func test_guard_long_frame_is_a_settle() -> void:
	var guard: GraphicsGuard = _guard()
	guard.budget.settle(0.0)
	var switches: int = _feed(guard, 0.0, 4.5, 0.045)
	assert_eq(switches, 0, "4.5 s: 2.5 s counted, not a window yet")
	# A hidden tab comes back: one frame of 5 s, then slow frames again.
	assert_false(guard.step(5.0, 9.5, true))
	assert_eq(_feed(guard, 9.5, 4.5, 0.045), 0, "the count started again after the long frame")


func test_guard_sets_light_and_stops_after_the_players_full() -> void:
	var settings: SettingsScript = _settings()
	var guard: GraphicsGuard = _guard()
	guard.settings_override = settings
	guard.budget.settle(0.0)
	assert_eq(_feed(guard, 0.0, 8.0, 0.045), 1, "slow frames at Full: one switch")
	assert_eq(settings.graphics, LookLevel.LIGHT, "the guard stored Light")
	assert_false(settings.graphics_chosen_full_this_launch, "not the player's choice")
	# The player goes back to Full: never again in this launch, even when a
	# new guard would watch (a fresh budget).
	settings.set_graphics(LookLevel.FULL)
	var again: GraphicsGuard = _guard()
	again.settings_override = settings
	again.budget.settle(0.0)
	assert_eq(_feed(again, 0.0, 12.0, 0.045), 0, "the player chose Full: no switch")
	assert_false(again.budget.is_armed(), "disarmed for the launch")
	assert_eq(settings.graphics, LookLevel.FULL)


func test_guard_counts_only_at_full() -> void:
	var settings: SettingsScript = _settings()
	settings.set_graphics(LookLevel.LIGHT)
	var guard: GraphicsGuard = _guard()
	guard.settings_override = settings
	guard.budget.settle(0.0)
	assert_eq(_feed(guard, 0.0, 12.0, 0.045), 0, "at Light there is nothing to switch")


## Review of T2: high contrast or reduced motion draw none of the Full
## shaders, so slow frames there change nothing the switch would change.
func test_guard_counts_only_at_an_effective_full() -> void:
	var settings: SettingsScript = _settings()
	settings.set_high_contrast(true)
	var guard: GraphicsGuard = _guard()
	guard.settings_override = settings
	guard.budget.settle(0.0)
	assert_eq(_feed(guard, 0.0, 12.0, 0.045), 0, "high contrast: no switch")
	assert_eq(settings.graphics, LookLevel.FULL, "the stored Full is kept")
	settings.set_high_contrast(false)
	settings.set_reduced_motion(true)
	guard.settings_override = settings   # a setting_changed in the tree
	assert_eq(_feed(guard, 12.0, 12.0, 0.045), 0, "reduced motion: no switch")
	settings.set_reduced_motion(false)
	guard.settings_override = settings
	assert_eq(_feed(guard, 24.0, 12.0, 0.045), 1, "Full again: it switches")
	assert_eq(settings.graphics, LookLevel.LIGHT)


## Review of T2, widened by the entry menu plan (T4c, section 2.6): the
## guard counts on the screens that draw the Full look, the board, the
## title (its stage, film, pills and auras) and, since 2026-12-03, the
## creator splash (its ground is the same stage, whose grain steps at Full);
## slow frames on any other screen never switch.
func test_guard_counts_on_the_screens_with_the_full_look_only() -> void:
	assert_eq(GraphicsGuard.WATCHED_SCREENS,
			[GraphicsGuard.BOARD_SCREEN, GraphicsGuard.TITLE_SCREEN, GraphicsGuard.SPLASH_SCREEN],
			"the board, the title and the splash are the watched screens")
	assert_eq(GraphicsGuard.SPLASH_SCREEN, &"splash")
	var settings: SettingsScript = _settings()
	var guard: GraphicsGuard = _guard()
	guard.settings_override = settings
	guard.budget.settle(0.0)
	for menu: StringName in [&"level_select", &"settings", &"level_complete", &""]:
		guard.call(&"_on_screen_changed", menu)
		guard.budget.settle(0.0)
		assert_eq(_feed(guard, 0.0, 12.0, 0.045), 0, "%s: no switch" % menu)
	assert_eq(settings.graphics, LookLevel.FULL)
	guard.call(&"_on_screen_changed", GraphicsGuard.BOARD_SCREEN)
	guard.budget.settle(0.0)
	assert_eq(_feed(guard, 0.0, 12.0, 0.045), 1, "the board: it switches")


## The creator splash draws the stage (its grain steps at Full), so the
## guard counts there too.
func test_guard_switches_on_the_splash() -> void:
	var settings: SettingsScript = _settings()
	var guard: GraphicsGuard = _guard()
	guard.settings_override = settings
	guard.call(&"_on_screen_changed", GraphicsGuard.SPLASH_SCREEN)
	guard.budget.settle(0.0)
	assert_eq(_feed(guard, 0.0, 12.0, 0.045), 1, "the splash: it switches")
	assert_eq(settings.graphics, LookLevel.LIGHT)


## T4c: on the title the guard switches too, stores Light, announces the
## same text (the title has no status line; the stage goes dark through the
## setting change) and emits switched_to_light once.
func test_guard_switches_on_the_title() -> void:
	var settings: SettingsScript = _settings()
	var guard: GraphicsGuard = _guard()
	guard.settings_override = settings
	var heard: Array[String] = []
	guard.switched_to_light.connect(func(text: String) -> void: heard.append(text))
	guard.call(&"_on_screen_changed", GraphicsGuard.TITLE_SCREEN)
	guard.budget.settle(0.0)
	assert_eq(_feed(guard, 0.0, 4.0, 0.016), 0, "fast frames on the title: no switch")
	assert_eq(_feed(guard, 4.0, 12.0, 0.045), 1, "slow frames on the title: one switch")
	assert_eq(settings.graphics, LookLevel.LIGHT, "the guard stored Light")
	assert_eq(heard.size(), 1, "switched_to_light once")
	assert_true(heard[0].begins_with("Graphics set to Light"), "the one switch text")
	guard.call(&"_on_screen_changed", GraphicsGuard.BOARD_SCREEN)
	assert_eq(_feed(guard, 16.0, 12.0, 0.045), 0, "never a second time, not on the board either")


## Stands in for AudioManager: answers is_synthesis_finished().
class AudioStub:
	extends Node
	var finished: bool = false
	var asked: int = 0

	func is_synthesis_finished() -> bool:
		asked += 1
		return finished


## Audit A2: AudioManager synthesises its sounds a few milliseconds a frame
## until it is done; those frames are slow because of the sound, not the
## graphics, so the guard counts nothing while synthesis runs, and starts
## the count again (FrameBudget.SETTLE_SEC) once it is done. It stops asking
## once synthesis is finished, and works with no AudioManager at all.
func test_guard_waits_for_audio_synthesis() -> void:
	var guard: GraphicsGuard = _guard()
	var audio: AudioStub = AudioStub.new()
	_nodes.append(audio)
	guard.audio_override = audio
	guard.budget.settle(0.0)
	assert_eq(_feed(guard, 0.0, 12.0, 0.045), 0, "slow frames while the sounds are synthesised: no switch")
	assert_eq(guard.budget.counted(), 0, "none of them counted")
	audio.finished = true
	assert_eq(_feed(guard, 12.0, FrameBudget.SETTLE_SEC + FrameBudget.WINDOW_SEC - 0.3, 0.045), 0,
		"the count starts again after the synthesis: not before a settle and a window")
	assert_eq(_feed(guard, 16.7, 6.0, 0.045), 1, "slow frames after the synthesis: one switch")
	var asked: int = audio.asked
	var other: GraphicsGuard = _guard()
	other.audio_override = audio
	other.budget.settle(0.0)
	_feed(other, 0.0, 1.0, 0.016)
	assert_true(audio.asked <= asked + 1, "once finished, the guard stops asking (%d asks)" % (audio.asked - asked))
	var alone: GraphicsGuard = _guard()
	alone.budget.settle(0.0)
	assert_eq(_feed(alone, 0.0, 12.0, 0.045), 1, "no AudioManager: the guard still works")
