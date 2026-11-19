extends SceneTree
## Headless smoke test of the chaos atmosphere on the game screen (spec
## 15.13): the entropy backdrop, the gauge's balance hints and the reverb,
## driven across the whole chaos range and back.
##
##   godot --headless --path . --script res://tests/ui/test_atmosphere_smoke.gd
##
## 1. A level without entropy: the backdrop is hidden and the audio mood is
##    neutral.
## 2. The first level with entropy, normal motion: the backdrop is the board's
##    first child, takes no input, and its mood target rises monotonically as
##    chaos sweeps 0 -> 100 and falls monotonically on the way back; the shown
##    mood glides (does not jump) and arrives; the gauge's advice and the
##    screen-reader announcements say which way to push (above, below and
##    back inside the band); the reverb gets wetter towards chaos and drier
##    towards order.
## 3. A real turn: forced chaos, the stored solution, an animated replay; the
##    backdrop follows the replayed chaos and, while planning, shows the
##    gauge's predicted value.
## 4. Reduced motion, then high contrast + a colour-blind mode: the same sweep
##    gives a still image (mood jumps, flow and breath do not move), muted
##    strength and thicker pattern lines.
## Every part ends with a check that the engine logged no error.
##
## Exit code = number of failed checks (max 100). Progress and settings go to
## scratch files, never to the player's user:// files; settings are changed
## in memory only.

const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const EntropyMood := preload("res://src/systems/entropy_mood.gd")
const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")
const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_atmosphere_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_atmosphere_smoke_settings.cfg"


## Counts engine errors (not warnings) logged while the test runs.
class ErrorCatcher:
	extends Logger
	var count: int = 0
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		if file.contains("addons/") or file.contains("stream_peer_tcp") or file.contains("tcp_server"):
			return
		count += 1
		var text: String = rationale if not rationale.is_empty() else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null
var _errors_seen: int = 0

var _events: Node = null
var _saves: Node = null
var _levels: Node = null
var _settings: Node = null
var _audio: Node = null
var _real_settings_path: String = ""
var _said: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


func _check_no_errors(where: String) -> void:
	_checks += 1
	if _catcher.count > _errors_seen:
		_failures += 1
		print("  FAIL  no engine errors %s" % where)
		for index: int in range(_errors_seen, _catcher.count):
			print("          %s" % _catcher.messages[index])
		_errors_seen = _catcher.count
	else:
		print("  ok    no engine errors %s" % where)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _seconds(seconds: float) -> void:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await process_frame


func _run() -> void:
	print("")
	print("=== chaos atmosphere smoke test ===")
	_events = root.get_node_or_null("GameEvents")
	_saves = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_settings = root.get_node_or_null("SettingsManager")
	_audio = root.get_node_or_null("AudioManager")
	_check(_events != null and _saves != null and _levels != null and _settings != null and _audio != null, "autoloads are in the tree")
	if _events == null or _saves == null or _levels == null or _settings == null or _audio == null:
		_finish()
		return
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_saves.call("reset_progress")
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_events.connect("announce", func(text: String) -> void: _said.append(text))

	var plain: int = 0
	var chaotic: int = 0
	for n: int in range(1, int(_levels.call("get_level_count")) + 1):
		if not _levels.call("has_level", n):
			continue
		var level: LevelData = _levels.call("load_level", n) as LevelData
		if level == null:
			continue
		if level.entropy_enabled and chaotic == 0:
			chaotic = n
		elif not level.entropy_enabled and plain == 0:
			plain = n
	_check(chaotic > 0, "a level with entropy exists (level %d)" % chaotic)
	if plain > 0:
		await _test_plain_level(plain)
	if chaotic > 0:
		await _test_sweep(chaotic)
		await _test_real_turn(chaotic)
		await _test_still_and_muted(chaotic)
	_finish()


func _finish() -> void:
	if _saves != null:
		_saves.call("reset_progress")
		_saves.call("flush")
		if FileAccess.file_exists(SCRATCH_SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
	if _settings != null and not _real_settings_path.is_empty():
		_settings.call("flush")
		_settings.set("settings_path", _real_settings_path)
		_settings.call("load_from_disk")
		if FileAccess.file_exists(SCRATCH_SETTINGS):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 100))


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

func _make_board(n: int) -> Control:
	var packed: PackedScene = load(BOARD_SCENE) as PackedScene
	var board: Control = packed.instantiate() as Control
	board.call("setup", {"level_number": n})
	root.add_child(board)
	await _frames(3)
	return board


func _free_board(board: Control) -> void:
	if board != null and is_instance_valid(board):
		board.queue_free()
	await _frames(3)


func _backdrop_of(board: Control) -> EntropyBackdrop:
	return board.get_node_or_null(^"EntropyBackdrop") as EntropyBackdrop


func _gauge_of(board: Control) -> EntropyGauge:
	return board.get_node("HUD").get("entropy_gauge") as EntropyGauge


