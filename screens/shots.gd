extends SceneTree
## The screenshot script and layout measurer (visual style spec 5.4).
##
##   godot --headless --path . --script res://screens/shots.gd        # measure
##   godot --path . --script res://screens/shots.gd                   # + PNGs
##   godot --path . --script res://screens/shots.gd -- --out /tmp/shots
##
## Runs res://src/main/main.tscn with the real autoloads and visits every
## screen at font scales 0.8, 1.0, 1.5 and 2.0, in normal and in high
## contrast (reduced motion on, so every picture is still):
##   the creator splash, title (its still stage picture; title_still the
##   same, named), the title at Light graphics with motion on (title_quiet:
##   no stage, the Quiet layout), the living stage frozen just before its
##   pulses cross (title_living: Full graphics, motion on,
##   TitleStageView.freeze_at(STAGE_FREEZE_AT)), the title with the play data question
##   (title_consent, spec 15.21; its age card title_age and terms card
##   title_terms, spec 15.28), level select, settings (each of its six
##   tabs), a board level (planning, --level, default 64, the last), a board with
##   waiting marks (board_waiting, spec 15.29: level WAITING_LEVEL after a
##   wave that left its waiting Observer unfed, WAITING_UNFED), a board
##   with its level cue on the status line (board_cue, spec 15.30: level
##   CUE_LEVEL just opened), a board with the HUD's Tutorial pill focused
##   (board_tutorial_pill, spec 15.30: level PILL_LEVEL), the follow-me
##   demo (spec 15.30 as amended 2026-12-11) on level FOLLOW_LEVEL with one
##   try that was not won and no star, motion on and its animation frozen
##   by hand at a fixed time (board_follow: wave 1, the first Kin being
##   turned, FollowPlan times; board_follow_move: wave 2, the Kin half way
##   along its slide), a hint press by press (HINT_SHOTS: board_hint_1, _2
##   and _3 on level HINT_LEVEL, board_hint_move, the last press of level
##   HINT_MOVE_LEVEL's second wave, which moves a piece, board_hint_ready
##   and board_hint_lost, where the help line says how to send the wave and
##   the way back), the result
##   screen of four attempts
##   (each with an analysis: a failure, a win below 3 stars and a 3-star win
##   on levels that give stars by points, both tabs, Summary and What
##   happened, where the screen has them: a 3-star win has only Summary; and
##   result_pieces, a win with a piece too many on a level that counts them), and every step of a tutorial (--tutorial,
##   default level 29: three steps, one with key and touch captions).
## The run marks every tutorial seen (SaveManager.mark_all_tutorials_seen(),
## spec 15.40), so no board opens its tutorial for a first visit by itself.
## On each it runs the layout measurer (screens/layout_measurer.gd): one row
## per fixed region ("page", "squeeze", "parent", every scroll, "text", "collapsed"), each
## "short by N" px. On the board and the tutorial it also checks that the HUD
## has no side rail (spec 15.34: row "rail", short by 1 while a HUD/Panel is
## there). The layout form follows --size (UiStyle.form_for(); with --touch
## a sideways size under 540 points tall is the sideways form, spec 15.35).
## Vertical scrolling is allowed only in the regions spec section 4 / 5.4
## names (SCROLL_OK; the board screen's PageScroll only where the HUD's
## layout_plan() took page_scroll, or above font scale 1.0; the result's
## outcome column only above font scale 1.0; the readouts where the HUD's
## plan took wing_scroll or header_scroll, spec 15.35;
## upright, above font scale 1.0, also the splash and title pages and the
## play data question's text, SCROLL_OK_PORTRAIT_LARGE; the play data
## cards' text where card_may_scroll() says so, SCROLL_OK_CARD, spec 15.28
## 4.4);
## every other region must be short by 0.
## SIDEWAYS_TUTORIAL_PINS: with --touch, a named region of a pinned
## tutorial level at a pinned sideways size may be short by at most its
## pin at font scale 2.0 (printed as PIN, not in the exit code).
##
## With a rendering display (not --headless) it also saves one PNG per state
## to --out DIR (default user://shots/), named
## <contrast>_<scale>_<screen>.png, e.g. normal_1.5_settings_controls.png.
## The result shots are named result_<attempt>_<tab>, attempt fail, win or
## win3 and tab summary or mistakes (e.g. normal_1.0_result_win_mistakes);
## --only result_win3 picks the 3-star win, --only mistakes every "What went
## wrong" tab, --only result every result shot.
## The attempts are played by the real GameSession: the failure is level
## ATTEMPT_LEVEL (29) with nothing placed, the 3-star win its stored solution
## (level 1 is guided and a one-move board, so its result says little), and the win
## below 3 stars a real play found at run time (_win_below_three()): the
## first level, in order, whose stored solution with one spare operator from
## its stock placed on wave 1 and kept wins short of 3 stars (one piece more
## than needed costs the efficiency bonus), else whose stored solution with
## one wave left as it was wins short of 3 stars. (Until the exact rule a
## first-wave arrangement left in place did that; no level allows it now,
## spec 15.12 "every wave asks for a move".)
##
## Options after `--`:
##   --out DIR        where the PNGs go (default user://shots/)
##   --size WxH       window size (default 1280x720; 960x540 = compact layout)
##   --only a,b       only shots whose name (without the contrast and scale
##                    prefix, e.g. settings_sound, result_fail_mistakes,
##                    tutorial_level_01_step_2) contains one of these texts;
##                    a text that matches no shot fails the run (exit 253)
##   --scales a,b     font scales (default 0.8,1.0,1.5,2.0)
##   --level N        the board level (default 64)
##   --tutorial N     the tutorial level (default 29)
##   --lang CODE      the game's language (spec 15.22; an I18n.LANGUAGES
##                    code, default en); PNG names then start with CODE_
##   --touch          a touch phone with no key pressed (spec 15.23:
##                    KeyHints.touch_override = 1, put back at the end): no
##                    keycaps, no key hint lines, no Controls settings tab
##                    (its shot is skipped); PNG names then start with touch_
##   --stage-at a,b   also shoot the living title stage frozen after the
##                    lead of dark plus each of these numbers of steps
##                    (title_living_at_<steps>, e.g. 4.5; for look checks)
##   --verbose        print every region, not only the short ones
##
## Exit code = number of regions short by more than 0 (max 250; 251 = the
## run hung, 252 = the autoloads are missing or an option is bad, 253 = an
## --only text matched no shot). Progress and settings go to
## scratch files; the player's files are never written.

