extends SceneTree
## Headless smoke test of the title's stage band (entry menu plan T4b,
## src/menus/title_stage_view.gd, the owner's answers of 2026-11-27).
##
##   godot --headless --path . --script res://tests/ui/test_title_stage_smoke.gd
##
## It runs res://src/main/main.tscn with the real autoloads, opens the title
## at 1280x720 (SIDE) and drives the stage by hand (self_clocked off,
## step(delta) at 60 frames a second, no real waits):
##   - nothing shows in the lead of dark; then both takes of a cycle play
##     as one replay, at most TitleStage.MAX_BEADS beads at any moment, every
##     bead on the baseline, inside the band;
##   - the pills stand upright (no facing), on the baseline, and light only
##     once an operator of the replay has acted (never before the first
##     real operate step), every pill of the cycle at some point; the signs
##     drawn over beads in the glass have no facing;
##   - the stream lies on the baseline, its ends on columns 0 and 9;
##   - the labels are drawn (no Label node in the stage), at least 12 px,
##     under the pills, inside the band, apart from each other; also at
##     960x540 and upright at 390x664 (TOP);
##   - each meeting pair of the cycle is handed to the particle layer at
##     most once (by the pairs' ids), only pairs of the cycle, and at least
##     one is shown;
##   - the labels are drawn by the stage's last child (over every aura);
##   - a second cycle follows after the gap;
##   - no GameEvents signal is emitted and nothing reaches a recording
##     telemetry platform while the stage plays (web behaviour forced);
##   - with a play data card open the stage holds: the cycle that plays
##     ends and no new one starts; a card opened in the lead of dark starts
##     none at all; the held stage stops processing; after the answer it
##     plays again;
##   - Light graphics (a new visit): the QUIET arrangement, the stage hidden
##     and without a model;
##   - GraphicsGuard on the title (its sounds synthesised first, audit A2):
##     slow frames switch to Light once, the
##     switch is announced, the arrangement and the focus stay, the band
##     eases dark (no light cut, no new rise), then stops processing; the
##     next visit shows QUIET;
##   - a resize (font scale 2.0) to an arrangement with no stage while beads
##     are out: the layer is cleared and nothing of it processes; back again,
##     the stage starts from its lead of dark;
##   - a live change to reduced motion: the particle layer fades (never a
##     jump), the pills' lights fall on their own and none rises again, the still picture fades
##     in, then nothing moves and the view stops processing; the column and
##     the focus do not move; the still picture has at most MAX_BEADS beads
##     on the baseline; high contrast shows the still picture too;
##   - Hebrew: the band moves to the other side of the column, everything
##     inside it is placed as in English; the reopened title keeps its visit;
##   - a source scan: the view names no SaveManager, PlayTelemetry,
##     ActionLog, Haptics, AudioManager or GameEvents.
## Any engine or script error logged on the way fails the run.
##
## SaveManager and SettingsManager are pointed at scratch files; everything
## is put back at the end. Exit code = number of failed checks (99 = hung).