func _set_setting(property: String, key: StringName, value: Variant) -> void:
	_settings.set(property, value)
	_settings.emit_signal("setting_changed", key, value)


func _uniform(backdrop: EntropyBackdrop, uniform: StringName) -> float:
	var material: ShaderMaterial = backdrop.material as ShaderMaterial
	var value: Variant = material.get_shader_parameter(uniform)
	return float(value) if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT else NAN


## Chaos values 0, 5 ... 100 and back to 0.
func _sweep_values() -> Array[float]:
	var values: Array[float] = []
	for i: int in range(0, 21):
		values.append(5.0 * float(i))
	for i: int in range(19, -1, -1):
		values.append(5.0 * float(i))
	return values


## Feeds `chaos` the way a replayed "entropy" event does: to the gauge, the
## backdrop and (through GameEvents.cascade_event) the audio.
func _drive(board: Control, chaos: float) -> void:
	_gauge_of(board).set_chaos(chaos)
	_backdrop_of(board).set_chaos(chaos)
	_events.emit_signal("cascade_event", {"t": &"entropy", "chaos": chaos})


func _said_since(start: int, words: String) -> bool:
	for index: int in range(start, _said.size()):
		if _said[index].contains(words):
			return true
	return false


# ----------------------------------------------------------------------------
# Parts
# ----------------------------------------------------------------------------

func _test_plain_level(n: int) -> void:
	print("")
	print("--- level %d: no entropy ---" % n)
	var board: Control = await _make_board(n)
	var backdrop: EntropyBackdrop = _backdrop_of(board)
	_check(backdrop != null, "the board has an EntropyBackdrop")
	if backdrop != null:
		_check(not backdrop.visible and not backdrop.is_active(), "it is hidden on a level without entropy")
		_check(not backdrop.is_processing(), "a hidden backdrop does no per-frame work")
	await _frames(5)
	_check(is_zero_approx(float(_audio.call("get_mood_target"))), "the audio mood is neutral")
	_check_no_errors("on a level without entropy")
	await _free_board(board)


func _test_sweep(n: int) -> void:
	print("")
	print("--- level %d: chaos swept 0 -> 100 -> 0, normal motion ---" % n)
	var board: Control = await _make_board(n)
	var session: GameSession = board.get("session") as GameSession
	var backdrop: EntropyBackdrop = _backdrop_of(board)
	var gauge: EntropyGauge = _gauge_of(board)
	_check(backdrop != null and backdrop.visible and backdrop.is_active(), "the backdrop shows on an entropy level")
	if backdrop == null:
		await _free_board(board)
		return
	_check(backdrop.get_index() == 0, "it is the board's first child (drawn behind everything)")
	_check(backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE and backdrop.focus_mode == Control.FOCUS_NONE, "it takes no input and no focus")
	_check(gauge.balance_hints, "the HUD gauge shows the balance hints")
	var low: float = session.entropy.equilibrium_min
	var high: float = session.entropy.equilibrium_max
	# Judge the advice on the driven value alone (no planned pulse).
	gauge.clear_predicted()

	var values: Array[float] = _sweep_values()
	var previous_target: float = NAN
	var rising_ok: bool = true
	var falling_ok: bool = true
	var glided: bool = false
	var wet_low: float = NAN
	var wet_high: float = NAN
	var advice_ok: bool = true
	for index: int in values.size():
		var chaos: float = values[index]
		var before: float = backdrop.get_mood_shown()
		_drive(board, chaos)
		var target: float = backdrop.get_mood_target()
		if absf(target - before) > 0.2 and absf(backdrop.get_mood_shown() - target) > 0.1:
			glided = true
		if not is_nan(previous_target):
			if index <= 20 and target < previous_target - 0.000001:
				rising_ok = false
			if index > 20 and target > previous_target + 0.000001:
				falling_ok = false
		previous_target = target
		var expected: int = EntropyMood.push(chaos, low, high)
		if gauge.advice() != expected and is_nan(gauge.get_predicted()):
			advice_ok = false
		await _frames(2)
		if chaos == 100.0:
			await _seconds(2.5)
			var reverb: AudioEffectReverb = _audio.call("get_reverb") as AudioEffectReverb
			wet_high = reverb.wet if reverb != null else NAN
		if index == values.size() - 1:
			await _seconds(2.5)
			var reverb_end: AudioEffectReverb = _audio.call("get_reverb") as AudioEffectReverb
			wet_low = reverb_end.wet if reverb_end != null else NAN
	_check(rising_ok, "the mood target never falls while chaos rises")
	_check(falling_ok, "the mood target never rises while chaos falls")
	_check(is_equal_approx(backdrop.get_mood_target(), -1.0), "chaos 0 is deep order (p = -1)")
	_check(glided, "the backdrop glides to a new value instead of jumping")
	await _seconds(1.5)
	_check(is_equal_approx(backdrop.get_mood_shown(), backdrop.get_mood_target()), "and arrives")
	_check(advice_ok, "the gauge advice matches EntropyMood.push() all the way")
	_check(not is_nan(wet_high) and not is_nan(wet_low) and wet_high > wet_low + 0.1, "the reverb is wetter in chaos (%.3f) than in order (%.3f)" % [wet_high, wet_low])

	# Announcements: leave the band upwards, come back, leave downwards.
	var start: int = _said.size()
	_drive(board, 95.0)
	await _seconds(1.0)
	_check(_said_since(start, "More order needed"), "high chaos is announced with 'more order'")
	start = _said.size()
	_drive(board, (low + high) * 0.5)
	await _seconds(1.0)
	_check(_said_since(start, "inside the Equilibrium zone"), "coming back into the band is announced")
	start = _said.size()
	_drive(board, 2.0)
	await _seconds(1.0)
	_check(_said_since(start, "More chaos needed"), "low chaos is announced with 'more chaos'")
	_check_no_errors("during the chaos sweep")
	await _free_board(board)