const MainScript := preload("res://src/main/main.gd")
const LayoutMeasurer := preload("res://screens/layout_measurer.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const TitleStage := preload("res://src/systems/title_stage.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
## Where title_living freezes the stage: the lead of dark, then five steps
## (the pulses in the glass, about to cross).
const STAGE_FREEZE_AT: float = TitleStage.LEAD_SECONDS + 5.0 * TitleStage.STEP_SECONDS
const UiStyle := preload("res://src/ui/ui_style.gd")
## Frames a sideways level select or Settings needs to take its give-way
## steps and settle (_settle_sideways()).
const SIDEWAYS_SETTLE_FRAMES: int = 12
const TitleScreen := preload("res://src/menus/title_screen.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://shots_save.cfg"
const SCRATCH_SETTINGS: String = "user://shots_settings.cfg"
const DEFAULT_OUT: String = "user://shots/"
const DEFAULT_SCALES: Array[float] = [0.8, 1.0, 1.5, 2.0]
const WATCHDOG_SEC: float = 900.0
## The result attempts and tabs, in shot names result_<tag>_<tab>.
const RESULT_TAGS: Array[String] = ["fail", "win", "win3"]
const RESULT_TABS: Array[String] = ["summary", "mistakes"]
## A win on a level that counts pieces: no tab, one shot, result_pieces.
const RESULT_PIECES: String = "pieces"
## The seconds of planning (x) and of the pulse (y) of each wave of a result.
const RESULT_WAVE_SEC: Vector2 = Vector2(72.0, 9.0)
## _rest_board(): how long the board's own time runs before a picture of a
## hint, in steps no longer than one frame may be (GameBoard.FOLLOW_MAX_FRAME_SEC).
const REST_STEPS: int = 14
const REST_STEP_SEC: float = 0.1

## The most frames the fit of a result screen may take (_settle_result()).
const RESULT_SETTLE_FRAMES: int = 40
## The level of the failure and the 3-star win (level 1 is guided and one move).
const ATTEMPT_LEVEL: int = 29
const MAX_TUTORIAL_STEPS: int = 12
const SETTINGS_TABS: Array[StringName] = [&"display", &"motion", &"sound", &"screen_reader", &"controls", &"progress"]
## ScrollContainer names that may scroll vertically, per screen kind.
const SCROLL_OK: Dictionary = {
	&"splash": [],
	&"title": [],
	&"level_select": ["Scroll"],
	&"settings": ["Scroll"],
	&"game": [],
	&"tutorial": [],
	&"level_complete": ["SummaryScroll", "Scroll"],
}
## Extra scroll regions allowed above font scale 1.0 (spec 4.4: the outcome
## column scrolls inside itself only at large scales; portrait: the board
## screen may scroll as one page, GameBoard's PageScroll).
const SCROLL_OK_LARGE: Dictionary = {
	&"level_complete": ["OutcomeScroll"],
	&"game": ["PageScroll"],
	&"tutorial": ["PageScroll"],
}
## Extra scroll regions allowed above font scale 1.0 in the portrait form
## only (spec 15.25): the splash and the title scroll as one page, and the
## play data question's text scrolls inside "Body" (its buttons stay on
## screen). At font scale 1.0 and below none of them may scroll.
const SCROLL_OK_PORTRAIT_LARGE: Dictionary = {
	&"splash": ["Scroll"],
	&"title": ["Scroll", "Body"],
}
## Extra scroll regions allowed at every font scale in the sideways phone
## form (spec 15.35, amended 2026-12-03: the menus are laid out at the
## phone's own size, 280-390 px high): the splash's note scrolls above its
## Continue strip, the title scrolls as one page and the play data card's
## text inside "Body", and the result screen's outcome column scrolls
## inside itself beside the tabs. Headers, tab rows and footers still must
## fit (the page, parent and text rows measure them).
const SCROLL_OK_SIDEWAYS: Dictionary = {
	&"splash": ["Scroll"],
	&"title": ["Scroll", "Body"],
	&"level_complete": ["OutcomeScroll"],
}
## The play data cards (spec 15.28, 4.4), beyond the rules above. Each
## allowance is as narrow as the card's header says (play_data_consent.gd,
## FIT), so a change that makes a card scroll where it fitted is reported:
##   title_age      never: the question has no body text.
##   title_terms    "Body" at every size and scale: the card carries the whole
##                  Detailed description (the full words, not a summary).
##   title_consent  "Body" upright and sideways at every scale (the three stacked buttons
##                  leave the text too little room at 360x560 in the longer
##                  languages), and on a compact landscape window (960x540)
##                  above font scale 1.0, where the privacy link line no
##                  longer fits. At 1280x720 it must fit at every scale.
## A scrolling Body is a focus stop with keyboard scrolling, the whole text
## is in the card's announcement, and the title and the buttons stay on
## screen (the page, parent and text rows still measure them).
const SCROLL_OK_CARD: Array[String] = ["Body"]
const CARD_SHOTS: Array[String] = ["title_consent", "title_age", "title_terms"]
## board_waiting (spec 15.29): the level, and the actions that, after wave 1's
## stored solution, leave its waiting Observer unfed (one mark, level goes on).
const WAITING_LEVEL: int = 57
## board_cue / board_tutorial_pill (spec 15.30): a level with a cue, and
## one without (the pill is focused there).
const CUE_LEVEL: int = 35
const PILL_LEVEL: int = 41
const WAITING_UNFED: Array = [{"op": "remove", "pos": [4, 7]}]
## board_follow / board_follow_move (spec 15.30 as amended 2026-12-11): the
## level whose follow-me demo is shot (wave 1: two placements, one turned;
## wave 2: a move).
const FOLLOW_LEVEL: int = 14
## board_hint_*: the level of the hint pictures (its first wave: one Kin to
## place; the Rewind button is shown, so a try that can't be won lights it),
## and one whose second wave moves a Kin.
const HINT_LEVEL: int = 29
const HINT_MOVE_LEVEL: int = 14
## The shot -> the hint tier it must show (HintPlanner.TIER_*).
const HINT_SHOTS: Dictionary[String, int] = {
	"board_hint_1": HintPlanner.TIER_BROAD,
	"board_hint_2": HintPlanner.TIER_CELL,
	"board_hint_3": HintPlanner.TIER_EXACT,
	"board_hint_move": HintPlanner.TIER_EXACT,
	"board_hint_ready": HintPlanner.TIER_SOLVED,
	"board_hint_lost": HintPlanner.TIER_LOST,
}
## Short regions the sideways phone tutorial may still have at font scale
## 2.0 (spec 15.35), by name: size -> {tutorial level: {"<region> <node>":
## px}}. The region is a measurer row ("page", "parent", "squeeze", "text")
## and the node the path its detail names ("page Tutorial/Panel" for a row
## "page short by 4 (Tutorial/Panel at ...)"); a row that names more than
## one node ("+1 more") is never pinned. With --touch only. They may only
## fall: a region short by more than its pin, or with no pin, fails;
## test_hud_layout_smoke's SIDEWAYS TUTORIAL pass opens every step of every
## level at SIDEWAYS_TUTORIAL_SIZES (font 1.0 and 2.0, en) and also fails a
## pin that is no longer taken. Empty: the card is planned to hold every
## step (src/ui/tutorial_layout.gd, two columns on a sideways phone), the SE
## 1st gen (568x270) included.
const SIDEWAYS_TUTORIAL_PINS: Dictionary = {}
## The sideways phones of that gate: the Galaxy S20 (752x290), the iPhone
## SE 2nd gen (667x325) and the named exception, the SE 1st gen (568x270).
const SIDEWAYS_TUTORIAL_SIZES: Array[Vector2] = [Vector2(752.0, 290.0), Vector2(667.0, 325.0), Vector2(568.0, 270.0)]


## The name a SIDEWAYS_TUTORIAL_PINS entry gives the measurer row `row`:
## "<region> <node path>", or "" when the row names more than one node.
static func pin_name(row: Dictionary) -> String:
	var detail: String = String(row.get("detail", ""))
	if detail.is_empty() or detail.contains("(+"):
		return ""
	return "%s %s" % [String(row.get("region", "")), detail.get_slice(" at ", 0)]


## The px the tutorial of `level` may be short by in row `row` on the
## sideways phone `size_key` ("752x290") at font scale `scale` (0 when it
## has no pin; see SIDEWAYS_TUTORIAL_PINS).
static func tutorial_pin(size_key: String, level: int, scale: float, row: Dictionary) -> float:
	if scale < 2.0 - 0.01:
		return 0.0
	var pins: Dictionary = (SIDEWAYS_TUTORIAL_PINS.get(size_key, {}) as Dictionary).get(level, {}) as Dictionary
	var name: String = pin_name(row)
	return 0.0 if name.is_empty() else float(pins.get(name, 0.0))


## True when the play data card of `shot` may scroll its Body in `view` at
## font scale `scale` (see SCROLL_OK_CARD).
static func card_may_scroll(shot: String, view: Vector2, scale: float, portrait: bool) -> bool:
	match shot:
		"title_terms":
			return true
		"title_consent":
			return portrait or UiStyle.form() == UiStyle.FORM_SIDEWAYS or (UiStyle.is_compact(view) and scale > 1.0 + 0.01)
	return false


## The layout measurer's rows for `screen` (of kind `kind`, shot name
## `shot`) in `view` at font scale `scale`, `portrait` in the upright form:
## the scroll regions this screen may use (SCROLL_OK and the rules above),
## and on the board and the tutorial the "rail" row. _shoot() measures with
## it, and test_hud_layout_smoke's sideways tutorial gate too.
static func measure_screen(screen: Control, view: Rect2, kind: StringName, shot: String, scale: float, portrait: bool) -> Array[Dictionary]:
	var allowed: PackedStringArray = PackedStringArray(SCROLL_OK.get(kind, []))
	if card_may_scroll(shot, view.size, scale, portrait):
		allowed.append_array(PackedStringArray(SCROLL_OK_CARD))
	# The board screen scrolls as one page only where its layout plan gave
	# way that far (BoardLayout's page_scroll, spec 15.34), or above font
	# scale 1.0 (SCROLL_OK_LARGE).
	var hud: Node = screen.find_child("HUD", true, false)
	if (kind == &"game" or kind == &"tutorial") and hud != null and hud.has_method(&"layout_plan") \
			and (hud.call(&"layout_plan") as Dictionary).get(&"steps", []).has(&"page_scroll"):
		allowed.append("PageScroll")
	if UiStyle.form() == UiStyle.FORM_SIDEWAYS:
		allowed.append_array(PackedStringArray(SCROLL_OK_SIDEWAYS.get(kind, [])))
	if scale > 1.0 + 0.01:
		allowed.append_array(PackedStringArray(SCROLL_OK_LARGE.get(kind, [])))
		if portrait:
			allowed.append_array(PackedStringArray(SCROLL_OK_PORTRAIT_LARGE.get(kind, [])))
	# Readouts that scroll (BoardLayout's wing_scroll and header_scroll, spec
	# 15.35) lie past their pane's edges by design: they count as scrolled.
	var scrolled: Array[Control] = []
	if (kind == &"game" or kind == &"tutorial") and hud != null and hud.has_method(&"wing_scrolls"):
		var wings: Dictionary = hud.call(&"wing_scrolls") as Dictionary
		for id: Variant in wings:
			for part: Control in ((wings[id] as Dictionary)["parts"] as Array[Control]):
				scrolled.append(part)
	var rows: Array[Dictionary] = LayoutMeasurer.measure(screen, view, allowed, scale, scrolled)
	if kind == &"game" or kind == &"tutorial":
		# No side rail any more (spec 15.34): the HUD's parts stand on the
		# stage in their plan rects.
		var rail: Control = screen.get_node_or_null("HUD/Panel") as Control
		if rail == null:
			rail = screen.find_child("ControlPanel", true, false) as Control
		rows.append({"region": "rail", "short_by": 1.0 if rail != null else 0.0,
			"detail": "a side panel %s is on the board" % rail.name if rail != null else "no side rail"})
	return rows


var _events: Node = null
var _saves: Node = null
var _levels: Node = null
var _settings: Node = null
var _main: Control = null
var _scratch_save: String = SCRATCH_SAVE
var _scratch_settings: String = SCRATCH_SETTINGS
var _real_save_path: String = ""
var _real_settings_path: String = ""
var _done: bool = false
## The win below 3 stars is named once a run (_result_attempts()).
var _win_below_told: bool = false

var _out_dir: String = DEFAULT_OUT
var _size: Vector2i = Vector2i(1280, 720)
var _only: PackedStringArray = PackedStringArray()
var _scales: Array[float] = DEFAULT_SCALES.duplicate()
var _level: int = GameTypes.LEVEL_COUNT
var _tutorial_level: int = ATTEMPT_LEVEL
var _verbose: bool = false
var _stage_at: PackedStringArray = []
## --touch: key hints hidden as on a touch phone (KeyHints).
var _touch: bool = false
var _lang: String = "en"
var _render: bool = false

var _states: int = 0
## The --only texts that matched at least one visited (or missing) shot.
var _only_matched: Dictionary = {}
var _short: int = 0
## Short regions within a SIDEWAYS_TUTORIAL_PINS pin (not in the exit code).
var _pinned: int = 0
var _shots: int = 0
var _scale: float = 1.0
var _contrast: String = "normal"


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	if _done:
		return
	print("FAIL  the run did not finish within %d s" % int(WATCHDOG_SEC))
	_restore()
	quit(251)


## Reads the options after `--`. Returns false (and prints why) on a bad one.
func _parse_args(args: PackedStringArray) -> bool:
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		var value: String = args[i + 1] if i + 1 < args.size() else ""
		match arg:
			"--out":
				_out_dir = value if value.ends_with("/") else value + "/"
				i += 1
			"--size":
				var parts: PackedStringArray = value.to_lower().split("x")
				if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
					print("bad --size '%s' (use WxH)" % value)
					return false
				_size = Vector2i(parts[0].to_int(), parts[1].to_int())
				i += 1
			"--only":
				_only = value.split(",", false)
				i += 1
			"--scales":
				_scales.clear()
				for part: String in value.split(",", false):
					_scales.append(part.to_float())
				i += 1
			"--level":
				_level = value.to_int()
				i += 1
			"--tutorial":
				_tutorial_level = value.to_int()
				i += 1
			"--lang":
				_lang = value
				i += 1
			"--stage-at":
				_stage_at.clear()
				for part: String in value.split(",", false):
					_stage_at.append(part)
				i += 1
			"--verbose":
				_verbose = true
			"--touch":
				_touch = true
			_:
				print("unknown option '%s'" % arg)
				return false
		i += 1
	return true


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	if not _parse_args(OS.get_cmdline_user_args()):
		_done = true
		quit(252)
		return
	_render = DisplayServer.get_name() != "headless"
	_events = root.get_node_or_null("GameEvents")
	_saves = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_settings = root.get_node_or_null("SettingsManager")
	if _events == null or _saves == null or _levels == null or _settings == null:
		print("FAIL  the autoloads are missing")
		_done = true
		quit(252)
		return
	print("=== screenshots and layout measurer (style spec 5.4) at %dx%d ===" % [_size.x, _size.y])
	if _render:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
		print("PNGs go to %s" % ProjectSettings.globalize_path(_out_dir))
	else:
		print("headless: measuring only, no PNGs")

	# Scratch files per process, so several runs (one per language or size)
	# can measure at the same time.
	_scratch_save = SCRATCH_SAVE.replace(".cfg", "_%d.cfg" % OS.get_process_id())
	_scratch_settings = SCRATCH_SETTINGS.replace(".cfg", "_%d.cfg" % OS.get_process_id())
	_real_save_path = _saves.get(&"save_path")
	_saves.set(&"save_path", _scratch_save)
	_saves.call(&"load_from_disk")
	_saves.call(&"reset_progress")
	# Levels 1 (3 stars) and 11 (2 stars) won, level 12 open: scores inside
	# their own star bands. Every tutorial seen: no board opens one by itself.
	# (Level 11 is the 55-level 2; the first stretch 2-10 has no record.)
	_saves.call(&"record_result", 1, 230, 3)
	_saves.call(&"record_result", 11, 170, 2)
	_saves.call(&"mark_all_tutorials_seen")
	_real_settings_path = _settings.get(&"settings_path")
	if FileAccess.file_exists(_scratch_settings):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_scratch_settings))
	_settings.set(&"settings_path", _scratch_settings)
	_settings.call(&"load_from_disk")
	_settings.call(&"set_reduced_motion", true)
	_settings.call(&"set_color_blind_mode", &"off")
	if _lang != "en":
		_settings.call(&"set_language", StringName(_lang))
		if _settings.get(&"language") != StringName(_lang):
			print("bad --lang '%s'" % _lang)
			_restore()
			_done = true
			quit(252)
			return
		print("language: %s" % _lang)

	if _touch:
		KeyHints.touch_override = 1
		(KeyHints.shared() as KeyHints).reset()
		print("touch: key hints hidden (KeyHints)")

	# The title's stage picks its takes from the visit count: pin it.
	TitleScreen.stage_visit_override = 0
	root.size = Vector2i(Vector2(_size) * DisplayServer.screen_get_scale())
	# With --touch a short sideways size is the sideways form (spec 15.35).
	UiStyle.set_form(UiStyle.form_for(Vector2(_size), UiStyle.FORM_LANDSCAPE, _touch))
	await _frames(2)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(_main)
	# Pictures at the stored graphics level: slow frames while capturing
	# must not switch to Light (src/main/graphics_guard.gd).
	var guard: Node = _main.get_node_or_null("GraphicsGuard")
	if guard != null:
		guard.set(&"watch_override", 0)
	await _frames(4)

	for high_contrast: bool in [false, true]:
		_contrast = "high" if high_contrast else "normal"
		_settings.call(&"set_high_contrast", high_contrast)
		for scale: float in _scales:
			_scale = scale
			_settings.call(&"set_font_scale", scale)
			await _frames(2)
			print("")
			print("--- %s contrast, font scale %.1f ---" % [_contrast, scale])
			await _visit_all()

	_main.queue_free()
	await _frames(2)
	_restore()
	_done = true
	print("")
	print("=== %d state(s) measured, %d PNG(s) saved, %d region(s) short by more than 0 ===" % [_states, _shots, _short])
	if _pinned > 0:
		print("    (%d more short region(s) within SIDEWAYS_TUTORIAL_PINS)" % _pinned)
	var unmatched: PackedStringArray = PackedStringArray()
	for part: String in _only:
		if not _only_matched.has(part):
			unmatched.append(part)
	if not unmatched.is_empty():
		print("FAIL  --only %s matched no shot (names: splash, title, title_quiet, title_still, title_living, title_consent, title_age, title_terms, level_select, settings_<tab>, game_level_NN, board_waiting, board_cue, board_tutorial_pill, board_follow, board_follow_move, board_hint_<1|2|3|move|ready|lost>, result_<fail|win|win3>_<summary|mistakes>, tutorial_level_NN_step_N)" % ",".join(unmatched))
		quit(253)
		return
	quit(mini(_short, 250))


