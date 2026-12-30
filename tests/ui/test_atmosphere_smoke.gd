extends SceneTree
## Headless smoke test of the chaos atmosphere on the game screen (spec
## 15.13): the entropy backdrop, the gauge's balance hints and the reverb,
## driven across the whole chaos range and back.
##
##   godot --headless --path . --script res://tests/ui/test_atmosphere_smoke.gd
##
## 1. A level without entropy: the backdrop shows the landing page's stage
##    (entropy patterns off; at rest its only per-frame work is the grain's
##    14 steps a second at Full) and the audio mood is neutral; high
##    contrast draws it flat (no stage, no grain), reduced motion keeps the
##    stage with its grain shown and still.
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
##    Level 62, whose stored wave 1 passes the Overlord line on its way: the
##    gauge stops before the line while the pulse runs (fault F4) and the
##    backdrop does not; a wave that ends past it takes the gauge there.
## 4. Reduced motion, then high contrast + a colour-blind mode: the same sweep
##    gives a still image (mood jumps, flow and breath do not move), muted
##    strength and thicker pattern lines.
## 5. Upright (spec 15.25), the same level at 390x664: the HUD's gauge is at
##    most 24 px tall at font scale 1.0, stands in its plan rect over the
##    board, draws the prediction diamond, writes chaos now and after the
##    pulse and its three names, with nothing at the bar's end (what its
##    last draw put on screen, drawn_marks()) and keeps its
##    accessible name and description; the same chaos values announce exactly
##    what they announce on the landscape board.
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
const UiStyle := preload("res://src/ui/ui_style.gd")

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
	# No pass here is about a first visit (spec 15.40 opens every tutorial
	# then): the boards open straight onto the grid.
	_saves.call("mark_all_tutorials_seen")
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
	await _test_pulse_in_motion()
	if chaotic > 0:
		await _test_sweep(chaotic)
		await _test_real_turn(chaotic)
		await _test_still_and_muted(chaotic)
		await _test_upright_gauge(chaotic)
		await _test_gauge_tap(chaotic)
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


func _flag(backdrop: EntropyBackdrop, uniform: StringName) -> bool:
	var material: ShaderMaterial = backdrop.material as ShaderMaterial
	return material.get_shader_parameter(uniform) == true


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
		_check(backdrop.visible and backdrop.stage_shown() and not backdrop.is_active(),
			"a level without entropy shows the stage, without the entropy patterns")
		_check(backdrop.is_processing() == backdrop.grain_steps(), "at rest the stage only steps its grain (14 a second, at Full)")
		_check(not _flag(backdrop, &"entropy_on"), "the shader draws the stage without the entropy patterns")
		_check(backdrop.grain_shown(), "with its grain")
		_set_setting("high_contrast_mode", &"high_contrast", true)
		await _frames(2)
		_check(backdrop.visible and not backdrop.stage_shown(), "high contrast: no stage, the backdrop still draws")
		_check(not backdrop.grain_shown(), "high contrast: no grain, the stage eases to flat bg.base")
		_set_setting("high_contrast_mode", &"high_contrast", false)
		_set_setting("reduced_motion", &"reduced_motion", true)
		await _frames(2)
		_check(backdrop.stage_shown() and backdrop.grain_shown() and not backdrop.grain_steps(), "reduced motion: the stage stays, its grain shown and still")
		_set_setting("reduced_motion", &"reduced_motion", false)
		await _frames(2)
		_check(backdrop.stage_shown() and backdrop.grain_shown(), "both settings off: the stage and its grain are back")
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
	_check(backdrop != null and backdrop.stage_shown() and _flag(backdrop, &"entropy_on"), "the entropy patterns draw over the stage")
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


## PASSES_THE_LINE: its stored wave 1 runs past the Overlord line and comes
## back under it before the wave ends. Then the same wave from a chaos so
## high that it ends past the line.
const PASSES_THE_LINE: int = 62