const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")
const TitleStage := preload("res://src/systems/title_stage.gd")
const TitleStageView := preload("res://src/menus/title_stage_view.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const BeadNumbers := preload("res://src/particles/bead_numbers.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const Particle := preload("res://src/particles/particle.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_title_stage_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_title_stage_smoke_settings.cfg"
const WATCHDOG_SEC: float = 240.0
const FRAME: float = 1.0 / 60.0
const VIEW_SCRIPT: String = "res://src/menus/title_stage_view.gd"
const BANNED: Array[String] = ["SaveManager", "PlayTelemetry", "ActionLog", "Haptics", "AudioManager", "GameEvents", "emit_signal"]


class ErrorCatcher:
	extends Logger
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text: String = rationale if not rationale.is_empty() else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass


class TelemetryRecorder:
	extends PlayTelemetry.Platform
	var requests: Array[Array] = []

	func send(id: int, method: String, path: String, body: String) -> bool:
		requests.append([id, method, path, body])
		return true

	func read_signup_token() -> String:
		return ""


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null
var _events: Node = null
var _settings: Node = null
var _save: Node = null
var _main: Control = null
var _signals_seen: Dictionary[String, int] = {}
var _counting: bool = false
## Seconds of frame time _frames() has waited for (the engine's own deltas).
var _waited_sec: float = 0.0
# English placements of the band's inside, for the Hebrew pass.
var _english_inside: Dictionary = {}


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("  FAIL  the run did not finish within %d seconds" % int(WATCHDOG_SEC))
	quit(99)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame
		_waited_sec += root.get_process_delta_time()


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


func _screen() -> Control:
	var node: Variant = _main.get(&"current_screen")
	return node as Control if node is Control else null


func _navigate(screen: StringName, params: Dictionary = {}) -> void:
	_events.emit_signal(&"navigate", screen, params)
	await _frames(4)


func _set_setting(property: StringName, key: StringName, value: Variant) -> void:
	_settings.set(property, value)
	_settings.emit_signal(&"setting_changed", key, value)
	await _frames(2)


func _view() -> TitleStageView:
	var screen: Control = _screen()
	if screen == null or not screen.has_method(&"stage_view"):
		return null
	return screen.call(&"stage_view") as TitleStageView


# The view is driven by hand from here on.
func _take_over(view: TitleStageView) -> void:
	view.self_clocked = false
	view.set_process(false)


func _on_any_signal(signal_name: String) -> void:
	if _counting:
		_signals_seen[signal_name] = _signals_seen.get(signal_name, 0) + 1


func _run() -> void:
	print("")
	print("=== title stage smoke test ===")
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_save = root.get_node_or_null("SaveManager")
	if _events == null or _settings == null or _save == null:
		print("  FAIL  the autoloads are missing")
		quit(1)
		return

	var real_save_path: String = _save.get(&"save_path")
	var real_settings_path: String = _settings.get(&"settings_path")
	var real_settings: Dictionary = {}
	for property: StringName in [&"high_contrast_mode", &"font_scale", &"reduced_motion", &"color_blind_mode", &"graphics"]:
		real_settings[property] = _settings.get(property)
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_settings.set(&"high_contrast_mode", false)
	_settings.set(&"font_scale", 1.0)
	_settings.set(&"reduced_motion", false)
	_settings.set(&"color_blind_mode", &"off")
	_settings.set(&"graphics", &"full")
	# The play data question was answered (it would hold the stage).
	_settings.set(&"play_data_asked", true)

	for entry: Dictionary in _events.get_signal_list():
		var signal_name: String = entry["name"]
		var argc: int = (entry["args"] as Array).size()
		var counter: Callable = _on_any_signal.bind(signal_name)
		_events.connect(signal_name, counter.unbind(argc) if argc > 0 else counter)

	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(_main)
	await _frames(4)

	root.size = Vector2i(1280, 720)
	await _frames(3)
	await _navigate(&"title")

	await _test_living()
	await _test_hold()
	await _test_light()
	await _test_guard()
	await _test_hidden_mid_cycle()
	await _test_live_change()
	await _test_high_contrast()
	await _test_labels_at(Vector2i(960, 540), "960x540")
	await _test_labels_at(Vector2i(390, 664), "390x664 upright")
	root.size = Vector2i(1280, 720)
	await _frames(4)
	await _test_hebrew()
	_test_source_scan()

	_section("teardown")
	_main.queue_free()
	await _frames(2)
	for property: StringName in real_settings:
		_settings.set(property, real_settings[property])
	_save.call(&"flush")
	_save.set(&"save_path", real_save_path)
	_save.call(&"load_from_disk")
	_settings.call(&"flush")
	_settings.set(&"settings_path", real_settings_path)
	_settings.call(&"load_from_disk")
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_check(_catcher.messages.is_empty(), "no engine or script errors were logged (%d)" % _catcher.messages.size())
	for message: String in _catcher.messages:
		print("        error: %s" % message)
	print("")
	print("=== %d checks, %d failed ===" % [_checks, _failures])
	quit(mini(_failures, 98))


# ----------------------------------------------------------------------------
# Living
# ----------------------------------------------------------------------------

func _test_living() -> void:
	_section("living stage at 1280x720")
	var screen: Control = _screen()
	var view: TitleStageView = _view()
	if view == null:
		_check(false, "the title has a TitleStageView")
		return
	_check(view.name == "Stage" and view.is_visible_in_tree(), "the stage band shows the TitleStageView \"Stage\"")
	_check(screen.get(&"fit_arrangement") == &"side", "sideways: the SIDE arrangement (%s)" % str(screen.get(&"fit_arrangement")))
	_check(view.kind() == LookLevel.TITLE_LIVING and screen.call(&"stage_running"), "Full graphics: the living stage plays")
	_check(view.is_processing(), "the living stage processes itself")
	_check(view.layout_direction == Control.LAYOUT_DIRECTION_LTR, "the stage is pinned left to right")
	_check(view.find_children("*", "Label", true, false).is_empty(), "no Label node in the stage: the labels are drawn")
	var labels_node: Node = view.get_node_or_null("Labels")
	_check(labels_node != null and labels_node.get_index() == view.get_child_count() - 1
		and view.get_node("Labels").get_index() > view.get_node("Particles").get_index()
		and labels_node.get_index() > view.get_node("Pill_3").get_index(),
		"the labels are drawn by the stage's last child, over the pills' auras and the beads")
	_check(is_equal_approx(TitleStageView.PLATE_ALPHA, 1.0), "the label plates are opaque")
	_take_over(view)
	_check_static_layout(view, "1280x720")

	var telemetry: PlayTelemetry = _main.get_node_or_null("PlayTelemetry") as PlayTelemetry
	var recorder: TelemetryRecorder = TelemetryRecorder.new()
	PlayTelemetry.web_override = 1
	if telemetry != null:
		telemetry.use_platform(recorder)
	_signals_seen = {}
	_counting = true

	# A fresh model so the lead of dark is seen from its start.
	view.start(0, LookLevel.TITLE_LIVING)
	var made: TitleStage.Cycle = view.model().cycle()
	var merged: TurnResult = TitleStage.merged(made)
	var first_act: int = _first_act_step(merged)
	var acting: Dictionary[int, bool] = _acting_columns(merged)
	var lead_frames: int = int(floor(TitleStage.LEAD_SECONDS / FRAME)) - 1
	var dark: bool = true
	for i: int in lead_frames:
		view.step(FRAME)
		if view.spawner().count() > 0 or view.played_index() >= 0:
			dark = false
	_check(dark, "nothing plays in the lead of dark (%.1f s)" % TitleStage.LEAD_SECONDS)

	var most: int = 0
	var off_line: Array[String] = []
	var outside: Array[String] = []
	var early_light: Array[String] = []
	var faced_signs: int = 0
	var lit_ever: Dictionary[int, bool] = {}
	# The band holds columns 0 to 9 whole (TitleLayout.STAGE_SPAN_CELLS): a
	# stack resting on an end column stays inside it, never in the title's
	# column (tests/ui/test_title_fit_sweep.gd checks every bead's disc).
	var band: Rect2 = Rect2(Vector2.ZERO, view.size).grow(0.5)
	var column_node: Control = screen.find_child("Column", true, false) as Control
	var column_rect: Rect2 = column_node.get_global_rect() if column_node != null else Rect2()
	var into_column: int = 0
	var handed: Dictionary[String, int] = {}
	var alive_before: Dictionary[String, bool] = {}
	var frames: int = int(ceil((made.duration + 0.5) / FRAME)) + 4
	# THE GROUND'S LIGHT: the title feeds its ground from the stage's pills
	# at the end of every step (title_screen.gd).
	var ground: EntropyBackdrop = screen.call(&"ground") as EntropyBackdrop
	_check(ground != null and ground.name == "Ground" and int(screen.call(&"ground_fed")) == 4 and ground.stage_pills().size() == 4,
		"the ground is fed the stage's four pills")
	_check(ground != null and not ground.is_active() and not ground.reflection_wanted(), "the ground has no entropy patterns and no reflection")
	var box_wrong: Array[String] = []
	if ground != null:
		var to_ground: Transform2D = ground.get_global_transform().affine_inverse()
		for p: int in view.pills().size():
			var pill: OperatorView = view.pills()[p]
			var want: Rect2 = to_ground * pill.get_global_transform() * OperatorView.pill_box(Rect2(Vector2.ZERO, pill.size), pill.dir)
			var found: bool = false
			for kept: Dictionary in ground.stage_pills():
				if int(kept["key"]) == _ground_key(p) and (kept["rect"] as Rect2).is_equal_approx(want) and int(kept["kind"]) == pill.op_type:
					found = true
			if not found:
				box_wrong.append("pill %d" % p)
	_check(box_wrong.is_empty(), "each fed box is its pill's own box and type, in the ground's pixels %s" % str(box_wrong))
	var sets_before: int = ground.pill_set_count() if ground != null else 0
	var ground_off: Array[String] = []
	var ground_lit: int = 0
	for i: int in frames:
		view.step(FRAME)
		if ground != null:
			for p: int in view.pills().size():
				var level: float = view.pills()[p].light_level()
				var act: float = ground.pill_act(_ground_key(p))
				var want_act: float = level * level * (3.0 - 2.0 * level) * ground.operator_gate()
				if absf(act - want_act) > 0.001 and ground_off.size() < 5:
					ground_off.append("frame %d pill %d: %.3f, light %.3f" % [i, p, act, level])
				if act > 0.0:
					ground_lit += 1
		if view.played_index() != 0:
			continue
		var alive_now: Dictionary[String, bool] = {}
		for meeting: Dictionary in view.spawner().meetings():
			var key: String = "%d-%d" % [int(meeting["a"]), int(meeting["b"])]
			alive_now[key] = true
			if not alive_before.has(key):
				handed[key] = handed.get(key, 0) + 1
		alive_before = alive_now
		var count: int = view.spawner().count()
		most = maxi(most, count)
		for particle: Particle in view.spawner().all_particles():
			var at: Vector2 = view.spawner().position + particle.position
			if absf(at.y - view.baseline()) > 0.5 and off_line.size() < 5:
				off_line.append("#%d at %s" % [particle.particle_id, str(at)])
			if not band.has_point(at) and outside.size() < 5:
				outside.append("#%d at %s" % [particle.particle_id, str(at)])
			if column_rect.has_point(view.get_global_rect().position + at):
				into_column += 1
		if view.spawner().signs_facing:
			faced_signs += view.spawner().signs().size()
		var pills: Array[OperatorView] = view.pills()
		for p: int in pills.size():
			if pills[p].light_level() > 0.0:
				lit_ever[view.pill_columns()[p]] = true
				if view.replay().current_step() < first_act and early_light.size() < 5:
					early_light.append("column %d at step %d" % [view.pill_columns()[p], view.replay().current_step()])
	_check(view.played_index() == 0, "the first cycle was played")
	_check(ground_off.is_empty() and ground_lit > 0, "the ground's light follows each pill's light on every frame (%d lit samples) %s" % [ground_lit, str(ground_off)])
	_check(ground != null and is_equal_approx(ground.operator_gate(), 1.0), "Full: the wash is drawn (operator gate 1)")
	_check(ground != null and ground.pill_set_count() == sets_before, "while only the lights move no box is sent again (%d set calls)" % ((ground.pill_set_count() - sets_before) if ground != null else -1))
	_check(most > 0 and most <= TitleStage.MAX_BEADS, "at most %d beads at once, both takes together (most %d)" % [TitleStage.MAX_BEADS, most])
	_check(off_line.is_empty(), "every bead stays on the baseline %s" % str(off_line))
	_check(outside.is_empty(), "every bead stays inside the band %s" % str(outside))
	_check(into_column == 0, "no bead reaches into the title's column (%d)" % into_column)
	_check(early_light.is_empty(), "no pill lights before a piece acts (first real operate at step %d) %s" % [first_act, str(early_light)])
	var lit_columns: Array[int] = []
	lit_columns.assign(lit_ever.keys())
	lit_columns.sort()
	var acting_columns: Array[int] = []
	acting_columns.assign(acting.keys())
	acting_columns.sort()
	_check(lit_columns == acting_columns, "the pills that lit are those whose operator acted (%s, acted %s)" % [str(lit_columns), str(acting_columns)])
	_check(faced_signs == 0, "the signs over beads in the glass have no facing (%d faced)" % faced_signs)
	var pairs: int = TitleStage.merged_meetings(made).size()
	var known: Dictionary[String, bool] = {}
	for meeting: Dictionary in TitleStage.merged_meetings(made):
		known["%d-%d" % [int(meeting["a"]), int(meeting["b"])]] = true
	var twice: Array[String] = []
	var strange: Array[String] = []
	for key: String in handed:
		if handed[key] > 1:
			twice.append(key)
		if not known.has(key):
			strange.append(key)
	_check(handed.size() >= 1 and handed.size() == view.meetings_added() and twice.is_empty() and strange.is_empty(),
		"the meetings of the cycle are shown, each pair at most once (%d pairs of %d; twice %s, not of the cycle %s)" % [handed.size(), pairs, str(twice), str(strange)])

	var gap_frames: int = int(ceil((TitleStage.GAP_SECONDS + 1.0) / FRAME))
	for i: int in gap_frames:
		view.step(FRAME)
	_check(view.played_index() == 1, "after the gap the next cycle plays (%d)" % view.played_index())

	_counting = false
	var seen: Array[String] = []
	seen.assign(_signals_seen.keys())
	_check(seen.is_empty(), "no GameEvents signal while the stage plays %s" % str(seen))
	_check(recorder.requests.is_empty(), "nothing reaches the telemetry platform (%d requests)" % recorder.requests.size())
	PlayTelemetry.web_override = -1
	if telemetry != null:
		telemetry.use_platform(PlayTelemetry.Platform.new())


# The key of the stage band's pill `index` on the title's ground (the QUIET
# row's pills are on row 2).
func _ground_key(index: int, quiet: bool = false) -> int:
	return EntropyBackdrop.pill_key(Vector2i(index, 2 if quiet else 1))


func _first_act_step(log: TurnResult) -> int:
	for k: int in log.steps.size():
		for event: Dictionary in log.steps[k]:
			if StringName(event["t"]) == &"operate":
				for action: Dictionary in event["actions"]:
					if action["kind"] != GameTypes.KIND_PASS:
						return k
	return log.steps.size()


func _acting_columns(log: TurnResult) -> Dictionary[int, bool]:
	var out: Dictionary[int, bool] = {}
	for step: Array in log.steps:
		for event: Dictionary in step:
			if StringName(event["t"]) == &"operate":
				for action: Dictionary in event["actions"]:
					if action["kind"] != GameTypes.KIND_PASS:
						out[(event["pos"] as Vector2i).x] = true
	return out


# Pills upright on the baseline, the stream on it, the labels under them.
func _check_static_layout(view: TitleStageView, where: String) -> void:
	var band: Rect2 = Rect2(Vector2.ZERO, view.size)
	var pills: Array[OperatorView] = view.pills()
	var wrong: Array[String] = []
	for i: int in pills.size():
		var pill: OperatorView = pills[i]
		var center: Vector2 = pill.position + pill.size * 0.5
		if pill.dir != Vector2i.ZERO or pill.op_type != TitleStage.ORDER[i] \
				or absf(center.y - view.baseline()) > 0.5 or absf(center.x - view.column_x(view.pill_columns()[i])) > 0.5 \
				or not band.grow(0.5).encloses(Rect2(pill.position, pill.size)):
			wrong.append("%d: %s dir %s at %s" % [i, str(pill.op_type), str(pill.dir), str(center)])
	_check(wrong.is_empty(), "%s: Tide, Kin, Prism, Echo stand upright on the baseline in the band %s" % [where, str(wrong)])
	var lane: StringName = view.lane()
	var last: int = TitleStage.columns_of(lane) - 1
	var inset: float = TitleStageView.STREAM_END_INSET * view.cell()
	var ends: PackedVector2Array = view.stream_ends()
	_check(absf(ends[0].y - view.baseline()) < 0.5 and absf(ends[1].y - view.baseline()) < 0.5
		and absf(ends[0].x - view.column_x(0) - inset) < 0.5 and absf(ends[1].x - view.column_x(last) + inset) < 0.5,
		"%s: the stream runs on the baseline between the two Observers' rings" % where)
	_check_ends(view, where)
	_check_glass(view, where)
	_check(view.look_cell() == view.cell() and is_equal_approx(view.spawner().look_scale, 1.0),
		"%s: pills and beads are drawn at board scale for the row's cell (look %.0f, cell %.0f)" % [where, view.look_cell(), view.cell()])
	var labels: Array[Dictionary] = view.labels()
	var bad: Array[String] = []
	for i: int in labels.size():
		var plate: Rect2 = labels[i]["rect"]
		var px: int = labels[i]["px"]
		var pill_bottom: float = pills[i].position.y + pills[i].size.y
		if px < UiStyle.MIN_TEXT_PX or plate.position.y < pill_bottom - 0.5 or not band.grow(0.5).encloses(plate):
			bad.append("%s %s px %d" % [labels[i]["text"], str(plate), px])
		if i > 0 and (labels[i - 1]["rect"] as Rect2).intersects(plate):
			bad.append("%s overlaps %s" % [labels[i]["text"], labels[i - 1]["text"]])
	_check(bad.is_empty() and labels.size() == 4, "%s: four labels of at least 12 px under the pills, inside the band, apart %s" % [where, str(bad)])


# ----------------------------------------------------------------------------
# Hold, Light, the live change, high contrast
# ----------------------------------------------------------------------------

func _test_hold() -> void:
	_section("a play data card holds the stage")
	var screen: Control = _screen()
	var view: TitleStageView = _view()
	_take_over(view)
	view.start(0, LookLevel.TITLE_LIVING)
	for i: int in int(ceil((TitleStage.LEAD_SECONDS + 1.0) / FRAME)):
		view.step(FRAME)
	_check(view.played_index() == 0, "a cycle plays before the card opens")
	var dialog: Control = screen.call(&"show_consent") as Control
	await _frames(2)
	_take_over(view)
	_check(dialog != null and not screen.call(&"stage_running"), "with the card open the stage does not run")
	var cycle_seconds: float = view.model().cycle().duration
	for i: int in int(ceil((cycle_seconds + TitleStage.GAP_SECONDS + 4.0) / FRAME)):
		view.step(FRAME)
	_check(view.played_index() == 0 and not view.replay().is_running(), "the cycle that played ended and no new one started (%d)" % view.played_index())
	if dialog != null:
		dialog.call(&"cancel")
	await _frames(3)
	_take_over(view)
	_check(screen.call(&"consent_dialog") == null and screen.call(&"stage_running"), "after the answer the stage runs again")
	for i: int in int(ceil((TitleStage.GAP_SECONDS + 0.5) / FRAME)):
		view.step(FRAME)
	_check(view.played_index() == 1, "and the next cycle plays (%d)" % view.played_index())

	# A card opened in the lead of dark (the web's first title) starts none.
	view.start(0, LookLevel.TITLE_LIVING)
	view.step(FRAME)
	dialog = screen.call(&"show_consent") as Control
	await _frames(2)
	_take_over(view)
	for i: int in int(ceil((TitleStage.LEAD_SECONDS + TitleStage.GAP_SECONDS + 3.0) / FRAME)):
		view.step(FRAME)
	_check(view.played_index() == -1 and view.spawner().count() == 0 and not view.model().running(),
		"a card opened in the lead of dark: no cycle starts under it (%d)" % view.played_index())
	_check(view.settled(), "the held stage has nothing left to move")
	view.self_clocked = true
	view.step(0.0)
	_check(not view.is_processing(), "the held stage stops processing")
	if dialog != null:
		dialog.call(&"cancel")
	await _frames(3)
	_check(view.is_processing(), "after the answer it processes again")
	_take_over(view)
	for i: int in int(ceil((TitleStage.LEAD_SECONDS + 0.5) / FRAME)):
		view.step(FRAME)
	_check(view.played_index() == 0, "and the first cycle plays (%d)" % view.played_index())
	view.self_clocked = true
	_settings.set(&"share_play_data", &"off")


func _test_light() -> void:
	_section("Light graphics: the quiet title")
	await _set_setting(&"graphics", &"graphics", &"light")
	await _navigate(&"title")
	var screen: Control = _screen()
	var view: TitleStageView = _view()
	_check(screen.get(&"fit_arrangement") == &"quiet", "Light: the QUIET arrangement (%s)" % str(screen.get(&"fit_arrangement")))
	_check(view != null and not view.is_visible_in_tree() and not view.is_processing(), "Light: no stream, the stage is hidden and still")
	_check(view != null and not view.has_model(), "Light: no stage model was built")
	# THE GROUND'S LIGHT in QUIET: the operator row's pills are fed, and at
	# Light LookLevel draws no wash (the backdrop's gate is 0).
	var ground: EntropyBackdrop = screen.call(&"ground") as EntropyBackdrop
	screen.set_process(false)
	screen.call(&"step", 10.0)
	await _frames(12)
	screen.call(&"step", 0.0)
	var quiet_fed: int = 0
	var quiet_lit: float = 0.0
	var quiet_act: float = 0.0
	if ground != null:
		for p: int in 4:
			if ground.pill_act(_ground_key(p, true)) >= 0.0:
				quiet_fed += 1
			quiet_act = maxf(quiet_act, ground.pill_act(_ground_key(p, true)))
		for kept: Dictionary in ground.stage_pills():
			quiet_lit = maxf(quiet_lit, float(kept["level"]))
	_check(int(screen.call(&"ground_fed")) == 4 and quiet_fed == 4, "QUIET: the ground is fed the operator row's four pills (%d)" % quiet_fed)
	_check(quiet_lit > 0.0, "QUIET: a lit pill's light reaches the ground's set (%.2f)" % quiet_lit)
	_check(ground != null and not LookLevel.stage_operators(ground.graphics_level()) and ground.operator_gate() == 0.0 and quiet_act == 0.0,
		"Light: LookLevel draws no wash on the ground (gate %.2f, act %.2f)" % [ground.operator_gate() if ground != null else -1.0, quiet_act])
	screen.set_process(true)
	await _set_setting(&"graphics", &"graphics", &"full")
	await _navigate(&"title")
	screen = _screen()
	_check(screen.get(&"fit_arrangement") == &"side" and _view().is_visible_in_tree(), "Full again (a new visit): the stage is back")


## T4c (entry menu plan 2.6): GraphicsGuard counts on the title too. Slow
## frames there switch Full to Light once; the guard announces it (the title
## has no status line); the arrangement and the focus stay, the band eases
## dark; the next visit shows QUIET.
func _test_guard() -> void:
	_section("GraphicsGuard on the title")
	var screen: Control = _screen()
	var guard: Node = _main.get_node_or_null("GraphicsGuard")
	_check(guard != null, "Main has the GraphicsGuard node")
	if guard == null or screen == null:
		return
	_check(guard.get(&"screen") == &"title", "the guard knows the title is on screen (%s)" % str(guard.get(&"screen")))
	var view: TitleStageView = _view()
	_take_over(view)
	view.start(0, LookLevel.TITLE_LIVING)
	var lit: bool = false
	for i: int in int(ceil((TitleStage.LEAD_SECONDS + view.model().cycle().duration) / FRAME)):
		view.step(FRAME)
		for pill: OperatorView in view.pills():
			if pill.light_level() > 0.6:
				lit = true
		if lit and view.spawner().count() > 0:
			break
	_check(lit and view.spawner().count() > 0, "a pill is lit and beads are out when the guard switches")
	var column: Control = screen.find_child("Column", true, false) as Control
	var column_rect: Rect2 = column.get_global_rect() if column != null else Rect2()
	var band_rect: Rect2 = view.get_global_rect()
	var focus_before: Control = screen.get_viewport().gui_get_focus_owner()
	var announced: Array[String] = []
	var on_announce: Callable = func(text: String) -> void: announced.append(text)
	_events.connect(&"announce", on_announce)
	# Audit A2: the guard counts nothing while AudioManager still synthesises
	# its sounds; the sounds are made now, as they would be a few seconds
	# after the launch.
	var audio: Node = root.get_node_or_null("AudioManager")
	if audio != null:
		audio.call(&"synthesize_all")
	var budget: RefCounted = guard.get(&"budget") as RefCounted
	budget.call(&"settle", 0.0)
	var now: float = 0.0
	var switched: bool = false
	for i: int in 600:
		now += 0.045
		if guard.call(&"step", 0.045, now, true):
			switched = true
			break
	_events.disconnect(&"announce", on_announce)
	_check(switched, "slow frames on the title: the guard switched (after %.1f s)" % now)
	_check(_settings.get(&"graphics") == &"light", "the guard stored Light")
	_check(announced.size() == 1 and announced[0].begins_with("Graphics set to Light"), "it was announced once (%d)" % announced.size())
	await _frames(3)
	_take_over(view)
	_check(screen.get(&"fit_arrangement") == &"side", "the arrangement stays while the title is open (%s)" % str(screen.get(&"fit_arrangement")))
	_check(_view() == view and view.is_visible_in_tree() and view.kind() == LookLevel.TITLE_NONE, "the same band stays and turns dark (%s)" % str(view.kind()))
	_check(column != null and column.get_global_rect().is_equal_approx(column_rect), "the column does not move")
	_check(view.get_global_rect().is_equal_approx(band_rect), "the band does not move (%s, was %s)" % [str(view.get_global_rect()), str(band_rect)])
	_check(not screen.call(&"stage_running"), "the stage no longer runs")
	_check(focus_before != null and screen.get_viewport().gui_get_focus_owner() == focus_before, "the focus stayed where it was (%s)" % (str(focus_before.name) if focus_before != null else "none"))
	_check(view.living_alpha() > 0.5, "the particle layer was not cut (alpha %.2f)" % view.living_alpha())
	var fade: Dictionary = _follow_fade(view, 2.5)
	_check((fade["cut"] as Array).is_empty(), "no light is cut: the pills fall at their own pace %s" % str(fade["cut"]))
	_check((fade["rises"] as Array).is_empty(), "no pill lights again after the switch %s" % str(fade["rises"]))
	_check(float(fade["jump"]) <= FRAME / StageLight.FALL_SECONDS + 0.001, "the particle layer fades out (largest step %.3f)" % float(fade["jump"]))
	_check(view.settled() and view.living_alpha() == 0.0 and view.still_alpha() == 0.0 and view.spawner().count() == 0,
		"then the band is dark: no still picture, the layer empty")
	view.self_clocked = true
	view.step(0.0)
	_check(not view.is_processing(), "the dark band stops processing")
	_check(not guard.call(&"step", 0.045, now + 0.045, true), "it never switches a second time")
	await _navigate(&"title")
	_check(_screen().get(&"fit_arrangement") == &"quiet", "the next visit shows QUIET (%s)" % str(_screen().get(&"fit_arrangement")))
	await _set_setting(&"graphics", &"graphics", &"full")
	await _navigate(&"title")
	_check(_screen().get(&"fit_arrangement") == &"side", "Full again for the next passes")


## Follows a fade for `seconds`: lights cut, new rises (a pill that rises
## after a frame where it did not), lights that snap up (a rise of more
## than FRAME / LIGHT_EASE_MIN in one frame), the largest step of the
## layer's fade and of the still picture's.
func _follow_fade(view: TitleStageView, seconds: float) -> Dictionary:
	var cut: Array[String] = []
	var rises: Array[String] = []
	var snaps: Array[String] = []
	var jump: float = 0.0
	var last_alpha: float = view.living_alpha()
	var last_still: float = view.still_alpha()
	var last_levels: Array[float] = []
	var rising: Array[bool] = []
	for pill: OperatorView in view.pills():
		last_levels.append(pill.light_level())
		rising.append(true)
	for i: int in int(ceil(seconds / FRAME)):
		view.step(FRAME)
		jump = maxf(jump, last_alpha - view.living_alpha())
		jump = maxf(jump, view.still_alpha() - last_still - FRAME / UiStyle.LIGHT_EASE_MIN)
		last_alpha = view.living_alpha()
		last_still = view.still_alpha()
		var pills: Array[OperatorView] = view.pills()
		for p: int in pills.size():
			var level: float = pills[p].light_level()
			var drop: float = last_levels[p] - level
			if drop > FRAME / StageLight.FALL_SECONDS + 0.001 and cut.size() < 5:
				cut.append("pill %d fell %.3f in one frame" % [p, drop])
			if level - last_levels[p] > FRAME / UiStyle.LIGHT_EASE_MIN + 0.001 and snaps.size() < 5:
				snaps.append("pill %d rose %.3f in one frame" % [p, level - last_levels[p]])
			var up: bool = level > last_levels[p] + 0.0001
			if up and not rising[p] and rises.size() < 5:
				rises.append("pill %d at frame %d" % [p, i])
			rising[p] = up
			last_levels[p] = level
	return {"cut": cut, "rises": rises, "snaps": snaps, "jump": jump}


## A resize to an arrangement with no stage while beads are out (font scale
## 2.0 at 960x540 gives QUIET; at 1280x720 the side stage now stays): the band is hidden, its layer cleared and
## nothing of it processes; back at 1.0 it starts again from its lead.
func _test_hidden_mid_cycle() -> void:
	_section("the band hidden in the middle of a cycle")
	var screen: Control = _screen()
	var view: TitleStageView = _view()
	_take_over(view)
	view.start(0, LookLevel.TITLE_LIVING)
	for i: int in int(ceil((TitleStage.LEAD_SECONDS + view.model().cycle().duration) / FRAME)):
		view.step(FRAME)
		if view.spawner().count() > 0:
			break
	_check(view.spawner().count() > 0, "beads are out before the resize")
	view.self_clocked = true
	root.size = Vector2i(960, 540)
	await _set_setting(&"font_scale", &"font_scale", 2.0)
	await _frames(4)
	_check(_screen() == screen and _view() == view, "the same title and band (a setting change does not reopen it)")
	if screen.call(&"stage_shown"):
		_check(false, "font scale 2.0 at 960x540 should leave no stage band (%s)" % str(screen.get(&"fit_arrangement")))
	else:
		var busy: int = 0
		for particle: Particle in view.spawner().all_particles():
			if particle.is_processing():
				busy += 1
		_check(not view.is_visible_in_tree() and not view.is_processing(), "the band is hidden and does not process")
		_check(view.spawner().count() == 0 and busy == 0, "its layer is cleared: no bead left processing (%d, %d processing)" % [view.spawner().count(), busy])
		_check(not view.replay().is_running() and not view.has_model(), "no replay runs and the model is forgotten")
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	root.size = Vector2i(1280, 720)
	await _frames(4)
	_check(screen.call(&"stage_shown") and view.is_visible_in_tree() and view.played_index() == -1,
		"back at 1.0 the band shows again from its lead of dark (%d)" % view.played_index())
	# A live font change can leave the band a few px off until the next fit
	# (never seen in play: the font scale changes on the Settings screen); the
	# next passes start from a fresh title.
	await _navigate(&"title")


func _test_live_change() -> void:
	_section("a live change to reduced motion")
	var screen: Control = _screen()
	var view: TitleStageView = _view()
	_take_over(view)
	view.start(0, LookLevel.TITLE_LIVING)
	var lit: bool = false
	for i: int in int(ceil((TitleStage.LEAD_SECONDS + view.model().cycle().duration) / FRAME)):
		view.step(FRAME)
		for pill: OperatorView in view.pills():
			if pill.light_level() > 0.6:
				lit = true
		if lit and view.spawner().count() > 0:
			break
	_check(lit and view.spawner().count() > 0, "a pill is lit and beads are out when the setting changes")
	var column: Control = screen.find_child("Column", true, false) as Control
	var column_rect: Rect2 = column.get_global_rect() if column != null else Rect2()
	var band_rect: Rect2 = view.get_global_rect()
	var focus: Control = screen.get_viewport().gui_get_focus_owner()
	var levels_before: Array[float] = []
	for pill: OperatorView in view.pills():
		levels_before.append(pill.light_level())
	var ground: EntropyBackdrop = screen.call(&"ground") as EntropyBackdrop
	var wash_before: float = 0.0
	for p: int in 4:
		wash_before = maxf(wash_before, ground.pill_act(_ground_key(p)))
	_check(wash_before > 0.0, "the lit pill lights the ground before the change (%.2f)" % wash_before)
	ground.set_process(false)
	# A frame of its own first: the next frame's delta must not count the
	# steps above.
	await _frames(1)
	_waited_sec = 0.0
	await _set_setting(&"reduced_motion", &"reduced_motion", true)
	await _frames(2)
	_take_over(view)
	_check(_view() == view and view.kind() == LookLevel.TITLE_STILL, "the same view turns still (%s)" % str(view.kind()))
	# The ground's wash eases out with the level (never cut): the gate falls
	# over StageLight.FALL_SECONDS, at most one frame's share a frame.
	# (The setting change lets the ground process again: the frames waited
	# for since then count, with the time the engine gave each of them, and
	# one frame more for the one being drawn.)
	var passed_sec: float = _waited_sec + root.get_process_delta_time()
	var least: float = 1.0 - passed_sec / StageLight.FALL_SECONDS - 0.03
	_check(ground.operator_gate() >= least, "the ground's wash is not cut by the setting change (gate %.2f after %.2f s, at least %.2f)" % [ground.operator_gate(), passed_sec, least])
	ground.set_process(false)
	var gate_jump: float = 0.0
	var gate_was: float = ground.operator_gate()
	for i: int in int(ceil((StageLight.FALL_SECONDS + 0.2) / FRAME)):
		ground.step(FRAME)
		gate_jump = maxf(gate_jump, absf(ground.operator_gate() - gate_was))
		gate_was = ground.operator_gate()
	_check(ground.operator_gate() == 0.0 and gate_jump <= FRAME / UiStyle.LIGHT_EASE_MIN + 0.0001,
		"under reduced motion the wash eases to nothing over at least LIGHT_EASE_MIN (largest step %.4f)" % gate_jump)
	ground.set_process(true)
	_check(column != null and column.get_global_rect().is_equal_approx(column_rect), "the column does not move")
	_check(view.get_global_rect().is_equal_approx(band_rect), "the band does not move (%s, was %s)" % [str(view.get_global_rect()), str(band_rect)])
	_check(screen.get_viewport().gui_get_focus_owner() == focus, "the focus stays where it was")
	var cut: Array[String] = []
	var snapped: Array[String] = []
	var pills_now: Array[OperatorView] = view.pills()
	for p: int in levels_before.size():
		if levels_before[p] > 0.05 and pills_now[p].light_level() <= 0.0:
			cut.append("pill %d cut while the setting changed" % p)
		if pills_now[p].light_level() - levels_before[p] > 0.3:
			snapped.append("pill %d %.2f -> %.2f" % [p, levels_before[p], pills_now[p].light_level()])
	_check(snapped.is_empty(), "no still light snaps up while the setting changes %s" % str(snapped))
	var fade: Dictionary = _follow_fade(view, 2.5)
	cut.append_array(fade["cut"] as Array)
	var jump: float = float(fade["jump"])
	_check(cut.is_empty(), "no light is cut: the pills fall at their own pace %s" % str(cut))
	_check((fade["snaps"] as Array).is_empty(), "the still lights rise over LIGHT_EASE_MIN %s" % str(fade["snaps"]))
	_check((fade["rises"] as Array).is_empty(), "no pill lights again after the change (the replay under the fade lights nothing) %s" % str(fade["rises"]))
	_check(jump <= FRAME / StageLight.FALL_SECONDS + 0.001, "the particle layer fades out, the still picture fades in (largest step %.3f)" % jump)
	_check(view.settled() and view.living_alpha() == 0.0 and view.still_alpha() == 1.0 and view.spawner().count() == 0,
		"then the still picture alone shows and the layer is empty")
	var still_act: float = 0.0
	for p: int in 4:
		still_act = maxf(still_act, ground.pill_act(_ground_key(p)))
	_check(still_act == 0.0, "the still picture's lit pills light nothing on the ground (%.2f)" % still_act)
	view.self_clocked = true
	view.step(0.0)
	_check(not view.is_processing(), "the still stage stops processing")
	_check_still(view, "reduced motion")
	_check_static_layout(view, "reduced motion")
	# Still -> still: high contrast on while reduced motion is on. The lit
	# pills fall at their own pace (never cut), then rise again when it goes.
	for contrast: bool in [true, false]:
		var where: String = "high contrast %s under reduced motion" % ("on" if contrast else "off")
		var before: Array[float] = []
		for pill: OperatorView in view.pills():
			before.append(pill.light_level())
		await _set_setting(&"high_contrast_mode", &"high_contrast_mode", contrast)
		await _frames(2)
		_take_over(view)
		_check(_view() == view and view.kind() == LookLevel.TITLE_STILL, "%s: the same still view" % where)
		var jumped: Array[String] = []
		var after: Array[OperatorView] = view.pills()
		for p: int in before.size():
			if absf(after[p].light_level() - before[p]) > 0.3:
				jumped.append("pill %d %.2f -> %.2f" % [p, before[p], after[p].light_level()])
		_check(jumped.is_empty(), "%s: no still light is cut or snaps while the setting changes %s" % [where, str(jumped)])
		var eased: Dictionary = _follow_fade(view, 2.5)
		_check((eased["cut"] as Array).is_empty() and (eased["snaps"] as Array).is_empty(),
			"%s: the still lights ease %s %s" % [where, str(eased["cut"]), str(eased["snaps"])])
		_check(view.settled(), "%s: then the still picture stands" % where)
		_check_still(view, where)
	view.self_clocked = true
	await _set_setting(&"reduced_motion", &"reduced_motion", false)
	await _frames(2)
	_check(_view().kind() == LookLevel.TITLE_LIVING and _view().is_processing(), "motion on again: the living stage plays")


func _check_still(view: TitleStageView, where: String) -> void:
	var beads: Array[Dictionary] = view.still_beads()
	var bad: Array[String] = []
	var band: Rect2 = Rect2(Vector2.ZERO, view.size)
	var types: Dictionary[int, bool] = {}
	for bead: Dictionary in beads:
		var at: Vector2 = bead["at"]
		types[int(bead["type"])] = true
		if absf(at.y - view.baseline()) > 0.5 or not band.has_point(at):
			bad.append(str(at))
	_check(beads.size() > 0 and beads.size() <= TitleStage.MAX_BEADS, "%s: the still picture has 1 to %d beads (%d)" % [where, TitleStage.MAX_BEADS, beads.size()])
	_check(bad.is_empty(), "%s: every still bead is on the baseline in the band %s" % [where, str(bad)])
	_check(types.size() >= 2, "%s: the still picture shows both takes' types (%d)" % [where, types.size()])
	# THE STILL LIGHTS: the pills that acted stand lit, as in the mock; in
	# high contrast they stay unlit.
	var levels: Array[float] = []
	for pill: OperatorView in view.pills():
		levels.append(pill.light_level())
	if ThemePalette.high_contrast():
		_check(levels == [0.0, 0.0, 0.0, 0.0], "%s: the pills are unlit in high contrast %s" % [where, str(levels)])
	else:
		var wanted: Array[float] = TitleStageView.still_light_levels(TitleStage.still_cycle(view.lane()), view.lane())
		_check(levels == wanted and wanted.max() == 1.0,
			"%s: the pills that acted stand lit in the still picture %s (wanted %s)" % [where, str(levels), str(wanted)])
	# Board scale: each bead has the board's radius for the row's cell (or
	# less, in a stack), and beads of different spots never overlap.
	var cell: float = view.cell()
	var sized: Array[String] = []
	var overlaps: Array[String] = []
	for i: int in beads.size():
		var bead: Dictionary = beads[i]
		var full: float = Particle.radius_for(int(bead["density"]), cell)
		var radius: float = bead["radius"]
		if radius > full + 0.01 or radius < 0.5 * full:
			sized.append("density %d radius %.1f (board %.1f)" % [int(bead["density"]), radius, full])
		for j: int in range(i + 1, beads.size()):
			var other: Dictionary = beads[j]
			var apart: float = (bead["at"] as Vector2).distance_to(other["at"])
			if apart > 0.5 * cell and apart < radius + float(other["radius"]) - 0.01:
				overlaps.append("%d and %d %.1f apart" % [i, j, apart])
	_check(sized.is_empty(), "%s: every still bead has the board's size for the row's cell %s" % [where, str(sized)])
	_check(overlaps.is_empty(), "%s: no two still beads of different spots overlap %s" % [where, str(overlaps)])
	# NONE ON A PILL, and THE NUMBERS (BeadNumbers, THE RULE: a number is
	# readable or it is not drawn): a bead carries its number only where it
	# has room for it, the beads of a line that have none share one plate,
	# and no number lies on another number, on a bead's own number, on a
	# pill, on a label or outside the band.
	var pill_boxes: Array[Rect2] = []
	for pill: OperatorView in view.pills():
		pill_boxes.append(OperatorView.pill_box(Rect2(pill.position, pill.size), Vector2i.ZERO))
	var on_pill: Array[String] = []
	var unreadable: Array[String] = []
	var carried: Array[Rect2] = []
	var needs_plate: bool = false
	for bead: Dictionary in beads:
		var box: Rect2 = Rect2(bead["at"] as Vector2, Vector2.ZERO).grow(float(bead["radius"]))
		for pill_box: Rect2 in pill_boxes:
			if pill_box.intersects(box):
				on_pill.append("the %d at x %.1f (radius %.1f)" % [int(bead["density"]), box.get_center().x, float(bead["radius"])])
		if bool(bead["digit"]):
			if not BeadNumbers.fits(float(bead["radius"])):
				unreadable.append("a %d on a bead of %.1f px" % [int(bead["density"]), float(bead["radius"])])
			carried.append(box)
		else:
			needs_plate = true
	_check(on_pill.is_empty(), "%s: no still bead lies on a pill %s" % [where, str(on_pill)])
	_check(unreadable.is_empty(), "%s: a still bead carries its number only where it has room for it %s" % [where, str(unreadable)])
	var plates: Array[Dictionary] = view.still_numbers()
	_check(not needs_plate or not plates.is_empty(), "%s: the beads too small for a number share a plate (%d)" % [where, plates.size()])
	var misplaced: Array[String] = []
	var label_boxes: Array[Rect2] = []
	for label: Dictionary in view.labels():
		label_boxes.append(label["rect"] as Rect2)
	for i: int in plates.size():
		var rect: Rect2 = plates[i]["rect"]
		var text: String = plates[i]["text"]
		if text.is_empty() or int(plates[i]["px"]) < UiStyle.MIN_TEXT_PX:
			misplaced.append("plate %d says \"%s\" at %d px" % [i, text, int(plates[i]["px"])])
		if not band.encloses(rect):
			misplaced.append("\"%s\" %s leaves the band" % [text, str(rect)])
		for other: Rect2 in pill_boxes + carried + label_boxes:
			if other.intersects(rect):
				misplaced.append("\"%s\" %s lies on %s" % [text, str(rect), str(other)])
		for j: int in range(i + 1, plates.size()):
			if (plates[j]["rect"] as Rect2).intersects(rect):
				misplaced.append("\"%s\" lies on \"%s\"" % [text, str(plates[j]["text"])])
	_check(misplaced.is_empty(), "%s: every number plate of the still picture stands free in the band %s" % [where, str(misplaced)])
	# A bead that carries a number lies over the ones that do not, and a plate
	# for beads of different types has no type's edge (the board's own rule).
	var number_seen: bool = false
	var covered: bool = false
	var small_types: Dictionary = {}
	for bead: Dictionary in view.still_beads():
		if bool(bead["digit"]):
			number_seen = true
		else:
			covered = covered or number_seen
			var line: Vector2i = bead["dir"] as Vector2i
			if not small_types.has(line):
				small_types[line] = {}
			(small_types[line] as Dictionary)[int(bead["type"])] = true
	_check(not covered, "%s: no still bead is drawn over one that carries a number" % where)
	var one_type: bool = small_types.values().any(func(kinds: Dictionary) -> bool: return kinds.size() == 1)
	for plate: Dictionary in view.still_numbers():
		_check(one_type or int(plate["type"]) < 0, "%s: the plate of a mixed line has no type's edge (type %d)" % [where, int(plate["type"])])


# The still picture on the lane this window gives (the narrow lane at
# 960x540 and 390x664): reduced motion on, the fades driven by hand.
func _check_still_here(where: String) -> void:
	await _set_setting(&"reduced_motion", &"reduced_motion", true)
	await _frames(2)
	var view: TitleStageView = _view()
	if view == null or not view.is_visible_in_tree():
		_check(false, "%s: the stage shows for the still picture" % where)
	else:
		_take_over(view)
		for i: int in int(ceil(3.0 / FRAME)):
			view.step(FRAME)
		_check(view.kind() == LookLevel.TITLE_STILL and view.settled(), "%s: the still picture stands (%s lane)" % [where, view.lane()])
		_check_still(view, "%s, still" % where)
		view.self_clocked = true
	await _set_setting(&"reduced_motion", &"reduced_motion", false)
	await _frames(2)


func _test_high_contrast() -> void:
	_section("high contrast: the still picture")
	var screen: Control = _screen()
	await _set_setting(&"high_contrast_mode", &"high_contrast_mode", true)
	await _frames(2)
	var view: TitleStageView = _view()
	_take_over(view)
	for i: int in int(ceil(2.0 / FRAME)):
		view.step(FRAME)
	_check(screen.call(&"stage_shown") and not screen.call(&"stage_running") and view.kind() == LookLevel.TITLE_STILL,
		"high contrast: the stage band shows the still picture")
	_check(view.settled() and view.spawner().count() == 0, "high contrast: nothing moves")
	_check_still(view, "high contrast")
	# The mock's high contrast ground is pure black: the title's ground
	# flattens to board.bg, not the menus' bg.base (#1a1a1a), and Main's
	# cover fade takes the same colour.
	var ground: ColorRect = screen.get_node_or_null("Ground") as ColorRect
	var black: Color = Color(0.0, 0.0, 0.0, 1.0)
	_check(ground != null and ground.color.is_equal_approx(black)
		and (ground.material as ShaderMaterial).get_shader_parameter(&"base_color").is_equal_approx(black),
		"high contrast: the title's ground is pure black (board.bg)")
	_check((screen.call(&"ground_color") as Color).is_equal_approx(black),
		"high contrast: the title gives Main's cover fade a black ground")
	var hc_ground: EntropyBackdrop = ground as EntropyBackdrop
	var hc_act: float = 0.0
	for p: int in 4:
		hc_act = maxf(hc_act, hc_ground.pill_act(_ground_key(p)))
	_check(not LookLevel.stage_operators(hc_ground.graphics_level()) and hc_act == 0.0 and not hc_ground.stage_shown(),
		"high contrast: no wash and no stage on the ground (act %.2f)" % hc_act)
	await _set_setting(&"high_contrast_mode", &"high_contrast_mode", false)
	await _frames(2)


func _test_labels_at(size: Vector2i, where: String) -> void:
	_section("labels at %s" % where)
	root.size = size
	await _frames(6)
	var screen: Control = _screen()
	var view: TitleStageView = _view()
	if screen == null or view == null:
		_check(false, "%s: the title is open" % where)
		return
	if not screen.call(&"stage_shown"):
		_check(false, "%s: the title shows a stage band for the labels pass (%s)" % [where, str(screen.get(&"fit_arrangement"))])
		return
	_check(view.size.x > 0.0 and view.size.y > 0.0 and view.is_visible_in_tree(), "%s: the stage shows on its band (%s)" % [where, str(view.size)])
	_check_static_layout(view, where)
	_check(view.find_children("*", "Label", true, false).is_empty(), "%s: no Label node in the stage" % where)
	await _check_still_here(where)


func _test_hebrew() -> void:
	_section("Hebrew: the band mirrors, its inside does not")
	var view: TitleStageView = _view()
	var screen: Control = _screen()
	var english: Dictionary = _inside(view)
	var visit_before: int = int(screen.get(&"stage_visit"))
	var column: Control = screen.find_child("Column", true, false) as Control
	_check(view.get_global_rect().position.x >= column.get_global_rect().end.x - 0.5, "English: the band is right of the column")
	_check_glass_clear(view, column.get_global_rect(), "English")
	_settings.call(&"set_language", "he")
	await _frames(6)
	screen = _screen()
	view = _view()
	column = screen.find_child("Column", true, false) as Control if screen != null else null
	if view == null or column == null:
		_check(false, "Hebrew: the title reopened with its stage")
	else:
		_check(view.get_global_rect().end.x <= column.get_global_rect().position.x + 0.5, "Hebrew: the band is left of the column")
		_check(view.is_layout_rtl() == false, "Hebrew: the stage stays left to right")
		_check(int(screen.get(&"stage_visit")) == visit_before, "a language change is not a new visit: the same takes (visit %d, was %d)" % [int(screen.get(&"stage_visit")), visit_before])
		var hebrew: Dictionary = _inside(view)
		_check(str(hebrew) == str(english), "Hebrew: pills, stream and labels placed as in English")
		_check_glass_clear(view, column.get_global_rect(), "Hebrew")
	_settings.call(&"set_language", I18n.ENGLISH)
	await _frames(6)
	I18n.clear_cache()


# THE GLASS stays clear of the menu column, and its faint grid fades in
# from the column's side (the past column faces the window's edge).
func _check_glass_clear(view: TitleStageView, column_rect: Rect2, where: String) -> void:
	var mesh: Dictionary = view.glass()
	var cell: float = view.cell()
	var origin: Vector2 = view.get_global_rect().position + Vector2(view.column_x(0) - 0.5 * cell, view.baseline() - 0.5 * cell)
	var inside: Array[String] = []
	var near_alpha: float = 0.0
	var far_alpha: float = 0.0
	var count: int = TitleStage.columns_of(view.lane())
	var column_left: bool = column_rect.get_center().x < view.get_global_rect().get_center().x
	for glass_cell: Dictionary in mesh["cells"]:
		var column: int = glass_cell["column"]
		var row: int = glass_cell["row"]
		var rect: Rect2 = Rect2(origin + Vector2(float(column), float(row)) * cell, Vector2(cell, cell))
		if rect.grow(-0.5).intersects(column_rect) and inside.size() < 5:
			inside.append("%d,%d" % [column, row])
		if row == 1:
			if column == (0 if column_left else count - 1):
				near_alpha = glass_cell["alpha"]
			elif column == (count - 1 if column_left else 0):
				far_alpha = glass_cell["alpha"]
	_check(inside.is_empty(), "%s: no glass cell lies on the menu column %s" % [where, str(inside)])
	if view.lane() == TitleStage.LANE_WIDE and not ThemePalette.high_contrast():
		_check(near_alpha < far_alpha, "%s: the grid fades in from the menu column's side (%.2f there, %.2f at the far end)" % [where, near_alpha, far_alpha])


# Where the inside of the band is, relative to the band.
func _inside(view: TitleStageView) -> Dictionary:
	var pills: Array[String] = []
	for pill: OperatorView in view.pills():
		pills.append("%d@%s" % [pill.op_type, str(pill.position)])
	var labels: Array[String] = []
	for label: Dictionary in view.labels():
		labels.append("%s@%s" % [label["text"], str(label["rect"])])
	return {"pills": pills, "stream": str(view.stream_ends()), "labels": labels, "baseline": view.baseline()}


func _test_source_scan() -> void:
	_section("the view touches nothing outside itself")
	var text: String = FileAccess.get_file_as_string(VIEW_SCRIPT)
	var code: PackedStringArray = PackedStringArray()
	for line: String in text.split("\n"):
		if not line.strip_edges().begins_with("#"):
			code.append(line)
	var joined: String = "\n".join(code)
	var named: Array[String] = []
	for word: String in BANNED:
		if joined.contains(word):
			named.append(word)
	_check(not text.is_empty() and named.is_empty(), "title_stage_view.gd names none of %s %s" % [str(BANNED), str(named)])


# THE ENDS: an Emitter beside an Observer at each end of the lane, on the
# baseline, with the count plate and the Observer's count.
func _check_ends(view: TitleStageView, where: String) -> void:
	var lane: StringName = view.lane()
	var ends: Array[Dictionary] = view.ends()
	var wanted: Array[int] = [
		TitleStage.emitter_column(lane, TitleStage.RIGHT), TitleStage.emitter_column(lane, TitleStage.LEFT),
		TitleStage.observer_column(lane, TitleStage.RIGHT), TitleStage.observer_column(lane, TitleStage.LEFT),
	]
	var bad: Array[String] = []
	for i: int in ends.size():
		var end: Dictionary = ends[i]
		var rect: Rect2 = end["rect"]
		var node: Control = end["node"]
		var kind: int = GameTypes.CellKind.SOURCE if i < 2 else GameTypes.CellKind.COLLECTOR
		if int(end["column"]) != wanted[i] or absf(rect.get_center().x - view.column_x(wanted[i])) > 0.5 \
				or absf(rect.get_center().y - view.baseline()) > 0.5 or not is_equal_approx(rect.size.x, view.cell()) \
				or int(node.get(&"kind")) != kind or node.focus_mode != Control.FOCUS_NONE or not bool(node.get(&"glass_by_grid")):
			bad.append("%d: %s" % [i, str(end)])
		if i < 2 and int(end["count"]) < 1:
			bad.append("%d: no count plate" % i)
		if i >= 2 and (int(end["need"]) < 1 or int(end["delivered"]) > int(end["need"])):
			bad.append("%d: count %d/%d" % [i, int(end["delivered"]), int(end["need"])])
	_check(ends.size() == 4 and bad.is_empty(), "%s: an Emitter with its count plate beside an Observer with its count at each end %s" % [where, str(bad)])
	_check(ends[0]["facing"] == GameTypes.DIR_RIGHT and ends[1]["facing"] == GameTypes.DIR_LEFT,
		"%s: each Emitter faces into the row" % where)


# THE GLASS: every cell of the row at full alpha; a faint grid off the row
# that fades out (none in high contrast); one triangle list.
func _check_glass(view: TitleStageView, where: String) -> void:
	var mesh: Dictionary = view.glass()
	var count: int = TitleStage.columns_of(view.lane())
	var row: Dictionary[int, float] = {}
	var off_row: int = 0
	var faded: bool = true
	for cell: Dictionary in mesh["cells"]:
		var alpha: float = cell["alpha"]
		if int(cell["row"]) == 0:
			row[int(cell["column"])] = alpha
		else:
			off_row += 1
			faded = faded and alpha < TitleStageView.GRID_ALPHA + 0.001
	var whole: bool = true
	for column: int in count:
		whole = whole and is_equal_approx(row.get(column, 0.0), 1.0)
	_check(whole, "%s: the row is %d glass cells" % [where, count])
	_check((mesh["points"] as PackedVector2Array).size() == (mesh["colors"] as PackedColorArray).size()
		and (mesh["points"] as PackedVector2Array).size() % 3 == 0, "%s: the glass is one triangle list" % where)
	if ThemePalette.high_contrast():
		_check(off_row == 0, "%s: high contrast: the row alone" % where)
	else:
		_check(off_row > 0 and faded, "%s: a faint grid fades out off the row (%d cells)" % [where, off_row])