func _restore() -> void:
	TitleScreen.stage_visit_override = -1
	if _touch:
		KeyHints.touch_override = -1
		(KeyHints.shared() as KeyHints).reset()
	if _saves != null and not _real_save_path.is_empty():
		_saves.call(&"reset_progress")
		_saves.call(&"flush")
		if FileAccess.file_exists(_scratch_save):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_scratch_save))
		_saves.set(&"save_path", _real_save_path)
		_saves.call(&"load_from_disk")
		_real_save_path = ""
	if _settings != null and not _real_settings_path.is_empty():
		_settings.call(&"flush")
		_settings.set(&"settings_path", _real_settings_path)
		_settings.call(&"load_from_disk")
		if FileAccess.file_exists(_scratch_settings):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_scratch_settings))
		_real_settings_path = ""


## True when shot `shot` passes the --only filter.
func _wanted(shot: String) -> bool:
	if _only.is_empty():
		return true
	for part: String in _only:
		if shot.contains(part):
			return true
	return false


## True when any shot in `shots` passes the --only filter. Gates a screen on
## the names of the shots it would take, so a text that names only one of
## them (result_win3, mistakes, step_2) still opens the screen.
func _any_wanted(shots: PackedStringArray) -> bool:
	for shot: String in shots:
		if _wanted(shot):
			return true
	return false