func _test_pulse_in_motion() -> void:
	print("")
	print("--- level %d: a pulse that passes an end's line on its way ---" % PASSES_THE_LINE)
	for forced: float in [NAN, 95.0] as Array[float]:
		var board: Control = await _make_board(PASSES_THE_LINE)
		var session: GameSession = board.get("session") as GameSession
		var backdrop: EntropyBackdrop = _backdrop_of(board)
		var gauge: EntropyGauge = _gauge_of(board)
		var line: float = session.entropy.overload_threshold
		board.call("set_cascade_speed", 30.0)
		_check(board.call("play_solution_step"), "play_solution_step()")
		await _frames(3)
		if not is_nan(forced):
			session.entropy.chaos = forced
		_check(board.call("start_pulse"), "start_pulse()")
		var most: float = 0.0
		var most_behind: float = 0.0
		var said: String = ""
		var deadline: int = Time.get_ticks_msec() + 12000
		while board.call("is_replaying") and Time.get_ticks_msec() < deadline:
			if gauge.get_chaos() > most:
				most = gauge.get_chaos()
				said = gauge.accessibility_name
			most_behind = maxf(most_behind, backdrop.get_chaos())
			await process_frame
			if not board.call("is_replaying"):
				break
		_check(most_behind >= line, "the pulse passes the line at %.0f (%.0f)" % [line, most_behind])
		_check(is_equal_approx(most, line - 1.0), "the gauge stops at %.0f (%.1f, \"%s\")" % [line - 1.0, most, said])
		_check(said.contains(str(roundi(line - 1.0))), "and says so (\"%s\")" % said)
		await _frames(3)
		_check(is_equal_approx(gauge.get_chaos(), session.chaos), "the wave's end: the gauge shows the session's chaos (%.0f)" % session.chaos)
		_check(session.is_finished == not is_nan(forced) and (session.chaos >= line) == not is_nan(forced), "the try ends only where the wave ends past the line (%.0f, outcome %s)" % [session.chaos, session.outcome])
		await _free_board(board)
	_check_no_errors("while a pulse passes an end's line")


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
	# The setting's own words: "a plain dark background". The readouts stand
	# on the ground itself (no panel under them), so no pattern runs there.
	_check(is_zero_approx(_uniform(backdrop, &"strength")), "high contrast: no pattern on the ground (strength %.2f)" % _uniform(backdrop, &"strength"))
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


## A board of level `n` in a `frame` sized window, in the portrait form or
## not (the form is put back to landscape by the caller).
func _make_framed_board(n: int, frame: Vector2, portrait: bool) -> Control:
	UiStyle.set_form(UiStyle.FORM_UPRIGHT if portrait else UiStyle.FORM_LANDSCAPE)
	var holder: Control = Control.new()
	holder.size = frame
	root.add_child(holder)
	var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
	board.call("setup", {"level_number": n})
	holder.add_child(board)
	await _frames(3)
	board.call("close_dialog")
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await _frames(3)
	return board


func _free_framed_board(board: Control) -> void:
	var holder: Node = board.get_parent()
	holder.queue_free()
	await _frames(3)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## The gauge's announcements for a fixed run of chaos values (high, back,
## low), and its accessible texts at the end.
func _gauge_story(board: Control) -> Array:
	var gauge: EntropyGauge = _gauge_of_any(board)
	gauge.clear_predicted()
	await _seconds(1.0)
	var start: int = _said.size()
	for chaos: float in [95.0, 50.0, 2.0]:
		gauge.set_chaos(chaos, false)
		await _seconds(1.0)
	gauge.set_predicted(97.0)
	await _seconds(1.0)
	var spoken: PackedStringArray = PackedStringArray()
	for index: int in range(start, _said.size()):
		if _said[index].contains("percent"):
			spoken.append(_said[index])
	return [spoken, gauge.accessibility_name, gauge.accessibility_description]


func _gauge_of_any(board: Control) -> EntropyGauge:
	return board.find_child("HUD", true, false).get("entropy_gauge") as EntropyGauge


