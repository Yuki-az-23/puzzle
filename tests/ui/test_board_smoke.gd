extends SceneTree
## Headless smoke test of the game screen (src/main/game_board.tscn).
##
##   godot --headless --path . --script res://tests/ui/test_board_smoke.gd
##
## Part 1, for every level file that exists: instantiate the board, add it to
## the root, wait a few frames (the first visit opens the level's tutorial,
## spec 15.40, and no cue under it; it is closed), then per turn apply the
## stored solution with
## play_solution_step(), start the pulse and skip the replay. The session must
## advance every turn and end in a win; level_finished and the navigation to
## &"level_complete" must fire.
## Part 2, on the first level that exists: an animated replay, reduced motion,
## mouse / touch / keyboard input pushed through the viewport (arrow keys and
## W A S D, the default game keys, and keys rebound by the player, spec 15.9),
## rejected placements, the debug API, resume after Settings, a level that
## does not exist, and forced overload / stasis.
## CURSOR SPEECH (src/ui/cursor_speech.gd), on the first level, with the
## board's processing stopped and its _process() driven by hand: with the
## web forced (CursorSpeech.web_override = 1) an arrow move after a quiet
## speaks the new cell's accessibility_name at once; three quick moves say
## nothing until the cursor settles, then the last cell once; a line the
## game announces meanwhile takes the waiting line's place; off the web
## (web_override = 0) an arrow move says no cell name (Godot reads it).
## `-- --cursor` runs this pass alone.
## Part 3, the animated tutorial (spec 15.10): every level's tutorial opens
## at the start, steps to the end and closes, with normal and with reduced
## motion; then on the first level that has one: the animation settling,
## keys (arrows, W A S D, rebound keys, Confirm, Escape), pointer and touch,
## Skip, reopening with the Tutorial button, no tutorial on restart or resume,
## screen-reader announcements, and font scale 2.0 + high contrast.
## What operators show on the tutorial stage (spec 15.33, plan T9): the
## first tutorial step whose demo merges, played to its end in real frames:
## the Kin's own light plays (and no kind outside EFFECT_KINDS), a bead's
## look changes, the sign is drawn over the bead in the glass, and nothing
## is left on the settled picture; in high contrast the bead still changes
## and no operator light is added.
## RETRY (first world, Task 5.4; `-- --retry` runs these passes alone): on
## level 1 (stars by pieces) the Kin facing down misses; the try is counted
## and reported as incomplete, the end banner shows, then no result screen:
## the board plans on a new session with the Kin kept, the miss line "0 of
## 2: 2 short. Change the board, then tap the Observer." (calm) on the
## status line and the Observer's cell, the wave clock and its rows started
## again, the new log "restart", "place", "plan"; a changed board's win goes
## to the result screen; the end's tint and plate fall over
## StageLight.FALL_SECONDS, never cut. An Observer tap, the Pulse button or
## the Pulse key on an empty board fires nothing and says "Place a Kin
## first." (no try, no error, no refused edge, nothing logged). Two misses
## turn the follow-me demo on (level 1 with a star). A miss survives a
## language change to Dutch and back (reload_params() by hand) and Settings
## during its banner (the resume state's "miss"). Level 1's first visit
## (its progress taken out of the scratch save, then put back): an empty
## Observer tap during the demo fires nothing and leaves it playing, and a
## miss line stays past FOLLOW_GUIDE_BACK_SEC.
## Part 4: the board inside Main (navigation, Escape).
## The grid's glass (light-perf fix): every cell's ground and glass is one
## GridGlass mesh the GridContainer draws, rebuilt for high contrast.
## Action log (spec 15.28): every board action, each through the input path
## a player uses, is one event of the board's ActionLog (kind, wave, input
## kind, its own keys); the log survives Settings (and a log that cannot be
## read gives a new one), ends in level_finished's summary with the context,
## and a level left for the menu after a player action emits level_left once.
## Mistake markers (spec 15.11): the board started with the "mistakes" of a
## failed attempt marks the cells of the turn being planned, the HUD toggle
## hides them, a marked cell's description and the cursor announcement carry
## the note, they survive Restart and Settings, and vanish with another
## level; the result navigation carries the attempt's analysis.
## Synth Console look (level 1): no frame round the grid, the
## chamfered Pulse button that keeps its box after a restyle, the collector
## meter's segment count.
## Dark Stage Observers (level 1): after a delivering turn the Observer's
## observer_light() rises over several steps, never faster than
## 1 / LIGHT_EASE_MIN per second.
## Waiting Observers (spec 15.29): on the first level with two Observers and
## three waves where a pulse with nothing placed leaves an Observer unfed
## although its type came, the level's Observers are made to wait (the flag
## set on the loaded level, as no shipped level opts in yet). After the
## replay, not before, its cell and its HUD row hold one mark, the row's
## accessible description says how long it waited, the wave's announcement
## carries the neutral wave-end line and the care line, and on the real cell
## a rise in need eases the ring down, never in one frame.
## The stage and its floor reflection (look port T3, level 1): no
## BoardReflection node; the board's layers in their order, EntropyBackdrop
## first and FilmLayer just under the Overlay; the stage's pill-only floor
## reflection (u_reflect) wanted exactly when StageLight.reflection_shown()
## allows it at 1280x720 and 1280x960 (where it must show) at Full, and
## never at Light, in high contrast, under reduced motion or upright at
## 390x664; a high-contrast toggle eases the film and the stage's flat
## ground over 0.8 s (sampled with step(), never faster than LIGHT_EASE_MIN).
## A lit Echo removed after its wave fades out of the stage (a ghost in
## EntropyBackdrop) over at least 0.8 s, its stage light never cut.
## One baseline (spec 15.33, plan T6b): levels 57 and 61 (stacks of 12) and
## level 44 (two axes in a cell) replayed to their end, and in every stepped
## frame every particle's offset from its cell centre is on its travel axis,
## its bead is inside its cell, it slides to its cell centre plus that
## offset, each line of a cell has one lead (rings), one last bead
## (droplets) and the lead is the last one drawn; a string of five or more
## equal particles writes one number; the effects stay above the particles.
## What operators show on the bead (spec 15.33, plan T8a): levels 44, 55 and
## 44 replayed frame by frame at speed 1. Every wave takes exactly the
## frames it took before the beads changed (BEAD_FRAMES). In every frame
## each particle's density is the log's real one (walked from the
## TurnResult) and describe() tells it, whatever digit is drawn; a merged
## bead's digit is never above the real one and is the real one from
## COUNT_STEPS after the landing; a split's outputs are back on the line
## from PLACE_STEPS on, after a fan that was seen; while a bead in the
## glass is on its operator's cell and its digit has gone, the layer's
## "Signs" child (above the particles, under the effects) draws that
## operator's sign, and never a sign where no operator is. A skip leaves no sign and no look. Under
## reduced motion no look and no sign at all; in high contrast the looks and
## signs are there and the frame counts are the same.
## Board visuals and accessibility: on every level, every focusable grid cell
## has a name and a non-empty description at the start and after every turn
## (spec 14.1); a perfect last wave of a win starts the crystal flood (spec
## 4), a skipped perfect wave leaves none on the next plan (its timing in a
## replay: test_board_look_smoke.gd); winning
## level 64 crystallizes the grid before the result (spec 6). Then the
## keyboard cursor ring is 3 px, 4 px in high contrast (style spec 5.2), and
## the finale and the perfect flood are static and lightless under reduced
## motion and without glow in high contrast, and restyle when those settings
## (or a colour-blind mode) change mid-flood. The operators' light and what
## is left behind (spec 15.33, plan T8b): levels 35 and 58 replayed frame by
## frame at speed 1. Every operator light on screen (EFFECT_GATHER, _SHED,
## _ECHO, _SPLIT) belongs to an entry of the board's effect plan, is of that
## operator's kind and sits on its cell; it started before its landing and
## is at its peak on it (but for the first arrivals of a pulse, which come
## sooner than a light may rise); its shape's progress is the replay's
## (nothing of the outcome before the landing); it never rises faster than
## LIGHT_EASE_MIN. What a Tide leaves behind (ghosts and skins) is at most
## REMAINS_MAX, never brighter than a bead in the glass, never started
## over, within half a cell of its operator, and carries that operator for
## the sign; lights and remains are under the particles, and no particle is
## ever hidden (the old crystal hid a split's outputs). Nothing of it in
## high contrast or
## under reduced motion. A source cell and a collector cell with particles on
## them keep their role in their description.
## Dark Stage operators (glass pills): during the animated replay an
## operator that acts lights up and one that only lets particles pass does
## not; draw_operator() draws with no engine error at 24, 16 and 10 px for
## every type and facing, unlit and lit, selected or not, also in high
## contrast; a placed operator fades in (appear()) without growing.
## Dark Stage lights, driven frame by frame at 1/60 s (_step_lights()), at
## 1280x1280 at Full and at the Light level, and again upright at 390x664
## (where the reflection never shows): the first stored-solution Echo [*]
## that acts lights from its operate event on and shows its aura (at Full
## its own shader quad turned with the pill, at Light the texture aura; look
## port T4), and an operator that only lets particles
## pass stays dark; a high-contrast or reduced-motion flip mid-replay hides
## every aura and halo and the reflection on the next frame with the
## light levels unchanged (high contrast also drops the stage; reduced
## motion keeps the still stage without grain, spec 11); after a rewind no
## light rises and every lit one only falls to 0; on level 64 at the
## fastest cascade speed the visible light quads (_visible_light_quads())
## never exceed operators + (1 + rings per particle) x particles + 12 + 6
## (spec 15.33: a particle's light is its halo and its rings, LookLevel.
## rings_per_particle() at most; an Excited bead's droplets are not light;
## the 6 are the live meetings), only a lead has rings, and rings showed.
## Meetings (spec 15.33 "a look, never a rule", plan T10; _test_meetings()):
## levels 54, 58 and 64 played to their end at Full show meetings (level
## 38's are its Prism pairs, which leave one cell together), never more
## alive than ParticleMeetings.cap_for(), a particle in one at a time, only
## between two types, the light never faster than LIGHT_EASE_MIN, rings lean
## only at Full (at Light a meeting is the halo tint), none in high contrast
## or under reduced motion; level 58 played with ReplayLooks.meetings_enabled
## off shows none and ends with the same score, stars, attempt record and
## action log (its events without their times); dropped_effects() holds spawn glints only.
##
## Follow me (spec 15.30 as amended 2026-12-11, 15.40; GameBoard FOLLOW ME;
## _test_follow_me(), alone with `-- --follow`): the demo the board plays on
## levels 1-28 after a try that was not won (the pass uses the teaching
## levels 1, 14, 19 and 24, the 25-level 1-4), driven with the board's own
## _process(delta) after set_process(false), never with real waits. A
## level with a finished try that was won shows no demo. With one fail on level 14 (the
## tutorials marked seen): the cue stays on the status
## line, the demo starts once the game has announced nothing for
## GameBoard.FOLLOW_QUIET_SEC (the entry line, the cue and the countdown's
## line are heard first; _follow_start() runs that time), the board's
## follow_hold() holds the clock until it ends (level 14 is the countdown
## step, so on its wave 1 the WavePacer reports the guide hold, asked
## first, and HOLD_FOLLOW on wave 2), two still marks stay, one announcement names
## every step, the cells carry their notes, and nothing is a hint or a log
## event. Repeating the moves gives the ready line, "Now Pulse, or tap the
## Observer." (status, announcement, the HUD's lifted halo and the same halo
## on the Observers; no cursor ring on a touch phone with no key yet) with
## hints_used 0 and no new ActionLog kind. Wave
## 2's demo waits for the wave banner and plays the move. A restart plays
## wave 1's demo again; a frame that took 30 s moves it on by
## FOLLOW_MAX_FRAME_SEC only; a press in the middle of it still places and
## ends it. A pulse takes the cells' notes away with the marks. A wave fired
## off the stored line leaves the next wave quiet, and a rewind brings the
## demo back, after the rewind's own line. play_solution_step() reaches ready. A
## resumed board shows the marks with no replay and no announcement. A
## visible hint hides the marks and notes. With two fails the tutorial
## opens first and the demo starts when it closes, after its closing line.
## Behind the HUD's language popup a due demo does not start and a playing
## one stands still. Under reduced motion the
## clock is never held and the marks show at once; in high contrast the
## marks are the outline form and are drawn with no engine error. A level
## with a star, and level 29, show nothing; levels 19 and 24 play their own
## first steps. Level 1 with a fail keeps its glow and the ready line as
## before; it has no countdown, so no guide hold (first world Part A). The
## first-visit pass follows levels 1, 11, 13, 14, 29 and 35 on a fresh save
## to a win; the first stretch (Task 6.4, level 3) opens on the board with
## its cue and no tutorial or demo, a miss shows none, the second miss of the
## visit plays the demo once, the Tutorial pill still opens the tutorial,
## and the next fresh start after two finished misses opens the tutorial
## once with the demo after it (after one, the cue alone). It runs last,
## because it resets the scratch save's progress.
##
## Nothing here depends on the layout of a particular level: cells are picked
## from the session (free cells, the first source, the first collector). The
## follow-me pass is the exception: it pins the cells and sentences of levels
## 1, 14, 19 and 24, which are what it is about.
##
## A check also fails when the engine logs an error (script errors included).
## Exit code = number of failed checks (max 100). Progress is written to a
## scratch save file, never to the player's user://save.cfg. SettingsManager
## is pointed at a scratch settings file as well, so the run starts from the
## default keys and the rebinding test saves nothing of the player's; the
## accessibility settings are changed in memory only.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const BoardMarks := preload("res://src/ui/board_marks.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Finger := preload("res://tests/ui/finger.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const CalmShadeBox := preload("res://src/ui/calm_shade_box.gd")
const Hud := preload("res://src/ui/hud.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const Particle := preload("res://src/particles/particle.gd")
const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")
const FilmLayer := preload("res://src/ui/look/film_layer.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const ActionLog := preload("res://src/systems/action_log.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const WavePacer := preload("res://src/main/wave_pacer.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const ReplayLightPlan := preload("res://src/systems/replay_light_plan.gd")
const GridGlass := preload("res://src/grid/grid_glass.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const StackLine := preload("res://src/particles/stack_line.gd")
const OperatorEffectPlan := preload("res://src/systems/operator_effect_plan.gd")
const ReplayLooks := preload("res://src/particles/replay_looks.gd")
const ParticleMeetings := preload("res://src/ui/look/particle_meetings.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const PlanLines := preload("res://src/systems/plan_lines.gd")
const GameBoardScript := preload("res://src/main/game_board.gd")
const CursorSpeech := preload("res://src/ui/cursor_speech.gd")
const TutorialPolicyScript := preload("res://src/systems/tutorial_policy.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const FollowMarks := preload("res://src/ui/follow_marks.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_board_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_board_smoke_settings.cfg"
const NO_CELL: Vector2i = Vector2i(-1, -1)
const TYPE_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4]
## One frame of the Dark Stage light checks (_step_lights()).
const LIGHT_DT: float = 1.0 / 60.0
## Frames (at LIGHT_DT, cascade speed 1) each wave's replay of the stored
## solution took BEFORE the beads showed what operators do (recorded
## 2026-11-27 on commit 3de09ee): the looks must not make a replay one frame
## longer or shorter. A level whose solution or steps change needs new counts.
## Level 44 (level 10, then 28, then 35 before the first world's renumbering,
## Task 6.1) was rebuilt (spec 15.38): its stored solution takes 9 cascade
## steps a wave (verify_levels.gd -- --trace 44), 9 x 0.35 s x 60 = 189.
## Levels 55 and 60 were levels 18 and 21 (25 levels), then 39 and 44 (48
## levels), then 46 and 51 (55 levels).
const BEAD_FRAMES: Dictionary[int, Array] = {
	44: [189, 189, 189],
	55: [231, 231, 168],
	60: [273, 273, 273],
}
## Every effect the particle layer plays (the light budget counts them all).
const EFFECT_KINDS: Array[StringName] = [
	ParticleSpawner.EFFECT_RING, ParticleSpawner.EFFECT_COLLECT,
	ParticleSpawner.EFFECT_LOST, ParticleSpawner.EFFECT_SPAWN, ParticleSpawner.EFFECT_FLASH,
	ParticleSpawner.EFFECT_TEXT,
	ParticleSpawner.EFFECT_GATHER, ParticleSpawner.EFFECT_SHED, ParticleSpawner.EFFECT_ECHO, ParticleSpawner.EFFECT_SPLIT,
]
## The operators' own lights (spec 15.33), one kind per operator.
const OPERATOR_EFFECTS: Array[StringName] = [
	ParticleSpawner.EFFECT_GATHER, ParticleSpawner.EFFECT_SHED, ParticleSpawner.EFFECT_ECHO, ParticleSpawner.EFFECT_SPLIT,
]


## Counts engine errors (not warnings) logged while the test runs.
class ErrorCatcher:
	extends Logger
	var count: int = 0
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		# Noise from the editor-bridge addons' autoloads, not from the game.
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
var _bindings: KeyBindings = null
var _real_settings_path: String = ""
## The level the detailed tests run on (the first one that exists).
var _detail: int = 0

var _cascade_events: int = 0
var _turns_finished: int = 0
var _levels_finished: int = 0
var _last_summary: Dictionary = {}
## GameEvents.level_left (spec 15.28): how often, and its last summary.
var _levels_left: int = 0
var _last_left: Dictionary = {}
var _pulses: int = 0
var _rejected: int = 0
var _placed: int = 0
var _rotated: int = 0
var _removed: int = 0
var _announcements: int = 0
var _navigations: Array[Dictionary] = []
var _last_announcement: String = ""
## Every announcement since the run began (the waiting pass reads a wave's).
var _announced: PackedStringArray = PackedStringArray()
## Perfect waves seen while playing every level with skipped replays (phone
## audit 2026-12-22, F7): one between two waves leaves the grid dark, for the
## next plan is open; the last wave of a win starts its light.
var _perfect_between: int = 0
var _perfect_between_dark: int = 0
var _perfect_ends: int = 0
var _perfect_ends_lit: int = 0
## Frames stepped by _step_lights() in the upright form with the reflection shown.
var _upright_reflections: int = 0
## The follow-me pass reached its last line (a script error ends a pass
## without a failed check).
var _follow_done: bool = false


func _initialize() -> void:
	# This test taps faster than a person can.
	TapGuard.off = true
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


## Fails once for every batch of new engine errors.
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


func _run() -> void:
	print("")
	print("=== game board smoke test ===")
	_events = root.get_node_or_null("GameEvents")
	_saves = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_settings = root.get_node_or_null("SettingsManager")
	_check(_events != null and _saves != null and _levels != null and _settings != null, "autoloads are in the tree")
	if _events == null or _saves == null or _levels == null or _settings == null:
		_finish()
		return

	# Never touch the player's progress.
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_saves.call("reset_progress")
	# Nor the settings: default keys for the run, saves go to a scratch file.
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_bindings = _settings.get("key_bindings") as KeyBindings
	_check(_bindings != null and _bindings.is_all_default(), "the run starts from the default keys")

	_events.connect("cascade_event", func(_event: Dictionary) -> void: _cascade_events += 1)
	_events.connect("turn_finished", func(_result: RefCounted) -> void: _turns_finished += 1)
	_events.connect("level_finished", func(summary: Dictionary) -> void:
		_levels_finished += 1
		_last_summary = summary)
	if _events.has_signal("level_left"):
		_events.connect("level_left", func(summary: Dictionary) -> void:
			_levels_left += 1
			_last_left = summary)
	_events.connect("pulse_started", func(_turn: int) -> void: _pulses += 1)
	_events.connect("placement_rejected", func(_pos: Vector2i) -> void: _rejected += 1)
	_events.connect("operator_placed", func(_type: int, _pos: Vector2i) -> void: _placed += 1)
	_events.connect("operator_rotated", func(_pos: Vector2i) -> void: _rotated += 1)
	_events.connect("operator_removed", func(_pos: Vector2i) -> void: _removed += 1)
	_events.connect("announce", func(text: String) -> void:
		_announcements += 1
		_last_announcement = text
		_announced.append(text))
	_events.connect("navigate", func(screen: StringName, params: Dictionary) -> void:
		_navigations.append({"screen": screen, "params": params}))

	# -- --cursor: what the board says of the cursor (its passes) alone, on
	# level 1 with its tutorial seen and a star (no follow-me demo), as in the
	# full run.
	if OS.get_cmdline_user_args().has("--cursor"):
		_saves.call("mark_all_tutorials_seen")
		_saves.call("record_result", 1, 0, 3)
		_detail = 1
		await _test_cursor_speech()
		await _test_cursor_place()
		await _test_cursor_resumed()
		_finish()
		return

	# -- --pass NAME[,NAME...]: the passes whose names hold one of these texts,
	# alone, on level 1 with its tutorial seen and a star. (A few checks lean on
	# the passes before theirs and only hold in the whole run.)
	var named: int = OS.get_cmdline_user_args().find("--pass")
	if named >= 0 and named + 1 < OS.get_cmdline_user_args().size():
		_saves.call("mark_all_tutorials_seen")
		_saves.call("record_result", 1, 0, 3)
		_detail = 1
		await _test_named(OS.get_cmdline_user_args()[named + 1].split(",", false))
		_finish()
		return

	# -- --tap: the tap-cycle passes alone.
	if OS.get_cmdline_user_args().has("--tap"):
		await _test_tap_cycle_passes()
		_finish()
		return

	# -- --finger: what fingers do on the board, alone.
	if OS.get_cmdline_user_args().has("--finger"):
		await _test_no_button_on_the_board()
		await _test_touch_taken_away()
		await _test_wing_drag()
		_finish()
		return
	# -- --retry: the miss passes alone (RETRY), on a save where level 1 has
	# a star and its tutorial was seen, as in the full run.
	if OS.get_cmdline_user_args().has("--retry"):
		_saves.call("mark_all_tutorials_seen")
		_saves.call("record_result", 1, 0, 3)
		await _test_retry_passes()
		_finish()
		return

	# -- --follow: the follow-me pass alone, or the parts of it named after it
	# (FOLLOW_PARTS).
	if OS.get_cmdline_user_args().has("--follow"):
		await _test_follow()
		_check(_follow_done, "the follow-me pass ran to its end")
		_finish()
		return

	# -- --play: every level, then the passes on the first one, alone.
	# -- --rest: what comes after them, without the follow-me pass.
	var play_alone: bool = OS.get_cmdline_user_args().has("--play")
	var rest_alone: bool = OS.get_cmdline_user_args().has("--rest")
	_saves.call("reset_tutorials")
	var played: int = 0
	var count: int = _levels.call("get_level_count")
	for n: int in range(1, count + 1):
		if _levels.call("has_level", n):
			if _detail == 0:
				_detail = n
			if rest_alone:
				break
			await _play_level(n)
			played += 1
	if not rest_alone:
		await _test_played(played, count)
	if not play_alone:
		await _test_screens()
	if not play_alone and not rest_alone:
		# Last: it resets the scratch save's progress (stars and fails).
		await _test_follow()
		_check(_follow_done, "the follow-me pass ran to its end")
	_check(_announcements > 0, "screen-reader announcements were requested (%d)" % _announcements)
	_finish()


## The passes (`_test_...` with nothing to give them) whose names hold one of
## `texts`, in the order they are written in.
func _test_named(texts: PackedStringArray) -> void:
	var ran: int = 0
	for method: Dictionary in (get_script() as GDScript).get_script_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("_test_") or method_name == "_test_named" or not (method["args"] as Array).is_empty():
			continue
		for text: String in texts:
			if method_name.contains(text):
				ran += 1
				await call(method_name)
				break
	_check(ran > 0, "a pass was named (%d ran)" % ran)


## What follows from every level played, and the passes on the first one.
func _test_played(played: int, count: int) -> void:
	_check(played >= 1, "at least one level file exists (%d played)" % played)
	_check(_perfect_ends > 0 and _perfect_ends_lit == _perfect_ends, "every perfect last wave of a win lights the grid (%d of %d)" % [_perfect_ends_lit, _perfect_ends])
	_check(_perfect_between > 0 and _perfect_between_dark == _perfect_between, "a skipped perfect wave leaves no light on the next plan (%d of %d)" % [_perfect_between_dark, _perfect_between])
	await _test_visual_hints(count)

	if _detail > 0:
		await _test_animated_replay()
		await _test_no_points_on_pieces_level()
		await _test_retry_passes()
		await _test_reduced_motion()
		await _test_pointer_input()
		await _test_keyboard_input()
		await _test_cursor_speech()
		await _test_cursor_place()
		await _test_cursor_resumed()
		await _test_silent_keys()
		await _test_keys_stay_put()
		await _test_restart_key()
		await _test_nudge_is_true()
		await _test_spoken_goal()
		await _test_spoken_pulse()
		await _test_rebound_keys()
		await _test_debug_api()
		# Level 1 ends with its one wave: what these three say of a board
		# that goes on is asked on a level with two.
		var first: int = _detail
		_detail = RESUME_LEVEL
		await _test_animated_replay()
		await _test_keyboard_input()
		await _test_debug_api()
		_detail = first
		await _test_resume()
		await _test_mistake_markers()
		await _test_cursor_ring()
		await _test_observer_tap()
		await _test_observer_light()
		await _test_waiting_marks()
		await _test_floor_reflection()
		await _test_first_win_repeat()
		await _test_no_celebration_on_a_miss()
		await _test_action_log()
		await _test_action_log_leaving()


## The passes that load the level they need themselves.
func _test_screens() -> void:
	await _test_grid_glass()
	await _test_operator_pills()
	await _test_board_ready_two_observers()
	await _test_spoken_forecast()
	await _test_hint_note_waves()
	await _test_cells_in_replay()
	await _test_empty_board_observer()
	await _test_board_ready_second_layout()
	await _test_crystal_accessibility()
	await _test_operator_lights()
	await _test_stage_lights()
	await _test_wave_in_sync()
	await _test_wave_readout_speaks_next_wave()
	await _test_stack_lines()
	await _test_bead_changes()
	await _test_meetings()
	if _detail > 0:
		await _test_particle_cell_descriptions()
	await _test_missing_level()
	await _test_failed_outcomes()
	await _test_lost_particle_is_not_red()
	await _test_skip_is_quiet()
	await _test_cap_loss_is_shown()
	await _test_start_policy()
	await _test_timer_off_texts()
	await _test_guided_start()
	await _test_tap_cycle_passes()
	await _test_show_all_controls()
	await _test_no_button_on_the_board()
	await _test_touch_taken_away()
	await _test_tutorial_pill()
	await _test_upright_line()
	await _test_quiet_pulse()
	await _test_cross_over_cursor()
	await _test_wing_drag()
	await _test_tutorials()
	if _detail > 0:
		await _test_inside_main()


func _finish() -> void:
	if _saves != null:
		_saves.call("reset_progress")
		_saves.call("flush")
	var absolute: String = ProjectSettings.globalize_path(SCRATCH_SAVE)
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(absolute)
	if _settings != null and not _real_settings_path.is_empty():
		# Pending writes go to the scratch file; then the player's file is read again.
		_settings.call("flush")
		_settings.set("settings_path", _real_settings_path)
		_settings.call("load_from_disk")
		if FileAccess.file_exists(SCRATCH_SETTINGS):
			DirAccess.remove_absolute(SCRATCH_SETTINGS)
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 100))


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

func _make_board(params: Dictionary) -> Control:
	var packed: PackedScene = load(BOARD_SCENE) as PackedScene
	if packed == null:
		return null
	var board: Control = packed.instantiate() as Control
	if board.has_method("setup"):
		board.call("setup", params)
	root.add_child(board)
	return board


func _free_board(board: Control) -> void:
	if board != null and is_instance_valid(board):
		board.queue_free()
	await _frames(2)


func _session_of(board: Control) -> GameSession:
	var value: Variant = board.get("session")
	return value as GameSession


## The first operator type with stock on this level (-1 when there is none).
func _stocked_type(session: GameSession) -> int:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if session.stock_remaining(op_type) > 0:
			return op_type
	return -1


## The first operator type this level does not provide (-1 when it has all).
func _missing_type(session: GameSession) -> int:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if session.grid.stock_total(op_type) <= 0:
			return op_type
	return -1


## Up to `count` cells an operator can be placed on, in row-major order.
func _free_cells(session: GameSession, count: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			var pos: Vector2i = Vector2i(x, y)
			if session.grid.is_free(pos):
				cells.append(pos)
				if cells.size() >= count:
					return cells
	return cells


func _grid_cell(board: Control, pos: Vector2i) -> Control:
	var session: GameSession = _session_of(board)
	return _layer(board, "GridContainer").get_child(pos.y * session.grid.size.x + pos.x) as Control


func _layout_of(session: GameSession) -> Array:
	var layout: Array = []
	for op: OperatorBase in session.operators_placed():
		layout.append([op.type, op.pos, op.dir])
	return layout


func _wait_for_replay(board: Control, seconds: float) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while board.call("is_replaying") and Time.get_ticks_msec() < deadline:
		await process_frame
	return not board.call("is_replaying")


func _navigations_to(screen: StringName) -> int:
	var count: int = 0
	for entry: Dictionary in _navigations:
		var entry_screen: StringName = entry["screen"]
		if entry_screen == screen:
			count += 1
	return count


func _cell_center(board: Control, pos: Vector2i) -> Vector2:
	var rect: Rect2 = board.call("get_cell_rect", pos)
	return rect.get_center()


func _mouse(button: MouseButton, pressed: bool, at: Vector2) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = at
	event.global_position = at
	if pressed:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	root.push_input(event, true)


func _mouse_move(at: Vector2, held: bool) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	if held:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_mouse(button, true, at)
	_mouse(button, false, at)


func _touch(pressed: bool, at: Vector2, index: int = 0) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = at
	root.push_input(event, true)


## What a tap on a tile does, and a click on the page's element of it: the
## toggle turns, and the board decides what is in hand.
func _press_tile(tray: Control, type: int) -> void:
	var tile: Button = (tray.get("_buttons") as Array)[type]
	tile.button_pressed = not tile.button_pressed


## Since the simpler start a level with one stocked type starts with it
## armed (GameBoard._arm_silently(), at the load and every new wave). The
## passes that test arming from nothing clear it first, as silently as it
## came: no Escape, so no action log event and no status line.
func _unarm(board: Control) -> void:
	board.set("_armed", -1)
	board.call("_refresh_selection")


## arm_operator() toggles, so only call it when the type is not armed yet.
func _arm(board: Control, op_type: int) -> void:
	if board.call("get_armed_operator") != op_type:
		board.call("arm_operator", op_type)


func _key(keycode: Key, shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event, true)


func _set_setting(property: String, key: StringName, value: Variant) -> void:
	# Set directly (not through set_*), so nothing is saved to the settings file.
	_settings.set(property, value)
	_settings.emit_signal("setting_changed", key, value)


# ----------------------------------------------------------------------------
# Visual hints (spec 15.17)
# ----------------------------------------------------------------------------

## On every level, turn 1, empty board: Hint marks the board (no text panel),
## each press is one tier more specific up to EXACT, which takes the cursor
## to the hinted cell, whose description carries the hint; one more press
## hides it and is not counted; the countdown is held while it shows, it
## costs nothing, and Escape hides it. Then, on the first level: an edit
## recomputes it, reduced motion keeps the lit stream still, and with large
## text the help sentence still says the hint.
## (test_hint_smoke.gd has the words, the pips and the marks.)
func _test_visual_hints(count: int) -> void:
	print("")
	print("--- visual hints on every level (turn 1, empty board) ---")
	var shown: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for n: int in range(1, count + 1):
		if not _levels.call("has_level", n):
			continue
		var board: Control = _make_board({"level_number": n})
		await _frames(2)
		board.call("close_dialog")
		await _frames(1)
		var session: GameSession = _session_of(board)
		var overlay: Control = board.call("get_hint_overlay") as Control
		var pacer: Node = board.get_node("WavePacer")
		var tiers: Array[int] = []
		_key(KEY_H)
		await _frames(1)
		tiers.append(int(board.call("get_hint")["tier"]))
		var first_ok: bool = (tiers[0] == 1 or tiers[0] == 2) and bool(overlay.call("is_showing")) and bool(board.call("is_hint_visible")) and not bool(board.call("is_dialog_open"))
		if not first_ok:
			problems.append("level %d: first press shows tier %d, overlay %s, dialog %s" % [n, tiers[0], overlay.call("is_showing"), board.call("is_dialog_open")])
		if pacer.call("hold_reason") != &"hint":
			problems.append("level %d: the countdown is not held by the hint (%s)" % [n, pacer.call("hold_reason")])
		var guard: int = 0
		while tiers[tiers.size() - 1] < 3 and guard < 4:
			guard += 1
			_key(KEY_H)
			await _frames(1)
			tiers.append(int(board.call("get_hint")["tier"]))
		for i: int in range(1, tiers.size()):
			if tiers[i] != tiers[i - 1] + 1:
				problems.append("level %d: presses go %s, not one tier at a time" % [n, str(tiers)])
				break
		if tiers[tiers.size() - 1] != 3:
			problems.append("level %d: never reaches EXACT (%s)" % [n, str(tiers)])
		var cell: Vector2i = overlay.call("hinted_cell")
		var grid_cell: Control = _grid_cell(board, cell) if session.grid.in_bounds(cell) else null
		if grid_cell == null or not grid_cell.accessibility_description.contains("Hint: row %d, column %d" % [cell.y + 1, cell.x + 1]):
			problems.append("level %d: the hinted cell %s does not describe the hint ('%s')" % [n, cell, grid_cell.accessibility_description if grid_cell != null else ""])
		if not _last_announcement.begins_with("Hint: row"):
			problems.append("level %d: the exact hint is not announced ('%s')" % [n, _last_announcement])
		if root.gui_get_focus_owner() != grid_cell:
			problems.append("level %d: EXACT does not move the cursor to the hinted cell" % n)
		_key(KEY_H)
		await _frames(1)
		if bool(board.call("is_hint_visible")) or int(board.call("get_hint")["tier"]) != 0:
			problems.append("level %d: Hint after EXACT does not hide the hint" % n)
		if session.hints_used != tiers.size() or session.score != 0 or session.get_summary()["hints_used"] != tiers.size():
			problems.append("level %d: hints_used %d for %d presses, score %d" % [n, session.hints_used, tiers.size(), session.score])
		_key(KEY_H)
		await _frames(1)
		if int(board.call("get_hint")["tier"]) != tiers[0]:
			problems.append("level %d: a new hint does not start at its first press" % n)
		_key(KEY_ESCAPE)
		await _frames(1)
		if bool(board.call("is_hint_visible")) or bool(overlay.call("is_showing")) or not board.is_inside_tree():
			problems.append("level %d: Escape does not hide the hint (or leaves the board)" % n)
		if pacer.call("hold_reason") == &"hint":
			problems.append("level %d: the countdown stays held after hiding" % n)
		if first_ok:
			shown += 1
		await _free_board(board)
	for problem: String in problems:
		print("          %s" % problem)
	_check(shown >= 1 and problems.is_empty(), "every level shows a hint on turn 1, one tier per press, takes the cursor to the cell, hides on the press after the last and on Escape (%d levels)" % shown)
	_check_no_errors("while showing the hints of every level")

	# Edits recompute it; a pulse hides it; reduced motion keeps it still.
	var first: int = _detail
	if first <= 0:
		return
	var board: Control = _make_board({"level_number": first})
	await _frames(2)
	board.call("close_dialog")
	await _frames(1)
	var session: GameSession = _session_of(board)
	var overlay: Control = board.call("get_hint_overlay") as Control
	var visibility: Array[bool] = []
	board.connect("hint_visibility_changed", func(visible: bool) -> void: visibility.append(visible))
	board.call("show_hint")
	var stream: Control = overlay.call("lit_stream") as Control
	_check(stream != null and stream.is_processing(), "without reduced motion the lit stream rises and breathes")
	board.call("hide_hint")
	_set_setting("reduced_motion", &"reduced_motion", true)
	await _frames(1)
	board.call("show_hint")
	await _frames(1)
	stream = overlay.call("lit_stream") as Control
	_check(stream != null and not stream.is_processing() and float(stream.get("level")) == 1.0, "reduced motion: the stream is lit at once and stands still")
	board.call("show_hint")
	await _frames(1)
	var before: Dictionary = board.call("get_hint")["plan"]
	var top: Dictionary = before["top"]
	_check(visibility == [true, false, true], "hint_visibility_changed once per showing and hiding (%s)" % str(visibility))
	_check(not overlay.is_processing() and bool(overlay.call("is_showing")), "reduced motion: the marked cell stays, nothing animates")
	# Follow the hint exactly: the plan is made again, for the next change.
	if not top.is_empty() and StringName(top["kind"]) == &"place":
		board.call("place_operator_at", top["pos"], int(top["type"]), top["dir"])
		await _frames(1)
		var after: Dictionary = board.call("get_hint")
		var after_plan: Dictionary = after["plan"]
		var after_top: Dictionary = after_plan.get("top", {})
		_check(bool(board.call("is_hint_visible")) and (after_top.is_empty() or after_top["pos"] != top["pos"] or int(after["tier"]) == 4), "an edit recomputes the hint (tier %d)" % int(after["tier"]))
	_check(session.hints_used == 3, "edits do not count as hints (%d)" % session.hints_used)
	_set_setting("high_contrast_mode", &"high_contrast", true)
	_set_setting("font_scale", &"font_scale", 2.0)
	_set_setting("color_blind_mode", &"color_blind_mode", &"deuteranopia")
	await _frames(2)
	var words: Dictionary = board.call("_hint_words")
	_check(words.values().has(_status_label_of(board).text), "at font scale 2.0 the help sentence says the hint ('%s')" % _status_label_of(board).text)
	board.call("start_pulse")
	_check(not bool(board.call("is_hint_visible")) and visibility == [true, false, true, false], "a pulse hides the hint (%s)" % str(visibility))
	board.call("skip_replay")
	await _frames(2)
	_set_setting("reduced_motion", &"reduced_motion", false)
	_set_setting("high_contrast_mode", &"high_contrast", false)
	_set_setting("font_scale", &"font_scale", 1.0)
	_set_setting("color_blind_mode", &"color_blind_mode", &"off")
	await _frames(1)
	_check_no_errors("with hints under reduced motion, high contrast and large text")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 1: every level, solution + skipped replay
# ----------------------------------------------------------------------------

## Dark Stage framing (game look spec 8, 10): the grid sits right
## after the backdrop, with no frame round it on any level; the HUD's buttons float on the stage as glass pills and Pulse
## is the one filled pill (stage.fill), which it stays after a settings
## change restyles the HUD; the rail is the calm backing, never a box.
func _check_synth_look(board: Control) -> void:
	var grid: Node = _layer(board, "GridContainer")
	_check(_layer(board, "BoardFrame") == null and grid != null and grid.get_index() == 1,
		"the grid is the board's second child, with no frame round it")
	var hud: Node = board.get_node("HUD")
	var pulse: Button = hud.get("pulse_button") as Button
	_check(pulse != null and pulse.get_theme_stylebox(&"normal") is GlassPillBox, "the Pulse button is a pill")
	_set_setting("high_contrast_mode", &"high_contrast", true)
	_set_setting("high_contrast_mode", &"high_contrast", false)
	var box: StyleBox = pulse.get_theme_stylebox(&"normal") if pulse != null else null
	var look: Color = UiStyle.color(&"glass.black" if hud.call("pulse_quiet") else &"stage.fill")
	_check(box is GlassPillBox and (box as GlassPillBox).fill.is_equal_approx(look),
		"the Pulse button keeps its look after a restyle (quiet: %s)" % str(hud.call("pulse_quiet")))
	# No side rail and no calm backing (spec 15.34): the HUD's parts stand
	# straight on the stage.
	var backed: Array[String] = []
	for child: Node in hud.get_children():
		if child is PanelContainer and (child as Control).get_theme_stylebox(&"panel") is CalmShadeBox:
			backed.append(String(child.name))
	_check(hud.get_node_or_null("ControlPanel") == null and hud.get_node_or_null("Panel") == null and backed.is_empty(),
		"the HUD has no rail, panel or calm backing (%s)" % str(backed))


## Grid cells that take focus but have an empty accessibility name or
## description (spec 14.1).
func _cells_without_description(board: Control, planning: bool = true) -> Array[Vector2i]:
	var missing: Array[Vector2i] = []
	var grid: Node = _layer(board, "GridContainer")
	if grid == null:
		return missing
	for child: Node in grid.get_children():
		var cell: Control = child as Control
		if cell == null or cell.focus_mode == Control.FOCUS_NONE:
			continue
		if cell.accessibility_name.strip_edges().is_empty() or planning and cell.accessibility_description.strip_edges().is_empty():
			missing.append(cell.get("grid_pos"))
	return missing


func _play_level(n: int) -> void:
	print("")
	print("--- level %d: solution with skipped replay ---" % n)
	var finished_before: int = _levels_finished
	_navigations.clear()
	var board: Control = _make_board({"level_number": n})
	_check(board != null, "level %d: board scene instantiates" % n)
	if board == null:
		return
	await _frames(3)
	var session: GameSession = _session_of(board)
	_check(session != null, "level %d: session created" % n)
	if session == null:
		await _free_board(board)
		return
	_check(_events.get("current_session") == session, "level %d: GameEvents.current_session is the board's session" % n)
	_check(_events.get("current_board") == board, "level %d: GameEvents.current_board is the board" % n)
	var grid: Node = _layer(board, "GridContainer")
	_check(grid != null and grid.get_child_count() == session.grid.size.x * session.grid.size.y, "level %d: one GridCell per cell (%d x %d)" % [n, session.grid.size.x, session.grid.size.y])
	_check(board.get_node_or_null("HUD") != null and _layer(board, "ParticleLayer") != null and _layer(board, "OperatorLayer") != null, "level %d: HUD, ParticleLayer and OperatorLayer exist" % n)
	if n == 1:
		_check_synth_look(board)
	# Spec 15.40: the per-level loop runs on fresh tutorial facts (no fails,
	# nothing seen), so every level with a tutorial opens it on this first
	# visit (its steps, or else its intro panel), and no cue is shown under
	# it; closing it gives the board back. Opening marks it seen, so the
	# passes after this loop start on seen levels. The first stretch (2 to
	# GameTypes.FIRST_STRETCH_LAST, first world Task 6.4) opens onto the
	# board with its cue instead, its tutorial not seen.
	var has_steps: bool = session.level.tutorial.has_steps()
	var has_tutorial: bool = board.call("has_tutorial_content")
	if TutorialPolicyScript.is_first_stretch(n):
		_check(has_tutorial and not board.call("is_dialog_open") and board.call("is_cue_shown") and not _saves.call("tutorial_seen", n),
			"level %d (first stretch): the first visit opens no tutorial and shows the cue ('%s')" % [n, _status_label_of(board).text])
	else:
		_check(board.call("is_tutorial_open") == has_steps, "level %d: the tutorial is %s at the first visit" % [n, "open" if has_steps else "closed"])
		_check(board.call("is_dialog_open") == has_tutorial, "level %d: %s at the first visit" % [n, "the tutorial or intro panel" if has_tutorial else "no panel"])
		_check(not board.call("is_cue_shown") or not has_tutorial, "level %d: no cue under the first visit's tutorial" % n)
		_check(not has_tutorial or _saves.call("tutorial_seen", n), "level %d: the first visit's tutorial is marked seen" % n)
	if board.call("is_tutorial_open") or board.call("is_dialog_open"):
		board.call("close_dialog")
		await _frames(1)
	_check(not board.call("is_tutorial_open") and not board.call("is_dialog_open"), "level %d: closing it gives the board back" % n)
	var gauge: Control = board.get_node("HUD").get("entropy_gauge")
	_check(gauge.visible == session.entropy_enabled, "level %d: entropy gauge %s" % [n, "shown" if session.entropy_enabled else "hidden"])
	var unnamed: Array[Vector2i] = _cells_without_description(board)
	_check(unnamed.is_empty(), "level %d: every focusable cell has a name and a description at the start %s" % [n, str(unnamed.slice(0, 4))])

	var guard: int = 0
	var advanced: bool = true
	var described: bool = true
	while not session.is_finished and guard < 120:
		guard += 1
		var turn: int = session.turn_index
		if not board.call("play_solution_step"):
			_check(false, "level %d turn %d: play_solution_step() (%s)" % [n, turn, session.last_action_error])
			break
		if not board.call("start_pulse"):
			_check(false, "level %d turn %d: start_pulse()" % [n, turn])
			break
		if not board.call("is_replaying"):
			_check(false, "level %d turn %d: is_replaying() after the pulse" % [n, turn])
		board.call("skip_replay")
		if board.call("is_replaying") or session.turn_index != turn + 1:
			advanced = false
			break
		if session.last_result.perfect:
			var crystal: StringName = board.call("get_crystal_state").get("mode")
			if session.is_finished:
				_perfect_ends += 1
				_perfect_ends_lit += int(crystal in [&"perfect", &"finale"])
			else:
				_perfect_between += 1
				_perfect_between_dark += int(crystal == &"")
		# Once the level is over a cell says no key any more: its name is all.
		if not _cells_without_description(board, not session.is_finished).is_empty():
			described = false
		await process_frame
	_check(advanced and session.is_finished, "level %d: the session advanced every turn and finished (%d turns)" % [n, session.turn_index])
	_check(described, "level %d: every focusable cell keeps its name after each turn, and its description while planning" % n)
	if board.call("is_finale") and session.outcome == GameTypes.OUTCOME_WIN:
		var finale: Dictionary = board.call("get_crystal_state")
		_check(finale.get("mode") == &"finale", "level %d: winning the last level crystallizes the grid" % n)
		var start_progress: float = float(finale.get("progress", 1.0))
		_check(start_progress < 1.0, "level %d: the finale starts as a wave (progress %.2f)" % [n, start_progress])
		await _frames(4)
		finale = board.call("get_crystal_state")
		var later_progress: float = float(finale.get("progress", 0.0))
		_check(
			later_progress > start_progress and float(finale.get("flood_alpha", 0.0)) > 0.0 and float(finale.get("facet_alpha", 0.0)) > 0.0,
			"level %d: the finale animates and lights the grid (progress %.2f -> %.2f, %s)" % [n, start_progress, later_progress, str(finale)])
		_check(_navigations_to(&"level_complete") == 0, "level %d: the finale shows before the result screen" % n)
	_check(session.outcome == GameTypes.OUTCOME_WIN, "level %d: the stored solution wins (outcome '%s', score %d, %d stars)" % [n, session.outcome, session.score, session.stars])
	_check(_levels_finished == finished_before + 1, "level %d: level_finished emitted once" % n)
	_check(_last_summary.get("first_win") == (session.outcome == GameTypes.OUTCOME_WIN), "level %d: a first win says first_win (%s)" % [n, str(_last_summary.get("first_win"))])
	_check(board.call("is_ending"), "level %d: the result banner is showing" % n)
	board.call("skip_replay")
	var went: bool = false
	for entry: Dictionary in _navigations:
		var screen: StringName = entry["screen"]
		var params: Dictionary = entry["params"]
		if screen == &"level_complete":
			went = (
				params.get("level_number") == n and params.get("outcome") == session.outcome
				and params.get("score") == session.score and params.get("stars") == session.stars
				and params.has("best_score") and params.get("summary") is Dictionary)
	_check(went, "level %d: navigates to level_complete with the full params" % n)
	var analysed: bool = false
	for entry: Dictionary in _navigations:
		var nav_params: Dictionary = entry["params"]
		if entry["screen"] == &"level_complete" and nav_params.get("analysis") is Dictionary:
			var analysis: Dictionary = nav_params["analysis"]
			analysed = bool(analysis.get("full_score", false)) == (session.stars >= 3 and session.outcome == GameTypes.OUTCOME_WIN)
	_check(analysed, "level %d: the navigation carries the attempt's analysis" % n)
	if session.outcome == GameTypes.OUTCOME_WIN:
		_check(_saves.call("get_stars", n) == session.stars and _saves.call("get_best_score", n) == session.score, "level %d: the win was recorded in SaveManager" % n)
	await _frames(2)
	_check_no_errors("while playing level %d" % n)
	await _free_board(board)


## Winning a level that was already won again is not a first win.
## A perfect-flag turn that ends the try without a win (a wave of 2 into an
## Observer that needs 1: incomplete) shows no "PERFECT WAVE", no flood and
## plays no perfect chord. A winning perfect turn is celebrated (positive
## control, through GameBoard.celebrates()). The chord gate is the same
## GameTypes.celebrates() (pinned in test_game_types); no chord plays headless.
func _test_no_celebration_on_a_miss() -> void:
	print("")
	print("--- no celebration on a miss ---")
	for density: int in [2, 1]:
		var miss: bool = density == 2
		var board: Control = _make_board({"level_number": 1})
		await _frames(3)
		board.call("close_dialog")
		var data: LevelData = LevelData.from_dict({
			"number": 1, "name": "Miss", "grid_size": [3, 3],
			"operators_available": {"adder": 1},
			"sources": [{"position": [0, 1], "type": "red", "direction": "right", "wave": [density]}],
			"collection_zones": [{"position": [2, 1], "accepts": ["red"], "required": 1}],
			"entropy": null, "stars": {"1_star": 0, "2_star": 100, "3_star": 200},
		})
		_check(data.is_valid(), "the edited level is valid: %s" % str(data.errors))
		var session: GameSession = GameSession.create(data)
		board.call("_stop_everything")
		board.call("_clear_grid")
		board.set("level", data)
		board.set("session", session)
		board.set("_grid_size", data.grid_size)
		board.call("_build_grid")
		board.call("_enter_plan", "", "")
		_announced.clear()
		_check(board.call("start_pulse"), "the pulse starts")
		board.call("skip_replay")
		await _frames(3)
		var result: TurnResult = session.last_result
		_check(result != null and result.perfect, "the turn carries the perfect flag (density %d)" % density)
		var said: String = " ".join(_announced) + " " + str(_last_announcement)
		if miss:
			_check(session.outcome == GameTypes.OUTCOME_INCOMPLETE, "the miss ends the try as incomplete (%s)" % str(session.outcome))
			_check(not said.contains("Perfect wave"), "the miss says no 'Perfect wave'")
			_check(not board.celebrates(result), "the board does not celebrate it")
			_check(board.call("get_crystal_state").get("mode") == &"", "no light on the grid on a miss")
		else:
			_check(session.outcome == GameTypes.OUTCOME_WIN, "the exact turn wins")
			_check(board.celebrates(result), "the board celebrates a win")
		await _free_board(board)


func _test_first_win_repeat() -> void:
	print("")
	print("--- level %d: a repeat win is not a first win ---" % _detail)
	_check(_saves.call("get_stars", _detail) > 0, "level %d was won earlier in this run" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("close_dialog")
	var guard: int = 0
	while not session.is_finished and guard < 120:
		guard += 1
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		board.call("skip_replay")
		await process_frame
	_check(session.outcome == GameTypes.OUTCOME_WIN, "level %d: the solution wins again" % _detail)
	_check(_last_summary.get("first_win") == false, "level %d: the second win has first_win false (%s)" % [_detail, str(_last_summary.get("first_win"))])
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 2: one level in detail
# ----------------------------------------------------------------------------

func _test_animated_replay() -> void:
	print("")
	print("--- level %d: animated replay ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("set_cascade_speed", 30.0)
	_check(is_equal_approx(board.call("get_cascade_speed"), 30.0), "set_cascade_speed(30)")
	_check(board.call("play_solution_step"), "play_solution_step()")
	_check(not board.call("is_dialog_open"), "the intro panel closed")
	var free: Array[Vector2i] = _free_cells(session, 1)
	_cascade_events = 0
	var turns_before: int = _turns_finished
	var pulses_before: int = _pulses
	_check(board.call("start_pulse"), "start_pulse()")
	_check(_pulses == pulses_before + 1, "pulse_started emitted")
	_check(not board.call("start_pulse"), "a second pulse is refused while the first replays")
	if not free.is_empty():
		_check(not session.place_operator(GameTypes.OpType.ADDER, free[0], GameTypes.DIR_RIGHT), "operators are locked during the replay")
		_check(not board.call("place_operator_at", free[0], GameTypes.OpType.ADDER), "the board refuses edits during the replay")
	var particle_layer: Node = _layer(board, "ParticleLayer")
	if session.last_result.emitted_count > 0:
		_check(particle_layer.call("count") > 0, "particles are on screen during the replay")
	# Dark Stage: an operator that acts lights up (it used to flash).
	var brightest: Array[float] = [0.0]
	var operator_layer: Node = _layer(board, "OperatorLayer")
	var probe: Callable = func() -> void:
		for view: Node in operator_layer.get_children():
			if view.has_method("light_level"):
				brightest[0] = maxf(brightest[0], float(view.call("light_level")))
	process_frame.connect(probe)
	var done: bool = await _wait_for_replay(board, 12.0)
	process_frame.disconnect(probe)
	_check(done, "the animated replay finishes on its own")
	var result: TurnResult = session.last_result
	var acts: int = 0
	if result != null:
		for event: Dictionary in result.all_events():
			if event.get("t") != &"operate":
				continue
			for action: Dictionary in event["actions"]:
				if action["kind"] != GameTypes.KIND_PASS:
					acts += 1
					break
	if acts > 0:
		_check(brightest[0] > 0.0, "a piece that acts lights up (%d acts, brightest %.2f)" % [acts, brightest[0]])
	else:
		_check(brightest[0] == 0.0, "a piece that only lets particles pass does not light up")
	_check(result != null and _cascade_events == result.all_events().size(), "cascade_event emitted once per event (%d)" % _cascade_events)
	_check(_turns_finished == turns_before + 1, "turn_finished emitted")
	if not session.is_finished:
		_check(session.phase == GameSession.PHASE_PLAN and session.turn_index == 1, "back in the Plan phase of turn 2")
	_check(particle_layer.call("count") == 0, "no particle survives the turn")
	_check_no_errors("during the animated replay")
	await _free_board(board)


## Level 1 stars by pieces (Task 5.3): the score is hidden, so the replay
## floats no "+N" over a collected particle, the wave line has no points
## (and, one wave, no "Wave 1"), and nothing announced after the pulse or the
## win says a score or points. The replay runs in fixed frames of the board's
## own loop.
func _test_no_points_on_pieces_level() -> void:
	print("")
	print("--- level 1: no points on a pieces level ---")
	var board: Control = _make_board({"level_number": 1})
	await _frames(3)
	var session: GameSession = _session_of(board)
	_check(session.level.stars_by_pieces, "level 1 stars by pieces")
	board.call("set_cascade_speed", 30.0)
	board.call("play_solution_step")
	var heard_from: int = _announced.size()
	var particle_layer: Node = _layer(board, "ParticleLayer")
	var seen_text: Array[String] = []
	# The board's own frame loop in fixed frames, not the wall clock (final
	# review BT-4); the effects are read after every frame.
	board.set_process(false)
	board.call("start_pulse")
	var frames: int = 0
	while board.call("is_replaying") and frames < 1200:
		frames += 1
		board.call("_process", 1.0 / 60.0)
		particle_layer.call("_process", 1.0 / 60.0)
		for effect: Dictionary in particle_layer.call("effects_of", ParticleSpawner.EFFECT_TEXT):
			seen_text.append(str(effect.get("text", "")))
	var done: bool = not board.call("is_replaying")
	board.set_process(true)
	await _frames(3)
	_check(done and session.is_finished and session.stars == 3, "the stored solution wins with 3 stars (%d frames)" % frames)
	# A one-wave board names no wave (final review J5).
	_check(not _status_whole(board).contains("Wave"), "the end's status line names no wave ('%s')" % _status_whole(board))
	var points: Array[String] = []
	for text: String in seen_text:
		if text.begins_with("+"):
			points.append(text)
	_check(points.is_empty(), "no \"+N\" floats over a collected particle %s" % str(points))
	var words: Array[String] = []
	for i: int in range(heard_from, _announced.size()):
		var said: String = _announced[i]
		if said.contains("point") or said.contains("Score") or said.contains("score"):
			words.append(said)
	_check(words.is_empty(), "nothing announced names points or a score %s" % str(words))
	_check_no_errors("on a pieces level")
	await _free_board(board)


# ----------------------------------------------------------------------------
# RETRY (first world, Task 5.4): a miss on a pieces level keeps the pieces
# ----------------------------------------------------------------------------

## Level 1's miss: the Kin on [0,2] facing down sends the Amplitude circle
## off the board's bottom edge, so the Observer gets 0 of the 2 it asks for.
const MISS_CELL: Vector2i = Vector2i(0, 2)
## The status line after that miss (the templates "%d of %d: one short." /
## "%d of %d: %d short." and "Change the board, then tap the %s.").
const MISS_LINE: String = "0 of 2: 2 short. Change the board, then tap the Observer."


## The miss passes (also alone with `-- --retry`).
func _test_retry_passes() -> void:
	await _test_miss_keeps_pieces()
	await test_empty_board_observer_tap_does_not_fire()
	await _test_two_misses_show_me()
	await _test_two_misses_then_a_win()
	await _test_miss_survives_reload()
	await _test_miss_to_settings()
	await _test_first_visit_miss_line()
	await _test_miss_forms()
	await _test_early_over_reason()


## The miss line's other forms (final review BT-1): on level 5 a board that
## sends both Emitters' streams to the one Observer misses over its number,
## "5 of 3: 2 too many. Change the board, then tap the Observer." (spoken
## while planning as "Observer: 5 of 3 after the pulse: 2 too many."); on
## level 8 (two Observers, O1 exact, O2 short) only the missed one is named,
## by its tag where the board draws one ("O2: 0 of 3: 3 short. Change the
## board, then tap an Observer."), else "One Observer got 0 of 3. ..."; it is
## said with the tag, and only its cell keeps the note.
func _test_miss_forms() -> void:
	print("")
	print("--- the miss line's too-many and two-Observer forms (final review) ---")
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	var board: Control = await _follow_board(5)
	board.call("close_dialog")
	board.call("set_cascade_speed", 30.0)
	# Emitter 2's stream turned up into the Observer, Emitter 1's turned right
	# along row 3 into it too: all five arrive.
	board.call("place_operator_at", Vector2i(3, 3), GameTypes.OpType.ADDER, GameTypes.DIR_UP)
	board.call("place_operator_at", Vector2i(0, 2), GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT)
	# An over forecast is spoken with its "too many" words, and the Observer's
	# name says the same (WHAT A CELL SAYS).
	_check(_last_announcement.contains("Observer: 5 of 3 after the pulse: 2 too many."),
		"level 5: the over forecast is spoken as too many ('%s')" % _last_announcement)
	await _frames(1)
	var over_cell: Control = _grid_cell(board, _session_of(board).grid.collectors[0].pos)
	_check(over_cell.accessibility_name.begins_with("Observer for Amplitude, 5 of 3 after the pulse: 2 too many, row ") and not over_cell.accessibility_name.contains("Ready"),
		"level 5: the Observer's name says too many ('%s')" % over_cell.accessibility_name)
	board.call("start_pulse")
	board.call("skip_replay")
	var guard: int = 0
	while board.call("is_ending") and guard < 100:
		guard += 1
		board.call("_process", 0.05)
	_check(_status_whole(board) == "5 of 3: 2 too many. Change the board, then tap the Observer.",
		"level 5: the too-many miss line ('%s')" % _status_whole(board))
	_check(not bool(board.get_node("HUD").get("_status_is_error")), "level 5: the too-many miss line is calm, not an error")
	await _free_board(board)
	board = await _follow_board(8)
	board.call("close_dialog")
	board.call("set_cascade_speed", 30.0)
	# Emitter 2's stream turned left along row 4 into O1 (exactly 2), Emitter
	# 1's turned left off the board at row 2: O1 exact, O2 short; no streams
	# cross.
	board.call("place_operator_at", Vector2i(2, 3), GameTypes.OpType.ADDER, GameTypes.DIR_LEFT)
	board.call("place_operator_at", Vector2i(1, 1), GameTypes.OpType.ADDER, GameTypes.DIR_LEFT)
	board.call("start_pulse")
	board.call("skip_replay")
	guard = 0
	while board.call("is_ending") and guard < 100:
		guard += 1
		board.call("_process", 0.05)
	var drawn: bool = (_grid_cell(board, _session_of(board).grid.collectors[1].pos).call("tag_rect") as Rect2).has_area()
	_check(_status_whole(board) == ("O2: 0 of 3: 3 short." if drawn else "One Observer got 0 of 3.") + " Change the board, then tap an Observer.",
		"level 8: the missed Observer named (the board draws %s tag), the exact one not named ('%s')" % ["its" if drawn else "no", _status_whole(board)])
	var o2_note: String = _grid_cell(board, _session_of(board).grid.collectors[1].pos).accessibility_description
	var o1_note: String = _grid_cell(board, _session_of(board).grid.collectors[0].pos).accessibility_description
	_check(o2_note.contains("0 of 3: 3 short.") and not o1_note.contains("short."),
		"level 8: the missed Observer's cell keeps the miss, the exact one's does not ('%s' / '%s')" % [o2_note, o1_note])
	var spoken: String = _status_label_of(board).accessibility_name
	_check(spoken.begins_with("O2: 0 of 3: 3 short. ") and spoken.ends_with("Change the board, then tap an Observer. Pressing Enter on an Observer also sends the pulse."),
		"level 8: spoken, its tag and Enter on an Observer ('%s')" % spoken)
	_check_no_errors("in the miss forms pass")
	await _free_board(board)
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")


## The board's spoken "Not yet." reason after an early end (final review
## 2026-12-18, spec 15.11): a try that an Observer over its number ended on
## wave 1 of 3 names only that Observer, never a short Observer whose waves
## never came, a required combo or chaos; the same summary after the last
## wave names all three. On the real level 38 board (entropy on, a required
## combo), chaos set outside the Equilibrium zone.
func _test_early_over_reason() -> void:
	print("")
	print("--- the 'Not yet.' reason after an early end (final review) ---")
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	var board: Control = await _follow_board(38)
	board.call("close_dialog")
	_session_of(board).entropy.set_chaos(95.0)
	var summary: Dictionary = {"turns_played": 1, "turns_total": 3,
		"missing_required_combos": [&"perfect_loop"],
		"zones": [{"zone_index": 0, "delivered": 5, "need": 4, "state": GameTypes.ZONE_OVER},
			{"zone_index": 1, "delivered": 0, "need": 2, "state": GameTypes.ZONE_SHORT}]}
	var early: String = str(board.call("_incomplete_reason", summary))
	_check(early == "Observer O1 got 5 of 4: one more than it asks.",
		"after an early end only the Observer over its number is named ('%s')" % early)
	summary["turns_played"] = 3
	var played: String = str(board.call("_incomplete_reason", summary))
	_check(played.contains("Observer O2 got 0 of 2") and played.contains("not triggered") and played.contains("chaos ended"),
		"after the last wave the short Observer, the combo and chaos are named ('%s')" % played)
	_check_no_errors("in the early-end reason pass")
	await _free_board(board)
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")


## The whole status line of the board's HUD (its shorter forms aside).
func _status_whole(board: Control) -> String:
	return str(board.get_node("HUD").call("status_text"))


## A level 1 board whose frame loop is stopped (the end banner's time is run
## with _follow_tick()), with the cascade fast and nothing open.
func _retry_board(resume: Dictionary = {}) -> Control:
	var board: Control = await _follow_board(1, resume)
	board.call("close_dialog")
	board.call("set_cascade_speed", 30.0)
	return board


## Plays one miss on `board`: places the Kin facing down unless it is there
## already, pulses, skips the replay, then runs the end banner's time out
## (the board's own frame loop, as a player waits for it).
func _miss_once(board: Control) -> void:
	var session: GameSession = _session_of(board)
	if session.get_operator(MISS_CELL) == null:
		board.call("place_operator_at", MISS_CELL, GameTypes.OpType.ADDER, GameTypes.DIR_DOWN)
	board.call("start_pulse")
	board.call("skip_replay")
	var guard: int = 0
	while board.call("is_ending") and guard < 100:
		guard += 1
		board.call("_process", 0.05)


## A miss on level 1 (stars by pieces): the try is counted and reported as
## today, the end banner shows, then the board is the try again: no result
## screen, a new session in its plan phase with the Kin still on its cell,
## the miss line on the status line and the Observer's cell, the wave clock
## started again, and the action log of the new try "restart", "place".
func _test_miss_keeps_pieces() -> void:
	print("")
	print("--- level 1: a miss keeps the pieces (Task 5.4) ---")
	var board: Control = await _retry_board()
	var first: GameSession = _session_of(board)
	var attempts_before: int = int(_saves.call("get_attempts", 1))
	var fails_before: int = int(_saves.call("get_fails", 1))
	var finished_before: int = _levels_finished
	var results_before: int = _navigations_to(&"level_complete")
	board.call("place_operator_at", MISS_CELL, GameTypes.OpType.ADDER, GameTypes.DIR_DOWN)
	board.call("start_pulse")
	board.call("skip_replay")
	_check(first.is_finished and first.outcome == GameTypes.OUTCOME_INCOMPLETE and board.call("is_ending"),
		"the Kin facing down misses and the end banner shows (%s)" % first.outcome)
	_check(_levels_finished == finished_before + 1 and StringName(_last_summary.get("outcome", &"")) == GameTypes.OUTCOME_INCOMPLETE,
		"level_finished reports the try as incomplete")
	_check(int(_saves.call("get_attempts", 1)) == attempts_before + 1 and int(_saves.call("get_fails", 1)) == fails_before + 1,
		"the try is counted (attempts %d, fails %d)" % [int(_saves.call("get_attempts", 1)), int(_saves.call("get_fails", 1))])
	var guard: int = 0
	var full_tint: float = 0.0
	while board.call("is_ending") and guard < 100:
		guard += 1
		full_tint = float(board.call("flash_alpha"))
		board.call("_process", 0.05)
	var session: GameSession = _session_of(board)
	_check(not board.call("is_ending") and _navigations_to(&"level_complete") == results_before,
		"after the banner no result screen opens")
	# The end's tint and its "NOT YET" plate fall, never cut (no light falls
	# from full to 0 in under LIGHT_EASE_MIN): one frame on they still show.
	board.call("_process", FOLLOW_DT)
	var tint: float = float(board.call("flash_alpha"))
	var plate: Control = board.find_child("FlashLabel", true, false) as Control
	var plate_alpha: float = plate.modulate.a if plate != null else -1.0
	_check(full_tint > 0.0 and tint > 0.0 and tint < full_tint and plate_alpha > 0.0 and plate_alpha < 1.0,
		"one frame after the retry the tint and plate are still falling (tint %.3f of %.3f, plate %.2f)" % [tint, full_tint, plate_alpha])
	_follow_tick(board, StageLight.FALL_SECONDS)
	var flash: Control = board.find_child("Flash", true, false) as Control
	_check(float(board.call("flash_alpha")) == 0.0 and flash != null and not flash.visible and plate != null and is_equal_approx(plate.modulate.a, 1.0),
		"after StageLight.FALL_SECONDS the tint is gone (the plate's alpha back at 1 for the next end)")
	_check(session != null and session != first and session.phase == GameSession.PHASE_PLAN and session.turn_index == 0 and not session.is_finished,
		"the board plans on a new session")
	_check(_events.get("current_session") == session, "the new session is published")
	var kin: OperatorBase = session.get_operator(MISS_CELL) if session != null else null
	_check(kin != null and kin.type == GameTypes.OpType.ADDER and kin.dir == GameTypes.DIR_DOWN and session.stock_remaining(GameTypes.OpType.ADDER) == 0,
		"the Kin is still on %s facing down, from the level's stock" % MISS_CELL)
	_check(int(board.call("misses_this_visit")) == 1, "one miss this visit")
	_check(_status_whole(board) == MISS_LINE, "the status line says how it missed ('%s')" % _status_whole(board))
	# Spoken, the miss line names the key that fires on the Observer (final
	# review P3 / J3); the written line stays key-free.
	var miss_spoken: String = _status_label_of(board).accessibility_name
	_check(miss_spoken == MISS_LINE + " Pressing Enter on the Observer also sends the pulse.",
		"spoken, the miss line names Enter on the Observer ('%s')" % miss_spoken)
	_check(not bool(board.get_node("HUD").get("_status_is_error")), "the miss line is calm, not an error")
	var observer: Vector2i = session.grid.collectors[0].pos
	var note: String = _grid_cell(board, observer).accessibility_description
	_check(note.contains("0 of 2: 2 short."), "the Observer's cell keeps the miss ('%s')" % note)
	var pacer: WavePacer = board.get_node("WavePacer") as WavePacer
	_check(pacer.clock.wave == 0 and pacer.clock.phase != WaveClock.PHASE_ENDED and pacer.clock.records.is_empty(),
		"the wave clock started again, its timing rows empty (%s, %d rows)" % [pacer.clock.phase, pacer.clock.records.size()])
	var log_kinds: Array[String] = []
	for event: Dictionary in (board.call("get_action_log") as ActionLog).events():
		log_kinds.append(str(event["k"]))
	_check(log_kinds.slice(0, 3) == ["restart", "place", "plan"], "the new try's log starts restart, place, plan (%s)" % [log_kinds])
	# A pulse of the kept board misses again; a win after it goes on to the
	# result screen as today.
	board.call("rotate_operator_at", MISS_CELL)
	board.call("remove_operator_at", MISS_CELL)
	board.call("place_operator_at", MISS_CELL, GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT)
	board.call("start_pulse")
	board.call("skip_replay")
	session = _session_of(board)
	_check(session.outcome == GameTypes.OUTCOME_WIN and board.call("is_ending"), "the changed board wins")
	board.call("skip_replay")
	_check(_navigations_to(&"level_complete") == results_before + 1, "a win goes to the result screen")
	_check_no_errors("in the miss pass")
	await _free_board(board)


## No pulse from an empty board on a pieces level: a tap on the Observer
## with nothing placed fires nothing, counts no try and says calmly what to
## place first (no red, no refused edge).
func test_empty_board_observer_tap_does_not_fire() -> void:
	print("")
	print("--- level 1: an Observer tap on an empty board does not fire ---")
	var board: Control = await _retry_board()
	var session: GameSession = _session_of(board)
	var attempts_before: int = int(_saves.call("get_attempts", 1))
	var pulses_before: int = _pulses
	var rejected_before: int = _rejected
	var observer: Vector2i = session.grid.collectors[0].pos
	board.call("_activate_cell", observer)
	_check(session.phase == GameSession.PHASE_PLAN and session.turn_index == 0 and not board.call("is_replaying") and _pulses == pulses_before,
		"the tap fires no pulse")
	_check(int(_saves.call("get_attempts", 1)) == attempts_before, "no try is counted")
	_check(_status_whole(board) == "Place a Kin first.", "the status says what to place ('%s')" % _status_whole(board))
	_check(not bool(board.get_node("HUD").get("_status_is_error")) and _rejected == rejected_before,
		"it is calm: no error line, no refused edge")
	# The Pulse button and the Pulse key are refused the same way, with
	# nothing logged (the action log has no "pulse" refusal).
	var log_before: int = _log_size(board)
	var pulse_button: Button = board.get_node("HUD").get("pulse_button") as Button
	board.call("_set_status", "")
	pulse_button.pressed.emit()
	_check(session.phase == GameSession.PHASE_PLAN and not board.call("is_replaying") and _pulses == pulses_before
		and _status_whole(board) == "Place a Kin first.",
		"the Pulse button fires nothing and says what to place ('%s')" % _status_whole(board))
	board.call("_set_status", "")
	_key(KEY_P)
	_check(session.phase == GameSession.PHASE_PLAN and not board.call("is_replaying") and _pulses == pulses_before
		and _status_whole(board) == "Place a Kin first.",
		"the Pulse key fires nothing and says what to place ('%s')" % _status_whole(board))
	_check(int(_saves.call("get_attempts", 1)) == attempts_before and _rejected == rejected_before
		and not bool(board.get_node("HUD").get("_status_is_error")) and _log_size(board) == log_before,
		"no try counted, no error, no refused edge, nothing logged (%d events added)" % (_log_size(board) - log_before))
	# With a piece placed the same tap fires.
	board.call("place_operator_at", Vector2i(0, 2), GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT)
	board.call("_activate_cell", observer)
	_check(_pulses == pulses_before + 1, "with a Kin placed the tap fires")
	_check_no_errors("in the empty-board tap pass")
	await _free_board(board)


## Show me (design Q1 a): after two misses in one visit the follow-me demo
## plays once, here on level 1 with a star (whose visit has no demo).
func _test_two_misses_show_me() -> void:
	print("")
	print("--- level 1: two misses show the moves ---")
	var board: Control = await _retry_board()
	_check(int(_saves.call("get_stars", 1)) > 0 and not board.call("follow_active"), "level 1 with a star starts with no demo")
	await _miss_once(board)
	_check(int(board.call("misses_this_visit")) == 1 and not board.call("follow_active"), "one miss: still no demo")
	await _miss_once(board)
	_check(int(board.call("misses_this_visit")) == 2 and board.call("follow_active"),
		"two misses: the demo is on (%d misses)" % int(board.call("misses_this_visit")))
	# The reason stands long enough to be read before the moves take its place.
	board.set_process(false)
	board.set(&"_banner_left", 0.0)
	var line: String = str(board.get_node("HUD").call("status_text"))
	for i: int in 40:
		board.call("_process", 0.05)
	_check(not board.call("follow_hold") and str(board.get_node("HUD").call("status_text")) == line and line.contains("short"),
		"two misses: after 2 s the line still says how it missed ('%s')" % str(board.get_node("HUD").call("status_text")))
	# The phone turned while the line stands: the new board lets it be read too.
	var kept: Dictionary = (board.call("get_resume_state") as Dictionary).duplicate(true)
	_check(float((kept["miss"] as Dictionary).get("read_left", 0.0)) > 0.1, "two misses: the time left to read travels with the board (%s)" % str(kept["miss"]))
	for i: int in 20:
		board.call("_process", 0.05)
	_check(board.call("follow_hold"), "and it plays")
	_check_no_errors("in the two-misses pass")
	await _free_board(board)


## Level 1: two misses and a win in one visit, then Retry (a fresh start).
## The lesson that two misses owe is for a player who is stuck: after the win
## it stays closed (0.43.1); while the level is not won it still opens, once.
func _test_two_misses_then_a_win() -> void:
	print("")
	print("--- level 1: two misses, a win, then Retry ---")
	var kept: Dictionary = _forget_level_one()
	var config: ConfigFile = _saves.get("_config") as ConfigFile
	var popped_before: bool = _saves.call("tutorial_popped", 1)
	config.set_value("tutorial", "popped_1", false)
	var board: Control = await _retry_board()
	await _miss_once(board)
	await _miss_once(board)
	board.call("remove_operator_at", MISS_CELL)
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	_check(_session_of(board).outcome == GameTypes.OUTCOME_WIN and int(_saves.call("get_stars", 1)) > 0, "the third try wins")
	_check(int(_saves.call("get_fails", 1)) == 2 and not _saves.call("tutorial_popped", 1), "two misses are counted, no lesson was opened for them")
	await _free_board(board)
	board = _make_board({"level_number": 1})
	await _frames(3)
	_check(not board.call("is_dialog_open"), "Retry after the win opens no lesson")
	_check(board.call("is_cue_shown") == (board.get("level") as LevelData).has_cue(), "it opens on the board, with the level's cue")
	await _free_board(board)
	config.set_value("progress", "stars_1", 0)
	board = _make_board({"level_number": 1})
	await _frames(3)
	_check(board.call("is_tutorial_open") and _saves.call("tutorial_popped", 1), "the same two misses with no win: the lesson opens")
	board.call("close_dialog")
	_check_no_errors("in the pass of two misses and a win")
	await _free_board(board)
	config.set_value("tutorial", "popped_1", popped_before)
	_restore_level_one(kept)


## A miss, then a language change to Dutch and back (Main reopens the board
## with reload_params(), done here by hand): the board comes back with the
## Kin on its cell and the miss line, never the result screen.
func _test_miss_survives_reload() -> void:
	print("")
	print("--- level 1: a miss survives a language change ---")
	var board: Control = await _retry_board()
	await _miss_once(board)
	var params: Dictionary = board.call("reload_params")
	_check(not params.has("screen") and params.has("resume"), "reload_params() keeps the board, not the result screen")
	var resume: Dictionary = params.get("resume", {})
	var miss: Dictionary = resume.get("miss", {})
	_check(str(miss.get("text", "")) == "0 of 2: 2 short." and int(miss.get("count", 0)) == 1,
		"the resume state carries the miss (%s)" % [miss])
	await _free_board(board)
	_settings.call(&"set_language", &"nl")
	board = await _retry_board(resume)
	var dutch: String = _status_whole(board)
	var session: GameSession = _session_of(board)
	_check(session.get_operator(MISS_CELL) != null and not dutch.is_empty() and dutch != MISS_LINE and dutch.begins_with("0"),
		"in Dutch the Kin is back and the miss line is written in Dutch ('%s')" % dutch)
	params = board.call("reload_params")
	await _free_board(board)
	_settings.call(&"set_language", I18n.ENGLISH)
	I18n.clear_cache()
	board = await _retry_board(params.get("resume", {}))
	session = _session_of(board)
	var kin: OperatorBase = session.get_operator(MISS_CELL)
	_check(kin != null and kin.dir == GameTypes.DIR_DOWN and session.phase == GameSession.PHASE_PLAN,
		"back in English the Kin is on its cell")
	_check(_status_whole(board) == MISS_LINE and int(board.call("misses_this_visit")) == 1,
		"and the miss line is back ('%s')" % _status_whole(board))
	_check(_grid_cell(board, session.grid.collectors[0].pos).accessibility_description.contains("0 of 2: 2 short."),
		"and the Observer's cell keeps it")
	_check_no_errors("in the miss reload pass")
	await _free_board(board)


## Level 1's progress keys in the scratch save (its tutorial keys stay, so
## no tutorial opens): taken out for a first visit, then put back.
const LEVEL_ONE_KEYS: Array[String] = ["stars_1", "best_1", "fewest_1", "attempts_1", "fails_1"]


## Level 1 as if never played: its progress keys are taken out of the
## scratch save; returns what was there, for _restore_level_one().
func _forget_level_one() -> Dictionary:
	var config: ConfigFile = _saves.get("_config") as ConfigFile
	var kept: Dictionary = {}
	for key: String in LEVEL_ONE_KEYS:
		if config.has_section_key("progress", key):
			kept[key] = config.get_value("progress", key)
			config.erase_section_key("progress", key)
	return kept


## Puts level 1's progress back as _forget_level_one() found it.
func _restore_level_one(kept: Dictionary) -> void:
	var config: ConfigFile = _saves.get("_config") as ConfigFile
	for key: String in LEVEL_ONE_KEYS:
		if kept.has(key):
			config.set_value("progress", key, kept[key])
		elif config.has_section_key("progress", key):
			config.erase_section_key("progress", key)


## Level 1's FIRST visit (no star, no try: the follow-me demo plays). An
## Observer tap on the empty board while the demo plays fires nothing,
## counts no try and leaves the demo playing. After a miss the miss line
## stays on the status line past FOLLOW_GUIDE_BACK_SEC (the guide line does
## not take its place, as it would over a line of its own), and the next
## edit writes the guide line.
func _test_first_visit_miss_line() -> void:
	print("")
	print("--- level 1, first visit: an empty tap and the miss line under follow-me ---")
	var kept: Dictionary = _forget_level_one()
	var board: Control = await _retry_board()
	_check(board.call("follow_active"), "level 1's first visit has the follow-me demo")
	_follow_start(board)
	_follow_tick(board, 0.2, FOLLOW_DT)
	_check(board.call("follow_hold"), "the demo plays")
	var session: GameSession = _session_of(board)
	var pulses_before: int = _pulses
	board.call("_activate_cell", session.grid.collectors[0].pos)
	_check(_pulses == pulses_before and session.phase == GameSession.PHASE_PLAN and not board.call("is_replaying")
		and int(_saves.call("get_attempts", 1)) == 0,
		"an Observer tap on the empty board fires nothing and counts no try")
	_check(board.call("follow_hold"), "and the demo still plays")
	_follow_tick(board, 10.0)
	_check(not board.call("follow_hold"), "the demo ends")
	await _miss_once(board)
	_check(int(board.call("misses_this_visit")) == 1 and board.call("follow_active") and not str(board.call("_follow_guide")).is_empty(),
		"a miss; the visit keeps its demo and has a guide line to give")
	_check(_status_whole(board) == MISS_LINE, "the miss line shows ('%s')" % _status_whole(board))
	_follow_tick(board, GameBoardScript.FOLLOW_GUIDE_BACK_SEC + 0.5, FOLLOW_DT)
	_check(_status_whole(board) == MISS_LINE,
		"past FOLLOW_GUIDE_BACK_SEC the miss line stays ('%s')" % _status_whole(board))
	board.call("rotate_operator_at", MISS_CELL)
	var after_edit: String = _status_whole(board)
	_check(after_edit != MISS_LINE and (after_edit.begins_with("Follow me") or after_edit.begins_with("Now")),
		"the next edit writes the guide line ('%s')" % after_edit)
	_check_no_errors("in the first-visit miss pass")
	await _free_board(board)
	_restore_level_one(kept)


## Settings pressed during a miss's end banner: the board plans again first,
## so Settings returns to the board with the Kin and the miss line.
func _test_miss_to_settings() -> void:
	print("")
	print("--- level 1: Settings during a miss's banner ---")
	var board: Control = await _retry_board()
	board.call("place_operator_at", MISS_CELL, GameTypes.OpType.ADDER, GameTypes.DIR_DOWN)
	board.call("start_pulse")
	board.call("skip_replay")
	_check(board.call("is_ending"), "the miss's end banner shows")
	var before: int = _navigations.size()
	board.call("_go_settings")
	var params: Dictionary = {}
	if _navigations.size() > before:
		var last: Dictionary = _navigations[_navigations.size() - 1]
		if StringName(last["screen"]) == &"settings":
			params = (last["params"] as Dictionary).get("return_params", {})
	var miss: Dictionary = (params.get("resume", {}) as Dictionary).get("miss", {})
	_check(int(miss.get("count", 0)) == 1 and str(miss.get("text", "")) == "0 of 2: 2 short." and miss.get("line", false) == true,
		"Settings returns to the board with the miss (%s)" % [miss])
	_check(not board.call("is_ending") and _session_of(board).phase == GameSession.PHASE_PLAN, "the board planned again before it left")
	_check_no_errors("in the miss Settings pass")
	await _free_board(board)


## Dark Stage glass pills: draw_operator() draws with no engine error at
## 24, 16 and 10 px for every type and facing, unlit and lit, selected or
## not, in the normal look and in high contrast; a placed operator fades in
## (appear()) with no scale.
func _test_operator_pills() -> void:
	print("")
	print("--- operator pills at small sizes ---")
	var canvas: Control = Control.new()
	canvas.size = Vector2(400.0, 400.0)
	var types: Array[int] = [GameTypes.OpType.ADDER, GameTypes.OpType.SUBTRACTOR,
		GameTypes.OpType.MULTIPLIER, GameTypes.OpType.DIVIDER]
	var dirs: Array[Vector2i] = [Vector2i.ZERO, GameTypes.DIR_UP, GameTypes.DIR_RIGHT, GameTypes.DIR_DOWN, GameTypes.DIR_LEFT]
	var drawn: Array[int] = [0]
	canvas.draw.connect(func() -> void:
		var x: float = 0.0
		for side: float in [24.0, 16.0, 10.0]:
			for op_type: int in types:
				for dir: Vector2i in dirs:
					for lit: float in [0.0, 1.0]:
						for picked: bool in [false, true]:
							OperatorView.draw_operator(canvas, Rect2(Vector2(fmod(x, 380.0), 8.0), Vector2(side, side)),
								op_type, dir, 1.0, picked, false, lit)
							drawn[0] += 1
							x += 3.0
			# The unlit defaults, as the ghost and the tray call it.
			OperatorView.draw_operator(canvas, Rect2(Vector2(0.0, 40.0), Vector2(side, side)), types[0], dirs[0], 0.45)
			drawn[0] += 1)
	root.add_child(canvas)
	await _frames(2)
	_check(drawn[0] > 0, "the pills were drawn (%d)" % drawn[0])
	_check_no_errors("drawing pills at 24, 16 and 10 px")
	_set_setting("high_contrast_mode", &"high_contrast", true)
	drawn[0] = 0
	canvas.queue_redraw()
	await _frames(2)
	_check(drawn[0] > 0, "the pills were drawn in high contrast (%d)" % drawn[0])
	_check_no_errors("drawing pills at small sizes in high contrast")
	_set_setting("high_contrast_mode", &"high_contrast", false)
	canvas.queue_free()

	if _detail <= 0:
		return
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	board.call("close_dialog")
	await _frames(1)
	var session: GameSession = _session_of(board)
	var free: Array[Vector2i] = _free_cells(session, 1)
	var type: int = _stocked_type(session)
	if not free.is_empty() and type >= 0:
		_check(board.call("place_operator_at", free[0], type), "placed a piece")
		var view: Control = _layer(board, "OperatorLayer/Operator_%d_%d" % [free[0].x, free[0].y]) as Control
		_check(view != null and view.modulate.a < 0.5, "a placed operator starts faded out (appear)")
		await _frames(2)
		_check(view != null and view.scale == Vector2.ONE, "and does not grow in")
		# Real seconds: headless frames can be much shorter than 1/60 s.
		var started: int = Time.get_ticks_msec()
		while view != null and view.modulate.a < 1.0 and Time.get_ticks_msec() - started < 2000:
			await process_frame
		_check(view != null and is_equal_approx(view.modulate.a, 1.0), "then is fully shown")
	_check_no_errors("placing a pill")
	await _free_board(board)


func _test_reduced_motion() -> void:
	print("")
	print("--- level %d: reduced motion, high contrast, font scale, colour-blind palette ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	_set_setting("reduced_motion", &"reduced_motion", true)
	_set_setting("high_contrast_mode", &"high_contrast", true)
	_set_setting("font_scale", &"font_scale", 2.0)
	_set_setting("color_blind_mode", &"color_blind_mode", &"deuteranopia")
	await _frames(2)
	# No side panel any more (spec 15.34): every part of the HUD's plan
	# still fits the screen's width at font scale 2.0.
	var hud_scaled: Control = board.find_child("HUD", true, false) as Control
	var wide: Array[String] = []
	var plan_rects: Dictionary = (hud_scaled.call("layout_plan") as Dictionary).get(&"rects", {}) if hud_scaled != null else {}
	for id: Variant in plan_rects:
		var rect: Rect2 = plan_rects[id]
		if rect.position.x < -0.5 or hud_scaled.global_position.x + rect.end.x > board.get_global_rect().end.x + 0.5:
			wide.append(String(id))
	_check(hud_scaled != null and not plan_rects.is_empty() and wide.is_empty(), "the HUD's parts still fit the screen's width at font scale 2.0 %s" % str(wide))
	board.call("play_solution_step")
	var started: int = Time.get_ticks_msec()
	_check(board.call("start_pulse"), "start_pulse() with reduced motion")
	var done: bool = await _wait_for_replay(board, 8.0)
	var elapsed: float = float(Time.get_ticks_msec() - started) / 1000.0
	var steps: int = session.last_result.steps.size()
	_check(done and elapsed <= 0.1 * float(steps) + 1.0, "reduced-motion replay took %.2f s for %d steps (at most 0.1 s per step)" % [elapsed, steps])
	_check(session.turn_index == 1, "the session advanced")
	_set_setting("reduced_motion", &"reduced_motion", false)
	_set_setting("high_contrast_mode", &"high_contrast", false)
	_set_setting("font_scale", &"font_scale", 1.0)
	_set_setting("color_blind_mode", &"color_blind_mode", &"off")
	await _frames(2)
	_check_no_errors("with reduced motion, high contrast, font scale 2.0 and a colour-blind palette")
	await _free_board(board)


## The first level with at least `waves` waves (level 1 has one since spec
## 15.38, so a pass that pulses and then plays on starts later).
func _first_level_with_waves(waves: int) -> int:
	for n: int in range(1, int(_levels.call("get_level_count")) + 1):
		if _levels.call("has_level", n) and (_levels.call("load_level", n) as LevelData).turns >= waves:
			return n
	return _detail


func _test_pointer_input() -> void:
	# It pulses mid-pass and then places again, so it needs a second wave.
	var level_n: int = _first_level_with_waves(2)
	print("")
	print("--- level %d: mouse and touch ---" % level_n)
	var board: Control = _make_board({"level_number": level_n})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("close_dialog")
	await _frames(1)
	_unarm(board)
	var op_type: int = _stocked_type(session)
	var free: Array[Vector2i] = _free_cells(session, 3)
	if op_type < 0 or free.size() < 3:
		print("  skip  level %d has no operator stock or fewer than 3 free cells" % level_n)
		await _free_board(board)
		return
	var stock: int = session.stock_remaining(op_type)
	var op_name: String = GameTypes.op_name(op_type)
	var target: Vector2i = free[0]
	var to_cell: Vector2i = free[1]
	var touch_cell: Vector2i = free[2]
	_check(board.call("cell_at_position", _cell_center(board, target)) == target, "cell_at_position() finds the cell under a point")
	_check(board.call("cell_at_position", Vector2(-50.0, -50.0)) == NO_CELL, "cell_at_position() outside the grid is (-1, -1)")

	# Tap a tray button, then a cell.
	var tray_button: Button = board.get_node("HUD").get("operator_tray").call("button_for", op_type)
	_click(tray_button.get_global_rect().get_center())
	_check(board.call("get_armed_operator") == op_type, "clicking the tray arms the %s" % op_name)
	var placed_before: int = _placed
	_click(_cell_center(board, target))
	var op: OperatorBase = session.get_operator(target)
	_check(op != null and op.type == op_type and op.dir == GameTypes.DIR_RIGHT and _placed == placed_before + 1, "clicking an empty cell places the armed operator (operator_placed)")
	_check(board.call("get_selected_cell") == target, "the new operator is selected")
	_check(_layer(board, "OperatorLayer/Operator_%d_%d" % [target.x, target.y]) != null, "an OperatorView exists for it")

	# Tap the selected operator again: rotate clockwise.
	var rotated_before: int = _rotated
	_click(_cell_center(board, target))
	op = session.get_operator(target)
	_check(op != null and op.dir == GameTypes.DIR_DOWN and _rotated == rotated_before + 1, "clicking the selected operator rotates it clockwise (operator_rotated)")

	# Invalid placement: on the source cell.
	var rejected_before: int = _rejected
	var source_pos: Vector2i = session.grid.sources[0].pos
	_arm(board, op_type)
	if board.call("get_armed_operator") == op_type:
		_click(_cell_center(board, source_pos))
		_check(_rejected == rejected_before + 1 and session.get_operator(source_pos) == null, "placing on a source is rejected (placement_rejected)")

	# Drag to another cell.
	var from_px: Vector2 = _cell_center(board, target)
	var to_px: Vector2 = _cell_center(board, to_cell)
	_mouse(MOUSE_BUTTON_LEFT, true, from_px)
	_mouse_move(from_px.lerp(to_px, 0.5), true)
	_mouse_move(to_px, true)
	_mouse(MOUSE_BUTTON_LEFT, false, to_px)
	op = session.get_operator(to_cell)
	_check(op != null and session.get_operator(target) == null and op.dir == GameTypes.DIR_DOWN, "dragging moves the operator and keeps its direction")

	# Drag onto the collector: refused, snaps back.
	rejected_before = _rejected
	var collector_px: Vector2 = _cell_center(board, session.grid.collectors[0].pos)
	_mouse(MOUSE_BUTTON_LEFT, true, to_px)
	_mouse_move(to_px.lerp(collector_px, 0.5), true)
	_mouse_move(collector_px, true)
	_mouse(MOUSE_BUTTON_LEFT, false, collector_px)
	_check(session.get_operator(to_cell) != null and _rejected == rejected_before + 1, "dragging onto a collector is rejected and the operator stays")

	# Right-click removes.
	var removed_before: int = _removed
	_click(to_px, MOUSE_BUTTON_RIGHT)
	_check(session.get_operator(to_cell) == null and _removed == removed_before + 1, "right-click removes the operator (operator_removed)")
	_check(session.stock_remaining(op_type) == stock, "the operator went back to stock")

	# Touch: tap places, a second finger is ignored, long-press removes.
	# On the web a finger's index is the browser's Touch.identifier, which is
	# not 0 for the first finger on iOS Safari (and often not on Chrome), so
	# the first finger is whichever touches first, whatever its index.
	_arm(board, op_type)
	var touch_px: Vector2 = _cell_center(board, touch_cell)
	_touch(true, touch_px, 7)
	_touch(false, touch_px, 7)
	_check(session.get_operator(touch_cell) != null, "a lone finger with index 7 (a browser's identifier) places the armed operator")
	_click(touch_px, MOUSE_BUTTON_RIGHT)
	_check(session.get_operator(touch_cell) == null, "right-click removed it again")
	_arm(board, op_type)
	_touch(true, touch_px, 5)
	_touch(true, touch_px, 6)
	_touch(false, touch_px, 6)
	_check(session.get_operator(touch_cell) == null, "a second finger (index 6) that taps while finger 5 is down is ignored")
	_touch(false, touch_px, 5)
	_check(session.get_operator(touch_cell) != null, "the first finger's release still places the operator")
	_click(touch_px, MOUSE_BUTTON_RIGHT)
	# A finger that skipped the replay is still held: a second finger landing
	# then is not a second tap (on the last wave it would skip the result).
	var turn_before: int = session.turn_index
	board.call("start_pulse")
	_check(board.call("is_replaying"), "the pulse replays")
	_touch(true, touch_px, 2)
	_check(not board.call("is_replaying") and session.turn_index == turn_before + 1, "finger 2 skipped the replay")
	_arm(board, op_type)
	_touch(true, touch_px, 3)
	_touch(false, touch_px, 3)
	_check(session.get_operator(touch_cell) == null, "while the replay-skipping finger 2 is held, a tap of finger 3 does nothing")
	_touch(false, touch_px, 2)
	_check(session.get_operator(touch_cell) == null, "finger 2's release does not place (its press skipped the replay)")
	_touch(true, touch_px, 4)
	_touch(false, touch_px, 4)
	_check(session.get_operator(touch_cell) != null, "the next finger places again")
	_click(touch_px, MOUSE_BUTTON_RIGHT)
	# A mouse press takes over from a held finger: the finger's release no
	# longer ends the gesture.
	_arm(board, op_type)
	_touch(true, touch_px, 4)
	_mouse(MOUSE_BUTTON_LEFT, true, touch_px)
	_touch(false, touch_px, 4)
	_check(session.get_operator(touch_cell) == null, "after a mouse press, the held finger's release does not act")
	_mouse(MOUSE_BUTTON_LEFT, false, touch_px)
	_check(session.get_operator(touch_cell) != null, "the mouse release places the operator")
	_click(touch_px, MOUSE_BUTTON_RIGHT)
	_arm(board, op_type)
	_touch(true, touch_px)
	_touch(false, touch_px)
	_check(session.get_operator(touch_cell) != null, "a touch tap places the armed operator")
	removed_before = _removed
	_touch(true, touch_px)
	var deadline: int = Time.get_ticks_msec() + 2000
	while session.get_operator(touch_cell) != null and Time.get_ticks_msec() < deadline:
		await process_frame
	_touch(false, touch_px)
	_check(session.get_operator(touch_cell) == null and _removed == removed_before + 1, "a long-press removes the operator")

	# An emulated mouse click (generated from a touch) must not act twice.
	_arm(board, op_type)
	_check(board.call("get_armed_operator") == op_type, "the %s is armed for the emulated click" % op_name)
	for pressed: bool in [true, false]:
		var emulated: InputEventMouseButton = InputEventMouseButton.new()
		emulated.device = InputEvent.DEVICE_ID_EMULATION
		emulated.button_index = MOUSE_BUTTON_LEFT
		emulated.pressed = pressed
		emulated.position = touch_px
		emulated.global_position = touch_px
		root.push_input(emulated, true)
	_check(session.get_operator(touch_cell) == null, "mouse events emulated from touch are ignored on the grid")
	await _frames(2)
	_check_no_errors("during pointer input")
	await _free_board(board)


func _test_keyboard_input() -> void:
	print("")
	print("--- level %d: keyboard ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var grid: Node = _layer(board, "GridContainer")
	if board.call("is_dialog_open"):
		_key(KEY_ESCAPE)
		_check(not board.call("is_dialog_open"), "Escape closes the intro panel")
	await _frames(1)
	var focus: Control = root.gui_get_focus_owner()
	_check(focus != null and focus.get_parent() == grid, "a grid cell has keyboard focus")
	var start: Vector2i = focus.get("grid_pos") if focus != null and focus.get_parent() == grid else Vector2i.ZERO
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	focus = root.gui_get_focus_owner()
	var cursor: Vector2i = focus.get("grid_pos") if focus != null and focus.get_parent() == grid else NO_CELL
	var expected: Vector2i = Vector2i(mini(start.x + 1, session.grid.size.x - 1), mini(start.y + 1, session.grid.size.y - 1))
	_check(cursor == expected, "arrow keys move the cursor and stay inside the grid (%s -> %s)" % [start, cursor])
	_check(focus != null and focus.accessibility_name.contains("row %d, column %d" % [cursor.y + 1, cursor.x + 1]), "the focused cell has an accessibility name ('%s')" % (focus.accessibility_name if focus != null else ""))

	# W A S D move the cursor like the arrows.
	_key(KEY_W)
	_key(KEY_A)
	focus = root.gui_get_focus_owner()
	var back: Vector2i = focus.get("grid_pos") if focus != null and focus.get_parent() == grid else NO_CELL
	var expected_back: Vector2i = Vector2i(maxi(cursor.x - 1, 0), maxi(cursor.y - 1, 0))
	_check(back == expected_back, "W and A move the cursor up and left (%s -> %s)" % [cursor, back])
	_key(KEY_S)
	_key(KEY_D)
	focus = root.gui_get_focus_owner()
	var forth: Vector2i = focus.get("grid_pos") if focus != null and focus.get_parent() == grid else NO_CELL
	var expected_forth: Vector2i = Vector2i(mini(back.x + 1, session.grid.size.x - 1), mini(back.y + 1, session.grid.size.y - 1))
	_check(forth == expected_forth, "S and D move it down and right (%s -> %s)" % [back, forth])
	_check(String(board.accessibility_description).ends_with("Arrow keys or W A S D move between cells."), "the board says which keys move the cursor ('%s')" % board.accessibility_description)
	var hud: Node = board.get_node("HUD")
	var restart_button: Button = hud.get("restart_button")
	var pulse_button: Button = hud.get("pulse_button")
	# ICON BUTTONS: no keycap on a button; the name and the key are in the
	# tooltip and the accessible description.
	_check(HudIcons.icon_of(restart_button) == &"restart" and restart_button.text == "" and restart_button.accessibility_name == "Restart level"
		and HudIcons.icon_of(pulse_button) == &"play" and HudIcons.word_of(pulse_button) == "Pulse",
		"the HUD shows Restart as an icon and Pulse as the play icon with its word ('%s', '%s')" % [HudIcons.icon_of(restart_button), HudIcons.word_of(pulse_button)])
	_check(Keycap.key_of(restart_button) == "" and Keycap.key_of(pulse_button) == "" and restart_button.icon == null and pulse_button.icon == null,
		"no keycap is drawn on the buttons")
	_check(restart_button.tooltip_text.begins_with("Restart: ") and restart_button.tooltip_text.contains("Shortcut: F5") and pulse_button.tooltip_text.contains("Shortcut: P"),
		"the tooltips name the button and its default key ('%s')" % restart_button.tooltip_text)

	var op_type: int = _stocked_type(session)
	var free: Array[Vector2i] = _free_cells(session, 1)
	if op_type >= 0 and not free.is_empty():
		var stock: int = session.stock_remaining(op_type)
		var op_name: String = GameTypes.op_name(op_type)
		var cell: Vector2i = free[0]
		_unarm(board)
		_grid_cell(board, cell).grab_focus()
		_key(TYPE_KEYS[op_type])
		_check(board.call("get_armed_operator") == op_type, "%d arms the %s" % [op_type + 1, op_name])
		var missing: int = _missing_type(session)
		if missing >= 0:
			_key(TYPE_KEYS[missing])
			_check(board.call("get_armed_operator") == op_type, "%d cannot arm the %s (none on this level)" % [missing + 1, GameTypes.op_name(missing)])
		_key(KEY_ENTER)
		var op: OperatorBase = session.get_operator(cell)
		_check(op != null and op.type == op_type, "Enter places the armed operator on the cursor cell")
		var cell_name: String = _grid_cell(board, cell).accessibility_name
		_check(cell_name == "%s, piece facing right, row %d, column %d" % [GameTypes.Names.spoken(op_type), cell.y + 1, cell.x + 1], "the cell now reads '%s'" % cell_name)
		_key(KEY_R)
		op = session.get_operator(cell)
		_check(op != null and op.dir == GameTypes.DIR_DOWN, "R rotates it")
		cell_name = _grid_cell(board, cell).accessibility_name
		_check(cell_name == "%s, piece facing down, row %d, column %d" % [GameTypes.Names.spoken(op_type), cell.y + 1, cell.x + 1], "and its cell says so ('%s')" % cell_name)
		_check(not _grid_cell(board, cell).accessibility_description.contains("Facing"),
			"the direction is not said a second time after the name ('%s')" % _grid_cell(board, cell).accessibility_description)
		_key(KEY_SPACE)
		op = session.get_operator(cell)
		_check(op != null and op.dir == GameTypes.DIR_LEFT, "Space on the selected operator rotates it again")
		_key(KEY_X)
		_check(session.get_operator(cell) == null, "X removes it")
		_arm(board, op_type)
		_key(KEY_ENTER)
		_check(session.get_operator(cell) != null, "placed again")
		_key(KEY_DELETE)
		_check(session.get_operator(cell) == null and session.stock_remaining(op_type) == stock, "Delete removes it too")

		_arm(board, op_type)
		_check(board.call("get_armed_operator") == op_type, "armed again")
		_navigations.clear()
		_key(KEY_ESCAPE)
		_check(board.call("get_armed_operator") == -1 and _navigations_to(&"level_select") == 0, "Escape disarms first")

		# Tab leaves the grid for the tray, Shift+Tab comes back to the cursor.
		_grid_cell(board, cell).grab_focus()
		_key(KEY_TAB)
		focus = root.gui_get_focus_owner()
		_check(focus is Button and focus.accessibility_name.contains(" piece, ") and focus.accessibility_name.ends_with("Press to select."), "Tab moves from the grid to the tray ('%s')" % (focus.accessibility_name if focus != null else ""))
		_key(KEY_TAB, true)
		focus = root.gui_get_focus_owner()
		_check(focus == _grid_cell(board, cell), "Shift+Tab returns to the grid cursor")
		_key(KEY_TAB, true)
		focus = root.gui_get_focus_owner()
		# TAB ORDER (spec 15.34): the last stop before the board is
		# the gauge, else the combo goals, else the score, else the par chip
		# (which a level that stars by pieces shows once it has been won,
		# level 1 here), else the Observers readout.
		var before_board: Control = null
		for id: String in ["observers_readout", "par_chip", "score_display", "combo_goals", "entropy_gauge"]:
			var stop: Control = hud.get(id) as Control
			if stop != null and stop.is_visible_in_tree():
				before_board = stop
		_check(focus != null and focus == hud.call("info_last_focus") and focus == before_board, "Shift+Tab from the grid reaches the last readout before the board, %s ('%s')" % [str(before_board.name) if before_board != null else "none", focus.accessibility_name if focus != null else ""])
		_grid_cell(board, cell).grab_focus()
	else:
		print("  skip  level %d has no operator stock or no free cell" % _detail)

	# The hint is drawn on the board now, not opened as a text panel (spec 15.17).
	_key(KEY_H)
	_check(board.call("is_hint_visible") and not board.call("is_dialog_open"), "H shows the hint on the board, no panel")
	_key(KEY_ESCAPE)
	_check(not board.call("is_hint_visible") and board.is_inside_tree(), "Escape hides the hint")
	await _frames(1)

	var pulses_before: int = _pulses
	if bool(board.call("_by_pieces")) and session.grid.operator_count() == 0:
		# RETRY (Task 5.4): on a level whose stars count pieces P on an empty
		# board fires nothing; the wave's stored moves are placed first.
		_key(KEY_P)
		_check(_pulses == pulses_before and not board.call("is_replaying"), "P on the empty board of a pieces level fires nothing")
		board.call("play_solution_step")
	_key(KEY_P)
	_check(_pulses == pulses_before + 1 and board.call("is_replaying"), "P starts the pulse")
	_key(KEY_SPACE)
	_check(not board.call("is_replaying") and session.turn_index == 1, "Space skips the replay")
	if not session.is_finished:
		_navigations.clear()
		if int(board.call("get_armed_operator")) >= 0:
			# The one stocked type is armed again for the new wave (simpler start):
			# silently, so Escape leaves in one press, as before.
			_check(board.call("get_armed_operator") >= 0, "the one stocked type is armed again for wave 2")
		_key(KEY_ESCAPE)
		_check(_navigations_to(&"level_select") == 1, "Escape with nothing armed goes back to the level select")
	await _frames(2)
	_check_no_errors("during keyboard input")
	await _free_board(board)


## Keys the player rebound (spec 15.9): the board acts on the new keys, not
## on the old ones, and every hint names them.
## CURSOR SPEECH (header): what an arrow move says on the web and off it.
func _test_cursor_speech() -> void:
	print("")
	print("--- level %d: cursor speech ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	if board.call("is_dialog_open"):
		board.call("close_dialog")
	await _frames(1)
	var session: GameSession = _session_of(board)
	var grid: Node = _layer(board, "GridContainer")
	board.set_process(false)
	var settle: float = CursorSpeech.SETTLE_SEC
	# Off the web first: whatever the board does at its start is done
	# before the cursor goes to (0, 0).
	CursorSpeech.web_override = 0
	board.call("_process", settle)
	_grid_cell(board, Vector2i.ZERO).grab_focus()
	CursorSpeech.web_override = 1
	board.call("_process", settle)
	var said: int = _announced.size()
	_key(KEY_RIGHT)
	var focus: Control = root.gui_get_focus_owner()
	var on_cell: bool = focus != null and focus.get_parent() == grid
	_check(on_cell and focus.get("grid_pos") == Vector2i(1, 0), "web: Right moves the cursor to (1, 0)")
	_check(on_cell and _announced.size() == said + 1 and _last_announcement == focus.accessibility_name.strip_edges(),
		"web: a move after a quiet says the cell's name at once ('%s')" % _last_announcement)
	board.call("_process", settle)
	said = _announced.size()
	var last: Vector2i = Vector2i(mini(2, session.grid.size.x - 1), mini(1, session.grid.size.y - 1))
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	focus = root.gui_get_focus_owner()
	_check(_announced.size() == said + 1, "web: of three quick moves only the first is said at once (%d)" % (_announced.size() - said))
	board.call("_process", settle * 0.5)
	_check(_announced.size() == said + 1, "web: nothing more before the cursor settles")
	board.call("_process", settle * 0.6)
	var settled: Control = _grid_cell(board, focus.get("grid_pos") if focus != null and focus.get_parent() == grid else last)
	_check(_announced.size() == said + 2 and _last_announcement == settled.accessibility_name.strip_edges(),
		"web: the cell the cursor settles on is said once ('%s')" % _last_announcement)
	board.call("_process", settle)
	_check(_announced.size() == said + 2, "web: and only once")
	said = _announced.size()
	_key(KEY_UP)
	_key(KEY_LEFT)
	_events.emit_signal(&"announce", "Another line.")
	board.call("_process", settle * 2.0)
	_check(_announced.size() == said + 2 and _last_announcement == "Another line.",
		"web: a line announced while a cell waits takes its place (%s)" % str(_announced.slice(said)))
	_grid_cell(board, Vector2i.ZERO).grab_focus()
	board.call("_process", settle)
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	said = _announced.size()
	(board.get_node("HUD").get("restart_button") as Button).grab_focus()
	board.call("_process", settle * 2.0)
	_check(_announced.size() == said, "web: a cell that waits is not said once the focus has left the board (%s)" % str(_announced.slice(said)))
	_grid_cell(board, Vector2i.ZERO).grab_focus()
	CursorSpeech.web_override = 0
	board.call("_process", settle * 2.0)
	said = _announced.size()
	_key(KEY_DOWN)
	board.call("_process", settle * 2.0)
	focus = root.gui_get_focus_owner()
	var name_now: String = focus.accessibility_name.strip_edges() if focus != null else ""
	_check(not _announced.slice(said).has(name_now), "desktop: an arrow move says no cell name (Godot reads it) (%s)" % str(_announced.slice(said)))
	CursorSpeech.web_override = -1
	board.set_process(true)
	_free_board(board)
	await _frames(1)


## A cue as it is heard: with the way to the tutorial, on every level (a
## listener does not see the pill).
func _spoken_cue(cue: String) -> String:
	return "%s Press T for the tutorial." % cue


## The goal line of `session`'s level as GameBoard should say it.
func _goal_line(session: GameSession) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var many: bool = session.grid.collectors.size() > 1
	for i: int in session.grid.collectors.size():
		var at: Vector2i = session.grid.collectors[i].pos
		var kinds: PackedStringArray = PackedStringArray()
		for type: int in session.grid.collectors[i].accepts:
			kinds.append(GameTypes.particle_type_name(type))
		parts.append("%sObserver for %s, row %d, column %d, needs %d in total" % [
			"O%d: " % (i + 1) if many else "", " or ".join(kinds), at.y + 1, at.x + 1, session.zone_need(i)])
	var text: String = ("Goals: %s." if many else "Goal: %s.") % "; ".join(parts)
	if not session.level.required_combos.is_empty():
		text += " Required combo: Perfect Loop, not done yet."
	if session.entropy_enabled:
		text += " Chaos must end in the Equilibrium zone, %d to %d percent." % [roundi(session.entropy.equilibrium_min), roundi(session.entropy.equilibrium_max)]
	return text


## THE GOAL (GameBoard, ACCESSIBILITY): a level that opens says what each
## Observer needs and where it stands, the combo it requires and the zone chaos
## must end in, once: after its name, its cue and its countdown (whose number
## would be out of date after the goal), and before the cursor's place; where
## the lesson opens first, as it goes, whichever way. Not again on a restart or
## on a board that goes on.
func _test_spoken_goal() -> void:
	print("")
	print("--- a level opens with its goal ---")
	CursorSpeech.web_override = 1
	_saves.call("mark_all_tutorials_seen")
	for n: int in [2, 8, 12, 38, 45]:
		var from: int = _announced.size()
		var board: Control = _make_board({"level_number": n})
		await _frames(3)
		var session: GameSession = _session_of(board)
		var said: PackedStringArray = _announced.slice(from)
		var goal: String = _goal_line(session)
		var clock: bool = session.level.has_auto_pulse()
		_check(said.count(goal) == 1 and said.find(goal) == said.size() - 2 and said[-1] == _place_line(board), "level %d says its goal once, before the cursor's place (%s)" % [n, str(said)])
		_check(said[-3].begins_with("This wave's countdown is ") == clock and " ".join(said).count("This wave's countdown is ") == int(clock),
			"level %d: %s ('%s')" % [n, "the countdown comes before the long lines" if clock else "no countdown", said[-3]])
		if session.level.has_cue():
			_check(said[1].begins_with("New: ") and said[1].ends_with(" Press T for the tutorial."), "level %d: what is new and the lesson's key come first ('%s')" % [n, said[1]])
		_check((n == 38) == goal.contains("Required combo: Perfect Loop, not done yet."), "level %d: %s combo is asked for with it" % [n, "the" if n == 38 else "no"])
		_check((n > 34) == goal.contains(" Chaos must end in the Equilibrium zone, "), "level %d: %s zone is asked for with it" % [n, "the" if n > 34 else "no"])
		from = _announced.size()
		_key(KEY_F5)
		await _frames(2)
		said = _announced.slice(from)
		_check(not str(said).contains("Goal"), "level %d: a restart does not say it again (%s)" % [n, str(said)])
		_check(said[-1] == _place_line(board) and said[-2].begins_with("This wave's countdown is ") == clock, "level %d: its countdown first there too (%s)" % [n, str(said)])
		var state: Dictionary = board.call("get_resume_state")
		await _free_board(board)
		from = _announced.size()
		board = _make_board({"level_number": n, "resume": state})
		await _frames(3)
		_check(not str(_announced.slice(from)).contains("Goal"), "level %d: nor does a board that goes on (%s)" % [n, str(_announced.slice(from))])
		await _free_board(board)
	# The written cue is as short as ever.
	var plain: Control = _make_board({"level_number": 2})
	await _frames(3)
	_check(_status_whole(plain) == "New: tap a Kin to turn it.", "the written line has no key ('%s')" % _status_whole(plain))
	await _free_board(plain)
	# A first visit whose lesson opens first.
	_saves.call("reset_tutorials")
	var from_open: int = _announced.size()
	var taught: Control = _make_board({"level_number": 11})
	await _frames(3)
	var goal_11: String = _goal_line(_session_of(taught))
	_check(bool(taught.call("is_tutorial_open")) and not _announced.slice(from_open).has(goal_11), "level 11: the lesson opens first, with no goal over it")
	var open_state: Dictionary = taught.call("get_resume_state")
	from_open = _announced.size()
	_key(KEY_ESCAPE)
	await _frames(2)
	var closing: PackedStringArray = _announced.slice(from_open)
	_check(closing.count(goal_11) == 1 and closing[0].begins_with("Tutorial closed. ") and closing[closing.size() - 1] == _place_line(taught),
		"level 11: the goal comes as the lesson closes (%s)" % str(closing))
	taught.call("request_tutorial", &"key")
	await _frames(2)
	from_open = _announced.size()
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not _announced.slice(from_open).has(goal_11), "level 11: the lesson read again does not bring it back (%s)" % str(_announced.slice(from_open)))
	await _free_board(taught)
	# Settings over the open lesson: the goal is still to come.
	taught = _make_board({"level_number": 11, "resume": open_state})
	await _frames(3)
	from_open = _announced.size()
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(_announced.slice(from_open).count(goal_11) == 1, "level 11: a lesson that was open through Settings brings it too (%s)" % str(_announced.slice(from_open)))
	await _free_board(taught)
	# On the page the HUD's buttons can be pressed behind the lesson.
	for way: String in ["restart_button", "pulse_button"]:
		_saves.call("reset_tutorials")
		taught = _make_board({"level_number": 14})
		await _frames(3)
		_check(taught.call("is_tutorial_open"), "level 14: the lesson opens first")
		from_open = _announced.size()
		(taught.get_node("HUD").get(way) as Button).pressed.emit()
		await _frames(3)
		var gone: PackedStringArray = _announced.slice(from_open)
		_check(gone.count(_goal_line(_session_of(taught))) == 1 and gone[-1] == _place_line(taught), "level 14: a press of the %s behind it brings the goal (%s)" % [way, str(gone)])
		if way == "restart_button":
			from_open = _announced.size()
			_key(KEY_F5)
			await _frames(2)
			_check(not str(_announced.slice(from_open)).contains("Goal"), "level 14: once (%s)" % str(_announced.slice(from_open)))
		await _free_board(taught)
	# The countdown's line comes before the goal there too, where one runs.
	_saves.call("reset_tutorials")
	taught = _make_board({"level_number": 29})
	await _frames(3)
	from_open = _announced.size()
	_key(KEY_ESCAPE)
	await _frames(3)
	closing = _announced.slice(from_open)
	_check(closing.size() == 4 and closing[1].begins_with("This wave's countdown is ") and closing[2] == _goal_line(_session_of(taught)) and closing[3] == _place_line(taught),
		"level 29: the lesson closes, then the countdown, the goal and the place (%s)" % str(closing))
	await _free_board(taught)
	# A state from elsewhere is no reason for an error.
	taught = _make_board({"level_number": 11, "resume": {"level_number": 11, "goal_due": 1, "cursor_walked": "yes", "cursor": [1, 1]}})
	await _frames(3)
	_check(taught.get("_cursor") == Vector2i(1, 1), "a state with other values opens all the same")
	await _free_board(taught)
	_saves.call("mark_all_tutorials_seen")
	CursorSpeech.web_override = -1
	_check_no_errors("with the goal line")


## What is said of a pulse on the real board (PulseWords has the sentences):
## the worth with every count, the wave where the level has waves, the points
## where it has a score.
func _test_spoken_pulse() -> void:
	print("")
	print("--- what is said of a pulse ---")
	for look: Array in [
			[2, "Pulse started. 3 particles enter the grid.", "Pulse finished. 1 particle collected, worth 3 in all. Nothing was lost."],
			[12, "Pulse started. Wave 1 of ", "Wave 1 of "],
			[15, "Pulse started. Wave 1 of ", "Wave 1 of "]]:
		var board: Control = _make_board({"level_number": look[0]})
		await _frames(3)
		board.call("close_dialog")
		var session: GameSession = _session_of(board)
		var from: int = _announced.size()
		_check(board.call("play_solution_step") and board.call("start_pulse"), "level %d: the stored wave 1 is sent" % look[0])
		var result: TurnResult = session.last_result
		board.call("skip_replay")
		await _frames(2)
		var said: String = " | ".join(_announced.slice(from))
		_check(said.contains(look[1]) and said.contains(look[2]), "level %d: %s" % [look[0], said])
		_check(said.contains("%d particle%s collected, worth %d in all." % [result.collected_count, "" if result.collected_count == 1 else "s", result.collected_worth()]),
			"level %d: what was collected has its worth" % look[0])
		_check(said.contains(" Plus %d points." % result.score_gained) == (look[0] > 10), "level %d: %s points" % [look[0], "its" if look[0] > 10 else "no"])
		await _free_board(board)
	# A wave that loses the try (nothing on the board): the help sentence says
	# so, and it is heard, with no hint used. A wave that does not is not
	# called so.
	for stored: bool in [false, true]:
		var try_board: Control = _make_board({"level_number": 14})
		await _frames(3)
		if stored:
			try_board.call("play_solution_step")
		var start: int = _announced.size()
		try_board.call("start_pulse")
		try_board.call("skip_replay")
		await _frames(2)
		var end: String = " | ".join(_announced.slice(start))
		_check(end.contains("This try can't be won any more. Tap Restart.") != stored, "level 14, wave 1 %s: %s" % ["as stored" if stored else "from an empty board", end])
		_check(_status_whole(try_board).contains("can't be won any more") != stored, "as the help sentence ('%s')" % _status_whole(try_board))
		await _free_board(try_board)
	# Gone back to a wave, or opened again, where it is lost all the same: said
	# there too, once, for the board writes it there.
	_levels.set("rewind_stamina", RewindStamina.new())
	var lost: Control = _make_board({"level_number": 30})
	await _frames(3)
	for wave: int in 2:
		lost.call("start_pulse")
		lost.call("skip_replay")
		await _frames(2)
	const LOST: String = "This try can't be won any more. Rewind a wave."
	var from: int = _announced.size()
	_check(bool(lost.call("rewind", false)), "level 30: back to wave 2 after two empty waves")
	await _frames(2)
	var back: PackedStringArray = _announced.slice(from)
	_check(_status_whole(lost).ends_with(LOST) and " ".join(back).count(LOST) == 1 and back[0].begins_with("Rewound to wave 2 of "), "level 30: a rewind to a lost wave says so (%s)" % str(back))
	var lost_state: Dictionary = lost.call("get_resume_state")
	await _free_board(lost)
	from = _announced.size()
	lost = _make_board({"level_number": 30, "resume": lost_state})
	await _frames(3)
	back = _announced.slice(from)
	_check(back.size() == 3 and back[0].begins_with("Level 30: ") and back[1] == LOST and back[2].begins_with("Auto-pulse in "), "level 30: and so does a lost board that opens again, after its name (%s)" % str(back))
	await _free_board(lost)
	# An Observer that waits (level 57 with two waves that do not feed it, as in
	# test_rewind_smoke): the points heard, what waiting cost and the score agree.
	var unfed: Array = [
		[{"op": "place", "type": "subtractor", "pos": [1, 1], "dir": "up"}],
		[{"op": "remove", "pos": [1, 1]}, {"op": "place", "type": "subtractor", "pos": [4, 7], "dir": "up"}],
	]
	var waits: Control = _make_board({"level_number": 57})
	await _frames(3)
	waits.call("close_dialog")
	var kept: int = 0
	var heard: PackedStringArray = PackedStringArray()
	for wave: int in unfed.size():
		var actions: Array = unfed[wave]
		_check(_session_of(waits).apply_actions(actions), "level 57's board applies (%s)" % _session_of(waits).last_action_error)
		waits.call("refresh_from_session")
		var first: int = _announced.size()
		waits.call("start_pulse")
		waits.call("skip_replay")
		await _frames(2)
		var line: String = " | ".join(_announced.slice(first))
		var sum: int = kept
		for words: Array in [["Plus", 1], ["Minus", -1], ["Waiting cost", -1], ["Care gave back", 1]]:
			var hit: RegExMatch = RegEx.create_from_string("%s (\\d+) points?\\." % words[0]).search(line)
			if hit != null:
				heard.append(words[0])
				sum += int(hit.get_string(1)) * int(words[1])
		_check(_session_of(waits).score == sum and line.contains(" Score %d." % sum), "level 57, wave %d: the numbers heard lead from %d to the score %d (%s)" % [wave + 1, kept, _session_of(waits).score, line])
		kept = _session_of(waits).score
	_check(heard.count("Waiting cost") == 2, "level 57: an Observer waited twice (%s)" % str(heard))
	await _free_board(waits)
	_check_no_errors("with the words of a pulse")


## THE KEYS' PIECE: R and X act only on a piece that is marked for the keys:
## the one the arrows walked to, else the one in the now frame, else the one on
## the focused cell. On a cell with no piece they take none from another cell,
## and say why (testers on the live game, 2026-12-26: X on a ready Observer
## took the Kin two cells away), whatever the player did before: a hint that
## frames an empty cell, X on the piece that stood here, a rewind, a click on
## an Emitter; nor with the focus off the board. A pointer keeps its piece:
## R turns the one a click placed, a drag moved, a slide from the tray placed.
## THE LINES STAY TRUE: no line names the turn key while it would be refused.
func _test_keys_stay_put() -> void:
	print("")
	print("--- the keys act where the arrows walked to ---")
	var board: Control = _make_board({"level_number": 4})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var free: Array[Vector2i] = _free_cells(session, 3)
	var home: Vector2i = free[0]
	await _walk(board, home)
	_key(KEY_ENTER)
	await _frames(1)
	_check(session.get_operator(home) != null, "level 4: Enter places a Kin on %s" % str(home))
	var places: Array[Array] = [[free[1], "an empty cell"], [session.grid.collectors[0].pos, "the Observer"], [session.grid.sources[0].pos, "the Emitter"]]
	for place: Array in places:
		await _walk(board, place[0])
		for key: Array in [[KEY_R, "R"], [KEY_X, "X"]]:
			var stood: OperatorBase = session.get_operator(home)
			var facing: Vector2i = stood.dir if stood != null else Vector2i.ZERO
			var from: int = _announced.size()
			_key(key[0])
			await _frames(1)
			var stands: OperatorBase = session.get_operator(home)
			_check(stood != null and stands != null and stands.dir == facing, "%s on %s: the Kin on %s stays as it was" % [key[1], place[1], str(home)])
			_check(_announced.slice(from) == PackedStringArray(["Move to a piece first, then press %s." % key[1]]), "%s on %s says why it does nothing (%s)" % [key[1], place[1], str(_announced.slice(from))])
	# Back on the piece they act on it.
	await _walk(board, home)
	var back: OperatorBase = session.get_operator(home)
	var before: Vector2i = back.dir if back != null else Vector2i.ZERO
	_key(KEY_R)
	await _frames(1)
	_check(session.get_operator(home) != null and session.get_operator(home).dir != before, "R on the Kin the arrows came back to turns it")
	_key(KEY_X)
	await _frames(1)
	_check(session.get_operator(home) == null, "X there takes it away")
	# A click places and is no walk: R turns that piece, wherever the arrows
	# had been before.
	await _walk(board, free[1])
	_click(_cell_center(board, free[2]))
	await _frames(1)
	var clicked: OperatorBase = session.get_operator(free[2])
	_check(clicked != null, "a click on %s places a Kin" % str(free[2]))
	if clicked != null:
		before = clicked.dir
		_key(KEY_R)
		await _frames(1)
		_check(session.get_operator(free[2]).dir != before, "R after a click turns the piece just placed")
	_check_no_errors("with keys away from their piece")
	await _free_board(board)
	await _keys_after_acts()
	await _keys_lines()
	await _keys_pointer()


## Arrow keys, one press at a time, until the keyboard cursor is on `pos`.
func _arrows_to(board: Control, pos: Vector2i) -> void:
	var guard: int = 0
	while board.get("_cursor") != pos and guard < 20:
		guard += 1
		var at: Vector2i = board.get("_cursor")
		if at.x < pos.x:
			_key(KEY_RIGHT)
		elif at.x > pos.x:
			_key(KEY_LEFT)
		elif at.y < pos.y:
			_key(KEY_DOWN)
		else:
			_key(KEY_UP)
		await _frames(1)
	_check(board.get("_cursor") == pos and board.call("_focused_cell") == pos, "the arrows reach %s (%s)" % [str(pos), str(board.get("_cursor"))])


## Every piece on the board: its cell and its facing.
func _pieces(board: Control) -> Dictionary:
	var pieces: Dictionary = {}
	for op: OperatorBase in _session_of(board).operators_placed():
		pieces[op.pos] = op.dir
	return pieces


## True when `line` has `key` as a word of its own.
func _names_key(line: String, key: String) -> bool:
	var at: int = line.find(key)
	while at >= 0:
		var before: String = line.substr(at - 1, 1) if at > 0 else ""
		var after: String = line.substr(at + key.length(), 1)
		if not before.is_valid_identifier() and not after.is_valid_identifier():
			return true
		at = line.find(key, at + 1)
	return false


## THE LINES STAY TRUE: where the status line, written or spoken, names the
## turn key, R now turns the piece the line speaks of: the framed one for
## follow me's line, else the current one. (The key's own refusal names it
## too: it speaks of no piece.)
func _check_keys_line(board: Control, where: String) -> void:
	var key: String = KeyBindings.active().label(KeyBindings.ROTATE)
	var refusal: String = PlanLines.no_piece(key)[PlanLines.WHOLE]
	var target: Vector2i = board.call("_edit_target")
	for line: String in [_status_whole(board), _status_label_of(board).accessibility_name]:
		if line == refusal or not _names_key(line, key):
			continue
		var framed: bool = line.contains("framed") or line.begins_with("Follow me.")
		var meant: Vector2i = board.call("follow_frame_cell") if framed else board.call("get_selected_cell")
		_check(target != NO_CELL and target == meant, "%s: the line names %s, so %s turns the piece it speaks of (on %s; it would turn %s) ('%s')" % [where, key, key, str(meant), str(target), line])


## Presses the keys of `keys` ([keycode, name]) on a board where none may
## act: no piece changes, each says why exactly once, and the line is that
## refusal.
func _keys_refused(board: Control, keys: Array, where: String) -> void:
	for key: Array in keys:
		var stood: Dictionary = _pieces(board)
		var from: int = _announced.size()
		_key(key[0])
		await _frames(1)
		var refusal: String = "Move to a piece first, then press %s." % key[1]
		_check(_pieces(board) == stood, "%s, %s: no piece is changed (%s, were %s)" % [where, key[1], str(_pieces(board)), str(stood)])
		_check(_announced.slice(from) == PackedStringArray([refusal]), "%s, %s: it says why, once (%s)" % [where, key[1], str(_announced.slice(from))])
		_check(_status_whole(board) == refusal, "%s, %s: the line says it too ('%s')" % [where, key[1], _status_whole(board)])
		_check_keys_line(board, "%s, after %s" % [where, key[1]])


## THE KEYS' PIECE after other acts (the sceptic's cases on build 0.43.3): what
## the player did before does not give the keys a piece on another cell.
func _keys_after_acts() -> void:
	print("")
	print("--- the keys reach for no other piece, whatever came before ---")
	var observer: Vector2i = Vector2i(3, 3)
	var emitter: Vector2i = Vector2i(0, 0)
	# S_A: X on the piece the arrows are on, then R on the cell it emptied.
	var board: Control = _make_board({"level_number": 4})
	await _frames(3)
	var session: GameSession = _session_of(board)
	_check(session.grid.collectors[0].pos == observer and session.grid.sources[0].pos == emitter, "level 4: the Observer is on %s, the Emitter on %s" % [str(observer), str(emitter)])
	await _walk(board, Vector2i(1, 1))
	_key(KEY_ENTER)
	await _frames(1)
	await _arrows_to(board, Vector2i(2, 1))
	_key(KEY_ENTER)
	await _frames(1)
	await _arrows_to(board, Vector2i(1, 1))
	_check(session.get_operator(Vector2i(1, 1)) != null and session.get_operator(Vector2i(2, 1)) != null, "S_A: two Kins placed with Enter")
	_check_keys_line(board, "S_A, back on the first Kin")
	_key(KEY_X)
	await _frames(1)
	_check(session.get_operator(Vector2i(1, 1)) == null and session.get_operator(Vector2i(2, 1)) != null, "S_A: X takes the Kin the arrows are on")
	_check_keys_line(board, "S_A, after X")
	await _keys_refused(board, [[KEY_R, "R"]], "S_A, on the cell X has emptied")
	await _free_board(board)
	# S_B, S_B2: a hint whose second press frames an empty cell.
	for key: Array in [[KEY_X, "X"], [KEY_R, "R"]]:
		board = _make_board({"level_number": 4})
		await _frames(3)
		session = _session_of(board)
		var which: String = "S_B" if key[1] == "X" else "S_B2"
		await _walk(board, Vector2i(0, 1))
		await _arrows_to(board, Vector2i(0, 2))
		_key(KEY_ENTER)
		await _frames(1)
		await _arrows_to(board, Vector2i(3, 2))
		await _arrows_to(board, observer)
		_check(session.get_operator(Vector2i(0, 2)) != null, "%s: a Kin placed with Enter, the arrows on the Observer" % which)
		_key(KEY_H)
		await _frames(2)
		_check_keys_line(board, "%s, the first hint press" % which)
		if key[1] == "R":
			await _keys_refused(board, [key], "S_B2, on the Observer under the first hint press")
		var hint_line: String = ""
		for press: int in 3:
			if board.call("follow_frame_cell") == NO_CELL:
				_key(KEY_H)
				await _frames(2)
				hint_line = _status_whole(board)
		var framed: Vector2i = board.call("follow_frame_cell")
		_check(framed != NO_CELL and session.get_operator(framed) == null and board.call("_focused_cell") == observer, "%s: the hint frames an empty cell (%s), the cursor is on the Observer" % [which, str(framed)])
		_check_keys_line(board, "%s, the hint's frame" % which)
		await _keys_refused(board, [key], "%s, on the Observer under a hint that frames an empty cell" % which)
		# A hint's line is not written again for the cursor's sake.
		await _arrows_to(board, Vector2i(3, 2))
		_check(_status_whole(board) == hint_line and not hint_line.is_empty(), "%s: the arrows bring the hint's line back and leave it ('%s')" % [which, _status_whole(board)])
		await _free_board(board)
	# S_E: the focus off the board.
	board = _make_board({"level_number": 4})
	await _frames(3)
	session = _session_of(board)
	await _walk(board, Vector2i(1, 0))
	await _arrows_to(board, Vector2i(1, 1))
	_key(KEY_ENTER)
	await _frames(1)
	await _arrows_to(board, Vector2i(3, 1))
	await _arrows_to(board, observer)
	_key(KEY_TAB)
	await _frames(1)
	_check(session.get_operator(Vector2i(1, 1)) != null and board.call("_focused_cell") == NO_CELL, "S_E: Tab takes the focus off the board (%s)" % _focus_name(board))
	_check_keys_line(board, "S_E, the focus off the board")
	await _keys_refused(board, [[KEY_X, "X"], [KEY_R, "R"]], "S_E, the focus off the board")
	await _free_board(board)
	# The same from the piece itself: its line named R, and must not go on.
	board = _make_board({"level_number": 4})
	await _frames(3)
	session = _session_of(board)
	await _walk(board, Vector2i(1, 0))
	await _arrows_to(board, Vector2i(1, 1))
	_key(KEY_ENTER)
	await _frames(1)
	_check(_names_key(_status_whole(board), "R"), "S_E: the line of the Kin just placed names R ('%s')" % _status_whole(board))
	_check_keys_line(board, "S_E, a Kin placed with Enter")
	var quiet: int = _announced.size()
	_key(KEY_TAB)
	await _frames(1)
	_check(board.call("_focused_cell") == NO_CELL and not _names_key(_status_whole(board), "R"), "S_E: Tab from the Kin: the line names R no more ('%s')" % _status_whole(board))
	_check(_announced.size() == quiet, "S_E: and that is not said aloud (%s)" % str(_announced.slice(quiet)))
	_check_keys_line(board, "S_E, Tab from the Kin")
	await _keys_refused(board, [[KEY_R, "R"]], "S_E, Tab from the Kin")
	_key(KEY_TAB, true)
	await _frames(1)
	_check(board.call("_focused_cell") == Vector2i(1, 1) and _names_key(_status_whole(board), "R"), "S_E: Shift+Tab back onto the Kin: the line names R again ('%s')" % _status_whole(board))
	_check_keys_line(board, "S_E, back on the Kin")
	await _r_turns(board, Vector2i(1, 1), "S_E: and R turns it")
	await _free_board(board)
	# S_F: a click on a cell with no piece.
	board = _make_board({"level_number": 4})
	await _frames(3)
	session = _session_of(board)
	_click(_cell_center(board, Vector2i(1, 1)))
	await _frames(1)
	_check_keys_line(board, "S_F, a click that placed")
	_click(_cell_center(board, emitter))
	await _frames(1)
	_check(session.get_operator(Vector2i(1, 1)) != null and board.get("_cursor") == emitter, "S_F: a click placed a Kin, a click on the Emitter took the cursor there")
	_check_keys_line(board, "S_F, a click on the Emitter")
	await _keys_refused(board, [[KEY_X, "X"], [KEY_R, "R"]], "S_F, after a click on the Emitter")
	await _free_board(board)
	# S_D: a rewind. (A finished try on the save: no demo plays on level 12.)
	var stamina_before: Variant = _levels.get("rewind_stamina")
	_levels.set("rewind_stamina", RewindStamina.new())
	_saves.call("note_attempt", 12)
	board = _make_board({"level_number": 12})
	await _frames(3)
	if board.call("is_tutorial_open"):
		board.call("close_dialog")
	session = _session_of(board)
	var kin: Vector2i = Vector2i(1, 1)
	var observer_12: Vector2i = session.grid.collectors[0].pos
	await _walk(board, Vector2i(1, 2))
	await _arrows_to(board, kin)
	_key(KEY_ENTER)
	await _frames(1)
	for wave: int in 2:
		await _arrows_to(board, Vector2i(observer_12.x - 1, observer_12.y))
		await _arrows_to(board, observer_12)
		_key(KEY_ENTER)
		await _frames(2)
		var deadline: int = Time.get_ticks_msec() + 20000
		while (board.call("is_replaying") or not board.call("_can_edit")) and Time.get_ticks_msec() < deadline:
			board.call("skip_replay")
			await process_frame
		await _frames(3)
		_check_keys_line(board, "S_D, wave %d" % (wave + 2))
	session = _session_of(board)
	_check(session.turn_index == 2 and session.get_operator(kin) != null, "S_D: level 12, wave 3 with the Kin on %s (wave %d)" % [str(kin), session.turn_index + 1])
	await _arrows_to(board, kin)
	_key(KEY_ENTER)
	await _frames(1)
	await _arrows_to(board, Vector2i(1, 2))
	_check_keys_line(board, "S_D, the Kin turned, the arrows on an empty cell")
	_key(KEY_B)
	await _frames(3)
	session = _session_of(board)
	_check(session.turn_index == 1 and session.get_operator(kin) != null and board.call("_focused_cell") == Vector2i(1, 2), "S_D: B goes back to wave 2, the cursor stays on the empty cell (wave %d)" % (session.turn_index + 1))
	_check_keys_line(board, "S_D, after the rewind")
	await _keys_refused(board, [[KEY_X, "X"], [KEY_R, "R"]], "S_D, on an empty cell after a rewind")
	_check_no_errors("with keys after other acts")
	await _free_board(board)
	_levels.set("rewind_stamina", stamina_before)


## THE LINES STAY TRUE (S_C): the line names the turn key for a piece only
## while R turns that piece. The arrows leave it and come back; the line is
## written again without a word said aloud, and never over the level's cue.
func _keys_lines() -> void:
	print("")
	print("--- no line names R while R is refused ---")
	var board: Control = _make_board({"level_number": 4})
	await _frames(3)
	var kin: Vector2i = Vector2i(1, 1)
	var cue: String = _status_whole(board)
	await _walk(board, Vector2i(1, 0))
	await _arrows_to(board, kin)
	_check(cue.begins_with("New: ") and _status_whole(board) == cue, "level 4: the arrows leave the cue on the line ('%s')" % _status_whole(board))
	_key(KEY_ENTER)
	await _frames(1)
	_check(_status_whole(board).begins_with("Kin placed. Tap it or press R to turn."), "Enter places a Kin: its line names R ('%s')" % _status_whole(board))
	_check_keys_line(board, "S_C, placed with Enter")
	var quiet: int = _announced.size()
	await _arrows_to(board, Vector2i(2, 1))
	_check(_status_whole(board).begins_with("Tap the Kin to turn it.") and not _names_key(_status_whole(board), "R"), "one arrow to an empty cell: the line names R no more ('%s')" % _status_whole(board))
	_check(not _names_key(_status_label_of(board).accessibility_name, "R") and not _names_key(_status_label_of(board).accessibility_name, "X"), "nor does its spoken form name R or X ('%s')" % _status_label_of(board).accessibility_name)
	_check(_announced.size() == quiet, "the line is written again without a word said (%s)" % str(_announced.slice(quiet)))
	_check_keys_line(board, "S_C, one arrow away")
	await _keys_refused(board, [[KEY_R, "R"]], "S_C, one arrow away from the Kin")
	await _arrows_to(board, Vector2i(2, 2))
	_check(_status_whole(board).begins_with("Tap the Kin to turn it.") and not _names_key(_status_whole(board), "R"), "another arrow: the line that comes back names no R ('%s')" % _status_whole(board))
	_check_keys_line(board, "S_C, two arrows away")
	await _keys_refused(board, [[KEY_R, "R"]], "S_C, two arrows away from the Kin")
	await _arrows_to(board, Vector2i(1, 2))
	_check_keys_line(board, "S_C, on the way back")
	quiet = _announced.size()
	await _arrows_to(board, kin)
	_check(_status_whole(board).begins_with("Tap the Kin or press R to turn it."), "back on the Kin: the line names R again ('%s')" % _status_whole(board))
	_check(_names_key(_status_label_of(board).accessibility_name, "R") and _names_key(_status_label_of(board).accessibility_name, "X"), "and its spoken form names R and X ('%s')" % _status_label_of(board).accessibility_name)
	_check(_announced.size() == quiet, "again without a word said (%s)" % str(_announced.slice(quiet)))
	_check_keys_line(board, "S_C, back on the Kin")
	await _r_turns(board, kin, "S_C: R turns the Kin the arrows came back to")
	_check_keys_line(board, "S_C, after R")
	_check_no_errors("with lines that name the turn key")
	await _free_board(board)
	await _keys_which_piece()
	await _keys_focus_released()


## THE LINES STAY TRUE, WHICH PIECE: a plan line speaks of "the Kin" and of "it"
## only while that Kin is marked on the board, or is the only piece. Two Kins
## stood, none marked, and the line said "Tap the Kin to turn it."
func _keys_which_piece() -> void:
	print("")
	print("--- a line speaks of one piece only while it is marked ---")
	var board: Control = _make_board({"level_number": 4})
	await _frames(3)
	var first: Vector2i = Vector2i(1, 1)
	var second: Vector2i = Vector2i(2, 1)
	await _walk(board, first)
	_key(KEY_ENTER)
	await _frames(1)
	await _arrows_to(board, second)
	_check(_speaks_of_one(board), "one Kin stands, the cursor beside it: the line speaks of it ('%s')" % _status_whole(board))
	_key(KEY_ENTER)
	await _frames(1)
	_check(_pieces(board).size() == 2 and board.call("get_selected_cell") == second and board.call("cell_outline", second) == BoardMarks.OUTLINE_PIECE, "two Kins stand, the second has the current piece's line")
	await _arrows_to(board, first)
	_check(board.call("cell_outline", second) == BoardMarks.OUTLINE_NONE and not _speaks_of_one(board), "the arrows on the other Kin: no line of the unmarked one (%s, '%s')" % [str(board.call("_plan_forms")), _status_label_of(board).accessibility_name])
	await _arrows_to(board, second)
	_check(_speaks_of_one(board) and _status_whole(board).begins_with("Tap the Kin or press R to turn it."), "back on the current one: the line speaks of it again ('%s')" % _status_whole(board))
	var quiet: int = _announced.size()
	await _arrows_to(board, Vector2i(2, 2))
	_check(board.call("cell_outline", first) == BoardMarks.OUTLINE_NONE and board.call("cell_outline", second) == BoardMarks.OUTLINE_NONE, "one arrow to an empty cell: no Kin is marked")
	_check(not _speaks_of_one(board), "and no form of the line speaks of one (%s, '%s')" % [str(board.call("_plan_forms")), _status_label_of(board).accessibility_name])
	_check(_announced.size() == quiet, "the line is written again without a word said (%s)" % str(_announced.slice(quiet)))
	# The current one touched with a pointer: it is not marked for that once
	# the arrows are away.
	_click(_cell_center(board, second))
	await _frames(1)
	_check(_speaks_of_one(board) and board.call("get_selected_cell") == second, "a click turns the second Kin: the line speaks of it ('%s')" % _status_whole(board))
	await _arrows_to(board, Vector2i(2, 2))
	_check(not _speaks_of_one(board), "an arrow away after the click: no form speaks of it (%s, '%s')" % [str(board.call("_plan_forms")), _status_label_of(board).accessibility_name])
	_check_no_errors("with two Kins and none marked")
	await _free_board(board)


## True when the line on screen, one of its forms or its spoken form means one
## piece that stands ("Tap the Kin", "Tap it", "Tap to turn").
func _speaks_of_one(board: Control) -> bool:
	var lines: PackedStringArray = board.call("_plan_forms")
	lines.append_array(PackedStringArray([_status_whole(board), _status_label_of(board).accessibility_name]))
	for line: String in lines:
		if line.contains("Tap the Kin") or line.contains("Tap it") or line.contains("Tap to turn") or line.contains("Tap or press"):
			return true
	return false


## THE LINES STAY TRUE: the focus is released and nothing takes it (the web
## addon does so when Tab leaves the page): no signal of a new owner comes, and
## R and X are refused all the same.
func _keys_focus_released() -> void:
	print("")
	print("--- the focus released: nothing names R and X ---")
	var board: Control = _make_board({"level_number": 4})
	await _frames(3)
	var kin: Vector2i = Vector2i(1, 1)
	await _walk(board, kin)
	_key(KEY_ENTER)
	await _frames(1)
	_check(_names_key(_status_whole(board), "R") and _follow_cell_text(board, kin).contains(KEYS_WORDS), "a Kin placed: its line and its description name the keys")
	var quiet: int = _announced.size()
	board.get_viewport().gui_release_focus()
	await _frames(2)
	var spoken: String = _status_label_of(board).accessibility_name
	_check(_focus_name(board) == "none" and not _names_key(_status_whole(board), "R") and not _names_key(spoken, "R") and not _names_key(spoken, "X"), "the focus released: the line names neither ('%s', '%s')" % [_status_whole(board), spoken])
	_check(not _follow_cell_text(board, kin).contains(KEYS_WORDS), "nor does what the Kin says ('%s')" % _follow_cell_text(board, kin))
	_check(_announced.size() == quiet, "without a word said (%s)" % str(_announced.slice(quiet)))
	await _keys_refused(board, [[KEY_R, "R"], [KEY_X, "X"]], "the focus released")
	_check_no_errors("with the focus released")
	await _free_board(board)


## A POINTER KEEPS ITS PIECE: the cursor and the focus go where the pointer's
## piece goes, as no walk, so R turns the piece a click placed, a drag moved
## and a slide from the tray placed. Real mouse events.
func _keys_pointer() -> void:
	print("")
	print("--- R turns the piece the pointer has just put down ---")
	var board: Control = _make_board({"level_number": 4})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var first: Vector2i = Vector2i(1, 1)
	var dropped: Vector2i = Vector2i(2, 2)
	var slid: Vector2i = Vector2i(3, 1)
	# The arrows have been somewhere else.
	await _walk(board, Vector2i(1, 0))
	await _arrows_to(board, Vector2i(2, 0))
	# A click.
	_click(_cell_center(board, first))
	await _frames(1)
	_check(session.get_operator(first) != null and board.get("_cursor") == first and board.call("_focused_cell") == first and not bool(board.get("_cursor_walked")),
		"a click places a Kin on %s: the cursor and the focus are there, as no walk" % str(first))
	_check_keys_line(board, "a click that placed")
	await _r_turns(board, first, "R after a click turns the piece just placed")
	_check_keys_line(board, "R after a click")
	# A drag.
	var from_at: Vector2 = _cell_center(board, first)
	var to_at: Vector2 = _cell_center(board, dropped)
	_mouse(MOUSE_BUTTON_LEFT, true, from_at)
	_mouse_move(from_at + Vector2(40, 0), true)
	_mouse_move(to_at, true)
	_mouse(MOUSE_BUTTON_LEFT, false, to_at)
	await _frames(1)
	_check(session.get_operator(first) == null and session.get_operator(dropped) != null, "a drag moves the Kin to %s" % str(dropped))
	_check(board.get("_cursor") == dropped and board.call("_focused_cell") == dropped and not bool(board.get("_cursor_walked")),
		"the cursor and the focus go with it, as no walk (cursor %s, focus %s)" % [str(board.get("_cursor")), str(board.call("_focused_cell"))])
	_check(_status_whole(board).begins_with("Kin moved."), "the drag's line stands ('%s')" % _status_whole(board))
	_check_keys_line(board, "a drag")
	await _r_turns(board, dropped, "R after a drag turns the piece just moved")
	_check_keys_line(board, "R after a drag")
	# A slide from the tray.
	var tray: Control = board.get_node("HUD").get("operator_tray") as Control
	var tile: Control = tray.get_node("AdderButton") as Control
	_slide(tile.get_global_rect().get_center(), _cell_center(board, slid))
	await _frames(1)
	_check(session.get_operator(slid) != null, "a slide from the tray places a Kin on %s" % str(slid))
	_check(board.get("_cursor") == slid and board.call("_focused_cell") == slid and not bool(board.get("_cursor_walked")),
		"the cursor and the focus go to it, as no walk (cursor %s, focus %s)" % [str(board.get("_cursor")), _focus_name(board)])
	_check(_status_whole(board).begins_with("Kin placed. Tap it or press R to turn."), "its line names R ('%s')" % _status_whole(board))
	_check_keys_line(board, "a slide from the tray")
	await _r_turns(board, slid, "R after a slide from the tray turns the piece just placed")
	# A slide that is refused takes the cursor nowhere.
	_slide(tile.get_global_rect().get_center(), _cell_center(board, session.grid.collectors[0].pos))
	await _frames(1)
	_check(board.get("_cursor") == slid, "a slide onto the Observer is refused and leaves the cursor (%s)" % str(board.get("_cursor")))
	_check_keys_line(board, "a refused slide")
	_check_no_errors("with keys after a pointer")
	await _free_board(board)


## A KEY THAT DOES NOTHING SAYS WHY (GameBoard, ACCESSIBILITY): what the status
## line writes for it is announced too, once: the turn and the remove key with
## no piece to act on, and a look at a cell Confirm cannot act on, which says
## the cell's name and all that is known of it.
func _test_silent_keys() -> void:
	print("")
	print("--- a key that does nothing says why ---")
	var board: Control = _make_board({"level_number": 4})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var emitter: Vector2i = session.grid.sources[0].pos
	var barrier: Vector2i = NO_CELL
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			if session.grid.cell_kind(Vector2i(x, y)) == GameTypes.CellKind.WALL:
				barrier = Vector2i(x, y)
	_grid_cell(board, _free_cells(session, 1)[0]).grab_focus()
	for key: Array in [[KEY_X, "X"], [KEY_R, "R"]]:
		var from: int = _announced.size()
		_key(key[0])
		await _frames(1)
		_check(_announced.slice(from) == PackedStringArray(["Move to a piece first, then press %s." % key[1]]), "%s with no piece says so once (%s)" % [key[1], str(_announced.slice(from))])
	# Soon after two arrows: the cell the cursor has reached is still waiting
	# to be said (CURSOR SPEECH), and must not be lost to it.
	CursorSpeech.web_override = 1
	board.set_process(false)
	_grid_cell(board, Vector2i(0, 0)).grab_focus()
	board.call("_process", 1.0)
	var walked_from: int = _announced.size()
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	var reached: Control = _grid_cell(board, board.get("_cursor"))
	_key(KEY_X)
	_check(_announced.slice(walked_from).size() == 3 and _announced[-2] == reached.accessibility_name and _announced[-1] == "Move to a piece first, then press X.",
		"X soon after two arrows: the cell reached, then why X does nothing (%s)" % str(_announced.slice(walked_from)))
	board.set_process(true)
	CursorSpeech.web_override = -1
	# Nothing picked: Confirm on an empty cell says how to go on.
	_unarm(board)
	board.call("_update_all_cell_a11y")
	var free: Vector2i = _free_cells(session, 1)[0]
	_grid_cell(board, free).grab_focus()
	var before: int = _announced.size()
	_key(KEY_ENTER)
	await _frames(1)
	var said: PackedStringArray = _announced.slice(before)
	_check(said.size() == 1 and said[0].begins_with("Empty cell, row %d, column %d. " % [free.y + 1, free.x + 1]) and said[0].ends_with("then Enter to place it here."),
		"Enter on an empty cell with nothing picked says how to go on (%s)" % str(said))
	# None left: Confirm on an Emitter or a Barrier is a look.
	for cell: Vector2i in _free_cells(session, 9):
		if session.stock_remaining(GameTypes.OpType.ADDER) > 0:
			board.call("place_operator_at", cell, GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT)
	_check(session.stock_remaining(GameTypes.OpType.ADDER) == 0 and barrier != NO_CELL, "level 4: every Kin placed, and it has a Barrier")
	for look: Array in [[emitter, "Amplitude Emitter facing ", "Particles pass over it. No piece can be placed here."], [barrier, "Barrier, row ", "A Barrier: a particle that runs into it is lost."]]:
		var pos: Vector2i = look[0]
		_grid_cell(board, pos).grab_focus()
		before = _announced.size()
		_key(KEY_ENTER)
		await _frames(1)
		said = _announced.slice(before)
		_check(said.size() == 1 and said[0].begins_with(look[1]) and said[0].contains(", row %d, column %d. " % [pos.y + 1, pos.x + 1]) and said[0].contains(look[2]) and not said[0].contains(".."),
			"Enter there says what stands there (%s)" % str(said))
	# A piece dropped off the board.
	var piece: Vector2i = (session.operators_placed()[0] as OperatorBase).pos
	var from_at: Vector2 = _cell_center(board, piece)
	_mouse(MOUSE_BUTTON_LEFT, true, from_at)
	_mouse_move(from_at + Vector2(40, 0), true)
	_mouse_move(Vector2(2, 2), true)
	before = _announced.size()
	_mouse(MOUSE_BUTTON_LEFT, false, Vector2(2, 2))
	await _frames(1)
	_check(_announced.slice(before) == PackedStringArray(["Drop it on an empty cell."]), "a piece dropped off the board: said once (%s)" % str(_announced.slice(before)))
	_check_no_errors("with keys that do nothing")
	await _free_board(board)
	# A look says nothing twice: an Emitter that is silent this wave, one that
	# sends, and (with a hold) a ready Observer, whose name says how to pulse.
	board = _make_board({"level_number": 45})
	await _frames(3)
	session = _session_of(board)
	_unarm(board)
	for i: int in session.grid.sources.size():
		var source: Vector2i = session.grid.sources[i].pos
		_grid_cell(board, source).grab_focus()
		before = _announced.size()
		_key(KEY_ENTER)
		await _frames(1)
		var heard: String = _announced[-1]
		_check(_announced.size() == before + 1 and heard.count("mits ") == 1 and not heard.contains("when you pulse") and heard.ends_with("Particles pass over it. No piece can be placed here."),
			"level 45, E%d (%d now): said once ('%s')" % [i + 1, session.get_wave_preview(true)[i]["count"], heard])
	# Nothing in hand on an empty cell: the keys of this level's pieces only.
	_grid_cell(board, _free_cells(session, 1)[0]).grab_focus()
	board.call("arm_operator", -1)
	var keys: PackedStringArray = PackedStringArray()
	for type: int in GameTypes.OP_TYPE_COUNT:
		if session.stock_remaining(type) > 0:
			keys.append(str(type + 1))
	_key(KEY_ENTER)
	_check(keys.size() in [2, 3] and _announced[-1].contains("Press %s to arm a piece, then Enter to place it here." % I18n.join_list(keys, "or")), "level 45 has the keys %s ('%s')" % [str(keys), _announced[-1]])
	# None left, as in most later waves: no piece to choose in the tray.
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		while session.stock_remaining(op_type) > 0:
			board.call("place_operator_at", _free_cells(session, 1)[0], op_type, GameTypes.DIR_RIGHT)
	_unarm(board)
	_grid_cell(board, _free_cells(session, 1)[0]).grab_focus()
	_key(KEY_ENTER)
	await _frames(1)
	_check(_announced[-1].ends_with(". No piece left. Tap a placed piece until it is gone. Press X on a placed piece to take it back."), "level 45, all placed: an empty cell says so ('%s')" % _announced[-1])
	await _free_board(board)
	board = _make_board({"level_number": 11})
	await _frames(3)
	session = _session_of(board)
	while session.stock_remaining(GameTypes.OpType.ADDER) > 0:
		board.call("place_operator_at", _free_cells(session, 1)[0], GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT)
	_unarm(board)
	_grid_cell(board, _free_cells(session, 1)[0]).grab_focus()
	_key(KEY_ENTER)
	await _frames(1)
	_check(_announced[-1].ends_with(". No Kin left. Tap a placed Kin until it is gone. Press X on a placed Kin to take it back."), "level 11, one kind of piece: by its name ('%s')" % _announced[-1])
	await _free_board(board)
	board = _make_board({"level_number": 1})
	await _frames(3)
	board.call("play_solution_step")
	var zone: Vector2i = _session_of(board).grid.collectors[0].pos
	before = _announced.size()
	board.call("_write_cell", zone)
	var ready_name: String = _grid_cell(board, zone).accessibility_name
	_check(ready_name.ends_with("Ready: tap or press Enter to pulse.") and not _grid_cell(board, zone).accessibility_description.contains("to pulse"), "a ready Observer says how to pulse once ('%s' '%s')" % [ready_name, _grid_cell(board, zone).accessibility_description])
	board.call("restart_level")
	await _frames(2)
	board.call("place_operator_at", _free_cells(_session_of(board), 1)[0], GameTypes.OpType.ADDER, GameTypes.DIR_UP)
	_check(_grid_cell(board, zone).accessibility_description.ends_with("Tap it or press Enter to pulse."), "one that is not says it too, after what it needs ('%s')" % _grid_cell(board, zone).accessibility_description)
	_check_no_errors("with looks at cells")
	await _free_board(board)


## THE HINT BUTTON'S OWN HINT: the level's written hint is part of the button's
## description exactly where a first press of Hint would write it, wave by wave
## (HintPlanner.TEXT_WAVES), also after a pulse, a rewind, a restart and on a
## board that is reopened, and never during a pulse.
func _test_hint_note_waves() -> void:
	print("")
	print("--- on the web the Hint button's description waits for a quiet hand ---")
	var slow: Control = _make_board({"level_number": 24})
	await _frames(3)
	slow.call("close_dialog")
	await _frames(2)
	slow.set_process(false)
	slow.set("hint_note_quiet", 0.4)
	var had: bool = _hint_note_in(slow)
	slow.call("play_solution_step")
	slow.call("_process", 0.2)
	_check(had and _hint_note_in(slow), "0.2 s after an edit no hint plan was made yet")
	slow.call("_process", 0.25)
	_check(not _hint_note_in(slow), "after 0.4 s of quiet the description follows the board")
	await _free_board(slow)
	print("")
	print("--- the Hint button's description follows the wave ---")
	for n: int in [1, 11, 14, 24, 26]:
		var board: Control = _make_board({"level_number": n})
		await _frames(3)
		board.call("close_dialog")
		await _frames(2)
		var session: GameSession = _session_of(board)
		var last: int = session.turns_total
		for wave: int in range(1, last + 1):
			_hint_note_as_pressed(board, "level %d, wave %d as it opens" % [n, wave])
			if n == 24 or n == 26:
				_check(_hint_note_in(board) == (wave == (1 if n == 24 else 2)), "level %d, wave %d: its text is about wave %d only ('%s')" % [n, wave, 1 if n == 24 else 2, _hint_button_says(board)])
			if n == 24 and wave == 2:
				var again: Control = _make_board({"level_number": n, "resume": board.call("get_resume_state")})
				await _frames(3)
				_check(_session_of(again).turn_index == 1 and not _hint_note_in(again), "level 24 reopened on wave 2: not wave 1's hint ('%s')" % _hint_button_says(again))
				await _free_board(again)
				_events.set("current_session", session)
				_events.set("current_board", board)
			board.call("play_solution_step")
			await _frames(2)
			_hint_note_as_pressed(board, "level %d, wave %d as stored" % [n, wave])
			if wave == last:
				break
			_check(board.call("start_pulse"), "level %d: wave %d is sent" % [n, wave])
			_check(not _hint_note_in(board), "level %d: no hint text during the pulse of wave %d" % [n, wave])
			board.call("skip_replay")
			await _frames(2)
		if n == 24:
			_levels.set("rewind_stamina", RewindStamina.new())
			board.call("restart_level")
			await _frames(2)
			_check(_hint_note_in(board), "level 24 restarted: wave 1's hint is back ('%s')" % _hint_button_says(board))
			board.call("play_solution_step")
			board.call("start_pulse")
			board.call("skip_replay")
			await _frames(2)
			_check(board.call("rewind"), "level 24: back to wave 1")
			session = _session_of(board)
			for op: OperatorBase in session.operators_placed():
				board.call("remove_operator_at", op.pos)
			await _frames(2)
			_check(session.turn_index == 0 and _hint_note_in(board), "level 24 rewound, its Kin taken back: wave 1's hint is back ('%s')" % _hint_button_says(board))
		await _free_board(board)
	_check_no_errors("with the Hint button's description")


func _hint_button_says(board: Control) -> String:
	return ((board.get("_hud") as Control).get("hint_button") as Button).accessibility_description


func _hint_note_in(board: Control) -> bool:
	return _hint_button_says(board).contains(str(board.call("_level_hint_text")))


## The description has the level's hint exactly when the first press says it.
func _hint_note_as_pressed(board: Control, when: String) -> void:
	var noted: bool = _hint_note_in(board)
	board.call("show_hint")
	var says: bool = bool((board.call("_hint_words") as Dictionary)["own"])
	board.call("hide_hint")
	_check(noted == says, "%s: the description %s the level's hint, the first press %s" % [when, "has" if noted else "leaves out", "says it" if says else "does not"])


## WHAT A CELL SAYS during a pulse and under the end banner: what it is and what
## it holds, but nothing of what Confirm and the other keys do while planning.
func _test_cells_in_replay() -> void:
	print("")
	print("--- a cell says nothing of planning during a pulse (level 15) ---")
	var board: Control = _make_board({"level_number": 15})
	await _frames(3)
	board.call("close_dialog")
	await _frames(2)
	var session: GameSession = _session_of(board)
	board.set_process(false)
	board.call("play_solution_step")
	board.call("_process", 0.01)
	_check(not _planning_words(board).is_empty(), "while planning the cells say what the keys do")
	var last: int = session.turns_total
	for wave: int in range(1, last + 1):
		_check(board.call("start_pulse"), "wave %d is sent" % wave)
		_check(_planning_words(board).is_empty(), "wave %d, the pulse starts: no planning act (%s)" % [wave, str(_planning_words(board))])
		var guard: int = 0
		var wrong: PackedStringArray = PackedStringArray()
		while board.get("_replaying") and guard < 2000:
			guard += 1
			for pos: Vector2i in [Vector2i.ZERO, session.grid.collectors[0].pos, _free_cells(session, 1)[0]] as Array[Vector2i]:
				_grid_cell(board, pos).grab_focus()
			for text: String in _planning_words(board):
				if not wrong.has(text):
					wrong.append(text)
			_check_role_kept(board, session)
			board.call("_process", 0.05)
			if session.phase == GameSession.PHASE_PLAN:
				break
		_check(guard > 3 and wrong.is_empty(), "wave %d, while it plays: no planning act (%s)" % [wave, str(wrong)])
		if wave < last:
			_check(not _planning_words(board).is_empty(), "wave %d can be planned: the cells say what the keys do again" % (wave + 1))
			board.call("play_solution_step")
	_check(board.call("is_ending") and _planning_words(board).is_empty(), "under the end banner: no planning act (%s)" % str(_planning_words(board)))
	_check(_grid_cell(board, session.grid.collectors[0].pos).accessibility_description.length() > 0, "the Observer still says what it holds")
	_check_no_errors("with cells during a pulse")
	await _free_board(board)


## An Emitter with no particle on it keeps what it is for.
func _check_role_kept(board: Control, session: GameSession) -> void:
	for source: LevelData.SourceDef in session.grid.sources:
		var says: String = _grid_cell(board, source.pos).accessibility_description
		if not says.contains("Particles pass over it."):
			_check(false, "the Emitter still says what a stream does there ('%s')" % says)


## The cells' names and descriptions that name an act of planning.
func _planning_words(board: Control) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var cells: Dictionary = board.get("_cells")
	for pos: Vector2i in cells:
		var says: String = "%s. %s" % [_grid_cell(board, pos).accessibility_name, _grid_cell(board, pos).accessibility_description]
		for word: String in ["Press ", "press ", "Tap ", "turns it", "to pulse"]:
			if says.contains(word):
				out.append("%s: %s" % [str(pos), says])
				break
	return out


## RETRY: an Observer says "Tap it or press Enter to pulse." only where the tap
## is taken: not on the empty board of a level that counts pieces.
func _test_empty_board_observer() -> void:
	print("")
	print("--- an Observer promises no pulse that is refused ---")
	var board: Control = _make_board({"level_number": 1})
	await _frames(3)
	board.call("close_dialog")
	await _frames(2)
	var session: GameSession = _session_of(board)
	var cell: Control = _grid_cell(board, session.grid.collectors[0].pos)
	_check(not cell.accessibility_description.contains("to pulse") and cell.accessibility_description.begins_with("Needs 2 in total"), "level 1, empty: what it needs, no pulse ('%s')" % cell.accessibility_description)
	cell.grab_focus()
	_key(KEY_ENTER)
	await _frames(1)
	_check(not board.get("_replaying") and _last_announcement == "Place a Kin first.", "Enter there is refused ('%s')" % _last_announcement)
	var free: Vector2i = _free_cells(session, 1)[0]
	_check(board.call("place_operator_at", free, GameTypes.OpType.ADDER, GameTypes.DIR_UP) and not board.call("board_ready"), "a Kin that does not win yet")
	_check(cell.accessibility_description.ends_with("Tap it or press Enter to pulse."), "with a piece: how to pulse ('%s')" % cell.accessibility_description)
	board.call("remove_operator_at", free)
	_check(not cell.accessibility_description.contains("to pulse"), "taken back: no pulse again ('%s')" % cell.accessibility_description)
	await _free_board(board)
	# A score level pulses an empty board too.
	board = _make_board({"level_number": 11})
	await _frames(3)
	board.call("close_dialog")
	await _frames(2)
	cell = _grid_cell(board, _session_of(board).grid.collectors[0].pos)
	_check(cell.accessibility_description.ends_with("Tap it or press Enter to pulse."), "level 11, empty: how to pulse ('%s')" % cell.accessibility_description)
	_check_no_errors("with an Observer on an empty board")
	await _free_board(board)


## The name of the cell the cursor is on, as the place line says it.
func _place_line(board: Control) -> String:
	var cell: Control = _grid_cell(board, board.get("_cursor"))
	return "You are here: %s." % cell.accessibility_name.trim_suffix(".")


## THE PLACE LINE (GameBoard, CURSOR SPEECH): on the web, whenever the game
## itself puts the focus on a cell, it says which cell that is, last and once;
## where the focus stays, after a finger, and off the web it says nothing.
func _test_cursor_place() -> void:
	print("")
	print("--- the place line: the game says where it put the cursor ---")
	CursorSpeech.web_override = 1
	# A level that opens onto the board (level 2).
	var from: int = _announced.size()
	var board: Control = _make_board({"level_number": 2})
	await _frames(3)
	var said: PackedStringArray = _announced.slice(from)
	_check(said.count(_place_line(board)) == 1 and said[said.size() - 1] == _place_line(board) and said[0] == "Level 2: Downstream.",
		"a level opens: its name first, the cursor's cell last (%s)" % str(said))
	# The third hint press takes the cursor to its cell.
	_grid_cell(board, Vector2i(0, 0)).grab_focus()
	board.call("show_hint")
	from = _announced.size()
	board.call("show_hint")
	await _frames(1)
	_check(_announced.size() == from + 1, "the second hint press leaves the cursor: no place line (%s)" % str(_announced.slice(from)))
	from = _announced.size()
	board.call("show_hint")
	await _frames(1)
	said = _announced.slice(from)
	_check(board.get("_cursor") != Vector2i.ZERO and said.size() == 2 and said[0].begins_with("Hint: ") and said[1] == _place_line(board),
		"the third one moves it and says so (%s)" % str(said))
	from = _announced.size()
	_key(KEY_ESCAPE)
	await _frames(1)
	_check(_announced.slice(from) == PackedStringArray(["Hint hidden."]), "Escape hides the hint, the cursor stays: no place line (%s)" % str(_announced.slice(from)))
	board.call("show_hint")
	(board.get_node("HUD").get("hint_button") as Button).grab_focus()
	from = _announced.size()
	_key(KEY_ESCAPE)
	await _frames(1)
	said = _announced.slice(from)
	_check(said == PackedStringArray(["Hint hidden.", _place_line(board)]), "from a button the focus comes back to the board: it says where (%s)" % str(said))
	# A piece picked with its key from a button of the HUD.
	(board.get_node("HUD").get("hint_button") as Button).grab_focus()
	_unarm(board)
	from = _announced.size()
	_key(KEY_1)
	await _frames(1)
	said = _announced.slice(from)
	_check(said.size() == 2 and said[1] == _place_line(board), "a key arms from a button and goes to the board: it says where (%s)" % str(said))
	# The lesson, opened and closed.
	board.call("request_tutorial", &"key")
	await _frames(2)
	from = _announced.size()
	_key(KEY_ESCAPE)
	await _frames(1)
	said = _announced.slice(from)
	_check(said.size() == 2 and said[0].begins_with("Tutorial closed. ") and said[1] == _place_line(board), "the lesson closes: it says where (%s)" % str(said))
	# A finger or the mouse on a cell needs no words.
	from = _announced.size()
	_click(_cell_center(board, Vector2i(0, 1)))
	await _frames(1)
	_check(board.get("_cursor") == Vector2i(0, 1) and not str(_announced.slice(from)).contains("You are here"), "a tap says no place (%s)" % str(_announced.slice(from)))
	# A restart.
	from = _announced.size()
	_key(KEY_F5)
	await _frames(2)
	said = _announced.slice(from)
	_check(said.size() > 0 and said[said.size() - 1] == _place_line(board), "a restart says where (%s)" % str(said))
	# Off the web Godot reads the focused cell itself.
	CursorSpeech.web_override = 0
	from = _announced.size()
	_key(KEY_F5)
	await _frames(2)
	_check(not str(_announced.slice(from)).contains("You are here"), "off the web no place line (%s)" % str(_announced.slice(from)))
	_check_no_errors("with the place line")
	await _free_board(board)
	# FOLLOW ME: the demo's start takes the cursor to its first step.
	CursorSpeech.web_override = 1
	_saves.call("record_result", 14, 0, 0)
	board = _make_board({"level_number": 14})
	await _frames(3)
	board.set_process(false)
	board.set("_follow_on", true)
	board.call("_follow_begin_wave")
	_grid_cell(board, Vector2i.ZERO).grab_focus()
	board.call("_process", 0.3)
	from = _announced.size()
	board.call("_follow_start")
	await _frames(1)
	said = _announced.slice(from)
	_check(board.get("_cursor") != Vector2i.ZERO and said.size() == 2 and said[0].begins_with("Follow me. ") and said[1] == _place_line(board), "the demo says where its first step is (%s)" % str(said))
	from = _announced.size()
	board.call("_follow_start")
	await _frames(1)
	_check(_announced.size() == from + 1, "with the cursor there already it does not (%s)" % str(_announced.slice(from)))
	CursorSpeech.web_override = -1
	_check_no_errors("with the demo's place line")
	await _free_board(board)


## The board opened again (Settings, a turn of the window, a language) keeps
## the cursor where the player left it, and what the keys act on.
func _test_cursor_resumed() -> void:
	print("")
	print("--- a board opened again keeps the cursor ---")
	CursorSpeech.web_override = 1
	var board: Control = _make_board({"level_number": 4})
	await _frames(3)
	board.call("place_operator_at", Vector2i(1, 1), GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT)
	board.call("place_operator_at", Vector2i(1, 0), GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT)
	_grid_cell(board, Vector2i(0, 1)).grab_focus()
	_key(KEY_RIGHT)
	_check(board.get("_cursor") == Vector2i(1, 1), "the keys walked to a piece (%s)" % str(board.get("_cursor")))
	var state: Dictionary = board.call("get_resume_state")
	await _free_board(board)
	var from: int = _announced.size()
	board = _make_board({"level_number": 4, "resume": state})
	await _frames(3)
	var said: PackedStringArray = _announced.slice(from)
	_check(root.gui_get_focus_owner() == _grid_cell(board, Vector2i(1, 1)), "the focus is on that cell again (%s)" % str(board.get("_cursor")))
	_check(said == PackedStringArray(["Level 4: Detour.", _place_line(board)]), "and the board says so (%s)" % str(said))
	_key(KEY_R)
	var session: GameSession = _session_of(board)
	_check(session.get_operator(Vector2i(1, 1)).dir == GameTypes.DIR_DOWN and session.get_operator(Vector2i(1, 0)).dir == GameTypes.DIR_RIGHT,
		"R still turns the piece the keys had walked to")
	await _free_board(board)
	# Also with a hint at its last press on screen, which had moved it when it
	# was asked for.
	board = _make_board({"level_number": 4})
	await _frames(3)
	for press: int in 3:
		board.call("show_hint")
	var hinted: Vector2i = board.get("_cursor")
	_key(KEY_DOWN if hinted.y == 0 else KEY_UP)
	var left_at: Vector2i = board.get("_cursor")
	var hint_state: Dictionary = board.call("get_resume_state")
	await _free_board(board)
	board = _make_board({"level_number": 4, "resume": hint_state})
	await _frames(3)
	_check(left_at != hinted and bool(board.call("is_hint_visible")) and board.get("_cursor") == left_at, "with a hint on screen too (%s, was %s, the hint's %s)" % [str(board.get("_cursor")), str(left_at), str(hinted)])
	await _free_board(board)
	# A later wave: its countdown runs on, and is said (nothing else would,
	# until its last ten seconds); after a rewind to one it starts anew.
	_levels.set("rewind_stamina", RewindStamina.new())
	board = _make_board({"level_number": 45})
	await _frames(3)
	for wave: int in 2:
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
		await _frames(2)
	from = _announced.size()
	_check(bool(board.call("rewind", false)), "level 45: back to wave 2")
	await _frames(2)
	said = _announced.slice(from)
	_check(said.size() == 2 and said[0].begins_with("Rewound to wave 2 of 3.") and said[1] == "Auto-pulse in 50 seconds.", "level 45: then its countdown (%s)" % str(said))
	(board.get("_pacer") as Object).call("step", 0.2)
	state = board.call("get_resume_state")
	(state["timing"] as Dictionary)["countdown_elapsed"] = 28.0
	await _free_board(board)
	from = _announced.size()
	board = _make_board({"level_number": 45, "resume": state})
	await _frames(3)
	said = _announced.slice(from)
	_check(said.size() == 3 and said[0].begins_with("Level 45: Echo. Wave 2 of 3.") and said[1] == "Auto-pulse in 22 seconds." and said[2] == _place_line(board), "level 45, wave 2 opened again: the name, what is left of its countdown, the place (%s)" % str(said))
	# Wave 1 opened again has less than its countdown: what is left, not a length.
	var fresh: Control = _make_board({"level_number": 45})
	await _frames(3)
	var early: Dictionary = fresh.call("get_resume_state")
	(early["timing"] as Dictionary)["countdown_elapsed"] = 28.0
	await _free_board(fresh)
	from = _announced.size()
	fresh = _make_board({"level_number": 45, "resume": early})
	await _frames(3)
	var reopened: PackedStringArray = _announced.slice(from)
	_check(str(reopened).contains("Auto-pulse in 22 seconds. Pulse earlier") and not str(reopened).contains("countdown is"), "level 45, wave 1 opened again: what is left of its countdown (%s)" % str(reopened))
	await _free_board(fresh)
	# With a hint on screen the clock waits: it is said when that has gone, once.
	board.call("show_hint")
	state = board.call("get_resume_state")
	await _free_board(board)
	from = _announced.size()
	board = _make_board({"level_number": 45, "resume": state})
	await _frames(3)
	var pacer: Node = board.get("_pacer") as Node
	pacer.set_process(false)
	pacer.call("step", 0.1)
	_check(bool(board.call("is_hint_visible")) and not str(_announced.slice(from)).contains("Auto-pulse in"), "level 45, wave 2 opened again with a hint: its clock waits, and nothing is said of it (%s)" % str(_announced.slice(from)))
	board.call("hide_hint")
	from = _announced.size()
	pacer.call("step", 0.1)
	pacer.call("step", 0.1)
	_check(_announced.slice(from) == PackedStringArray(["Auto-pulse in 22 seconds."]), "and when the hint has gone, what is left of it, once (%s)" % str(_announced.slice(from)))
	await _free_board(board)
	# A pulse sent before that needs no word of it.
	board = _make_board({"level_number": 45, "resume": state})
	await _frames(3)
	pacer = board.get("_pacer") as Node
	pacer.set_process(false)
	from = _announced.size()
	board.call("start_pulse")
	pacer.call("step", 0.1)
	_check(not str(_announced.slice(from)).contains("Auto-pulse in"), "a pulse leaves it unsaid (%s)" % str(_announced.slice(from)))
	await _free_board(board)
	# What a state cannot give is the usual start.
	for wrong: Variant in [null, [99, 0], [1], "1,1", [0.5, "x"], Vector2i(-1, -1)]:
		state["cursor"] = wrong
		board = _make_board({"level_number": 4, "resume": state})
		await _frames(2)
		_check(board.get("_cursor") == board.call("_default_cursor"), "a cursor of %s opens on the usual cell (%s)" % [str(wrong), str(board.get("_cursor"))])
		await _free_board(board)
	CursorSpeech.web_override = -1
	_check_no_errors("with the cursor resumed")


## The Restart key does what the Restart button does, wherever the button can
## be pressed: while a wave is planned, during a pulse, under the end banner
## and with a rewind held. Behind an open lesson the pointer can't reach the
## button, and the key does nothing either.
func _test_restart_key() -> void:
	print("")
	print("--- the Restart key does what the button does ---")
	for state: String in ["plan", "pulse", "banner", "held rewind", "lesson"]:
		var logs: Array[Array] = []
		for way: String in ["button", "key"]:
			var board: Control = _make_board({"level_number": 30})
			await _frames(3)
			board.call("close_dialog")
			board.call("play_solution_step")
			if state == "held rewind":
				board.call("start_pulse")
				board.call("skip_replay")
				await _frames(1)
				_send_key(KEY_B, true)
			elif state == "pulse":
				board.call("start_pulse")
			elif state == "banner":
				for wave: int in 3:
					board.call("start_pulse")
					board.call("skip_replay")
				await _frames(1)
			elif state == "lesson":
				board.call("request_tutorial")
				await _frames(2)
			var there: bool = {"plan": true, "pulse": board.call("is_replaying"), "banner": board.call("is_ending"),
				"held rewind": board.get("_rewind_key_down"), "lesson": board.call("is_tutorial_open")}[state]
			_check(there, "level 30, %s: the board is in that state" % state)
			var before: GameSession = _session_of(board)
			var fails: int = int(_saves.call("get_fails", 30))
			var from: int = _log_events(board).size()
			if way == "key":
				_key(KEY_F5)
			else:
				_click((board.get_node("HUD").get("restart_button") as Button).get_global_rect().get_center())
			await _frames(2)
			var after: GameSession = _session_of(board)
			if state == "lesson":
				_check(after == before and after.grid.operator_count() > 0, "%s, by %s: nothing starts again behind it" % [state, way])
			else:
				_check(after != before and after.turn_index == 0 and after.grid.operator_count() == 0 and not board.call("is_replaying") and not board.call("is_ending"),
					"%s, by %s: the level starts again" % [state, way])
				logs.append(_kinds(_log_events(board) if state == "banner" else _log_since(board, from)))
			_check(int(_saves.call("get_fails", 30)) == fails, "%s, by %s: no try is counted for it" % [state, way])
			if state == "held rewind":
				_send_key(KEY_B, false)
				_check(_session_of(board) == after, "and the rewind key coming up does nothing more")
			await _free_board(board)
		if state != "lesson":
			_check(logs[0] == logs[1] and logs[0] == (["plan"] if state == "banner" else ["restart", "plan"]), "%s: the same events in the log (%s)" % [state, logs])
	_check_no_errors("with the Restart key")


## One edge of a key: `pressed` or its release.
func _send_key(keycode: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	root.push_input(event, true)


## After a used hint a later wave says "The hint has a change." only where
## it does: on level 35 wave 1's board pulsed once more still leads to a win,
## with fewer points than the hint's. On level 36 no win is left that way.
func _test_nudge_is_true() -> void:
	print("")
	print("--- a wave needs a change only where it does ---")
	const NUDGE: String = "The hint has a change."
	for n: int in [35, 36]:
		var board: Control = _make_board({"level_number": n})
		await _frames(3)
		board.call("close_dialog")
		board.call("play_solution_step")
		board.call("show_hint")
		var from: int = _announced.size()
		board.call("start_pulse")
		board.call("skip_replay")
		await _frames(2)
		var session: GameSession = _session_of(board)
		_check(session.turn_index == 1 and session.hints_used > 0, "level %d: wave 2 is planned after a used hint" % n)
		var line: String = _status_whole(board)
		var said: bool = str(_announced.slice(from)).contains(NUDGE)
		# The truth, played: this wave as the board stands, the rest as stored.
		var stored: Array = HintPlanner.target_arrangements(session.level, 0, session.turns_total - 1).slice(1)
		stored[0] = HintPlanner.arrangement_of(session)
		var wins: bool = HintPlanner.line_wins(session, stored)
		_check(wins == (n == 35), "level %d: pulsed as it stands, wave 2 can%s still lead to a win" % [n, "" if n == 35 else "not"])
		_check(line.begins_with(NUDGE) != wins and said != wins, "level %d: the line and the announcement say so (%s, '%s')" % [n, said, line])
		_check(not line.is_empty(), "level %d: a line stands" % n)
		await _free_board(board)
	_check_no_errors("with the nudge")


func _test_rebound_keys() -> void:
	# Level 1 is guided: with its one Kin placed the status is the ready line
	# instead of naming the rotate key, so this pass uses level 13 there (4 of
	# the 55 levels; this note named the Rotate teaching level, 14 now, but
	# the pass has used the level before it since spec 15.40).
	var n: int = 13 if _detail == 1 else _detail
	print("")
	print("--- level %d: rebound keys ---" % n)
	_bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	_bindings.rebind(KeyBindings.REMOVE, KEY_Z)
	_bindings.rebind(KeyBindings.TUTORIAL, KEY_G)
	_bindings.rebind(KeyBindings.MOVE_RIGHT, KEY_L)
	_bindings.clear(KeyBindings.PULSE)
	_bindings.add_key(KeyBindings.ACCEPT, KEY_E)
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var grid: Node = _layer(board, "GridContainer")
	board.call("close_dialog")
	await _frames(1)
	var hud: Node = board.get_node("HUD")
	var tutorial_button: Button = hud.get("tutorial_button")
	var pulse_button: Button = hud.get("pulse_button")
	_check(tutorial_button.tooltip_text.contains("Shortcut: G") and tutorial_button.accessibility_description.contains("Shortcut: G"),
		"the HUD tooltips name the new keys ('%s')" % tutorial_button.tooltip_text)
	_check(HudIcons.word_of(pulse_button) == "Pulse" and pulse_button.icon == null and not pulse_button.accessibility_description.contains("Shortcut") and not pulse_button.tooltip_text.contains("Shortcut"),
		"an action without a key names no key ('%s')" % pulse_button.tooltip_text)

	var op_type: int = _stocked_type(session)
	var free: Array[Vector2i] = _free_cells(session, 1)
	if op_type >= 0 and not free.is_empty():
		var cell: Vector2i = free[0]
		_unarm(board)
		_grid_cell(board, cell).grab_focus()
		_key(TYPE_KEYS[op_type])
		_check(String(_grid_cell(board, cell).accessibility_description).begins_with("Press E to place"), "an empty cell names the player's Confirm key ('%s')" % _grid_cell(board, cell).accessibility_description)
		_key(KEY_E)
		var op: OperatorBase = session.get_operator(cell)
		_check(op != null and op.type == op_type, "E (added to Confirm) places the armed operator")
		var status: Label = hud.find_child("Status", true, false) as Label
		_check(status != null and status.text.contains("press Q to turn"), "the status line names the new rotate key ('%s')" % (status.text if status != null else ""))
		var described: String = _grid_cell(board, cell).accessibility_description
		_check(described.contains("Q rotates it") and described.contains("Z removes it") and not described.contains("R rotates"), "the cell names the new keys ('%s')" % described)
		_key(KEY_R)
		op = session.get_operator(cell)
		_check(op != null and op.dir == GameTypes.DIR_RIGHT, "R no longer rotates")
		_key(KEY_Q)
		op = session.get_operator(cell)
		_check(op != null and op.dir == GameTypes.DIR_DOWN, "Q rotates now")
		_key(KEY_X)
		_check(session.get_operator(cell) != null, "X no longer removes")
		_key(KEY_Z)
		_check(session.get_operator(cell) == null, "Z removes now")

		_grid_cell(board, cell).grab_focus()
		var before: Vector2i = cell
		_key(KEY_D)
		var focus: Control = root.gui_get_focus_owner()
		_check(focus == _grid_cell(board, cell), "D no longer moves the cursor")
		_key(KEY_L)
		focus = root.gui_get_focus_owner()
		var moved: Vector2i = focus.get("grid_pos") if focus != null and focus.get_parent() == grid else NO_CELL
		_check(moved == Vector2i(mini(before.x + 1, session.grid.size.x - 1), before.y), "L moves it right now (%s -> %s)" % [before, moved])
		_key(KEY_LEFT)
		_key(KEY_RIGHT)
		focus = root.gui_get_focus_owner()
		_check(focus != null and focus.get("grid_pos") == moved, "the arrow keys always work")
	else:
		print("  skip  level %d has no operator stock or no free cell" % n)

	var pulses_before: int = _pulses
	_key(KEY_P)
	_check(_pulses == pulses_before and not board.call("is_replaying"), "P does nothing once Start pulse has no key")
	pulse_button.pressed.emit()
	_check(_pulses == pulses_before + 1, "the Pulse button still starts the pulse")
	board.call("skip_replay")

	# Back to the defaults while the board is open: keys and hints follow.
	_bindings.reset_all()
	_check(tutorial_button.tooltip_text.contains("Shortcut: T"), "after a reset the HUD tooltips name the defaults again ('%s')" % tutorial_button.tooltip_text)
	if not session.is_finished:
		pulses_before = _pulses
		_key(KEY_P)
		_check(_pulses == pulses_before + 1, "and P starts the pulse again")
		board.call("skip_replay")
	await _frames(2)
	_check_no_errors("with rebound keys")
	await _free_board(board)


func _test_debug_api() -> void:
	print("")
	print("--- level %d: debug API ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("close_dialog")
	board.call("set_wireframe", true)
	board.call("set_show_heatmap", true)
	board.call("set_show_paths", false)
	await _frames(2)
	board.call("set_wireframe", false)
	_check((board.call("stream_badges_now") as Array).is_empty(), "no stream badges while the paths are off")
	board.call("set_show_paths", true)
	# THE STREAM: every Emitter that fires this wave on a free row or column
	# has its count on its stream, and a silent one shows 0.
	var badge_counts: Dictionary = {}
	for badge: Dictionary in board.call("stream_badges_now"):
		badge_counts[Vector2i(((badge["at"] as Vector2) - Vector2(0.5, 0.5)).round())] = badge["count"]
	var cells_now: Dictionary = board.get("_cells")
	for candidate: LevelData.SourceDef in session.grid.sources:
		var emits_now: int = candidate.count_for_turn(0)
		var shown: int = (cells_now[candidate.pos] as Control).get("source_next_count")
		_check(shown == emits_now, "Emitter %d shows x%d (%d)" % [candidate.index + 1, emits_now, shown])
		var free: bool = true
		for step: int in [1, 2]:
			var ahead: Vector2i = candidate.pos + candidate.dir * step
			if not session.grid.in_bounds(ahead) or session.grid.cell_kind(ahead) != GameTypes.CellKind.EMPTY:
				free = false
		if free:
			# The badge sits on the edge between the first and second cell:
			# rounding its place gives one of the two.
			var first: Vector2i = candidate.pos + candidate.dir
			var second: Vector2i = candidate.pos + candidate.dir * 2
			if emits_now > 0:
				var found: int = badge_counts.get(first, badge_counts.get(second, 0))
				_check(found == emits_now, "Emitter %d's stream carries x%d (%d)" % [candidate.index + 1, emits_now, found])
			else:
				_check(not badge_counts.has(first) and not badge_counts.has(second), "silent Emitter %d has no stream badge" % (candidate.index + 1))

	# A source that emits on the first turn.
	var source: LevelData.SourceDef = null
	for candidate: LevelData.SourceDef in session.grid.sources:
		if candidate.count_for_turn(0) > 0 and source == null:
			source = candidate
	if source != null:
		var emits: int = source.count_for_turn(0)
		var info: Dictionary = board.call("get_cell_info", source.pos)
		var source_info: Dictionary = info.get("source", {})
		_check(info.get("kind_name") == "source" and source_info.get("next_count") == emits and info.get("predicted_visits", 0) >= emits, "get_cell_info() on a source cell (emits %d)" % emits)
		_check(String(info.get("description", "")).contains(Names.EMITTER), "its description is the screen-reader text ('%s')" % info.get("description", ""))
	var outside: Dictionary = board.call("get_cell_info", Vector2i(99, 99))
	_check(outside.get("in_bounds") == false, "get_cell_info() outside the grid")

	# The session changed from outside: the board follows.
	var op_type: int = _stocked_type(session)
	var ahead: Vector2i = source.pos + source.dir if source != null else NO_CELL
	if op_type >= 0 and source != null and session.grid.is_free(ahead):
		var turn_dir: Vector2i = GameTypes.rotate_cw(source.dir)
		var beyond: Vector2i = ahead + turn_dir
		if not session.grid.in_bounds(beyond):
			turn_dir = GameTypes.rotate_ccw(source.dir)
			beyond = ahead + turn_dir
		_check(session.place_operator(op_type, ahead, turn_dir), "a piece placed straight on the session")
		await _frames(1)
		_check(_layer(board, "OperatorLayer/Operator_%d_%d" % [ahead.x, ahead.y]) != null, "the board shows it (operators_changed)")
		var op_cell: Dictionary = board.call("get_cell_info", ahead)
		var op_info: Dictionary = op_cell.get("operator", {})
		_check(op_info.get("name") == GameTypes.op_name(op_type) and op_info.get("dir") == turn_dir, "get_cell_info() reports the operator")
		if session.grid.in_bounds(beyond):
			var beyond_info: Dictionary = board.call("get_cell_info", beyond)
			_check(beyond_info.get("predicted_visits", 0) >= 1, "the predicted path turns at the operator (visits on the cell it faces)")
	else:
		print("  skip  no free cell in front of a source on level %d" % _detail)
	session.resolve_pulse()
	board.call("refresh_from_session")
	if not session.is_finished:
		_check(session.phase == GameSession.PHASE_PLAN and session.turn_index == 1 and not board.call("is_replaying"), "refresh_from_session() after an outside resolve_pulse()")
	board.call("set_show_heatmap", false)

	_check(board.call("restart_level"), "restart_level()")
	session = _session_of(board)
	_check(session != null and session.turn_index == 0 and session.operators_placed().is_empty() and not board.call("is_dialog_open"), "the level starts again without the intro")
	_check(_events.get("current_session") == session, "current_session follows the restart")
	await _frames(2)
	_check_no_errors("in the debug API")
	await _free_board(board)


## The level of the resume pass: it goes on in a second wave (the first levels
## have one).
const RESUME_LEVEL: int = 14

func _test_resume() -> void:
	print("")
	print("--- level %d: resume after Settings ---" % RESUME_LEVEL)
	var board: Control = _make_board({"level_number": RESUME_LEVEL})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	_check(not session.is_finished, "level %d goes on after its first wave" % RESUME_LEVEL)
	if session.is_finished:
		await _free_board(board)
		return
	var placed: Array[OperatorBase] = session.operators_placed()
	if not placed.is_empty():
		board.call("rotate_operator_at", placed[0].pos)
	var layout: Array = _layout_of(session)
	# A hint is on screen when the player opens Settings: the board that
	# comes back shows none, so the log says that it went away.
	var before_hint: int = _log_size(board)
	board.call("show_hint")
	var hint_shown: bool = bool(board.call("is_hint_visible"))
	_navigations.clear()
	var settings_button: Button = board.get_node("HUD").get("settings_button")
	settings_button.pressed.emit()
	_check(hint_shown, "a hint is shown before Settings opens")
	if hint_shown:
		_check_added(board, before_hint, [["hint", {}], ["hint_close", {"by": "auto"}], ["leave", {"to": "settings"}]],
			"Settings over a shown hint: hint, hint_close {by: auto}, leave {to: settings}")
	var params: Dictionary = {}
	for entry: Dictionary in _navigations:
		var screen: StringName = entry["screen"]
		if screen == &"settings":
			params = entry["params"]
	_check(params.get("return_to") == &"game" and params.get("return_params") is Dictionary, "Settings navigates with return_to = game")
	var return_params: Dictionary = params.get("return_params", {})
	_check(return_params.get("level_number") == RESUME_LEVEL, "return_params carry the level number")
	var score: int = session.score
	# The action log goes with it (spec 15.28): the old board's events, then
	# "leave" for Settings, and the clock where it was.
	var old_events: Array[Dictionary] = _log_events(board)
	var old_clock: float = float(_log_of(board).to_data()["clock"]) if _log_of(board) != null else -1.0
	_check(not old_events.is_empty() and _is_event(old_events[-1], "leave", {"to": "settings"}), "Settings is the log's last event: leave {to: settings} (%s)" % [_kinds(old_events)])
	var left_before: int = _levels_left
	await _free_board(board)
	_check(_levels_left == left_before, "a board that left for Settings sends no level_left")

	var again: Control = _make_board(return_params)
	await _frames(3)
	var resumed: GameSession = _session_of(again)
	var new_events: Array[Dictionary] = _log_events(again)
	_check(not old_events.is_empty() and new_events == old_events, "the new board continues the log: the old events plus the leave, no new plan (%s)" % [_kinds(new_events)])
	var new_clock: float = float(_log_of(again).to_data()["clock"]) if _log_of(again) != null else -9.0
	_check(new_clock >= old_clock and new_clock - old_clock < 2.0, "its clock goes on where it was (%.2f -> %.2f)" % [old_clock, new_clock])
	# A log that cannot be read (spec 15.28, decision 24): the playthrough
	# resumes, with a new log that holds one plan.
	var resume_state: Dictionary = (return_params.get("resume", {}) as Dictionary).duplicate(true)
	for broken: String in ["nonsense", "missing", "no good event"]:
		var state: Dictionary = resume_state.duplicate(true)
		match broken:
			"nonsense":
				state["action_log"] = "nonsense"
			"missing":
				state.erase("action_log")
			_:
				state["action_log"] = {"v": 1, "clock": "x", "events": [{"k": "place", "t": "soon"}, 7, {"k": "nothing", "t": 0.0, "w": 1}]}
		var mended: Control = _make_board({"level_number": RESUME_LEVEL, "resume": state})
		await _frames(3)
		var mended_session: GameSession = _session_of(mended)
		_check(mended_session != null and mended_session.turn_index == 1 and mended_session.score == score, "a resume with a %s action log still continues the playthrough" % broken)
		_check(_kinds(_log_events(mended)) == ["plan"], "and starts a new log with one plan (%s)" % [_kinds(_log_events(mended))])
		await _free_board(mended)
	# A hint that cannot be read, or that this board has no press for: the
	# playthrough goes on, with no hint on screen.
	for broken: Variant in ["nonsense", {}, {"tier": "2", "opened": 1}, {"tier": 2}, {"tier": 99, "opened": 1},
			{"tier": HintPlanner.TIER_SOLVED, "opened": HintPlanner.TIER_SOLVED}]:
		var state: Dictionary = resume_state.duplicate(true)
		state["hint"] = broken
		var mended: Control = _make_board({"level_number": RESUME_LEVEL, "resume": state})
		await _frames(3)
		var mended_session: GameSession = _session_of(mended)
		_check(mended_session != null and mended_session.turn_index == 1 and not bool(mended.call("is_hint_visible")),
			"a resume with the hint %s goes on with none" % [broken])
		await _free_board(mended)
	_check_no_errors("resuming with hints that do not fit")
	_check(resumed != null and resumed.turn_index == 1 and resumed.score == score, "the playthrough continues on turn 2 with the same score (%d)" % score)
	_check(resumed != null and _layout_of(resumed) == layout, "the operators are back, as they were left (%d)" % layout.size())
	_check(not again.call("is_dialog_open"), "no intro panel on a resumed level")
	_check(not bool(again.call("is_hint_visible")), "and no hint: Settings put it away")
	await _frames(1)
	# A language change or a flip reopens the board (reload_params()): a hint
	# on screen goes on there (test_rotation_smoke, test_language_smoke), so
	# the log does not say that it went away.
	again.call("show_hint")
	_check(bool(again.call("is_hint_visible")), "a hint is shown on the resumed board")
	if bool(again.call("is_hint_visible")):
		var before_reload: int = _log_size(again)
		var reload: Dictionary = again.call("reload_params")
		_check_added(again, before_reload, [], "reload_params() over a shown hint: nothing is closed")
		var carried: Variant = ((reload.get("resume", {}) as Dictionary).get("action_log", {}) as Dictionary).get("events", [])
		_check(carried is Array and not (carried as Array).is_empty() and ((carried as Array)[-1] as Dictionary).get("k") == "hint",
			"and the log that is handed on ends with the hint")
	await _frames(1)
	await _test_resume_after_agreement(again, score)
	_check_no_errors("while resuming")
	await _free_board(again)


# A player who agrees to Detailed (terms 2, 16 and over) in Settings during a
# level (spec 15.28 4.4): the board that comes back keeps the playthrough but
# not the actions from before the yes; one more trip keeps the log. Only the
# in-memory values change, nothing is saved.
func _test_resume_after_agreement(board: Control, score: int) -> void:
	var share: Variant = _settings.get("share_play_data")
	var terms: Variant = _settings.get("play_data_terms")
	var age: Variant = _settings.get("play_data_age_ok")
	var before: Dictionary = board.call("reload_params")
	var state: Dictionary = before.get("resume", {})
	_check(state.get("action_log_agreed") == false and (state.get("action_log", {}) as Dictionary).get("events", []).size() > 1,
		"a log kept while sharing was off says so in the resume state")
	_settings.set("share_play_data", &"detailed")
	_settings.set("play_data_terms", PlayReport.TERMS_VERSION)
	_settings.set("play_data_age_ok", 1)
	var agreed: Control = _make_board({"level_number": RESUME_LEVEL, "resume": state})
	await _frames(3)
	var agreed_session: GameSession = _session_of(agreed)
	_check(agreed_session != null and agreed_session.turn_index == 1 and agreed_session.score == score,
		"after a yes to Detailed in Settings the playthrough continues")
	_check(_kinds(_log_events(agreed)) == ["plan"],
		"and the actions from before the yes are dropped: a new log with one plan (%s)" % [_kinds(_log_events(agreed))])
	if agreed_session != null and not agreed_session.operators_placed().is_empty():
		agreed.call("rotate_operator_at", agreed_session.operators_placed()[0].pos)
	var after: Dictionary = agreed.call("reload_params")
	var kept: Dictionary = after.get("resume", {})
	_check(kept.get("action_log_agreed") == true, "a log begun after the yes says so in the resume state")
	await _free_board(agreed)
	var continued: Control = _make_board({"level_number": RESUME_LEVEL, "resume": kept})
	await _frames(3)
	var kept_events: Array = (kept.get("action_log", {}) as Dictionary).get("events", [])
	_check(_log_events(continued).size() >= 2 and _log_events(continued).size() == kept_events.size(),
		"and the next board continues it (%s)" % [_kinds(_log_events(continued))])
	continued.call("reload_params")  # handed on: it adds no leave and sends nothing
	await _free_board(continued)
	_settings.set("share_play_data", share)
	_settings.set("play_data_terms", terms)
	_settings.set("play_data_age_ok", age)


func _test_mistake_markers() -> void:
	print("")
	print("--- level %d: mistake markers ---" % _detail)
	# A failed attempt: the level played without any operator.
	var level: LevelData = _levels.call("load_level", _detail)
	var failed: GameSession = GameSession.create(level)
	while not failed.is_finished:
		failed.resolve_pulse()
	var markers: Array = AttemptAnalysis.analyse_session(failed)["markers"]
	_check(not markers.is_empty(), "the failed attempt has mistakes with cells (%d)" % markers.size())
	if markers.is_empty():
		return
	var board: Control = _make_board({"level_number": _detail, "mistakes": markers})
	await _frames(3)
	if board.call("is_dialog_open"):
		board.call("close_dialog")
	await _frames(1)
	var hud: Node = board.get_node("HUD")
	var toggle: Button = hud.get("mistakes_button")
	var shown: Array = board.call("get_mistake_markers")
	_check(board.call("mistakes_shown") and not shown.is_empty(), "the board marks the cells of turn 1 (%d markers)" % shown.size())
	_check(toggle != null and toggle.visible and toggle.button_pressed and toggle.tooltip_text.begins_with("Hide notes") and toggle.accessibility_name == "Notes: shown", "the HUD offers 'Hide notes' (name 'Notes: shown')")
	_check(toggle != null and HudIcons.icon_of(toggle) == &"notes" and toggle.text.is_empty() and toggle.size.x >= 44.0 and toggle.size.y >= 44.0,
		"the Notes toggle is a 44 px round icon with no word (%s)" % (str(toggle.size) if toggle != null else "none"))
	var marker: Dictionary = shown[0]
	var cells: Array = marker["cells"]
	var pos: Vector2i = cells[0]
	var note: String = marker["text"]
	var cell: Control = _grid_cell(board, pos)
	_check(cell != null and str(cell.accessibility_description).contains(note), "the marked cell's description has the note (%s)" % note.left(50))
	# The keyboard cursor on the marked cell says what went wrong there.
	var other: Vector2i = Vector2i(0, 0) if pos != Vector2i(0, 0) else Vector2i(1, 0)
	_grid_cell(board, other).grab_focus()
	await _frames(1)
	_grid_cell(board, pos).grab_focus()
	await _frames(1)
	_check(_last_announcement.contains(note), "the cursor announces the mistake (%s)" % _last_announcement.left(60))
	# CURSOR SPEECH: in a browser the cell's name and its note are one line.
	CursorSpeech.web_override = 1
	_grid_cell(board, other).grab_focus()
	board.call("_process", CursorSpeech.SETTLE_SEC * 2.0)
	_grid_cell(board, pos).grab_focus()
	board.call("_process", CursorSpeech.SETTLE_SEC * 2.0)
	_check(_last_announcement.begins_with(cell.accessibility_name.strip_edges() + ": ") and _last_announcement.contains(note),
		"web: the cell's name, then the mistake (%s)" % _last_announcement.left(90))
	CursorSpeech.web_override = -1

	# The toggle hides them, everywhere.
	toggle.button_pressed = false
	await _frames(1)
	_check(not board.call("mistakes_shown") and (board.call("get_mistake_markers") as Array).is_empty(), "the toggle hides the markers")
	_check(toggle.tooltip_text.begins_with("Show notes") and toggle.accessibility_name == "Notes: hidden" and _last_announcement == "Notes hidden.", "and says so")
	_check(not str(cell.accessibility_description).contains(note), "the description drops the note while hidden")
	toggle.button_pressed = true
	await _frames(1)
	_check(board.call("mistakes_shown"), "the toggle shows them again")

	# The look follows the settings without errors (and nothing animates).
	_set_setting("high_contrast_mode", &"high_contrast", true)
	_set_setting("color_blind_mode", &"color_blind_mode", &"deuteranopia")
	_set_setting("reduced_motion", &"reduced_motion", true)
	await _frames(2)
	_set_setting("high_contrast_mode", &"high_contrast", false)
	_set_setting("color_blind_mode", &"color_blind_mode", &"off")
	_set_setting("reduced_motion", &"reduced_motion", false)
	_check_no_errors("while drawing the markers under every look")

	# Restart keeps them; Settings carries them; another level drops them.
	board.call("restart_level")
	await _frames(1)
	_check(board.call("mistakes_shown"), "Restart keeps the markers")
	var resume: Dictionary = board.call("get_resume_state")
	_check(resume.get("mistakes") is Array and not (resume["mistakes"] as Array).is_empty(), "the Settings round trip carries them")
	var again: Control = _make_board({"level_number": _detail, "resume": resume})
	await _frames(3)
	_check(again.call("mistakes_shown"), "a resumed board marks them again")
	await _free_board(again)
	var next: int = _detail + 1 if _levels.call("has_level", _detail + 1) else -1
	if next > 0:
		board.call("load_level", next, false)
		await _frames(1)
		_check(not board.call("mistakes_shown") and not toggle.visible, "loading another level drops them and hides the toggle")
	await _free_board(board)

	# Markers of a later turn wait for that turn; junk is ignored.
	var later: Control = _make_board({"level_number": _detail, "mistakes": [
		{"turn": 2, "cells": [[0, 0]], "kind": "wall", "text": "Last attempt: test."},
		"junk", {"cells": "x"}, {"turn": 1, "cells": [["a", 1]]}]})
	await _frames(3)
	_check((later.call("get_mistake_markers") as Array).is_empty(), "a turn-2 marker is not shown on turn 1")
	_check((later.call("get_mistake_markers", 2) as Array).size() == 1, "it is there for turn 2; junk entries are dropped")
	await _free_board(later)
	var plain: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var plain_toggle: Button = plain.get_node("HUD").get("mistakes_button")
	_check(not plain.call("mistakes_shown") and not plain_toggle.visible, "a plain start has no markers and no toggle")
	await _free_board(plain)
	_check_no_errors("with mistake markers")


# ----------------------------------------------------------------------------
# Cursor ring and crystal effects (style spec 5.2, spec 4 and 6)
# ----------------------------------------------------------------------------

func _test_cursor_ring() -> void:
	print("")
	print("--- level %d: keyboard cursor ring width ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	board.call("close_dialog")
	_check(is_equal_approx(board.call("cursor_ring_width"), float(UiStyle.BORDER_FOCUS)), "the cursor ring is UiStyle.BORDER_FOCUS (%d px)" % UiStyle.BORDER_FOCUS)
	_set_setting("high_contrast_mode", &"high_contrast", true)
	await _frames(2)
	_check(is_equal_approx(board.call("cursor_ring_width"), float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST)), "high contrast: the cursor ring is %d px" % UiStyle.BORDER_FOCUS_HIGH_CONTRAST)
	_check(UiStyle.BORDER_FOCUS_HIGH_CONTRAST == 4 and UiStyle.BORDER_FOCUS == 3, "the focus widths are 3 and 4 px")
	_set_setting("high_contrast_mode", &"high_contrast", false)
	await _frames(2)
	_check(is_equal_approx(board.call("cursor_ring_width"), 3.0), "back to 3 px")
	_check_no_errors("with the cursor ring")
	await _free_board(board)


## The stage and its floor reflection (look port T3), level 1. There is no
## BoardReflection node: the stage shader draws the pills' soft reflection.
## The board's layers keep their order: EntropyBackdrop first, then
## GridContainer, PathLayer, OperatorLayer, ..., FilmLayer and
## Overlay. At 1280x720 the reflection is wanted exactly when
## StageLight.reflection_shown() says so for the board's real numbers (the
## room between the grid's bottom edge and the end of Hud.board_area());
## every level's grid fills that height, so it is not. At 1280x960 (still
## landscape) there is room and it must be wanted, and u_reflect rises above
## 0. Light graphics, high contrast and reduced motion take it away; upright
## at 390x664 it is never wanted. Then a high-contrast toggle eases the film
## layer and the stage's flat ground: sampled with step() at 60 frames a
## second, no frame changes either by more than 1 / 0.5 s of its range, and
## it takes the 0.8 s fall.
## OBSERVER TAP (spec 15.30 amendment 2026-12-12): while a wave is planned
## a tap on an Observer (also with an operator armed) and Confirm on a
## focused Observer fire the pulse as Pulse does; a tap on an Emitter does
## not; during a replay a tap skips it, as Pulse does; after the level has
## ended it fires nothing. The Observer's description says so.
func _test_observer_tap() -> void:
	var level_n: int = _first_level_with_waves(3)
	print("")
	print("--- level %d: a tap on an Observer pulses ---" % level_n)
	var board: Control = _make_board({"level_number": level_n})
	await _frames(3)
	board.call("close_dialog")
	await _frames(2)
	var session: GameSession = _session_of(board)
	var collector_pos: Vector2i = session.grid.collectors[0].pos
	var source_pos: Vector2i = session.grid.sources[0].pos
	var collector_cell: Control = _grid_cell(board, collector_pos)
	# The description: the gesture and the Confirm key (from KeyBindings).
	var accept_key: String = KeyBindings.active().label_for(KeyBindings.ACCEPT)
	_check(collector_cell.accessibility_description.ends_with("Tap it or press %s to pulse." % accept_key),
		"the Observer's description ends with the pulse sentence and its key ('%s')" % collector_cell.accessibility_description)
	_check(not _grid_cell(board, source_pos).accessibility_description.contains("to pulse"), "an Emitter's description does not")
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	board.call("_update_all_cell_a11y")
	_check(collector_cell.accessibility_description.ends_with("Tap it or press %s to pulse." % accept_key),
		"touch, no key yet: the spoken sentence keeps its key (spec 15.23; '%s')" % collector_cell.accessibility_description)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	board.call("_update_all_cell_a11y")
	# A tap on an Emitter: no pulse.
	var pulses: int = _pulses
	_click(_cell_center(board, source_pos))
	_check(_pulses == pulses and not board.call("is_replaying") and session.phase == GameSession.PHASE_PLAN, "a tap on an Emitter fires no pulse")
	# A tap on the Observer with an operator armed: the pulse.
	var op_type: int = _stocked_type(session)
	if op_type >= 0:
		_arm(board, op_type)
	var turn: int = session.turn_index
	var at: int = _log_size(board)
	_click(_cell_center(board, collector_pos))
	_check(_pulses == pulses + 1 and board.call("is_replaying") and session.phase == GameSession.PHASE_RESOLVED,
		"a tap on the Observer (armed: %s) fires the pulse: the replay starts" % [op_type >= 0])
	var added: Array[Dictionary] = _log_since(board, at)
	_check(_kinds(added) == ["pulse"] and _is_event(added[0], "pulse", {"auto": false, "via": "mouse"}),
		"the log holds the pulse alone, as for Pulse (%s)" % [added])
	_check(_last_announcement.begins_with("Pulse started."), "the pulse's own announcement ('%s')" % _last_announcement)
	_check(str(board.get_node("HUD").call("status_text")).begins_with("Watch the pulse."), "the status line is the pulse's own ('%s')" % board.get_node("HUD").call("status_text"))
	# A touch phone with no key pressed: no cursor ring on the tapped Observer
	# during the replay (the keyboard keeps it).
	_check(board.call("_cursor_ring_cell", collector_pos) == collector_pos, "keys: the cursor ring stays during the replay")
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	_check(board.call("_cursor_ring_cell", collector_pos) == NO_CELL, "touch, no key yet: no cursor ring on the Observer during the replay")
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	# During the replay: the same as Pulse, a skip, never a second pulse.
	_click(_cell_center(board, collector_pos))
	_check(not board.call("is_replaying") and _pulses == pulses + 1 and session.turn_index == turn + 1,
		"a tap on the Observer during the replay skips it, as Pulse does, and fires nothing")
	await _frames(2)
	# Confirm on the focused Observer.
	collector_cell.grab_focus()
	await _frames(1)
	_key(KEY_ENTER)
	_check(_pulses == pulses + 2 and board.call("is_replaying"), "Confirm on a focused Observer fires the pulse")
	board.call("skip_replay")
	await _frames(2)
	# To the end of the level, then a tap: nothing more is fired.
	var guard: int = 0
	while not session.is_finished and guard < 30:
		guard += 1
		board.call("start_pulse")
		board.call("skip_replay")
		await _frames(1)
	_check(session.is_finished, "the level ended")
	var after: int = _pulses
	_check(not board.call("start_pulse"), "Pulse is refused once the level has ended")
	_click(_cell_center(board, collector_pos))
	await _frames(1)
	_check(_pulses == after, "a tap on the Observer after the end fires nothing, as Pulse (%d -> %d)" % [after, _pulses])
	_check(not collector_cell.accessibility_description.contains("to pulse"), "an ended level's Observer no longer says it pulses")
	_check_no_errors("during the Observer tap")
	await _free_board(board)


func _test_floor_reflection() -> void:
	print("")
	print("--- level 1: the stage, its reflection and the film ---")
	for frame_size: Vector2 in [Vector2(1280.0, 720.0), Vector2(1280.0, 960.0)]:
		var board: Control = await _make_framed_board(1, frame_size, false)
		var label: String = "%dx%d" % [int(frame_size.x), int(frame_size.y)]
		_check(board.find_child("BoardReflection", true, false) == null, "%s: no BoardReflection node" % label)
		var order: Array[String] = ["EntropyBackdrop", "GridContainer", "PathLayer", "OperatorLayer", "FilmLayer", "Overlay", "HUD"]
		var last_index: int = -1
		var ordered: bool = true
		for node_name: String in order:
			var node: Node = board.get_node_or_null(node_name)
			ordered = ordered and node != null and node.get_index() > last_index
			last_index = node.get_index() if node != null else last_index
		_check(ordered, "%s: the layers in order %s" % [label, ", ".join(order)])
		var film: FilmLayer = _layer(board, "FilmLayer") as FilmLayer
		_check(film != null and _layer(board, "Overlay").get_index() == film.get_index() + 1, "%s: FilmLayer lies right under the Overlay" % label)
		var backdrop: EntropyBackdrop = board.get_node_or_null("EntropyBackdrop") as EntropyBackdrop
		if backdrop == null or film == null:
			await _free_framed_board(board)
			return
		var grid: Control = _layer(board, "GridContainer") as Control
		var hud: Hud = board.get_node("HUD") as Hud
		var area: Rect2 = hud.board_area()
		var cell_size: float = float(board.get("_cell_size"))
		var grid_rect: Rect2 = Rect2(grid.position, grid.size)
		# The room under the grid: down to the nearest part of the layout
		# plan below it (the control row; spec 15.34), else the board area.
		var below: float = area.end.y
		var rects: Dictionary = (hud.layout_plan() as Dictionary).get(&"rects", {})
		var found: bool = false
		for id: Variant in rects:
			var rect: Rect2 = rects[id]
			if id != &"board" and rect.position.y >= grid_rect.end.y - 0.5:
				below = rect.position.y if not found else minf(below, rect.position.y)
				found = true
		var room: float = below - grid_rect.end.y
		var expected: bool = StageLight.reflection_shown(false, false, false, room, cell_size)
		_check(backdrop.graphics_level() == LookLevel.FULL, "%s: the board draws at Full by default" % label)
		_check(backdrop.reflection_wanted() == expected,
			"%s: reflection_wanted() is %s for %.0f px of room under %.0f px cells" % [label, str(expected), room, cell_size])
		if frame_size.y > 720.0:
			_check(expected, "%s: there is room for the reflection" % label)
		await _frames(45)
		var uniform: float = float((backdrop.material as ShaderMaterial).get_shader_parameter(&"u_reflect"))
		_check((uniform > 0.0) == expected, "%s: u_reflect %.2f follows it" % [label, uniform])
		for case: Array in [["graphics", &"graphics", LookLevel.LIGHT, LookLevel.FULL],
				["high_contrast_mode", &"high_contrast", true, false], ["reduced_motion", &"reduced_motion", true, false]]:
			_set_setting(case[0], case[1], case[2])
			await _frames(2)
			_check(not backdrop.reflection_wanted(), "%s, %s: no reflection" % [label, case[0]])
			_check(backdrop.reflection_level() < 1.0 or not expected, "%s, %s: the reflection eases out, it is not cut" % [label, case[0]])
			_set_setting(case[0], case[1], case[3])
			await _frames(2)
			_check(backdrop.reflection_wanted() == expected, "%s, %s off: as before" % [label, case[0]])
		_check_no_errors("with the stage reflection at %s" % label)
		if frame_size.y <= 720.0:
			await _test_contrast_eases(board, label)
		await _free_framed_board(board)

	var upright: Control = await _make_framed_board(1, Vector2(390.0, 664.0), true)
	var upright_backdrop: EntropyBackdrop = upright.get_node_or_null("EntropyBackdrop") as EntropyBackdrop
	_check(upright.find_child("BoardReflection", true, false) == null, "390x664 upright: no BoardReflection node")
	_check(upright_backdrop != null and not upright_backdrop.reflection_wanted(), "390x664 upright: no reflection")
	await _frames(45)
	_check(upright_backdrop != null and is_zero_approx(upright_backdrop.reflection_level()), "390x664 upright: u_reflect stays 0")
	_check_no_errors("with the stage upright")
	await _free_framed_board(upright)


## A high-contrast toggle on `board`: the film layer and the stage's flat
## ground ease, driven with step() at LIGHT_DT (their own processing off):
## into high contrast over the 0.8 s fall, out of it over the 0.5 s rise,
## no frame changing either by more than LIGHT_DT / LIGHT_EASE_MIN.
func _test_contrast_eases(board: Control, label: String) -> void:
	var backdrop: EntropyBackdrop = board.get_node("EntropyBackdrop") as EntropyBackdrop
	var film: FilmLayer = _layer(board, "FilmLayer") as FilmLayer
	_check(film.visible and is_equal_approx(film.level(), 1.0) and is_zero_approx(backdrop.flat_level()),
		"%s: the film shows and the stage is not flat" % label)
	var most: float = LIGHT_DT / UiStyle.LIGHT_EASE_MIN + 0.000001
	for into: bool in [true, false]:
		_set_setting("high_contrast_mode", &"high_contrast", into)
		backdrop.set_process(false)
		film.set_process(false)
		var last_film: float = film.level()
		var last_flat: float = backdrop.flat_level()
		var smooth: bool = true
		var frames: int = 0
		var done: Callable = func() -> bool:
			return is_equal_approx(film.level(), 0.0 if into else 1.0) and is_equal_approx(backdrop.flat_level(), 1.0 if into else 0.0)
		while frames < 200 and not done.call():
			film.step(LIGHT_DT)
			backdrop.step(LIGHT_DT)
			smooth = smooth and absf(film.level() - last_film) <= most and absf(backdrop.flat_level() - last_flat) <= most
			last_film = film.level()
			last_flat = backdrop.flat_level()
			frames += 1
		var least: int = roundi((StageLight.FALL_SECONDS if into else StageLight.RISE_SECONDS) / LIGHT_DT) - 1
		var way: String = "into" if into else "out of"
		_check(done.call(), "%s: %s high contrast the film and the stage arrive (%d frames)" % [label, way, frames])
		_check(smooth and frames >= least, "%s: %s high contrast no frame is faster than LIGHT_EASE_MIN (%d frames, at least %d)" % [label, way, frames, least])
		_check(film.visible != into, "%s: %s high contrast the film is %s" % [label, way, "hidden" if into else "shown"])
		backdrop.set_process(true)
	_check_no_errors("%s: the high-contrast ease" % label)


## QUIET PULSE: Pulse is an outline exactly while the line above the board
## says that this pulse loses the try, and the filled pill otherwise; Skip is
## always filled, and the two are the same size.
func _test_quiet_pulse() -> void:
	print("")
	print("--- a pulse that loses the try looks quiet ---")
	# A first visit: the lesson opens before the board, and Pulse is right when
	# it closes (the "New: ..." line stands then, not the plan line).
	_saves.call("reset_tutorials")
	var fresh: Control = await _make_board({"level_number": 35})
	await _frames(3)
	fresh.call("close_dialog")
	await _frames(2)
	_check(bool(fresh.get_node("HUD").call("pulse_quiet")), "level 35, first visit, the lesson closed: Pulse is quiet")
	await _free_board(fresh)
	_saves.call("mark_all_tutorials_seen")
	# On level 45 an empty first wave loses nothing: Pulse stays filled.
	for entry: Array in [[14, true], [35, true], [45, false]]:
		var n: int = entry[0]
		var loses: bool = entry[1]
		var board: Control = await _make_board({"level_number": n})
		board.call("close_dialog")
		await _frames(3)
		var hud: Node = board.get_node("HUD")
		var pulse: Button = hud.get("pulse_button") as Button
		_check(bool(hud.call("pulse_quiet")) == loses and pulse.theme_type_variation == (UiStyle.BUTTON_PULSE_QUIET if loses else UiStyle.BUTTON_PULSE), "level %d, nothing placed: Pulse is %s (%s, '%s')" % [n, "quiet" if loses else "filled", pulse.theme_type_variation, hud.call("status_text")])
		_check(not pulse.disabled, "level %d: it can still be pressed" % n)
		var quiet_size: Vector2 = pulse.size
		while board.call("play_solution_step"):
			await _frames(1)
		await _frames(2)
		_check(not bool(hud.call("pulse_quiet")) and pulse.theme_type_variation == UiStyle.BUTTON_PULSE, "level %d, the stored wave placed: Pulse is filled (%s, '%s')" % [n, pulse.theme_type_variation, hud.call("status_text")])
		_check(pulse.size.is_equal_approx(quiet_size), "level %d: both looks are the same size (%s, %s)" % [n, quiet_size, pulse.size])
		var cells: Array = []
		for y: int in int((board.get("level").get("grid_size") as Vector2i).y):
			for x: int in int((board.get("level").get("grid_size") as Vector2i).x):
				if board.get("session").call("get_operator", Vector2i(x, y)) != null:
					cells.append(Vector2i(x, y))
		for cell: Vector2i in cells:
			board.call("remove_operator_at", cell, "key")
		await _frames(2)
		_check(bool(hud.call("pulse_quiet")) == loses, "level %d, taken back: as before" % n)
		# A lesson opened and closed: Pulse still says what the line says, also
		# when something behind the lesson asked for its look (the page's Notes).
		board.call("request_tutorial")
		await _frames(2)
		board.call("_show_pulse_state")
		board.call("close_dialog")
		await _frames(2)
		_check(bool(hud.call("pulse_quiet")) == loses, "level %d, after a lesson: as before" % n)
		board.call("start_pulse")
		await _frames(2)
		_check(bool(board.call("is_replaying")) and pulse.theme_type_variation == UiStyle.BUTTON_PULSE, "level %d: Skip is the filled pill" % n)
		await _free_board(board)


## The keyboard cursor's ring never cuts a lost stream's cross (LOST MARKS):
## one that the ring runs through is drawn above it, whole.
func _test_cross_over_cursor() -> void:
	print("")
	print("--- a cross on the cursor's ring stays whole ---")
	var met: int = 0
	for n: int in [15, 29, 36]:
		var board: Control = await _make_board({"level_number": n})
		board.call("close_dialog")
		await _frames(3)
		var side: float = float(board.get("_cell_size"))
		var wide: float = float(board.call("cursor_ring_width")) * 2.0
		for pos: Vector2i in (board.get("_cells") as Dictionary).keys():
			(_grid_cell(board, pos)).grab_focus()
			await _frames(1)
			var cell: Rect2 = Rect2(Vector2(pos) * side, Vector2(side, side))
			for cross: Rect2 in board.call("lost_marks_now"):
				if not cell.intersects(cross) or cell.grow(-side * 0.25).encloses(cross) or cross.grow(-wide).size.x <= 0.0:
					continue
				var outside: bool = not cell.grow(-wide).encloses(cross)
				if outside:
					met += 1
					_check(((board.call("_path_marks") as Dictionary)[&"over"] as Array[Rect2]).has(cross), "level %d, cursor on %s: the cross at %s is above the ring" % [n, pos, cross.get_center()])
		await _free_board(board)
	_check(met > 0, "a cross and the ring meet somewhere (%d)" % met)


## The upright line (spec 15.35, C.3) on touch phones held sideways: a
## 12x12 board at 752x290 is under the plan's floor, so the line shows once
## and the first action ends it; level 1's board at 750x340 keeps its floor and
## shows no line; a desktop 900x400 window stays in the landscape form and
## never shows it.
func _test_upright_line() -> void:
	print("")
	print("--- the upright line on a sideways phone ---")
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	GameBoardScript.screen_points_override = Vector2(360.0, 800.0)
	var board: Control = await _make_framed_board(64, Vector2(752.0, 290.0), false)
	UiStyle.set_form(UiStyle.FORM_SIDEWAYS)
	board.get_parent().size = Vector2(752.0, 291.0)
	board.get_parent().size = Vector2(752.0, 290.0)
	await _frames(4)
	var hud: Node = board.get("_hud")
	var floor_px: float = float((hud.call("layout_plan") as Dictionary).get(&"floor", 0.0))
	var cell: float = float(board.get("_cell_size"))
	_check(cell < floor_px, "752x290 level 64: the cell (%.1f) is under the floor (%.1f)" % [cell, floor_px])
	_check(bool(board.call("is_upright_line_shown")), "752x290 level 64: the upright line is shown")
	_check(bool(board.call("play_solution_step")), "752x290 level 64: a solution step is placed")
	await _frames(2)
	_check(not bool(board.call("is_upright_line_shown")), "752x290 level 64: an action ends the upright line")
	board.call("_maybe_upright_line")
	_check(not bool(board.call("is_upright_line_shown")), "752x290 level 64: the line is said once per visit")
	await _free_framed_board(board)

	# A cue level (review fix round 1, Minor 1; changed by the phone audit,
	# G1): the line waits for the cue, and not only for its end, which is the
	# player's first action: it opens the next wave
	# (test_board_words_smoke has the whole way).
	board = await _make_framed_board(45, Vector2(752.0, 290.0), false)
	UiStyle.set_form(UiStyle.FORM_SIDEWAYS)
	board.set("_cue_shown", true)
	board.get_parent().size = Vector2(752.0, 291.0)
	board.get_parent().size = Vector2(752.0, 290.0)
	await _frames(4)
	hud = board.get("_hud")
	floor_px = float((hud.call("layout_plan") as Dictionary).get(&"floor", 0.0))
	cell = float(board.get("_cell_size"))
	_check(cell < floor_px, "752x290 level 45: the cell (%.1f) is under the floor (%.1f)" % [cell, floor_px])
	_check(not bool(board.call("is_upright_line_shown")), "752x290 level 45: no upright line while the cue shows")
	board.call("_dismiss_cue")
	await _frames(2)
	_check(not bool(board.call("is_upright_line_shown")), "752x290 level 45: the cue's end is answered by the plan line, not the upright line")
	board.call("_enter_plan")
	await _frames(2)
	_check(bool(board.call("is_upright_line_shown")), "752x290 level 45: the upright line opens the next wave")
	await _free_framed_board(board)

	board = await _make_framed_board(1, Vector2(750.0, 340.0), false)
	UiStyle.set_form(UiStyle.FORM_SIDEWAYS)
	board.get_parent().size = Vector2(750.0, 341.0)
	board.get_parent().size = Vector2(750.0, 340.0)
	await _frames(4)
	hud = board.get("_hud")
	floor_px = float((hud.call("layout_plan") as Dictionary).get(&"floor", 0.0))
	cell = float(board.get("_cell_size"))
	_check(cell >= floor_px - 0.001, "750x340 level 1: the cell (%.1f) keeps the floor (%.1f)" % [cell, floor_px])
	board.set("_cue_shown", false)
	board.call("_maybe_upright_line")
	_check(not bool(board.call("is_upright_line_shown")), "750x340 level 1: no upright line")
	await _free_framed_board(board)

	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	board = await _make_framed_board(64, Vector2(900.0, 400.0), false)
	_check(UiStyle.form() == UiStyle.FORM_LANDSCAPE, "900x400 desktop: the landscape form")
	board.call("_maybe_upright_line")
	_check(not bool(board.call("is_upright_line_shown")), "900x400 desktop: no upright line")
	await _free_framed_board(board)
	_check_no_errors("the upright line")


## THE READOUTS SCROLL (mobile audit design 2026-12-22, E1) on a sideways
## phone at large text (752x290, font scale 2.0, level 47): the wheel and a
## finger scroll the readouts in the leading wing, the operator tiles, the
## round buttons and Pulse never move, a finger that slides over a tile
## scrolls nothing, and a plain tap on a tile presses it.
func _test_wing_drag() -> void:
	print("")
	print("--- the readouts scroll, what is pressed never moves ---")
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	_settings.call("set_font_scale", 2.0)
	var board: Control = await _make_framed_board(47, Vector2(752.0, 290.0), false)
	UiStyle.set_form(UiStyle.FORM_SIDEWAYS)
	board.get_parent().size = Vector2(752.0, 291.0)
	board.get_parent().size = Vector2(752.0, 290.0)
	await _frames(4)
	var at_start: String = "752x290 font 2.0 level 47"
	var hud: Control = board.get("_hud") as Control
	var scrolls: Dictionary = hud.call("wing_scrolls") as Dictionary
	var tray: Control = hud.get("operator_tray") as Control
	var tile: BaseButton = null
	for child: Node in tray.get_children():
		if child is BaseButton and (child as BaseButton).is_visible_in_tree():
			tile = child as BaseButton
			break
	_check(scrolls.has(&"pane"), "%s: the readouts scroll" % at_start)
	_check(tile != null, "%s: the tray shows a tile" % at_start)
	if tile != null and scrolls.has(&"pane"):
		var pane: Rect2 = (scrolls[&"pane"] as Dictionary)["rect"]
		var places: String = _pressed_places(hud)
		var presses: Array[int] = [0]
		tile.pressed.connect(func() -> void: presses[0] += 1)
		_check(float(hud.call("wing_scroll_offset")) == 0.0, "%s: the readouts start at their top" % at_start)
		for i: int in 8:
			var wheel: InputEventMouseButton = InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = true
			wheel.factor = 1.0
			wheel.position = pane.get_center()
			wheel.global_position = pane.get_center()
			root.push_input(wheel, true)
			await _frames(1)
		var end: float = float(hud.call("wing_scroll_offset"))
		_check(end > 0.0, "%s: the wheel scrolls them (to %.0f)" % [at_start, end])
		_check(_pressed_places(hud) == places, "%s: nothing that is pressed moved" % at_start)
		# A finger drags the readouts back down.
		var at: Vector2 = pane.position + Vector2(pane.size.x * 0.5, 2.0)
		_wing_touch(at, true)
		await _frames(1)
		for i: int in 6:
			at += Vector2(0.0, 8.0)
			_wing_drag(at, Vector2(0.0, 8.0))
			await _frames(1)
		_check(bool(hud.call("wing_drag_scrolling")), "%s: a finger scrolls them" % at_start)
		var moved: float = float(hud.call("wing_scroll_offset"))
		_check(moved < end, "%s: they follow the finger (%.0f -> %.0f)" % [at_start, end, moved])
		_check(_pressed_places(hud) == places, "%s: nothing that is pressed moved with the finger" % at_start)
		_wing_touch(at, false)
		await _frames(3)
		_check(not bool(hud.call("wing_drag_scrolling")), "%s: the release ends the scroll" % at_start)
		# A second finger comes down on the board and the first one trembles:
		# the web engine then measures its way from another finger. And the
		# phone takes a resting touch away. Neither moves anything.
		var rests: float = float(hud.call("wing_scroll_offset"))
		at = pane.get_center()
		_wing_touch(at, true)
		await _frames(1)
		_wing_drag(at - Vector2(0.0, 1.0), Vector2(60.0, -90.0))
		await _frames(1)
		_check(float(hud.call("wing_scroll_offset")) == rests, "%s: a finger that trembles while another is down moves nothing (%.0f -> %.0f)" % [at_start, rests, float(hud.call("wing_scroll_offset"))])
		_wing_drag(Finger.TAKEN, Finger.TAKEN - at)
		_wing_touch(Finger.TAKEN, false)
		await _frames(1)
		_check(float(hud.call("wing_scroll_offset")) == rests, "%s: nor does a touch the phone takes away (%.0f -> %.0f)" % [at_start, rests, float(hud.call("wing_scroll_offset"))])
		# A finger that slides over a tile scrolls nothing.
		at = tile.get_global_rect().get_center()
		_check(not pane.has_point(at), "%s: the tiles stand outside what scrolls (%s, %s)" % [at_start, str(at), str(pane)])
		_wing_touch(at, true)
		await _frames(1)
		for i: int in 2:
			at += Vector2(0.0, 6.0)
			_wing_drag(at, Vector2(0.0, 6.0))
			await _frames(1)
		_check(float(hud.call("wing_scroll_offset")) == moved and not bool(hud.call("wing_drag_scrolling")), "%s: a finger on a tile scrolls nothing" % at_start)
		_wing_touch(at, false)
		await _frames(3)
		_check(_pressed_places(hud) == places, "%s: the tiles are where they were" % at_start)
		# A plain tap on the tile presses it.
		var before: int = presses[0]
		var tap_at: Vector2 = tile.get_global_rect().get_center()
		_wing_touch(tap_at, true)
		await _frames(1)
		_wing_touch(tap_at, false)
		await _frames(3)
		_check(presses[0] == before + 1, "%s: a tap on the tile presses it (%d)" % [at_start, presses[0] - before])
	await _free_framed_board(board)
	_settings.call("set_font_scale", 1.0)
	await _check_cut_readout()
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	_check_no_errors("the scrolling readouts")


## A finger that lands on a readout which the pane's edge cuts moves nothing
## until it swipes; the focus of a key brings that readout in view (level 57
## on the smallest phone, 320x460).
func _check_cut_readout() -> void:
	var board: Control = await _make_framed_board(57, Vector2(376.0, 540.0), true)
	var hud: Control = board.get("_hud") as Control
	var scrolls: Dictionary = hud.call("wing_scrolls") as Dictionary
	_check(scrolls.has(&"pane"), "320x460 level 57: the readouts scroll")
	if scrolls.has(&"pane"):
		var pane: Rect2 = (scrolls[&"pane"] as Dictionary)["rect"]
		var cut: Control = null
		for node: Node in hud.find_children("*", "Control", true, false):
			var part: Control = node as Control
			var box: Rect2 = part.get_global_rect()
			if part.is_visible_in_tree() and part.focus_mode == Control.FOCUS_ALL and part.mouse_filter != Control.MOUSE_FILTER_IGNORE \
					and not part is BaseButton and box.position.y < pane.end.y - 6.0 and box.end.y > pane.end.y + 2.0:
				cut = part
		_check(cut != null, "320x460 level 57: a readout is cut off at the pane's lower edge")
		if cut != null:
			var at: Vector2 = cut.get_global_rect().intersection(pane).get_center()
			Finger.press(root, at, true)
			await _frames(3)
			_check(float(hud.call("wing_scroll_offset")) == 0.0, "320x460 level 57: a finger that lands on %s moves nothing (%.0f)" % [cut.name, float(hud.call("wing_scroll_offset"))])
			Finger.press(root, at, false)
			await _frames(3)
			_check(float(hud.call("wing_scroll_offset")) == 0.0, "320x460 level 57: nor does the tap (%.0f)" % float(hud.call("wing_scroll_offset")))
			cut.release_focus()
			cut.grab_focus()
			await _frames(3)
			_check(cut.get_global_rect().end.y <= pane.end.y + 1.0, "320x460 level 57: a key's focus brings %s in view" % cut.name)
	await _free_framed_board(board)


## Where every visible button of `hud` stands.
func _pressed_places(hud: Control) -> String:
	var out: PackedStringArray = PackedStringArray()
	for node: Node in hud.find_children("*", "BaseButton", true, false):
		if (node as Control).is_visible_in_tree():
			out.append("%s %s" % [node.name, (node as Control).get_global_rect()])
	return ", ".join(out)


## Finger 0 down (`down`) or up at `at`, with the left mouse button the
## engine's touch emulation sends with it (GUI buttons read the mouse).
func _wing_touch(at: Vector2, down: bool) -> void:
	_touch(down, at)
	var mouse: InputEventMouseButton = InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = down
	mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	mouse.position = at
	mouse.global_position = at
	root.push_input(mouse, true)


## Finger 0 moves by `relative` to `at`, with its emulated mouse motion.
func _wing_drag(at: Vector2, relative: Vector2) -> void:
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = 0
	drag.position = at
	drag.relative = relative
	root.push_input(drag, true)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = at
	motion.global_position = at
	motion.relative = relative
	root.push_input(motion, true)


## A board of level `n` in a `frame` sized holder, in the portrait form or
## not; _free_framed_board() puts the form back to landscape.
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


## The grid's static glass (light-perf fix): on level 14 (it has a Barrier)
## every cell leaves its ground and glass to the GridContainer, which draws
## them for the whole board as one GridGlass mesh, the same one GridGlass
## builds for that board; the mesh follows high contrast, is kept (drawn,
## not built again) on a redraw while nothing it depends on changes, and in
## wireframe the grid is redrawn without it and each cell draws itself.
func _test_grid_glass() -> void:
	print("")
	print("--- level 14: the grid's glass in one draw ---")
	var board: Control = await _make_framed_board(14, Vector2(1280.0, 720.0), false)
	var cells: Dictionary = board.get("_cells")
	var by_grid: int = 0
	var walls: Dictionary = {}
	for pos: Vector2i in cells:
		var cell: GridCell = cells[pos]
		if cell.glass_by_grid:
			by_grid += 1
		if cell.kind == GameTypes.CellKind.WALL:
			walls[pos] = true
	_check(not cells.is_empty() and by_grid == cells.size(), "every cell leaves its glass to the grid (%d of %d)" % [by_grid, cells.size()])
	_check(not walls.is_empty(), "level 14 has a Barrier (%d)" % walls.size())
	var cell_px: float = float(board.get("_cell_size"))
	var grid_size: Vector2i = board.get("_grid_size")
	var mesh: Dictionary = board.call("grid_glass_mesh")
	var expected: Dictionary = GridGlass.build(cell_px, grid_size, walls, false)
	_check((mesh.get("points", PackedVector2Array()) as PackedVector2Array).size() > 0, "the grid built its mesh")
	_check(mesh.get("points") == expected["points"] and mesh.get("colors") == expected["colors"], "it is GridGlass.build() of this board")
	await _frames(2)
	# A redraw with nothing changed draws the kept mesh, it does not build it.
	var before: Dictionary = board.call("grid_glass_stats")
	var grid: Control = board.get("_grid")
	grid.queue_redraw()
	await _frames(2)
	var after: Dictionary = board.call("grid_glass_stats")
	_check(int(after["redraws"]) > int(before["redraws"]) and int(after["draws"]) > int(before["draws"]), "a redraw of the grid draws the mesh (%s -> %s)" % [before, after])
	_check(int(after["builds"]) == int(before["builds"]), "nothing changed, the mesh is kept, not built again (%s -> %s)" % [before, after])
	_set_setting("high_contrast_mode", &"high_contrast", true)
	await _frames(2)
	var contrast: Dictionary = board.call("grid_glass_mesh")
	_check(contrast.get("colors") == GridGlass.build(cell_px, grid_size, walls, true)["colors"], "high contrast builds the high-contrast mesh")
	_set_setting("high_contrast_mode", &"high_contrast", false)
	await _frames(2)
	_check(board.call("grid_glass_mesh").get("colors") == expected["colors"], "and back")
	# Wireframe: the grid is drawn again (set_wireframe() asks for it) and
	# leaves its mesh out, so only each cell's own outline is under the
	# wireframe; and back, the mesh again.
	var plain: Dictionary = board.call("grid_glass_stats")
	board.call("set_wireframe", true)
	await _frames(2)
	var wired: Dictionary = board.call("grid_glass_stats")
	_check(int(wired["redraws"]) > int(plain["redraws"]), "wireframe on: the grid is drawn again (%s -> %s)" % [plain, wired])
	_check(int(wired["draws"]) == int(plain["draws"]), "wireframe on: the grid leaves its mesh out (%s -> %s)" % [plain, wired])
	_check((cells.values()[0] as GridCell).wireframe, "wireframe: each cell draws its own outline")
	board.call("set_wireframe", false)
	await _frames(2)
	var back: Dictionary = board.call("grid_glass_stats")
	_check(int(back["draws"]) > int(wired["draws"]), "wireframe off: the mesh is drawn again (%s -> %s)" % [wired, back])
	await _free_framed_board(board)


## Dark Stage: an Observer keeps the light it collects. On level 1, after a
## turn that delivers, the Observer cell's observer_light() rises over
## several steps and never by more than delta / LIGHT_EASE_MIN in one step.
func _test_observer_light() -> void:
	print("")
	print("--- level 1: an Observer's light eases in ---")
	var board: Control = _make_board({"level_number": 1})
	await _frames(3)
	board.call("close_dialog")
	var session: GameSession = _session_of(board)
	_check(board.call("play_solution_step") and board.call("start_pulse"), "level 1: pulsed the stored solution")
	board.call("skip_replay")
	var collector_pos: Vector2i = Vector2i(-1, -1)
	for collector: LevelData.CollectorDef in session.grid.collectors:
		if int(_grid_cell(board, collector.pos).get("delivered")) > 0:
			collector_pos = collector.pos
			break
	_check(collector_pos != Vector2i(-1, -1), "level 1: the first turn delivers to an Observer")
	if collector_pos != Vector2i(-1, -1):
		var cell: Control = _grid_cell(board, collector_pos)
		cell.set_process(false)  # driven by hand from here
		var delta: float = 1.0 / 30.0
		var last: float = float(cell.call("observer_light"))
		_check(last < 1.0, "the fill has not jumped to full (%.3f)" % last)
		var rises: int = 0
		var biggest: float = 0.0
		for i: int in 60:
			cell.call("_process", delta)
			var now: float = float(cell.call("observer_light"))
			biggest = maxf(biggest, now - last)
			if now > last + 0.0001:
				rises += 1
			last = now
		_check(rises >= 3, "the fill rises over several steps (%d)" % rises)
		_check(biggest <= delta / UiStyle.LIGHT_EASE_MIN + 0.01, "never more than delta / LIGHT_EASE_MIN in one step (%.3f)" % biggest)
		_check(last > 0.0, "the Observer keeps its light (%.2f)" % last)
	_check_no_errors("easing an Observer's light")
	await _free_board(board)
	await _test_halo_follows_setting_flips()


## The first level where a pulse with nothing placed gives a waiting mark
## once its Observers wait (see the header), or 0.
func _waiting_level() -> int:
	var count: int = _levels.call("get_level_count")
	for n: int in range(1, count + 1):
		if not _levels.call("has_level", n):
			continue
		var data: LevelData = _levels.call("load_level", n)
		if data == null or data.collectors.size() < 2 or data.turns < 3:
			continue
		for collector: LevelData.CollectorDef in data.collectors:
			collector.waiting = true
		var probe: GameSession = GameSession.create(data)
		var result: TurnResult = probe.resolve_pulse()
		if result != null and result.waiting_after.has(1):
			return n
	return 0


func _test_waiting_marks() -> void:
	print("")
	print("--- waiting Observers: marks after the replay (spec 15.29) ---")
	var n: int = _waiting_level()
	_check(n > 0, "a level where an unfed Observer would wait (%d)" % n)
	if n <= 0:
		return
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	board.call("close_dialog")
	var session: GameSession = _session_of(board)
	for collector: LevelData.CollectorDef in session.level.collectors:
		collector.waiting = true
	board.call("_refresh_hud")
	var hud: Hud = board.get("_hud") as Hud
	var said: int = _announced.size()
	_check(board.call("start_pulse"), "level %d: pulsed with nothing placed" % n)
	var cells_before: Array[int] = []
	for collector: LevelData.CollectorDef in session.grid.collectors:
		cells_before.append(int(_grid_cell(board, collector.pos).call("waiting_marks")))
	_check(not cells_before.has(1), "no mark shows while the wave replays")
	board.call("skip_replay")
	var index: int = -1
	for collector: LevelData.CollectorDef in session.grid.collectors:
		if session.zone_waiting(collector.index) == 1:
			index = collector.index
			break
	_check(index >= 0, "the session holds a mark after the wave")
	if index >= 0:
		var collector: LevelData.CollectorDef = session.grid.collectors[index]
		var cell: Control = _grid_cell(board, collector.pos)
		_check(int(cell.call("waiting_marks")) == 1, "the cell shows one mark")
		_check(int(cell.get("need")) == collector.required + 1, "the cell counts against the need (%d)" % int(cell.get("need")))
		_check(hud.zone_waiting_marks(index) == 1, "the HUD row shows one mark")
		var readout: Control = hud.get("observers_readout") as Control
		_check(readout.accessibility_description.contains("has waited"), "the Observers readout says how long it waited (%s)" % readout.accessibility_description)
		var wave_lines: String = " | ".join(_announced.slice(said))
		_check(wave_lines.contains("%s waits for you" % Names.observer_tag(index)), "the wave's announcement has the wave-end line (%s)" % wave_lines)
		_check(wave_lines.contains("Waiting cost %d points." % GameTypes.CARE_POINTS), "and the care line, spoken as a sentence (%s)" % wave_lines)
		_check(not wave_lines.contains("Waiting: -"), "not the written form")
		for word: String in ["hungry", "starving", "neglected", "ignored", "abandoned", "should", "failed", "punished", "debt"]:
			_check(not wave_lines.to_lower().contains(word), "no \"%s\" in the wave's words" % word)
		# The ring on the real cell: a rise in need eases it down.
		cell.set_process(false)
		cell.call("set_delivered", 1)
		cell.call("_process", 5.0)
		var before: float = float(cell.call("observer_light"))
		cell.call("set_need", collector.required + 2, 2)
		var delta: float = 1.0 / 60.0
		cell.call("_process", delta)
		var after: float = float(cell.call("observer_light"))
		_check(before > 0.0 and after < before, "the ring eases down when the need rises (%.3f -> %.3f)" % [before, after])
		_check(before - after <= delta / UiStyle.LIGHT_EASE_MIN + 0.001, "never more than delta / LIGHT_EASE_MIN in one frame")
	_check_no_errors("showing waiting marks")
	await _free_board(board)


## Dark Stage: a high-contrast or reduced-motion flip mid-level hides every
## halo by the next frame, and turning it off shows them again. The full
## Observer has stopped processing by then, so only the board's redraw of
## every cell can carry the flip to it.
func _test_halo_follows_setting_flips() -> void:
	print("")
	print("--- level 1: halos follow a setting flip mid-level ---")
	var board: Control = _make_board({"level_number": 1})
	await _frames(3)
	board.call("close_dialog")
	var session: GameSession = _session_of(board)
	var emitter: Control = _grid_cell(board, session.grid.sources[0].pos)
	var observer: Control = _grid_cell(board, session.grid.collectors[0].pos)
	observer.call("set_delivered", int(observer.get("required")))
	observer.call("_process", 2.0)  # full and settled: it stops processing
	await _frames(2)
	_check(not observer.is_processing(), "the full Observer has settled")
	var cells: Array[Control] = [emitter, observer]
	var labels: PackedStringArray = PackedStringArray(["Emitter", "full Observer"])
	for i: int in cells.size():
		var glow: Node2D = cells[i].get_node_or_null(^"Glow") as Node2D
		_check(glow != null and glow.visible, "%s halo shows in the normal look" % labels[i])
	for setting: Array in [["high_contrast_mode", &"high_contrast"], ["reduced_motion", &"reduced_motion"]]:
		_set_setting(setting[0], setting[1], true)
		await _frames(1)
		for i: int in cells.size():
			var glow: Node2D = cells[i].get_node_or_null(^"Glow") as Node2D
			_check(glow != null and not glow.visible, "%s halo hidden after %s turns on" % [labels[i], setting[0]])
		_set_setting(setting[0], setting[1], false)
		await _frames(1)
		for i: int in cells.size():
			var glow: Node2D = cells[i].get_node_or_null(^"Glow") as Node2D
			_check(glow != null and glow.visible, "%s halo back after %s turns off" % [labels[i], setting[0]])
	_check_no_errors("flipping settings with halos")
	await _free_board(board)


## Plays level `n`'s stored solution with skipped replays until the session
## ends or a turn is perfect (when `stop_at_perfect`). Returns the board.
func _play_solution(n: int, stop_at_perfect: bool) -> Control:
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var guard: int = 0
	while session != null and not session.is_finished and guard < 120:
		guard += 1
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		board.call("skip_replay")
		if stop_at_perfect and session.last_result != null and session.last_result.perfect:
			break
	return board


## ONE MEANING OF READY on a level with two Observers: the stored last wave is
## ready, and a layout that is exact on one Observer and short on the other is
## not (first world).
## SPOKEN FORECAST: one announcement per edit with a forecast sentence per
## Observer whose forecast changed and the ready sentence once on becoming
## ready; the ready Observer's name says how to fire it.
func _test_spoken_forecast() -> void:
	print("")
	print("--- spoken forecast and the ready name (level 1) ---")
	_saves.call("reset_tutorials")
	var board: Control = _make_board({"level_number": 1})
	await _frames(3)
	board.call("close_dialog")
	await _frames(2)
	var session: GameSession = _session_of(board)
	var collector_pos: Vector2i = session.grid.collectors[0].pos
	var cell: Control = _grid_cell(board, collector_pos)
	var key: String = KeyBindings.active().label_for(KeyBindings.ACCEPT)
	var where: String = "row %d, column %d" % [collector_pos.y + 1, collector_pos.x + 1]
	_check(cell.accessibility_name == "Observer for Amplitude, 0 of 2 delivered, %s" % where, "empty board: the Observer says what it has and where it is ('%s')" % cell.accessibility_name)
	var target: Vector2i = board.call("guide_cell")
	_check(target != NO_CELL, "level 1: the stored first cell is known")
	var heard: int = _announcements
	_check(board.call("place_operator_at", target, GameTypes.OpType.ADDER, Vector2i.RIGHT), "level 1: the Kin is placed facing right")
	_check(_announcements == heard + 1, "the edit is one announcement (%d)" % (_announcements - heard))
	# No Pulse on level 1: the ready sentence says where Enter goes (Enter on
	# the Kin just placed would turn it; final review R3).
	_check(_last_announcement.contains("Observer: 2 of 2 after the pulse.") and _last_announcement.ends_with("Ready: tap the Observer, or press %s on it." % key),
		"placing it says the forecast and the ready sentence ('%s')" % _last_announcement)
	await _frames(2)
	# WHAT A CELL SAYS: the ring's own number, the place, how to fire it; the
	# web hears the name alone, the desktop hears the description after it.
	_check(cell.accessibility_name == "Observer for Amplitude, 2 of 2 after the pulse, %s. Ready: tap or press %s to pulse." % [where, key],
		"the ready Observer's name has the ring's number, its place and how to fire it ('%s')" % cell.accessibility_name)
	_check(not cell.accessibility_description.contains("after the pulse"),
		"and the forecast is not said a second time after it ('%s')" % cell.accessibility_description)
	# A rotate: leaving ready changes the forecast, a later one may not.
	var saw_silent: bool = false
	for _i: int in range(4):
		var before: Array = board.call("forecast")
		board.call("rotate_operator_at", target)
		var after: Array = board.call("forecast")
		var same: bool = str(before) == str(after)
		if same:
			saw_silent = true
			_check(not _last_announcement.contains("after the pulse.") and not _last_announcement.contains("Ready:"),
				"a rotate that changes nothing adds no forecast sentence ('%s')" % _last_announcement)
		else:
			_check(_last_announcement.contains("after the pulse."), "a rotate that changes it says so ('%s')" % _last_announcement)
	_check(saw_silent, "some rotate left the forecast as it was")
	await _frames(2)
	_check(board.call("remove_operator_at", target) and cell.accessibility_name == "Observer for Amplitude, 0 of 2 delivered, %s" % where,
		"a removal ends the ready name ('%s')" % cell.accessibility_name)
	_check_no_errors("in the spoken forecast")
	await _free_board(board)
	# Level 12, the start of wave 2 with wave 1's Kin kept: the number is
	# read from the session, not from the cell's state of the wave before. The
	# kept Kin brings wave 2 nothing, so the name says what is delivered; the
	# stored move brings 2 more (final review P1).
	_saves.call("mark_all_tutorials_seen")
	board = _make_board({"level_number": 12})
	await _frames(3)
	board.call("close_dialog")
	await _frames(2)
	session = _session_of(board)
	cell = _grid_cell(board, session.grid.collectors[0].pos)
	_check(board.call("play_solution_step") and board.call("start_pulse"), "level 12: wave 1 played as stored")
	board.call("skip_replay")
	await _frames(3)
	_check(session.turn_index == 1 and not session.is_finished and session.grid.operator_count() == 1,
		"level 12: wave 2 is planned with wave 1's Kin kept")
	_check(cell.accessibility_name.begins_with("Observer for Amplitude, 1 of 6 delivered, row "),
		"level 12, wave 2 with the kept Kin: no forecast, nothing changes ('%s')" % cell.accessibility_name)
	_check(board.call("play_solution_step"), "level 12: wave 2's stored move")
	await _frames(2)
	_check(cell.accessibility_name.begins_with("Observer for Amplitude, 3 of 6 after the pulse, row "),
		"level 12, wave 2 after the move: the name says what the pulse brings ('%s')" % cell.accessibility_name)
	_check_no_errors("in the forecast name on wave 2")
	await _free_board(board)


func _test_board_ready_two_observers() -> void:
	print("")
	print("--- board_ready(): two Observers (level 24) ---")
	var board: Control = _make_board({"level_number": 24})
	await _frames(3)
	var session: GameSession = _session_of(board)
	_check(not bool(board.call("board_ready")), "level 24: an empty board is not ready")
	_check(board.call("play_solution_step") and board.call("start_pulse"), "level 24: wave 1 played as stored")
	board.call("skip_replay")
	await _frames(3)
	_check(board.call("play_solution_step"), "level 24: wave 2 as stored")
	await _frames(2)
	_check(bool(board.call("board_ready")), "level 24: the stored last wave is ready")
	var ready_name: String = _grid_cell(board, session.grid.collectors[1].pos).accessibility_name
	_check(ready_name.begins_with("O2: Observer for ") and ready_name.contains(" after the pulse, row ") and ready_name.ends_with(". Ready: tap or press Enter to pulse."),
		"level 24: a ready Observer keeps its tag and its place ('%s')" % ready_name)
	var listed: Array = board.call("forecast")
	_check(listed.size() == 2, "level 24: the forecast has one entry per Observer (%s)" % str(listed))
	_check(board.call("_follow_wave_line_for", false) == "Now tap an Observer to send this wave.",
		"level 24: the wave line without Pulse's word says 'an Observer' ('%s')" % board.call("_follow_wave_line_for", false))
	var mixed: bool = false
	var placed: Array[Dictionary] = []
	for entry: Dictionary in HintPlanner.arrangement_of(session):
		placed.append(entry)
	for entry: Dictionary in placed:
		board.call("remove_operator_at", entry["pos"])
		var after: Array = board.call("forecast")
		var states: Array = []
		for item: Dictionary in after:
			states.append(item["state"])
		if states.has(GameTypes.ZONE_EXACT) and not states.has(GameTypes.ZONE_OVER) and states.has(GameTypes.ZONE_SHORT):
			mixed = true
			_check(not bool(board.call("board_ready")), "level 24: exact on one Observer, short on another is not ready (%s)" % str(after))
		board.call("place_operator_at", entry["pos"], entry["type"], entry["dir"])
	_check(mixed, "level 24: some removal leaves one Observer exact and one short")
	# Several Observers: the ready sentence says "an Observer".
	if not placed.is_empty():
		var first: Dictionary = placed[0]
		board.call("remove_operator_at", first["pos"])
		board.call("place_operator_at", first["pos"], first["type"], first["dir"])
		# Level 24 shows Pulse: the ready sentence is the ready line's pattern
		# (final review R3).
		_check(bool(board.call("board_ready")) and _last_announcement.ends_with("Ready: Pulse, or tap an Observer."),
			"level 24: with two Observers the ready sentence says 'an Observer' ('%s')" % _last_announcement)
		# A later edit while the board stays ready ends with the old ready line.
		var spare: int = _stocked_type(session)
		var free: Vector2i = NO_CELL
		for gx: int in session.level.grid_size.x:
			for gy: int in session.level.grid_size.y:
				if session.grid.can_place(maxi(spare, 0), Vector2i(gx, gy)):
					free = Vector2i(gx, gy)
		if spare >= 0 and free != NO_CELL:
			board.call("place_operator_at", free, spare, Vector2i.RIGHT)
			if bool(board.call("board_ready")):
				_check(_last_announcement.ends_with("Now Pulse, or tap an Observer.") and not _last_announcement.contains("Ready:"),
					"level 24: a later edit while ready ends with the ready line ('%s')" % _last_announcement)
	await _free_board(board)


## READY needs no stored layout: an injected level with two winning layouts
## (a Kin on the second or the third cell of the row), the NON-stored one placed.
## Also the wave line's no-word form with one Observer, and Pulse's bare form.
func _test_board_ready_second_layout() -> void:
	print("")
	print("--- board_ready(): a second, non-stored winning layout ---")
	var board: Control = _make_board({"level_number": 1})
	await _frames(3)
	board.call("close_dialog")
	var data: LevelData = LevelData.from_dict({
		"number": 1, "name": "Two ways", "grid_size": [4, 3],
		"operators_available": {"adder": 1},
		"sources": [{"position": [0, 1], "type": "red", "direction": "right", "density": 1, "wave": [1]}],
		"collection_zones": [{"position": [3, 1], "accepts": ["red"], "required": 1}],
		"entropy": null, "stars": {"1_star": 0, "2_star": 100, "3_star": 200},
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [1, 1], "dir": "right"}]}],
	})
	_check(data.is_valid(), "the injected level is valid: %s" % str(data.errors))
	var session: GameSession = GameSession.create(data)
	board.call("_stop_everything")
	board.call("_clear_grid")
	board.set("level", data)
	board.set("session", session)
	board.set("_grid_size", data.grid_size)
	board.call("_build_grid")
	board.call("_enter_plan", "", "")
	await _frames(2)
	# The stored solution is the Kin on (1, 1); this layout is the Kin on (2, 1), in the same path.
	_check(board.call("place_operator_at", Vector2i(2, 1), GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT),
		"two-way level: the Kin is placed on the cell the stored solution does not use")
	_check(bool(board.call("board_ready")) and _says_ready(board),
		"two-way level: the non-stored winning layout is ready, with the ready line ('%s')" % _status_label_of(board).text)
	_check(board.call("_follow_wave_line_for", false) == "Now tap the Observer to send the stream.",
		"one Observer: the wave line without Pulse's word says 'the Observer' ('%s')" % board.call("_follow_wave_line_for", false))
	# Pulse showing only its triangle: the ready line takes its no-word form.
	var hud: Node = board.get_node("HUD")
	hud.set("_pulse_bare", true)
	hud.call("_show_pulse_face")
	await _frames(2)
	_check(not bool(hud.call("pulse_word_shown")) and [board.call("_ready_line", true) as String, board.call("_ready_short", false) as String,
		board.call("_ready_tiny", false) as String].has(_status_label_of(board).text) and _status_label_of(board).text != "Now Pulse, or tap the Observer.",
		"two-way level: without Pulse's word the ready line names the Observer ('%s')" % _status_label_of(board).text)
	await _free_board(board)


func _first_level_with_perfect_turn() -> int:
	var count: int = _levels.call("get_level_count")
	for n: int in range(1, count + 1):
		if not _levels.call("has_level", n):
			continue
		var level: LevelData = _levels.call("load_level", n)
		var session: GameSession = GameSession.create(level)
		while not session.is_finished:
			if not session.apply_actions(session.solution_actions_for_current_turn()):
				break
			var result: TurnResult = session.resolve_pulse()
			if result == null:
				break
			if result.perfect and not session.is_finished:
				return n
	return 0


## A board on level `n` in the middle of the light of its first perfect wave
## that is not its last (played by hand, frame by frame; the board's own
## frame loop stays off).
func _board_in_perfect_light(n: int) -> Control:
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	board.set_process(false)
	var session: GameSession = _session_of(board)
	var guard: int = 0
	while session != null and not session.is_finished and guard < 40:
		guard += 1
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		if not session.last_result.perfect or session.is_finished:
			board.call("skip_replay")
			continue
		var frames: int = 0
		while board.call("is_replaying") and frames < 3000:
			frames += 1
			board.call("_process", 1.0 / 60.0)
			if board.call("get_crystal_state").get("mode") == &"perfect":
				return board
		return board
	return board


func _test_crystal_accessibility() -> void:
	print("")
	print("--- crystal effects: reduced motion and high contrast ---")
	var perfect_level: int = _first_level_with_perfect_turn()
	_check(perfect_level > 0, "a level has a perfect turn before its end (level %d)" % perfect_level)
	if perfect_level > 0:
		var board: Control = await _board_in_perfect_light(perfect_level)
		var state: Dictionary = board.call("get_crystal_state")
		_check(state.get("mode") == &"perfect" and board.call("is_replaying"), "level %d: a perfect wave's light runs in its replay" % perfect_level)
		# The field runs on the engine's frames, the replay stands still.
		await _frames(5)
		state = board.call("get_crystal_state")
		_check(state.get("mode") == &"perfect" and float(state.get("flood_alpha", 0.0)) > 0.0, "the grid floods with light (%s)" % str(state))
		_check(not bool(state.get("reduced", true)) and not bool(state.get("high_contrast", true)), "the flood was started with normal settings")
		# Settings changed while the flood shows restyle it at once.
		_set_setting("reduced_motion", &"reduced_motion", true)
		state = board.call("get_crystal_state")
		_check(bool(state.get("reduced", false)) and is_zero_approx(float(state.get("flood_alpha", 1.0))) and float(state.get("facet_alpha", 0.0)) > 0.0,
			"reduced motion switched on mid-flood: static facets, no light (%s)" % str(state))
		_set_setting("reduced_motion", &"reduced_motion", false)
		_set_setting("high_contrast_mode", &"high_contrast", true)
		state = board.call("get_crystal_state")
		_check(bool(state.get("high_contrast", false)) and is_zero_approx(float(state.get("flood_alpha", 1.0))) and state.get("color") == UiStyle.color(&"status.good"),
			"high contrast switched on mid-flood: no glow, the high-contrast colour (%s)" % str(state))
		_set_setting("high_contrast_mode", &"high_contrast", false)
		# Deuteranopia overrides status.good (UiStyle.COLOR_BLIND_OVERRIDES);
		# tritanopia does not, so it could not show a restyle.
		var normal_good: Color = UiStyle.color(&"status.good")
		state = board.call("get_crystal_state")
		_check(state.get("color") == normal_good, "the flood starts in the normal status.good (%s)" % str(state.get("color")))
		_set_setting("color_blind_mode", &"color_blind_mode", &"deuteranopia")
		state = board.call("get_crystal_state")
		var cb_good: Color = UiStyle.color(&"status.good")
		_check(cb_good != normal_good and state.get("color") == cb_good and not bool(state.get("high_contrast", true)),
			"deuteranopia switched on mid-flood: the flood takes its colour (%s, normal %s)" % [str(state.get("color")), str(normal_good)])
		_set_setting("color_blind_mode", &"color_blind_mode", &"off")
		await _free_board(board)

		# Reduced motion: nothing flares up between two waves (the banner says
		# "PERFECT WAVE"); static facets after a level's last wave.
		_set_setting("reduced_motion", &"reduced_motion", true)
		board = await _board_in_perfect_light(perfect_level)
		state = board.call("get_crystal_state")
		_check(state.get("mode") == &"" and not board.call("is_replaying"), "reduced motion: no facets between two waves (%s)" % str(state))
		await _free_board(board)
		board = await _play_solution(perfect_level, false)
		state = board.call("get_crystal_state")
		_check(state.get("mode") == &"perfect" and bool(state.get("reduced", false)), "reduced motion: a perfect last wave still crystallizes")
		_check(is_equal_approx(float(state.get("progress", 0.0)), 1.0) and is_zero_approx(float(state.get("flood_alpha", 1.0))), "reduced motion: no wave and no flash of light (%s)" % str(state))
		await _free_board(board)
		_set_setting("reduced_motion", &"reduced_motion", false)

		_set_setting("high_contrast_mode", &"high_contrast", true)
		board = await _board_in_perfect_light(perfect_level)
		await _frames(5)
		state = board.call("get_crystal_state")
		_check(state.get("mode") == &"perfect" and is_zero_approx(float(state.get("flood_alpha", 1.0))) and float(state.get("facet_alpha", 0.0)) > 0.0, "high contrast: facets without glow (%s)" % str(state))
		await _free_board(board)
		_set_setting("high_contrast_mode", &"high_contrast", false)

	var finale: int = GameTypes.LEVEL_COUNT
	if _levels.call("has_level", finale):
		_set_setting("reduced_motion", &"reduced_motion", true)
		var board: Control = await _play_solution(finale, false)
		var session: GameSession = _session_of(board)
		if session.outcome == GameTypes.OUTCOME_WIN:
			var state: Dictionary = board.call("get_crystal_state")
			_check(state.get("mode") == &"finale" and is_equal_approx(float(state.get("progress", 0.0)), 1.0), "reduced motion: the finale is crystallized at once (%s)" % str(state))
			_check(is_zero_approx(float(state.get("flood_alpha", 1.0))), "reduced motion: the finale has no light")
			await _frames(10)
			state = board.call("get_crystal_state")
			_check(state.get("mode") == &"finale", "reduced motion: the finale holds")
		else:
			_check(false, "level %d: the stored solution wins" % finale)
		await _free_board(board)
		_set_setting("reduced_motion", &"reduced_motion", false)
		_set_setting("high_contrast_mode", &"high_contrast", true)
		board = await _play_solution(finale, false)
		var hc_state: Dictionary = board.call("get_crystal_state")
		_check(hc_state.get("mode") == &"finale" and bool(hc_state.get("high_contrast", false)), "high contrast: the finale crystallizes")
		await _frames(30)
		hc_state = board.call("get_crystal_state")
		_check(is_zero_approx(float(hc_state.get("flood_alpha", 1.0))) and float(hc_state.get("facet_alpha", 0.0)) > 0.0, "high contrast: the finale has no glow (%s)" % str(hc_state))
		await _free_board(board)
		_set_setting("high_contrast_mode", &"high_contrast", false)
	await _frames(2)
	_check_no_errors("with the crystal effects")


## The operators' light and what is left behind (spec 15.33, plan T8b) on
## the real board: see the header.
func _test_operator_lights() -> void:
	print("")
	print("--- The operators' light and what a Tide leaves behind ---")
	var count: int = _levels.call("get_level_count")
	var totals: Dictionary = {"lit": {}, "remains": {}, "rays": 0, "rings": 0, "motes": 0, "ghost_signs": 0, "frames": 0}
	for n: int in [35, 58]:
		if n > count or not _levels.call("has_level", n):
			continue
		await _test_operator_lights_on(n, &"full", totals)
	var lit: Dictionary = totals["lit"]
	for kind: StringName in OPERATOR_EFFECTS:
		_check(int(lit.get(kind, 0)) > 0, "the light %s played (%d landings)" % [kind, int(lit.get(kind, 0))])
	var left: Dictionary = totals["remains"]
	_check(int(left.get(ParticleSpawner.REMAINS_GHOST, 0)) > 0 and int(left.get(ParticleSpawner.REMAINS_SKIN, 0)) > 0, "a Tide left ghosts and skins behind (%s)" % left)
	_check(totals["rays"] > 0 and totals["rings"] > 0 and totals["motes"] > 0, "a split had rays, a copy rings, a merge motes (%d, %d, %d)" % [totals["rays"], totals["rings"], totals["motes"]])
	_check(totals["ghost_signs"] > 0, "a ghost over its operator's cell was under that operator's sign (%d frames)" % totals["ghost_signs"])
	if 58 <= count and _levels.call("has_level", 58):
		# High contrast: no light, but a Tide still leaves its remains (drawn
		# as a fading outline). Reduced motion, with high contrast or
		# without: neither.
		for mode: StringName in [&"contrast", &"reduced", &"contrast_reduced"]:
			var none: Dictionary = {"lit": {}, "remains": {}, "rays": 0, "rings": 0, "motes": 0, "ghost_signs": 0, "frames": 0}
			var contrast: bool = mode != &"reduced"
			var reduced: bool = mode != &"contrast"
			_set_setting("high_contrast_mode", &"high_contrast", contrast)
			_set_setting("reduced_motion", &"reduced_motion", reduced)
			await _test_operator_lights_on(58, mode, none)
			_set_setting("high_contrast_mode", &"high_contrast", false)
			_set_setting("reduced_motion", &"reduced_motion", false)
			await _frames(2)
			_check((none["lit"] as Dictionary).is_empty(), "%s: no operator light (%s)" % [mode, none["lit"]])
			if reduced:
				_check((none["remains"] as Dictionary).is_empty() and int(none["frames"]) == 0,
					"%s: nothing left behind (%s)" % [mode, none])
			else:
				_check(not (none["remains"] as Dictionary).is_empty(), "%s: a Tide leaves its outline behind (%s)" % [mode, none["remains"]])
		await _test_skip_lets_lights_fall(58)


## A skip in the middle of a lit replay (level `n`) lets the operators'
## lights and what was left behind fall on their own: nothing goes from lit
## to nothing in one frame.
func _test_skip_lets_lights_fall(n: int) -> void:
	var name: String = "skip with lights on, level %d" % n
	var board: Control = await _make_framed_board(n, Vector2(1280.0, 1280.0), false)
	board.set_process(false)
	board.call("set_cascade_speed", 1.0)
	var layer: ParticleSpawner = _layer(board, "ParticleLayer") as ParticleSpawner
	var lit: float = 0.0
	var frames: int = 0
	if board.call("play_solution_step") and board.call("start_pulse"):
		while board.call("is_replaying") and frames < 4000 and lit < 0.5:
			await _step_lights(board)
			frames += 1
			for kind: StringName in OPERATOR_EFFECTS:
				for effect: Dictionary in layer.effects_of(kind):
					lit = maxf(lit, ParticleSpawner.effect_alpha(effect))
	_check(lit >= 0.5 and board.call("is_replaying"), "%s: a piece light is lit mid-replay (%.2f)" % [name, lit])
	var remains_before: int = layer.remains_count()
	board.call("skip_replay")
	_check(not board.call("is_replaying"), "%s: the replay ended" % name)
	var after: float = 0.0
	for kind: StringName in OPERATOR_EFFECTS:
		for effect: Dictionary in layer.effects_of(kind):
			after = maxf(after, ParticleSpawner.effect_alpha(effect))
	_check(after >= lit - 0.05, "%s: the light is not cut by the skip (%.2f before, %.2f after)" % [name, lit, after])
	_check(layer.remains_count() >= remains_before, "%s: what was left behind plays on (%d before, %d after)" % [name, remains_before, layer.remains_count()])
	var left: int = 0
	while layer.effect_count() + layer.remains_count() + layer.meeting_count() > 0 and left < 600:
		await _step_lights(board)
		left += 1
	_check(layer.effect_count() == 0 and layer.remains_count() == 0 and layer.meeting_count() == 0,
		"%s: they fall to nothing on their own (%d frames)" % [name, left])
	# Skipped while a Tide's ghost falls, then an operator edit: the ghost
	# falls on, but draws no sign the grid no longer has.
	var session: GameSession = _session_of(board)
	var signed_cell: Vector2i = Vector2i(-1, -1)
	var waves: int = 0
	while signed_cell.x < 0 and session != null and not session.is_finished and waves < 6:
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		waves += 1
		frames = 0
		while board.call("is_replaying") and frames < 4000 and signed_cell.x < 0:
			await _step_lights(board)
			frames += 1
			for remains_entry: Dictionary in layer.remains():
				if remains_entry.has("op") and session.grid.get_operator(remains_entry["cell"]) != null:
					signed_cell = remains_entry["cell"]
		board.call("skip_replay")
		await _step_lights(board)
	_check(signed_cell.x >= 0 and layer.remains_count() > 0, "%s: a skip mid-replay keeps a Tide's falling ghost (on %s)" % [name, signed_cell])
	if signed_cell.x >= 0 and not session.is_finished:
		_check(session.remove_operator(signed_cell), "%s: the Tide under the falling ghost is removed" % name)
		var stale: int = 0
		for remains_entry: Dictionary in layer.remains():
			if remains_entry.has("op"):
				stale += 1
		_check(stale == 0 and layer.remains_count() > 0, "%s: after the edit the ghosts fall on without a sign (%d with one)" % [name, stale])
	await _free_framed_board(board)
	_check_no_errors(name)


## Level `n` played to its end at cascade speed 1, stepped at 1/60 s.
func _test_operator_lights_on(n: int, mode: StringName, totals: Dictionary) -> void:
	var name: String = "operator lights, level %d (%s)" % [n, mode]
	var board: Control = await _make_framed_board(n, Vector2(1280.0, 1280.0), false)
	board.set_process(false)
	board.call("set_cascade_speed", 1.0)
	var session: GameSession = _session_of(board)
	var layer: ParticleSpawner = _layer(board, "ParticleLayer") as ParticleSpawner
	var lights_node: Node = layer.get_node_or_null("Lights")
	var remains_node: Node = layer.get_node_or_null("Remains")
	var cell_px: float = layer.cell_size
	var step_seconds: float = 0.0
	var waves: int = 0
	var strangers: int = 0
	var misplaced: int = 0
	var dark_landings: int = 0
	var early: int = 0
	var fast: int = 0
	var hidden: int = 0
	var over: int = 0
	var bright: int = 0
	var far: int = 0
	var restarted: int = 0
	var above: int = 0
	var first_bad: String = ""
	while session != null and not session.is_finished and waves < 12:
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		waves += 1
		step_seconds = float(board.get("_step_seconds"))
		var plan: OperatorEffectPlan = board.call("effect_plan")
		var landed_keys: Dictionary[String, bool] = {}
		var seen_before_landing: Dictionary[String, bool] = {}
		var last_alpha: Dictionary[Vector2, float] = {}
		var ages: Dictionary[String, float] = {}
		var frames: int = 0
		while board.call("is_replaying") and frames < 40000:
			await _step_lights(board)
			frames += 1
			if not board.call("is_replaying"):
				break
			var where: Dictionary = board.call("replay_position")
			var step: int = where["step"]
			var landed: bool = where["landed"]
			var top_under: int = maxi(lights_node.get_index() if lights_node != null else 99, remains_node.get_index() if remains_node != null else 99)
			for particle: Particle in layer.all_particles():
				if not particle.visible:
					hidden += 1
				if particle.get_index() < top_under:
					above += 1
			# Every operator light on screen belongs to an entry of the plan.
			var now_alpha: Dictionary[Vector2, float] = {}
			for kind: StringName in OPERATOR_EFFECTS:
				for effect: Dictionary in layer.effects_of(kind):
					totals["frames"] += 1
					var alpha: float = ParticleSpawner.effect_alpha(effect)
					var pos: Vector2 = effect["pos"]
					now_alpha[pos] = alpha
					if alpha - float(last_alpha.get(pos, 0.0)) > LIGHT_DT / UiStyle.LIGHT_EASE_MIN + 0.001:
						fast += 1
					var acts: Array = effect["acts"]
					for act: Dictionary in acts:
						var key: String = act["key"]
						var entry: Dictionary = plan.entry(key)
						if entry.is_empty() or ReplayLooks.effect_kind(int(entry["op"])) != kind:
							strangers += 1
							continue
						if not pos.is_equal_approx(layer.cell_center(entry["cell"])):
							misplaced += 1
						var after: float = float(step) + float(where["fraction"]) - (float(entry["step"]) + float(where["land_fraction"]))
						if int(entry["step"]) > step or (int(entry["step"]) == step and not landed):
							seen_before_landing[key] = true
							# Nothing of the outcome shows before the landing.
							if float(act["u"]) >= 0.0:
								early += 1
						elif absf(float(act["u"]) - maxf(after, 0.0)) > 0.02:
							early += 1
							if first_bad.is_empty():
								first_bad = "%s: u %.3f, the replay is %.3f steps after its landing" % [key, float(act["u"]), after]
						if act.has("rays") and float(act["u"]) > 0.3:
							totals["rays"] += (act["rays"] as Array).size()
						if int(act.get("rings", 0)) > 0 and float(act["u"]) > 0.3:
							totals["rings"] += 1
						if int(act.get("motes", 0)) > 0 and float(act["u"]) < 0.0 and float(act["age"]) > 0.1:
							totals["motes"] += 1
			last_alpha = now_alpha
			# On its landing each acting operator's light is at its peak.
			if landed:
				for entry: Dictionary in plan.of_step(step):
					var key: String = entry["key"]
					if landed_keys.has(key):
						continue
					landed_keys[key] = true
					var kind: StringName = ReplayLooks.effect_kind(int(entry["op"]))
					var found: float = -1.0
					for effect: Dictionary in layer.effects_of(kind):
						if (effect["pos"] as Vector2).is_equal_approx(layer.cell_center(entry["cell"])):
							found = ParticleSpawner.effect_alpha(effect)
					if found >= 0.0:
						var lit: Dictionary = totals["lit"]
						lit[kind] = int(lit.get(kind, 0)) + 1
					# The first arrivals of a pulse come sooner than a light may rise.
					var in_time: bool = (float(step) + float(where["land_fraction"])) * step_seconds >= StageLight.RISE_SECONDS
					if mode == &"full" and (found < 0.0 or (in_time and found < 0.95) or (in_time and not seen_before_landing.has(key))):
						dark_landings += 1
						if first_bad.is_empty():
							first_bad = "%s (%s) at its landing: light %.2f, seen before %s" % [key, kind, found, seen_before_landing.has(key)]
			# What is left behind.
			var remains: Array[Dictionary] = layer.remains()
			if remains.size() > ParticleSpawner.REMAINS_MAX:
				over += 1
			var seen: Dictionary[String, float] = {}
			for left: Dictionary in remains:
				totals["frames"] += 1
				var key: String = left["key"]
				var age: float = left["age"]
				seen[key] = age
				if ages.has(key) and age < ages[key]:
					restarted += 1
				if not ages.has(key):
					var by_kind: Dictionary = totals["remains"]
					by_kind[left["kind"]] = int(by_kind.get(left["kind"], 0)) + 1
				if ParticleSpawner.remains_alpha(left) > Particle.GLASS_ALPHA + 0.001:
					bright += 1
				var at: Vector2 = ParticleSpawner.remains_place(left)
				var home: Vector2 = layer.cell_center(left["cell"])
				if at.distance_to(home) > cell_px * 0.5 + 0.5:
					far += 1
				var op: OperatorBase = session.grid.get_operator(left["cell"])
				if op == null or op.type != GameTypes.OpType.SUBTRACTOR:
					strangers += 1
				elif left["kind"] == ParticleSpawner.REMAINS_GHOST and int(left["op"]) == op.type and (left["dir"] as Vector2i) == op.dir:
					totals["ghost_signs"] += 1
			ages = seen
	_check(session.is_finished and waves > 0, "%s: played to its end (%d waves)" % [name, waves])
	_check(hidden == 0, "%s: no particle is ever hidden (%d)" % [name, hidden])
	if mode == &"full":
		_check(strangers == 0 and misplaced == 0, "%s: every operator light and everything left behind belongs to an acting operator, on its cell (%d, %d)" % [name, strangers, misplaced])
		_check(dark_landings == 0, "%s: each acting operator's light started before its landing and peaks on it (%d; %s)" % [name, dark_landings, first_bad])
		_check(early == 0, "%s: a light's shape follows the replay: nothing of the outcome before the landing (%d; %s)" % [name, early, first_bad])
		_check(fast == 0, "%s: no operator light rises faster than LIGHT_EASE_MIN (%d)" % [name, fast])
		_check(over == 0 and bright == 0 and restarted == 0, "%s: at most %d things left behind, none brighter than a bead in the glass, none started over (%d, %d, %d)" % [name, ParticleSpawner.REMAINS_MAX, over, bright, restarted])
		_check(far == 0, "%s: what is left behind stays within half a cell of its operator (%d)" % [name, far])
		_check(above == 0 and lights_node != null and remains_node != null, "%s: the light and the remains are under the particles (%d)" % [name, above])
	await _free_framed_board(board)
	_check_no_errors(name)


# ----------------------------------------------------------------------------
# Dark Stage lights: when they come on, setting flips, rewind, the budget
# ----------------------------------------------------------------------------

## Every Dark Stage light check, at 1280x1280 (room for the floor
## reflection under level 45's grid) and again upright at 390x664, where the
## reflection must never show.
func _test_stage_lights() -> void:
	var echo: Dictionary = _find_turn(&"echo")
	var passing: Dictionary = _find_turn(&"pass")
	_check(not echo.is_empty(), "a stored solution has an Echo that acts (level %d, wave %d)" % [
		int(echo.get("n", 0)), int(echo.get("turn", -1)) + 1])
	_check(not passing.is_empty(), "a stored solution has a piece that only lets particles pass (level %d, wave %d)" % [
		int(passing.get("n", 0)), int(passing.get("turn", -1)) + 1])
	# Full (the aura shaders), then the Light level (the texture auras; look
	# port T4), then upright.
	for form: Array in [[Vector2(1280.0, 1280.0), false, LookLevel.FULL], [Vector2(1280.0, 1280.0), false, LookLevel.LIGHT],
			[Vector2(390.0, 664.0), true, LookLevel.FULL]]:
		var frame: Vector2 = form[0]
		var portrait: bool = form[1]
		var graphics: StringName = form[2]
		_set_setting("graphics", &"graphics", graphics)
		var label: String = "%dx%d%s%s" % [int(frame.x), int(frame.y), " upright" if portrait else "",
			" at Light" if graphics == LookLevel.LIGHT else ""]
		print("")
		print("--- Dark Stage lights at %s ---" % label)
		_upright_reflections = 0
		if not echo.is_empty():
			await _test_lit_on_act_and_modes(echo, frame, portrait, label)
			await _test_rewind_dims_lights(echo, frame, portrait, label)
			# The stage lights its operators at Full only (LookLevel.stage_operators).
			if graphics == LookLevel.FULL:
				await _test_removed_light_fades(echo, frame, portrait, label)
		if not passing.is_empty():
			await _test_pass_stays_dark(passing, frame, portrait, label)
		await _test_light_budget(frame, portrait, label)
		if not portrait:
			await _test_no_effect_dropped(29, false, label)
			await _test_no_effect_dropped(64, false, label)
			await _test_no_effect_dropped(29, true, label)
			await _test_no_effect_dropped(64, true, label)
		if portrait:
			_check(_upright_reflections == 0, "%s: the reflection never shows in any stepped frame (%d)" % [label, _upright_reflections])
	_set_setting("graphics", &"graphics", LookLevel.FULL)


## Look port T5: on level 44's first wave every operator's light is at its
## peak within one frame of its particle's arrival (ReplayLightPlan's
## arrivals, which follow the board's steps), the wave's fronts crest on
## the same arrivals and light, and a skip lets every light fall.
## Spec 15.34 (the wave chips are gone): the wave readout speaks the whole
## next wave, one sentence per Emitter (the chips' own words, captured from
## the build that still had the chips), and the HUD has no WavePreview.
func _test_wave_readout_speaks_next_wave() -> void:
	print("")
	print("--- the wave readout speaks the next wave (level 44) ---")
	var board: Control = await _make_board({"level_number": 44})
	await _frames(4)
	var hud: Node = board.get_node("HUD")
	var indicator: Control = hud.find_child("WaveIndicator", true, false) as Control
	_check(board.find_child("WavePreview", true, false) == null, "level 44: no WavePreview chips on the board")
	# Written from level 44's sources (spec 15.38 board, waves of 2026-12-02):
	# waves [2, 5, 5] right, [2, 5, 6] up, [1, 3, 0] up, and a fourth Emitter silent until
	# wave 3, which a wave without it leaves out.
	var first: String = "Next wave: 2 Amplitude circle particles from Emitter 1, moving right; 2 Amplitude circle particles from Emitter 2, moving up; 1 Frequency square particle from Emitter 3, moving up."
	var second: String = "Next wave: 5 Amplitude circle particles from Emitter 1, moving right; 5 Amplitude circle particles from Emitter 2, moving up; 3 Frequency square particles from Emitter 3, moving up."
	_check(indicator != null and indicator.accessibility_description == first,
		"level 44: the readout's description is the whole wave ('%s')" % ("" if indicator == null else indicator.accessibility_description.left(60)))
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(4)
	_check(indicator != null and indicator.accessibility_description == second,
		"level 44: after one pulse it speaks the next wave ('%s')" % ("" if indicator == null else indicator.accessibility_description.left(60)))
	await _free_board(board)


func _test_wave_in_sync() -> void:
	print("")
	print("--- Pulse, wave and lights in sync (level 44) ---")
	_set_setting("graphics", &"graphics", LookLevel.FULL)
	var board: Control = await _driven_board(44, 0, Vector2(1280.0, 1280.0), false)
	_check(board.call("start_pulse"), "level 44: start_pulse()")
	var plan: RefCounted = board.call("light_plan")
	var waves: Control = board.call("wave_layer")
	_check(plan != null and waves != null and waves.get_parent() == board, "level 44: a light plan and the WaveLayer")
	if plan == null or waves == null:
		board.call("skip_replay")
		await _free_framed_board(board)
		return
	_check(waves.get_index() > _layer(board, "PathLayer").get_index() and waves.get_index() < _layer(board, "OperatorLayer").get_index(),
		"level 44: the WaveLayer is between PathLayer and OperatorLayer")
	var pulse_at: float = board.call("look_clock")
	var hits: Array = plan.get("hits")
	var fronts: Array = plan.get("fronts")
	_check(not hits.is_empty() and not fronts.is_empty(), "level 44: operators act and send fronts (%d hits, %d fronts)" % [hits.size(), fronts.size()])
	for front: Dictionary in fronts:
		var crest: float = front["t_crest"]
		var crest_on_a_hit: bool = false
		for hit: Dictionary in hits:
			crest_on_a_hit = crest_on_a_hit or is_equal_approx(float(hit["arrival"]), crest)
		# An early front crests late (it takes its whole rise after the
		# press, never faster): the plan's own lead after the pulse.
		var late: bool = is_equal_approx(crest, pulse_at + ReplayLightPlan.front_lead(float(front["speed"])))
		_check(crest_on_a_hit or late, "level 44: front %s crests on an arrival, or late after the press" % front["key"])
		_check(ReplayLightPlan.front_start(front) >= pulse_at - 0.0001, "level 44: front %s starts after the press" % front["key"])
	# Peaks: the frames where a view stops rising.
	var rising: Dictionary[Vector2i, bool] = {}
	var before: Dictionary[Vector2i, float] = {}
	var peaks: Dictionary[Vector2i, Array] = {}
	# Every frame's light per pill: Vector2(look clock, level).
	var series: Dictionary[Vector2i, Array] = {}
	var waves_lit: int = 0
	var frames: int = 0
	var end_at: float = pulse_at
	for hit: Dictionary in hits:
		end_at = maxf(end_at, float(hit["arrival"]))
	while float(board.call("look_clock")) < end_at + 0.3 and frames < 2400:
		var prev_clock: float = board.call("look_clock")
		await _step_lights(board)
		frames += 1
		var now: float = board.call("look_clock")
		waves_lit = maxi(waves_lit, int(waves.call("lit_fronts")))
		for view: OperatorView in _views_of(board):
			var cell: Vector2i = view.grid_pos
			var level: float = view.light_level()
			if not series.has(cell):
				series[cell] = []
			series[cell].append(Vector2(now, level))
			var last: float = before.get(cell, 0.0)
			if level > last + 0.000001:
				rising[cell] = true
			elif rising.get(cell, false) and level < last - 0.000001:
				rising[cell] = false
				if not peaks.has(cell):
					peaks[cell] = []
				# Full was reached inside the previous frame or this one.
				peaks[cell].append(Vector2(prev_clock - LIGHT_DT, now))
			before[cell] = level
	var checked: int = 0
	var lit_checked: int = 0
	for hit: Dictionary in hits:
		var arrival: float = hit["arrival"]
		if arrival - pulse_at < StageLight.RISE_SECONDS:
			continue
		var cell: Vector2i = hit["cell"]
		# A hit whose rise starts on a dark pill must peak on its arrival
		# (the check after this block). A hit that starts while an earlier
		# hit on the same pill is still lit rises from that level
		# (StageLight.hit(): no dip), so it reaches full sooner than its
		# arrival and may start to fall before it. Level 44 since spec
		# 15.38: the Tide at (5, 3) acts at 0.91 and 1.96 s after the press;
		# the second rise starts at 1.46 on a pill still falling from the
		# first, peaks at 1.80 and is at 0.78 on its arrival. That early peak
		# is an owner look question (Task 23 report, fix round 1). Such a
		# hit is held to the weaker true rules instead, so a light that
		# comes late or is cut is still caught: the pill peaks within its
		# rise before the arrival (never after it), and from that peak to
		# the arrival it falls no faster than FALL_SECONDS allows (one frame
		# of slack).
		var on_lit_pill: bool = false
		for other: Dictionary in hits:
			var other_arrival: float = other["arrival"]
			on_lit_pill = on_lit_pill or (other["cell"] == cell and other_arrival < arrival - 0.0001
					and arrival - StageLight.RISE_SECONDS < other_arrival + StageLight.FALL_SECONDS)
		if on_lit_pill:
			var peak_at: float = -1.0
			for span: Vector2 in peaks.get(cell, []):
				if span.y >= arrival - StageLight.RISE_SECONDS - 0.0001 and span.x <= arrival + LIGHT_DT + 0.0001:
					peak_at = maxf(peak_at, span.x)
			var at_arrival: float = -1.0
			var worst_step: float = 0.0
			var prior: float = -1.0
			for sample: Vector2 in series.get(cell, []):
				if peak_at < 0.0 or sample.x < peak_at - 0.0001 or sample.x > arrival + LIGHT_DT + 0.0001:
					continue
				if prior >= 0.0:
					worst_step = maxf(worst_step, prior - sample.y)
				prior = sample.y
				at_arrival = sample.y
			var least_left: float = 1.0 - (arrival - peak_at + LIGHT_DT) / StageLight.FALL_SECONDS - 0.001
			_check(peak_at >= 0.0 and at_arrival >= least_left and worst_step <= LIGHT_DT / StageLight.FALL_SECONDS + 0.0001,
				"level 44: the still-lit operator at %s peaks within the rise before its arrival %.3f, never after, and falls no faster than FALL_SECONDS (peak %.3f, %.3f on arrival of at least %.3f, worst %.4f a frame)" % [cell, arrival - pulse_at, peak_at - pulse_at, at_arrival, least_left, worst_step])
			lit_checked += 1
			continue
		var near: bool = false
		for span: Vector2 in peaks.get(cell, []):
			near = near or (arrival >= span.x - LIGHT_DT - 0.0001 and arrival <= span.y + LIGHT_DT + 0.0001)
		_check(near, "level 44: the operator at %s peaks within one frame of its arrival %.3f (peaks %s)" % [cell, arrival - pulse_at, str(peaks.get(cell, []))])
		checked += 1
	_check(checked >= 1, "level 44: arrivals after 0.5 s checked (%d)" % checked)
	_check(lit_checked >= 1, "level 44: hits on a still-lit pill checked by the weaker rule (%d)" % lit_checked)
	_check(waves_lit > 0, "level 44: the wave lit (%d fronts at once)" % waves_lit)
	board.call("skip_replay")
	var falling: bool = true
	var levels: Dictionary[OperatorView, float] = {}
	for view: OperatorView in _views_of(board):
		levels[view] = view.light_level()
	await _step_lights(board)
	for view: OperatorView in _views_of(board):
		falling = falling and view.light_level() <= levels.get(view, 0.0) + 0.000001
		falling = falling and levels.get(view, 0.0) - view.light_level() <= LIGHT_DT / StageLight.FALL_SECONDS + 0.0001
	_check(falling, "level 44: after a skip every light falls, none is cut")
	_check_no_errors("level 44: pulse, wave and lights in sync")
	await _free_framed_board(board)
	await _test_restart_stops_the_wave()


## Look port T5 review: a restart mid-replay drops the old light plan (no
## light of the abandoned turn on the restarted board) and its live fronts
## fall through their fade, then are gone; the gate never rises meanwhile.
func _test_restart_stops_the_wave() -> void:
	var board: Control = await _driven_board(44, 0, Vector2(1280.0, 1280.0), false)
	_check(board.call("start_pulse"), "level 44 restart: start_pulse()")
	var waves: Control = board.call("wave_layer")
	var frames: int = 0
	while int(waves.call("lit_fronts")) == 0 and frames < 600:
		await _step_lights(board)
		frames += 1
	var shown: bool = int(waves.call("lit_fronts")) > 0
	if not shown:
		print("  (level 44 restart: no wave in this look; only the plan is checked)")
	board.call("restart_level")
	_check(board.call("light_plan") == null, "level 44 restart: the old light plan is gone")
	var levels: Dictionary[OperatorView, float] = {}
	for view: OperatorView in _views_of(board):
		levels[view] = view.light_level()
	var last: float = waves.call("wave_gate")
	var rose: bool = false
	var lit_after: float = -1.0
	var worst_drop: float = 0.0
	var t: float = 0.0
	while t < 3.0:
		await _step_lights(board)
		t += LIGHT_DT
		var gate: float = waves.call("wave_gate")
		rose = rose or gate > last + 0.000001
		worst_drop = maxf(worst_drop, last - gate)
		last = gate
		if int(waves.call("lit_fronts")) > 0:
			lit_after = t
		for view: OperatorView in _views_of(board):
			if view.light_level() > levels.get(view, 0.0) + 0.000001:
				_check(false, "level 44 restart: the operator at %s lights from the old turn" % view.grid_pos)
				levels[view] = 2.0
			elif levels.get(view, 0.0) <= 1.0:
				levels[view] = view.light_level()
	_check(worst_drop <= LIGHT_DT / StageLight.FALL_SECONDS + 0.0001, "level 44 restart: the wave falls over 0.8 s, never cut (worst %.4f a frame)" % worst_drop)
	_check(not rose, "level 44 restart: the wave never rises again")
	_check(lit_after <= StageLight.FALL_SECONDS + 3.0 * LIGHT_DT, "level 44 restart: no front shows after the fade (last %.2f s)" % lit_after)
	_check(bool(waves.call("is_idle")), "level 44 restart: the wave layer is idle after its fade")
	_check_no_errors("level 44: restart mid-replay")
	await _free_framed_board(board)


## "Show controls early" (simpler start, Task 8) on level 1 in its second wave:
## turning it on shows the rewind buttons on the next frame (no reload), and
## the wave and the placed operators stay as they were; turning it off hides
## them again.
func _test_show_all_controls() -> void:
	print("")
	print("--- Show all controls on level 1, the timer setting on level 14 ---")
	_settings.call("set_show_all_controls", false)
	var board: Control = await _driven_board(1, 1, Vector2(1280.0, 720.0), false)
	var session: GameSession = _session_of(board)
	var rewind: Control = board.find_child("RewindControl", true, false) as Control
	_check(rewind != null, "level 1: the HUD has the rewind buttons")
	_check(session.turn_index == 1, "level 1: the second wave is planned (turn %d)" % session.turn_index)
	var placed: int = session.operators_placed().size()
	_check(placed > 0, "level 1: operators of wave 1 are on the board (%d)" % placed)
	_check(rewind != null and not rewind.visible, "level 1: Rewind is hidden by default")
	var level: LevelData = board.get("level")
	_settings.call("set_show_all_controls", true)
	await _frames(1)
	_check(rewind != null and rewind.visible, "level 1: Rewind shows on the next frame once the setting is on")
	_check(board.get("level") == level and _session_of(board) == session, "level 1: no reload (same level and session)")
	_check(session.turn_index == 1 and session.operators_placed().size() == placed,
		"level 1: the wave and the placed operators are unchanged (turn %d, %d operators)" % [session.turn_index, session.operators_placed().size()])
	_settings.call("set_show_all_controls", false)
	await _frames(1)
	_check(rewind != null and not rewind.visible, "level 1: Rewind is hidden again with the setting off")
	await _free_framed_board(board)
	# The countdown on Pulse (spec 15.36, Task 29): on every level from the
	# countdown step (GameTypes.FIRST_COUNTDOWN_LEVEL, 14; levels 1-13 have
	# none, first world Part A), gone at Off (also with Show all controls),
	# back at once, with no reload. Its own board at wave 1, still planning.
	const STEP: int = GameTypes.FIRST_COUNTDOWN_LEVEL
	board = await _driven_board(STEP, 0, Vector2(1280.0, 720.0), false)
	session = _session_of(board)
	level = board.get("level")
	placed = session.operators_placed().size()
	_check(session.phase == GameSession.PHASE_PLAN and not session.is_finished,
		"level %d: a fresh board is planning wave 1 (phase %s)" % [STEP, session.phase])
	var face: RefCounted = (board.get_node("HUD") as Node).get("pulse_face")
	_check(face != null and bool(face.get("revealed")) and not String(face.call("time_line_text")).is_empty(),
		"level %d: the countdown shows on Pulse ('%s', %s)" % [STEP, face.call("time_line_text") if face != null else "", _clock_note(face)])
	_settings.call("set_auto_pulse_timer", &"off")
	_settings.call("set_show_all_controls", true)
	await _frames(1)
	_check(face != null and not bool(face.get("revealed")) and String(face.call("time_line_text")).is_empty(),
		"level %d: the timer Off hides the countdown, also with Show all controls" % STEP)
	_settings.call("set_show_all_controls", false)
	_settings.call("set_auto_pulse_timer", &"standard")
	await _frames(1)
	_check(face != null and bool(face.get("revealed")) and not String(face.call("time_line_text")).is_empty(),
		"level %d: back at Standard the countdown shows again ('%s', %s)" % [STEP, face.call("time_line_text") if face != null else "", _clock_note(face)])
	_check(board.get("level") == level and _session_of(board) == session and session.operators_placed().size() == placed,
		"level %d: the timer setting reloads nothing" % STEP)
	_check_no_errors("level 1: Show all controls")
	await _free_framed_board(board)


## A touch the phone takes away (a call, its own swipe from the edge; its
## movement goes far off the screen, FingerScroll.taken()) is no act: resting
## on a piece, dragging one, or on a tile with none left, it changes neither
## the board, nor the line, nor the log.
func _test_touch_taken_away() -> void:
	print("")
	print("--- a touch the phone takes away is no act ---")
	var board: Control = await _won_board(5)
	var session: GameSession = _session_of(board)
	var free: Array[Vector2i] = _free_cells(session, 2)
	board.call("place_operator_at", free[0], GameTypes.OpType.ADDER)
	await _frames(1)
	var line: String = _status_label_of(board).text
	var at: Vector2 = _cell_center(board, free[0])
	for dragged: bool in [false, true]:
		var how: String = "a finger that drags a Kin" if dragged else "a finger that rests on a Kin"
		var events: int = _log_size(board)
		_touch(true, at)
		if dragged:
			_drag(at + Vector2(30.0, 0.0))
			_check(_status_label_of(board).text != line, "%s: the line says where to drop it ('%s')" % [how, _status_label_of(board).text])
		_drag(Finger.TAKEN)
		_touch(false, Finger.TAKEN)
		await _frames(1)
		var op: OperatorBase = session.get_operator(free[0])
		_check(op != null and op.dir == GameTypes.DIR_RIGHT and session.operators_placed().size() == 1, "%s, taken away: the Kin stands as it stood" % how)
		# A drag's end writes the plan's own words again, for the piece held.
		var now: String = _status_label_of(board).text
		_check(now == line or dragged and now == board.call("_plan_status", true), "%s, taken away: the line stays ('%s')" % [how, now])
		_check(_log_size(board) == events, "%s, taken away: nothing is logged (%d)" % [how, _log_size(board) - events])
	_check_no_errors("with a touch taken away on the board")
	await _free_board(board)
	# A tile with none left says so when a finger pulls at it, but not when
	# the phone takes the finger away.
	board = await _won_board(7)
	session = _session_of(board)
	for pos: Vector2i in _free_cells(session, session.stock_remaining(GameTypes.OpType.ADDER)):
		board.call("place_operator_at", pos, GameTypes.OpType.ADDER)
	await _frames(1)
	_check(session.stock_remaining(GameTypes.OpType.ADDER) == 0, "level 7: no Kin left")
	line = _status_label_of(board).text
	var count: int = _log_size(board)
	at = ((board.get_node("HUD").get("operator_tray") as Control).get_node("AdderButton") as Control).get_global_rect().get_center()
	Finger.press(root, at, true)
	Finger.take_away(root, at)
	await _frames(1)
	_check(_status_label_of(board).text == line and _log_size(board) == count, "a finger on the empty tile, taken away: the line stays ('%s')" % _status_label_of(board).text)
	_check_no_errors("with a touch taken away on a tile")
	await _free_board(board)


## Finger 0 moves to `at` (the touch alone, as the grid reads it).
func _drag(at: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = 0
	event.position = at
	root.push_input(event, true)


## A FINGER'S CELL (audit 2026-12-22, spec 15.34 amended): no button ever
## lies on the board while a wave is planned. Turn and Remove used to stand
## beside the current piece, over its neighbour cells, and took the tap meant
## for the cell: on level 18 the second Kin of the best line could not be
## placed by hand. On every level with two or more pieces in stock, upright
## and landscape: a piece is placed and turned, and no HUD button touches a
## cell; then a click on each free neighbour cell reaches that cell. Level 18's
## second wave is played by hand, tap for tap.
func _test_no_button_on_the_board() -> void:
	print("")
	print("--- No button on the board: a tap reaches the cell under it ---")
	_settings.call("set_show_all_controls", true)
	for portrait: bool in [true, false]:
		var covered: PackedStringArray = PackedStringArray()
		var stolen: PackedStringArray = PackedStringArray()
		for n: int in [3, 5, 9, 14, 18, 29, 35, 45, 57, 64]:
			var board: Control = await _make_framed_board(n, Vector2(402.0, 679.0) if portrait else Vector2(1280.0, 720.0), portrait)
			var session: GameSession = _session_of(board)
			var op_type: int = _stocked_type(session)
			var target: Vector2i = _free_cell_with_free_neighbour(session)
			if op_type < 0 or target == NO_CELL:
				await _free_framed_board(board)
				continue
			_arm(board, op_type)
			_click(_cell_center(board, target))
			_click(_cell_center(board, target))
			await _frames(3)
			_check(session.get_operator(target) != null and session.get_operator(target).dir == Vector2i.DOWN,
				"level %d: two clicks place a piece on %s and turn it down" % [n, target])
			for node: Node in board.get_node("HUD").find_children("*", "Button", true, false):
				var button: Button = node as Button
				if not button.is_visible_in_tree():
					continue
				for pos: Vector2i in (board.get("_cells") as Dictionary):
					if button.get_global_rect().grow(-0.5).intersects(board.call("get_cell_rect", pos)):
						covered.append("level %d: %s on %s" % [n, button.name, pos])
						break
			for step: Vector2i in GameTypes.DIRECTIONS:
				var beside: Vector2i = target + step
				if not session.grid.is_free(beside) or session.get_operator(beside) != null:
					continue
				var facing: Vector2i = session.get_operator(target).dir if session.get_operator(target) != null else Vector2i.ZERO
				_click(_cell_center(board, beside))
				await _frames(1)
				var now: OperatorBase = session.get_operator(target)
				if now == null or now.dir != facing:
					stolen.append("level %d: a click on %s changed the piece on %s" % [n, beside, target])
				if session.get_operator(beside) != null:
					board.call("remove_operator_at", beside)
			await _free_framed_board(board)
		var form: String = "upright" if portrait else "landscape"
		_check(covered.is_empty(), "%s: no button lies on a cell %s" % [form, covered])
		_check(stolen.is_empty(), "%s: a click beside a piece never acts on that piece %s" % [form, stolen])
	_settings.call("set_show_all_controls", false)

	# Level 18, wave 2 of the best line: [0,2] turned up, then a Kin right
	# beside it on [1,2], turned left.
	var played: Control = await _make_framed_board(18, Vector2(402.0, 679.0), true)
	var on_18: GameSession = _session_of(played)
	played.call("play_solution_step")
	played.call("start_pulse")
	played.call("skip_replay")
	await _frames(2)
	_check(on_18.turn_index == 1, "level 18: wave 2 is planned (turn %d)" % on_18.turn_index)
	played.call("move_operator_to", Vector2i(0, 0), Vector2i(0, 2))
	await _frames(2)
	for i: int in 2:
		_click(_cell_center(played, Vector2i(0, 2)))
		await _frames(1)
	for i: int in 3:
		_click(_cell_center(played, Vector2i(1, 2)))
		await _frames(1)
	var first: OperatorBase = on_18.get_operator(Vector2i(0, 2))
	var second: OperatorBase = on_18.get_operator(Vector2i(1, 2))
	_check(first != null and first.dir == Vector2i.UP and second != null and second.dir == Vector2i.LEFT,
		"level 18: the two Kins of wave 2 stand side by side, up and left (%s, %s)" % [first.dir if first != null else "none", second.dir if second != null else "none"])
	_check(bool(played.call("board_ready")), "level 18: and the board is ready")
	_check_no_errors("a finger's cell")
	await _free_framed_board(played)


## A free cell with at least one free neighbour (NO_CELL when there is none).
func _free_cell_with_free_neighbour(session: GameSession) -> Vector2i:
	for pos: Vector2i in _free_cells(session, 400):
		for step: Vector2i in GameTypes.DIRECTIONS:
			if session.grid.is_free(pos + step):
				return pos
	return NO_CELL


## The first level and wave of the stored solutions where `want` happens:
## &"echo", an Echo [*] acts on a particle (an action other than
## KIND_PASS); &"pass", an operator only lets particles pass for the whole
## wave. Returns {n, turn, pos}, or {} when no level has it.
func _find_turn(want: StringName) -> Dictionary:
	var count: int = _levels.call("get_level_count")
	for n: int in range(1, count + 1):
		if not _levels.call("has_level", n):
			continue
		var level: LevelData = _levels.call("load_level", n)
		var session: GameSession = GameSession.create(level)
		while not session.is_finished:
			var turn: int = session.turn_index
			if not session.apply_actions(session.solution_actions_for_current_turn()):
				break
			var result: TurnResult = session.resolve_pulse()
			if result == null:
				break
			var acted: Dictionary[Vector2i, bool] = {}
			var passed: Dictionary[Vector2i, bool] = {}
			for event: Dictionary in result.all_events():
				if event["t"] != &"operate":
					continue
				var pos: Vector2i = event["pos"]
				if _acts(event):
					acted[pos] = true
					if want == &"echo" and int(event["op"]) == GameTypes.OpType.MULTIPLIER:
						return {"n": n, "turn": turn, "pos": pos}
				else:
					passed[pos] = true
			if want == &"pass":
				for pos: Vector2i in passed:
					if not acted.has(pos):
						return {"n": n, "turn": turn, "pos": pos}
	return {}


## True when an "operate" event does something to a particle (not only KIND_PASS).
static func _acts(event: Dictionary) -> bool:
	for action: Dictionary in event["actions"]:
		if action["kind"] != GameTypes.KIND_PASS:
			return true
	return false


## A board of level `n` in a `frame` holder (_make_framed_board()), played
## with skipped replays up to the planning of `turn`, that wave's solution
## step applied, at cascade speed 1. From here _step_lights() is its clock.
func _driven_board(n: int, turn: int, frame: Vector2, portrait: bool) -> Control:
	var board: Control = await _make_framed_board(n, frame, portrait)
	var session: GameSession = _session_of(board)
	while session != null and not session.is_finished and session.turn_index < turn:
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		board.call("skip_replay")
	board.call("play_solution_step")
	board.call("set_cascade_speed", 1.0)
	board.set_process(false)
	return board


## The face's clock in words, for a failing check's message.
func _clock_note(face: RefCounted) -> String:
	var clock: RefCounted = face.get("clock") if face != null else null
	if clock == null:
		return "no clock"
	return "phase %s, limit %.1f, left %.1f, revealed %s" % [clock.get("phase"), float(clock.get("limit")), float(clock.call("time_left")), face.get("revealed")]


## The board's operator views (not those on their way out).
func _views_of(board: Control) -> Array[OperatorView]:
	var views: Array[OperatorView] = []
	for child: Node in _layer(board, "OperatorLayer").get_children():
		var view: OperatorView = child as OperatorView
		if view != null and not view.is_queued_for_deletion():
			views.append(view)
	return views


## One frame of `delta` for the board and every light it drives: the replay
## (the board's _process), each operator view, the particle layer's effects
## and each particle. Their own processing is switched off after each call
## (light_up(), add_effect() and a new particle switch it on), so every light
## runs on this clock only; then one real frame draws it. Counts a frame of
## the upright form with the reflection shown in _upright_reflections.
func _step_lights(board: Control, delta: float = LIGHT_DT) -> void:
	board.call("_process", delta)
	for view: OperatorView in _views_of(board):
		view.call("_process", delta)
		view.set_process(false)
	var layer: ParticleSpawner = _layer(board, "ParticleLayer") as ParticleSpawner
	layer.call("_process", delta)
	layer.set_process(false)
	for particle: Particle in layer.all_particles():
		particle.call("_process", delta)
		particle.set_process(false)
	await process_frame
	var backdrop: EntropyBackdrop = board.get_node_or_null("EntropyBackdrop") as EntropyBackdrop
	if UiStyle.portrait_form() and backdrop != null and (backdrop.reflection_wanted() or backdrop.reflection_level() > 0.0):
		_upright_reflections += 1


## The additive lights on screen now, by source: "auras" (views whose
## aura_visible()), "halos" (shown particles, not in wireframe, with
## halo_alpha() > 0.01), "rings" (the rings those particles draw now,
## Particle.ring_count(); "ringed" is the most on one particle) and "effects"
## (particle-layer effects with effect_alpha() > 0); "listed" is every
## effect EFFECT_KINDS found, lit or not; "meetings" the live meetings
## (ParticleSpawner.meeting_count(); not effects). "droplets" (the droplets behind shown Excited beads, droplet_count()
## each; none in high contrast, where there is no bead) are counted for
## information only: they are not light (spec 15.33), as the solid ghost
## trail of an Excited particle in high contrast is not.
func _light_quad_parts(board: Control) -> Dictionary:
	var reduced: bool = ThemePalette.reduced_motion()
	var high: bool = ThemePalette.high_contrast()
	var auras: int = 0
	for view: OperatorView in _views_of(board):
		if view.aura_visible():
			auras += 1
	var halos: int = 0
	var rings: int = 0
	var ringed: int = 0
	var droplets: int = 0
	var bead: bool = LookLevel.bead_shown(LookLevel.of_settings(ThemePalette.settings()))
	var layer: ParticleSpawner = _layer(board, "ParticleLayer") as ParticleSpawner
	for particle: Particle in layer.all_particles():
		if not particle.is_visible_in_tree() or particle.wireframe:
			continue
		if Particle.halo_alpha(particle.density, particle.state, reduced, high) > 0.01:
			halos += 1
		rings += particle.ring_count()
		ringed = maxi(ringed, particle.ring_count())
		if bead:
			droplets += Particle.droplet_count(
				particle.state, Vector2(particle.dir), Particle.bead_detail(particle.radius()), particle.show_droplets)
	var effects: int = 0
	var listed: int = 0
	for kind: StringName in EFFECT_KINDS:
		for effect: Dictionary in layer.effects_of(kind):
			listed += 1
			if ParticleSpawner.effect_alpha(effect) > 0.0:
				effects += 1
	return {"auras": auras, "halos": halos, "rings": rings, "ringed": ringed, "droplets": droplets, "effects": effects, "listed": listed,
		"meetings": layer.meeting_count()}


## The visible lights: auras + halos + rings + lit effects + live meetings.
func _visible_light_quads(board: Control) -> int:
	var parts: Dictionary = _light_quad_parts(board)
	return int(parts["auras"]) + int(parts["halos"]) + int(parts["rings"]) + int(parts["effects"]) + int(parts["meetings"])


## Lit on act, then setting flips mid-replay. The Echo stays dark until
## RISE_SECONDS before its operate event, rises to its peak on it (look port
## T5), then its light_level() falls step after step and its aura shows. While that aura shows, high contrast (then reduced motion) turns
## on: by the next frame no view's aura_visible(), no halo or aura
## quad, no reflection wanted, light levels unchanged; the Aura nodes hide on
## the next step while the light keeps its level. High contrast drops the
## stage and its grain; reduced motion keeps the stage with its grain, still
## (owner answer 4). Each setting turned off brings the aura and the
## reflection back.
func _test_lit_on_act_and_modes(echo: Dictionary, frame: Vector2, portrait: bool, label: String) -> void:
	var n: int = echo["n"]
	var turn: int = echo["turn"]
	var pos: Vector2i = echo["pos"]
	var board: Control = await _driven_board(n, turn, frame, portrait)
	var view: OperatorView = _layer(board, "OperatorLayer/Operator_%d_%d" % [pos.x, pos.y]) as OperatorView
	var backdrop: EntropyBackdrop = board.get_node_or_null("EntropyBackdrop") as EntropyBackdrop
	_check(view != null and backdrop != null, "%s: level %d wave %d has the Echo view at %s and the backdrop" % [label, n, turn + 1, pos])
	if view == null or backdrop == null:
		await _free_framed_board(board)
		return
	var reflection_before: bool = backdrop.reflection_wanted()
	var full: bool = StringName(str(_settings.get("graphics"))) == LookLevel.FULL
	_check(reflection_before == (not portrait and full), "%s: the reflection shows before the flips (landscape at Full only): %s" % [label, str(reflection_before)])
	var hit: Array[bool] = [false]
	var listener: Callable = func(event: Dictionary) -> void:
		if event.get("t") == &"operate" and event.get("pos") == pos and _acts(event):
			hit[0] = true
	_events.connect("cascade_event", listener)
	_check(board.call("start_pulse"), "%s: start_pulse()" % label)
	# Look port T5: the light rises over RISE_SECONDS so that it is full when
	# the particle arrives (ReplayLightPlan), then falls.
	var pulse_at: float = board.call("look_clock")
	var dark_then_rising: bool = true
	var started: bool = false
	var level_before: float = 0.0
	var frames: int = 0
	while not hit[0] and board.call("is_replaying") and frames < 1200:
		var level: float = view.light_level()
		if not started and level > 0.0:
			started = true
		if not started:
			dark_then_rising = dark_then_rising and not view.aura_visible()
		else:
			dark_then_rising = dark_then_rising and level >= level_before - 0.000001
		level_before = level
		await _step_lights(board)
		frames += 1
	_events.disconnect("cascade_event", listener)
	_check(hit[0], "%s: the replay reaches the Echo's operate event (frame %d)" % [label, frames])
	_check(dark_then_rising, "%s: the Echo is dark, then only rises until it acts" % label)
	var acted_after: float = float(board.call("look_clock")) - pulse_at
	var at_act: float = view.light_level()
	_check(at_act >= 0.93 or acted_after < StageLight.RISE_SECONDS + LIGHT_DT,
		"%s: its light is at its peak when it acts (%.3f, %.2f s after the pulse)" % [label, at_act, acted_after])
	var last: float = at_act
	var falls: int = 0
	for i: int in 10:
		await _step_lights(board)
		if view.light_level() < last - 0.000001:
			falls += 1
		last = view.light_level()
	_check(falls >= 9 and last > 0.0 and last < 1.0, "%s: then its light_level() falls step after step (%d of 10, now %.3f)" % [label, falls, last])
	var aura_node: Node2D = view.get_node_or_null(^"Aura") as Node2D
	_check(view.aura_visible() and aura_node != null and aura_node.visible, "%s: its aura shows" % label)
	# Look port T4: at Full the aura is the operator's own shader quad,
	# turned with the pill; at Light the texture aura, with no quad.
	var quad: Node2D = view.aura_quad()
	if full:
		_check(quad != null and quad.visible and view.aura_act() > 0.0 and view.aura_texture_alpha() == 0.0,
			"%s: its aura is the shader quad (act %.3f)" % [label, view.aura_act()])
		_check(is_equal_approx(view.aura_rotation(), OperatorView.facing_angle(view.dir)), "%s: the aura turns with the pill" % label)
	else:
		_check((quad == null or not quad.visible) and view.aura_texture_alpha() > 0.0 and view.aura_act() == 0.0,
			"%s: its aura is the texture (alpha %.3f), no shader quad" % [label, view.aura_texture_alpha()])

	for setting: Array in [["high_contrast_mode", &"high_contrast"], ["reduced_motion", &"reduced_motion"]]:
		var property: String = setting[0]
		var key: StringName = setting[1]
		var high: bool = key == &"high_contrast"
		_check(view.aura_visible(), "%s: the aura shows before %s turns on" % [label, property])
		var replaying: bool = board.call("is_replaying")
		var levels: Dictionary[OperatorView, float] = {}
		for each: OperatorView in _views_of(board):
			levels[each] = each.light_level()
		_set_setting(property, key, true)
		await process_frame
		var auras_off: bool = true
		var kept: bool = true
		for each: OperatorView in _views_of(board):
			auras_off = auras_off and not each.aura_visible()
			kept = kept and levels.has(each) and each.light_level() == levels[each]
		_check(replaying, "%s, %s: switched mid-replay" % [label, property])
		_check(auras_off, "%s, %s: next frame, no view's aura_visible()" % [label, property])
		_check(kept, "%s, %s: every light_level() unchanged (Echo %.3f)" % [label, property, view.light_level()])
		_check(not backdrop.reflection_wanted(), "%s, %s: the reflection is taken away" % [label, property])
		if high:
			_check(not backdrop.stage_shown() and not backdrop.grain_shown(), "%s, %s: no stage and no grain" % [label, property])
		else:
			_check(backdrop.stage_shown() and backdrop.grain_shown() and not backdrop.grain_steps(), "%s, %s: the stage stays, its grain shown and still (answer 4)" % [label, property])
		var parts: Dictionary = _light_quad_parts(board)
		_check(int(parts["auras"]) + int(parts["halos"]) + int(parts["rings"]) == 0, "%s, %s: no aura, halo or ring quad (%s)" % [label, property, str(parts)])
		await _step_lights(board)
		var nodes_hidden: bool = true
		for each: OperatorView in _views_of(board):
			var node: Node2D = each.get_node_or_null(^"Aura") as Node2D
			nodes_hidden = nodes_hidden and node != null and not node.visible
		parts = _light_quad_parts(board)
		_check(nodes_hidden and view.light_level() > 0.0, "%s, %s: after a step every Aura node is hidden and the Echo keeps its light (%.3f)" % [label, property, view.light_level()])
		_check(int(parts["auras"]) + int(parts["halos"]) + int(parts["rings"]) == 0, "%s, %s: still no aura, halo or ring quad after a step (%s)" % [label, property, str(parts)])
		_set_setting(property, key, false)
		await _step_lights(board)
		_check(view.aura_visible() and aura_node.visible, "%s, %s off: the aura is back (%.3f)" % [label, property, view.light_level()])
		_check(backdrop.reflection_wanted() == reflection_before and backdrop.stage_shown(), "%s, %s off: reflection and stage as before" % [label, property])
	board.call("skip_replay")
	_check_no_errors("%s: lights on act and through setting flips" % label)
	await _free_framed_board(board)


## An operator that only lets particles pass for a whole wave never lights
## and never shows an aura.
func _test_pass_stays_dark(passing: Dictionary, frame: Vector2, portrait: bool, label: String) -> void:
	var n: int = passing["n"]
	var turn: int = passing["turn"]
	var pos: Vector2i = passing["pos"]
	var board: Control = await _driven_board(n, turn, frame, portrait)
	var view: OperatorView = _layer(board, "OperatorLayer/Operator_%d_%d" % [pos.x, pos.y]) as OperatorView
	_check(view != null, "%s: level %d wave %d has the passing operator at %s" % [label, n, turn + 1, pos])
	if view != null:
		_check(board.call("start_pulse"), "%s: start_pulse()" % label)
		var brightest: float = 0.0
		var aura: bool = false
		var frames: int = 0
		while board.call("is_replaying") and frames < 2400:
			await _step_lights(board)
			frames += 1
			brightest = maxf(brightest, view.light_level())
			aura = aura or view.aura_visible()
		_check(not board.call("is_replaying"), "%s: the wave replayed in %d frames" % [label, frames])
		_check(brightest == 0.0 and not aura, "%s: a piece that only passes stays at 0 (brightest %.3f)" % [label, brightest])
	_check_no_errors("%s: a passing operator" % label)
	await _free_framed_board(board)


## Rewind (spec 15.19) while a light shows: pulse the Echo's wave, step
## until its aura shows and 12 frames more (its light well up and still
## rising), finish the wave, rewind. From then on no view's
## light rises, and every lit one only falls until it reaches 0.
func _test_rewind_dims_lights(echo: Dictionary, frame: Vector2, portrait: bool, label: String) -> void:
	var n: int = echo["n"]
	var turn: int = echo["turn"]
	var pos: Vector2i = echo["pos"]
	_levels.set("rewind_stamina", RewindStamina.new())  # full stamina for this check
	var board: Control = await _driven_board(n, turn, frame, portrait)
	var view: OperatorView = _layer(board, "OperatorLayer/Operator_%d_%d" % [pos.x, pos.y]) as OperatorView
	_check(view != null and board.call("start_pulse"), "%s: pulsed level %d wave %d" % [label, n, turn + 1])
	if view == null:
		await _free_framed_board(board)
		return
	var frames: int = 0
	while not view.aura_visible() and board.call("is_replaying") and frames < 1200:
		await _step_lights(board)
		frames += 1
	_check(view.aura_visible(), "%s: the Echo's aura shows (frame %d, %.3f)" % [label, frames, view.light_level()])
	for i: int in 12:
		await _step_lights(board)
	board.call("skip_replay")
	var session: GameSession = _session_of(board)
	_check(not session.is_finished and board.call("can_rewind"), "%s: a rewind is possible after the wave" % label)
	var lit_before: float = view.light_level()
	_check(lit_before >= 0.2, "%s: the Echo is well lit when the rewind comes (%.3f)" % [label, lit_before])
	_check(board.call("rewind"), "%s: rewind() with the Echo lit (%.3f)" % [label, lit_before])
	var last: Dictionary[int, float] = {}
	for each: OperatorView in _views_of(board):
		last[each.get_instance_id()] = each.light_level()
	var rose: Array[String] = []
	var falls: int = 0
	var all_dark: bool = false
	frames = 0
	while not all_dark and frames < 240:
		await _step_lights(board)
		frames += 1
		all_dark = true
		for each: OperatorView in _views_of(board):
			var id: int = each.get_instance_id()
			var now: float = each.light_level()
			var before: float = last.get(id, 0.0)
			if now > before + 0.000001:
				rose.append("%s %.3f -> %.3f" % [each.grid_pos, before, now])
			elif now < before:
				falls += 1
			last[id] = now
			if now > 0.0:
				all_dark = false
	_check(rose.is_empty(), "%s: no light rises after the rewind (%s)" % [label, ", ".join(rose)])
	_check(falls > 0 and all_dark, "%s: every lit level only falls, to 0 within %d frames" % [label, frames])
	_check_no_errors("%s: lights through a rewind" % label)
	await _free_framed_board(board)


## A lit operator removed (look port T3 review): pulse the Echo's wave,
## step until its aura shows and 12 frames more, finish the wave, remove the
## Echo while its light still falls. Its light on the stage (the backdrop's
## pill_act() for its cell: tint wash and reflection) is not cut on the
## frame of the removal and then falls no faster than LIGHT_EASE_MIN, over
## at least StageLight.FALL_SECONDS of its level, until the ghost goes.
func _test_removed_light_fades(echo: Dictionary, frame: Vector2, portrait: bool, label: String) -> void:
	var n: int = echo["n"]
	var turn: int = echo["turn"]
	var pos: Vector2i = echo["pos"]
	var board: Control = await _driven_board(n, turn, frame, portrait)
	var view: OperatorView = _layer(board, "OperatorLayer/Operator_%d_%d" % [pos.x, pos.y]) as OperatorView
	var backdrop: EntropyBackdrop = board.get_node_or_null("EntropyBackdrop") as EntropyBackdrop
	_check(view != null and backdrop != null and board.call("start_pulse"), "%s: pulsed level %d wave %d" % [label, n, turn + 1])
	if view == null or backdrop == null:
		await _free_framed_board(board)
		return
	var frames: int = 0
	while not view.aura_visible() and board.call("is_replaying") and frames < 1200:
		await _step_lights(board)
		frames += 1
	for i: int in 12:
		await _step_lights(board)
	board.call("skip_replay")
	board.call("_process", 0.0)
	await process_frame
	var key: int = EntropyBackdrop.pill_key(pos)
	var before: float = backdrop.pill_act(key)
	_check(before > 0.05, "%s: the Echo lights the stage when it is removed (%.3f)" % [label, before])
	_check(board.call("remove_operator_at", pos), "%s: remove_operator_at(%s) while its light falls" % [label, pos])
	backdrop.set_process(false)
	board.call("_process", 0.0)
	var after: float = backdrop.pill_act(key)
	_check(after >= before - 0.000001, "%s: its stage light is not cut on the removal (%.3f -> %.3f)" % [label, before, after])
	var most: float = LIGHT_DT / UiStyle.LIGHT_EASE_MIN + 0.000001
	var last: float = after
	var smooth: bool = true
	frames = 0
	while frames < 200 and backdrop.ghost_count() > 0:
		backdrop.step(LIGHT_DT)
		board.call("_process", LIGHT_DT)
		var now: float = maxf(backdrop.pill_act(key), 0.0)
		smooth = smooth and last - now <= most
		last = now
		frames += 1
	var least: int = roundi(StageLight.FALL_SECONDS / LIGHT_DT) - 1
	_check(backdrop.ghost_count() == 0 and is_equal_approx(backdrop.pill_act(key), -1.0), "%s: the removed pill leaves the stage at 0 (%d frames)" % [label, frames])
	_check(smooth and frames >= least, "%s: its stage light falls no faster than LIGHT_EASE_MIN (%d frames, at least %d)" % [label, frames, least])
	backdrop.set_process(true)
	_check_no_errors("%s: a lit operator removed" % label)
	await _free_framed_board(board)


## Meetings (spec 15.33, plan T10) on the real board: see the header.
func _test_meetings() -> void:
	print("")
	print("--- Meetings: a look, never a rule ---")
	var count: int = _levels.call("get_level_count")
	var with: Dictionary = {}
	for n: int in [54, 58, 64]:
		if n > count or not _levels.call("has_level", n):
			continue
		var got: Dictionary = await _test_meetings_on(n, &"full")
		_check(int(got["started"]) >= 1, "level %d: meetings showed at Full (%d)" % [n, int(got["started"])])
		_check(int(got["leaned"]) > 0, "level %d: rings leaned to the other's colour (%d frames)" % [n, int(got["leaned"])])
		if n == 54:
			_check(int(got["together"]) >= 1, "level 54: a Prism's two types met as they left it (%d)" % int(got["together"]))
		if n == 58:
			with = got
	if not (58 <= count and _levels.call("has_level", 58)):
		return
	ReplayLooks.meetings_enabled = false
	var without: Dictionary = await _test_meetings_on(58, &"off")
	ReplayLooks.meetings_enabled = true
	_check(int(without["started"]) == 0, "switched off: no meeting (%d)" % int(without["started"]))
	for key: String in ["score", "stars", "outcome", "record", "log"]:
		_check(with.get(key) == without.get(key), "level 58: the %s is the same with meetings and without" % key)
	_check(with.get("frames") == without.get("frames"), "level 58: the replays are as long with meetings as without (%s, %s frames)" % [with.get("frames"), without.get("frames")])
	_set_setting("graphics", &"graphics", LookLevel.LIGHT)
	var light: Dictionary = await _test_meetings_on(58, &"light")
	_set_setting("graphics", &"graphics", LookLevel.FULL)
	_check(int(light["started"]) >= 1 and int(light["leaned"]) == 0, "Light: meetings are the halo tint only, no ring leans (%d meetings, %d frames leaning)" % [int(light["started"]), int(light["leaned"])])
	for mode: StringName in [&"contrast", &"reduced"]:
		var property: String = "high_contrast_mode" if mode == &"contrast" else "reduced_motion"
		var key: StringName = &"high_contrast" if mode == &"contrast" else &"reduced_motion"
		_set_setting(property, key, true)
		var none: Dictionary = await _test_meetings_on(58, mode)
		_set_setting(property, key, false)
		await _frames(2)
		_check(int(none["started"]) == 0 and int(none["leaned"]) == 0, "%s: no meeting (%d)" % [mode, int(none["started"])])
		for key_same: String in ["score", "stars", "outcome", "record"]:
			_check(with.get(key_same) == none.get(key_same), "%s: level 58 ends with the same %s" % [mode, key_same])


## Level `n` played to its end at cascade speed 1, stepped at 1/60 s.
## Returns {started (meetings seen starting), together (of them between two
## particles that were in one cell), leaned (frames with a leaning ring),
## frames, score, stars, outcome, record, log}.
func _test_meetings_on(n: int, mode: StringName) -> Dictionary:
	var name: String = "meetings, level %d (%s)" % [n, mode]
	var board: Control = await _make_framed_board(n, Vector2(1280.0, 1280.0), false)
	board.set_process(false)
	board.call("set_cascade_speed", 1.0)
	var session: GameSession = _session_of(board)
	var layer: ParticleSpawner = _layer(board, "ParticleLayer") as ParticleSpawner
	var cap: int = ParticleMeetings.cap_for(LookLevel.of_settings(ThemePalette.settings()))
	var waves: int = 0
	var frames: int = 0
	var started: int = 0
	var together: int = 0
	var leaned: int = 0
	var over_cap: int = 0
	var twice: int = 0
	var same_type: int = 0
	var fast: int = 0
	var stray_lean: int = 0
	var known: Dictionary[Vector2i, float] = {}
	while session != null and not session.is_finished and waves < 12:
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		waves += 1
		while board.call("is_replaying") and frames < 60000:
			await _step_lights(board)
			frames += 1
			var live: Array[Dictionary] = layer.meetings()
			if live.size() > cap:
				over_cap += 1
			var busy: Dictionary[int, Color] = {}
			var now: Dictionary[Vector2i, float] = {}
			for meeting: Dictionary in live:
				var a: int = meeting["a"]
				var b: int = meeting["b"]
				var pair: Vector2i = Vector2i(a, b)
				var alpha: float = ParticleSpawner.meeting_alpha(meeting)
				if busy.has(a) or busy.has(b):
					twice += 1
				busy[a] = ThemePalette.particle_color(int(meeting["type_b"]))
				busy[b] = ThemePalette.particle_color(int(meeting["type_a"]))
				if int(meeting["type_a"]) == int(meeting["type_b"]):
					same_type += 1
				if not known.has(pair):
					started += 1
					if (meeting["pos_a"] as Vector2).distance_to(meeting["pos_b"]) < layer.cell_size * 0.9 and float(meeting["age"]) < 0.05:
						together += 1
				if absf(alpha - float(known.get(pair, 0.0))) > LIGHT_DT / UiStyle.LIGHT_EASE_MIN + 0.001:
					fast += 1
				now[pair] = alpha
			known.merge(now, true)
			for particle: Particle in layer.all_particles():
				if particle.ring_lean.a > 0.001:
					leaned += 1
					if not busy.has(particle.particle_id):
						stray_lean += 1
	_check(session != null and session.is_finished, "%s: played to its end (%d waves, %d frames)" % [name, waves, frames])
	_check(over_cap == 0, "%s: never more than %d meetings alive (%d frames over)" % [name, cap, over_cap])
	_check(twice == 0, "%s: a particle is in one meeting at a time (%d)" % [name, twice])
	_check(same_type == 0, "%s: only two types meet (%d)" % [name, same_type])
	_check(fast == 0, "%s: a meeting's light is never faster than LIGHT_EASE_MIN (%d frames)" % [name, fast])
	_check(stray_lean == 0, "%s: rings lean only while their particle meets (%d)" % [name, stray_lean])
	var dropped: Dictionary[StringName, int] = layer.dropped_effects()
	dropped.erase(ParticleSpawner.EFFECT_SPAWN)
	_check(dropped.is_empty(), "%s: dropped_effects() holds spawn glints only (%s)" % [name, str(layer.dropped_effects())])
	var log: ActionLog = board.call("get_action_log")
	var result: Dictionary = {
		"started": started, "together": together, "leaned": leaned, "frames": frames,
		"score": session.score if session != null else -1, "stars": session.stars if session != null else -1,
		"outcome": session.outcome if session != null else &"",
		"record": session.get_attempt_record() if session != null else {},
		"log": [],
	}
	# The action log without its times: the board ran real frames while it
	# was made, so the clock differs from run to run by itself.
	if log != null:
		var events: Array[Dictionary] = log.events()
		for event: Dictionary in events:
			event.erase("t")
		result["log"] = [events, log.overflow()]
	_check_no_errors(name)
	await _free_framed_board(board)
	return result


## The light budget on the busiest level (the last, 64; the last level that exists
## otherwise), at the fastest cascade speed, every wave stepped at 1/60 s:
## _visible_light_quads() never exceeds operators + (1 + rings) x particles
## + 12 + 6 (one aura per operator, one halo and LookLevel.rings_per_particle()
## rings per particle, a dozen effects, ParticleMeetings.CAP_FULL meetings),
## no more meetings alive than the level's cap, no particle draws more rings than
## that, and no bead has more than Particle.DROPLETS droplets. The most
## rings and droplets on screen are printed for information (droplets are
## not light; the rings are far fewer than the limit allows, since only the
## lead of a stack has them).
func _test_light_budget(frame: Vector2, portrait: bool, label: String) -> void:
	var n: int = 0
	for candidate: int in range(int(_levels.call("get_level_count")), 0, -1):
		if _levels.call("has_level", candidate):
			n = candidate
			break
	_check(n == GameTypes.LEVEL_COUNT, "%s: the budget runs on level %d (level %d)" % [label, GameTypes.LEVEL_COUNT, n])
	if n == 0:
		return
	var board: Control = await _make_framed_board(n, frame, portrait)
	board.set_process(false)
	var fastest: float = 64.0  # set_cascade_speed() clamps to 0.05-64
	board.call("set_cascade_speed", fastest + 1000.0)
	_check(is_equal_approx(float(board.call("get_cascade_speed")), fastest), "%s: level %d at the fastest cascade speed (%.0fx)" % [label, n, fastest])
	var session: GameSession = _session_of(board)
	var layer: ParticleSpawner = _layer(board, "ParticleLayer") as ParticleSpawner
	var frames: int = 0
	var waves: int = 0
	var peak: int = 0
	var peak_parts: Dictionary = {}
	var over: Array[String] = []
	var unlisted: int = 0
	var lit_seen: bool = false
	var droplets_peak: int = 0
	var many_droplets: int = 0
	var rings_most: int = LookLevel.rings_per_particle(LookLevel.of_settings(ThemePalette.settings()))
	var rings_peak: int = 0
	var many_rings: int = 0
	var meetings_peak: int = 0
	while session != null and not session.is_finished and waves < 10:
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		waves += 1
		while board.call("is_replaying") and frames < 20000:
			await _step_lights(board)
			frames += 1
			var parts: Dictionary = _light_quad_parts(board)
			var quads: int = _visible_light_quads(board)
			var limit: int = session.operators_placed().size() + (1 + rings_most) * layer.count() + 12 + ParticleMeetings.CAP_FULL
			meetings_peak = maxi(meetings_peak, int(parts["meetings"]))
			if int(parts["ringed"]) > rings_most:
				many_rings += 1
			rings_peak = maxi(rings_peak, int(parts["rings"]))
			if quads > limit and over.size() < 5:
				over.append("frame %d: %d > %d %s, %d particles" % [frames, quads, limit, str(parts), layer.count()])
			if int(parts["droplets"]) > Particle.DROPLETS * layer.count():
				many_droplets += 1
			droplets_peak = maxi(droplets_peak, int(parts["droplets"]))
			if quads > peak:
				peak = quads
				peak_parts = parts
			if int(parts["listed"]) != layer.effect_count():
				unlisted += 1
			lit_seen = lit_seen or int(parts["auras"]) > 0
	_check(session.is_finished, "%s: level %d played to its end (%d waves, %d frames)" % [label, n, waves, frames])
	_check(lit_seen, "%s: auras showed during the replays" % label)
	_check(unlisted == 0, "%s: EFFECT_KINDS covers every effect the layer plays (%d frames short)" % [label, unlisted])
	_check(over.is_empty(), "%s: visible light quads never exceed operators + (1 + rings) x particles + 12 + 6 (peak %d %s)%s" % [
		label, peak, str(peak_parts), "" if over.is_empty() else ": " + "; ".join(over)])
	var dropped: Dictionary[StringName, int] = layer.dropped_effects()
	dropped.erase(ParticleSpawner.EFFECT_SPAWN)
	_check(dropped.is_empty(), "%s: at 64x too, only spawn glints give way; every other effect plays, some after a wait (%s)" % [label, str(layer.dropped_effects())])
	_check(many_droplets == 0 and Particle.DROPLETS == 2, "%s: every Excited bead draws at most %d droplets (%d frames over)" % [label, Particle.DROPLETS, many_droplets])
	_check(many_rings == 0, "%s: no particle draws more than %d rings (%d frames over)" % [label, rings_most, many_rings])
	var cap: int = ParticleMeetings.cap_for(LookLevel.of_settings(ThemePalette.settings()))
	_check(meetings_peak <= cap, "%s: at most %d meetings alive (%d)" % [label, cap, meetings_peak])
	print("  (info) %s: most rings on screen: %d; most droplets (not light): %d" % [label, rings_peak, droplets_peak])
	_check_no_errors("%s: the light budget on level %d" % [label, n])
	await _free_framed_board(board)


## The light budget never costs meaning (ParticleSpawner THE DOZEN): level
## `n` played to its end at cascade speed 1, stepped at 1/60 s, normal or
## under reduced motion (no glow to bound, a flash on every step). No
## effect is left out and none has to wait for a place among the dozen.
## The rings (spec 15.33) are watched on the same run: at this speed they
## show, no particle draws more than LookLevel.rings_per_particle(), a
## particle in its first frame draws none (its rings start dark), and under
## reduced motion there is never one.
func _test_no_effect_dropped(n: int, reduced: bool, label: String) -> void:
	var name: String = "%s, level %d at 1x%s" % [label, n, " under reduced motion" if reduced else ""]
	if reduced:
		_set_setting("reduced_motion", &"reduced_motion", true)
	var board: Control = await _make_framed_board(n, Vector2(1280.0, 1280.0), false)
	board.set_process(false)
	board.call("set_cascade_speed", 1.0)
	var session: GameSession = _session_of(board)
	var layer: ParticleSpawner = _layer(board, "ParticleLayer") as ParticleSpawner
	var waves: int = 0
	var frames: int = 0
	var most: int = 0
	var waited: int = 0
	var rings_most: int = LookLevel.rings_per_particle(LookLevel.of_settings(ThemePalette.settings()))
	var rings_peak: int = 0
	var rings_over: int = 0
	var rings_at_birth: int = 0
	while session != null and not session.is_finished and waves < 10:
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		waves += 1
		while board.call("is_replaying") and frames < 40000:
			await _step_lights(board)
			frames += 1
			most = maxi(most, layer.effect_count())
			waited = maxi(waited, layer.waiting_count())
			var rings: int = 0
			for particle: Particle in layer.all_particles():
				rings += particle.ring_count()
				if particle.ring_count() > rings_most:
					rings_over += 1
				if particle.ring_age() <= LIGHT_DT * 1.5 and particle.ring_light() > Particle.ParticleRings.PEAK * 0.1:
					rings_at_birth += 1
			rings_peak = maxi(rings_peak, rings)
	_check(rings_over == 0 and rings_at_birth == 0, "%s: at most %d rings per particle, none lit on a new bead (%d over, %d at birth)" % [name, rings_most, rings_over, rings_at_birth])
	if reduced:
		_check(rings_most == 0 and rings_peak == 0, "%s: no ring under reduced motion (%d)" % [name, rings_peak])
	else:
		_check(rings_most > 0 and rings_peak > 0, "%s: lead particles send out rings (%d at most at once, %d per particle)" % [name, rings_peak, rings_most])
	var dropped: Dictionary[StringName, int] = layer.dropped_effects()
	var meaningful: Dictionary[StringName, int] = dropped.duplicate()
	meaningful.erase(ParticleSpawner.EFFECT_SPAWN)
	_check(session.is_finished, "%s: played to its end (%d waves, %d frames, at most %d effects at once)" % [name, waves, frames, most])
	_check(meaningful.is_empty(), "%s: no meaningful effect is left out (%s)" % [name, str(dropped)])
	_check(dropped.is_empty() and waited == 0, "%s: nothing is left out or held back (%s, at most %d waiting)" % [name, str(dropped), waited])
	await _free_framed_board(board)
	if reduced:
		_set_setting("reduced_motion", &"reduced_motion", false)
		await _frames(2)
	_check_no_errors(name)


## One baseline (spec 15.33): see the header. `want_long` asks for a string
## (5 or more on one line), `want_cross` for two axes in one cell.
func _test_stack_lines() -> void:
	print("")
	print("--- One baseline: stacks on their travel line ---")
	var count: int = _levels.call("get_level_count")
	for want: Array in [[57, true, false], [61, true, false], [44, false, true]]:
		var n: int = want[0]
		var want_long: bool = want[1]
		var want_cross: bool = want[2]
		if n > count or not _levels.call("has_level", n):
			continue
		await _test_stack_lines_on(n, want_long, want_cross)


func _test_stack_lines_on(n: int, want_long: bool, want_cross: bool) -> void:
	var name: String = "one baseline, level %d" % n
	var board: Control = await _make_framed_board(n, Vector2(1280.0, 1280.0), false)
	board.set_process(false)
	board.call("set_cascade_speed", 2.0)
	var session: GameSession = _session_of(board)
	var layer: ParticleSpawner = _layer(board, "ParticleLayer") as ParticleSpawner
	var effects_node: Node = layer.get_node_or_null("Effects")
	var waves: int = 0
	var frames: int = 0
	var seen: int = 0
	var off_axis: int = 0
	var outside: int = 0
	var off_target: int = 0
	var bad_leads: int = 0
	var bad_lasts: int = 0
	var bad_order: int = 0
	var bad_digits: int = 0
	var effects_under: int = 0
	var longest: int = 0
	var strings: int = 0
	var crossings: int = 0
	var first_bad: String = ""
	while session != null and not session.is_finished and waves < 10:
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		waves += 1
		while board.call("is_replaying") and frames < 40000:
			await _step_lights(board)
			frames += 1
			# lines[cell][dir] = particles, in any order.
			var lines: Dictionary = {}
			var top_particle: int = -1
			for particle: Particle in layer.all_particles():
				seen += 1
				top_particle = maxi(top_particle, particle.get_index())
				var cell_px: float = layer.cell_size
				var offset: Vector2 = particle.stack_offset
				var along: float = offset.x if particle.dir.x != 0 else offset.y
				var cross: float = offset.y if particle.dir.x != 0 else offset.x
				if absf(cross) > 0.01:
					off_axis += 1
					if first_bad.is_empty():
						first_bad = "particle %d at %s dir %s offset %s" % [particle.particle_id, particle.cell, particle.dir, offset]
				if absf(along) + StackLine.radius(particle.density, cell_px, particle.scale.x) > cell_px * 0.5 + 0.01:
					outside += 1
				if not particle.move_to.is_equal_approx(layer.cell_center(particle.cell) + offset):
					off_target += 1
				if not lines.has(particle.cell):
					lines[particle.cell] = {}
				var of_cell: Dictionary = lines[particle.cell]
				if not of_cell.has(particle.dir):
					var new_line: Array[Particle] = []
					of_cell[particle.dir] = new_line
				var line: Array[Particle] = of_cell[particle.dir]
				line.append(particle)
			if effects_node != null and top_particle > effects_node.get_index():
				effects_under += 1
			for cell: Vector2i in lines:
				var of_cell: Dictionary = lines[cell]
				var horizontal: bool = false
				var vertical: bool = false
				for dir: Vector2i in of_cell:
					horizontal = horizontal or dir.x != 0
					vertical = vertical or dir.y != 0
					var line: Array[Particle] = of_cell[dir]
					longest = maxi(longest, line.size())
					var leads: int = 0
					var lasts: int = 0
					var digits: int = 0
					var lead: Particle = null
					var equal: bool = true
					for particle: Particle in line:
						if particle.ring_lead:
							leads += 1
							lead = particle
						lasts += 1 if particle.show_droplets else 0
						digits += 1 if particle.show_digit else 0
						equal = equal and particle.density == line[0].density
					if leads != 1:
						bad_leads += 1
						if first_bad.is_empty():
							first_bad = "cell %s dir %s: %d leads of %d" % [cell, dir, leads, line.size()]
					if lasts != 1:
						bad_lasts += 1
					if lead != null:
						for particle: Particle in line:
							if particle != lead and particle.get_index() > lead.get_index():
								bad_order += 1
					if line.size() >= StackLine.STRING_FROM:
						strings += 1
						if (equal and digits != 1) or lead == null or not lead.show_digit:
							bad_digits += 1
					elif digits != line.size():
						bad_digits += 1
				if horizontal and vertical:
					crossings += 1
	_check(session.is_finished and seen > 0, "%s: played to its end (%d waves, %d frames, %d particle frames)" % [name, waves, frames, seen])
	_check(off_axis == 0, "%s: every particle's offset is on its travel axis (%d off; %s)" % [name, off_axis, first_bad])
	_check(outside == 0, "%s: no bead leaves its cell (%d)" % [name, outside])
	_check(off_target == 0, "%s: every particle slides to its cell centre plus its offset (%d)" % [name, off_target])
	_check(bad_leads == 0 and bad_lasts == 0, "%s: each line has one lead and one last bead (%d, %d; %s)" % [name, bad_leads, bad_lasts, first_bad])
	_check(bad_order == 0, "%s: a line's lead is drawn last (%d)" % [name, bad_order])
	_check(bad_digits == 0, "%s: a string of equal particles writes one number, a short line all of them (%d)" % [name, bad_digits])
	_check(effects_node != null and effects_under == 0, "%s: the effects stay above the particles (%d)" % [name, effects_under])
	if want_long:
		_check(longest >= StackLine.STRING_FROM and strings > 0, "%s: a string of beads was on the board (longest line %d)" % [name, longest])
	if want_cross:
		_check(crossings > 0, "%s: two axes shared a cell (%d frames)" % [name, crossings])
	await _free_framed_board(board)
	_check_no_errors(name)


func _test_bead_changes() -> void:
	print("")
	print("--- What operators show on the bead ---")
	var count: int = _levels.call("get_level_count")
	var totals: Dictionary = {"counting": 0, "fanned": 0, "signs": 0, "changed": 0}
	for n: int in BEAD_FRAMES:
		if n > count or not _levels.call("has_level", n):
			continue
		await _test_bead_changes_on(n, &"full", totals)
	_check(totals["changed"] > 0, "beads changed during the replays (%d particle frames)" % totals["changed"])
	_check(totals["counting"] > 0, "a merged bead's digit counted (%d frames below the real density)" % totals["counting"])
	_check(totals["fanned"] > 0, "a split's outputs fanned out (%d particle frames off the line)" % totals["fanned"])
	_check(totals["signs"] > 0, "signs were drawn over beads in the glass (%d frames)" % totals["signs"])
	if 55 <= count and _levels.call("has_level", 55):
		var contrast: Dictionary = {"counting": 0, "fanned": 0, "signs": 0, "changed": 0}
		_set_setting("high_contrast_mode", &"high_contrast", true)
		await _test_bead_changes_on(55, &"contrast", contrast)
		_set_setting("high_contrast_mode", &"high_contrast", false)
		_check(contrast["changed"] > 0 and contrast["signs"] > 0 and contrast["fanned"] > 0, "high contrast: size, digit and place change and the sign is drawn (%s)" % contrast)
		var reduced: Dictionary = {"counting": 0, "fanned": 0, "signs": 0, "changed": 0}
		_set_setting("reduced_motion", &"reduced_motion", true)
		await _test_bead_changes_on(55, &"reduced", reduced)
		_set_setting("reduced_motion", &"reduced_motion", false)
		_check(reduced["changed"] == 0 and reduced["signs"] == 0, "reduced motion: no look and no sign (%s)" % reduced)
		await _test_bead_skip(55)


## The real density of every particle alive at this point of the replay of
## `result`: every event of the steps before `step`, and of `step` itself
## its spawns and operator outputs once it has landed.
func _real_densities(result: TurnResult, step: int, landed: bool) -> Dictionary[int, int]:
	var real: Dictionary[int, int] = {}
	for n: int in mini(step + 1, result.steps.size()):
		if n == step and not landed:
			break
		var events: Array = result.steps[n]
		for event: Dictionary in events:
			if event["t"] == &"spawn":
				real[int(event["id"])] = int(event["density"])
			elif event["t"] == &"operate":
				var outputs: Array = event["outputs"]
				for snapshot: Dictionary in outputs:
					real[int(snapshot["id"])] = int(snapshot["density"])
	return real


func _test_bead_changes_on(n: int, mode: StringName, totals: Dictionary) -> void:
	var name: String = "bead changes, level %d (%s)" % [n, mode]
	var board: Control = await _make_framed_board(n, Vector2(1280.0, 1280.0), false)
	board.set_process(false)
	board.call("set_cascade_speed", 1.0)
	var session: GameSession = _session_of(board)
	var layer: ParticleSpawner = _layer(board, "ParticleLayer") as ParticleSpawner
	var signs_node: Node = layer.get_node_or_null("Signs")
	var effects_node: Node = layer.get_node_or_null("Effects")
	var frame_counts: Array = []
	var wrong_density: int = 0
	var wrong_words: int = 0
	var above_real: int = 0
	var late_count: int = 0
	var off_line_late: int = 0
	var missing_signs: int = 0
	var stray_signs: int = 0
	var signs_under: int = 0
	var first_bad: String = ""
	while session != null and not session.is_finished and frame_counts.size() < 12:
		if not board.call("play_solution_step") or not board.call("start_pulse"):
			break
		var frames: int = 0
		while board.call("is_replaying") and frames < 40000:
			await _step_lights(board)
			frames += 1
			if not board.call("is_replaying"):
				break
			var plan: OperatorEffectPlan = board.call("effect_plan")
			var where: Dictionary = board.call("replay_position")
			var step: int = where["step"]
			var landed: bool = where["landed"]
			var at: float = float(step) + float(where["fraction"])
			var real: Dictionary[int, int] = _real_densities(board.get("_replay_result") as TurnResult, step, landed)
			var top_particle: int = -1
			var in_glass: Dictionary[Vector2i, bool] = {}
			for particle: Particle in layer.all_particles():
				top_particle = maxi(top_particle, particle.get_index())
				if not particle.look_is_neutral():
					totals["changed"] += 1
				var id: int = particle.particle_id
				if not real.has(id) or particle.density != real[id]:
					wrong_density += 1
					if first_bad.is_empty():
						first_bad = "particle %d has density %d, the log says %s" % [id, particle.density, real.get(id)]
				elif not String(particle.describe()).contains("worth %d" % real[id]):
					wrong_words += 1
				if particle.shown_density >= 0 and particle.shown_density < particle.density:
					totals["counting"] += 1
			# Every bead in an operator's glass whose centre is on that
			# operator's cell (what the driver computes for this position).
			var looks: ReplayLooks = board.get("_looks") as ReplayLooks
			var now: Dictionary[int, Dictionary] = looks.values(step, float(where["fraction"]), landed)
			if mode == &"reduced":
				now = {}  # the driver shows nothing under reduced motion
			for id: int in now:
				var held: Particle = layer.get_particle(id)
				var glass_cell: Vector2i = now[id]["cell"]
				if held == null or float(now[id]["immerse"]) <= 0.0:
					continue
				if absf(held.immerse - float(now[id]["immerse"])) > 0.001:
					wrong_words += 1
				# The sign comes once the bead's digit has gone (phone audit
				# #212): digit and sign are never written on each other.
				if Particle.glass_sign_alpha(held.immerse) <= 0.0:
					continue
				var under: Vector2i = Vector2i(((held.position + held.nudge) / layer.cell_size).floor())
				if under == glass_cell:
					in_glass[under] = true
			# The entries of this step and the one before, as the driver reads them.
			for back: int in 2:
				for entry: Dictionary in plan.of_step(step - back):
					var after: float = at - (float(entry["step"]) + float(where["land_fraction"]))
					if back == 0:
						after = maxf(after, 0.0) if landed else -1.0
					if after < 0.0:
						continue
					var parts: Array = entry["parts"]
					for part: Dictionary in parts:
						var outputs: Array = part["outputs"]
						for record: Dictionary in outputs:
							var out: Particle = layer.get_particle(int(record["id"]))
							if out == null or out.density != int(record["density"]):
								continue
							if part["kind"] == GameTypes.KIND_MERGE:
								if out.shown_density > int(record["density"]):
									above_real += 1
								if after >= OperatorEffectPlan.COUNT_STEPS and out.shown_density >= 0 and out.shown_density != out.density:
									late_count += 1
							if part["kind"] == GameTypes.KIND_FRAGMENT and outputs.size() > 1:
								if not out.nudge.is_zero_approx():
									if after >= OperatorEffectPlan.PLACE_STEPS:
										off_line_late += 1
										if first_bad.is_empty():
											first_bad = "particle %d nudged %s at %.2f steps after its split" % [out.particle_id, out.nudge, after]
									else:
										totals["fanned"] += 1
			var drawn: Array[Dictionary] = layer.signs()
			if not drawn.is_empty():
				totals["signs"] += 1
			var signed: Dictionary[Vector2i, bool] = {}
			for sign: Dictionary in drawn:
				var cell: Vector2i = sign["cell"]
				signed[cell] = true
				var op: OperatorBase = session.grid.get_operator(cell)
				if op == null or op.type != int(sign["op"]) or op.dir != (sign["dir"] as Vector2i) or float(sign["alpha"]) <= 0.0:
					stray_signs += 1
			for cell: Vector2i in in_glass:
				if not signed.has(cell):
					missing_signs += 1
					if first_bad.is_empty():
						first_bad = "no sign on %s at step %d (%.2f)" % [cell, step, float(where["fraction"])]
			if signs_node == null or effects_node == null or signs_node.get_index() < top_particle or signs_node.get_index() > effects_node.get_index():
				signs_under += 1
		frame_counts.append(frames)
	_check(session.is_finished and not frame_counts.is_empty(), "%s: played to its end (%d waves)" % [name, frame_counts.size()])
	if mode != &"reduced":
		_check(frame_counts == BEAD_FRAMES[n], "%s: every wave's replay takes the frames it took before (%s, recorded %s)" % [name, frame_counts, BEAD_FRAMES[n]])
	_check(wrong_density == 0 and wrong_words == 0, "%s: every particle keeps the log's real density, and describe() tells it (%d, %d; %s)" % [name, wrong_density, wrong_words, first_bad])
	_check(above_real == 0 and late_count == 0, "%s: a merged bead's digit is never above the real one and is the real one from %.1f step after the landing (%d, %d)" % [name, OperatorEffectPlan.COUNT_STEPS, above_real, late_count])
	_check(off_line_late == 0, "%s: a split's outputs are back on the line %.2f step after the landing (%d; %s)" % [name, OperatorEffectPlan.PLACE_STEPS, off_line_late, first_bad])
	_check(missing_signs == 0 and stray_signs == 0, "%s: a bead in the glass on a piece's cell whose digit has gone is under that operator's sign (%d missing, %d stray; %s)" % [name, missing_signs, stray_signs, first_bad])
	_check(signs_under == 0, "%s: the signs are above the particles and under the effects (%d)" % [name, signs_under])
	await _free_framed_board(board)
	_check_no_errors(name)


## A skip in the middle of a change leaves no look and no sign.
func _test_bead_skip(n: int) -> void:
	var name: String = "bead changes, level %d, skip" % n
	var board: Control = await _make_framed_board(n, Vector2(1280.0, 1280.0), false)
	board.set_process(false)
	board.call("set_cascade_speed", 1.0)
	var layer: ParticleSpawner = _layer(board, "ParticleLayer") as ParticleSpawner
	board.call("play_solution_step")
	board.call("start_pulse")
	var frames: int = 0
	while board.call("is_replaying") and layer.signs().is_empty() and frames < 4000:
		await _step_lights(board)
		frames += 1
	_check(board.call("is_replaying") and not layer.signs().is_empty(), "%s: a bead is in the glass mid-replay (frame %d)" % [name, frames])
	board.call("skip_replay")
	var changed: int = 0
	for particle: Particle in layer.all_particles():
		if not particle.look_is_neutral():
			changed += 1
	_check(not board.call("is_replaying") and layer.signs().is_empty() and changed == 0, "%s: no sign and no look after the skip (%d signs, %d particles)" % [name, layer.signs().size(), changed])
	# The next wave starts clean and shows its changes again.
	var again: bool = bool(board.call("play_solution_step")) and bool(board.call("start_pulse"))
	frames = 0
	while again and board.call("is_replaying") and layer.signs().is_empty() and frames < 4000:
		await _step_lights(board)
		frames += 1
	_check(again and not layer.signs().is_empty(), "%s: the next wave shows its changes" % name)
	board.call("skip_replay")
	await _free_framed_board(board)
	_check_no_errors(name)


## A source cell, and then a collector cell, with particles on it still
## describes what the cell does (GridCell.describe_role()) next to the
## particle info (spec 14.1).
func _test_particle_cell_descriptions() -> void:
	print("")
	print("--- level %d: a cell with particles keeps its role ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("set_cascade_speed", 1.0)
	board.call("play_solution_step")
	board.call("start_pulse")
	var layer: Node = _layer(board, "ParticleLayer")
	var seen: bool = false
	var good: bool = true
	var example: String = ""
	var deadline: int = Time.get_ticks_msec() + 5000
	while board.call("is_replaying") and Time.get_ticks_msec() < deadline and not seen:
		for source: LevelData.SourceDef in session.grid.sources:
			var here: Array = layer.call("particles_in_cell", source.pos)
			if here.is_empty():
				continue
			seen = true
			var cell: Control = _grid_cell(board, source.pos)
			var role: String = cell.call("describe_role")
			var text: String = cell.accessibility_description
			example = text
			var first: Node2D = here[0]
			good = good and not role.is_empty() and text.contains(role) and String(cell.accessibility_name).contains(String(first.call("describe")))
			if here.size() > 1:
				var last: Node2D = here[here.size() - 1]
				good = good and text.contains(String(last.call("describe")))
		await process_frame
	_check(seen, "a particle sits on a source cell during the replay")
	_check(seen and good, "the source cell's description keeps its role and names the particles ('%s')" % example)
	# A collector with a particle on it: its role (what it collects and the
	# delivered count) stays next to the particle info. A particle is usually
	# collected in the step it lands, before the per-step refresh of the cell
	# texts, so the cell's texts are rebuilt (_update_cell_a11y) on the frame
	# a particle is seen on it.
	var seen_collector: bool = false
	var collector_good: bool = false
	var collector_text: String = ""
	deadline = Time.get_ticks_msec() + 10000
	while board.call("is_replaying") and Time.get_ticks_msec() < deadline and not collector_good:
		for collector: LevelData.CollectorDef in session.grid.collectors:
			var here: Array = layer.call("particles_in_cell", collector.pos)
			if here.is_empty():
				continue
			seen_collector = true
			var cell: Control = _grid_cell(board, collector.pos)
			var first: Node2D = here[0]
			board.call("_update_cell_a11y", collector.pos)
			var role: String = cell.call("describe_role")
			collector_text = cell.accessibility_description
			collector_good = (String(cell.accessibility_name).contains(String(first.call("describe")))
				and role.begins_with("Needs ") and collector_text.contains(role))
			break
		await process_frame
	_check(seen_collector, "a particle sits on a collector cell during the replay")
	_check(collector_good, "the collector cell names its particle and its description keeps its role ('%s')" % collector_text)
	board.call("skip_replay")
	await _free_board(board)


func _test_missing_level() -> void:
	print("")
	print("--- a level that does not exist ---")
	_navigations.clear()
	var board: Control = _make_board({"level_number": 99})
	await _frames(3)
	_check(board != null and _session_of(board) == null, "no session for level 99")
	_check(board.call("is_dialog_open"), "a message is shown instead")
	_check(not board.call("start_pulse") and not board.call("play_solution_step"), "pulse and solution do nothing")
	board.call("refresh_from_session")
	board.call("skip_replay")
	board.call("set_wireframe", true)
	var info: Dictionary = board.call("get_cell_info", Vector2i.ZERO)
	_check(info.get("in_bounds") == false, "the debug API is safe without a session")
	var button: Button = board.get_node("Dialog/Center/Panel").find_child("Button", true, false) as Button
	_check(button != null and button.text == "Back to level select", "the message has a button back to the level select")
	if button != null:
		button.pressed.emit()
	_check(_navigations_to(&"level_select") == 1, "the button navigates to the level select")
	_check_no_errors("for a missing level")
	await _free_board(board)


## The first existing level whose first turn ends in `wanted` when chaos is
## forced to `chaos` before the pulse (0 when there is none).
func _level_ending_in(wanted: StringName, chaos: float) -> int:
	var count: int = _levels.call("get_level_count")
	for candidate: int in range(1, count + 1):
		if not _levels.call("has_level", candidate):
			continue
		var data: LevelData = _levels.call("load_level", candidate) as LevelData
		if data == null or not data.entropy_enabled:
			continue
		var probe: GameSession = GameSession.create(data)
		probe.debug_set_chaos(chaos)
		var predicted: TurnResult = probe.preview_pulse()
		if predicted != null and predicted.outcome == wanted:
			return candidate
	return 0


## Dark Stage (Task 7): the Overlord ending's tint is not red, rises over
## LIGHT_EASE_MIN to FLASH_TINT_ALPHA, and the board does not shake (the
## grid stays where it is for 0.5 s).
func _test_overlord_ending_is_not_red(board: Control, n: int) -> void:
	var flash: ColorRect = board.get_node("Flash") as ColorRect
	var tint: Color = flash.color
	var hue: float = tint.h * 360.0
	var from_red: float = minf(hue, 360.0 - hue)
	_check(from_red >= 20.0, "level %d: the Overlord tint is not red (hue %.0f)" % [n, hue])
	_check(tint.a < 0.05, "level %d: the Overlord tint starts dark (%.3f)" % [n, tint.a])
	var grid: Control = _layer(board, "GridContainer") as Control
	var at: Vector2 = grid.position
	var moved: bool = false
	var worst: float = 0.0
	var last: float = tint.a
	var started: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 500:
		await process_frame
		moved = moved or not grid.position.is_equal_approx(at)
		worst = maxf(worst, flash.color.a - last)
		last = flash.color.a
	_check(not moved, "level %d: the board does not shake" % n)
	var limit: float = float(board.get("FLASH_TINT_ALPHA"))
	_check(last > 0.0 and last <= limit + 0.0001, "level %d: the tint rises to at most %.2f (%.3f)" % [n, limit, last])
	_check(worst <= limit * 0.25, "level %d: the tint rises gently (largest step %.3f)" % [n, worst])


## Dark Stage (Task 7): a lost particle's cross is grey (stage.muted), not
## red; its cell is refused() (the red edge, spec 15.31). On the first level whose first
## wave, with nothing placed, loses a particle.
func _test_lost_particle_is_not_red() -> void:
	print("")
	print("--- a lost particle is grey, not red ---")
	var n: int = 0
	var count: int = _levels.call("get_level_count")
	for candidate: int in range(1, count + 1):
		if not _levels.call("has_level", candidate):
			continue
		var data: LevelData = _levels.call("load_level", candidate) as LevelData
		if data == null:
			continue
		var probe: GameSession = GameSession.create(data)
		var predicted: TurnResult = probe.preview_pulse()
		if predicted != null and predicted.lost_count > 0:
			n = candidate
			break
	_check(n > 0, "some level loses a particle on an empty first wave")
	if n == 0:
		return
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	board.call("close_dialog")
	board.call("set_cascade_speed", 1.0)
	board.call("start_pulse")
	var layer: Node = _layer(board, "ParticleLayer")
	var seen: Array[Dictionary] = []
	var deadline: int = Time.get_ticks_msec() + 20000
	while board.call("is_replaying") and seen.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
		seen = layer.call("effects_of", ParticleSpawner.EFFECT_LOST)
	_check(not seen.is_empty(), "level %d: a lost particle plays EFFECT_LOST" % n)
	var muted: Color = ThemePalette.stage_muted()
	for effect: Dictionary in seen:
		var color: Color = effect["color"]
		_check(is_equal_approx(color.r, muted.r) and is_equal_approx(color.g, muted.g) and is_equal_approx(color.b, muted.b),
			"level %d: the lost cross is stage.muted (%s)" % [n, color])
	board.call("skip_replay")
	await _free_board(board)
	_check_no_errors("with a lost particle")


## SKIP (audit A4): pressing Pulse during a replay is a UI press like every
## other HUD button (GameEvents.ui_pressed), and the burst of cascade events
## the skip catches up in one frame carries "skipped": true, so the sound
## and the vibration stay quiet for it (AudioManager, Haptics). Every event
## of the turn is still emitted once, so what counts them stays right.
func _test_skip_is_quiet() -> void:
	print("")
	print("--- a skip is a UI press; its burst is quiet ---")
	var board: Control = _make_board({"level_number": 24})
	await _frames(3)
	board.call("close_dialog")
	board.call("set_cascade_speed", 1.0)
	board.call("play_solution_step")
	var heard: Array[Dictionary] = []
	var presses: Array[int] = [0]
	var on_event: Callable = func(event: Dictionary) -> void: heard.append(event)
	var on_press: Callable = func() -> void: presses[0] += 1
	_events.connect("cascade_event", on_event)
	_events.connect("ui_pressed", on_press)
	board.call("start_pulse")
	var result: TurnResult = board.get("_replay_result") as TurnResult
	await _frames(2)
	_check(bool(board.call("is_replaying")), "the replay runs")
	var before: int = heard.size()
	var loud_before: bool = true
	for event: Dictionary in heard:
		if event.get("skipped", false):
			loud_before = false
	presses[0] = 0
	board.call("_on_pulse_pressed")
	_events.disconnect("cascade_event", on_event)
	_events.disconnect("ui_pressed", on_press)
	_check(not bool(board.call("is_replaying")), "Pulse during the replay skips it")
	_check(presses[0] == 1, "the skip is a UI press (%d)" % presses[0])
	_check(loud_before, "the events played before the skip are not marked")
	var burst: Array[Dictionary] = heard.slice(before)
	var all_marked: bool = not burst.is_empty()
	for event: Dictionary in burst:
		if not event.get("skipped", false):
			all_marked = false
	_check(all_marked, "every event of the skip's burst carries skipped (%d)" % burst.size())
	var total: int = 0
	if result != null:
		for step: Array in result.steps:
			total += step.size()
	_check(heard.size() == total, "every event of the turn is emitted once (%d of %d)" % [heard.size(), total])
	var marked_in_log: bool = false
	if result != null:
		for step: Array in result.steps:
			for event: Dictionary in step:
				if event.has("skipped"):
					marked_in_log = true
	_check(not marked_in_log, "the turn's own events are not changed")
	await _free_board(board)
	_check_no_errors("with a skipped replay")


## CAP LOSS (spec 15.5): level 29's second wave (of three, so the wave banner
## shows) sends 5 and 6 Amplitude to [1, 2] at the same moment (spec 15.38,
## its trap). A Kin there merges 11 into 9: the preview names the 2 destroyed
## before the pulse, the replay, the banner and the announcement name it
## after, and the wave is not a perfect wave.
func _test_cap_loss_is_shown() -> void:
	print("")
	print("--- density over 9: shown before and after the pulse ---")
	if not _levels.call("has_level", 29):
		print("  skip  no level 29")
		return
	for reduced: bool in [false, true]:
		_set_setting("reduced_motion", &"reduced_motion", reduced)
		var mode: String = "reduced motion" if reduced else "full motion"
		var board: Control = _make_board({"level_number": 29})
		await _frames(3)
		board.call("close_dialog")
		board.call("set_cascade_speed", 1.0)
		var session: GameSession = _session_of(board)
		board.call("start_pulse")
		board.call("skip_replay", false)
		await _frames(3)
		_check(session.turn_index == 1 and not session.is_finished, "%s: the second wave is planned (turn %d)" % [mode, session.turn_index])
		var empty: Dictionary = board.call("cap_marks")
		_check(empty.is_empty(), "%s: no Kin, no cap mark (%s)" % [mode, str(empty)])
		var at: Vector2i = Vector2i(1, 2)
		_check(board.call("place_operator_at", at, GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT), "%s: a Kin goes where the two stacks meet" % mode)
		await _frames(2)
		var marks: Dictionary = board.call("cap_marks")
		_check(marks.size() == 1 and int(marks.get(at, 0)) == 2, "%s: the preview marks 2 destroyed density on the Kin (%s)" % [mode, str(marks)])
		var described: String = (_grid_cell(board, at) as Control).accessibility_description
		_check(described.contains("This pulse would destroy 2 here: a particle holds at most 9."), "%s: the Kin's description says so (%s)" % [mode, described])
		_announced.clear()
		board.call("start_pulse")
		var layer: Node = _layer(board, "ParticleLayer")
		var word: Dictionary = {}
		var deadline: int = Time.get_ticks_msec() + 20000
		while board.call("is_replaying") and word.is_empty() and Time.get_ticks_msec() < deadline:
			await process_frame
			var texts: Array[Dictionary] = layer.call("effects_of", ParticleSpawner.EFFECT_TEXT)
			for effect: Dictionary in texts:
				if str(effect.get("text", "")) == "9 at most: 2 lost":
					word = effect
		_check(not word.is_empty(), "%s: the replay writes '9 at most: 2 lost' by the Kin" % mode)
		if not word.is_empty():
			var warn: Color = UiStyle.color(&"status.warn")
			var color: Color = word["color"]
			_check(is_equal_approx(color.r, warn.r) and is_equal_approx(color.g, warn.g) and is_equal_approx(color.b, warn.b),
				"%s: in the warn colour, not red (%s)" % [mode, color])
		var cap_cells: Dictionary = board.get("_cells")
		var cap_cell: Node = cap_cells.get(at)
		_check(cap_cell != null, "%s: the Kin's cell exists" % mode)
		if cap_cell != null:
			_check(float(cap_cell.call("refused_level")) == 0.0, "%s: no red refused edge on the Kin's cell" % mode)
		board.call("skip_replay", false)
		await _frames(3)
		var result: TurnResult = session.last_result
		_check(result != null and result.capped_density == 2 and not result.perfect,
			"%s: 2 density destroyed, not a perfect wave" % mode)
		var banner: String = (board.get("_banner_label") as Label).text
		_check(banner.contains("9 at most: 2 lost") and not banner.contains("PERFECT WAVE"), "%s: the banner names the loss (%s)" % [mode, banner])
		var said: String = " ".join(_announced)
		_check(said.contains("A particle holds at most 9, so 2 is destroyed.") and not said.contains("Perfect wave."),
			"%s: the announcement names the loss (%s)" % [mode, said])
		await _free_board(board)
	_set_setting("reduced_motion", &"reduced_motion", false)
	_check_no_errors("with a cap loss")


## Overload and stasis, forced with the debug chaos override on the first
## level with an entropy gauge that fails that way.
func _test_failed_outcomes() -> void:
	print("")
	print("--- overload and stasis ---")
	for wanted: StringName in [GameTypes.OUTCOME_OVERLOAD, GameTypes.OUTCOME_STASIS]:
		var forced: float = 100.0 if wanted == GameTypes.OUTCOME_OVERLOAD else 0.0
		var n: int = _level_ending_in(wanted, forced)
		if n == 0:
			print("  skip  no existing level ends in %s from forced chaos" % wanted)
			continue
		_navigations.clear()
		var board: Control = _make_board({"level_number": n})
		await _frames(3)
		var session: GameSession = _session_of(board)
		var stars_before: int = _saves.call("get_stars", n)
		var best_before: int = _saves.call("get_best_score", n)
		board.call("close_dialog")
		session.debug_set_chaos(forced)
		board.call("refresh_from_session")
		var gauge: Control = board.get_node("HUD").get("entropy_gauge")
		_check(gauge.visible and gauge.accessibility_name.begins_with("Chaos "), "level %d: the entropy gauge is shown ('%s')" % [n, gauge.accessibility_name])
		board.call("start_pulse")
		board.call("skip_replay")
		_check(session.outcome == wanted and board.call("is_ending"), "level %d: forced %s ends the level" % [n, wanted])
		_check(_last_summary.get("first_win") == false, "level %d: a loss has first_win false" % n)
		var label: Label = board.get_node("Flash/FlashLabel") as Label
		var banner: String = "CHAOS REACHED OVERLORD" if wanted == GameTypes.OUTCOME_OVERLOAD else "ORDER FELL INTO BASIS"
		_check(board.get_node("Flash").visible and label.text == banner, "level %d: the '%s' flash is shown" % [n, banner])
		if wanted == GameTypes.OUTCOME_OVERLOAD:
			await _test_overlord_ending_is_not_red(board, n)
		# The banner is a clause, never the bare name, and it fits the window.
		var plate_rect: Rect2 = label.get_global_rect()
		_check(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(plate_rect), "level %d: the flash plate is on screen (%s)" % [n, plate_rect])
		# The spoken reason of an unfinished level is one sentence: only its
		# first letter is made a capital, names and hyphens stay as written.
		var reason: String = board.call("_incomplete_reason", {
			"zones": [{"met": false, "zone_index": 0, "delivered": 0, "required": 3}],
			"missing_required_combos": [&"fragment_gather_resolve"],
		})
		_check(reason == "The Observer got 0 of 3, combo Fragment-Gather-Resolve was not triggered, chaos ended outside the Equilibrium zone.", "level %d: the reason is a plain sentence ('%s')" % [n, reason])
		_check(_saves.call("get_stars", n) == stars_before and _saves.call("get_best_score", n) == best_before, "level %d: a failure is not recorded" % n)
		# The banner ends on its own and the board moves on.
		var deadline: int = Time.get_ticks_msec() + 5000
		while _navigations_to(&"level_complete") == 0 and Time.get_ticks_msec() < deadline:
			await process_frame
		var outcome_sent: Variant = null
		for entry: Dictionary in _navigations:
			var params: Dictionary = entry["params"]
			outcome_sent = params.get("outcome")
		_check(_navigations_to(&"level_complete") == 1 and outcome_sent == wanted, "level %d: navigates to level_complete with outcome %s after the banner" % [n, wanted])
		_check_no_errors("for a forced %s" % wanted)
		await _free_board(board)


# ----------------------------------------------------------------------------
# Part 3: the animated tutorial
# ----------------------------------------------------------------------------

func _status_label_of(board: Control) -> Label:
	return board.get_node("HUD").find_child("Status", true, false) as Label


## THE READY LINE is on the status line (OBSERVER TAP, 2026-12-12): the
## HUD's whole line is the board's written ready line, which names the
## Observer, and the label shows it or one of its shorter forms.
func _says_ready(board: Control) -> bool:
	var whole: String = board.call("_ready_line", true)
	# FOLLOW ME's wave moment (a wave before the last, follow_wave_moment()):
	# its own line where Pulse shows no word or there is no Pulse (levels
	# 1-13, no countdown); the ready line itself where Pulse shows its word.
	if bool(board.call("follow_wave_moment")):
		whole = board.call("_follow_wave_line", true)
	var shown: String = _status_label_of(board).text
	var word: bool = whole == board.call("_ready_line_for", true)
	var forms: Array[String] = [whole, board.call("_ready_short", word), board.call("_ready_tiny", word)]
	return whole.contains(Names.OBSERVER) and str(board.get_node("HUD").call("status_text")) == whole and forms.has(shown)


## One finished try at level `n` that is not won: chaos forced to Overlord
## on a level with the gauge, else empty pulses until the level ends.
func _lose_once(n: int) -> void:
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("close_dialog")
	if session.entropy_enabled:
		session.debug_set_chaos(100.0)
		board.call("refresh_from_session")
	var guard: int = 0
	while not session.is_finished and guard < 40:
		guard += 1
		board.call("start_pulse")
		board.call("skip_replay")
	_check(session.is_finished and session.outcome != GameTypes.OUTCOME_WIN, "level %d: a try that is not won (%s)" % [n, session.outcome])
	await _free_board(board)


## Spec 15.30 and 15.40: what a fresh start shows (TutorialPolicy): the
## tutorial on a level's first visit (cue levels too, under it no cue), the
## cue once it was seen, the fail count, the after-fails opening, the
## Tutorial key and the action log.
## TIMER OFF (first world, fix round 1 of Task 6.3): with the Auto-pulse
## timer set to Off, the countdown step (GameTypes.FIRST_COUNTDOWN_LEVEL,
## 14) writes and speaks its cue_timer_off, holds no guide hold, opens its
## tutorial with intro_timer_off spoken and only its Off steps ("Step 1 of
## 2", two pips), clamps a step resumed from the Standard list into the Off
## list, and keeps the list it opened with when the setting changes while
## it is open (the next opening follows the setting). Back at Standard the
## clock texts and steps return. Runs on a save where every tutorial is seen.
func _test_timer_off_texts() -> void:
	print("")
	print("--- the countdown step at the timer Off (first world fix round 1) ---")
	const STEP: int = GameTypes.FIRST_COUNTDOWN_LEVEL
	_settings.call("set_auto_pulse_timer", &"off")
	var heard_from: int = _announced.size()
	var board: Control = _make_board({"level_number": STEP})
	await _frames(3)
	var level: LevelData = board.get("level")
	var off_steps: int = level.tutorial.steps_for(true).size()
	var on_steps: int = level.tutorial.steps_for(false).size()
	_check(not level.cue_timer_off.is_empty() and not level.intro_timer_off.is_empty() and off_steps == 2 and on_steps == 3,
		"level %d: has cue_timer_off, intro_timer_off and 2 Off / 3 clock steps (%d / %d)" % [STEP, off_steps, on_steps])
	_check(board.call("cue_text") == level.cue_timer_off and board.call("cue_text", false) == _spoken_cue(level.cue_timer_off),
		"level %d at Off: the written and spoken cue are cue_timer_off ('%s')" % [STEP, board.call("cue_text")])
	var status: Label = _status_label_of(board)
	_check(not board.call("is_dialog_open") and board.call("is_cue_shown") and status.text == level.cue_timer_off,
		"level %d at Off: the Off cue is on the status line ('%s')" % [STEP, status.text])
	var heard: PackedStringArray = _announced.slice(heard_from)
	_check(_spoken_cue(level.cue_timer_off) in heard and not (level.cue in heard) and not (_spoken_cue(level.cue) in heard),
		"level %d at Off: the Off cue is spoken, the clock cue is not %s" % [STEP, str(heard)])
	_check(not bool(board.call("guide_hold")), "level %d at Off: no guide hold (there is no countdown to hold)" % STEP)
	_check(board.call("request_tutorial", &"key") and board.call("is_tutorial_open"), "level %d at Off: the Tutorial key opens it" % STEP)
	var player: Control = board.call("get_tutorial")
	var state: Dictionary = player.call("state")
	_check(int(player.call("step_count")) == off_steps and int(state["steps"]) == off_steps and (state["pips"] as Array).size() == off_steps,
		"level %d at Off: the tutorial counts the Off steps (%d, %d pips)" % [STEP, int(state["steps"]), (state["pips"] as Array).size()])
	_check(state["progress_text"] == "Step 1 of 2" and str(state["caption"]) == "Your clock is off in Settings.",
		"level %d at Off: step 1 is the clock-off step ('%s', '%s')" % [STEP, state["progress_text"], state["caption"]])
	var spoken: String = str(state["spoken"])
	_check(spoken.ends_with("Press %s for the next step, %s to go back, %s to hear a step again, %s to skip the tutorial." % [KeyBindings.keys_text(KeyBindings.MOVE_RIGHT), KeyBindings.keys_text(KeyBindings.MOVE_LEFT), KeyBindings.keys_text(KeyBindings.MOVE_UP), KeyBindings.keys_text(KeyBindings.BACK)]),
		"level %d: the spoken opening ends with the lesson's keys ('%s')" % [STEP, spoken])
	_check(spoken.contains(level.intro_timer_off) and not spoken.contains(level.intro) and spoken.contains("Step 1 of 2:") and spoken.contains("2 steps"),
		"level %d at Off: the spoken opening reads intro_timer_off and counts 2 steps ('%s')" % [STEP, spoken])
	player.call("next")
	state = player.call("state")
	_check(state["progress_text"] == "Step 2 of 2" and str(state["caption"]).contains("sends each wave") and str(state["next_text"]) == "Got it",
		"level %d at Off: step 2 of 2 is Pulse sending each wave, the last ('%s', '%s')" % [STEP, state["progress_text"], state["caption"]])
	_check(str(state["spoken"]).contains("Step 2 of 2:"), "level %d at Off: step 2 is spoken as 2 of 2 ('%s')" % [STEP, state["spoken"]])
	player.call("next")
	await _frames(1)
	_check(not board.call("is_tutorial_open"), "level %d at Off: Next on the last Off step closes it" % STEP)
	await _free_board(board)
	# A step resumed from the Standard list (step 3 of 3) at Off is clamped
	# into the Off list: its last step.
	_settings.call("set_auto_pulse_timer", &"standard")
	board = _make_board({"level_number": STEP})
	await _frames(3)
	_check(board.call("cue_text") == level.cue, "level %d at Standard: the clock cue ('%s')" % [STEP, board.call("cue_text")])
	board.call("open_tutorial", 2)
	player = board.call("get_tutorial")
	_check(int(player.call("step_index")) == 2 and int(player.call("step_count")) == on_steps,
		"level %d at Standard: step 3 of %d opens" % [STEP, int(player.call("step_count"))])
	var resume: Dictionary = board.call("get_resume_state")
	_check(int(resume.get("tutorial_step", -1)) == 2, "level %d: the resume state carries step 3 (%s)" % [STEP, str(resume.get("tutorial_step"))])
	await _free_board(board)
	_settings.call("set_auto_pulse_timer", &"off")
	board = _make_board({"level_number": STEP, "resume": resume})
	await _frames(3)
	player = board.call("get_tutorial")
	state = player.call("state")
	_check(board.call("is_tutorial_open") and int(player.call("step_index")) == off_steps - 1 and int(player.call("step_count")) == off_steps and state["progress_text"] == "Step 2 of 2",
		"level %d: resumed at Off, step 3 is clamped to the last Off step (%d of %d, '%s')" % [STEP, int(player.call("step_index")) + 1, int(player.call("step_count")), state["progress_text"]])
	# The setting changed while the tutorial is open: it keeps its list; the
	# next opening follows the setting.
	board.call("close_dialog")
	await _frames(1)
	board.call("open_tutorial")
	_settings.call("set_auto_pulse_timer", &"standard")
	await _frames(1)
	_check(int(player.call("step_count")) == off_steps and player.call("state")["progress_text"] == "Step 1 of 2",
		"level %d: Standard chosen while it is open keeps the Off list (%d steps)" % [STEP, int(player.call("step_count"))])
	player.call("next")
	player.call("next")
	await _frames(1)
	_check(not board.call("is_tutorial_open"), "level %d: it still ends after its own last step" % STEP)
	board.call("open_tutorial")
	state = player.call("state")
	_check(int(player.call("step_count")) == on_steps and state["progress_text"] == "Step 1 of 3" and str(state["spoken"]).contains(level.intro),
		"level %d: the next opening at Standard shows the clock steps and intro ('%s', '%s')" % [STEP, state["progress_text"], state["spoken"]])
	board.call("close_dialog")
	_check_no_errors("level %d at the timer Off" % STEP)
	await _free_board(board)


func _test_start_policy() -> void:
	print("")
	print("--- what a fresh start shows (spec 15.30, 15.40) ---")
	_saves.call("reset_tutorials")
	# 1. Level 1: the first visit opens its tutorial by itself (spec 15.40),
	# saved as seen and no player action; a restart opens nothing; the
	# Tutorial key opens it again on demand, as a player's action.
	var board: Control = _make_board({"level_number": 1})
	await _frames(3)
	_check(board.call("is_tutorial_open"), "level 1: the first visit opens the tutorial")
	_check(_saves.call("tutorial_seen", 1), "level 1: the first visit's tutorial is saved as seen")
	_check(not board.call("is_cue_shown"), "level 1: no cue under the first visit's tutorial")
	var log: ActionLog = board.call("get_action_log")
	_check(log != null and not log.has_player_action(), "level 1: the first visit's opening is no player action")
	board.call("close_dialog")
	await _frames(1)
	_check(not board.call("is_dialog_open") and _grid_has_focus(board), "level 1: closing it gives the grid back")
	_check(board.call("restart_level"), "level 1: restart_level()")
	await _frames(2)
	_check(not board.call("is_dialog_open"), "level 1: no tutorial after a restart")
	_check(board.call("request_tutorial", &"key"), "level 1: request_tutorial() opens it")
	_check(board.call("is_tutorial_open"), "level 1: open on demand")
	log = board.call("get_action_log")
	_check(log.has_player_action(), "level 1: opening it on demand is a player action")
	board.call("close_dialog")
	await _free_board(board)
	# 2. A second visit to a seen level opens nothing: level 1 has a cue, so
	# it shows the cue instead.
	board = _make_board({"level_number": 1})
	await _frames(3)
	_check(not board.call("is_dialog_open"), "level 1: the second visit opens no tutorial")
	_check(board.call("is_cue_shown") == (board.get("level") as LevelData).has_cue(), "level 1: the second visit shows its cue")
	await _free_board(board)
	# 3. Level 14 (a teaching level) the same: its tutorial on the first visit.
	board = _make_board({"level_number": 14})
	await _frames(3)
	_check(board.call("is_tutorial_open") and not board.call("is_cue_shown"), "level 14: the first visit opens the tutorial, no cue under it")
	board.call("close_dialog")
	await _free_board(board)
	# Every later step is about a seen level.
	_saves.call("mark_all_tutorials_seen")
	# 4. Level 19, seen, opens on the board with its cue, and the cue is the
	# level's own line exactly: no tutorial sentence before level
	# GameBoard.CUE_SUFFIX_FROM (32). The spoken one has it on every level.
	board = _make_board({"level_number": 19})
	await _frames(3)
	var status: Label = _status_label_of(board)
	var level_7: LevelData = board.get("level")
	_check(not board.call("is_dialog_open") and _grid_has_focus(board), "level 19: opens on the board with the grid focused")
	_check(level_7 != null and level_7.has_cue() and board.call("cue_text") == level_7.cue,
		"level 19: cue_text() is the level's cue exactly ('%s')" % board.call("cue_text"))
	_check(board.call("cue_text", false) == _spoken_cue(level_7.cue), "level 19: the spoken cue ends with the way to the tutorial ('%s')" % board.call("cue_text", false))
	_check(board.call("is_cue_shown") and status.text == level_7.cue, "level 19: the cue is on the status line ('%s')" % status.text)
	await _free_board(board)
	# 5. Level 35 (from level 32 the cue ends with the Tutorial key): the
	# cue, until the first board action.
	board = _make_board({"level_number": 35})
	await _frames(3)
	status = _status_label_of(board)
	var session: GameSession = _session_of(board)
	_check(not board.call("is_dialog_open") and board.call("is_cue_shown"), "level 35: the cue shows, no panel")
	_check(status.text.begins_with((board.get("level") as LevelData).cue) and status.text.contains("Press T for the tutorial."), "level 35: the cue names the key ('%s')" % status.text)
	_check(str(board.call("cue_text", true)).ends_with("Press T for the tutorial."), "level 35: the cue still ends with the suffix")
	_check(status.accessibility_name == board.call("cue_text", false), "level 35: the spoken cue ('%s')" % status.accessibility_name)
	var cue_line: String = status.text
	var cell: Vector2i = _free_cells(session, 1)[0]
	_check(board.call("place_operator_at", cell, _stocked_type(session)), "level 35: a piece is placed")
	_check(not board.call("is_cue_shown") and status.text != cue_line, "level 35: the first action ends the cue ('%s')" % status.text)
	await _free_board(board)
	board = _make_board({"level_number": 35})
	await _frames(3)
	status = _status_label_of(board)
	board.call("show_hint")
	_check(not board.call("is_cue_shown") and status.text != cue_line, "level 35: a hint ends the cue too")
	await _free_board(board)
	# 5b. A resume taken while the cue shows writes it again.
	board = _make_board({"level_number": 35})
	await _frames(3)
	var resume: Dictionary = board.call("get_resume_state")
	_check(resume.get("cue") == true, "level 35: the resume state carries the cue")
	await _free_board(board)
	board = _make_board({"level_number": 35, "resume": resume})
	await _frames(3)
	_check(board.call("is_cue_shown") and _status_label_of(board).text == cue_line, "level 35: a resumed board shows the cue again")
	await _free_board(board)
	# 6. Two tries that are not won open the tutorial on the next try, once.
	var fails_before: int = _saves.call("get_fails", 38)
	_check(fails_before == 0, "level 38: no fail yet (%d)" % fails_before)
	await _lose_once(38)
	board = _make_board({"level_number": 38})
	await _frames(3)
	_check(not board.call("is_dialog_open"), "level 38: one try that was not won opens nothing")
	await _free_board(board)
	await _lose_once(38)
	_check(_saves.call("get_fails", 38) == 2, "level 38: two fails are saved (%d)" % _saves.call("get_fails", 38))
	var spoken: PackedStringArray = PackedStringArray()
	var listener: Callable = func(text: String) -> void: spoken.append(text)
	_events.connect("announce", listener)
	board = _make_board({"level_number": 38})
	await _frames(3)
	_events.disconnect("announce", listener)
	_check(board.call("is_tutorial_open"), "level 38: the next try opens the tutorial")
	_check(_status_label_of(board).text == "Here is how this level works.", "level 38: the gentle line is on the status line ('%s')" % _status_label_of(board).text)
	_check("Here is how this level works." in spoken, "level 38: and it is announced")
	_check(_saves.call("tutorial_popped", 38), "level 38: the opening is saved")
	log = board.call("get_action_log")
	_check(not log.has_player_action(), "level 38: the after-fails opening is no player action")
	board.call("close_dialog")
	await _free_board(board)
	await _lose_once(38)
	board = _make_board({"level_number": 38})
	await _frames(3)
	_check(not board.call("is_dialog_open"), "level 38: once per level: the next try opens nothing")
	await _free_board(board)
	# 7. A win adds no fail; leaving for the menu adds no fail.
	var fails_7: int = _saves.call("get_fails", 19)
	board = _make_board({"level_number": 19})
	await _frames(3)
	session = _session_of(board)
	var guard: int = 0
	while not session.is_finished and guard < 40:
		guard += 1
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
	_check(session.outcome == GameTypes.OUTCOME_WIN and _saves.call("get_fails", 19) == fails_7, "level 19: a win adds no fail")
	await _free_board(board)
	_navigations.clear()
	board = _make_board({"level_number": 14})
	await _frames(3)
	session = _session_of(board)
	board.call("place_operator_at", _free_cells(session, 1)[0], _stocked_type(session))
	# The HUD's Menu button (Escape would first deselect the operator).
	board.call("_on_menu_pressed")
	await _frames(1)
	_check(_navigations_to(&"level_select") == 1 and _saves.call("get_fails", 14) == 0, "level 14: leaving for the menu adds no fail")
	await _free_board(board)
	# 8. The Tutorial key.
	board = _make_board({"level_number": 41})
	await _frames(3)
	_check(not board.call("is_dialog_open"), "level 41: opens on the board")
	_key(KEY_T)
	await _frames(1)
	_check(board.call("is_tutorial_open"), "level 41: T opens the tutorial")
	log = board.call("get_action_log")
	_check(log.has_player_action(), "level 41: opening it with T is a player action")
	board.call("close_dialog")
	board.call("show_hint")
	_check(board.call("is_hint_visible"), "level 41: a hint shows")
	_key(KEY_T)
	await _frames(1)
	_check(board.call("is_tutorial_open") and not board.call("is_hint_visible"), "level 41: T hides the hint and opens the tutorial")
	board.call("close_dialog")
	session = _session_of(board)
	board.call("play_solution_step")
	board.call("start_pulse")
	_check(board.call("is_replaying"), "level 41: a wave is replayed")
	var heard: int = _announcements
	_key(KEY_T)
	_check(not board.call("is_tutorial_open") and _status_label_of(board).text == "The tutorial opens while you plan a wave.", "level 41: T during a replay opens nothing and says why ('%s')" % _status_label_of(board).text)
	_check(_announcements > heard and _last_announcement == "The tutorial opens while you plan a wave.", "level 41: screen readers hear the refusal too ('%s')" % _last_announcement)
	board.call("skip_replay")
	await _frames(1)
	# Through to the end banner: T keeps the outcome on the status line and
	# only tells screen readers when the tutorial can be opened.
	guard = 0
	while not session.is_finished and guard < 40:
		guard += 1
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
	await _frames(1)
	_check(session.is_finished and board.get("_ending"), "level 41: the level ends with its banner")
	var outcome_line: String = _status_label_of(board).text
	heard = _announcements
	_key(KEY_T)
	await _frames(1)
	_check(not board.call("is_tutorial_open") and _status_label_of(board).text == outcome_line and outcome_line != "The tutorial opens while you plan a wave.",
		"level 41: T during the end banner keeps the outcome line ('%s')" % _status_label_of(board).text)
	_check(_announcements > heard and _last_announcement == "You can open the tutorial on your next try.", "level 41: and screen readers hear when it can open ('%s')" % _last_announcement)
	_check_no_errors("in the tutorial start policy")
	await _free_board(board)


## The guided start (simpler start, GameBoard GUIDE) on level 1: the first
## visit opens its tutorial (spec 15.40) and closing it gives the guided
## board: the one stocked type armed silently (no player event, no hint
## counted), the guide glow on the stored solution's first cell with the
## cursor on it, facing right again after a rotate and a restart, the glow
## put out by the first placement and back after a restart. Level 1's file
## sets "guide"; level 14's (the next teaching level) does not. Level 1 has
## no countdown (first world Part A), so nothing holds a clock for the
## guide: the guide hold is the countdown step's (level 14, test_wave_timing_smoke).
func _test_guided_start() -> void:
	print("")
	print("--- the guided start (simpler start) on level 1 ---")
	_saves.call("reset_tutorials")
	var board: Control = _make_board({"level_number": 1})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var level: LevelData = board.get("level")
	_check(level != null and level.guide, "level 1: the loaded level is guided")
	_check(board.call("is_tutorial_open"), "level 1: the first visit opens the tutorial (spec 15.40)")
	var no_action_before_close: bool = not (board.call("get_action_log") as ActionLog).has_player_action()
	board.call("close_dialog")
	await _frames(1)
	_check(not board.call("is_dialog_open"), "level 1: closing it gives the guided board")
	# The rest of this pass is about seen levels.
	_saves.call("mark_all_tutorials_seen")
	_check(int(board.call("get_armed_operator")) == GameTypes.OpType.ADDER, "level 1: Kin is armed by itself (%d)" % int(board.call("get_armed_operator")))
	var log: ActionLog = board.call("get_action_log")
	var kinds: Array[String] = []
	for event: Dictionary in log.events():
		kinds.append(str(event["k"]))
	_check(no_action_before_close and not kinds.has("select"), "level 1: the silent arming is no player event (%s)" % [kinds])
	var target: Vector2i = HintPlanner.target_arrangement(level, 0)[0]["pos"]
	var guide: Vector2i = board.call("guide_cell")
	_check(guide == target and guide != NO_CELL, "level 1: the guide glow is on the solution's first cell (%s, want %s)" % [guide, target])
	_check(board.get("_cursor") == guide, "level 1: the cursor starts on the guide cell (%s)" % board.get("_cursor"))
	# First world Part A: level 1 has no countdown, so no guide hold (it
	# moved to the countdown step, GameTypes.FIRST_COUNTDOWN_LEVEL).
	var guide_pacer: WavePacer = board.get_node("WavePacer") as WavePacer
	_check(not bool(board.call("guide_hold")) and guide_pacer.hold_reason() != WavePacer.HOLD_GUIDE and not (board.get("level") as LevelData).has_auto_pulse(),
		"level 1: no countdown, so no guide hold ('%s')" % guide_pacer.hold_reason())
	_check(_grid_has_focus(board) and root.gui_get_focus_owner() == (board.get("_cells") as Dictionary).get(guide), "level 1: the guide cell has the focus")
	# The glow rises like every light: never 0 to full in under 0.5 s.
	board.set_process(false)
	board.set("_guide_level", 0.0)
	board.call("_process", 0.25)
	var half_way: float = board.call("guide_glow_level")
	board.call("_process", 0.3)
	_check(half_way > 0.0 and half_way < 1.0 and is_equal_approx(float(board.call("guide_glow_level")), 1.0),
		"level 1: the glow rises over StageLight.RISE_SECONDS (%.2f after 0.25 s)" % half_way)
	_check(_layer(board, "Overlay/GuideGlow").visible, "level 1: the GuideGlow halo shows at Full")
	board.set_process(true)
	# THE TAP CYCLE (first world, Part C): a placement always faces right,
	# so a rotate with the Kin armed and nothing to turn turns no placement;
	# a restart faces right too.
	board.call("_rotate_target")
	_check(board.call("place_facing") == GameTypes.DIR_RIGHT, "level 1: a rotate with the Kin armed does not turn the placement (%s)" % board.call("place_facing"))
	_check(board.call("restart_level"), "level 1: restart_level()")
	await _frames(2)
	session = _session_of(board)
	_check(board.call("place_facing") == GameTypes.DIR_RIGHT, "level 1: a restart places facing right (%s)" % board.call("place_facing"))
	_check(board.call("guide_cell") == target, "level 1: the glow is back after a restart")
	_check(int(board.call("get_armed_operator")) == GameTypes.OpType.ADDER, "level 1: Kin is armed again after a restart")
	# A tap on the already lit Kin tile keeps it armed (the player's choice
	# now, logged as a select); the guide cell then takes one Kin. With none
	# left a tap on the tile says so; the one type of the level stays in hand
	# (THE TRAY GIVES).
	var tray: Node = board.get_node("HUD").get("operator_tray")
	var told: int = _announcements
	_press_tile(tray, GameTypes.OpType.ADDER)
	_check(int(board.call("get_armed_operator")) == GameTypes.OpType.ADDER, "level 1: a tap on the silently armed Kin tile keeps it armed (%d)" % int(board.call("get_armed_operator")))
	_check(_announcements > told, "level 1: that tap is announced")
	var select_logged: bool = false
	for event: Dictionary in (board.call("get_action_log") as ActionLog).events():
		if str(event["k"]) == "select":
			select_logged = true
	_check(select_logged, "level 1: that tap is a select in the action log")
	board.call("_activate_cell", target)
	_check(session.get_operator(target) != null, "level 1: the guide cell then takes one Kin (%d on the board)" % session.operators_placed().size())
	_press_tile(tray, GameTypes.OpType.ADDER)
	_check(int(board.call("get_armed_operator")) == GameTypes.OpType.ADDER, "level 1: a second tap keeps the one type in hand")
	_check(board.call("restart_level"), "level 1: restart_level() after the tray pass")
	await _frames(2)
	session = _session_of(board)
	# One placement on the guide cell: a Kin facing right, and the glow goes out.
	var heard: int = _announcements
	_check(board.call("place_operator_at", target), "level 1: one place_operator_at(guide_cell())")
	var op: OperatorBase = session.get_operator(target)
	_check(op != null and op.type == GameTypes.OpType.ADDER and op.dir == GameTypes.DIR_RIGHT, "level 1: a Kin facing right stands on the guide cell")
	_check(board.call("guide_cell") == NO_CELL, "level 1: the first placement puts the glow out")
	var placed_pacer: WavePacer = board.get_node("WavePacer") as WavePacer
	_check(not bool(board.call("guide_hold")) and placed_pacer.hold_reason() != WavePacer.HOLD_GUIDE,
		"level 1: still no guide hold after the first placement ('%s')" % placed_pacer.hold_reason())
	_check(_announcements > heard, "level 1: the placement itself is announced as always")
	# Every operator in stock is placed on the first wave: the status says what to do.
	for extra: Dictionary in HintPlanner.target_arrangement(level, 0):
		if session.operators_unused() > 0 and extra["pos"] != target:
			board.call("place_operator_at", extra["pos"])
	_check(session.operators_unused() == 0, "level 1: every Kin in stock is placed (%d left)" % session.operators_unused())
	var status_text: String = _status_label_of(board).text
	# No Pulse on level 1 (no countdown): the ready line names the Observer
	# tap only, and its spoken form the key that fires it there.
	_check(_says_ready(board) and status_text == "Now tap the Observer to send the stream." and _status_label_of(board).accessibility_name == "Now tap the Observer, or press Enter on it.",
		"level 1: the status line is the ready line once the Kin is placed, teaching the Observer tap ('%s' / '%s')" % [status_text, _status_label_of(board).accessibility_name])
	# During the replay: plain words on screen, the step count for screen readers.
	board.call("start_pulse")
	var replay_label: Label = _status_label_of(board)
	_check(board.call("is_replaying") and replay_label.text == "Watch the pulse. Tap to skip.", "level 1: the replay status says how to skip ('%s')" % replay_label.text)
	_check(replay_label.accessibility_name.begins_with("Cascade step") or replay_label.accessibility_name.begins_with("Particles enter"),
		"level 1: the replay status is spoken as the step ('%s')" % replay_label.accessibility_name)
	await _wait_for_replay(board, 20.0)
	_check(board.call("restart_level"), "level 1: restart_level() after the replay")
	await _frames(2)
	session = _session_of(board)
	_check(board.call("place_operator_at", target), "level 1: the Kin is placed again after the restart")
	_check(_says_ready(board), "level 1: the ready line again once the one Kin is placed ('%s')" % _status_label_of(board).text)
	# ONE MEANING OF READY (first world): the forecast wins.
	_check(bool(board.call("board_ready")), "level 1: board_ready() once the Kin stands on the solution cell")
	var ready_forecast: Array = board.call("forecast")
	_check(ready_forecast.size() == 1 and ready_forecast[0]["state"] == GameTypes.ZONE_EXACT,
		"level 1: the forecast says exact (%s)" % str(ready_forecast))
	# Every winning layout is ready, not only the stored one: scan the Kin's cell and facing.
	var ready_layouts: int = 0
	var scan_agree: bool = true
	board.call("remove_operator_at", target)
	for gy: int in range(session.grid.size.y):
		for gx: int in range(session.grid.size.x):
			for dir_vec: Vector2i in GameTypes.DIRECTIONS:
				if not bool(board.call("place_operator_at", Vector2i(gx, gy), GameTypes.OpType.ADDER, dir_vec)):
					continue
				var scanned: Array = board.call("forecast")
				var wins: bool = scanned.size() == 1 and scanned[0]["state"] == GameTypes.ZONE_EXACT
				ready_layouts += 1 if bool(board.call("board_ready")) else 0
				scan_agree = scan_agree and (bool(board.call("board_ready")) == wins)
				board.call("remove_operator_at", Vector2i(gx, gy))
	_check(scan_agree and ready_layouts >= 1, "level 1: board_ready() is exactly 'every Observer exact', for every layout of one Kin (%d ready)" % ready_layouts)
	board.call("place_operator_at", target, GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT)
	# The cue suffix (spec 15.40): none before level CUE_SUFFIX_FROM (32).
	var board_script: GDScript = board.get_script()
	_check(not board_script.call("cue_has_suffix", 1) and not board_script.call("cue_has_suffix", 31), "cue_has_suffix: false for levels 1 and 31")
	_check(board_script.call("cue_has_suffix", 32) and board_script.call("cue_has_suffix", GameTypes.LEVEL_COUNT), "cue_has_suffix: true for levels 32 and %d" % GameTypes.LEVEL_COUNT)
	# A removal does not light it again.
	_check(board.call("remove_operator_at", target), "level 1: the Kin is removed again")
	_check(board.call("guide_cell") == NO_CELL, "level 1: a removal does not light the glow again")
	_check(not _says_ready(board), "level 1: with the Kin back in stock the status no longer is the ready line")
	_check(int(session.hints_used) == 0, "level 1: no hint was counted (%d)" % int(session.hints_used))
	# High contrast: an edge, no halo; reduced motion: steady.
	_settings.set("high_contrast_mode", true)
	_check(board.call("guide_glow_mode") == LookLevel.GUIDE_EDGE, "high contrast: the glow is an edge")
	_settings.set("high_contrast_mode", false)
	_settings.set("reduced_motion", true)
	_check(board.call("guide_glow_mode") == LookLevel.GUIDE_STEADY, "reduced motion: the glow is steady")
	_settings.set("reduced_motion", false)
	# One Escape on the silently armed level leaves, as before the simpler start.
	_check(board.call("restart_level"), "level 1: restart_level() for Escape")
	await _frames(2)
	_check(int(board.call("get_armed_operator")) >= 0 and not board.call("handle_back"),
		"level 1: Escape on the silent arming is not taken by the board (one press leaves)")
	# Placing on a cell other than the guide cell also puts the glow out.
	var guide_now: Vector2i = board.call("guide_cell")
	var other: Vector2i = NO_CELL
	var grid_size: Vector2i = _session_of(board).grid.size
	for y: int in grid_size.y:
		for x: int in grid_size.x:
			var c: Vector2i = Vector2i(x, y)
			if other == NO_CELL and c != guide_now and _session_of(board).can_place(GameTypes.OpType.ADDER, c):
				other = c
	_check(other != NO_CELL and guide_now != NO_CELL, "level 1: another cell can take the Kin")
	_check(board.call("place_operator_at", other) and board.call("guide_cell") == NO_CELL,
		"level 1: placing on another cell puts the glow out too")
	_check_no_errors("in the guided start")
	await _free_board(board)
	# A rewind to wave 1 does not light the glow again (wave 1's operators
	# return). Levels 1-10 have one wave (spec 15.38, first world Part B), so
	# the first level with two is guided here for the pass, and unguided
	# again after it.
	_levels.set("rewind_stamina", RewindStamina.new())
	for n: int in [1, 11, 12, 13, 14]:
		board = _make_board({"level_number": n})
		await _frames(3)
		if int(_session_of(board).turns_total) < 2:
			await _free_board(board)
			continue
		var guided: LevelData = board.get("level")
		var was_guided: bool = guided.guide
		guided.guide = true
		board.set("_guide_target", board.call("_find_guide_target"))
		_check(board.call("guide_cell") != NO_CELL, "level %d: guided, the glow shows" % n)
		_check(board.call("play_solution_step") and board.call("start_pulse"), "level %d: pulsed wave 1" % n)
		board.call("skip_replay")
		_check(board.call("rewind", true), "level %d: rewound to wave 1" % n)
		await _frames(2)
		_check(board.call("guide_cell") == NO_CELL, "level %d: no glow after a rewind to wave 1" % n)
		guided.guide = was_guided
		await _free_board(board)
		break
	# Without the guide (level 14's file has none) no glow; its one type is
	# still armed silently.
	board = _make_board({"level_number": 14})
	await _frames(3)
	var level_4: LevelData = board.get("level")
	_check(level_4 != null and not level_4.guide, "level 14: the loaded level is not guided")
	_check(board.call("guide_cell") == NO_CELL, "level 14 unguided: no glow")
	_check(int(board.call("get_armed_operator")) == GameTypes.OpType.ADDER and not (board.call("get_action_log") as ActionLog).has_player_action(),
		"level 14: its one type is armed silently (%d)" % int(board.call("get_armed_operator")))
	await _free_board(board)


# ----------------------------------------------------------------------------
# THE TAP CYCLE (first world, Part C; GameBoard INPUT)
# ----------------------------------------------------------------------------

## The tap-cycle passes run on level 1: one Kin in stock on a 3x3 board,
## armed by itself (one stocked type), and no stream through TAP_CELL (the
## Emitter drops down column 0), so an edit there changes no forecast and
## its announcement is the edit's own sentence alone.
const TAP_LEVEL: int = 1
const TAP_CELL: Vector2i = Vector2i(1, 1)
## An empty cell of level 1 away from TAP_CELL and every stream.
const TAP_OTHER: Vector2i = Vector2i(2, 0)
## The announcements of five taps on an empty TAP_CELL: placed facing right,
## then down, left, up, and the tap after up takes it away.
const TAP_SAID: Array[String] = [
	"Kin placed on row 2, column 2, facing right. 0 left.",
	"Kin facing down.",
	"Kin facing left.",
	"Kin facing up.",
	"Cell cleared.",
]
## The facings after each of those taps (ZERO: the cell is empty again).
const TAP_FACING: Array[Vector2i] = [GameTypes.DIR_RIGHT, GameTypes.DIR_DOWN, GameTypes.DIR_LEFT, GameTypes.DIR_UP, Vector2i.ZERO]


## Level 1 with a won try in the scratch save (follow me shows nothing,
## so every status line is the edit's own) and its tutorial seen, the
## grid free.
func _tap_board() -> Control:
	_saves.call("mark_all_tutorials_seen")
	_saves.call("note_attempt", TAP_LEVEL)
	_saves.call("record_result", TAP_LEVEL, 120, 3)
	var board: Control = _make_board({"level_number": TAP_LEVEL})
	await _frames(3)
	board.call("close_dialog")
	await _frames(1)
	return board


## The announcements made since `_announced` held `from` texts.
func _said_since(from: int) -> PackedStringArray:
	return _announced.slice(from)


## The five taps of TAP_SAID on TAP_CELL, each by `tap` (a Callable that
## taps the cell once): the facing, the announcement, the current piece
## and the stock after each, and the action log of the whole cycle.
func _check_cycle(board: Control, tap: Callable, how: String) -> void:
	var session: GameSession = _session_of(board)
	var stock: int = session.stock_remaining(GameTypes.OpType.ADDER)
	_check(stock == 1 and int(board.call("get_armed_operator")) == GameTypes.OpType.ADDER and session.get_operator(TAP_CELL) == null,
		"%s: level 1 starts with its one Kin armed and in stock (%d), %s empty" % [how, stock, TAP_CELL])
	var at: int = _log_size(board)
	for index: int in TAP_SAID.size():
		var from: int = _announced.size()
		tap.call()
		var op: OperatorBase = session.get_operator(TAP_CELL)
		var said: PackedStringArray = _said_since(from)
		var want: Vector2i = TAP_FACING[index]
		var facing_ok: bool = op == null if want == Vector2i.ZERO else (op != null and op.type == GameTypes.OpType.ADDER and op.dir == want)
		_check(facing_ok, "%s, tap %d: %s (%s)" % [how, index + 1, "cleared" if want == Vector2i.ZERO else "facing " + GameTypes.dir_word(want), str(op.dir) if op != null else "empty"])
		_check(said.size() >= 1 and said[0] == TAP_SAID[index], "%s, tap %d: one announcement '%s' (%s)" % [how, index + 1, TAP_SAID[index], said])
		if want != Vector2i.ZERO:
			_check(board.call("get_selected_cell") == TAP_CELL, "%s, tap %d: the piece is the current one" % [how, index + 1])
	_check(session.stock_remaining(GameTypes.OpType.ADDER) == 1, "%s: the stock is back to 1 (%d)" % [how, session.stock_remaining(GameTypes.OpType.ADDER)])
	_check(int(board.call("get_armed_operator")) == GameTypes.OpType.ADDER, "%s: the Kin is still armed after the clear" % how)
	var cell: Array = ActionLog.cell(TAP_CELL)
	_check_added(board, at, [
		["place", {"op": GameTypes.op_type_key(GameTypes.OpType.ADDER), "cell": cell, "dir": 1}],
		["rotate", {"cell": cell, "dir": 2}], ["rotate", {"cell": cell, "dir": 3}], ["rotate", {"cell": cell, "dir": 0}],
		["remove", {"cell": cell, "how": "cycle"}]],
		"%s: the log is place, rotate x3, remove {how: cycle}, and no pick" % how)


## Every tap-cycle pass (also alone with `-- --tap`).
func _test_tap_cycle_passes() -> void:
	await _test_tap_cycle()
	await _test_enter_cycles()
	await _test_r_wraps()
	await _test_place_always_right()
	await _test_tray_gives()
	await _test_cycle_goes_on()
	await _test_from_the_tray()
	await _test_one_act_at_a_time()
	await _test_the_step_gets_its_piece()
	await _test_words_after_an_act()
	await _test_out_of_stock_tap_is_refused_calmly()
	await _test_no_pulse_lines()
	await _test_par_counts_pieces_at_the_pulse()
	await _test_par_beaten()


## PAR (Task 5.1): the chip counts the pieces on the board when a wave is
## sent. On score level 30: place three, clear two by the tap cycle (four
## more taps each), the chip says 1 and so does the session; pulse, plan a
## second piece, pulse, then rewind: the chip and the session agree.
func _test_par_counts_pieces_at_the_pulse() -> void:
	print("")
	print("--- the par chip counts pieces at the pulse ---")
	var level_number: int = 30
	_saves.call("mark_all_tutorials_seen")
	_saves.call("note_attempt", level_number)
	_saves.call("record_result", level_number, 120, 3)
	var previous: Variant = _levels.get("rewind_stamina")
	_levels.set("rewind_stamina", RewindStamina.new())
	var board: Control = _make_board({"level_number": level_number})
	await _frames(3)
	board.call("close_dialog")
	await _frames(1)
	var session: GameSession = _session_of(board)
	var free: Array[Vector2i] = []
	for y: int in session.level.grid_size.y:
		for x: int in session.level.grid_size.x:
			if free.size() < 4 and session.grid.can_place(GameTypes.OpType.ADDER, Vector2i(x, y)) and (x + y) % 2 == 1:
				free.append(Vector2i(x, y))
	_check(free.size() == 4, "level %d: four free cells (%d)" % [level_number, free.size()])
	if free.size() == 4:
		for cell: Vector2i in free.slice(0, 3):
			_click(_cell_center(board, cell))
		_check(int(board.call("par_used")) == 3 and session.pieces_used() == 3, "three placed: the chip says %d" % int(board.call("par_used")))
		for cell: Vector2i in free.slice(0, 2):
			for i: int in 4:
				_click(_cell_center(board, cell))
		_check(session.operators_placed().size() == 1, "two cleared by the tap cycle (%d left)" % session.operators_placed().size())
		_check(int(board.call("par_used")) == 1 and session.pieces_used() == 1, "cleared pieces do not count: the chip says %d" % int(board.call("par_used")))
		_check(board.call("start_pulse"), "wave 1 sent")
		board.call("skip_replay")
		await _frames(1)
		_check(not session.is_finished and session.turn_index == 1, "the try goes on to wave 2")
		if not session.is_finished:
			_click(_cell_center(board, free[3]))
			_check(int(board.call("par_used")) == 2 and session.pieces_used() == 2, "a second piece placed in wave 2: %d" % int(board.call("par_used")))
			_check(board.call("start_pulse"), "wave 2 sent")
			board.call("skip_replay")
			await _frames(1)
			if not session.is_finished:
				_check(board.call("rewind", false), "rewind(false)")
				session = _session_of(board)
				await _frames(1)
				_check(int(board.call("par_used")) == session.pieces_used(), "after the rewind the chip (%d) agrees with the session (%d)" % [int(board.call("par_used")), session.pieces_used()])
				_check(session.pieces_at_pulse == ([1] as Array[int]), "the rebuilt session sent one piece (%s)" % [session.pieces_at_pulse])
	_check_no_errors("in the par check")
	_levels.set("rewind_stamina", previous)
	await _free_board(board)


## PAR: level 33 can be won with one piece a wave where the stored line uses
## two. While a wave is planned the chip names that line's count; once the try
## is won with fewer, no text calls the 2 the best any more, on the board or
## in what the result screen gets.
func _test_par_beaten() -> void:
	print("")
	print("--- a win with fewer pieces than the stored line ---")
	_saves.call("mark_all_tutorials_seen")
	_saves.call("note_attempt", 33)
	_saves.call("record_result", 33, 120, 3)
	var board: Control = _make_board({"level_number": 33})
	await _frames(3)
	board.call("close_dialog")
	await _frames(1)
	var chip: Control = (board.get("_hud") as Control).get("par_chip") as Control
	_check(chip.is_visible_in_tree(), "level 33 shows the piece count")
	var session: GameSession = _session_of(board)
	var cell: Vector2i = Vector2i(3, 1)
	_check(session.place_operator(GameTypes.OpType.SUBTRACTOR, cell, GameTypes.DIR_DOWN), "wave 1: a Tide")
	_check(str(chip.call("shown_text")).ends_with("1 · best 2"), "a wave is planned: '%s'" % chip.call("shown_text"))
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(1)
	session = _session_of(board)
	_check(session.remove_operator(cell) and session.place_operator(GameTypes.OpType.ADDER, cell, GameTypes.DIR_DOWN), "wave 2: a Kin in its place")
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(1)
	_check(session.outcome == GameTypes.OUTCOME_WIN and session.pieces_used() == 1 and session.par_best == 2,
		"won with %d piece, the stored line uses %d" % [session.pieces_used(), session.par_best])
	_check(chip.call("shown_text") == "Used 1", "won: the chip says '%s'" % chip.call("shown_text"))
	_check(chip.accessibility_name == "1 piece used." and chip.tooltip_text == "1 piece used.", "and is heard as '%s'" % chip.accessibility_name)
	var params: Dictionary = board.call("level_complete_params")
	_check(not params.has("par"), "the result screen gets no par line (%s)" % str(params.get("par", {})))
	_check_no_errors("in the beaten par check")
	await _free_board(board)


## THE TAP CYCLE by pointer: five clicks on one empty cell place a Kin
## facing right, turn it down, left and up, and the fifth clears it
## ("Cell cleared."); the stock is 1 again and the Kin stays armed.
func _test_tap_cycle() -> void:
	print("")
	print("--- the tap cycle: five taps on one cell (first world, Part C) ---")
	var board: Control = await _tap_board()
	var center: Vector2 = _cell_center(board, TAP_CELL)
	var click: Callable = func() -> void: _click(center)
	_check_cycle(board, click, "click")
	# A touch tap is the same gesture.
	var touch: Callable = func() -> void:
		_touch(true, center)
		_touch(false, center)
	_check_cycle(board, touch, "touch")
	_check_no_errors("in the tap cycle")
	await _free_board(board)


## THE TAP CYCLE by keyboard: Confirm (Enter) on the cursor cell does what a
## tap does.
func _test_enter_cycles() -> void:
	print("")
	print("--- the tap cycle by Enter ---")
	var board: Control = await _tap_board()
	_grid_cell(board, TAP_CELL).grab_focus()
	await _frames(1)
	_check(root.gui_get_focus_owner() == _grid_cell(board, TAP_CELL), "Enter: the cursor is on %s" % TAP_CELL)
	var enter: Callable = func() -> void: _key(KEY_ENTER)
	_check_cycle(board, enter, "Enter")
	_check_no_errors("in the Enter cycle")
	await _free_board(board)


## Level `n` won once (follow me shows nothing, so every line is the
## edit's own) and its tutorial seen, the grid free.
func _won_board(n: int) -> Control:
	_saves.call("mark_all_tutorials_seen")
	_saves.call("note_attempt", n)
	_saves.call("record_result", n, 120, 3)
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	board.call("close_dialog")
	await _frames(1)
	return board


## THE TRAY GIVES (INPUT): a finger takes a piece from the tray, places it,
## takes the next one, places it. The type stayed in hand, so the second
## press must not put it back. A second press in a row does, but not where
## the level has one type and nothing else could be taken.
func _test_tray_gives() -> void:
	print("")
	print("--- the tray gives: take, place, take, place ---")
	for n: int in [7, 35]:
		var board: Control = await _won_board(n)
		var session: GameSession = _session_of(board)
		var tray: Node = board.get_node("HUD").get("operator_tray")
		var free: Array[Vector2i] = _free_cells(session, 3)
		var kin: int = GameTypes.OpType.ADDER
		_check(free.size() == 3 and session.stock_remaining(kin) >= 2, "level %d: three free cells and two Kin" % n)
		for i: int in 2:
			_press_tile(tray, kin)
			_check(int(board.call("get_armed_operator")) == kin, "level %d: take %d leaves a Kin in hand (%d)" % [n, i + 1, int(board.call("get_armed_operator"))])
			_click(_cell_center(board, free[i]))
			_check(session.get_operator(free[i]) != null, "level %d: take %d, a tap places it" % [n, i + 1])
		if n == 7:
			# None left: the press says so and changes nothing.
			_press_tile(tray, kin)
			_check(_status_label_of(board).text.begins_with("No Kin left."), "level 7: a press on the empty tile says why ('%s')" % _status_label_of(board).text)
			_check(int(board.call("get_armed_operator")) == kin, "level 7: the one type stays in hand")
			_click(_cell_center(board, free[1]))
			for turn: int in 3:
				_click(_cell_center(board, free[1]))
			_check(session.get_operator(free[1]) == null, "level 7: a Kin taken back by the tap cycle")
			for press: int in 3:
				_press_tile(tray, kin)
				_check(int(board.call("get_armed_operator")) == kin, "level 7: press %d in a row keeps the one type in hand" % (press + 1))
		else:
			_press_tile(tray, kin)
			_check(int(board.call("get_armed_operator")) == kin, "level 35: a press after a placement takes the next Kin")
			_press_tile(tray, kin)
			_check(int(board.call("get_armed_operator")) == -1, "level 35: a second press in a row puts it back")
			_press_tile(tray, kin)
			_press_tile(tray, GameTypes.OpType.SUBTRACTOR)
			_check(int(board.call("get_armed_operator")) == GameTypes.OpType.SUBTRACTOR, "level 35: a press on the other tile takes that type")
		_check_no_errors("level %d, the tray gives" % n)
		await _free_board(board)


## THE TAP CYCLE GOES ON (INPUT): right, down, left, up, empty, right. The
## tap after the clear puts the same piece back on the cell, also on a level
## with several types, with nothing or another type in hand; any other act in
## between ends that.
func _test_cycle_goes_on() -> void:
	print("")
	print("--- the tap cycle goes on after the clear ---")
	var board: Control = await _won_board(35)
	var session: GameSession = _session_of(board)
	var tray: Node = board.get_node("HUD").get("operator_tray")
	var free: Array[Vector2i] = _free_cells(session, 3)
	var kin: int = GameTypes.OpType.ADDER
	var tide: int = GameTypes.OpType.SUBTRACTOR
	var at: Vector2 = _cell_center(board, free[0])
	_press_tile(tray, tide)
	_click(at)
	_unarm(board)
	for i: int in 4:
		_click(at)
	_check(session.get_operator(free[0]) == null and int(board.call("get_armed_operator")) == -1, "four taps take the Tide back, nothing in hand")
	var line: String = _status_label_of(board).text
	_check(line.begins_with("Tide taken back. Tap again to place it."), "the line says that one more tap places it ('%s')" % line)
	_check(int((board.call("placement_ghost_now") as Dictionary).get("type", -1)) in [-1, tide], "no ghost of another type on the cell")
	_click(at)
	var op: OperatorBase = session.get_operator(free[0])
	_check(op != null and op.type == tide and op.dir == GameTypes.DIR_RIGHT, "nothing in hand: the next tap puts the Tide back, facing right (%s)" % (str(op.type) if op != null else "empty"))
	_check(int(board.call("get_armed_operator")) == -1, "and takes nothing else in hand")
	# Another type in hand: the cell's own piece comes back, elsewhere the
	# type in hand is placed.
	_press_tile(tray, kin)
	for i: int in 5:
		_click(at)
	op = session.get_operator(free[0])
	_check(op != null and op.type == tide and op.dir == GameTypes.DIR_RIGHT, "a Kin in hand: the tapped cell still gives the Tide back (%s)" % (str(op.type) if op != null else "empty"))
	_check(int(board.call("get_armed_operator")) == kin, "the Kin is still in hand")
	_click(_cell_center(board, free[1]))
	op = session.get_operator(free[1])
	_check(op != null and op.type == kin, "and is what another cell gets")
	# A press on a tile in between is a new choice.
	for i: int in 4:
		_click(at)
	_check(session.get_operator(free[0]) == null, "the Tide is taken back once more")
	_press_tile(tray, kin)
	_click(at)
	op = session.get_operator(free[0])
	_check(op != null and op.type == kin, "a press on the Kin tile, then a tap on the same cell places a Kin")
	_check_no_errors("while the tap cycle goes on")
	await _free_board(board)
	# Follow me: a turn through up is taps on one cell, and the line says so
	# after the clear too (level 48, wave 2: the Echo from up to right).
	_follow_save(48, 0)
	board = await _follow_board(48)
	board.call("close_dialog")
	session = _session_of(board)
	board.call("play_solution_step")
	_check(board.call("start_pulse"), "level 48: wave 1 is sent")
	board.call("skip_replay")
	while float(board.get("_banner_left")) > 0.0:
		board.call("_process", 0.1)
	_follow_start(board)
	_check(board.call("follow_active") and board.call("follow_hold"), "level 48: wave 2's demo plays")
	_follow_tick(board, FollowPlan.MAX_SEC + 0.5)
	_check(board.call("follow_frame_cell") != Vector2i(-1, -1), "level 48: then the frame shows the first step")
	_unarm(board)
	for step: Dictionary in (board.call("follow_steps_now") as Array).duplicate(true):
		if step["kind"] == FollowPlan.KIND_MOVE:
			_check(board.call("move_operator_to", step["from"], step["pos"]), "level 48: %s goes to %s" % [step["from"], step["pos"]])
	var echo_cell: Vector2i = Vector2i(2, 4)
	op = session.get_operator(echo_cell)
	_check(op != null and op.type == GameTypes.OpType.MULTIPLIER and op.dir == GameTypes.DIR_UP, "level 48: the Echo stands on its new cell, facing up")
	_click(_cell_center(board, echo_cell))
	line = _status_label_of(board).text
	_check(session.get_operator(echo_cell) == null and line.contains("framed cell to place") and not line.contains(", then"),
		"level 48: after the clear the line asks for one tap on the cell, not for the tray ('%s')" % line)
	_click(_cell_center(board, echo_cell))
	op = session.get_operator(echo_cell)
	_check(op != null and op.type == GameTypes.OpType.MULTIPLIER and op.dir == GameTypes.DIR_RIGHT, "level 48: and that tap does it")
	_check_no_errors("in follow me's turn through up")
	await _free_board(board)


## FROM THE TRAY (INPUT): a press on a tile that slides onto the board takes
## a piece along and drops it on the cell under the finger.
func _test_from_the_tray() -> void:
	print("")
	print("--- a piece slides from the tray onto the board ---")
	var board: Control = await _won_board(35)
	var session: GameSession = _session_of(board)
	var tray: Control = board.get_node("HUD").get("operator_tray") as Control
	var kin: int = GameTypes.OpType.ADDER
	var tile: Control = tray.get_node("AdderButton") as Control
	var from: Vector2 = tile.get_global_rect().get_center()
	var free: Array[Vector2i] = _free_cells(session, 3)
	var before: String = _status_label_of(board).text
	# On a cell: it stands there, facing right, one of the type is in hand.
	var at: int = _log_size(board)
	_slide(from, _cell_center(board, free[0]), func() -> void:
		_check(int(board.call("tray_drag_type")) == kin, "under way: a Kin is under the finger (%d)" % int(board.call("tray_drag_type")))
		_check(_status_label_of(board).text == "Drop it on an empty cell.", "under way: the line says where to ('%s')" % _status_label_of(board).text)
		_check(board.call("layout_flip_blocked"), "under way: a flip of the phone waits"))
	var op: OperatorBase = session.get_operator(free[0])
	_check(op != null and op.type == kin and op.dir == GameTypes.DIR_RIGHT, "dropped on a cell: a Kin facing right")
	_check(int(board.call("tray_drag_type")) == -1 and int(board.call("get_armed_operator")) == kin, "nothing is under the finger any more, the Kin's type is in hand")
	_check_added(board, at, [["select", {"op": GameTypes.op_type_key(kin)}], ["place", {"op": GameTypes.op_type_key(kin), "cell": ActionLog.cell(free[0]), "dir": 1}]], "the log has a select and a place, nothing new")
	# Off the board: it goes back.
	var count: int = session.operators_placed().size()
	_slide(from, Vector2(3.0, 3.0))
	_check(session.operators_placed().size() == count and int(board.call("tray_drag_type")) == -1, "dropped off the board: nothing placed")
	_check(_status_label_of(board).text != "Drop it on an empty cell.", "and the line goes on ('%s')" % _status_label_of(board).text)
	# On an Observer: refused, and it is not the Observer's tap.
	var observer: Vector2i = session.grid.collectors[0].pos
	_slide(from, _cell_center(board, observer))
	_check(not board.call("is_replaying") and session.turn_index == 0, "dropped on an Observer: no pulse")
	_check(_status_label_of(board).text.begins_with("An Observer stands here."), "and the line says why ('%s')" % _status_label_of(board).text)
	# A press that hardly moves is a press.
	board.call("arm_operator", -1)
	_slide(from, from + Vector2(4.0, 3.0))
	_check(int(board.call("get_armed_operator")) == kin and session.operators_placed().size() == count, "a press that hardly moves takes the type in hand")
	# None left: the first move says so, once, and nothing is dragged.
	for i: int in session.stock_remaining(kin):
		board.call("place_operator_at", free[1 + i], kin)
	at = _log_size(board)
	count = session.operators_placed().size()
	_slide(from, _cell_center(board, _free_cells(session, 1)[0]), func() -> void:
		_check(int(board.call("tray_drag_type")) == -1, "none left: nothing under the finger"))
	_check(session.stock_remaining(kin) == 0 and session.operators_placed().size() == count and _status_label_of(board).text.begins_with("No Kin left."), "none left: the line says so ('%s')" % _status_label_of(board).text)
	_check(_log_size(board) == at + 1, "none left: said once (%d log events)" % (_log_size(board) - at))
	# The clock sends the wave while a piece is on its way: it goes back.
	var tide: Control = tray.get_node("SubtractorButton") as Control
	_slide(tide.get_global_rect().get_center(), _cell_center(board, _free_cells(session, 1)[0]), func() -> void:
		_check(int(board.call("tray_drag_type")) == GameTypes.OpType.SUBTRACTOR, "a Tide is on its way")
		board.call("start_pulse"))
	_check(int(board.call("tray_drag_type")) == -1 and session.operators_placed().size() == count, "the pulse came first: the Tide is not placed")
	board.call("skip_replay")
	_check(before != "", "the board had a line to begin with")
	_check_no_errors("while pieces slide from the tray")
	await _free_board(board)


## ONE FINGER, ONE ACT (review 2026-12-22): a second finger does nothing
## while the first slides a piece from the tray; follow me's demo waits for
## the drop; a finger that rolls a few pixels over the cell's edge still
## tapped the cell; a press on the tile in hand puts the piece back only as
## the second press in a row.
func _test_one_act_at_a_time() -> void:
	print("")
	print("--- one finger, one act ---")
	var board: Control = await _won_board(35)
	var session: GameSession = _session_of(board)
	var tray: Control = board.get_node("HUD").get("operator_tray") as Control
	var kin: int = GameTypes.OpType.ADDER
	var tide: int = GameTypes.OpType.SUBTRACTOR
	var free: Array[Vector2i] = _free_cells(session, 4)
	# The second press in a row, and no other: a turn or a refusal between.
	_press_tile(tray, kin)
	_click(_cell_center(board, free[0]))
	_press_tile(tray, tide)
	_click(_cell_center(board, free[0]))
	_press_tile(tray, tide)
	_check(int(board.call("get_armed_operator")) == tide, "a Tide taken, a Kin turned, the Tide tile again: still in hand (%d)" % int(board.call("get_armed_operator")))
	_press_tile(tray, tide)
	_check(int(board.call("get_armed_operator")) == -1, "and the second press in a row puts it back")
	_press_tile(tray, tide)
	_click(_cell_center(board, session.grid.sources[0].pos))
	_check(_status_label_of(board).text.begins_with("An Emitter stands here."), "a Tide on an Emitter is refused ('%s')" % _status_label_of(board).text)
	_press_tile(tray, tide)
	_check(int(board.call("get_armed_operator")) == tide, "the Tide tile after the refusal: in hand")
	# A second finger while a Tide slides from the tray.
	var tile: Control = tray.get_node("SubtractorButton") as Control
	var dir: Vector2i = session.get_operator(free[0]).dir
	var count: int = session.operators_placed().size()
	_slide(tile.get_global_rect().get_center(), _cell_center(board, free[1]), func() -> void:
		for cell: Vector2i in [free[0], free[2], session.grid.collectors[0].pos]:
			_touch(true, _cell_center(board, cell), 1)
			_touch(false, _cell_center(board, cell), 1)
		_check(not board.call("is_replaying"), "a second finger on the Observer sends nothing")
		_check(session.get_operator(free[0]).dir == dir, "on a piece it turns nothing")
		_check(session.operators_placed().size() == count, "on an empty cell it places nothing"))
	var op: OperatorBase = session.get_operator(free[1])
	_check(op != null and op.type == tide, "and the first finger's drop lands")
	# A finger that rolls over the edge.
	_check(session.stock_remaining(kin) > 0, "a Kin is left")
	_press_tile(tray, kin)
	if int(board.call("get_armed_operator")) != kin:
		_press_tile(tray, kin)
	var rect: Rect2 = board.call("get_cell_rect", free[3])
	var edge: Vector2 = Vector2(rect.end.x - 2.0, rect.get_center().y)
	_mouse(MOUSE_BUTTON_LEFT, true, edge)
	_mouse(MOUSE_BUTTON_LEFT, false, edge + Vector2(4.0, 0.0))
	op = session.get_operator(free[3])
	_check(op != null and op.type == kin, "pressed 2 px inside the edge, let go 4 px on: the pressed cell gets the Kin")
	_check_no_errors("with one act at a time")
	await _free_board(board)
	# Follow me: the demo waits for the drop (level 1's first visit).
	_follow_save(1, 0)
	board = await _follow_board(1)
	board.call("close_dialog")
	session = _session_of(board)
	tray = board.get_node("HUD").get("operator_tray") as Control
	tile = tray.get_node("AdderButton") as Control
	_slide(tile.get_global_rect().get_center(), Vector2(3.0, 3.0), func() -> void:
		_follow_tick(board, 1.5)
		_check(int(board.call("tray_drag_type")) == kin and not board.call("follow_hold"), "level 1: no demo starts under the finger that slides a Kin"))
	_follow_start(board)
	_check(board.call("follow_hold"), "level 1: it starts after the drop")
	_check_no_errors("while the demo waits for a slide")
	await _free_board(board)


## IT GOES ON, the exception (review 2026-12-22): where the hint or follow
## me asks for the piece in hand on the framed cell, the tap after the clear
## places that one, not the piece just taken away (before, doing what the
## line said went round for ever).
func _test_the_step_gets_its_piece() -> void:
	print("")
	print("--- the framed cell gets the piece the line names ---")
	# Waves whose first step is a swap: the hint moves an idle piece before it
	# asks for a new one, so on other boards a move comes first.
	for case: Array in [[35, 1], [59, 1], [59, 2], [59, 4]]:
		var n: int = case[0]
		var board: Control = await _won_board(n)
		for wave: int in int(case[1]):
			board.call("play_solution_step")
			board.call("start_pulse")
			board.call("skip_replay")
		await _frames(1)
		var session: GameSession = _session_of(board)
		var where: String = "level %d wave %d" % [n, int(case[1]) + 1]
		for press: int in 2:
			board.call("show_hint")
		var top: Dictionary = (board.get("_hint_plan") as Dictionary).get("top", {})
		var cell: Vector2i = board.call("follow_frame_cell")
		var old: OperatorBase = session.get_operator(cell) if cell != NO_CELL else null
		var want: int = int(top.get("type", -1))
		var swap: bool = old != null and want >= 0 and old.type != want
		_check(swap, "%s: the hint asks for another piece on the framed cell (%s)" % [where, top])
		if not swap:
			await _free_board(board)
			continue
		var tray: Node = board.get_node("HUD").get("operator_tray")
		if int(board.call("get_armed_operator")) != want:
			_press_tile(tray, want)
		var at: Vector2 = _cell_center(board, cell)
		var taps: int = 0
		while session.get_operator(cell) != null and taps < 4:
			_click(at)
			taps += 1
		_check(session.get_operator(cell) == null, "%s: %d taps clear it" % [where, taps])
		_check(int(board.call("placing_type_at", cell)) == want, "%s: the next tap will place the piece in hand" % where)
		_click(at)
		var op: OperatorBase = session.get_operator(cell)
		_check(op != null and op.type == want, "%s: and it does (%s)" % [where, GameTypes.op_name(op.type) if op != null else "empty"])
		_check_no_errors(where)
		await _free_board(board)


## What the line says right after an act (review 2026-12-22): a look at an
## Emitter or a Barrier when nothing is left to place, a second Kin from the
## tray, a hold after a clear by taps, a quick drag out of a hold under a
## hint, and the phone's Back on the tutorial.
func _test_words_after_an_act() -> void:
	print("")
	print("--- the line answers the act just made ---")
	var board: Control = await _tap_board()
	var session: GameSession = _session_of(board)
	_click(_cell_center(board, TAP_CELL))
	_check(session.stock_remaining(GameTypes.OpType.ADDER) == 0, "level 1: the one Kin stands")
	_click(_cell_center(board, session.grid.sources[0].pos))
	_check(_status_label_of(board).text == "The Emitter sends 2 Amplitude particles.", "a tap on the Emitter says what it is ('%s')" % _status_label_of(board).text)
	await _free_board(board)
	board = await _won_board(35)
	session = _session_of(board)
	var tray: Node = board.get_node("HUD").get("operator_tray")
	var kin: int = GameTypes.OpType.ADDER
	var free: Array[Vector2i] = _free_cells(session, 3)
	_press_tile(tray, kin)
	_click(_cell_center(board, free[0]))
	_press_tile(tray, kin)
	_check(_status_label_of(board).text.begins_with("Tap an empty cell to place "), "the next Kin from the tray: where it goes ('%s')" % _status_label_of(board).text)
	_click(_cell_center(board, free[1]))
	_unarm(board)
	for i: int in 4:
		_click(_cell_center(board, free[0]))
	_check(session.get_operator(free[0]) == null, "one Kin cleared by taps")
	board.call("_long_press", free[1])
	var line: String = _status_label_of(board).text
	_check(session.get_operator(free[1]) == null and line.begins_with("Kin taken back.") and not line.contains("Tap again"), "another removed by a hold: no word of one more tap ('%s')" % line)
	# A quick drag out of a hold, under a hint.
	board.call("place_operator_at", free[0], kin)
	board.call("show_hint")
	var hint_line: String = _status_label_of(board).text
	var at: Vector2 = _cell_center(board, free[0])
	_mouse(MOUSE_BUTTON_LEFT, true, at)
	board.call("_process", 0.2)
	_check(_status_label_of(board).text == "Keep holding to take it back.", "a hold under a hint says what it does ('%s')" % _status_label_of(board).text)
	_mouse_move(at + Vector2(30.0, 0.0), true)
	_check(_status_label_of(board).text == hint_line, "a drag right out of it gives the hint its line back ('%s')" % _status_label_of(board).text)
	_mouse(MOUSE_BUTTON_LEFT, false, at)
	_check_no_errors("while the line answers")
	await _free_board(board)
	# The phone's Back closes the tutorial as its Skip does: the cue shows.
	_saves.call("reset_progress")
	board = _make_board({"level_number": 14})
	await _frames(3)
	_check((board.get_node("HUD").get_parent().get("_tutorial") as Control).visible, "level 14's first visit opens its tutorial")
	_check(board.call("handle_back"), "Back is taken")
	await _frames(1)
	_check(_status_label_of(board).text.begins_with("New: each wave has a clock."), "and the level's own line shows ('%s')" % _status_label_of(board).text)
	_check_no_errors("after Back on the tutorial")
	await _free_board(board)


## The left button goes down at `from`, moves to `to` in steps and is let go
## there; `midway` is called once before it is let go.
func _slide(from: Vector2, to: Vector2, midway: Callable = Callable()) -> void:
	_mouse(MOUSE_BUTTON_LEFT, true, from)
	for i: int in 6:
		_mouse_move(from.lerp(to, float(i + 1) / 6.0), true)
	if midway.is_valid():
		midway.call()
	_mouse(MOUSE_BUTTON_LEFT, false, to)


## R and the Turn button wrap from up to right and never clear (only the tap
## and Confirm take a piece away after up).
func _test_r_wraps() -> void:
	print("")
	print("--- R and Turn wrap from up, never clear ---")
	var board: Control = await _tap_board()
	var session: GameSession = _session_of(board)
	var center: Vector2 = _cell_center(board, TAP_CELL)
	for i: int in 4:
		_click(center)
	var op: OperatorBase = session.get_operator(TAP_CELL)
	_check(op != null and op.dir == GameTypes.DIR_UP, "R: the Kin faces up after four taps (%s)" % (str(op.dir) if op != null else "empty"))
	_grid_cell(board, TAP_CELL).grab_focus()
	var removed: int = _removed
	_key(KEY_R)
	op = session.get_operator(TAP_CELL)
	_check(op != null and op.dir == GameTypes.DIR_RIGHT and _removed == removed, "R on a Kin facing up turns it right and does not clear it (%s)" % (str(op.dir) if op != null else "empty"))
	for i: int in 3:
		_click(center)
	op = session.get_operator(TAP_CELL)
	_check(op != null and op.dir == GameTypes.DIR_UP, "Turn: the Kin faces up again after three taps")
	board.call("_rotate_target")
	op = session.get_operator(TAP_CELL)
	_check(op != null and op.dir == GameTypes.DIR_RIGHT and _removed == removed, "the Turn button on a Kin facing up turns it right and does not clear it")
	_check(session.stock_remaining(GameTypes.OpType.ADDER) == 0, "R and Turn gave nothing back to the stock")
	_check_no_errors("while R and Turn wrap")
	await _free_board(board)


## A placement always faces right: after a Kin was turned down (and R was
## pressed with the Kin armed and nothing to turn), the next Kin faces right.
func _test_place_always_right() -> void:
	print("")
	print("--- a new placement always faces right ---")
	var board: Control = await _tap_board()
	var session: GameSession = _session_of(board)
	var center: Vector2 = _cell_center(board, TAP_CELL)
	_check(board.call("place_facing") == GameTypes.DIR_RIGHT, "place_facing() is right")
	_click(center)
	_click(center)
	var op: OperatorBase = session.get_operator(TAP_CELL)
	_check(op != null and op.dir == GameTypes.DIR_DOWN, "the first Kin was turned down")
	_grid_cell(board, TAP_CELL).grab_focus()
	_key(KEY_X)
	_check(session.get_operator(TAP_CELL) == null and session.stock_remaining(GameTypes.OpType.ADDER) == 1, "X took it back")
	_check(board.call("place_facing") == GameTypes.DIR_RIGHT, "place_facing() is still right after a turn (%s)" % board.call("place_facing"))
	# R with the Kin armed and nothing under the cursor turns no placement.
	_key(KEY_R)
	_check(board.call("place_facing") == GameTypes.DIR_RIGHT, "R with the Kin armed and an empty cursor cell turns no placement")
	var other: Vector2 = _cell_center(board, TAP_OTHER)
	_click(other)
	op = session.get_operator(TAP_OTHER)
	_check(op != null and op.dir == GameTypes.DIR_RIGHT, "the next Kin faces right (%s)" % (str(op.dir) if op != null else "empty"))
	_check_no_errors("while placing facing right")
	await _free_board(board)


## RUNNING OUT on a touch phone's gesture: with the stock used up the Kin
## stays armed and no placement ghost is drawn (no red); the placement of
## the last Kin says how to turn it and how to send the wave (phone audit G1;
## the clear is said where it is needed, by the refusal and by the turn to
## up); a tap on an empty cell raises the red refused edge there and says
## "No Kin left. Tap a placed Kin until it is gone." (spoken with the remove
## key), and the log has refuse {place, no_stock}.
## Clearing a Kin by the cycle lets the next tap place.
func _test_out_of_stock_tap_is_refused_calmly() -> void:
	print("")
	print("--- out of stock: a tap is refused calmly ---")
	var board: Control = await _tap_board()
	var session: GameSession = _session_of(board)
	var hud: Node = board.get_node("HUD")
	_grid_cell(board, TAP_OTHER).grab_focus()
	await _frames(1)
	var ghost: Dictionary = board.call("placement_ghost_now")
	_check(ghost.get("cell", NO_CELL) == TAP_OTHER, "with a Kin in stock the ghost stands on the cursor cell (%s)" % ghost)
	var center: Vector2 = _cell_center(board, TAP_CELL)
	_touch(true, center)
	_touch(false, center)
	_check(session.get_operator(TAP_CELL) != null and session.stock_remaining(GameTypes.OpType.ADDER) == 0, "a touch tap placed the one Kin")
	var placed_line: String = str(hud.call("status_text"))
	_check(placed_line == "Kin placed. Tap it or press R to turn. The Observer gets 0 of 2 so far.",
		"the last Kin's placement line says turn and what the board gives ('%s')" % placed_line)
	_check(int(board.call("get_armed_operator")) == GameTypes.OpType.ADDER, "the Kin stays armed with none left")
	_grid_cell(board, TAP_OTHER).grab_focus()
	await _frames(1)
	_check((board.call("placement_ghost_now") as Dictionary).is_empty(), "with none left no ghost is drawn on the cursor cell (%s)" % board.call("placement_ghost_now"))
	var other: Vector2 = _cell_center(board, TAP_OTHER)
	var rejected: int = _rejected
	var from: int = _announced.size()
	var at: int = _log_size(board)
	_touch(true, other)
	_touch(false, other)
	_check(session.get_operator(TAP_OTHER) == null and _rejected == rejected + 1, "the tap on an empty cell is refused (placement_rejected)")
	_check(str(hud.call("status_text")) == "No Kin left. Tap a placed Kin until it is gone.", "the status says how to go on ('%s')" % hud.call("status_text"))
	var said: PackedStringArray = _said_since(from)
	var remove_key: String = KeyBindings.active().label_for(KeyBindings.REMOVE)
	_check(said.size() == 1 and said[0].begins_with("No Kin left. Tap a placed Kin until it is gone.") and said[0].contains(remove_key),
		"it is said once, with the remove key (%s)" % [said])
	_check_added(board, at, [["refuse", {"what": "place", "why": "no_stock", "cell": ActionLog.cell(TAP_OTHER), "via": "touch"}]], "the log: refuse {place, no_stock}")
	_check((board.call("placement_ghost_now") as Dictionary).is_empty(), "still no ghost after the refusal")
	# One frame of the cell's own clock, not the wall clock (final review BT-4).
	var refused_cell: Control = _grid_cell(board, TAP_OTHER)
	refused_cell.call("_process", 1.0 / 60.0)
	_check(float(refused_cell.call("refused_level")) > 0.0, "the refused cell raises the red refused edge (%.2f)" % float(refused_cell.call("refused_level")))
	# Take one back by the cycle (down, left, up, cleared), then place.
	for i: int in 4:
		_touch(true, center)
		_touch(false, center)
	_check(session.get_operator(TAP_CELL) == null and session.stock_remaining(GameTypes.OpType.ADDER) == 1, "four taps on the Kin cleared it")
	_touch(true, other)
	_touch(false, other)
	var op: OperatorBase = session.get_operator(TAP_OTHER)
	_check(op != null and op.dir == GameTypes.DIR_RIGHT, "after the clear the next tap places a Kin facing right")
	_check_no_errors("while out of stock")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Follow me (spec 15.30 as amended 2026-12-11)
# ----------------------------------------------------------------------------

## One frame of the follow-me pass.
const FOLLOW_DT: float = 1.0 / 60.0
## The parts of the pass, for `-- --follow PART PART ...` (they need nothing
## from each other).
const FOLLOW_PARTS: PackedStringArray = ["demo", "visit", "stretch", "swap", "keys", "ready"]


## The follow-me pass: every part, or those named after `--follow`.
func _test_follow() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var asked: PackedStringArray = PackedStringArray()
	for index: int in range(args.find("--follow") + 1, args.size()):
		if args.has("--follow") and FOLLOW_PARTS.has(args[index]):
			asked.append(args[index])
	for part: String in FOLLOW_PARTS:
		if not asked.is_empty() and not asked.has(part):
			continue
		match part:
			"demo":
				await _test_follow_me()
			"visit":
				await _test_follow_first_visit()
			"stretch":
				await _test_follow_first_stretch()
			"swap":
				await _test_follow_swap()
			"keys":
				await _test_follow_keys()
				await _test_walked_piece()
				await _test_walk_ends()
			"ready":
				await _test_follow_ends_ready()
	_follow_done = true


## A board on level `n` whose frame loop is stopped before its first frame,
## so the follow-me demo moves only when the pass calls _process(delta).
func _follow_board(n: int, resume: Dictionary = {}) -> Control:
	var params: Dictionary = {"level_number": n}
	if not resume.is_empty():
		params["resume"] = resume
	var board: Control = _make_board(params)
	board.set_process(false)
	await _frames(3)
	return board


## Moves the board's own frame loop on by `seconds`, `step` at a time.
## The name of the control that has the focus now ("none" for none).
func _focus_name(board: Control) -> String:
	var owner_now: Control = board.get_viewport().gui_get_focus_owner()
	return String(owner_now.name) if owner_now != null else "none"


func _follow_tick(board: Control, seconds: float, step: float = 0.05) -> void:
	var left: float = seconds
	while left > 0.0001:
		board.call("_process", minf(step, left))
		left -= step


## The frames in which a due demo starts: the quiet time after the game's
## last announcement (GameBoard.FOLLOW_QUIET_SEC), then one frame more.
func _follow_start(board: Control) -> void:
	_follow_tick(board, GameBoardScript.FOLLOW_QUIET_SEC, FOLLOW_DT)
	board.call("_process", FOLLOW_DT)


## The cells of the board whose description carries a follow-me note.
func _follow_noted(board: Control) -> Array[Vector2i]:
	var noted: Array[Vector2i] = []
	var size: Vector2i = _session_of(board).grid.size
	for y: int in size.y:
		for x: int in size.x:
			if _follow_cell_text(board, Vector2i(x, y)).contains("Follow me"):
				noted.append(Vector2i(x, y))
	return noted


## The "Follow me." announcements since `_announced` held `from` texts.
func _follow_said(from: int) -> PackedStringArray:
	var said: PackedStringArray = PackedStringArray()
	for index: int in range(from, _announced.size()):
		if _announced[index].begins_with("Follow me."):
			said.append(_announced[index])
	return said


## A scratch save with no star and `fails` finished tries at level `n` that
## were not won. Every tutorial counts as seen unless `seen` is false (spec
## 15.40: an unseen level opens its tutorial on the visit, which is not what
## most of this pass is about; with two fails the after-fails opening comes
## either way).
func _follow_save(n: int, fails: int, seen: bool = true) -> void:
	_saves.call("reset_progress")
	if seen:
		_saves.call("mark_all_tutorials_seen")
	for i: int in fails:
		# A try not won is a finished try too (the board counts both).
		_saves.call("note_attempt", n)
		_saves.call("note_fail", n)


## The accessible description of the grid cell `pos`.
func _follow_cell_text(board: Control, pos: Vector2i) -> String:
	return _grid_cell(board, pos).accessibility_description


## Follow me: the demo on levels 1-28 after a try that was not won, here on
## the teaching levels 1, 14, 19 and 24 (levels 1-4 before spec 15.40). The
## header's "Follow me" paragraph lists the passes.
func _test_follow_me() -> void:
	print("")
	print("--- follow me: the board plays the moves on levels 1-28 (spec 15.30, 15.40) ---")
	var stamina_before: Variant = _levels.get("rewind_stamina")
	_levels.set("rewind_stamina", RewindStamina.new())
	# THE TAP CYCLE (2026-12-17): every place faces right, so the steps keep
	# the file's order: [2,0] first (turned down), then [2,2] (right).
	var first: Vector2i = Vector2i(2, 0)
	var second: Vector2i = Vector2i(2, 2)
	var wave_1_line: String = "Follow me. Place the Kin on row 1, column 3, facing down. Place the Kin on row 3, column 3, facing right."

	# Level 14 is the countdown step (first world Part A): until its first
	# placement its wave 1 clock is held by the guide hold, which WavePacer
	# asks before the demo's, so wave 1 reports HOLD_GUIDE while
	# follow_hold() is true (wave 2 reports HOLD_FOLLOW; test_wave_timing_smoke
	# checks HOLD_FOLLOW alone on level 16).

	# 1. A level with a finished try that was won is past its first visit
	# and has a star: no demo (the first visit itself is the first-visit
	# pass, _test_follow_first_visit()).
	_follow_save(14, 0)
	_saves.call("note_attempt", 14)
	_saves.call("record_result", 14, 100, 1)
	var from: int = _announced.size()
	var board: Control = await _follow_board(14)
	_follow_tick(board, 0.5)
	_check(not board.call("follow_active") and not board.call("follow_hold") and (board.call("follow_marks_now") as Array).is_empty(),
		"level 14, won once: no demo, no hold, no marks")
	_check(_follow_said(from).is_empty() and not _follow_cell_text(board, first).contains("Follow me"),
		"level 14, won once: nothing is said and no cell carries a note")
	_check(not bool(board.get_node("HUD").call("pulse_ready")), "level 14, won once: Pulse is not lifted")
	await _free_board(board)

	# 2. One try that was not won: the demo plays wave 1's moves.
	_follow_save(14, 1)
	from = _announced.size()
	board = await _follow_board(14)
	var session: GameSession = _session_of(board)
	var level: LevelData = board.get("level")
	var pacer: WavePacer = board.get_node("WavePacer") as WavePacer
	var hud: Control = board.get_node("HUD")
	var status: Label = _status_label_of(board)
	_check(board.call("follow_active") and not board.call("follow_hold") and (board.call("follow_marks_now") as Array).is_empty() and _follow_said(from).is_empty(),
		"one fail: the demo is on and waits for the board's first frame (no hold, no marks, nothing said yet)")
	_check(board.call("is_cue_shown") and status.text == level.cue, "one fail: the cue is on the status line ('%s')" % status.text)
	_check(board.get("_cursor") == first, "one fail: the cursor starts on the first step's cell (%s)" % board.get("_cursor"))
	# The level's entry line and its cue are heard first: the web's live
	# region has no queue, so the demo waits until the game has been quiet.
	# (The pacer's first frame adds the countdown's line after them.)
	var cue_spoken: String = board.call("cue_text", false)
	var said_at_start: PackedStringArray = _announced.slice(from)
	var last_at_start: String = _last_announcement
	_check(not cue_spoken.is_empty() and said_at_start.has(cue_spoken) and said_at_start.size() >= 2 and said_at_start[0].begins_with("Level 14"),
		"one fail: the entry line and the cue were announced (%s)" % [said_at_start])
	board.call("_process", FOLLOW_DT)
	_check(not board.call("follow_hold") and _follow_said(from).is_empty() and _last_announcement == last_at_start and (board.call("follow_marks_now") as Array).is_empty(),
		"one fail: the first frame starts nothing, the last thing said stays ('%s')" % _last_announcement)
	_follow_tick(board, GameBoardScript.FOLLOW_QUIET_SEC * 0.5, FOLLOW_DT)
	_check(not board.call("follow_hold") and _follow_said(from).is_empty() and pacer.hold_reason() != WavePacer.HOLD_FOLLOW,
		"one fail: nor does half the quiet time (%.2f s)" % (GameBoardScript.FOLLOW_QUIET_SEC * 0.5))
	_follow_tick(board, GameBoardScript.FOLLOW_QUIET_SEC * 0.5, FOLLOW_DT)
	board.call("_process", FOLLOW_DT)
	var steps: Array = board.call("follow_steps_now")
	_check(board.call("follow_hold") and pacer.hold_reason() == WavePacer.HOLD_GUIDE,
		"one fail: after the quiet time the animation starts and the clock is held (the countdown step's guide hold first, '%s')" % pacer.hold_reason())
	_check(steps.size() == 2 and steps[0]["kind"] == FollowPlan.KIND_PLACE and steps[0]["pos"] == first and int(steps[0]["taps"]) == 1
		and steps[1]["kind"] == FollowPlan.KIND_PLACE and steps[1]["pos"] == second and int(steps[1]["taps"]) == 0,
		"one fail: two placements in the file's order (%s)" % [steps])
	var marks: Array = board.call("follow_marks_now")
	_check(marks.size() == 2, "one fail: two marks (%d)" % marks.size())
	var said: PackedStringArray = _follow_said(from)
	_check(said.size() == 1 and said[0] == wave_1_line, "one fail: one announcement names both steps (%s)" % [said])
	_check(board.call("is_cue_shown") and status.text == level.cue, "one fail: the cue is still on the status line ('%s')" % status.text)
	_check(_follow_cell_text(board, first).ends_with("Follow me: place the Kin here, facing down.")
		and _follow_cell_text(board, second).ends_with("Follow me: place the Kin here, facing right."),
		"one fail: the two cells carry their notes ('%s' / '%s')" % [_follow_cell_text(board, first), _follow_cell_text(board, second)])
	var seconds: float = FollowPlan.duration(steps)
	_follow_tick(board, seconds * 0.5)
	var pose: Dictionary = board.call("follow_pose")
	_check(board.call("follow_hold") and not pose.is_empty() and pose.get("done") == false and pacer.hold_reason() == WavePacer.HOLD_GUIDE,
		"one fail: half way through (%.2f s) it still plays and holds" % (seconds * 0.5))
	# The overlay draws the played picture with no engine error.
	var overlay: Control = _layer(board, "Overlay") as Control
	var draws: Array[int] = [0]
	var count_draw: Callable = func() -> void: draws[0] += 1
	overlay.draw.connect(count_draw)
	overlay.queue_redraw()
	await _frames(2)
	_check(draws[0] > 0 and board.call("follow_form") == LookLevel.GHOST_GLASS, "one fail: the played picture is drawn, as glass (%d draws)" % draws[0])
	_check_no_errors("drawing the follow-me animation")
	_follow_tick(board, seconds * 0.5 + 0.1)
	_check(not board.call("follow_hold") and pacer.hold_reason() != WavePacer.HOLD_FOLLOW and (board.call("follow_pose") as Dictionary).is_empty(),
		"one fail: after its %.2f s the animation is over and the clock is released ('%s')" % [seconds, pacer.hold_reason()])
	_check((board.call("follow_marks_now") as Array).size() == 2, "one fail: the two still marks stay")
	# THE CUE FIRST: once the demo has played, the guide line takes the
	# cue's place (the cue was announced when it was written).
	_check(not board.call("is_cue_shown") and status.text == "Follow me: tap the framed cell to place \u2066Kin\u00a0[+]\u2069." and board.get("_cursor") == first,
		"one fail: after the demo the guide line replaces the cue, on the framed first cell ('%s', %s)" % [status.text, board.get("_cursor")])
	draws[0] = 0
	overlay.queue_redraw()
	await _frames(2)
	_check(draws[0] > 0, "one fail: the still marks are drawn (%d draws)" % draws[0])
	_check_no_errors("drawing the still follow-me marks")
	_check(_follow_said(from).size() == 1, "one fail: still one announcement (%d)" % _follow_said(from).size())
	_check(int(session.hints_used) == 0 and not board.call("is_hint_visible"), "one fail: the demo is no hint (%d used)" % int(session.hints_used))
	_check(_kinds(_log_events(board)) == ["plan"] and not _log_of(board).has_player_action(),
		"one fail: the demo adds nothing to the action log (%s)" % [_kinds(_log_events(board))])

	# 3. The player repeats the moves by THE TAP CYCLE: the ready line.
	var log_from: int = _log_size(board)
	_check(board.call("place_operator_at", first), "repeat: the first Kin is placed (facing right)")
	marks = board.call("follow_marks_now")
	_check(marks.size() == 2 and not board.call("follow_ready") and not _says_ready(board) and not board.call("is_cue_shown"),
		"repeat: it is still to turn and the other cell to fill, not ready yet (%s, '%s')" % [marks, status.text])
	_check(_follow_cell_text(board, first).ends_with("Follow me: turn it to face down."), "repeat: its cell says so ('%s')" % _follow_cell_text(board, first))
	# THE GUIDE LINE: the status line writes the next step, short; screen
	# readers hear it whole, with the cell named.
	var rotate_label: String = KeyBindings.active().label_for(KeyBindings.ROTATE)
	_check(status.text == "Follow me: tap the framed \u2066Kin\u00a0[+]\u2069 or press %s until it faces down." % rotate_label
		and status.accessibility_name == "Follow me. Turn the Kin on row 1, column 3 to face down. Tap it or press %s to turn." % rotate_label,
		"repeat: the guide line says the turn, with its key ('%s' / '%s')" % [status.text, status.accessibility_name])
	board.call("_process", FOLLOW_DT)
	_check(board.call("follow_frame_cell") == first, "repeat: the frame stays on the cell to turn (%s)" % [board.call("follow_frame_cell")])
	board.call("_activate_cell", first)
	var turned: OperatorBase = _session_of(board).get_operator(first)
	_check(turned != null and turned.dir == GameTypes.DIR_DOWN, "repeat: one tap turns it down")
	marks = board.call("follow_marks_now")
	_check(marks.size() == 1 and marks[0]["state"] == FollowPlan.STATE_EMPTY and marks[0]["pos"] == second and not board.call("follow_ready"),
		"repeat: one mark left (%s)" % [marks])
	_check(status.text == "Follow me: tap the framed cell to place \u2066Kin\u00a0[+]\u2069." and status.accessibility_name == "Follow me. Place the Kin on row 3, column 3, facing right.",
		"repeat: the guide line names the next step ('%s' / '%s')" % [status.text, status.accessibility_name])
	board.call("_process", FOLLOW_DT)
	# THE NOW FRAME: the frame goes to the next step's cell; the keyboard
	# cursor stays the player's.
	_check(board.call("follow_frame_cell") == second and (board.call("follow_frame") as Dictionary)["cell"] == second,
		"repeat: the frame moves to the next step's cell (%s)" % [board.call("follow_frame_cell")])
	_follow_tick(board, FollowMarks.FRAME_GLIDE_SEC + 0.05, FOLLOW_DT)
	_check((board.call("follow_frame") as Dictionary)["at"] == Vector2(second), "repeat: and has glided there (%s)" % [(board.call("follow_frame") as Dictionary)["at"]])
	_check(not bool(hud.call("pulse_ready")), "repeat: Pulse is not lifted yet")
	board.call("_activate_cell", second)
	_check(_session_of(board).get_operator(second) != null, "repeat: a tap on the framed cell places the second Kin (facing right)")
	_check(board.call("follow_ready") and (board.call("follow_marks_now") as Array).is_empty(), "repeat: the board matches the stored wave")
	var wave_session: GameSession = _session_of(board)
	_check(wave_session.turn_index + 1 < wave_session.turns_total and bool(board.call("follow_wave_moment")) and not bool(board.call("board_ready")) and _says_ready(board),
		"repeat: on a wave before the last, follow-me's wave moment (not the forecast) lights the ready line")
	_check(_says_ready(board), "repeat: the status line is the ready line ('%s')" % status.text)
	_check(_last_announcement.begins_with("Kin placed on row 3, column 3, facing right.") and _last_announcement.ends_with("Observer: 1 of 3 after the pulse. Now Pulse, or tap the Observer."), "repeat: the edit's announcement ends with it ('%s')" % _last_announcement)
	_check(bool(hud.call("pulse_ready")), "repeat: the HUD lifts Pulse's halo")
	# OBSERVER TAP: every Observer gets Pulse's ready halo, eased the same way,
	# and the ready line names it.
	_check(_status_label_of(board).accessibility_name == "Now Pulse, or tap the Observer." and str(hud.call("status_text")).contains(Names.OBSERVER),
		"repeat: the ready line names the Observer ('%s')" % hud.call("status_text"))
	if board.call("observer_halo_allowed"):
		var halo_before: float = board.call("observer_ready_level")
		board.call("step_observer_halo", 1.0 / 60.0)
		var halo_step: float = float(board.call("observer_ready_level")) - halo_before
		_check(halo_step > 0.0 and halo_step <= (1.0 / 60.0) / UiStyle.LIGHT_EASE_MIN + 0.0001,
			"repeat: the Observers' halo rises at Pulse's pace (%.4f a frame)" % halo_step)
		for i: int in 60:
			board.call("step_observer_halo", 1.0 / 60.0)
		_check(is_equal_approx(float(board.call("observer_ready_level")), float(hud.call("pulse_ready_level"))) or float(board.call("observer_ready_level")) > 0.9,
			"repeat: the Observers' halo is up with Pulse's (%.2f / %.2f)" % [board.call("observer_ready_level"), hud.call("pulse_ready_level")])
	else:
		_check(false, "repeat: the Observer halo pass runs with the halo allowed (no high contrast, no reduced motion)")
	# A ready touch phone with no key pressed: no keyboard ring that reads as a frame.
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	_check(board.call("_cursor_ring_cell", second) == NO_CELL, "repeat: touch, ready board: the cursor ring is not drawn")
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	# ONE OUTLINE A CELL (phone audit 2026-12-22, F4): the piece just placed
	# there is the current one, and its own line is the cursor's mark. (The
	# cursor goes there as a tap or Enter would have it: this pass placed the
	# Kin by a call, and the keys act on the piece the cursor is on.)
	_grid_cell(board, second).grab_focus()
	_check(board.call("cell_outline", second) == &"piece" and board.call("_cursor_ring_cell", second) == NO_CELL, "repeat: with key hints the cursor on the placed Kin shows as its own line")
	_check(not _follow_cell_text(board, first).contains("Follow me") and not _follow_cell_text(board, second).contains("Follow me"), "repeat: no cell note is left")
	_check(int(session.hints_used) == 0, "repeat: hints_used is 0 (%d)" % int(session.hints_used))
	_check(_kinds(_log_since(board, log_from)) == ["place", "rotate", "place"], "repeat: the log holds the player's three actions only (%s)" % [_kinds(_log_since(board, log_from))])
	# OBSERVER TAP: hidden behind the tutorial the Observers' halo is not held
	# lit: it falls to 0, and rises again over Pulse's ease when the tutorial
	# closes (no pop). After the log check: the tutorial is logged.
	if board.call("observer_halo_allowed"):
		board.call("request_tutorial", &"key")
		board.call("step_observer_halo", 1.0 / 60.0)
		_check(not board.call("observer_halo_allowed") and float(board.call("observer_ready_level")) == 0.0,
			"repeat: behind the tutorial the Observers' halo is down (%.2f)" % board.call("observer_ready_level"))
		board.call("close_dialog")
		board.call("step_observer_halo", 1.0 / 60.0)
		_check(board.call("follow_ready") and float(board.call("observer_ready_level")) <= (1.0 / 60.0) / UiStyle.LIGHT_EASE_MIN + 0.0001,
			"repeat: after the tutorial it rises again from 0 (%.4f)" % board.call("observer_ready_level"))
		for i: int in 60:
			board.call("step_observer_halo", 1.0 / 60.0)
	var follow_kinds: Array[String] = []
	for kind: String in ActionLog.KINDS:
		if kind.contains("follow"):
			follow_kinds.append(kind)
	_check(follow_kinds.is_empty() and ActionLog.KINDS.size() == 24, "repeat: the action log has no new kind (%d kinds)" % ActionLog.KINDS.size())

	# 4. Wave 2: the demo waits for the wave banner, then plays the move.
	from = _announced.size()
	_check(board.call("start_pulse"), "wave 2: wave 1 is pulsed")
	_check(not board.call("follow_active") and not bool(hud.call("pulse_ready")), "wave 2: during the replay there is no demo and Pulse is lowered")
	board.call("skip_replay")
	_check(int(session.turn_index) == 1 and board.call("follow_active") and (board.call("follow_marks_now") as Array).is_empty(),
		"wave 2: on the stored line the demo is due (wave %d)" % (int(session.turn_index) + 1))
	var early: bool = false
	var guard: int = 0
	while float(board.get("_banner_left")) > 0.0 and guard < 200:
		guard += 1
		board.call("_process", 0.1)
		early = early or bool(board.call("follow_hold"))
	_check(guard > 1 and not early and _follow_said(from).is_empty(), "wave 2: nothing plays while the wave banner shows (%d frames)" % guard)
	_check(status.text == "Watch the moves, then make them." and not status.accessibility_name.contains("Pulse"),
		"wave 2: and under the banner the line asks to watch, not to send the wave ('%s' / '%s')" % [status.text, status.accessibility_name])
	board.call("_process", FOLLOW_DT)
	steps = board.call("follow_steps_now")
	_check(board.call("follow_hold") and pacer.hold_reason() == WavePacer.HOLD_FOLLOW, "wave 2: then the animation starts and holds the clock ('%s')" % pacer.hold_reason())
	_check(steps.size() == 1 and steps[0]["kind"] == FollowPlan.KIND_MOVE and steps[0]["from"] == second and steps[0]["pos"] == Vector2i(3, 3) and int(steps[0]["taps"]) == 3,
		"wave 2: one move with three turns (%s)" % [steps])
	_check(status.text == "Watch the moves, then make them." and status.accessibility_name == "Follow me. Take the Kin from row 3, column 3 and place it on row 4, column 4.",
		"wave 2: while the moves play the line asks to watch ('%s' / '%s')" % [status.text, status.accessibility_name])
	_check(board.call("follow_frame_cell") == Vector2i(-1, -1), "wave 2: and no frame is drawn yet (%s)" % board.call("follow_frame_cell"))
	said = _follow_said(from)
	_check(said.size() == 1 and said[0] == "Follow me. Take the Kin from row 3, column 3 and place it on row 4, column 4. Turn the Kin on row 4, column 4 to face up.",
		"wave 2: the announcement (%s)" % [said])
	_follow_tick(board, FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC + FollowPlan.SLIDE_SEC * 0.5)
	pose = board.call("follow_pose")
	var ghost: Dictionary = pose.get("ghost", {})
	var at: Vector2 = ghost.get("at", Vector2.ZERO)
	_check(not ghost.is_empty() and at.x > 2.0 and at.x < 3.0 and at.y > 2.0 and at.y < 3.0, "wave 2: half way through the slide the ghost is between the cells (%s)" % at)
	overlay.queue_redraw()
	await _frames(2)
	_check_no_errors("drawing the slide")
	marks = board.call("follow_marks_now")
	_check(marks.size() == 1 and marks[0]["state"] == FollowPlan.STATE_EMPTY and marks[0]["from"] == second and marks[0]["pos"] == Vector2i(3, 3),
		"wave 2: one mark, the Kin that moves (%s)" % [marks])
	_check(_follow_cell_text(board, second).ends_with("Follow me: this Kin goes to row 4, column 4.")
		and _follow_cell_text(board, Vector2i(3, 3)).ends_with("Follow me: place the Kin here, facing up."),
		"wave 2: both cells carry their notes ('%s' / '%s')" % [_follow_cell_text(board, second), _follow_cell_text(board, Vector2i(3, 3))])
	_check(board.call("move_operator_to", second, Vector2i(3, 3)) and not board.call("follow_hold"), "wave 2: the player's move ends the animation and counts")
	for i: int in 3:
		board.call("_activate_cell", Vector2i(3, 3))
	_check(board.call("follow_ready") and _says_ready(board), "wave 2: moved and tapped three times (down, left, up): the ready line ('%s')" % status.text)
	_check(bool(board.call("board_ready")) and not bool(board.call("follow_wave_moment")), "wave 2 (the last): the forecast wins, so the ready line is board_ready()'s")
	_check(board.call("start_pulse"), "wave 2: pulsed")
	board.call("skip_replay")
	_check(session.is_finished and session.outcome == GameTypes.OUTCOME_WIN and int(session.hints_used) == 0,
		"level 14: following the demo wins, with no hint counted (%s)" % session.outcome)
	_check(not board.call("follow_active") and not bool(hud.call("pulse_ready")), "level 14: nothing is shown once the level is over")
	await _free_board(board)

	# 5. A star: no demo any more, whatever the fails.
	_check(int(_saves.call("get_stars", 14)) > 0 and int(_saves.call("get_fails", 14)) == 1, "level 14 now has a star and its one fail")
	from = _announced.size()
	board = await _follow_board(14)
	_follow_tick(board, 0.5)
	_check(not board.call("follow_active") and not board.call("follow_hold") and _follow_said(from).is_empty(), "a star: no demo")
	await _free_board(board)

	# 6. A restart plays wave 1's demo again; a press in the middle of it
	# still places, and ends it.
	_follow_save(14, 1)
	board = await _follow_board(14)
	session = _session_of(board)
	pacer = board.get_node("WavePacer") as WavePacer
	hud = board.get_node("HUD")
	status = _status_label_of(board)
	_follow_start(board)
	_follow_tick(board, 1.0)
	_check(board.call("follow_hold"), "restart: the demo plays")
	from = _announced.size()
	_check(board.call("restart_level"), "restart: restart_level() in the middle of it")
	session = _session_of(board)
	_check(not board.call("follow_hold") and board.call("follow_active"), "restart: nothing plays until the next frame")
	_follow_start(board)
	_check(board.call("follow_hold") and _follow_said(from).size() == 1 and _follow_said(from)[0] == wave_1_line, "restart: wave 1's demo plays again and is announced once (%s)" % [_follow_said(from)])
	# A frame that took 30 s (a hidden tab or a locked phone coming back)
	# moves the animation on by one frame's worth, as the wave clock.
	var before_long: Dictionary = board.call("follow_pose")
	board.call("_process", 30.0)
	pose = board.call("follow_pose")
	_check(board.call("follow_hold") and not pose.is_empty() and pose.get("done") == false and pacer.hold_reason() == WavePacer.HOLD_GUIDE,
		"a long frame: the animation is not over, the clock is still held ('%s')" % pacer.hold_reason())
	_check(int(pose.get("done_steps", -1)) == int(before_long.get("done_steps", -2)) and float(board.get("_follow_time")) <= 2.0 * FOLLOW_DT + GameBoardScript.FOLLOW_MAX_FRAME_SEC + 0.001
		and is_equal_approx(GameBoardScript.FOLLOW_MAX_FRAME_SEC, WavePacer.MAX_FRAME_SEC),
		"a long frame: it moved on by at most %.2f s (%.3f s in)" % [GameBoardScript.FOLLOW_MAX_FRAME_SEC, float(board.get("_follow_time"))])
	_follow_tick(board, 1.0)
	_check(board.call("follow_hold") and session.get_operator(second) == null, "a press: the animation plays, the cell is empty")
	_click(_cell_center(board, second))
	var pressed: OperatorBase = session.get_operator(second)
	_check(pressed != null and pressed.type == GameTypes.OpType.ADDER, "a press in the middle of the animation still places the Kin")
	_check(not board.call("follow_hold") and (board.call("follow_pose") as Dictionary).is_empty() and pacer.hold_reason() != WavePacer.HOLD_FOLLOW,
		"a press: it ends the animation at once ('%s')" % pacer.hold_reason())
	_check((board.call("follow_marks_now") as Array).size() == 1, "a press: the mark of the other cell stays (%d)" % (board.call("follow_marks_now") as Array).size())

	# 7. Off the stored line the next wave is quiet; a rewind brings it back.
	from = _announced.size()
	var noted_before: Array[Vector2i] = _follow_noted(board)
	_check(noted_before.size() == 1 and noted_before[0] == first, "off the line: before the pulse the unmatched cell carries its note (%s)" % [noted_before])
	_check(board.call("start_pulse"), "off the line: wave 1 is pulsed with one Kin only")
	_check(board.call("is_replaying") and not board.call("follow_active") and (board.call("follow_marks_now") as Array).is_empty() and _follow_noted(board).is_empty(),
		"off the line: the pulse takes the cells' notes away with the marks (still noted during the replay: %s)" % [_follow_noted(board)])
	board.call("skip_replay")
	guard = 0
	while float(board.get("_banner_left")) > 0.0 and guard < 200:
		guard += 1
		board.call("_process", 0.1)
	_follow_tick(board, 0.5)
	_check(int(session.turn_index) == 1 and not session.is_finished, "off the line: wave 2 is planned")
	_check(not board.call("follow_active") and not board.call("follow_hold") and (board.call("follow_marks_now") as Array).is_empty() and _follow_said(from).is_empty(),
		"off the line: the stored line no longer wins, so the demo is quiet")
	_check(not _follow_cell_text(board, first).contains("Follow me") and not _says_ready(board), "off the line: no note and no ready cue ('%s')" % status.text)
	from = _announced.size()
	_check(board.call("rewind", true), "rewind: back to wave 1")
	session = _session_of(board)
	_check(board.call("follow_active") and not board.call("follow_hold"), "rewind: the demo is due again")
	var rewound: PackedStringArray = _announced.slice(from)
	board.call("_process", FOLLOW_DT)
	_check(rewound.size() == 2 and rewound[0].begins_with("Rewound to wave 1") and rewound[1].begins_with("This wave's countdown is ") and not board.call("follow_hold") and _announced.size() == from + 2,
		"rewind: its own line and the countdown are heard first, the next frame starts nothing (%s)" % str(_announced.slice(from)))
	_follow_start(board)
	steps = board.call("follow_steps_now")
	said = _follow_said(from)
	_check(board.call("follow_hold") and steps.size() == 1 and steps[0]["kind"] == FollowPlan.KIND_PLACE and steps[0]["pos"] == first and int(steps[0]["taps"]) == 1,
		"rewind: it plays what is left of wave 1 (%s)" % [steps])
	_check(said.size() == 1 and said[0] == "Follow me. Place the Kin on row 1, column 3, facing down.", "rewind: and says so (%s)" % [said])

	# 8. play_solution_step() reaches ready.
	_check(board.call("restart_level"), "solution step: restart_level()")
	session = _session_of(board)
	_follow_start(board)
	_check(board.call("follow_hold") and not board.call("follow_ready"), "solution step: the demo plays, not ready")
	_check(board.call("play_solution_step"), "solution step: play_solution_step()")
	_check(board.call("follow_ready") and not board.call("follow_hold") and _says_ready(board) and bool(hud.call("pulse_ready")),
		"solution step: the stored actions reach ready ('%s')" % status.text)

	# 9. A resumed board: the marks, no replay, no announcement.
	_check(board.call("restart_level"), "resume: restart_level()")
	session = _session_of(board)
	_follow_start(board)
	_follow_tick(board, 0.5)
	_check(board.call("place_operator_at", second), "resume: one Kin is placed (it matches at once)")
	var resume: Dictionary = board.call("get_resume_state")
	_check(resume.get("follow_shown") == 0, "resume: the state says wave 1's demo was shown (%s)" % str(resume.get("follow_shown")))
	await _free_board(board)
	from = _announced.size()
	board = await _follow_board(14, resume)
	session = _session_of(board)
	_check(session.get_operator(second) != null and board.call("follow_active") and (board.call("follow_marks_now") as Array).size() == 1,
		"resume: the board is back with its one mark at once")
	_follow_tick(board, 0.5)
	_check(not board.call("follow_hold") and (board.call("follow_pose") as Dictionary).is_empty() and (board.call("follow_steps_now") as Array).is_empty(),
		"resume: no replay of the animation")
	_check(_follow_said(from).is_empty(), "resume: no announcement (%s)" % [_follow_said(from)])
	_check(_follow_cell_text(board, first).ends_with("Follow me: place the Kin here, facing right.") == false
		and _follow_cell_text(board, first).ends_with("Follow me: place the Kin here, facing down."), "resume: the cell note is there ('%s')" % _follow_cell_text(board, first))

	# 10. A visible hint hides the marks and the notes.
	_check(int(board.call("show_hint")) != HintPlanner.TIER_NONE and board.call("is_hint_visible"), "hint: a hint shows")
	_check((board.call("follow_marks_now") as Array).is_empty() and not _follow_cell_text(board, first).contains("Follow me"),
		"hint: the follow marks and notes are hidden ('%s')" % _follow_cell_text(board, first))
	_check(board.call("hide_hint", "player"), "hint: hidden again")
	_check((board.call("follow_marks_now") as Array).size() == 1 and _follow_cell_text(board, first).contains("Follow me: place the Kin here"),
		"hint: the mark and its note are back")
	await _free_board(board)

	# 11. Two fails: the tutorial opens first, the demo starts when it closes.
	_follow_save(14, 2)
	from = _announced.size()
	board = await _follow_board(14)
	pacer = board.get_node("WavePacer") as WavePacer
	_check(board.call("is_tutorial_open") and board.call("follow_active"), "two fails: the tutorial opens first, the demo is due")
	_follow_tick(board, 0.5)
	_check(not board.call("follow_hold") and pacer.hold_reason() == WavePacer.HOLD_TUTORIAL and _follow_said(from).is_empty() and (board.call("follow_marks_now") as Array).is_empty(),
		"two fails: nothing plays behind the tutorial ('%s')" % pacer.hold_reason())
	# Closed as the player closes it (Skip): the board says so.
	var closing: int = _announced.size()
	(board.get("_tutorial") as Node).call("skip")
	_check(not board.call("is_tutorial_open") and not board.call("follow_hold"), "two fails: the tutorial is closed")
	board.call("_process", FOLLOW_DT)
	var closed: PackedStringArray = _announced.slice(closing)
	_check(closed.size() == 2 and closed[0].begins_with("Tutorial closed.") and closed[1] == _goal_line(_session_of(board)) and not board.call("follow_hold"),
		"two fails: the tutorial's closing line and the goal are heard first (%s)" % str(closed))
	_follow_start(board)
	_check(board.call("follow_hold") and pacer.hold_reason() == WavePacer.HOLD_GUIDE and _follow_said(from).size() == 1 and (board.call("follow_marks_now") as Array).size() == 2,
		"two fails: then the demo starts ('%s', %s)" % [pacer.hold_reason(), _follow_said(from)])
	# Opening the tutorial by hand in the middle of it ends the animation.
	_check(board.call("request_tutorial", &"key") and board.call("is_tutorial_open"), "two fails: the tutorial is opened by hand")
	board.call("_process", FOLLOW_DT)
	_check(not board.call("follow_hold"), "two fails: that ends the animation")
	board.call("close_dialog")
	_follow_tick(board, 0.3)
	_check(not board.call("follow_hold") and _follow_said(from).size() == 1 and (board.call("follow_marks_now") as Array).size() == 2,
		"two fails: it does not play twice; the marks stay")
	await _free_board(board)

	# 12. Reduced motion: no animation, so the clock is never held.
	_follow_save(14, 1)
	_set_setting("reduced_motion", &"reduced_motion", true)
	from = _announced.size()
	board = await _follow_board(14)
	pacer = board.get_node("WavePacer") as WavePacer
	_follow_start(board)
	_check(not board.call("follow_hold") and pacer.hold_reason() != WavePacer.HOLD_FOLLOW and (board.call("follow_pose") as Dictionary).is_empty(),
		"reduced motion: never held ('%s')" % pacer.hold_reason())
	_check((board.call("follow_marks_now") as Array).size() == 2 and _follow_said(from).size() == 1 and _follow_said(from)[0] == wave_1_line,
		"reduced motion: the still marks show at once and the steps are announced (%s)" % [_follow_said(from)])
	_follow_tick(board, 1.0)
	_check(not board.call("follow_hold"), "reduced motion: still not held a second later")
	_set_setting("reduced_motion", &"reduced_motion", false)
	# Switched on while the animation plays: it ends on its marks.
	_check(board.call("restart_level"), "reduced motion: restart_level() with motion")
	_follow_start(board)
	_follow_tick(board, 0.5)
	_check(board.call("follow_hold"), "with motion again: the animation plays")
	_set_setting("reduced_motion", &"reduced_motion", true)
	_check(not board.call("follow_hold") and (board.call("follow_marks_now") as Array).size() == 2, "reduced motion switched on: the animation ends on its marks")
	_set_setting("reduced_motion", &"reduced_motion", false)

	# 13. High contrast: the outline form; it still plays.
	_set_setting("high_contrast_mode", &"high_contrast", true)
	_check(board.call("restart_level"), "high contrast: restart_level()")
	_follow_start(board)
	_follow_tick(board, 1.2)
	_check(board.call("follow_form") == LookLevel.GHOST_OUTLINE, "high contrast: the marks are the outline form ('%s')" % board.call("follow_form"))
	_check(board.call("follow_hold"), "high contrast: the animation plays")
	overlay = _layer(board, "Overlay") as Control
	draws[0] = 0
	overlay.draw.connect(count_draw)
	overlay.queue_redraw()
	await _frames(2)
	_check(draws[0] > 0, "high contrast: the played picture is drawn (%d draws)" % draws[0])
	_follow_tick(board, 4.0)
	draws[0] = 0
	overlay.queue_redraw()
	await _frames(2)
	_check(draws[0] > 0 and not board.call("follow_hold"), "high contrast: then the still marks (%d draws)" % draws[0])
	_check_no_errors("drawing the follow-me marks in high contrast")
	_set_setting("high_contrast_mode", &"high_contrast", false)
	_check(board.call("follow_form") == LookLevel.GHOST_GLASS, "normal contrast: glass again")
	await _free_board(board)

	# 14. Levels 19 and 24 play their own first step; level 29 (past
	# TutorialPolicy.FOLLOW_LAST_LEVEL, 28) never.
	var wants: Dictionary[int, Array] = {19: [Vector2i(3, 1), 2], 24: [Vector2i(2, 1), 3]}
	for n: int in wants:
		_follow_save(n, 1)
		board = await _follow_board(n)
		_follow_start(board)
		steps = board.call("follow_steps_now")
		var want: Array = wants[n]
		_check(board.call("follow_hold") and steps.size() == 1 and steps[0]["kind"] == FollowPlan.KIND_PLACE and steps[0]["pos"] == want[0] and int(steps[0]["taps"]) == int(want[1]),
			"level %d with a fail: its first step plays (%s)" % [n, steps])
		await _free_board(board)
	_follow_save(29, 3)
	from = _announced.size()
	board = await _follow_board(29)
	board.call("close_dialog")
	_follow_tick(board, 0.5)
	_check(not board.call("follow_active") and not board.call("follow_hold") and (board.call("follow_marks_now") as Array).is_empty() and _follow_said(from).is_empty(),
		"level 29 with fails: no demo")
	await _free_board(board)

	# 15. Level 1 with a fail: the glow and the ready line as before; no
	# countdown, so no guide hold (first world Part A): the demo's own hold.
	_follow_save(1, 1)
	from = _announced.size()
	board = await _follow_board(1)
	session = _session_of(board)
	level = board.get("level")
	pacer = board.get_node("WavePacer") as WavePacer
	status = _status_label_of(board)
	var target: Vector2i = HintPlanner.target_arrangement(level, 0)[0]["pos"]
	_check(board.call("guide_cell") == target and board.get("_cursor") == target and not bool(board.call("guide_hold")), "level 1 with a fail: the glow's cell and the cursor are as before, with no guide hold")
	_follow_start(board)
	steps = board.call("follow_steps_now")
	_check(board.call("follow_hold") and steps.size() == 1 and steps[0]["pos"] == target and int(steps[0]["taps"]) == 0, "level 1 with a fail: the demo plays the one placement (%s)" % [steps])
	_check(pacer.hold_reason() == WavePacer.HOLD_FOLLOW, "level 1 with a fail: the hold is the demo's own ('%s')" % pacer.hold_reason())
	said = _follow_said(from)
	_check(said.size() == 1 and said[0] == "Follow me. Place the Kin on row 3, column 1, facing right.", "level 1 with a fail: the announcement (%s)" % [said])
	_follow_tick(board, 0.6)
	_check(is_equal_approx(float(board.call("guide_glow_level")), 1.0) and _layer(board, "Overlay/GuideGlow").visible, "level 1 with a fail: the glow shows")
	_follow_tick(board, 3.0)
	_check(not board.call("follow_hold") and pacer.hold_reason() != WavePacer.HOLD_GUIDE and pacer.hold_reason() != WavePacer.HOLD_FOLLOW and board.call("guide_cell") == target,
		"level 1 with a fail: after the animation nothing holds and the glow stays ('%s')" % pacer.hold_reason())
	_check(board.call("place_operator_at", target), "level 1 with a fail: the Kin is placed")
	_check(board.call("guide_cell") == NO_CELL and not bool(board.call("guide_hold")) and pacer.hold_reason() != WavePacer.HOLD_GUIDE and pacer.hold_reason() != WavePacer.HOLD_FOLLOW,
		"level 1 with a fail: the placement puts the glow out, nothing holds ('%s')" % pacer.hold_reason())
	_check(_says_ready(board) and board.call("follow_ready"), "level 1 with a fail: the ready line ('%s')" % status.text)
	_check(_last_announcement.ends_with("Observer: 2 of 2 after the pulse. Ready: tap the Observer, or press Enter on it.") and not _last_announcement.contains("Now Pulse") and int(session.hints_used) == 0, "level 1 with a fail: the placement says the forecast and the ready sentence once ('%s')" % _last_announcement)
	# A rotate under the guide line says the forecast too.
	board.call("rotate_operator_at", target)
	_check(not bool(board.call("follow_ready")) and _last_announcement.contains("Observer: 0 of 2 after the pulse."),
		"level 1 with a fail: a rotate under the guide line says the forecast ('%s')" % _last_announcement)
	_check_no_errors("in the follow-me pass")
	await _free_board(board)

	# 16. The HUD's language popup: a due demo does not start behind it,
	# and one that plays stands still until it is closed.
	_follow_save(14, 1)
	from = _announced.size()
	board = await _follow_board(14)
	pacer = board.get_node("WavePacer") as WavePacer
	var picker: Node = board.get_node("HUD").get("language_picker")
	_check(picker != null, "language popup: the HUD has its language picker")
	if picker != null:
		picker.call("open_popup")
		await _frames(1)
		_follow_tick(board, 1.0)
		_check(bool(picker.call("popup_open")) and pacer.hold_reason() == WavePacer.HOLD_LANGUAGE, "language popup: it is open and holds the game ('%s')" % pacer.hold_reason())
		_check(not board.call("follow_hold") and _follow_said(from).is_empty() and (board.call("follow_marks_now") as Array).is_empty() and (board.call("follow_steps_now") as Array).is_empty(),
			"language popup: nothing starts and nothing is said behind it (%s)" % [_follow_said(from)])
		_check((board.call("get_resume_state") as Dictionary).get("follow_shown") == -1, "language popup: a language chosen now reopens the board with its demo still due")
		var popup: Window = picker.get_node_or_null("LanguagePopup") as Window
		if popup != null:
			popup.hide()
		await _frames(1)
		_follow_start(board)
		_check(not bool(picker.call("popup_open")) and board.call("follow_hold") and _follow_said(from).size() == 1 and _follow_said(from)[0] == wave_1_line,
			"language popup: closed, the demo starts and is announced once (%s)" % [_follow_said(from)])
		_follow_tick(board, 0.5)
		var time_before: float = float(board.get("_follow_time"))
		picker.call("open_popup")
		await _frames(1)
		_follow_tick(board, 1.0)
		_check(bool(picker.call("popup_open")) and board.call("follow_hold") and is_equal_approx(float(board.get("_follow_time")), time_before),
			"language popup: opened in the middle of it, the animation stands still (%.2f s, was %.2f s)" % [float(board.get("_follow_time")), time_before])
		popup = picker.get_node_or_null("LanguagePopup") as Window
		if popup != null:
			popup.hide()
		await _frames(1)
		_follow_tick(board, 0.2)
		_check(board.call("follow_hold") and float(board.get("_follow_time")) > time_before + 0.1 and _follow_said(from).size() == 1,
			"language popup: closed again, it plays on (%.2f s)" % float(board.get("_follow_time")))
	_check_no_errors("in the follow-me pass behind the language popup")
	await _free_board(board)
	_saves.call("reset_progress")
	_levels.set("rewind_stamina", stamina_before)


## NO PULSE (first world, Task 4.3): a board that shows no Pulse button (a
## level with "auto_pulse": null, injected by taking the countdown out of the
## loaded level; no shipped level has it yet) says nothing that names Pulse:
## the plan status, the ready line with its short and tiny forms and its
## spoken form, the replay's spoken text (names Enter) and a one-wave
## board's spoken texts (no "Wave 1 of 1"). The key line keeps "P pulse".
func _test_no_pulse_lines() -> void:
	print("")
	print("--- no Pulse: the lines that named it (first world, Task 4.3) ---")
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	var board: Control = _make_board({"level_number": 1})
	await _frames(3)
	var level: LevelData = board.get("level") as LevelData
	var session: GameSession = _session_of(board)
	level.auto_pulse_seconds = 0
	board.call("_refresh_hud")
	board.call("_set_plan_status")
	await _frames(3)
	var hud: Control = board.get_node("HUD") as Control
	_check(not (hud.get("pulse_button") as Control).visible and bool(board.call("_pulse_hidden")), "no Pulse: the level shows no Pulse button")
	_check(Keycap.plain_text(str(hud.call("key_line_text"))).contains("P pulse"), "no Pulse: the key line keeps 'P pulse' (%s)" % str(hud.call("key_line_text")))
	var status: Label = _status_label_of(board)
	# Plan status (the follow demo's guide line, if any, is not what is tested).
	_check(_plan_whole(board) == "Tap an empty cell to place \u2066Kin\u00a0[+]\u2069.", "no Pulse: plan status with a Kin to place ('%s')" % _plan_whole(board))
	var status_now: String = str(board.call("_plan_status", true))
	_check(not status_now.contains("Pulse"), "no Pulse: the plan status names no Pulse ('%s')" % status_now)
	# Spoken, the plan line names the key that fires there (final review P3 /
	# J3: a keyboard player is told where Enter sends the pulse).
	_check(board.call("_with_fire_key", "Tap the Observer to send this wave.") == "Tap the Observer to send this wave. Pressing Enter on the Observer also sends the pulse.",
		"no Pulse: the spoken plan line names Enter on the Observer ('%s')" % board.call("_with_fire_key", "Tap the Observer to send this wave."))
	var ready_lines: Array[String] = [board.call("_ready_line", true), board.call("_ready_line", false), board.call("_ready_short", true), board.call("_ready_short", false), board.call("_ready_tiny", false)]
	_check(ready_lines[0] == "Now tap the Observer to send the stream." and ready_lines[1] == "Now tap the Observer, or press Enter on it.",
		"no Pulse: the ready line, written and spoken (%s)" % [ready_lines])
	_check(ready_lines[2] == "Tap the Observer." and ready_lines[3] == "Tap the Observer." and ready_lines[4] == "",
		"no Pulse: the short form is 'Tap the Observer.' and there is no 'Tap the triangle.' (%s)" % [ready_lines])
	_check(not str(board.call("_follow_wave_line_for", true)).contains("Pulse"), "no Pulse: follow-me's wave line names no Pulse ('%s')" % board.call("_follow_wave_line_for", true))
	# Nothing left to place: the whole stock on the board.
	session.apply_actions(session.solution_actions_for_current_turn())
	for op_type: int in 4:
		for y: int in level.grid_size.y:
			for x: int in level.grid_size.x:
				if session.stock_remaining(op_type) > 0:
					session.place_operator(op_type, Vector2i(x, y), GameTypes.DIR_RIGHT)
	board.call("refresh_from_session")
	_check(session.operators_unused() == 0 and _plan_whole(board) == "Tap the Observer to send the stream.",
		"no Pulse: with the stock used up the line is 'Tap the Observer to send the stream.' ('%s')" % _plan_whole(board))
	board.call("_set_plan_status")
	_check(_says_ready(board) and status.text.begins_with("Now tap") and not status.text.contains("Pulse"), "no Pulse: the ready line is on the status line once the board is ready ('%s')" % status.text)
	_check(session.turns_total == 1, "level 1 is one wave")
	board.call("start_pulse")
	await _frames(2)
	_check(not _last_announcement.contains("Wave 1 of 1") and _last_announcement.begins_with("Pulse started. "), "one wave: the pulse announcement has no 'Wave 1 of 1' ('%s')" % _last_announcement)
	_check(status.accessibility_name.contains("Press Enter to skip."), "no Pulse: the replay's spoken text names Enter ('%s')" % status.accessibility_name)
	_check_no_errors("in the no-Pulse lines")
	await _free_board(board)
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")

	# Several Observers: "an Observer" in the plan, ready and spoken lines.
	var many_level: int = 0
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if _levels.call("has_level", n):
			var probe: LevelData = _levels.call("load_level", n) as LevelData
			if probe != null and probe.collectors.size() > 1:
				many_level = n
				break
	_check(many_level > 0, "a shipped level has more than one Observer (%d)" % many_level)
	if many_level > 0:
		board = _make_board({"level_number": many_level})
		await _frames(3)
		(board.get("level") as LevelData).auto_pulse_seconds = 0
		board.call("_refresh_hud")
		await _frames(3)
		var many: GameSession = _session_of(board)
		many.apply_actions(many.solution_actions_for_current_turn())
		board.call("refresh_from_session")
		var plan: String = _plan_whole(board)
		_check(plan.contains("an Observer") and not plan.contains("Pulse"), "several Observers, no Pulse: the plan line says 'an Observer' ('%s')" % plan)
		_check(board.call("_ready_line", true) == "Now tap an Observer to send the streams." and board.call("_ready_line", false) == "Now tap an Observer, or press Enter on one." and board.call("_ready_short", false) == "Tap an Observer.",
			"several Observers, no Pulse: the ready lines say 'an Observer' ('%s' / '%s')" % [board.call("_ready_line", true), board.call("_ready_line", false)])
		await _free_board(board)
		_saves.call("reset_progress")
		_saves.call("mark_all_tutorials_seen")

	# With Pulse (the countdown step, the first level with one) the old
	# lines are unchanged.
	board = _make_board({"level_number": GameTypes.FIRST_COUNTDOWN_LEVEL})
	await _frames(3)
	_check(not bool(board.call("_pulse_hidden")) and board.call("_ready_line", false) == "Now Pulse, or tap the Observer." and board.call("_ready_tiny", false) == "Tap the triangle.",
		"with Pulse the ready line is unchanged")
	await _free_board(board)


## THE HELP SENTENCE for the board as it stands, whatever the ready line or
## follow me would say over it (PlanLines.plan(), its whole form).
func _plan_whole(board: Control) -> String:
	return PlanLines.plan(board.call("_plan_facts"))[PlanLines.WHOLE]


## Arms `op_type` from the tray as the player would, unless it is armed.
func _follow_arm(board: Control, op_type: int) -> void:
	if int(board.call("get_armed_operator")) != op_type:
		board.call("arm_operator", op_type)


## THE GUIDE LINE's written form for `step` (FollowPlan.steps()) with key
## hints shown, as GameBoard._follow_guide() writes it: the operator as the
## tray shows it ("Kin [+]", GameBoard.signed_written()), the framed cell
## (the now frame), the tray first
## when the step's type is not armed.
func _guide_line(board: Control, step: Dictionary) -> String:
	var name: String = GameBoardScript.signed_written(int(step["type"]))
	var kind: StringName = step["kind"]
	if kind == FollowPlan.KIND_PLACE:
		if int(board.call("get_armed_operator")) != int(step["type"]):
			return "Follow me: tap %s, then tap the framed cell." % name
		return "Follow me: tap the framed cell to place %s." % name
	if kind == FollowPlan.KIND_MOVE:
		# THE MOVE ARROW: named where there is room for one.
		var arrow: PackedVector2Array = board.call("move_arrow_at", step["from"], step["pos"])
		return ("Follow me: drag the framed %s to the dashed one." if arrow.is_empty() else "Follow me: drag the framed %s along its arrow.") % name
	if kind == FollowPlan.KIND_REMOVE:
		return "Follow me: tap the framed %s until it is gone." % name
	if FollowPlan.crosses_up(step["dir_from"], step["dir"]):
		return "Follow me: tap the framed %s until it faces %s." % [name, GameTypes.dir_word(step["dir"])]
	return "Follow me: tap the framed %s or press %s until it faces %s." % [name, KeyBindings.active().label_for(KeyBindings.ROTATE), GameTypes.dir_word(step["dir"])]


## THE SWAP CELL and THE GUIDE LINE on level 32's first visit: a Tide put on
## the cell where the stored wave wants the Kin. The cell shows the Tide
## leaving first (the Kin's mark waits), its note says so, and the guide
## line says to tap it until it is gone (THE TAP CYCLE, 2026-12-17: no key
## in the written line, also with key hints; the spoken form keeps the
## remove key). A refusal shows its own line for FOLLOW_GUIDE_BACK_SEC, then
## the guide line comes back. Tapping the Tide until it is gone (right,
## down, left, up, cleared: the line stays through the turns), placing the
## Kin and tapping it down ends on the ready line.
func _test_follow_swap() -> void:
	print("")
	print("--- follow me: the swap cell and the guide line (level 32) ---")
	var stamina_before: Variant = _levels.get("rewind_stamina")
	_levels.set("rewind_stamina", RewindStamina.new())
	_saves.call("reset_progress")
	_saves.call("reset_tutorials")
	var board: Control = await _follow_board(32)
	var session: GameSession = _session_of(board)
	var status: Label = _status_label_of(board)
	board.call("close_dialog")
	_follow_start(board)
	_follow_tick(board, FollowPlan.duration(board.call("follow_steps_now")) + 0.1, FOLLOW_DT)
	var cell: Vector2i = Vector2i(3, 0)
	var tide: int = GameTypes.OpType.SUBTRACTOR
	var remove_label: String = KeyBindings.active().label_for(KeyBindings.REMOVE)
	_check(board.call("follow_active") and not board.call("follow_hold"), "level 32: the demo has played")
	_check(board.call("place_operator_at", cell, tide, Vector2i.RIGHT), "level 32: a Tide on the Kin's cell")
	var marks: Array = board.call("follow_marks_now")
	var waiting: int = 0
	var extra: int = 0
	for mark: Dictionary in marks:
		if mark["pos"] == cell and mark["state"] == FollowPlan.STATE_EMPTY and int(mark["waits"]) == tide:
			waiting += 1
		if mark["pos"] == cell and mark["state"] == FollowPlan.STATE_EXTRA:
			extra += 1
	_check(waiting == 1 and extra == 1, "swap cell: the Kin's mark waits for the Tide, which is marked to go (%s)" % [marks])
	# THE SWAP CELL on screen: the frame is on the Tide, and nothing drawn
	# there shows the Kin (no follow pill, no placement ghost) or a second
	# frame (no dashed edge), even with the Kin armed and the cursor on it.
	board.call("arm_operator", GameTypes.OpType.ADDER)
	board.set("_cursor", cell)
	board.call("_focus_cursor")
	board.call("_process", FOLLOW_DT)
	var swap_parts: Array[StringName] = []
	for mark: Dictionary in board.call("follow_marks_now"):
		if mark["pos"] == cell:
			swap_parts.append_array(FollowMarks.mark_parts(mark, board.call("_placement_ghost_cell", cell), Vector2i.RIGHT, cell))
	_check(board.call("follow_frame_cell") == cell and swap_parts.is_empty() and board.call("_placement_ghost_cell", cell) == Vector2i(-1, -1),
		"swap cell: framed, the Tide alone shows there (parts %s, ghost %s)" % [swap_parts, board.call("_placement_ghost_cell", cell)])
	board.call("arm_operator", -1)
	_check(_follow_cell_text(board, cell).ends_with("Follow me: remove this Tide first, then place the Kin here, facing down."),
		"swap cell: the note says to remove the Tide first ('%s')" % _follow_cell_text(board, cell))
	var gone_line: String = "Follow me: tap the framed \u2066Tide\u00a0[-]\u2069 until it is gone."
	var gone_said: String = "Follow me. Remove the Tide on row 1, column 4: tap it until it is gone, or press %s." % remove_label
	_check(status.text == gone_line and status.accessibility_name == gone_said,
		"swap cell: the guide line says to tap the Tide until it is gone ('%s' / '%s')" % [status.text, status.accessibility_name])
	_check(String(board.get_node("HUD").get("_status_bare")) == "Tap the framed \u2066Tide\u00a0[-]\u2069 until it is gone.",
		"swap cell: the guide line's short form is ready where the line would be cut ('%s')" % String(board.get_node("HUD").get("_status_bare")))
	_check(String(board.get_node("HUD").get("_status_tiny")) == "Tap the frame.",
		"swap cell: and its shortest form ('%s')" % String(board.get_node("HUD").get("_status_tiny")))
	# A touch phone: the written line is the same (it names no key), the
	# spoken one keeps the key.
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	board.call("_on_key_hints_changed")
	_check(status.text == gone_line and status.accessibility_name == gone_said,
		"swap cell, touch: no key in the written line ('%s' / '%s')" % [status.text, status.accessibility_name])
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	board.call("_on_key_hints_changed")
	# A refusal shows its own line, then the guide line comes back.
	var blocked: Vector2i = Vector2i(-1, -1)
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			if blocked == Vector2i(-1, -1) and session.get_operator(Vector2i(x, y)) == null and not session.can_place(GameTypes.OpType.ADDER, Vector2i(x, y)):
				blocked = Vector2i(x, y)
	if blocked != Vector2i(-1, -1):
		board.call("place_operator_at", blocked, GameTypes.OpType.ADDER)
		_check(status.text.ends_with("stands here. Pick an empty cell."), "a refusal: its own line ('%s')" % status.text)
		board.call("_process", FOLLOW_DT)
		_check(board.call("follow_frame_cell") == cell and (board.call("follow_frame") as Dictionary)["cell"] == cell,
			"a refusal: the frame stays on the next step's cell %s (%s)" % [cell, board.call("follow_frame_cell")])
		_follow_tick(board, GameBoardScript.FOLLOW_GUIDE_BACK_SEC + 0.1)
		_check(status.text == gone_line, "a refusal: after %.1f s the guide line is back ('%s')" % [GameBoardScript.FOLLOW_GUIDE_BACK_SEC, status.text])
	# THE TAP CYCLE: right -> down -> left -> up, then the tap on up clears
	# the cell; the guide line stays until the Tide has gone.
	for i: int in 3:
		board.call("_activate_cell", cell)
		var still: OperatorBase = _session_of(board).get_operator(cell)
		_check(still != null and still.type == tide and status.text == gone_line,
			"swap cell: tap %d turns the Tide, the line stays ('%s')" % [i + 1, status.text])
	var up_now: OperatorBase = _session_of(board).get_operator(cell)
	_check(up_now != null and up_now.dir == GameTypes.DIR_UP, "swap cell: after three taps the Tide faces up")
	board.call("_activate_cell", cell)
	_check(_session_of(board).get_operator(cell) == null, "swap cell: the tap on up takes the Tide away")
	marks = board.call("follow_marks_now")
	var shown: bool = false
	for mark: Dictionary in marks:
		if mark["pos"] == cell and mark["state"] == FollowPlan.STATE_EMPTY and int(mark["waits"]) == -1:
			shown = true
	_check(shown and _follow_cell_text(board, cell).ends_with("Follow me: place the Kin here, facing down."),
		"swap cell: once empty the Kin's mark shows (%s, '%s')" % [marks, _follow_cell_text(board, cell)])
	_check(status.text == "Follow me: tap \u2066Kin\u00a0[+]\u2069, then tap the framed cell." or status.text == "Follow me: tap the framed cell to place \u2066Kin\u00a0[+]\u2069.", "swap cell: the guide line moves on ('%s')" % status.text)
	_follow_arm(board, GameTypes.OpType.ADDER)
	board.call("_activate_cell", cell)
	var kin: OperatorBase = _session_of(board).get_operator(cell)
	_check(kin != null and kin.type == GameTypes.OpType.ADDER and kin.dir == GameTypes.DIR_RIGHT, "swap cell: a tap places the Kin, facing right")
	board.call("_activate_cell", cell)
	_check(board.call("follow_ready") and _says_ready(board), "swap cell: one tap turns it down: the ready line ('%s')" % status.text)
	_check_no_errors("the swap cell")
	await _free_board(board)
	_saves.call("reset_progress")
	_levels.set("rewind_stamina", stamina_before)


## The keyboard cursor goes to `pos` as the arrow keys bring it there.
func _walk(board: Control, pos: Vector2i) -> void:
	_grid_cell(board, pos).grab_focus()
	await _frames(1)


## THE KEYS' PIECE: while the now frame stands on a piece, R and X act on that
## one, which the line names ("tap the framed Kin or press R until ..."),
## whichever piece was touched last; so they do under a hint's frame. A piece
## the keys have moved the cursor onto comes first: its description says "R
## rotates it, X removes it." With neither they act on the piece on the
## focused cell, and on none from a cell with no piece.
## (Fourth review, 2026-12-24: the Kin just placed had no outline any more
## while the frame stood on another, and R turned it: the step could not be
## done with the key its own line names, and X took away a piece the stored
## line needs.)
func _test_follow_keys() -> void:
	print("")
	print("--- follow me: R and X act on the framed piece ---")
	var kin: int = GameTypes.OpType.ADDER
	# Level 27, wave 2: a Kin is placed, then the first one is turned up.
	_follow_save(27, 2)
	var board: Control = await _follow_board(27)
	board.call("close_dialog")
	_follow_start(board)
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	_follow_tick(board, 2.5)
	_follow_start(board)
	_follow_tick(board, FollowPlan.duration(board.call("follow_steps_now")) + 0.1, FOLLOW_DT)
	var placed: Vector2i = Vector2i(1, 1)
	var turned: Vector2i = Vector2i(3, 1)
	_check(board.call("follow_frame_cell") == placed, "level 27 wave 2: the frame is on the empty cell first (%s)" % str(board.call("follow_frame_cell")))
	_follow_arm(board, kin)
	await _walk(board, placed)
	_key(KEY_ENTER)
	await _frames(1)
	_check(_session_of(board).get_operator(placed) != null and board.call("follow_frame_cell") == turned, "level 27: Enter places a Kin, the frame goes to the one that turns (%s)" % str(board.call("follow_frame_cell")))
	_check(_status_label_of(board).accessibility_name.contains(KeyBindings.active().label(KeyBindings.ROTATE)), "level 27: the line names the key ('%s')" % _status_label_of(board).accessibility_name)
	_check(not _follow_cell_text(board, placed).contains(KEYS_WORDS), "level 27: the cursor's piece does not claim the keys the framed one has ('%s')" % _follow_cell_text(board, placed))
	# [the cursor's cell, the piece R turns]: where Enter left it, on the other
	# one again after a look elsewhere (its description names the key too), and
	# on the framed Kin.
	for case: Array in [[placed, turned, false], [placed, placed, true], [turned, turned, true]] as Array[Array]:
		if case[2]:
			await _walk(board, Vector2i(0, 2))
			await _walk(board, case[0])
		var wanted: Vector2i = case[1]
		var spared: Vector2i = placed if wanted == turned else turned
		var before: Vector2i = _session_of(board).get_operator(wanted).dir
		var other: Vector2i = _session_of(board).get_operator(spared).dir
		_check(board.call("follow_frame_cell") == turned or wanted == turned and case[2], "level 27: the frame stands on the first Kin (%s)" % str(board.call("follow_frame_cell")))
		if wanted == placed:
			_check(board.call("cell_outline", placed) == BoardMarks.OUTLINE_CURSOR, "level 27: the cursor's ring shows which one R turns (%s)" % board.call("cell_outline", placed))
			_check(_follow_cell_text(board, placed).contains(KEYS_WORDS), "level 27: and so does what it says ('%s')" % _follow_cell_text(board, placed))
		_key(KEY_R)
		await _frames(1)
		_check(_session_of(board).get_operator(wanted).dir == GameTypes.rotate_cw(before) and _session_of(board).get_operator(spared).dir == other,
			"level 27, the cursor on %s%s: R turns the Kin on %s and no other" % [str(case[0]), ", moved there" if case[2] else "", str(wanted)])
	await _free_board(board)
	# Level 14, wave 1: both Kins as stored and one more.
	_follow_save(14, 2)
	board = await _follow_board(14)
	board.call("close_dialog")
	_follow_start(board)
	_follow_tick(board, FollowPlan.duration(board.call("follow_steps_now")) + 0.1, FOLLOW_DT)
	var extra: Vector2i = Vector2i(0, 1)
	board.call("place_operator_at", extra, kin, GameTypes.DIR_RIGHT)
	board.call("play_solution_step")
	var needed: Vector2i = Vector2i(2, 2)
	board.call("rotate_operator_at", needed)
	for i: int in 3:
		board.call("rotate_operator_at", needed)
	board.call("_process", FOLLOW_DT)
	_check(board.call("follow_frame_cell") == extra and board.call("get_selected_cell") == needed,
		"level 14: the frame is on the Kin too many %s, %s was touched last" % [str(board.call("follow_frame_cell")), str(board.call("get_selected_cell"))])
	_key(KEY_X)
	await _frames(1)
	_check(_session_of(board).get_operator(extra) == null and _session_of(board).get_operator(needed) != null, "level 14: X takes the framed Kin away and leaves the one the wave needs")
	await _free_board(board)
	# A hint's frame, on a level without the demo.
	_follow_save(30, 0)
	_saves.call("record_result", 30, 100, 1)
	board = await _follow_board(30)
	board.call("play_solution_step")
	var ops: Array = _session_of(board).operators_placed()
	var wrong: Vector2i = (ops[0] as OperatorBase).pos
	board.call("rotate_operator_at", wrong)
	var last: Vector2i = NO_CELL
	for op: OperatorBase in ops:
		if op.pos != wrong:
			last = op.pos
	if last != NO_CELL:
		for i: int in 4:
			board.call("rotate_operator_at", last)
	for i: int in 3:
		if board.call("follow_frame_cell") != wrong:
			board.call("show_hint")
	_check(board.call("follow_frame_cell") == wrong, "level 30: the hint frames the Kin that was turned away (%s, %s)" % [str(board.call("follow_frame_cell")), str(wrong)])
	var stood: Vector2i = _session_of(board).get_operator(wrong).dir
	_key(KEY_R)
	await _frames(1)
	_check(_session_of(board).get_operator(wrong).dir == GameTypes.rotate_cw(stood), "level 30: R turns it")
	board.call("hide_hint")
	_check(last != NO_CELL, "level 30: wave 1 has two pieces")
	if last != NO_CELL:
		# No frame: the piece touched last while the keys are on it; none
		# with the cursor on an empty cell (A WALK AWAY); the other one once
		# the keys are on it.
		var empty: Vector2i = NO_CELL
		for x: int in _session_of(board).grid.size.x:
			for y: int in _session_of(board).grid.size.y:
				if _session_of(board).grid.is_free(Vector2i(x, y)):
					empty = Vector2i(x, y)
		await _walk(board, last)
		board.call("rotate_operator_at", last)
		for case: Array in [[last, last], [empty, NO_CELL], [wrong, wrong]] as Array[Array]:
			await _walk(board, case[0])
			var target: Vector2i = case[1]
			_check((board.call("cell_outline", last) == BoardMarks.OUTLINE_PIECE) == (target == last), "level 30, the cursor on %s: the piece touched last has its line only while R acts on it (%s)" % [str(case[0]), board.call("cell_outline", last)])
			if target == NO_CELL:
				var stand: Array[Vector2i] = [_session_of(board).get_operator(last).dir, _session_of(board).get_operator(wrong).dir]
				var said_from: int = _announced.size()
				_key(KEY_R)
				await _frames(1)
				var now: Array[Vector2i] = [_session_of(board).get_operator(last).dir, _session_of(board).get_operator(wrong).dir]
				_check(now == stand and _announced.slice(said_from) == PackedStringArray(["Move to a piece first, then press R."]),
					"level 30, no frame, the cursor on the empty cell %s: R turns no piece and says why (%s)" % [str(case[0]), str(_announced.slice(said_from))])
				continue
			stood = _session_of(board).get_operator(target).dir
			_key(KEY_R)
			await _frames(1)
			_check(_session_of(board).get_operator(target).dir == GameTypes.rotate_cw(stood), "level 30, no frame, the cursor on %s: R turns the piece on %s" % [str(case[0]), str(target)])
	_check_no_errors("the keys' piece")
	await _free_board(board)
	_saves.call("reset_progress")


## What a piece's description says of the turn and remove keys.
const KEYS_WORDS: String = "rotates it"


## THE KEYS' PIECE, one the keys walked to: R and X stay on it as long as the
## cursor does, press after press, also while the now frame stands on another
## (last review, 2026-12-25: the second R turned the framed piece, and R, X
## took that one away). X again on the cell it has just emptied takes no other
## piece, unless the step on screen asks for that one to leave its cell. With
## the focus off the board they act on no piece, and none is outlined for them.
func _test_walked_piece() -> void:
	print("")
	print("--- follow me: R and X stay on the piece the keys walked to ---")
	var kin: int = GameTypes.OpType.ADDER
	# Level 28, wave 2: both Kins turn, the frame is on the right one.
	_follow_save(28, 2)
	var board: Control = await _follow_board(28)
	board.call("close_dialog")
	_follow_start(board)
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	_follow_tick(board, 2.5)
	_follow_start(board)
	_follow_tick(board, FollowPlan.duration(board.call("follow_steps_now")) + 0.1, FOLLOW_DT)
	var here: Vector2i = Vector2i(1, 1)
	var framed: Vector2i = Vector2i(3, 1)
	var session: GameSession = _session_of(board)
	_check(board.call("follow_frame_cell") == framed, "level 28 wave 2: the frame is on the right Kin (%s)" % str(board.call("follow_frame_cell")))
	await _walk(board, here)
	var stands: Vector2i = session.get_operator(framed).dir
	for between: String in ["", "once more", "after Enter", "after the lesson"]:
		if between == "after Enter":
			_key(KEY_ENTER)
		elif between == "after the lesson":
			_key(KEY_T)
			await _frames(2)
			_check(bool(board.call("is_tutorial_open")), "level 28: T opens the lesson")
			board.call("close_dialog")
		await _frames(1)
		var before: Vector2i = session.get_operator(here).dir
		_key(KEY_R)
		await _frames(1)
		_check(session.get_operator(here).dir == GameTypes.rotate_cw(before) and session.get_operator(framed).dir == stands,
			"level 28, walked to %s: R turns it%s, not the framed one" % [str(here), "" if between.is_empty() else ", " + between])
	_key(KEY_X)
	await _frames(1)
	_check(session.get_operator(here) == null and session.get_operator(framed) != null, "level 28: X takes the one the cursor is on")
	_key(KEY_X)
	await _frames(1)
	_check(session.get_operator(framed) != null and board.call("follow_frame_cell") == framed, "level 28: X again takes nothing else")
	_check(_status_label_of(board).text == PlanLines.no_piece(KeyBindings.active().label(KeyBindings.REMOVE))[PlanLines.WHOLE], "level 28: and says what it needs ('%s')" % _status_label_of(board).text)
	_key(KEY_R)
	await _frames(1)
	_check(session.get_operator(framed).dir == GameTypes.rotate_cw(stands), "level 28: with no piece under the cursor R turns the framed one, as the line says")
	await _free_board(board)
	# Level 14, wave 1: two Kins too many, both to be taken away.
	_follow_save(14, 2)
	board = await _follow_board(14)
	board.call("close_dialog")
	_follow_start(board)
	_follow_tick(board, FollowPlan.duration(board.call("follow_steps_now")) + 0.1, FOLLOW_DT)
	session = _session_of(board)
	var extras: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, 2)]
	for pos: Vector2i in extras:
		board.call("place_operator_at", pos, kin, GameTypes.DIR_RIGHT)
	board.call("play_solution_step")
	board.call("_process", FOLLOW_DT)
	var first: Vector2i = board.call("follow_frame_cell")
	_check(extras.has(first), "level 14: the frame is on a Kin too many (%s)" % str(first))
	var second: Vector2i = extras[1] if first == extras[0] else extras[0]
	await _walk(board, second)
	_key(KEY_X)
	await _frames(1)
	_check(session.get_operator(second) == null and session.get_operator(first) != null, "level 14: X takes the one walked to")
	_key(KEY_X)
	await _frames(1)
	_check(session.get_operator(first) == null, "level 14: X again takes the framed one, which the step asks for")
	await _free_board(board)
	# Level 30, no frame: the piece touched last and the one walked to.
	_follow_save(30, 0)
	_saves.call("record_result", 30, 100, 1)
	board = await _follow_board(30)
	board.call("play_solution_step")
	session = _session_of(board)
	var ops: Array = session.operators_placed()
	_check(ops.size() == 2, "level 30: wave 1 has two pieces")
	var walked: Vector2i = (ops[0] as OperatorBase).pos
	var last: Vector2i = (ops[1] as OperatorBase).pos
	await _walk(board, last)
	board.call("rotate_operator_at", last)
	await _walk(board, walked)
	# The focus off the board: no piece is marked for the keys, and they act on
	# none (0.43.3: X took a piece with the focus on a tile of the tray).
	((board.find_child("HUD", true, false) as Hud).hint_button as Button).grab_focus()
	await _frames(1)
	_check(board.call("cell_outline", last) != BoardMarks.OUTLINE_PIECE and board.call("cell_outline", walked) != BoardMarks.OUTLINE_PIECE,
		"level 30, the focus on Hint: no piece has the current piece's line (%s, %s)" % [board.call("cell_outline", last), board.call("cell_outline", walked)])
	await _keys_refused(board, [[KEY_R, "R"], [KEY_X, "X"]], "level 30, the focus on Hint")
	await _walk(board, last)
	await _walk(board, walked)
	board.call("show_hint")
	_check(board.call("follow_frame_cell") == NO_CELL, "level 30: the hint's first press frames nothing")
	await _r_turns(board, walked, "level 30, under the first hint: R turns the piece walked to")
	await _walk(board, last)
	await _walk(board, walked)
	# A real click: the cursor goes where the pointer's piece is.
	_click(_cell_center(board, last))
	await _frames(1)
	_check(board.get("_cursor") == last, "level 30: a click on the other piece takes the cursor there (%s)" % str(board.get("_cursor")))
	await _r_turns(board, last, "level 30: after a click on the other piece R turns that one")
	_check_no_errors("the piece walked to")
	await _free_board(board)
	_saves.call("reset_progress")


## Level `n` under follow me, its second wave after the stored first one, the
## moves shown.
func _second_wave(n: int) -> Control:
	_follow_save(n, 2)
	var board: Control = await _follow_board(n)
	board.call("close_dialog")
	_follow_start(board)
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	_follow_tick(board, 2.5)
	_follow_start(board)
	_follow_tick(board, FollowPlan.duration(board.call("follow_steps_now")) + 0.1, FOLLOW_DT)
	return board


## THE KEYS' PIECE: what ends the keys' walk and what does not (closing review,
## 2026-12-25: a click on a piece counted as a walk to it when an arrow key had
## been pressed earlier in the wave), and a step that moves a piece done with
## keys alone.
func _test_walk_ends() -> void:
	print("")
	print("--- follow me: what ends the keys' walk; a move with keys ---")
	# Level 28, wave 2, the frame on the right Kin: a click on the other one is
	# no walk to it, wherever the arrows have been.
	var here: Vector2i = Vector2i(1, 1)
	var framed: Vector2i = Vector2i(3, 1)
	var board: Control = null
	# Nor is a touch there that the phone takes away.
	for case: Array in [[NO_CELL, false], [Vector2i(0, 0), false], [Vector2i(0, 0), true]] as Array[Array]:
		var walked: Vector2i = case[0]
		board = await _second_wave(28)
		var way: String = "level 28, a %s on the other Kin%s" % ["touch taken away" if case[1] else "click", "" if walked == NO_CELL else ", the arrows were on %s" % str(walked)]
		if walked != NO_CELL:
			await _walk(board, walked)
		if case[1]:
			_touch(true, _cell_center(board, here))
			await _frames(1)
			_drag(Finger.TAKEN)
			_touch(false, Finger.TAKEN)
		else:
			_click(_cell_center(board, here))
		await _frames(1)
		_check(board.call("follow_frame_cell") == framed and board.get("_cursor") == here, "%s: the frame stays on the first Kin (%s)" % [way, str(board.call("follow_frame_cell"))])
		_check(not _follow_cell_text(board, here).contains(KEYS_WORDS), "%s: its description does not claim the keys ('%s')" % [way, _follow_cell_text(board, here)])
		await _r_turns(board, framed, "%s: R turns the framed one" % way)
		await _free_board(board)
	# On the piece the arrows are on they leave the walk as it is, and what the
	# piece says of the keys is true all the while.
	for taken: bool in [false, true]:
		board = await _second_wave(28)
		var how: String = "level 28, the arrows are on %s, %s there" % [str(here), "a touch taken away" if taken else "a click"]
		await _walk(board, here)
		if taken:
			_touch(true, _cell_center(board, here))
			await _frames(1)
			_check(_follow_cell_text(board, here).contains(KEYS_WORDS) == (board.call("_edit_target") == here), "%s: what it says is true under the finger" % how)
			_drag(Finger.TAKEN)
			_touch(false, Finger.TAKEN)
		else:
			_click(_cell_center(board, here))
		await _frames(1)
		_check(_follow_cell_text(board, here).contains(KEYS_WORDS), "%s: it still names the keys ('%s')" % [how, _follow_cell_text(board, here)])
		await _r_turns(board, here, "%s: R turns it" % how)
		await _free_board(board)
	# A refusal and the notes do not end the walk.
	board = await _second_wave(28)
	await _walk(board, here)
	_key(KEY_1)
	await _frames(1)
	var last_act: Dictionary = (board.call("get_action_log") as ActionLog).events()[-1]
	_check(last_act["k"] == "refuse", "level 28: no Kin is left to pick (%s)" % str(last_act))
	await _r_turns(board, here, "level 28, walked to %s, after a refusal: R turns it" % str(here))
	board.call("_on_mistakes_toggled", true)
	await _r_turns(board, here, "level 28, after the notes' button: R turns it")
	await _free_board(board)
	# Level 30: a hint that frames another piece ends it.
	_follow_save(30, 0)
	_saves.call("record_result", 30, 100, 1)
	board = await _follow_board(30)
	board.call("play_solution_step")
	var ops: Array = _session_of(board).operators_placed()
	var wrong: Vector2i = (ops[0] as OperatorBase).pos
	var right: Vector2i = (ops[1] as OperatorBase).pos
	board.call("rotate_operator_at", wrong)
	await _walk(board, wrong)
	await _walk(board, right)
	_check(_follow_cell_text(board, right).contains(KEYS_WORDS), "level 30: the piece walked to names the keys")
	for i: int in 3:
		if board.call("follow_frame_cell") != wrong:
			board.call("show_hint")
	_check(board.call("follow_frame_cell") == wrong and not _follow_cell_text(board, right).contains(KEYS_WORDS), "level 30: not any more once a hint frames the other one ('%s')" % _follow_cell_text(board, right))
	await _r_turns(board, wrong, "level 30, under the hint's frame: R turns that one")
	await _free_board(board)
	# Level 14, wave 2: the framed Kin moves. X takes it, Enter puts it down in
	# the framed cell: the step is done with keys alone, also right after X
	# has taken the other Kin away.
	for other_first: bool in [false, true]:
		board = await _second_wave(14)
		var session: GameSession = _session_of(board)
		var from: Vector2i = Vector2i(2, 2)
		var other: Vector2i = Vector2i(2, 0)
		var how: String = "level 14 wave 2, a move with keys%s" % (", X on the other Kin first" if other_first else "")
		_check(board.call("follow_frame_cell") == from, "%s: the frame is on the Kin that moves (%s)" % [how, str(board.call("follow_frame_cell"))])
		if other_first:
			await _walk(board, other)
			_key(KEY_X)
			await _frames(1)
			_check(session.get_operator(other) == null and session.get_operator(from) != null, "%s: the first X takes the one walked to" % how)
		_key(KEY_X)
		await _frames(1)
		var to: Vector2i = board.call("follow_frame_cell")
		_check(session.get_operator(from) == null and to != NO_CELL and to != from and session.grid.is_free(to), "%s: X takes the framed one, the frame goes to an empty cell (%s)" % [how, str(to)])
		await _walk(board, to)
		_key(KEY_ENTER)
		await _frames(1)
		_check(session.get_operator(to) != null, "%s: Enter puts it down there" % how)
		await _free_board(board)
	# The frame on the other Kin: Enter places one where the arrows are, and R
	# turns the framed one from then on: the line says so (THE LINES STAY TRUE).
	board = await _second_wave(27)
	await _arrows_to(board, Vector2i(1, 2))
	await _arrows_to(board, Vector2i(1, 1))
	_key(KEY_ENTER)
	await _frames(1)
	_check(board.call("follow_frame_cell") == Vector2i(3, 1) and _names_key(_status_whole(board), "R") and _names_key(_status_label_of(board).accessibility_name, "R"),
		"level 27, Enter after the arrows: the line of the framed Kin names R ('%s', '%s')" % [_status_whole(board), _status_label_of(board).accessibility_name])
	_check_keys_line(board, "level 27, Enter after the arrows")
	await _r_turns(board, Vector2i(3, 1), "level 27, Enter after the arrows: R turns the framed one")
	await _free_board(board)
	# A hint put away: the frame is back on the first Kin, and the other one,
	# under the cursor, does not claim the keys.
	board = await _second_wave(28)
	_click(_cell_center(board, here))
	await _frames(1)
	_key(KEY_H)
	await _frames(1)
	_check(board.call("follow_frame_cell") == NO_CELL and _follow_cell_text(board, here).contains(KEYS_WORDS), "level 28: the first hint press frames nothing, the cursor's Kin names the keys")
	_key(KEY_ESCAPE)
	await _frames(1)
	_check(board.call("follow_frame_cell") == framed and not _follow_cell_text(board, here).contains(KEYS_WORDS),
		"level 28, the hint put away: the cursor's Kin does not claim the keys the framed one has ('%s')" % _follow_cell_text(board, here))
	await _r_turns(board, framed, "level 28, the hint put away: R turns the framed one")
	await _free_board(board)
	# Tab from a piece the arrows walked to: off the board the keys act on the
	# framed one, and its line names them again.
	board = await _second_wave(28)
	await _walk(board, here)
	_check(not _names_key(_status_label_of(board).accessibility_name, "R"), "level 28, walked to the other Kin: the framed one's line leaves R out ('%s')" % _status_label_of(board).accessibility_name)
	var quiet: int = _announced.size()
	((board.find_child("HUD", true, false) as Hud).hint_button as Button).grab_focus()
	await _frames(1)
	_check(board.call("follow_frame_cell") == framed and _names_key(_status_label_of(board).accessibility_name, "R"), "level 28, the focus on Hint: the framed Kin's line names R ('%s')" % _status_label_of(board).accessibility_name)
	_check(_announced.size() == quiet, "level 28, the focus on Hint: without a word said (%s)" % str(_announced.slice(quiet)))
	await _r_turns(board, framed, "level 28, the focus on Hint: R turns the framed one")
	await _free_board(board)
	# The demo's start says every step. X takes the framed piece, the first
	# step's, so a removal that comes later does not name it: a Kin too many
	# alone, then two while a stored one is missing (a move comes first).
	for extras: Array in [[Vector2i(0, 1)], [Vector2i(0, 1), Vector2i(0, 2)]] as Array[Array]:
		_follow_save(14, 2)
		board = await _follow_board(14)
		board.call("close_dialog")
		for pos: Vector2i in extras:
			_session_of(board).place_operator(GameTypes.OpType.ADDER, pos, GameTypes.DIR_RIGHT)
		for piece: Dictionary in HintPlanner.target_arrangement(board.get("level"), 0):
			_session_of(board).place_operator(piece["type"], piece["pos"], piece["dir"])
		var from: int = _announced.size()
		_follow_start(board)
		var kinds: Array = (board.call("follow_steps_now") as Array).map(func(step: Dictionary) -> StringName: return step["kind"])
		var said: String = " ".join(_follow_said(from))
		var first: bool = extras.size() == 1
		_check(kinds == ([FollowPlan.KIND_REMOVE] if first else [FollowPlan.KIND_MOVE, FollowPlan.KIND_REMOVE]), "level 14, %d Kin(s) too many: the steps (%s)" % [extras.size(), str(kinds)])
		_check(said.contains("Remove the Kin on ") and _names_key(said, KeyBindings.active().label(KeyBindings.REMOVE)) == first,
			"level 14: the removal %s ('%s')" % ["comes first and names X" if first else "comes later and leaves X out", said])
		await _free_board(board)
	_check_no_errors("the end of the walk")
	_saves.call("reset_progress")


## Presses R: the piece on `pos` turns and no other.
func _r_turns(board: Control, pos: Vector2i, what: String) -> void:
	var before: Dictionary = {}
	for op: OperatorBase in _session_of(board).operators_placed():
		before[op.pos] = op.dir
	_key(KEY_R)
	await _frames(1)
	var turned: Array[Vector2i] = []
	for op: OperatorBase in _session_of(board).operators_placed():
		if before.get(op.pos) != op.dir:
			turned.append(op.pos)
	_check(turned == ([pos] as Array[Vector2i]) and _session_of(board).get_operator(pos).dir == GameTypes.rotate_cw(before[pos]), "%s (%s)" % [what, str(turned)])


## FOLLOW ME ends where the board wins: on the last wave the marks, the notes
## and the now frame go with the line that says to send it, also when a piece
## too many stands there. The bright frame stayed on that piece, under "Now tap
## the Observer to send the streams." (fourth review, 2026-12-24.)
func _test_follow_ends_ready() -> void:
	print("")
	print("--- follow me: no mark on a board that wins ---")
	var looked: int = 0
	for n: int in [4, 5, 6, 8, 9, 14, 19, 24] as Array[int]:
		_follow_save(n, 2)
		var board: Control = await _follow_board(n)
		board.call("close_dialog")
		var session: GameSession = _session_of(board)
		while session.turn_index + 1 < session.turns_total:
			board.call("play_solution_step")
			board.call("start_pulse")
			board.call("skip_replay")
			_follow_tick(board, 2.5)
		_follow_start(board)
		_follow_tick(board, FollowPlan.duration(board.call("follow_steps_now")) + 0.1, FOLLOW_DT)
		_check(board.call("follow_active") and not (board.call("follow_marks_now") as Array).is_empty(), "level %d: the marks show" % n)
		board.call("play_solution_step")
		_check(bool(board.call("board_ready")), "level %d: the stored board is ready" % n)
		# One piece more that changes nothing, where one fits.
		var spare: Vector2i = NO_CELL
		for y: int in session.grid.size.y:
			for x: int in session.grid.size.x:
				var at: Vector2i = Vector2i(x, y)
				if spare != NO_CELL or not session.can_place(GameTypes.OpType.ADDER, at):
					continue
				board.call("place_operator_at", at, GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT)
				if bool(board.call("board_ready")):
					spare = at
				else:
					board.call("remove_operator_at", at)
		if spare != NO_CELL:
			looked += 1
			board.call("_process", FOLLOW_DT)
			_check((board.call("follow_marks_now") as Array).is_empty() and board.call("follow_frame_cell") == NO_CELL and _follow_noted(board).is_empty(),
				"level %d, a Kin too many on %s: no mark, no frame, no note (%s, %s, %s)" % [n, str(spare), str(board.call("follow_marks_now")), str(board.call("follow_frame_cell")), str(_follow_noted(board))])
			_check(_says_ready(board), "level %d: the line says to send it ('%s')" % [n, _status_label_of(board).text])
			# A board that wins no more has them again.
			board.call("rotate_operator_at", (_session_of(board).operators_placed().filter(func(op: OperatorBase) -> bool: return op.pos != spare)[0] as OperatorBase).pos)
			if not bool(board.call("board_ready")):
				_check(not (board.call("follow_marks_now") as Array).is_empty() and board.call("follow_frame_cell") != NO_CELL, "level %d: turned away, the marks are back" % n)
		await _free_board(board)
	_check(looked >= 5, "a piece too many fits on most of them (%d)" % looked)
	_check_no_errors("the marks of a board that wins")
	_saves.call("reset_progress")


## Follow me on a first visit (spec 15.30 amended 2026-12-12, owner): on a
## fresh save levels 1, 11, 13, the countdown step 14 and the teaching
## levels 29 and 35 open their
## tutorial, and when it closes the demo plays every wave; the pass repeats
## each wave's steps as the player does, by THE TAP CYCLE (2026-12-17: a tap
## on the framed cell places the armed type facing right, a drag moves, then
## a tap per turn, the tap on up clearing the cell and the next placing it
## again), to the ready line, pulses and wins with no hint. A practice
## level (15) shows no demo on its first visit, and a teaching level with a
## finished try (35, won) none either. The first stretch (2-10) has no
## first-visit demo (Task 6.4): _test_follow_first_stretch().
func _test_follow_first_visit() -> void:
	print("")
	print("--- follow me on a first visit: levels 1, 11-13 and the teaching levels (spec 15.30, 2026-12-12) ---")
	var stamina_before: Variant = _levels.get("rewind_stamina")
	# 1, 11 and 13 have no countdown and so no Pulse; 14 is the countdown
	# step, whose guide hold comes first on wave 1 (first world Part A).
	for n: int in [1, 11, 13, 14, 29, 35]:
		_levels.set("rewind_stamina", RewindStamina.new())
		_saves.call("reset_progress")
		_saves.call("reset_tutorials")
		var board: Control = await _follow_board(n)
		var session: GameSession = _session_of(board)
		var pacer: WavePacer = board.get_node("WavePacer") as WavePacer
		var status: Label = _status_label_of(board)
		_check(board.call("is_tutorial_open"), "level %d, first visit: the tutorial opens first" % n)
		_follow_start(board)
		_check(not board.call("follow_hold") and (board.call("follow_steps_now") as Array).is_empty(),
			"level %d, first visit: no demo plays behind the tutorial" % n)
		board.call("close_dialog")
		_check(board.call("follow_active"), "level %d, first visit: the demo is on" % n)
		var wave: int = 0
		while not session.is_finished and wave < 6:
			var guard: int = 0
			while float(board.get("_banner_left")) > 0.0 and guard < 200:
				guard += 1
				board.call("_process", 0.1)
			var from: int = _announced.size()
			_follow_start(board)
			var steps: Array = board.call("follow_steps_now")
			# The countdown step's guide hold comes first (WavePacer asks it
			# before the demo's), until the first placement.
			var held_by: StringName = WavePacer.HOLD_GUIDE if n == GameTypes.FIRST_COUNTDOWN_LEVEL and wave == 0 else WavePacer.HOLD_FOLLOW
			_check(board.call("follow_hold") and pacer.hold_reason() == held_by and not steps.is_empty() and _follow_said(from).size() == 1,
				"level %d wave %d: the demo plays (%d steps), the clock is held ('%s') and it is announced once (%s)" % [n, wave + 1, steps.size(), pacer.hold_reason(), _follow_said(from)])
			if n == 1 and wave == 0:
				_check(board.call("guide_cell") == steps[0]["pos"], "level 1: the guide glow and the demo's first step are on one cell (%s)" % [board.call("guide_cell")])
			_follow_tick(board, FollowPlan.duration(steps) + 0.1, FOLLOW_DT)
			_check(not board.call("follow_hold"), "level %d wave %d: the animation ends and releases the clock" % [n, wave + 1])
			if wave > 0:
				# THE NOW FRAME does not need the focus: Pulse has it (or, with
				# no Pulse, the Observer the player tapped), and the frame the
				# guide line names is drawn on the first step's cell.
				var pulse_now: Button = board.get_node("HUD").get("pulse_button") as Button
				var owner_now: Control = board.get_viewport().gui_get_focus_owner()
				var frame_now: Dictionary = board.call("follow_frame")
				if pulse_now != null and pulse_now.is_visible_in_tree():
					_check(owner_now == pulse_now and board.call("_focused_cell") == Vector2i(-1, -1) and frame_now["cell"] == steps[0]["from"] and float(frame_now["level"]) > 0.0,
						"level %d wave %d: with Pulse focused the frame is on %s (%s, focus on %s)" % [n, wave + 1, steps[0]["from"], frame_now, _focus_name(board)])
				else:
					# No Pulse: the player tapped the Observer, a grid cell, so
					# the cursor (and the focus) starts on the wave's first step.
					_check(board.call("_focused_cell") == steps[0]["from"] and frame_now["cell"] == steps[0]["from"] and float(frame_now["level"]) > 0.0,
						"level %d wave %d: no Pulse, the cursor went from the tapped Observer to %s and the frame is on it (%s, focus on %s)" % [n, wave + 1, steps[0]["from"], frame_now, _focus_name(board)])
			# THE CUE FIRST: a teaching level's cue stays while the demo plays
			# and gives way to the guide line when it ends.
			_check(not board.call("is_cue_shown"), "level %d wave %d: after the demo no cue is left on the status line ('%s')" % [n, wave + 1, status.text])
			# TILE FIRST: the framed cell is the brightest thing on the board.
			# Tapped with nothing in hand it does nothing yet, and the line
			# goes on naming the piece that comes first.
			if wave == 0 and steps[0]["kind"] == FollowPlan.KIND_PLACE and int(board.call("get_armed_operator")) < 0 and not board.call("is_upright_line_shown"):
				var asks: String = status.text
				board.call("_activate_cell", steps[0]["pos"])
				_check(session.get_operator(steps[0]["pos"]) == null and asks.begins_with("Follow me:") and status.text == asks,
					"level %d: a tap on the framed cell with nothing in hand leaves the guide line ('%s' -> '%s')" % [n, asks, status.text])
			for step: Dictionary in steps:
				var pos: Vector2i = step["pos"]
				var done: bool = true
				if not board.call("is_upright_line_shown"):
					var guide: String = _guide_line(board, step)
					_check(status.text == guide and status.accessibility_name.begins_with("Follow me. "),
						"level %d wave %d: the guide line before %s on %s ('%s', expected '%s')" % [n, wave + 1, step["kind"], pos, status.text, guide])
				# The frame the line names is on the step's cell, whatever has
				# the focus: from wave 2 on the player's last tap was Pulse.
				board.call("_process", FOLLOW_DT)
				var frame: Dictionary = board.call("follow_frame")
				_check(board.call("follow_frame_cell") == step["from"] and board.call("follow_guide_cell") == step["from"] and frame["cell"] == step["from"] and float(frame["level"]) > 0.0,
					"level %d wave %d: the frame is drawn on the step's cell %s (%s, focus on %s)" % [n, wave + 1, step["from"], frame, _focus_name(board)])
				# TILE FIRST: the tray frames the tile the line asks for, and
				# only then: a piece in hand goes straight to the framed cell.
				var tile: int = int(step["type"]) if step["kind"] == FollowPlan.KIND_PLACE and int(board.call("get_armed_operator")) != int(step["type"]) else -1
				_check(int(board.call("wanted_tile")) == tile and int((board.get_node("HUD").get("operator_tray") as Control).call("wanted")) == tile,
					"level %d wave %d: the tray frames the tile that comes first (%d; %d)" % [n, wave + 1, tile, int(board.call("wanted_tile"))])
				# No count plate on the framed cell (KEEP OFF).
				for badge: Dictionary in board.call("stream_badges_now"):
					var plate: Vector2 = badge["at"]
					var touches: bool = Rect2(Vector2(step["from"]), Vector2.ONE).grow(0.01).has_point(plate)
					_check(not touches, "level %d wave %d: no count plate on the framed cell %s (%s)" % [n, wave + 1, step["from"], plate])
				# THE TAP CYCLE: a tap on an empty cell places the armed type,
				# so the step's type is armed from the tray first (arm_operator()
				# of the armed type would disarm it), also before the tap that
				# places again after a clear.
				if step["kind"] == FollowPlan.KIND_PLACE:
					_follow_arm(board, int(step["type"]))
					_check(int(board.call("wanted_tile")) == -1, "level %d wave %d: in hand, the tile's frame goes" % [n, wave + 1])
					board.call("_activate_cell", pos)
					done = _session_of(board).get_operator(pos) != null
				elif step["kind"] == FollowPlan.KIND_MOVE:
					done = board.call("move_operator_to", step["from"], pos)
				for i: int in int(step["taps"]):
					if _session_of(board).get_operator(pos) == null:
						_follow_arm(board, int(step["type"]))
					board.call("_activate_cell", pos)
				var now_op: OperatorBase = _session_of(board).get_operator(pos)
				if step["kind"] == FollowPlan.KIND_REMOVE:
					done = done and now_op == null
				else:
					done = done and now_op != null and now_op.type == int(step["type"]) and now_op.dir == step["dir"]
				_check(done, "level %d wave %d: the player repeats %s on %s with %d taps" % [n, wave + 1, step["kind"], pos, int(step["taps"])])
			_check(board.call("follow_ready") and _says_ready(board),
				"level %d wave %d: the board is the stored wave, the ready line ('%s')" % [n, wave + 1, status.text])
			_check(board.call("start_pulse"), "level %d wave %d: pulsed" % [n, wave + 1])
			_check(board.call("follow_frame_cell") == Vector2i(-1, -1), "level %d wave %d: no frame during the replay" % [n, wave + 1])
			board.call("skip_replay")
			# The player's tap was on Pulse: Pulse keeps the focus. With no
			# Pulse (no countdown) it was on the Observer's cell.
			var pulse: Button = board.get_node("HUD").get("pulse_button") as Button
			if pulse != null and pulse.is_visible_in_tree():
				pulse.grab_focus()
			else:
				var tapped: Control = (board.get("_cells") as Dictionary).get((board.get("level") as LevelData).collectors[0].pos) as Control
				if tapped != null:
					tapped.grab_focus()
			_follow_tick(board, 0.5)
			wave += 1
		_check(session.is_finished and session.outcome == &"win" and int(session.hints_used) == 0,
			"level %d, first visit: won by following every wave (%s, %d waves, %d hints)" % [n, session.outcome, wave, int(session.hints_used)])
		await _free_board(board)
	# The first finished try ends the first visit: level 35 (just won,
	# past level 28) shows no demo on its next visit.
	_check(int(_saves.call("get_attempts", 35)) == 1, "level 35 has its one finished try")
	_saves.call("mark_all_tutorials_seen")
	var again: Control = await _follow_board(35)
	_follow_start(again)
	_check(not again.call("follow_active") and not again.call("follow_hold"), "level 35 after a finished try: no demo")
	await _free_board(again)
	# A practice level: its tutorial opens on the first visit, no demo.
	_saves.call("reset_progress")
	_saves.call("reset_tutorials")
	var practice: Control = await _follow_board(15)
	_check(practice.call("is_tutorial_open"), "level 15, first visit: the tutorial opens")
	practice.call("close_dialog")
	_follow_start(practice)
	_follow_tick(practice, 0.5)
	_check(not practice.call("follow_active") and not practice.call("follow_hold") and (practice.call("follow_marks_now") as Array).is_empty(),
		"level 15 (practice), first visit: no demo")
	await _free_board(practice)
	_saves.call("reset_progress")
	_levels.set("rewind_stamina", stamina_before)


## The first stretch's board for the pass below: level 3 (Full Circle, one
## Kin, one wave, stars by pieces). The Kin on [2,0] facing down gives the
## Observer 1 of the 2 it asks for: a miss.
const STRETCH_LEVEL: int = 3
const STRETCH_MISS_CELL: Vector2i = Vector2i(2, 0)


## Plays one miss on the first stretch board `board` (the Kin facing down on
## STRETCH_MISS_CELL, kept after a miss), then runs the end banner's time out.
func _stretch_miss(board: Control) -> void:
	if _session_of(board).get_operator(STRETCH_MISS_CELL) == null:
		board.call("place_operator_at", STRETCH_MISS_CELL, GameTypes.OpType.ADDER, GameTypes.DIR_DOWN)
	board.call("start_pulse")
	board.call("skip_replay")
	var guard: int = 0
	while board.call("is_ending") and guard < 100:
		guard += 1
		board.call("_process", 0.05)


## The first stretch (first world design Part I, Task 6.4) on level 3: the
## first visit opens no tutorial and plays no demo (the demo plays the
## stored best line, the 3-star answer), and the cue is on the status line.
## One miss shows no demo; the second miss of the visit starts it once
## (Task 5.4), also with a Restart between them, and the Tutorial pill
## still opens the tutorial. The next fresh
## start, with those two finished misses, opens the tutorial once (after
## fails) and the demo follows (TutorialPolicy.FAILS_TO_FOLLOW_STRETCH);
## with one finished miss a fresh start shows the cue and no demo.
func _test_follow_first_stretch() -> void:
	print("")
	print("--- the first stretch: level %d opens on the board, help after misses (Task 6.4) ---" % STRETCH_LEVEL)
	var stamina_before: Variant = _levels.get("rewind_stamina")
	_levels.set("rewind_stamina", RewindStamina.new())
	_saves.call("reset_progress")
	_saves.call("reset_tutorials")
	var n: int = STRETCH_LEVEL
	_check(TutorialPolicyScript.is_first_stretch(n), "level %d is on the first stretch" % n)
	var from: int = _announced.size()
	var board: Control = await _follow_board(n)
	var level: LevelData = board.get("level")
	_check(not board.call("is_dialog_open") and not board.call("is_tutorial_open") and not _saves.call("tutorial_seen", n),
		"level %d, first visit: no tutorial opens (and none is marked seen)" % n)
	_check(level.has_cue() and board.call("is_cue_shown") and board.call("cue_text") == level.cue,
		"level %d, first visit: the cue is on the status line ('%s')" % [n, board.call("cue_text")])
	_follow_start(board)
	_follow_tick(board, 0.5)
	_check(not board.call("follow_active") and not board.call("follow_hold") and (board.call("follow_marks_now") as Array).is_empty() and _follow_said(from).is_empty(),
		"level %d, first visit: no demo, no marks, nothing said" % n)
	# One miss: no demo yet.
	await _stretch_miss(board)
	_check(int(board.call("misses_this_visit")) == 1 and int(_saves.call("get_fails", n)) == 1 and not board.call("follow_active"),
		"level %d, one miss: no demo (%d misses, %d fails)" % [n, int(board.call("misses_this_visit")), int(_saves.call("get_fails", n))])
	_check(_status_whole(board).begins_with("1 of 2: one short."), "level %d, one miss: the miss line ('%s')" % [n, _status_whole(board)])
	# A Restart between the two misses keeps the visit's count (final review
	# BT-3): the second miss after it still turns the demo on, once.
	_check(board.call("restart_level") and int(board.call("misses_this_visit")) == 1 and not board.call("follow_active"),
		"level %d, a Restart after one miss: still one miss this visit, no demo (%d)" % [n, int(board.call("misses_this_visit"))])
	await _frames(1)
	_check(_session_of(board).grid.operator_count() == 0 and not _status_whole(board).contains("short."),
		"level %d, the Restart: an empty board, no miss line ('%s')" % [n, _status_whole(board)])
	# The second miss of the visit: the demo starts, once.
	from = _announced.size()
	await _stretch_miss(board)
	_check(int(board.call("misses_this_visit")) == 2 and board.call("follow_active"),
		"level %d, two misses: the demo is on (%d misses)" % [n, int(board.call("misses_this_visit"))])
	# The miss line is read first (RETRY, MISS_READ_SEC).
	_follow_tick(board, GameBoardScript.MISS_READ_SEC, FOLLOW_DT)
	_follow_start(board)
	var steps: Array = board.call("follow_steps_now")
	_check(board.call("follow_hold") and not steps.is_empty() and _follow_said(from).size() == 1,
		"level %d, two misses: the demo plays (%d steps) and is announced once (%s)" % [n, steps.size(), _follow_said(from)])
	_follow_tick(board, FollowPlan.duration(steps) + 0.1, FOLLOW_DT)
	_check(not board.call("follow_hold"), "level %d: the demo ends" % n)
	_follow_tick(board, 2.0)
	_check(not board.call("follow_hold") and _follow_said(from).size() == 1, "level %d: it plays once (%d announcements)" % [n, _follow_said(from).size()])
	# The Tutorial pill still opens the tutorial on request.
	var pill: Button = board.get_node("HUD").get("tutorial_button") as Button
	_check(pill != null and pill.is_visible_in_tree() and not pill.disabled, "level %d: the Tutorial pill is there" % n)
	if pill != null:
		pill.emit_signal(&"pressed")
		await _frames(1)
	_check(board.call("is_tutorial_open") and _saves.call("tutorial_seen", n), "level %d: the Tutorial pill opens the tutorial" % n)
	board.call("close_dialog")
	_check_no_errors("in the first stretch pass, first visit")
	await _free_board(board)
	# The next fresh start after two finished misses: the tutorial opens once
	# (after fails), and the demo follows it.
	from = _announced.size()
	board = await _follow_board(n)
	_check(board.call("is_tutorial_open") and _saves.call("tutorial_popped", n) and _status_label_of(board).text == "Here is how this level works.",
		"level %d, two fails: the next fresh start opens the tutorial once ('%s')" % [n, _status_label_of(board).text])
	board.call("close_dialog")
	_check(board.call("follow_active"), "level %d, two fails: the demo is on at the fresh start" % n)
	_follow_start(board)
	_check(board.call("follow_hold") and _follow_said(from).size() == 1, "level %d, two fails: the demo plays (%s)" % [n, _follow_said(from)])
	await _free_board(board)
	# One finished miss: the next fresh start shows the cue, no tutorial, no demo.
	_follow_save(n, 1, false)
	from = _announced.size()
	board = await _follow_board(n)
	_check(not board.call("is_dialog_open") and board.call("is_cue_shown") and not board.call("follow_active"),
		"level %d, one fail: the fresh start shows the cue, no tutorial, no demo" % n)
	_follow_start(board)
	_check(not board.call("follow_hold") and _follow_said(from).is_empty(), "level %d, one fail: nothing plays" % n)
	_check_no_errors("in the first stretch pass")
	await _free_board(board)
	_saves.call("reset_progress")
	_levels.set("rewind_stamina", stamina_before)


## The HUD's Tutorial pill (spec 15.30): next to Hint, it opens the
## tutorial while planning and is disabled during a replay; on level 57 it
## reaches the Waiting Observers step (5 of 6, the waiting_trail demo).
func _test_tutorial_pill() -> void:
	print("")
	print("--- the Tutorial pill (spec 15.30) ---")
	var board: Control = _make_board({"level_number": 41})
	await _frames(3)
	var hud: Control = board.get_node("HUD")
	var pill: Button = hud.get("tutorial_button") as Button
	var hint: Button = hud.get("hint_button") as Button
	_check(pill != null and pill.name == "TutorialButton" and pill.is_visible_in_tree() and HudIcons.icon_of(pill) == &"tutorial" and pill.tooltip_text.begins_with("Tutorial: "),
		"level 41: the HUD shows the Tutorial pill (an icon named in its tooltip)")
	if pill == null:
		await _free_board(board)
		return
	_check(pill.get_parent() == hint.get_parent() and pill.get_index() == hint.get_index() + 1,
		"level 41: the pill sits right after Hint in the control row (%s)" % pill.get_parent().name)
	_check(not pill.disabled and pill.accessibility_description.contains("Shortcut: T."),
		"level 41: the pill is enabled while planning and names its key ('%s')" % pill.accessibility_description)
	_check(not board.call("is_dialog_open"), "level 41: no tutorial before the press")
	pill.emit_signal(&"pressed")
	await _frames(1)
	_check(board.call("is_tutorial_open"), "level 41: the pill opens the tutorial")
	var log: ActionLog = board.call("get_action_log")
	_check(log.has_player_action(), "level 41: opening it with the pill is a player action")
	board.call("close_dialog")
	await _frames(1)
	board.call("play_solution_step")
	board.call("start_pulse")
	_check(board.call("is_replaying") and pill.disabled, "level 41: the pill is disabled during the replay")
	# A real click on the disabled pill (touch has no tooltip): the board says why.
	_click(pill.get_global_rect().get_center())
	await _frames(1)
	_check(not board.call("is_tutorial_open"), "level 41: a click during the replay opens nothing")
	_check(_status_label_of(board).text == "The tutorial opens while you plan a wave.",
		"level 41: a click on the disabled pill says why ('%s')" % _status_label_of(board).text)
	board.call("skip_replay")
	await _frames(1)
	_check(not pill.disabled, "level 41: the pill is enabled again while the next wave is planned")
	await _free_board(board)
	# Level 57: the lesson of the waiting Observer opens it.
	board = _make_board({"level_number": 57})
	await _frames(3)
	hud = board.get_node("HUD")
	pill = hud.get("tutorial_button") as Button
	pill.emit_signal(&"pressed")
	await _frames(1)
	var player: Control = _tutorial_of(board)
	_check(board.call("is_tutorial_open") and int(player.call("step_count")) == 3, "level 57: the pill opens the three-step tutorial")
	var level: LevelData = board.get("level") as LevelData
	var step: TutorialData.Step = level.tutorial.steps[0]
	_check(int(player.call("step_index")) == 0 and step.demo != null and (step.demo.level as LevelData).has_waiting(),
		"level 57: step 1 of 3 is the waiting Observer's demo")
	board.call("close_dialog")
	await _free_board(board)
	# A level with an intro and no steps: the pill is there and opens the intro.
	board = _make_board({"level_number": 41})
	await _frames(3)
	level = board.get("level") as LevelData
	level.tutorial.steps.clear()
	_check(bool(board.call("has_tutorial_content")), "intro only: the level still has tutorial content")
	board.call("request_tutorial")
	await _frames(1)
	_check(board.call("is_dialog_open") and not board.call("is_tutorial_open"),
		"intro only: the request opens the intro panel")
	_check(_status_label_of(board).text != "This level has no tutorial.", "intro only: no 'no tutorial' refusal")
	board.call("close_dialog")
	# On a first visit it opens before the board, so the goal waits for it.
	_saves.call("reset_tutorials")
	board.set("_goal_due", true)
	var goal: String = _goal_line(_session_of(board))
	var from: int = _announced.size()
	board.call("_start_by_policy")
	_check(board.call("is_dialog_open") and not _announced.slice(from).has(goal), "intro only: a first visit opens it, with no goal over it")
	(board.get("_dialog_button") as Button).pressed.emit()
	_check(not board.call("is_dialog_open") and _announced.slice(from).count(goal) == 1, "intro only: the goal is said as it closes (%s)" % str(_announced.slice(from)))
	_saves.call("mark_all_tutorials_seen")
	_check_no_errors("with the Tutorial pill")
	await _free_board(board)


func _test_tutorials() -> void:
	var first: int = 0
	var with_gauge: int = 0
	var count: int = _levels.call("get_level_count")
	for n: int in range(1, count + 1):
		if not _levels.call("has_level", n):
			continue
		var level: LevelData = _levels.call("load_level", n)
		if level == null or not level.tutorial.has_steps():
			continue
		if first == 0:
			first = n
		if with_gauge == 0 and _has_gauge_demo(level):
			with_gauge = n
		await _walk_tutorial(n, false)
		await _walk_tutorial(n, true)
	_check(first > 0, "at least one level has a tutorial")
	if first == 0:
		return
	await _test_tutorial_controls(first)
	await _test_tutorial_reopen(RESUME_LEVEL)
	await _test_tutorial_large_text(first)
	await _test_tutorial_looks()
	_check(with_gauge > 0, "a tutorial demo shows the chaos gauge")
	if with_gauge > 0 and with_gauge != first:
		await _test_tutorial_large_text(with_gauge)


## Plan T9: the stage shows what operators do, through the board's own
## ReplayLooks (see the header).
func _test_tutorial_looks() -> void:
	var found: int = 0
	var found_step: int = -1
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if not _levels.call("has_level", n):
			continue
		var level: LevelData = _levels.call("load_level", n)
		if level == null or not level.tutorial.has_steps():
			continue
		for i: int in level.tutorial.steps.size():
			var step: TutorialData.Step = level.tutorial.steps[i]
			if step.demo == null or found > 0:
				continue
			var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
			for beat: TutorialDemo.Beat in run.beats:
				if beat.result == null:
					continue
				for event: Dictionary in beat.result.events_of(&"operate"):
					if event["kind"] == GameTypes.KIND_MERGE:
						found = n
						found_step = i
		if found > 0:
			break
	_check(found > 0, "a tutorial demo merges particles (level %d, step %d)" % [found, found_step + 1])
	if found <= 0:
		return
	for contrast: bool in [false, true]:
		var label: String = "level %d step %d%s" % [found, found_step + 1, ", high contrast" if contrast else ""]
		print("")
		print("--- tutorial stage, what operators show: %s ---" % label)
		_set_setting("high_contrast_mode", &"high_contrast", contrast)
		var board: Control = _make_board({"level_number": found})
		await _frames(3)
		await _open_tutorial_by_key(board)
		var player: Control = _tutorial_of(board)
		for i: int in found_step:
			player.call("finish_animation")
			player.call("next")
			await _frames(1)
		var stage: Control = player.call("get_stage")
		var spawner: ParticleSpawner = stage.get_node("Board/Particles") as ParticleSpawner
		var lights: Dictionary[StringName, bool] = {}
		var unlisted: Dictionary[StringName, bool] = {}
		var changed: bool = false
		var signed: bool = false
		var over: bool = false
		var deadline: int = Time.get_ticks_msec() + 30000
		await _frames(2)
		_check(player.call("is_animating"), "%s: the step animates" % label)
		while player.call("is_animating") and Time.get_ticks_msec() < deadline:
			for kind: StringName in OPERATOR_EFFECTS:
				if not spawner.effects_of(kind).is_empty():
					lights[kind] = true
			for kind: StringName in [&"merge", &"shatter", &"ping", &"shards"]:
				if not spawner.effects_of(kind).is_empty():
					unlisted[kind] = true
			if not spawner.signs().is_empty():
				signed = true
			for particle: Particle in spawner.all_particles():
				if not particle.look_is_neutral():
					changed = true
				if particle.shown_density > particle.density:
					over = true
			await process_frame
		_check(not player.call("is_animating"), "%s: the animation ends by itself" % label)
		_check(changed, "%s: a bead shows what the operator does" % label)
		_check(not over, "%s: no digit above the real density" % label)
		_check(signed, "%s: the operator's sign is drawn over the bead in its glass" % label)
		_check(unlisted.is_empty(), "%s: none of the old effects plays %s" % [label, unlisted.keys()])
		if contrast:
			_check(lights.is_empty(), "%s: no operator light %s" % [label, lights.keys()])
		else:
			_check(lights.has(ParticleSpawner.EFFECT_GATHER), "%s: the operator's own light plays %s" % [label, lights.keys()])
		_check(spawner.count() == 0 and spawner.signs().is_empty(),
			"%s: the settled picture keeps no particle or sign" % label)
		var falls: int = 0
		var until: int = Time.get_ticks_msec() + 3000
		while spawner.remains_count() + spawner.meeting_count() > 0 and Time.get_ticks_msec() < until:
			await process_frame
			falls += 1
		_check(spawner.remains_count() == 0 and spawner.meeting_count() == 0,
			"%s: what was left behind falls on its own after the settle (%d frames)" % [label, falls])
		_check_no_errors("on the tutorial stage, %s" % label)
		await _free_board(board)
	_set_setting("high_contrast_mode", &"high_contrast", false)
	await _frames(1)


func _has_gauge_demo(level: LevelData) -> bool:
	for step: TutorialData.Step in level.tutorial.steps:
		if step.demo != null and (step.demo.level as LevelData).entropy_enabled:
			return true
	return false


## Spec 15.30: tutorials are closed by default. Opens the board's tutorial
## with a real press of its key (T by default) when it is not open yet.
func _open_tutorial_by_key(board: Control) -> void:
	if board.call("is_tutorial_open"):
		return
	_key(KEY_T)
	await _frames(1)


func _tutorial_of(board: Control) -> Control:
	return board.call("get_tutorial") as Control


func _tutorial_button(player: Control, node_name: String) -> Button:
	return player.find_child(node_name, true, false) as Button


func _grid_has_focus(board: Control) -> bool:
	var focus: Control = root.gui_get_focus_owner()
	return focus != null and focus.get_parent() == _layer(board, "GridContainer")


## Opens level `n`, walks its tutorial from the first step to the last with
## next() and checks every step on the way; then that it closed.
func _walk_tutorial(n: int, reduced: bool) -> void:
	print("")
	print("--- level %d: tutorial, %s ---" % [n, "reduced motion" if reduced else "normal motion"])
	_set_setting("reduced_motion", &"reduced_motion", reduced)
	var spoken: PackedStringArray = PackedStringArray()
	var listener: Callable = func(text: String) -> void: spoken.append(text)
	_events.connect("announce", listener)
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var player: Control = _tutorial_of(board)
	# The steps shown at the run's Standard timer (a step's "timer" mode,
	# first world fix round 1 of Task 6.3; the Off list: _test_timer_off_texts()).
	var steps: int = session.level.tutorial.steps_for(false).size()
	# Spec 15.30: closed by default; the Tutorial key opens it.
	await _open_tutorial_by_key(board)
	_check(board.call("is_tutorial_open") and board.call("is_dialog_open"), "level %d: the Tutorial key opens it" % n)
	var state: Dictionary = player.call("state")
	_check(state["open"] and state["steps"] == steps and state["step"] == 0, "level %d: on step 1 of %d" % [n, steps])
	var problems: PackedStringArray = PackedStringArray()
	for i: int in steps:
		state = player.call("state")
		if not state["open"] or state["step"] != i:
			problems.append("step %d is not showing" % (i + 1))
			break
		var kind: StringName = state["kind"]
		if String(state["caption"]).is_empty():
			problems.append("step %d has no caption" % (i + 1))
		if not state["demo_ok"]:
			problems.append("step %d: the demo did not play as written" % (i + 1))
		# The step progress: "Step i of n" and one pip per step, by state.
		if state["progress_text"] != "Step %d of %d" % [i + 1, steps]:
			problems.append("step %d: the progress reads '%s'" % [i + 1, state["progress_text"]])
		var pip_states: Array = state["pips"]
		var wanted_pips: Array = []
		for p: int in steps:
			wanted_pips.append(&"current" if p == i else (&"done" if p < i else &"upcoming"))
		if pip_states != wanted_pips:
			problems.append("step %d: the pips are %s" % [i + 1, pip_states])
		if kind == &"point" and not state["highlighted"]:
			problems.append("step %d: '%s' is not highlighted" % [i + 1, state["point"]])
		if reduced:
			if state["animating"] or not state["cue_shown"] or state["can_replay"]:
				problems.append("step %d moves with reduced motion" % (i + 1))
			if kind == &"demo" and not state["static"]:
				problems.append("step %d: no still picture with reduced motion" % (i + 1))
		else:
			await _frames(2)
			if not player.call("is_animating"):
				problems.append("step %d does not animate" % (i + 1))
			player.call("finish_animation")
			await _frames(1)
			state = player.call("state")
			if state["animating"] or not state["cue_shown"] or (kind == &"demo" and not state["static"]):
				problems.append("step %d: finish_animation() did not show the end state" % (i + 1))
		player.call("next")
		await _frames(1)
	_check(problems.is_empty(), "level %d: every step shows its caption, picture and highlight %s" % [n, problems])
	_check(not player.call("is_open") and not board.call("is_dialog_open"), "level %d: Next on the last step closes the tutorial" % n)
	_check(_grid_has_focus(board), "level %d: the grid has the focus afterwards" % n)
	_check(session.phase == GameSession.PHASE_PLAN and session.turn_index == 0, "level %d: the level is ready to play" % n)
	# Screen readers hear the intro sentence once and every step once.
	var intro: String = KeyBindings.active().expand(session.level.intro_for(false).strip_edges())
	var intro_times: int = 0
	var step_times: PackedInt32Array = PackedInt32Array()
	step_times.resize(steps)
	for text: String in spoken:
		if not intro.is_empty() and text.contains(intro):
			intro_times += 1
		for i: int in steps:
			if text.contains("Step %d of %d: " % [i + 1, steps]):
				step_times[i] += 1
	_check(intro_times == 1, "level %d: the intro sentence is announced once (%d)" % [n, intro_times])
	_check(Array(step_times).all(func(times: int) -> bool: return times == 1), "level %d: every step is announced once %s" % [n, step_times])
	_events.disconnect("announce", listener)
	_set_setting("reduced_motion", &"reduced_motion", false)
	await _frames(1)
	_check_no_errors("in the tutorial of level %d" % n)
	await _free_board(board)


func _test_tutorial_controls(n: int) -> void:
	print("")
	print("--- level %d: tutorial controls ---" % n)
	_navigations.clear()
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	await _open_tutorial_by_key(board)
	var player: Control = _tutorial_of(board)
	var steps: int = player.call("step_count")
	var deadline: int = Time.get_ticks_msec() + 30000
	while player.call("is_animating") and Time.get_ticks_msec() < deadline:
		await process_frame
	var state: Dictionary = player.call("state")
	_check(not state["animating"] and state["cue_shown"], "step 1 finishes animating on its own, with both caption parts")
	await _frames(20)
	_check(player.call("is_open") and player.call("step_index") == 0, "it never moves on by itself")
	await _test_step_progress(player, steps)

	# Arrows and W A S D.
	_key(KEY_RIGHT)
	_check(player.call("step_index") == 1, "Right arrow: next step")
	if steps > 2:
		_key(KEY_D)
		_check(player.call("step_index") == 2, "D: next step")
		_key(KEY_A)
		_check(player.call("step_index") == 1, "A: step back")
	_key(KEY_LEFT)
	_check(player.call("step_index") == 0, "Left arrow: step back")
	_key(KEY_LEFT)
	_check(player.call("step_index") == 0 and player.call("is_open"), "Left on the first step stays there")
	player.call("finish_animation")
	_key(KEY_W)
	_check(player.call("is_animating") and player.call("step_index") == 0, "W replays the step")
	player.call("finish_animation")
	_key(KEY_UP)
	_check(player.call("is_animating"), "Up arrow replays the step")
	player.call("finish_animation")
	# A still picture has nothing to play, but its words can be heard again.
	_set_setting("reduced_motion", &"reduced_motion", true)
	await _frames(1)
	var said_before: int = _announced.size()
	_key(KEY_UP)
	await _frames(1)
	_check(_announced.size() == said_before + 1 and _announced[-1].begins_with("Step 1 of %d: " % steps) and not player.call("is_animating"),
		"under reduced motion Up says the step again (%s)" % str(_announced.slice(said_before)))
	_set_setting("reduced_motion", &"reduced_motion", false)
	await _frames(1)
	player.call("finish_animation")
	_key(KEY_ENTER)
	_check(player.call("step_index") == 1, "Enter (Confirm) on the focused Next button: next step")
	_key(KEY_LEFT)

	# Keys rebound by the player, while the tutorial is open.
	var back_button: Button = _tutorial_button(player, "BackButton")
	var next_button: Button = _tutorial_button(player, "NextButton")
	_bindings.rebind(KeyBindings.MOVE_RIGHT, KEY_L)
	_bindings.rebind(KeyBindings.MOVE_LEFT, KEY_J)
	_bindings.rebind(KeyBindings.ACCEPT, KEY_E)
	await _frames(1)
	_check(back_button.text == "Back" and Keycap.key_of(back_button) == KeyBindings.display_label(KEY_J), "the Back button keycap shows the new key ('%s')" % Keycap.key_of(back_button))
	_check(Keycap.key_of(next_button) == KeyBindings.display_label(KEY_E), "the Next button keycap shows the new Confirm key ('%s')" % Keycap.key_of(next_button))
	_key(KEY_D)
	_check(player.call("step_index") == 0, "D no longer moves on")
	_key(KEY_L)
	_check(player.call("step_index") == 1, "L moves on now")
	_key(KEY_J)
	_check(player.call("step_index") == 0, "J steps back now")
	_key(KEY_RIGHT)
	_key(KEY_LEFT)
	_check(player.call("step_index") == 0, "the arrow keys always work")
	_bindings.reset_all()
	await _frames(1)
	_check(back_button.text == "Back" and Keycap.key_of(back_button) == KeyBindings.label(KeyBindings.MOVE_LEFT), "after a reset the Back button keycap shows the default key again ('%s')" % Keycap.key_of(back_button))

	# Pointer and touch.
	player.call("finish_animation")
	await _frames(1)
	_click(next_button.get_global_rect().get_center())
	_check(player.call("step_index") == 1, "a click on Next: next step")
	_click(back_button.get_global_rect().get_center())
	_check(player.call("step_index") == 0, "a click on Back: step back")
	player.call("replay")
	await _frames(2)
	var stage: Control = player.call("get_stage")
	var picture: Vector2 = stage.get_global_rect().get_center()
	_check(player.call("is_animating"), "Replay animates the step again")
	_click(picture)
	_check(not player.call("is_animating") and player.call("step_index") == 0, "a tap on the moving picture shows its end at once")
	_click(picture)
	_check(player.call("step_index") == 1, "a tap on the still picture: next step")
	# A finger: the touch itself, then the mouse click the browser emulates
	# from it. Only the emulated click presses the button, and only once.
	var back_px: Vector2 = back_button.get_global_rect().get_center()
	_touch(true, back_px)
	_touch(false, back_px)
	_check(player.call("step_index") == 1, "the raw touch alone does nothing")
	for pressed: bool in [true, false]:
		var emulated: InputEventMouseButton = InputEventMouseButton.new()
		emulated.device = InputEvent.DEVICE_ID_EMULATION
		emulated.button_index = MOUSE_BUTTON_LEFT
		emulated.pressed = pressed
		emulated.position = back_px
		emulated.global_position = back_px
		root.push_input(emulated, true)
	_check(player.call("step_index") == 0, "a touch on Back: step back")
	# Skip, and Escape.
	_click(_tutorial_button(player, "SkipButton").get_global_rect().get_center())
	_check(not player.call("is_open") and not board.call("is_dialog_open"), "Skip closes the tutorial")
	_check(_grid_has_focus(board), "the grid has the focus after Skip")
	_check(board.call("open_tutorial"), "open_tutorial() opens it again")
	_key(KEY_ESCAPE)
	_check(not board.call("is_tutorial_open") and _navigations_to(&"level_select") == 0, "Escape closes the tutorial and the board stays")
	await _frames(1)
	_check_no_errors("with the tutorial controls")
	await _free_board(board)


## The step progress: at the panel's leading edge (owner 2026-12-02, like
## the caption) under the picture and above the buttons, pips that can be
## clicked, tabbed to and are announced.
func _test_step_progress(player: Control, steps: int) -> void:
	var progress: Control = player.call("get_progress") as Control
	var panel: Control = player.get_node("Panel") as Control
	var stage: Control = player.call("get_stage") as Control
	var next_button: Button = _tutorial_button(player, "NextButton")
	_check(progress != null and progress.is_visible_in_tree(), "the step progress is shown")
	if progress == null:
		return
	var pips: Array[Button] = progress.call("pips")
	_check(pips.size() == steps, "one pip per step (%d of %d)" % [pips.size(), steps])
	var box: Rect2 = progress.get_global_rect()
	var panel_box: Rect2 = panel.get_global_rect()
	var stage_box: Rect2 = stage.get_global_rect()
	var label_box: Rect2 = (progress.call("label") as Control).get_global_rect()
	# Everything it shows, pips and text, as one rectangle.
	var shown: Rect2 = label_box
	for pip: Button in pips:
		shown = shown.merge(pip.get_global_rect())
	_check(absf(shown.position.x - box.position.x) <= 3.0 and shown.get_center().x < panel_box.get_center().x,
		"the pips and 'Step 1 of %d' lead from the panel's left edge (%.1f, row %.1f, panel centre %.1f)" % [steps, shown.position.x, box.position.x, panel_box.get_center().x])
	# The caption leads too: every line starts at the caption's left edge.
	var caption: Control = player.call("get_caption") as Control
	var spans: Array = caption.call("line_extents") as Array
	_check(not spans.is_empty(), "the caption draws lines (%s)" % str(spans))
	for span: Vector2 in spans:
		_check(absf(span.x) <= 0.5, "every caption line starts at the left edge (%s)" % str(span))
	_check(box.position.y >= stage_box.end.y - 0.5 and box.end.y <= next_button.get_global_rect().position.y + 0.5,
		"it sits under the picture and above the buttons")
	_check(progress.call("text") == "Step 1 of %d" % steps, "it reads 'Step 1 of %d' (%s)" % [steps, progress.call("text")])
	if pips.is_empty():
		return
	_check(pips[0].size.x >= 43.5 and pips[0].size.y >= 43.5,
		"every pip is a touch target (%s)" % pips[0].size)
	_check(pips[0].accessibility_name == "Step 1 of %d" % steps and not pips[0].accessibility_description.is_empty(),
		"a pip reads as its step for screen readers (%s / %s)" % [pips[0].accessibility_name, pips[0].accessibility_description])
	if steps < 2:
		return
	var spoken: PackedStringArray = PackedStringArray()
	var listener: Callable = func(text: String) -> void: spoken.append(text)
	_events.connect("announce", listener)
	# A click on the last pip shows the last step.
	_click(pips[steps - 1].get_global_rect().get_center())
	await _frames(1)
	_check(player.call("step_index") == steps - 1, "a click on the last pip shows the last step")
	_check(player.call("state")["pips"][steps - 1] == &"current" and player.call("state")["pips"][0] == &"done",
		"the pips follow (%s)" % [player.call("state")["pips"]])
	# Tab from the Next button reaches the first pip, which is announced;
	# Confirm on it shows step 1.
	next_button.grab_focus()
	spoken.clear()
	_key(KEY_TAB)
	await _frames(1)
	_check(root.gui_get_focus_owner() == pips[0], "Tab from Next goes to the first pip (%s)" % root.gui_get_focus_owner())
	var heard: String = spoken[spoken.size() - 1] if not spoken.is_empty() else ""
	_check(heard.begins_with("Step 1 of %d, done." % steps) and heard.contains(KeyBindings.keys_text(KeyBindings.ACCEPT)),
		"a focused pip is announced with the Confirm key ('%s')" % heard)
	_key(KEY_ENTER)
	await _frames(1)
	_check(player.call("step_index") == 0 and root.gui_get_focus_owner() == pips[0], "Confirm on the pip shows step 1 and the focus stays on it")
	_key(KEY_TAB, true)
	await _frames(1)
	_check(root.gui_get_focus_owner() == next_button, "Shift+Tab from the first pip goes back to Next")
	_events.disconnect("announce", listener)
	player.call("finish_animation")
	await _frames(1)


func _test_tutorial_reopen(n: int) -> void:
	print("")
	print("--- level %d: tutorial reopened, not shown on restart or resume ---" % n)
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	await _open_tutorial_by_key(board)
	var player: Control = _tutorial_of(board)
	var steps: int = player.call("step_count")
	player.call("skip")
	_check(not board.call("is_dialog_open"), "skipped")
	_key(KEY_H)
	await _frames(1)
	# The "?" button beside Hint opens the tutorial again.
	var reopen: Button = board.get_node("HUD").get("tutorial_button") as Button
	_check(board.call("is_hint_visible") and reopen != null and reopen.is_visible_in_tree() and not reopen.disabled, "while a hint shows, the Tutorial button beside it offers the tutorial")
	if reopen != null:
		_click(reopen.get_global_rect().get_center())
	_check(board.call("is_tutorial_open") and player.call("step_index") == 0 and not board.call("is_hint_visible"), "Tutorial opens it at step 1 and hides the hint")
	player.call("skip")
	_check(board.call("open_tutorial", steps - 1) and player.call("step_index") == steps - 1, "open_tutorial(step) opens it on that step")
	player.call("next")
	_check(not board.call("is_tutorial_open"), "and Next there closes it")

	_check(board.call("restart_level"), "restart_level()")
	await _frames(2)
	_check(not board.call("is_dialog_open") and not player.call("is_open"), "no tutorial after a restart")

	var session: GameSession = _session_of(board)
	board.call("play_solution_step")
	board.call("start_pulse")
	_check(not board.call("open_tutorial"), "the tutorial does not open during a replay")
	board.call("skip_replay")
	_check(not session.is_finished, "level %d goes on after its first wave" % n)
	if session.is_finished:
		await _free_board(board)
		return
	var resume: Dictionary = board.call("get_resume_state")
	await _free_board(board)
	var again: Control = _make_board({"level_number": n, "resume": resume})
	await _frames(3)
	_check(_session_of(again).turn_index == 1 and not again.call("is_dialog_open") and not _tutorial_of(again).call("is_open"), "no tutorial when the level resumes after Settings")
	await _frames(1)
	_check_no_errors("reopening the tutorial")
	await _free_board(again)


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return outer.grow(0.5).encloses(inner)


func _test_tutorial_large_text(n: int) -> void:
	print("")
	print("--- level %d: tutorial at font scale 2.0, high contrast, colour-blind palette ---" % n)
	_set_setting("high_contrast_mode", &"high_contrast", true)
	_set_setting("font_scale", &"font_scale", 2.0)
	_set_setting("color_blind_mode", &"color_blind_mode", &"deuteranopia")
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	await _open_tutorial_by_key(board)
	var player: Control = _tutorial_of(board)
	var steps: int = player.call("step_count")
	var screen: Rect2 = board.get_global_rect()
	# No side panel any more (spec 15.34): the tutorial stays clear of the
	# corners, Levels and Settings.
	var hud_corners: Control = board.find_child("HUD", true, false) as Control
	var corner_buttons: Array[Control] = [hud_corners.get("menu_button") as Control, hud_corners.get("settings_button") as Control]
	var panel: Control = player.get_node("Panel") as Control
	var problems: PackedStringArray = PackedStringArray()
	for i: int in steps:
		player.call("finish_animation")
		await _frames(2)
		var box: Rect2 = panel.get_global_rect()
		if not _inside(box, screen):
			problems.append("step %d: the panel %s leaves the screen %s" % [i + 1, box, screen])
		for corner: Control in corner_buttons:
			if corner != null and box.grow(-0.5).intersects(corner.get_global_rect()):
				problems.append("step %d: the panel covers %s" % [i + 1, corner.name])
		for node_name: String in ["SkipButton", "BackButton", "ReplayButton", "NextButton", "Caption", "Stage", "StepProgress", "StepLabel", "Pip1"]:
			var part: Control = player.find_child(node_name, true, false) as Control
			if part == null or not _inside(part.get_global_rect(), box):
				problems.append("step %d: %s is outside the panel" % [i + 1, node_name])
		# The demo's own gauge and its note stay inside the picture.
		var stage_box: Rect2 = (player.find_child("Stage", true, false) as Control).get_global_rect()
		for node_name: String in ["Gauge", "GaugeNote"]:
			var part: Control = player.find_child(node_name, true, false) as Control
			if part != null and part.is_visible_in_tree() and not _inside(part.get_global_rect(), stage_box):
				problems.append("step %d: the demo's %s %s leaves the picture %s" % [i + 1, node_name, part.get_global_rect(), stage_box])
		player.call("next")
	_check(problems.is_empty(), "every step fits the screen, left of the HUD %s" % [problems])
	_check(board.call("open_tutorial"), "reopened")
	_set_setting("reduced_motion", &"reduced_motion", true)
	await _frames(1)
	var state: Dictionary = player.call("state")
	_check(not state["animating"] and not state["can_replay"], "switching on reduced motion stops the animation at once")
	_set_setting("reduced_motion", &"reduced_motion", false)
	_set_setting("high_contrast_mode", &"high_contrast", false)
	_set_setting("font_scale", &"font_scale", 1.0)
	_set_setting("color_blind_mode", &"color_blind_mode", &"off")
	await _frames(2)
	_check_no_errors("with large text and high contrast in the tutorial")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 4: the board inside Main
# ----------------------------------------------------------------------------

func _test_inside_main() -> void:
	print("")
	print("--- level %d inside Main ---" % _detail)
	var packed: PackedScene = load("res://src/main/main.tscn") as PackedScene
	_check(packed != null, "main.tscn loads")
	if packed == null:
		return
	var main: Control = packed.instantiate() as Control
	root.add_child(main)
	await _frames(3)
	_events.emit_signal("navigate", &"game", {"level_number": _detail})
	await _frames(3)
	var board: Control = main.get_node_or_null("GameBoard") as Control
	_check(board != null and main.get("current_screen") == board, "Main shows the board at Main/GameBoard")
	if board == null:
		main.queue_free()
		await _frames(2)
		return
	var session: GameSession = _session_of(board)
	_check(session != null and _events.get("current_session") == session, "the session is published")
	_check(board.size.x > 600.0 and board.size.y > 300.0, "the board fills the screen (%s)" % board.size)

	# Escape: the board uses it first (dialog, then disarm), Main never doubles it.
	if board.call("is_dialog_open"):
		_key(KEY_ESCAPE)
		_check(not board.call("is_dialog_open") and main.get("current_screen") == board, "Escape closes the intro, the board stays")
	var op_type: int = _stocked_type(session)
	if op_type >= 0:
		_unarm(board)
		_arm(board, op_type)
		_key(KEY_ESCAPE)
		_check(board.call("get_armed_operator") == -1 and main.get("current_screen") == board, "Escape disarms, the board stays")

	var guard: int = 0
	while not session.is_finished and guard < 120:
		guard += 1
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
	_check(session.outcome == GameTypes.OUTCOME_WIN and board.call("is_ending"), "the level is won and the banner shows")
	_check(main.get("current_screen") == board, "still on the board while the banner shows")
	board.call("skip_replay")
	await _frames(3)
	_check(main.get("current_screen_id") == &"level_complete", "Main moved on to the level-complete screen")
	_check(_events.get("current_session") == null and _events.get("current_board") == null, "current_session / current_board were cleared when the board left")

	# Back to the game, then Escape with nothing armed leaves for the level select.
	_events.emit_signal("navigate", &"game", {"level_number": _detail})
	await _frames(3)
	board = main.get_node_or_null("GameBoard") as Control
	_check(board != null, "a new board for a second game")
	if board != null:
		board.call("close_dialog")
		_key(KEY_ESCAPE)
		await _frames(3)
		_check(main.get("current_screen_id") == &"level_select", "Escape with nothing to cancel goes to the level select")
	_check_no_errors("inside Main")
	main.queue_free()
	await _frames(2)


# ----------------------------------------------------------------------------
# Action log (spec 15.28)
# ----------------------------------------------------------------------------

func _log_of(board: Control) -> ActionLog:
	if board == null or not board.has_method("get_action_log"):
		return null
	return board.call("get_action_log") as ActionLog


func _log_events(board: Control) -> Array[Dictionary]:
	var actions: ActionLog = _log_of(board)
	var none: Array[Dictionary] = []
	return actions.events() if actions != null else none


## The events added since the log held `from` events.
func _log_since(board: Control, from: int) -> Array[Dictionary]:
	var all: Array[Dictionary] = _log_events(board)
	var tail: Array[Dictionary] = []
	for index: int in range(mini(from, all.size()), all.size()):
		tail.append(all[index])
	return tail


func _kinds(events: Array[Dictionary]) -> Array:
	var kinds: Array = []
	for event: Dictionary in events:
		kinds.append(event.get("k", "?"))
	return kinds


## True when `event` is of `kind` and has every key of `want` with that value.
func _is_event(event: Dictionary, kind: String, want: Dictionary = {}) -> bool:
	if event.get("k") != kind:
		return false
	for key: Variant in want:
		if not event.has(key) or event[key] != want[key]:
			return false
	return true


## Checks that exactly the events `want` ([kind, {keys}] pairs) were added
## since the log held `from` events.
func _check_added(board: Control, from: int, want: Array, what: String) -> void:
	var added: Array[Dictionary] = _log_since(board, from)
	var good: bool = added.size() == want.size()
	if good:
		for index: int in want.size():
			var pair: Array = want[index]
			var keys: Dictionary = pair[1] if pair.size() > 1 else {}
			if not _is_event(added[index], pair[0], keys):
				good = false
	_check(good, "%s (%s)" % [what, added])


func _log_size(board: Control) -> int:
	var actions: ActionLog = _log_of(board)
	return actions.size() if actions != null else 0


## The level of the action log pass: three Kin in stock, so the moves, swaps
## and removals all have operators to work with, three tutorial steps, and
## Remove on the HUD (HudReveal: from level 29). The teaching level that was
## level 5 before the practice levels (spec 15.40).
const ACTION_LOG_LEVEL: int = 29


## Every board action goes into the ActionLog, each through the input path a
## player uses (spec 15.28, section 4.1).
func _test_action_log() -> void:
	print("")
	print("--- level %d: action log (spec 15.28) ---" % ACTION_LOG_LEVEL)
	_saves.call("reset_tutorials")
	var board: Control = _make_board({"level_number": ACTION_LOG_LEVEL})
	await _frames(3)
	var session: GameSession = _session_of(board)
	_check(_log_of(board) != null, "the board has an action log (get_action_log())")
	if _log_of(board) == null:
		await _free_board(board)
		return
	var hud: Node = board.get_node("HUD")
	var player: Control = _tutorial_of(board)
	var level: LevelData = board.get("level")
	var at: int = 0

	# A fresh load, and the tutorial. Spec 15.40: a level opens its tutorial
	# on its first visit, so this board's level, made unseen above
	# (reset_tutorials()), opens it by itself (the game's open: again false).
	var has_walk: bool = level.tutorial.has_steps() and level.tutorial.steps.size() >= 3
	_check(board.call("is_tutorial_open") == level.tutorial.has_steps(), "level %d (unseen): the fresh load opens its tutorial" % ACTION_LOG_LEVEL)
	if has_walk and board.call("is_tutorial_open"):
		_check_added(board, 0, [["plan", {"w": 1}], ["tut_open", {"again": false}], ["tut_step", {"step": 0}]], "a fresh first visit: plan, tut_open {again: false}, tut_step")
		at = _log_size(board)
		player.call("next")
		player.call("skip")
		_check_added(board, at, [["tut_step", {"step": 1}], ["tut_close", {"skipped": true}]], "Next, then Skip: tut_step {step: 1}, tut_close {skipped: true}")
		at = _log_size(board)
		_key(KEY_H)
		await _frames(1)
		var reopen: Button = board.get_node("HUD").get("tutorial_button") as Button
		if reopen != null:
			_click(reopen.get_global_rect().get_center())
		_check_added(board, at, [["hint", {"via": "key"}], ["hint_close", {"by": "auto"}], ["tut_open", {"again": true}], ["tut_step", {"step": 0}]],
			"the Tutorial button over a hint: hint, hint_close {auto}, tut_open {again: true}, tut_step")
		at = _log_size(board)
		var steps: int = level.tutorial.steps.size()
		for i: int in steps:
			player.call("next")
		var walked: Array[Dictionary] = _log_since(board, at)
		_check(walked.size() == steps and _is_event(walked[-1], "tut_close", {"skipped": false}) and _is_event(walked[-2], "tut_step", {"step": steps - 1}),
			"walked to its end: a tut_step per step, then tut_close {skipped: false} (%s)" % [_kinds(walked)])
	else:
		var first: Array[Dictionary] = _log_since(board, 0)
		_check(not first.is_empty() and _is_event(first[0], "plan", {"w": 1}), "a fresh load: plan first (%s)" % [_kinds(first)])
		board.call("close_dialog")
	await _frames(1)
	_check(not board.call("is_dialog_open"), "the grid is free")

	var op_type: int = _stocked_type(session)
	var free: Array[Vector2i] = _free_cells(session, 4)
	if op_type < 0 or free.size() < 4 or session.stock_remaining(op_type) < 2:
		print("  skip  level %d has fewer than 2 operators of a type or fewer than 4 free cells" % ACTION_LOG_LEVEL)
		await _free_board(board)
		return
	var op_key: String = GameTypes.op_type_key(op_type)
	var c0: Vector2i = free[0]
	var c1: Vector2i = free[1]
	var c2: Vector2i = free[2]
	var empty: Vector2i = free[3]
	var source_pos: Vector2i = session.grid.sources[0].pos
	var collector_pos: Vector2i = session.grid.collectors[0].pos

	# Arming (from nothing: the silent arming of a one-type level is cleared).
	_unarm(board)
	at = _log_size(board)
	_grid_cell(board, empty).grab_focus()
	_key(TYPE_KEYS[op_type])
	_key(TYPE_KEYS[op_type])
	# On a level with one type the second press keeps it in hand (THE TRAY
	# GIVES); with several it puts it back.
	var second: Array = ["select", {"op": op_key, "via": "key"}] if int(board.call("_only_type")) >= 0 else ["clear", {"how": "tray", "via": "key"}]
	_check_added(board, at, [["select", {"op": op_key, "via": "key", "w": 1}], second], "the number key twice: select {op, via: key}, then %s" % second[0])
	at = _log_size(board)
	var tray_button: Button = hud.get("operator_tray").call("button_for", op_type)
	_click(tray_button.get_global_rect().get_center())
	_click(_cell_center(board, c0))
	_check_added(board, at, [["select", {"op": op_key, "via": "mouse"}], ["place", {"op": op_key, "cell": ActionLog.cell(c0), "dir": 1, "via": "mouse"}]],
		"tray button and a free cell by mouse: select, place {op, cell, dir, via: mouse}")
	at = _log_size(board)
	_click(_cell_center(board, source_pos))
	_check_added(board, at, [["refuse", {"what": "place", "why": "blocked", "on": ActionLog.ON_EMITTER, "cell": ActionLog.cell(source_pos)}]],
		"a click on the source with a piece armed: refuse {place, blocked, on, cell}")
	at = _log_size(board)
	_key(KEY_ESCAPE)
	_check_added(board, at, [["clear", {"how": "back", "via": "key"}]], "Escape with a piece armed: clear {how: back}")

	# Touch: THE TAP CYCLE has no select step, so each tap turns (no pick).
	at = _log_size(board)
	var c0_px: Vector2 = _cell_center(board, c0)
	_touch(true, c0_px)
	_touch(false, c0_px)
	_touch(true, c0_px)
	_touch(false, c0_px)
	_check_added(board, at, [["rotate", {"cell": ActionLog.cell(c0), "dir": 2, "via": "touch"}], ["rotate", {"cell": ActionLog.cell(c0), "dir": 3, "via": "touch"}]],
		"two touch taps on the operator: rotate {cell, dir: 2}, rotate {dir: 3}, no pick")

	# Drag: to a free cell, then off the grid.
	at = _log_size(board)
	var c1_px: Vector2 = _cell_center(board, c1)
	_mouse(MOUSE_BUTTON_LEFT, true, c0_px)
	_mouse_move(c0_px.lerp(c1_px, 0.5), true)
	_mouse_move(c1_px, true)
	_mouse(MOUSE_BUTTON_LEFT, false, c1_px)
	_check_added(board, at, [["move", {"op": op_key, "from": ActionLog.cell(c0), "cell": ActionLog.cell(c1), "via": "mouse"}]], "a drag to a free cell: move {op, from, cell}")
	at = _log_size(board)
	var grid_rect: Rect2 = (_layer(board, "GridContainer") as Control).get_global_rect()
	var off_px: Vector2 = grid_rect.position - Vector2(6.0, 6.0)
	_mouse(MOUSE_BUTTON_LEFT, true, c1_px)
	_mouse_move(c1_px.lerp(off_px, 0.5), true)
	_mouse_move(off_px, true)
	_mouse(MOUSE_BUTTON_LEFT, false, off_px)
	var off_grid: Array[Dictionary] = _log_since(board, at)
	_check(off_grid.size() == 1 and _is_event(off_grid[0], "refuse", {"what": "move", "why": "outside", "on": ActionLog.ON_OUTSIDE}) and not off_grid[0].has("cell") and session.get_operator(c1) != null,
		"a drag off the grid: refuse {move, outside, on: outside}, no cell (%s)" % [off_grid])

	# Rotate with nothing to rotate.
	_key(KEY_ESCAPE)
	_grid_cell(board, empty).grab_focus()
	at = _log_size(board)
	_key(KEY_R)
	var no_target: Array[Dictionary] = _log_since(board, at)
	_check(no_target.size() == 1 and _is_event(no_target[0], "refuse", {"what": "rotate", "why": "nothing_selected", "via": "key"}) and not no_target[0].has("cell") and not no_target[0].has("on"),
		"the rotate key with nothing selected: refuse {rotate, nothing_selected} (%s)" % [no_target])

	# Presses that do nothing.
	at = _log_size(board)
	var empty_px: Vector2 = _cell_center(board, empty)
	_click(empty_px)
	_check_added(board, at, [["press", {"on": ActionLog.ON_EMPTY, "cell": ActionLog.cell(empty), "how": "tap", "via": "mouse"}]], "a tap on an empty cell with nothing armed: press {on: empty, how: tap}")
	at = _log_size(board)
	_mouse(MOUSE_BUTTON_LEFT, true, empty_px)
	var deadline: int = Time.get_ticks_msec() + 2000
	while _log_size(board) == at and Time.get_ticks_msec() < deadline:
		await process_frame
	_mouse(MOUSE_BUTTON_LEFT, false, empty_px)
	_check_added(board, at, [["press", {"on": ActionLog.ON_EMPTY, "cell": ActionLog.cell(empty), "how": "hold"}]], "holding it: press {how: hold}, and the release adds nothing")
	# A hold on an Observer does nothing new (a tap pulses: OBSERVER TAP,
	# _test_observer_tap()).
	at = _log_size(board)
	var collector_px: Vector2 = _cell_center(board, collector_pos)
	_mouse(MOUSE_BUTTON_LEFT, true, collector_px)
	deadline = Time.get_ticks_msec() + 2000
	while _log_size(board) == at and Time.get_ticks_msec() < deadline:
		await process_frame
	_mouse(MOUSE_BUTTON_LEFT, false, collector_px)
	_check_added(board, at, [["press", {"on": ActionLog.ON_OBSERVER, "cell": ActionLog.cell(collector_pos), "how": "hold"}]], "holding a collector: press {on: observer, how: hold}, no pulse")
	_check(not board.call("is_replaying"), "the hold on the collector fired no pulse")

	# The ways to remove (the fourth, the tap after up, is THE TAP CYCLE's
	# pass; "button" is a value of older builds: the round Remove button is
	# gone since the audit of 2026-12-22).
	at = _log_size(board)
	_click(c1_px, MOUSE_BUTTON_RIGHT)
	_check_added(board, at, [["remove", {"cell": ActionLog.cell(c1), "how": "secondary", "via": "mouse"}]], "a right click: remove {how: secondary}")
	board.call("place_operator_at", c2, op_type)
	at = _log_size(board)
	var c2_px: Vector2 = _cell_center(board, c2)
	_touch(true, c2_px)
	deadline = Time.get_ticks_msec() + 2000
	while session.get_operator(c2) != null and Time.get_ticks_msec() < deadline:
		await process_frame
	_touch(false, c2_px)
	_check_added(board, at, [["remove", {"cell": ActionLog.cell(c2), "how": "hold", "via": "touch"}]], "a long press: remove {how: hold}")
	board.call("place_operator_at", c2, op_type)
	_grid_cell(board, c2).grab_focus()
	at = _log_size(board)
	_key(KEY_X)
	_check_added(board, at, [["remove", {"cell": ActionLog.cell(c2), "how": "key", "via": "key"}]], "the remove key: remove {how: key}")
	at = _log_size(board)
	_click(c2_px, MOUSE_BUTTON_RIGHT)
	_check(_log_size(board) == at, "a right click on an empty cell with nothing armed or selected adds nothing")

	# Stock used up, and a type the level does not have.
	var stock: int = session.stock_remaining(op_type)
	var spots: Array[Vector2i] = _free_cells(session, stock)
	for spot: Vector2i in spots:
		board.call("place_operator_at", spot, op_type)
	_grid_cell(board, empty).grab_focus()
	at = _log_size(board)
	_key(TYPE_KEYS[op_type])
	_check_added(board, at, [["refuse", {"what": "select", "why": "no_stock", "via": "key"}]], "arming a piece whose stock is used up: refuse {select, no_stock}")
	var missing: int = _missing_type(session)
	if missing >= 0:
		at = _log_size(board)
		_key(TYPE_KEYS[missing])
		_check_added(board, at, [["refuse", {"what": "select", "why": "unavailable"}]], "arming one the level does not have: refuse {select, unavailable}")
	at = _log_size(board)
	for spot: Vector2i in spots:
		board.call("remove_operator_at", spot)
	var direct: Array[Dictionary] = _log_since(board, at)
	_check(direct.size() == spots.size() and _is_event(direct[0], "remove", {"cell": ActionLog.cell(spots[0])}) and not direct[0].has("how"), "a direct remove_operator_at() has no input path: remove without how (%s)" % [direct])

	# Hints.
	_grid_cell(board, empty).grab_focus()
	at = _log_size(board)
	_key(KEY_H)
	var tier_1: int = (board.call("get_hint") as Dictionary)["tier"]
	_key(KEY_H)
	var tier_2: int = (board.call("get_hint") as Dictionary)["tier"]
	await _frames(1)
	var added: Array = [["hint", {"tier": tier_1, "via": "key"}], ["hint", {"tier": tier_2, "via": "key"}]]
	for tier: int in range(tier_2 + 1, 4):
		_key(KEY_H)
		added.append(["hint", {"tier": tier}])
	# The press after the last one, with the pointer.
	var bulb: Button = board.get_node("HUD").get("hint_button")
	_click(bulb.get_global_rect().get_center())
	added.append(["hint_close", {"by": "player", "via": "mouse"}])
	_check_added(board, at, added, "Hint until its last press, and once more: hint {tier: %d}, hint {tier: %d}, .., hint_close {by: player}" % [tier_1, tier_2])
	_check(tier_1 >= 1 and tier_2 > tier_1, "the second hint is one tier more (%d -> %d)" % [tier_1, tier_2])
	at = _log_size(board)
	_key(KEY_H)
	_key(KEY_ESCAPE)
	_check_added(board, at, [["hint", {}], ["hint_close", {"by": "player", "via": "key"}]], "Escape hides the hint: hint_close {by: player}")

	# Hint, then the pulse; the replay skipped; the next wave.
	at = _log_size(board)
	_key(KEY_H)
	_key(KEY_P)
	_check_added(board, at, [["hint", {"w": 1}], ["hint_close", {"by": "auto"}], ["pulse", {"auto": false, "w": 1, "via": "key"}]], "Hint, then Pulse: hint, hint_close {by: auto}, pulse {auto: false} on wave 1")
	_check(board.call("is_replaying"), "the pulse replays")
	at = _log_size(board)
	_key(KEY_SPACE)
	var skipped: Array[Dictionary] = _log_since(board, at)
	_check(skipped.size() == 2 and _is_event(skipped[0], "skip", {"w": 1, "via": "key"}) and _is_event(skipped[1], "plan", {"w": 2})
		and int(skipped[0].get("step", 0)) >= 1 and int(skipped[0].get("steps", 0)) >= int(skipped[0].get("step", 0)),
		"Confirm skips the replay: skip {step, steps} on wave 1, then plan on wave 2 (%s)" % [skipped])
	at = _log_size(board)
	board.call("start_pulse")
	await _frames(1)
	board.call("refresh_from_session")
	_check_added(board, at, [["pulse", {"auto": false, "w": 2}], ["plan", {}]] if not session.is_finished else [["pulse", {"auto": false, "w": 2}]],
		"a replay the game finishes itself (refresh_from_session()) is no skip")

	# Restart keeps the log.
	var before_restart: Array[Dictionary] = _log_events(board)
	_key(KEY_F5)
	await _frames(1)
	var after_restart: Array[Dictionary] = _log_events(board)
	_check(after_restart.size() == before_restart.size() + 2 and after_restart.slice(0, before_restart.size()) == before_restart
		and _is_event(after_restart[-2], "restart", {"via": "key"}) and _is_event(after_restart[-1], "plan", {"w": 1}),
		"Restart: restart, plan on wave 1; every earlier event is still there (%d -> %d)" % [before_restart.size(), after_restart.size()])
	_check(not board.call("is_dialog_open"), "no tutorial after the restart, and none in the log")

	# Every event is clean, and time only goes on in half seconds.
	var all: Array[Dictionary] = _log_events(board)
	var clean: bool = true
	var last_t: float = 0.0
	for event: Dictionary in all:
		var t: float = float(event.get("t", -1.0))
		if ActionLog.clean_event(event) != event or t < last_t or not is_equal_approx(t * 2.0, roundf(t * 2.0)):
			clean = false
			print("          not clean: %s" % [event])
		last_t = t
	_check(clean and all.size() > 30, "all %d events are clean (ActionLog.clean_event), with t in half seconds that never goes back (last %.1f)" % [all.size(), last_t])
	_check((_log_of(board).overflow() as Dictionary).is_empty(), "nothing overflowed")
	await _frames(1)
	_check_no_errors("while logging actions")
	await _free_board(board)

	# The mistakes toggle.
	var failed: GameSession = GameSession.create(_levels.call("load_level", ACTION_LOG_LEVEL))
	while not failed.is_finished:
		failed.resolve_pulse()
	var markers: Array = AttemptAnalysis.analyse_session(failed)["markers"]
	if not markers.is_empty():
		var marked: Control = _make_board({"level_number": ACTION_LOG_LEVEL, "mistakes": markers})
		await _frames(3)
		marked.call("close_dialog")
		await _frames(1)
		var toggle: Button = marked.get_node("HUD").get("mistakes_button")
		at = _log_size(marked)
		toggle.button_pressed = false
		await _frames(1)
		toggle.button_pressed = true
		await _frames(1)
		_check_added(marked, at, [["marks", {"on": false}], ["marks", {"on": true}]], "the mistakes toggle: marks {on: false}, marks {on: true}")
		await _free_board(marked)

	# A cell that holds a wall, on the first level that has one.
	var count: int = _levels.call("get_level_count")
	var walled: int = 0
	var wall: Vector2i = NO_CELL
	for n: int in range(1, count + 1):
		if walled > 0 or not _levels.call("has_level", n):
			continue
		var probe: GameSession = GameSession.create(_levels.call("load_level", n))
		if probe == null or _stocked_type(probe) < 0:
			continue
		for y: int in probe.grid.size.y:
			for x: int in probe.grid.size.x:
				if walled == 0 and probe.grid.cell_kind(Vector2i(x, y)) == GameTypes.CellKind.WALL:
					walled = n
					wall = Vector2i(x, y)
	if walled > 0:
		var walls: Control = _make_board({"level_number": walled})
		await _frames(3)
		walls.call("close_dialog")
		await _frames(1)
		var wall_type: int = _stocked_type(_session_of(walls))
		_arm(walls, wall_type)
		at = _log_size(walls)
		_click(_cell_center(walls, wall))
		_check_added(walls, at, [["refuse", {"what": "place", "why": "blocked", "on": ActionLog.ON_BARRIER, "cell": ActionLog.cell(wall), "via": "mouse"}]],
			"level %d: a click on a wall with a piece armed: refuse {place, blocked, on, cell}" % walled)
		at = _log_size(walls)
		walls.call("place_operator_at", Vector2i(99, 99), wall_type)
		_check_added(walls, at, [["refuse", {"what": "place", "why": "outside", "on": ActionLog.ON_OUTSIDE, "cell": [99, 99]}]], "a placement outside the grid: refuse {place, outside}")
		await _free_board(walls)
	else:
		print("  skip  no level with a wall")
	_check_no_errors("in the action log part")


## What the log does when the level ends and when the player leaves it
## (spec 15.28): the summaries of level_finished and level_left.
func _test_action_log_leaving() -> void:
	print("")
	print("--- level %d: action log, the end and leaving ---" % _detail)
	_check(_events.has_signal("level_left"), "GameEvents has level_left")

	# The level ends: the summary carries the log.
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	# Spec 15.30: whether the start opened the tutorial depends on the facts
	# saved earlier in this run; the context must say what really happened.
	var opened_at_start: bool = board.call("is_tutorial_open")
	board.call("close_dialog")
	var guard: int = 0
	var left_before: int = _levels_left
	var finished_before: int = _levels_finished
	while not session.is_finished and guard < 120:
		guard += 1
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
	_check(_levels_finished == finished_before + 1 and _last_summary.get("actions") is Array and _last_summary.get("actions") == _log_events(board) and not _log_events(board).is_empty(),
		"level_finished's summary has \"actions\": the log (%d events)" % _log_size(board))
	var context: Dictionary = _last_summary.get("context", {})
	var context_keys: Array = context.keys()
	context_keys.sort()
	_check(context_keys == ["compact", "font_scale", "form", "lang", "reduced_motion", "timer", "touch_only", "tutorial"], "and \"context\" with its eight keys (%s)" % [context])
	_check(context.get("lang") == "en" and context.get("form") == "landscape" and context.get("compact") is bool and context.get("font_scale") is float
		and context.get("touch_only") == false and context.get("reduced_motion") == false and context.get("timer") == "standard"
		and context.get("tutorial") == ("opened" if opened_at_start else "none"),
		"the context says the interface as it is, in fixed words")
	_check(_last_summary.get("actions_overflow") is Dictionary and (_last_summary["actions_overflow"] as Dictionary).is_empty(), "and \"actions_overflow\" (empty)")
	var final_events: Array = _last_summary.get("actions", [])
	_check(not final_events.is_empty() and (final_events[-1] as Dictionary).get("k") == "skip", "the log ends with the last wave's events, no leave (%s)" % [(final_events[-1] as Dictionary).get("k") if not final_events.is_empty() else "-"])
	# The log was sent with the result: a restart from here is a new visit.
	board.call("restart_level")
	await _frames(1)
	_check(_kinds(_log_events(board)) == ["plan"], "a restart after the level ended starts a new log (%s)" % [_kinds(_log_events(board))])
	await _free_board(board)
	_check(_levels_left == left_before, "a level that ended sends no level_left when its board goes")

	# Menu after an action: level_left, once.
	board = _make_board({"level_number": _detail})
	await _frames(3)
	session = _session_of(board)
	board.call("close_dialog")
	await _frames(1)
	var op_type: int = _stocked_type(session)
	var free: Array[Vector2i] = _free_cells(session, 1)
	if op_type >= 0 and not free.is_empty():
		_arm(board, op_type)
		_click(_cell_center(board, free[0]))
	# Reading the resume state hands nothing over: this board stays in use.
	var state: Dictionary = board.call("get_resume_state")
	_check(state.get("action_log") is Dictionary and ((state["action_log"] as Dictionary).get("events") as Array).size() == _log_size(board), "get_resume_state() carries \"action_log\"")
	left_before = _levels_left
	finished_before = _levels_finished
	var attempts_before: int = _saves.call("get_attempts", _detail)
	_navigations.clear()
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_check(_navigations_to(&"level_select") >= 1, "Escape leaves for the level select")
	await _free_board(board)
	_check(_levels_left == left_before + 1 and _levels_finished == finished_before, "leaving after an action emits level_left once, and no level_finished")
	var left_events: Array = _last_left.get("actions", [])
	_check(_last_left.get("outcome") == "incomplete" and _last_left.get("level_number") == _detail and _last_left.get("first_win") == false
		and _last_left.get("attempt_no") == attempts_before + 1 and _saves.call("get_attempts", _detail) == attempts_before,
		"its summary: outcome incomplete, the attempt number the try would have had (%s), nothing counted in the save" % [_last_left.get("attempt_no")])
	_check(not left_events.is_empty() and _is_event(left_events[-1], "leave", {"to": "menu"}) and _last_left.get("context") is Dictionary and _last_left.get("timing") is Dictionary and _last_left.has("attempt_record"),
		"its last event is leave {to: menu}; context, timing and the attempt record are there")

	# Menu with nothing done: no level_left (the tutorial opened by itself).
	board = _make_board({"level_number": _detail})
	await _frames(3)
	left_before = _levels_left
	var untouched: Array = _kinds(_log_events(board))
	await _free_board(board)
	_check(_levels_left == left_before, "leaving a level with nothing done emits no level_left (%s)" % [untouched])

	# Only an auto-pulse: the game's own doing.
	var start: Dictionary = {"level_number": _detail, "turns": [], "current": []}
	board = _make_board({"level_number": _detail, "resume": start})
	await _frames(3)
	session = _session_of(board)
	_check(not board.call("is_dialog_open") and _kinds(_log_events(board)) == ["plan"], "a resumed board without a log: one plan, no tutorial")
	var pacer: WavePacer = board.get_node("WavePacer") as WavePacer
	pacer.set_process(false)
	var level: LevelData = board.get("level")
	var real_seconds: int = level.auto_pulse_seconds
	level.auto_pulse_seconds = 5
	pacer.level_loaded(session, level)
	var at: int = _log_size(board)
	pacer.step(3.0)
	pacer.step(3.0)
	pacer.step(3.0)
	level.auto_pulse_seconds = real_seconds
	_check(pacer.fired_count == 1 and not pacer.is_auto_firing(), "the countdown fired the pulse")
	_check_added(board, at, [["pulse", {"auto": true, "w": 1}]], "an auto-pulse: pulse {auto: true}")
	left_before = _levels_left
	await _free_board(board)
	_check(_levels_left == left_before, "leaving after only an auto-pulse emits no level_left")

	# Another level on the same board (the debug console): the old level is left.
	var next: int = _detail + 1 if _levels.call("has_level", _detail + 1) else -1
	if next > 0:
		board = _make_board({"level_number": _detail})
		await _frames(3)
		session = _session_of(board)
		board.call("close_dialog")
		if op_type >= 0 and not free.is_empty():
			board.call("place_operator_at", free[0], op_type)
		left_before = _levels_left
		board.call("load_level", next, false)
		await _frames(1)
		_check(_levels_left == left_before + 1 and _last_left.get("level_number") == _detail and _last_left.get("outcome") == "incomplete",
			"loading another level on the board leaves the old one: level_left once, with level %d (%s)" % [_detail, _last_left.get("level_number")])
		_check(_kinds(_log_events(board)) == ["plan"], "and the new level has a new log (%s)" % [_kinds(_log_events(board))])
		left_before = _levels_left
		await _free_board(board)
		_check(_levels_left == left_before, "the new level, with nothing done, is not left as an attempt")
	_check_no_errors("when the level ends or is left")


## The board's node at `path`, also while the board scrolls as one page
## (GameBoard's PageScroll/Page holds the grid, the layers and the HUD then).
func _layer(board: Node, path: String) -> Node:
	var node: Node = board.get_node_or_null(path)
	if node == null:
		node = board.get_node_or_null("PageScroll/Page/" + path)
	return node