## Records which --only texts `shot` matched (for the exit-253 check).
func _note_match(shot: String) -> void:
	for part: String in _only:
		if shot.contains(part):
			_only_matched[part] = true


func _navigate(screen: StringName, params: Dictionary = {}) -> void:
	_events.emit_signal(&"navigate", screen, params)
	await _frames(4)


# Sideways, level select and Settings give way one step a frame (ONE FULL
# ROW in their headers) and settle a few frames later: the shot waits for
# the screen the player sees. Other forms take no step, so no wait.
func _settle_sideways() -> void:
	if UiStyle.form() == UiStyle.FORM_SIDEWAYS:
		await _frames(SIDEWAYS_SETTLE_FRAMES)


func _screen() -> Control:
	var node: Variant = _main.get(&"current_screen")
	return node as Control if node is Control else null


# The title's stage (TitleStageView.freeze_at()) stopped at `seconds` after
# a fresh start, so its picture is the same on every run.
func _freeze_stage(seconds: float) -> void:
	var screen: Control = _screen()
	if screen == null or not screen.has_method(&"stage_view"):
		return
	var view: Control = screen.call(&"stage_view") as Control
	if view != null and view.has_method(&"freeze_at"):
		view.call(&"freeze_at", seconds)


func _visit_all() -> void:
	if _wanted("splash"):
		await _navigate(&"splash")
		await _shoot("splash", &"splash")
	if _wanted("title"):
		await _navigate(&"title")
		_freeze_stage(0.0)
		await _shoot("title", &"title")
	# The title without a stage (Light graphics, motion on: the Quiet layout,
	# its pills lighting in turn) and with its one still picture (reduced
	# motion; the "title" shot above is taken so too, since shots run with
	# reduced motion on).
	if _wanted("title_quiet"):
		var graphics: StringName = _settings.get(&"graphics")
		_settings.call(&"set_graphics", &"light", false)
		_settings.call(&"set_reduced_motion", false)
		await _navigate(&"title")
		# Motion is on here, so Main's cover fade runs: wait it out, or the
		# picture is the screen half way under the cover.
		await create_timer(MainScript.FADE_SEC + 0.1).timeout
		await _shoot("title_quiet", &"title")
		_settings.call(&"set_reduced_motion", true)
		_settings.call(&"set_graphics", graphics, false)
		await _frames(2)
	if _wanted("title_still"):
		_settings.call(&"set_reduced_motion", true)
		await _navigate(&"title")
		_freeze_stage(0.0)
		await _shoot("title_still", &"title")
	# The living stage (Full graphics, motion on) frozen at STAGE_FREEZE_AT:
	# both pulses in the glass, just before they cross.
	if _wanted("title_living"):
		var graphics_now: StringName = _settings.get(&"graphics")
		_settings.call(&"set_graphics", &"full", false)
		_settings.call(&"set_reduced_motion", false)
		await _navigate(&"title")
		# Motion is on here too: wait Main's cover fade out, as title_quiet does.
		await create_timer(MainScript.FADE_SEC + 0.1).timeout
		_freeze_stage(STAGE_FREEZE_AT)
		await _frames(1)
		await _shoot("title_living", &"title")
		for steps: String in _stage_at:
			_freeze_stage(TitleStage.LEAD_SECONDS + steps.to_float() * TitleStage.STEP_SECONDS)
			await _frames(1)
			await _shoot("title_living_at_%s" % steps, &"title")
		_settings.call(&"set_reduced_motion", true)
		_settings.call(&"set_graphics", graphics_now, false)
		await _frames(2)
	if _wanted("title_consent"):
		await _navigate(&"title")
		var title_screen: Control = _screen()
		var dialog: Control = title_screen.call(&"show_consent") as Control if title_screen != null and title_screen.has_method(&"show_consent") else null
		await _frames(3)
		await _shoot("title_consent", &"title")
		if dialog != null and is_instance_valid(dialog):
			dialog.queue_free()
			await _frames(1)
	# The age card and the terms card (spec 15.28, 4.4).
	for card: Array in [["title_age", &"age"], ["title_terms", &"terms"]]:
		if not _wanted(card[0]):
			continue
		await _navigate(&"title")
		var card_title: Control = _screen()
		var card_dialog: Control = card_title.call(&"show_consent", card[1]) as Control if card_title != null and card_title.has_method(&"show_consent") else null
		await _frames(3)
		await _shoot(card[0], &"title")
		if card_dialog != null and is_instance_valid(card_dialog):
			card_dialog.queue_free()
			await _frames(1)
	if _wanted("level_select"):
		await _navigate(&"level_select")
		await _settle_sideways()
		await _shoot("level_select", &"level_select")
	var settings_wanted: bool = false
	for tab: StringName in SETTINGS_TABS:
		settings_wanted = settings_wanted or _wanted("settings_%s" % tab)
	if settings_wanted:
		await _navigate(&"settings", {"return_to": &"title", "return_params": {}})
		for tab: StringName in SETTINGS_TABS:
			var shot: String = "settings_%s" % tab
			if not _wanted(shot):
				continue
			if _touch and tab == &"controls":
				continue  # hidden on a touch phone
			_screen().call(&"select_tab", tab)
			await _frames(3)
			await _settle_sideways()
			await _shoot(shot, &"settings")
	if _wanted("game_level_%02d" % _level):
		await _visit_board()
	if _wanted("board_waiting"):
		await _visit_board_waiting()
	if _wanted("board_cue"):
		await _visit_board_cue()
	if _wanted("board_tutorial_pill"):
		await _visit_board_pill()
	if _any_wanted(PackedStringArray(["board_follow", "board_follow_move"])):
		await _visit_board_follow()
	for shot: String in HINT_SHOTS:
		if _wanted(shot):
			await _visit_board_hint(shot, HINT_SHOTS[shot])
	var result_shots: PackedStringArray = PackedStringArray()
	for tag: String in RESULT_TAGS:
		for tab: String in RESULT_TABS:
			result_shots.append("result_%s_%s" % [tag, tab])
	result_shots.append("result_" + RESULT_PIECES)
	if _any_wanted(result_shots):
		await _visit_results()
	if _any_wanted(_tutorial_shots()):
		await _visit_tutorial()