## A tap on the gauge on touch writes its readout into the help sentence for
## 4 s (Hud.show_help_for()); a tap with key hints shown does nothing.
func _test_gauge_tap(n: int) -> void:
	print("")
	print("--- level %d at 390x664: a tap on the gauge on touch ---" % n)
	var KeyHints: GDScript = load("res://src/ui/key_hints.gd") as GDScript
	KeyHints.set("touch_override", 1)
	KeyHints.call("shared").call("reset")
	var board: Control = await _make_framed_board(n, Vector2(390.0, 664.0), true)
	var hud: Control = board.find_child("HUD", true, false) as Control
	var gauge: EntropyGauge = _gauge_of_any(board)
	var help: Label = hud.call("help_label") as Label
	var before: String = help.text
	gauge.set_chaos(45.0, false)
	gauge.set_predicted(52.0)
	var expected: String = EntropyGauge.readout_text(45, 52, gauge.advice())
	gauge.tapped.emit()
	_check(help.text == expected, "the tap writes the readout into the help sentence (%s)" % help.text)
	hud.call("step", 3.9)
	_check(help.text == expected, "it is still there after 3.9 s")
	hud.call("step", 0.2)
	_check(help.text == before, "it is back after 4 s (%s)" % help.text)
	# A touch reaches the gauge twice: as itself and as an emulated mouse
	# press. Only the touch is a tap.
	var taps: Array[int] = [0]
	var count_tap: Callable = func() -> void: taps[0] += 1
	gauge.tapped.connect(count_tap)
	var emulated: InputEventMouseButton = InputEventMouseButton.new()
	emulated.button_index = MOUSE_BUTTON_LEFT
	emulated.pressed = true
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	gauge.call("_gui_input", emulated)
	_check(taps[0] == 0, "an emulated mouse press is not a second tap")
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	gauge.call("_gui_input", touch)
	_check(taps[0] == 1, "the touch itself is one tap")
	gauge.tapped.disconnect(count_tap)
	# A board freed while the readout is shown: its tree timer still runs
	# out, and nothing runs on the freed HUD (real seconds).
	gauge.tapped.emit()
	KeyHints.set("touch_override", -1)
	KeyHints.call("shared").call("reset")
	await _free_framed_board(board)
	await create_timer(4.5).timeout
	_check_no_errors("after the readout's timer outlived its board")


func _test_upright_gauge(n: int) -> void:
	print("")
	print("--- level %d upright: the gauge ---" % n)
	var wide: Control = await _make_framed_board(n, Vector2(1280.0, 720.0), false)
	var landscape: Array = await _gauge_story(wide)
	await _free_framed_board(wide)
	var frame: Vector2 = Vector2(390.0, 664.0)
	var board: Control = await _make_framed_board(n, frame, true)
	var gauge: EntropyGauge = _gauge_of_any(board)
	_check(gauge != null, "the portrait HUD has the gauge")
	if gauge == null:
		await _free_framed_board(board)
		return
	_check(gauge.is_visible_in_tree() and gauge.size.y <= 24.0 + 0.01, "it is at most 24 px tall (%.1f)" % gauge.size.y)
	# No info strip any more (spec 15.34): the gauge stands in its plan
	# rect, between the help sentence and the board.
	var hud_up: Control = board.find_child("HUD", true, false) as Control
	var rects: Dictionary = (hud_up.call("layout_plan") as Dictionary).get(&"rects", {}) if hud_up != null else {}
	var gauge_rect: Variant = rects.get(&"gauge")
	var board_rect: Variant = rects.get(&"board")
	var got: Rect2 = Rect2(gauge.global_position - hud_up.global_position, gauge.size) if hud_up != null else Rect2()
	_check(gauge_rect is Rect2 and board_rect is Rect2
		and (got.position - (gauge_rect as Rect2).position).abs().x <= 1.0 and (got.position - (gauge_rect as Rect2).position).abs().y <= 1.0
		and (gauge_rect as Rect2).end.y <= (board_rect as Rect2).position.y + 0.5,
		"it is in its plan rect, above the board (%s, plan %s)" % [str(got), str(gauge_rect)])
	var portrait: Array = await _gauge_story(board)
	await _frames(2)
	var marks: Dictionary = gauge.call("drawn_marks")
	_check(marks.get(&"diamond", false) == true, "it draws the prediction diamond (%s)" % str(marks))
	_check(marks.get(&"numbers", []) == EntropyGauge.numbers(gauge.get_chaos(), gauge.get_predicted()) and (marks.get(&"numbers", []) as Array).size() == 2,
		"it writes chaos now and after the pulse (%s, %.0f and %.0f)" % [str(marks), gauge.get_chaos(), gauge.get_predicted()])
	_check(not marks.has(&"advice"), "nothing stands at the bar's end (%s)" % str(marks))
	_check(marks.get(&"marker", false) == true, "it draws the current value's marker")
	_check(marks.get(&"words", false) == true and gauge.names_drawn().size() == 3,
		"it always writes its three names (%s at %.0f px)" % [", ".join(gauge.names_drawn()), gauge.size.x])
	_check(not (landscape[0] as PackedStringArray).is_empty() and portrait[0] == landscape[0],
		"it announces what the landscape gauge announces (%s / %s)" % [str(portrait[0]), str(landscape[0])])
	_check(portrait[1] == landscape[1] and portrait[2] == landscape[2], "it keeps the accessible name and description")
	_check_no_errors("with the gauge upright")
	await _free_framed_board(board)