func _test_real_turn(n: int) -> void:
	print("")
	print("--- level %d: a replayed turn and the predicted chaos ---" % n)
	var board: Control = await _make_board(n)
	var session: GameSession = board.get("session") as GameSession
	var backdrop: EntropyBackdrop = _backdrop_of(board)
	var gauge: EntropyGauge = _gauge_of(board)
	board.call("set_cascade_speed", 30.0)
	_check(board.call("play_solution_step"), "play_solution_step()")
	await _frames(3)
	var predicted: float = gauge.get_predicted()
	_check(not is_nan(predicted), "the gauge shows a predicted value while planning (%.1f)" % predicted)
	_check(is_equal_approx(backdrop.get_chaos(), predicted), "the backdrop shows the predicted chaos while planning")
	_check(board.call("start_pulse"), "start_pulse()")
	_check(is_nan(gauge.get_predicted()), "the prediction is cleared during the replay")
	var deadline: int = Time.get_ticks_msec() + 12000
	while board.call("is_replaying") and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not board.call("is_replaying"), "the replay finishes")
	await _frames(3)
	_check(is_equal_approx(gauge.get_chaos(), session.chaos), "the gauge ends on the session's chaos")
	if not session.is_finished:
		var next: float = gauge.get_predicted()
		_check(not is_nan(next) and is_equal_approx(backdrop.get_chaos(), next), "back in planning, the backdrop shows the next prediction")
	else:
		_check(is_equal_approx(backdrop.get_chaos(), session.chaos), "the backdrop ends on the session's chaos")
	_check_no_errors("during a replayed turn")
	await _free_board(board)


func _test_still_and_muted(n: int) -> void:
	print("")
	print("--- level %d: reduced motion, then high contrast + colour-blind ---" % n)
	_set_setting("reduced_motion", &"reduced_motion", true)
	var board: Control = await _make_board(n)
	var backdrop: EntropyBackdrop = _backdrop_of(board)
	var jumped: bool = true
	var flow_start: float = _uniform(backdrop, &"flow")
	for chaos: float in _sweep_values():
		_drive(board, chaos)
		if not is_equal_approx(backdrop.get_mood_shown(), backdrop.get_mood_target()):
			jumped = false
		await _frames(2)
	_check(jumped, "reduced motion: the backdrop jumps to each value (a still image)")
	_check(is_equal_approx(_uniform(backdrop, &"flow"), flow_start), "reduced motion: the chaos pattern does not drift")
	_check(is_equal_approx(_uniform(backdrop, &"breath"), 0.5), "reduced motion: the balance rings do not breathe")
	_check(is_equal_approx(_uniform(backdrop, &"mood"), backdrop.get_mood_target()), "reduced motion: the shader shows the current value")
	_set_setting("reduced_motion", &"reduced_motion", false)

	_set_setting("high_contrast_mode", &"high_contrast", true)
	_set_setting("color_blind_mode", &"color_blind_mode", &"deuteranopia")
	await _frames(2)
	_check(_uniform(backdrop, &"strength") < EntropyBackdrop.STRENGTH_NORMAL, "high contrast mutes the backdrop")
	_check(_uniform(backdrop, &"pattern_boost") > 0.0, "a colour-blind mode thickens the pattern lines")
	_check(_uniform(backdrop, &"desaturate") > 0.0, "and desaturates the tints")
	for chaos: float in _sweep_values():
		_drive(board, chaos)
		await process_frame
	_set_setting("high_contrast_mode", &"high_contrast", false)
	_set_setting("color_blind_mode", &"color_blind_mode", &"off")
	await _frames(2)
	_check(is_equal_approx(_uniform(backdrop, &"strength"), EntropyBackdrop.STRENGTH_NORMAL), "back to full strength with the settings off")
	_check_no_errors("with reduced motion, high contrast and a colour-blind mode")
	await _free_board(board)