## The names a tutorial visit can take (the step count is known only once the
## level is loaded; MAX_TUTORIAL_STEPS covers every level).
func _tutorial_shots() -> PackedStringArray:
	var shots: PackedStringArray = PackedStringArray()
	for step: int in MAX_TUTORIAL_STEPS:
		shots.append("tutorial_level_%02d_step_%d" % [_tutorial_level, step + 1])
	return shots


func _visit_board() -> void:
	await _navigate(&"game", {"level_number": _level})
	var board: Control = _screen()
	if board == null:
		_report_missing("game_level_%02d" % _level)
		return
	_hold_board(board)
	await _frames(3)
	await _shoot("game_level_%02d" % _level, &"game")


## The board after a wave that left the waiting Observer unfed: one mark on
## its cell and its HUD row, "Waiting: -50" in the wave's banner (let run
## out, so the cell is in view).
func _visit_board_waiting() -> void:
	await _navigate(&"game", {"level_number": WAITING_LEVEL})
	var board: Control = _screen()
	if board == null:
		_report_missing("board_waiting")
		return
	_hold_board(board)
	var session: GameSession = board.get(&"session") as GameSession
	board.call(&"play_solution_step")
	session.apply_actions(WAITING_UNFED)
	board.call(&"refresh_from_session")
	board.call(&"start_pulse")
	board.call(&"skip_replay")
	board.call(&"_process", 10.0)
	await _after_pulse()
	var marks: int = 0
	for index: int in session.level.collectors.size():
		marks += session.zone_waiting(index)
	if marks == 0:
		_note_match("board_waiting")
		_short += 1
		print("  SHORT board_waiting: the board opened, but the unfed wave left no waiting mark")
		return
	await _shoot("board_waiting", &"game")


## A level that brings something new, just opened: its cue on the status
## line (spec 15.30).
func _visit_board_cue() -> void:
	await _navigate(&"game", {"level_number": CUE_LEVEL})
	var board: Control = _screen()
	if board == null:
		_report_missing("board_cue")
		return
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await _frames(3)
	if not bool(board.call(&"is_cue_shown")):
		_note_match("board_cue")
		_short += 1
		print("  SHORT board_cue: the board opened, but its cue is not on the status line")
		return
	await _shoot("board_cue", &"game")


## The HUD's Tutorial pill with the keyboard focus (spec 15.30).
func _visit_board_pill() -> void:
	await _navigate(&"game", {"level_number": PILL_LEVEL})
	var board: Control = _screen()
	if board == null:
		_report_missing("board_tutorial_pill")
		return
	_hold_board(board)
	var hud: Node = board.find_child("HUD", true, false)
	var pill: Control = hud.get(&"tutorial_button") as Control if hud != null else null
	if pill == null or not pill.is_visible_in_tree():
		_report_missing("board_tutorial_pill")
		return
	pill.grab_focus()
	await _frames(3)
	await _shoot("board_tutorial_pill", &"game")


## The follow-me demo (spec 15.30 as amended 2026-12-11) on FOLLOW_LEVEL:
## the save gets one try that was not won and no star (the run's own save is
## put back after), motion is on for these two shots only (the shots run
## with reduced motion, which has no animation), and the board's own frame
## loop is stopped, so the animation stands where _follow_freeze() puts it.
func _visit_board_follow() -> void:
	_saves.call(&"reset_progress")
	_saves.call(&"mark_all_tutorials_seen")
	_saves.call(&"note_fail", FOLLOW_LEVEL)
	_settings.call(&"set_reduced_motion", false)
	if _wanted("board_follow"):
		var board: Control = await _open_follow_board("board_follow")
		if board != null:
			# Wave 1, in the first step's tap beat (THE TAP CYCLE: the
			# steps in the file's order, [2,0] first): the first Kin's
			# ghost shows its tap ring before it turns down; the second
			# step has not started.
			var at: float = FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC + 0.25 * FollowPlan.TAP_SEC
			await _follow_freeze(board, at, "board_follow")
	if _wanted("board_follow_move"):
		var board_2: Control = await _open_follow_board("board_follow_move")
		if board_2 != null:
			# Wave 1 as stored, pulsed; the wave banner run out; then wave
			# 2's demo, half way along the slide.
			board_2.call(&"play_solution_step")
			board_2.call(&"start_pulse")
			board_2.call(&"skip_replay")
			board_2.call(&"_process", 10.0)
			board_2.call(&"_process", 1.0 / 60.0)
			await _follow_freeze(board_2, FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC + 0.5 * FollowPlan.SLIDE_SEC, "board_follow_move")
	_settings.call(&"set_reduced_motion", true)
	_saves.call(&"reset_progress")
	_saves.call(&"record_result", 1, 230, 3)
	_saves.call(&"record_result", 11, 170, 2)
	_saves.call(&"mark_all_tutorials_seen")
	await _frames(2)


## Opens FOLLOW_LEVEL for `shot` with its frame loop and its wave clock
## stopped and Main's cover fade (motion is on) waited out. Returns null,
## reported, when the board did not open.
func _open_follow_board(shot: String) -> Control:
	await _navigate(&"game", {"level_number": FOLLOW_LEVEL})
	var board: Control = _screen()
	if board == null or not board.has_method(&"follow_hold"):
		_report_missing(shot)
		return null
	board.set_process(false)
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await create_timer(MainScript.FADE_SEC + 0.1).timeout
	# The demo starts once the game has been quiet for a moment
	# (GameBoard.FOLLOW_QUIET_SEC after the entry line and the cue): one
	# long frame by hand is that moment and the start.
	board.call(&"_process", 1.0)
	return board


## Moves the follow-me animation that plays on `board` to `seconds` after
## its start by hand and shoots it as `shot`; a board with no animation
## playing, or one already past that time, is reported as short.
func _follow_freeze(board: Control, seconds: float, shot: String) -> void:
	var now: float = float(board.get(&"_follow_time"))
	if not bool(board.call(&"follow_hold")) or now > seconds:
		_note_match(shot)
		_short += 1
		print("  SHORT %s: the board opened, but the follow-me animation is not playing before %.2f s (%.2f)" % [shot, seconds, now])
		return
	# One frame moves the animation on by GameBoard.FOLLOW_MAX_FRAME_SEC at
	# most, so the time is run in frames.
	var left: float = seconds - now
	while left > 0.0001:
		board.call(&"_process", minf(0.05, left))
		left -= 0.05
	var pose: Dictionary = board.call(&"follow_pose")
	if pose.is_empty() or pose.get("done", true) == true:
		_note_match(shot)
		_short += 1
		print("  SHORT %s: the follow-me animation ended before its pose at %.2f s" % [shot, seconds])
		return
	await _frames(3)
	await _shoot(shot, &"game")


## A hint on the board (spec 15.17), pressed until `tier` shows: from the
## empty board, from the second wave of HINT_MOVE_LEVEL, from the stored
## moves of the wave (ready), or after a wave with nothing on the board, which
## no later wave makes good (lost). Reported as short when the presses end on
## another tier.
func _visit_board_hint(shot: String, tier: int) -> void:
	await _navigate(&"game", {"level_number": HINT_MOVE_LEVEL if shot == "board_hint_move" else HINT_LEVEL})
	var board: Control = _screen()
	if board == null:
		_report_missing(shot)
		return
	_hold_board(board)
	if tier == HintPlanner.TIER_SOLVED or shot == "board_hint_move":
		board.call(&"play_solution_step")
	if tier == HintPlanner.TIER_LOST or shot == "board_hint_move":
		board.call(&"start_pulse")
		board.call(&"skip_replay")
		board.call(&"_process", 10.0)
		await _after_pulse()
	await _frames(3)
	var shown: int = int(board.call(&"show_hint"))
	while shown != tier and shown != HintPlanner.TIER_NONE:
		shown = int(board.call(&"show_hint"))
	if shown != tier:
		_note_match(shot)
		_short += 1
		print("  SHORT %s: the board opened, but no press of the hint shows it" % shot)
		return
	await _rest_board(board)
	await _shoot(shot, &"game")


## After a pulse that the tool skipped: the highlights a replay leaves where
## something stood (reduced motion; a one-shot effect lives two
## UiStyle.LIGHT_EASE_MIN, in real seconds) have risen and fallen, so the
## picture shows no light of a moment that is over.
func _after_pulse() -> void:
	await create_timer(2.0 * UiStyle.LIGHT_EASE_MIN + 0.3).timeout


## Lets the board come to rest before a picture: its lights ease in over
## UiStyle.LIGHT_EASE_MIN (the hint's frame and lit stream) and the last
## highlights of a skipped replay fall, so the picture is what a player sees
## a second later, not a frame of the way there.
func _rest_board(board: Control) -> void:
	for i: int in REST_STEPS:
		board.call(&"_process", REST_STEP_SEC)
		await process_frame


## Plays level `number` headless: `plan` "none" (nothing placed) or
## "solution" (the stored solution, re-planned every turn). Returns the
## finished session, or null.
func _play(number: int, plan: String) -> GameSession:
	var level: Variant = _levels.call(&"load_level", number)
	if level == null:
		return null
	var session: GameSession = GameSession.create(level)
	var turns: int = 0
	while not session.is_finished and turns < 200:
		if plan == "solution":
			session.apply_actions(session.solution_actions_for_current_turn())
		session.resolve_pulse()
		turns += 1
	return session if session.is_finished else null


## A real win below 3 stars (the header): for each level in order that gives
## its stars by points (`pieces`: that counts pieces instead; its result has
## no tab, RESULT_PIECES), the stored solution with one spare operator of its stock placed on wave 1 and kept
## (the types in OpType order, the empty cells row-major, facing right, down,
## left, up), else the stored solution with one wave's actions left out (the
## board stays as it was). The first finished session that wins with fewer
## than 3 stars; null when no level has one.
func _win_below_three(pieces: bool = false) -> GameSession:
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var level: LevelData = _levels.call(&"load_level", number) as LevelData
		if level == null or level.stars_by_pieces != pieces:
			continue
		var spare: GameSession = _spare_operator_win(level)
		if spare != null:
			return spare
		for skipped: int in range(1, level.turns):
			var tried: GameSession = _play_skipping(level, skipped)
			if _below_three(tried):
				return tried
	return null


func _below_three(session: GameSession) -> bool:
	return session != null and session.outcome == GameTypes.OUTCOME_WIN and session.stars < 3


## The stored solution of `level` with one more operator placed on wave 1
## and kept: the first placement (see _win_below_three()) that wins below 3
## stars, played to its end; null when none does.
func _spare_operator_win(level: LevelData) -> GameSession:
	# The stock that wave 1 of the solution leaves.
	var stock: GameSession = GameSession.create(level)
	stock.apply_actions(stock.solution_actions_for_current_turn())
	for op_type: int in GameTypes.OpType.values():
		if stock.stock_remaining(op_type) <= 0:
			continue
		for y: int in level.grid_size.y:
			for x: int in level.grid_size.x:
				for dir: Vector2i in [GameTypes.DIR_RIGHT, GameTypes.DIR_DOWN, GameTypes.DIR_LEFT, GameTypes.DIR_UP]:
					var session: GameSession = GameSession.create(level)
					session.apply_actions(session.solution_actions_for_current_turn())
					if not session.place_operator(op_type, Vector2i(x, y), dir):
						break
					var turns: int = 0
					while not session.is_finished and turns < 200:
						if turns > 0:
							session.apply_actions(session.solution_actions_for_current_turn())
						session.resolve_pulse()
						turns += 1
					if _below_three(session):
						return session
	return null


## The stored solution of `level` with wave `skipped`'s actions left out.
func _play_skipping(level: LevelData, skipped: int) -> GameSession:
	var session: GameSession = GameSession.create(level)
	var turns: int = 0
	while not session.is_finished and turns < 200:
		if turns != skipped:
			session.apply_actions(session.solution_actions_for_current_turn())
		session.resolve_pulse()
		turns += 1
	return session if session.is_finished else null


## The attempts the result screen is measured on, as [tag, session] pairs:
## "fail", "win" (below 3 stars), "win3" and RESULT_PIECES (a win with a piece
## too many on a level that counts pieces). A missing one counts as short.
func _result_attempts() -> Array[Array]:
	var attempts: Array[Array] = []
	var fail: GameSession = _play(ATTEMPT_LEVEL, "none")
	if fail != null and fail.outcome != GameTypes.OUTCOME_WIN:
		attempts.append(["fail", fail])
	else:
		_report_missing("result_fail")
	var partial: GameSession = _win_below_three()
	if partial != null:
		if not _win_below_told:
			_win_below_told = true
			print("result_win: level %d won with %d star(s), score %d (3 stars at %d)" % [
				partial.level.number, partial.stars, partial.score, partial.level.star_3])
		attempts.append(["win", partial])
	else:
		_report_missing("result_win")
	var full: GameSession = _play(ATTEMPT_LEVEL, "solution")
	if full != null and full.outcome == GameTypes.OUTCOME_WIN and full.stars == 3:
		attempts.append(["win3", full])
	else:
		_report_missing("result_win3")
	var by_pieces: GameSession = _win_below_three(true)
	if by_pieces != null:
		attempts.append([RESULT_PIECES, by_pieces])
	else:
		_report_missing("result_" + RESULT_PIECES)
	return attempts


## What the board hands to the result screen (GameBoard's result params), so
## that a shot holds all a player gets: the points table, the count of pieces
## where the board shows it, and the times of the waves (made up:
## RESULT_WAVE_SEC each, the last one sent by the clock where there is one).
func _result_params(session: GameSession) -> Dictionary:
	var summary: Dictionary = session.get_summary()
	var played: int = session.pieces_at_pulse.size()
	var waves: Array[Dictionary] = []
	for index: int in played:
		waves.append({"wave": index + 1, "plan": RESULT_WAVE_SEC.x, "replay": RESULT_WAVE_SEC.y,
			"auto": index == played - 1 and session.level.has_auto_pulse()})
	var params: Dictionary = {
		"level_number": session.level.number,
		"outcome": summary.get("outcome", &"incomplete"),
		"score": summary.get("score", 0),
		"stars": summary.get("stars", 0),
		"best_score": summary.get("score", 0),
		"summary": summary,
		"analysis": AttemptAnalysis.analyse_session(session),
		"timing": WaveClock.clean_summary({"waves": waves, "turns_total": session.level.turns}),
		"attempt_record": session.get_attempt_record(),
		"by_pieces": session.level.stars_by_pieces,
	}
	if HudReveal.shown(&"ParChip", session.level, false, false, true):
		params["par"] = {"used": session.pieces_used(), "best": session.par_best}
	return params


## Waits until the result screen has taken the steps of its fit, one a frame
## (level_complete.gd fit_pending()); false when that takes longer than
## RESULT_SETTLE_FRAMES.
func _settle_result(screen: Control) -> bool:
	await _frames(3)
	var frames: int = 3
	while bool(screen.call(&"fit_pending")) and frames < RESULT_SETTLE_FRAMES:
		await _frames(1)
		frames += 1
	if _verbose:
		print("  result settled after %d frames" % frames)
	return frames < RESULT_SETTLE_FRAMES


func _visit_results() -> void:
	for attempt: Array in _result_attempts():
		var tag: String = attempt[0]
		var session: GameSession = attempt[1]
		if tag == RESULT_PIECES:
			if not _wanted("result_" + tag):
				continue
		elif not _wanted("result_%s_summary" % tag) and not _wanted("result_%s_mistakes" % tag):
			continue
		# As the board does before it opens the result: a win is saved first,
		# so the next level is open and the screen offers it (an empty save
		# wrote "Level 5 is still locked." under "Level complete").
		_saves.call(&"reset_progress")
		_saves.call(&"record_result", 1, 230, 3)
		_saves.call(&"record_result", 11, 170, 2)
		_saves.call(&"mark_all_tutorials_seen")
		if session.outcome == GameTypes.OUTCOME_WIN:
			_saves.call(&"record_result", session.level.number, session.score, session.stars)
		await _navigate(&"level_complete", _result_params(session))
		var screen: Control = _screen()
		if screen == null:
			_report_missing("result_%s" % tag)
			continue
		if _verbose:
			print("  result_%s: level %d, %s, %d star(s)" % [tag, session.level.number, session.outcome, session.stars])
		if not await _settle_result(screen):
			_report_missing("result_%s (its fit never ends)" % tag)
			continue
		if tag == RESULT_PIECES:
			await _shoot("result_" + tag, &"level_complete")
			continue
		for tab: String in RESULT_TABS:
			var shot: String = "result_%s_%s" % [tag, tab]
			if not _wanted(shot):
				continue
			if not bool(screen.call(&"open_tab", StringName(tab))):
				# A 3-star win has no "What went wrong" tab (level_complete.gd).
				if tag != "win3" or tab != &"mistakes":
					_report_missing(shot)
				continue
			if not await _settle_result(screen):
				_report_missing("%s (its fit never ends)" % shot)
				continue
			await _shoot(shot, &"level_complete")


func _visit_tutorial() -> void:
	await _navigate(&"game", {"level_number": _tutorial_level})
	var board: Control = _screen()
	if board == null:
		_report_missing("tutorial")
		return
	_hold_board(board)
	await _frames(2)
	if not bool(board.call(&"open_tutorial", 0)):
		_report_missing("tutorial_level_%02d" % _tutorial_level)
		return
	var tutorial: Node = board.call(&"get_tutorial")
	var total: int = int(tutorial.call(&"step_count"))
	for step: int in total:
		var shot: String = "tutorial_level_%02d_step_%d" % [_tutorial_level, step + 1]
		if _wanted(shot):
			await _frames(3)
			await _shoot(shot, &"tutorial")
		if step + 1 < total:
			tutorial.call(&"next")
	board.call(&"close_dialog")
	await _frames(2)


## Closes the board's intro panel or tutorial and stops its wave clock, so
## nothing moves while it is measured.
func _hold_board(board: Control) -> void:
	board.call(&"close_dialog")
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)


func _report_missing(shot: String) -> void:
	_note_match(shot)
	_short += 1
	print("  SHORT %s: the screen could not be opened" % shot)


## Measures the current screen as `shot` and, with a display, saves its PNG.
func _shoot(shot: String, kind: StringName) -> void:
	var screen: Control = _screen()
	if screen == null:
		_report_missing(shot)
		return
	_note_match(shot)
	_states += 1
	var rows: Array[Dictionary] = measure_screen(screen, root.get_visible_rect(), kind, shot, _scale, UiStyle.portrait_form())
	var name: String = "%s_%.1f_%s" % [_contrast, _scale, shot]
	var short_here: int = 0
	for row: Dictionary in rows:
		var short_by: float = float(row["short_by"])
		var pin: float = tutorial_pin("%dx%d" % [_size.x, _size.y], _tutorial_level, _scale, row) if _touch and kind == &"tutorial" else 0.0
		if short_by > LayoutMeasurer.SLACK and short_by <= pin + LayoutMeasurer.SLACK:
			_pinned += 1
			print("  PIN   %s: %s short by %.0f (%s), pinned at %.0f" % [name, row["region"], short_by, row["detail"], pin])
		elif short_by > LayoutMeasurer.SLACK:
			short_here += 1
			print("  SHORT %s: %s short by %.0f (%s)" % [name, row["region"], short_by, row["detail"]])
		elif _verbose:
			print("  ok    %s: %s short by 0" % [name, row["region"]])
	_short += short_here
	if short_here == 0:
		print("  ok    %s: %d region(s), short by 0" % [name, rows.size()])
	if _render:
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path: String = _out_dir + ("touch_" if _touch else "") + ("" if _lang == "en" else _lang + "_") + name + ".png"
		if image != null and image.save_png(path) == OK:
			_shots += 1
		else:
			print("  could not save %s" % path)
