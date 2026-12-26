extends Control
## The animated tutorial of a level (spec 15.10): shown by the board instead
## of the intro panel when the level file has a "tutorial". One step at a
## time, each a few large words (tutorial_caption.gd) appearing in step with
## a demonstration (tutorial_stage.gd) that the real simulation resolved
## (src/systems/tutorial_demo.gd), or with a frame round a part of the HUD.
##
##     const TutorialPlayer := preload("res://src/ui/tutorial_player.gd")
##     player.open(level, {&"tray": tray_control, &"pulse": pulse_button, ...})
##     player.closed.connect(...)
##
## The player is a full-screen overlay: it dims the board, swallows pointer
## input and keeps keyboard focus on its own buttons while it is open.
##
## THE CARD (audit design 2026-12-22, section C). Where everything stands,
## and how large, is decided by TutorialLayout (src/ui/tutorial_layout.gd,
## pure; read its header): the player measures its parts (_ask()), and puts
## them where the plan says (_place()). The card may cover the whole dimmed
## HUD. It is planned again for every step, on a resize, on a change of the
## look or the keys, and when the control a step names has moved.
##
## A STEP ABOUT A CONTROL ("point", or a caption that names one with a
## [pulse:...] mark). The card stands where the control is not; the control
## shows bright through the dimmed board with a frame round it, drawn on the
## dimmed layer (Dim) under the card, never over it. With no room beside the
## control, or when it is not whole on the screen, there is no frame and the
## card shows a small picture of it (TutorialStage.show_control()). The
## rectangle is read from the live control, so a HUD that moves its parts
## needs nothing here; it is what the control shows, not the room it keeps
## free (shown_rect()).
##
## POINTER LINES tie the marked words to their pieces in the picture, on
## windows of at least LINES_FROM points that are not a phone held sideways.
## They start under the caption's last line. Either every named piece has its
## line or none has: none where one would cross a word, a number or another
## piece (pointer_lines(), layer Leaders; TutorialLayout.pointer_lines()).
##
## CONTROLS (the player sets the pace; nothing ever advances on its own)
##   Next     the Next button, Confirm (ui_accept) on it, Move right, a tap
##            on the picture, or a tap on the control the step frames ("Tap
##            Pulse" is answered by a tap on Pulse; the control itself is not
##            pressed). After the last step it closes the tutorial.
##   Back     the Back button or Move left
##   Replay   the Replay button or Move up / Move down
##   Skip     the Skip button; the board also closes the tutorial on Back
##            (ui_cancel) through close().
##   A tap on the picture while it is still moving finishes the animation.
##   Pips     the step progress (step_progress.gd) sits above the buttons at
##            the card's leading edge (with the caption; owner 2026-12-02):
##            one pip per step (done / current / upcoming by shape) and "Step 2
##            of 5" where there is room. A click, a tap or Confirm
##            on a pip shows that step; Tab reaches the pips first, then the
##            buttons, and a focused pip is announced ("Step 2 of 5, done.
##            Press <the Confirm keys> to show it.").
## Keys are read from the InputMap actions, so W A S D and whatever the player
## bound work (spec 15.9), and the buttons, key caps and announcements name the
## keys as bound right now (they follow KeyBindings.changed while open).
##
## ACCESSIBILITY (spec 14)
##   - Reduced motion: every step is the static illustration with the whole
##     caption; nothing moves and Replay is off.
##   - Screen readers: opening announces the level's full intro sentence
##     (LevelData.intro_for(), TIMER MODES) once; every step announces "Step 2 of 5", its caption as a sentence and
##     a description of the picture (the step's "alt", or what the demo's
##     simulation did). Where Godot reads the control with the focus itself,
##     the same text is the description of the Next button. On the web it is
##     not: the page would have it twice, there and in the live region, and
##     Replay says it again for who wants it (one name a button, KEPT FRESH in
##     aria_support.gd).
##   - Font scale, high contrast and the colour-blind palettes are followed;
##     emphasised words carry a picture and an underline, never colour alone.
##
## LANGUAGES (spec 15.22): every text is in the active language. The level's
## name, intro, captions and alt come from the level file and go through
## I18n.t_data() (captions via Step.shown_words()) before their tokens are
## filled; the player's own texts through I18n.t() / I18n.tn(). The board
## is pinned left to right, but the card follows the language: right to left
## (Hebrew) it is the mirror image; the miniature grid (Stage) stays left to
## right.
##
## TIMER MODES (first world, fix round 1 of Task 6.3): open() is told
## whether the player's Auto-pulse timer setting is Off and shows only the
## steps of that mode (TutorialData.steps_for(); a step's "timer" key). The
## pips, "Step 2 of 3", Back / Next, step_index(), step_count() and the
## board's resumed "tutorial_step" all count over that list, a requested step
## is clamped into it (TutorialData.step_in()), and the spoken opening reads
## LevelData.intro_for(timer_off). The list is kept while the tutorial is
## open: a setting changed meanwhile takes effect on the next open or
## reload. A mode with no step does not open (open() returns false; the
## board shows the intro panel instead).
##
## TOUCH PHONES (spec 15.23): while key hints are hidden (KeyHints) the
## buttons show no keycap, the tooltips leave "Shortcut:" out, and a step
## with a caption_touch shows that key-free caption (Step.shown_words(true));
## screen readers still get the caption with its key. When the hints come
## back (KeyHints.changed) the step is shown again with its keys. Where the
## keycaps would cost the card a second line of buttons, smaller words on
## them, or a smaller picture sideways, the buttons go without them
## (_layout_panel()); tooltips and descriptions keep the keys.
##
## Tests drive it with next() / back() / replay() / skip() and read state().

## The tutorial was closed (skipped, finished, or close() was called).
signal closed()
## A step is now showing.
signal step_changed(index: int)

const LevelData := preload("res://src/levels/level_data.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const TutorialLayout := preload("res://src/ui/tutorial_layout.gd")
const TutorialPicture := preload("res://src/ui/tutorial_picture.gd")
const TutorialCaption := preload("res://src/ui/tutorial_caption.gd")
const TutorialStage := preload("res://src/ui/tutorial_stage.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const StepProgress := preload("res://src/ui/step_progress.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")
const CursorSpeech := preload("res://src/ui/cursor_speech.gd")

## The "point" targets that are board pieces (spec 15.27): the name, which
## fills the "%s" of its POINT_SENTENCES entry and is never translated.
const POINT_PIECES: Dictionary = {
	&"collectors": Names.OBSERVERS,
}
## What a screen reader hears for a "point" step with no `alt`: one whole
## sentence per target, so a language can make the verb agree with the noun.
const POINT_SENTENCES: Dictionary = {
	&"tray": "The piece tray is highlighted.", &"wave": "The next wave is highlighted.",
	&"pulse": "The pulse button is highlighted.", &"gauge": "The chaos gauge is highlighted.",
	&"score": "The score is highlighted.", &"collectors": "The %s are highlighted.",
	&"hint": "The hint button is highlighted.", &"rewind": "The rewind button is highlighted.",
	&"pieces": "The piece count is highlighted.",
}
## The caption's sizes at font scale 1.0, by form (TutorialLayout): the
## comfortable one (its full size is TutorialCaption.BASE_FONT_SIZE), and the
## least one. At a larger font scale the least one grows with it to at most
## CAPTION_LARGE; only a picture that would get very small goes below that.
const CAPTION_COMFORT: Dictionary = {
	UiStyle.FORM_UPRIGHT: 24, UiStyle.FORM_SIDEWAYS: 22, UiStyle.FORM_LANDSCAPE: 30,
}
const CAPTION_LEAST: Dictionary = {
	UiStyle.FORM_UPRIGHT: 18, UiStyle.FORM_SIDEWAYS: 16, UiStyle.FORM_LANDSCAPE: 18,
}
const CAPTION_LARGE: int = 24
const TITLE_FONT: int = 15
const BUTTON_FONT: int = 16
const NEXT_FONT: int = 19
## From the card's edge to its content: on a phone, in a window, in a small
## (compact) window.
const PAD_PHONE: float = 13.0
const PAD_WIDE: float = 20.0
const PAD_COMPACT: float = 16.0
## The least width of Next in a window.
const NEXT_WIDE: float = 150.0
## POINTER LINES: the narrowest window that has them, how many a step shows
## at most, and how far under the caption's last line they start.
const LINES_FROM: float = 600.0
const LINE_START: float = 2.0
## The frame round a control: its line (one more in high contrast), its
## corners, and the seconds of one slow breath.
const FRAME_LINE: float = 3.0
const FRAME_CORNER: float = 8.0
const FRAME_BREATH: float = 2.4
## The controls that are only words and lines up to their edges, with no box
## of their own: their frame stands this much further out than a button's.
const READOUTS: Array[StringName] = [&"wave", &"score", &"collectors", &"gauge", &"pieces"]
const READOUT_AIR: float = 3.0
## The room beside the last word of a framed readout (shown_rect()).
const WORDS_AIR: float = 4.0

var _level: LevelData = null
var _tutorial: TutorialData = null
## TIMER MODES: the steps shown since the last open() (kept after close, see
## opened_step_count()) and whether that open() was for the timer Off.
var _steps: Array[TutorialData.Step] = []
var _timer_off: bool = false
var _targets: Dictionary[StringName, Control] = {}
var _runs: Dictionary[int, TutorialDemo] = {}
var _open: bool = false
var _index: int = 0
var _intro_said: bool = false
var _spoken: String = ""
var _clock: float = 0.0
var _reveal_in: float = -1.0
var _settle_frames: int = 0
var _cue_shown: bool = true
var _bindings: KeyBindings = null
## Where everything stands now (TutorialLayout.plan()), and the control's
## rectangle it was planned for.
var _plan: Dictionary = {}
var _planned_target: Rect2 = Rect2()
## Sizes measured since the look, the keys or the language last changed: the
## buttons by the share of their text (negative keys: without keycaps), and
## the step's caption by width and font.
var _button_sizes: Dictionary[int, Array] = {}
var _caption_sizes: Dictionary[Vector2i, Dictionary] = {}
## Whether the buttons carry their keycaps (TOUCH PHONES).
var _caps: bool = true

var _dim: Control = null
## The finger went down on the framed control (_gui_input()).
var _answer_down: bool = false
## Where a press on the card went down (INF: none is on its way).
var _panel_press: Vector2 = Vector2.INF
var _panel: Panel = null
var _title: Label = null
## The title's two forms (_fit_title()): "Level 29: At Most Nine", and the
## level number alone for a card too narrow for the whole line (a phone
## upright at a large font scale), so the title is never cut with "...".
var _title_full: String = ""
var _title_short: String = ""
var _progress: StepProgress = null
var _caption: TutorialCaption = null
var _stage: TutorialStage = null
var _back_button: Button = null
var _replay_button: Button = null
var _next_button: Button = null
var _skip_button: Button = null
var _leaders: Control = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false
	set_process(false)
	set_process_input(false)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	ThemePalette.connect_changed(_on_setting_changed)
	_bindings = KeyBindings.active()
	if not _bindings.changed.is_connected(_on_key_bindings_changed):
		_bindings.changed.connect(_on_key_bindings_changed)
	var hints: KeyHints = KeyHints.shared() as KeyHints
	if not hints.changed.is_connected(_on_key_hints_changed):
		hints.changed.connect(_on_key_hints_changed)


func _exit_tree() -> void:
	ThemePalette.disconnect_changed(_on_setting_changed)
	if _bindings != null and _bindings.changed.is_connected(_on_key_bindings_changed):
		_bindings.changed.disconnect(_on_key_bindings_changed)
	var hints: KeyHints = KeyHints.shared() as KeyHints
	if hints.changed.is_connected(_on_key_hints_changed):
		hints.changed.disconnect(_on_key_hints_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _panel != null:
		_layout_panel()


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Opens the tutorial of `level` at `start_step`. `targets` maps the names a
## step can point at (TutorialData.POINT_TARGETS) to the controls that are
## highlighted; a missing or hidden one is simply not highlighted.
## `timer_off`: the player's Auto-pulse timer setting is Off (TIMER MODES in
## the header): only that mode's steps are shown, and `start_step` counts
## over them (clamped). Returns false, and stays closed, when the level has
## no tutorial or none for that mode.
func open(level: LevelData, targets: Dictionary[StringName, Control] = {}, start_step: int = 0, timer_off: bool = false) -> bool:
	if level == null or level.tutorial == null or not level.tutorial.has_steps() or _panel == null:
		return false
	var shown: Array[TutorialData.Step] = level.tutorial.steps_for(timer_off)
	if shown.is_empty():
		return false
	_level = level
	_tutorial = level.tutorial
	_steps = shown
	_timer_off = timer_off
	_targets = targets
	_runs.clear()
	_open = true
	_intro_said = false
	visible = true
	set_process(true)
	set_process_input(true)
	_title_full = I18n.t("Level %d: %s") % [level.number, I18n.t_data(level.name)]
	_title_short = I18n.t("Level %d") % level.number
	_button_sizes.clear()
	_refresh_key_hints()
	_show_step(TutorialData.step_in(start_step, _steps.size()), true)
	_focus_next()
	return true


## Closes the tutorial and emits `closed`. Does nothing when it is not open.
func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	set_process(false)
	set_process_input(false)
	if _stage != null:
		_stage.clear()
	closed.emit()


## Same as close(): the player has seen enough.
func skip() -> void:
	close()


## True while the tutorial is on screen.
func is_open() -> bool:
	return _open


## Shows the next step; after the last one the tutorial closes.
func next() -> void:
	if not _open:
		return
	if _index >= _steps.size() - 1:
		close()
		return
	_show_step(_index + 1, true)


## Shows the step before this one (nothing happens on the first).
func back() -> void:
	if _open and _index > 0:
		_show_step(_index - 1, true)


## Plays the current step again from the start and announces it again.
func replay() -> void:
	if _open:
		_show_step(_index, true)


## Index of the step that is showing, from 0.
func step_index() -> int:
	return _index


## Number of steps of the open tutorial (0 when closed): the steps of the
## timer mode it was opened for (TIMER MODES).
func step_count() -> int:
	return _steps.size() if _open and _tutorial != null else 0


## The number of steps of the last opening, kept after it closed (the
## board's action log tells a skip from a finish with it; 0 before any).
func opened_step_count() -> int:
	return _steps.size()


## True while words are still appearing or the demo is still moving.
func is_animating() -> bool:
	if not _open:
		return false
	return _stage.is_playing() or not _caption.is_done()


## Shows the end of the current step at once: every word, the static picture.
func finish_animation() -> void:
	if not _open:
		return
	_reveal_in = -1.0
	_stage.finish()
	_caption.finish()
	_cue_shown = true
	_settle_frames = 3


## Everything a test wants to know:
## {open: bool, step: int, steps: int, kind: StringName (&"demo" | &"point" |
##  &"text"), caption: String (the plain sentence), shown_caption: String
##  (the words on screen, the touch caption while key hints are hidden),
##  animating: bool,
##  reduced_motion: bool, static: bool (the still picture is showing),
##  cue_shown: bool (the second caption part was released), point: StringName,
##  highlighted: bool (the control of a point step has its frame), spoken: String
##  (the last announcement), demo_ok: bool (the demo played without problems),
##  can_back: bool, can_replay: bool, next_text: String,
##  progress_text: String ("Step 2 of 5"), pips: Array[StringName] (the
##  state of every pip: &"done", &"current" or &"upcoming")}
func state() -> Dictionary:
	var info: Dictionary = {
		"open": _open, "step": _index, "steps": step_count(), "kind": &"", "caption": "",
		"animating": is_animating(), "reduced_motion": ThemePalette.reduced_motion(), "static": false,
		"cue_shown": _cue_shown, "point": &"", "highlighted": false, "spoken": _spoken, "demo_ok": true,
		"can_back": false, "can_replay": false, "next_text": "", "progress_text": "", "pips": [],
	}
	if not _open:
		return info
	info["progress_text"] = _progress.text()
	var pip_states: Array[StringName] = []
	for i: int in _progress.pips().size():
		pip_states.append(_progress.state_of(i))
	info["pips"] = pip_states
	var step: TutorialData.Step = current_step()
	info["kind"] = step.kind()
	info["caption"] = step.plain_caption()
	# The words on screen, read back from the caption control (the touch
	# caption while key hints are hidden).
	var shown: PackedStringArray = PackedStringArray()
	for word: TutorialData.Word in _caption.words():
		shown.append(word.plain())
	info["shown_caption"] = " ".join(shown)
	info["point"] = step.point
	info["static"] = _stage.is_static()
	info["highlighted"] = step.point != &"" and control_frame().has_area()
	if step.demo != null:
		info["demo_ok"] = _run_for(_index).is_ok()
	info["can_back"] = not _back_button.disabled
	info["can_replay"] = not _replay_button.disabled
	info["next_text"] = _next_button.text
	return info


## The step that is showing (null when closed).
func current_step() -> TutorialData.Step:
	if not _open or _tutorial == null:
		return null
	return _steps[_index]


## The picture (for tests).
func get_stage() -> TutorialStage:
	return _stage


## The caption (for tests).
func get_caption() -> TutorialCaption:
	return _caption


## The step progress above the buttons (for tests).
func get_progress() -> StepProgress:
	return _progress


## The control of the board the step on screen names (its `point`, or its
## [pulse:] / [gauge:] mark), &"" for none.
func named_control() -> StringName:
	return _point_of(current_step())


## Where that control is right now, in the player's own pixels; empty while
## it is hidden, cut, or not on this level.
func named_rect() -> Rect2:
	return _target_rect(named_control())


## Where everything stands now (TutorialLayout.plan(); for tests).
func layout_plan() -> Dictionary:
	return _plan


## The frame round the control the step is about, in this control's pixels;
## empty when there is none.
func control_frame() -> Rect2:
	return _plan.get("frame", Rect2()) if _open else Rect2()


# ----------------------------------------------------------------------------
# Building and layout
# ----------------------------------------------------------------------------

func _build() -> void:
	_dim = Control.new()
	_dim.name = "Dim"
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.draw.connect(_draw_dim)
	add_child(_dim)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = Panel.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	# The board above is pinned left to right (game_board.gd); the card's
	# words, pips and buttons follow the language (spec 15.22).
	_panel.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	ThemePalette.style_panel(_panel)
	_panel.gui_input.connect(_on_panel_gui_input)
	add_child(_panel)

	# The order of the children is the order they are read in.
	_title = ThemePalette.make_label("", TITLE_FONT, ThemePalette.text_dim())
	_title.name = "Title"
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.clip_text = true
	_panel.add_child(_title)

	_caption = TutorialCaption.new()
	_caption.name = "Caption"
	_panel.add_child(_caption)

	_stage = TutorialStage.new()
	_stage.name = "Stage"
	_stage.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_stage.frame_level = _frame_level
	_stage.cue_reached.connect(_on_cue_reached)
	_stage.finished.connect(_redraw_leaders)
	_panel.add_child(_stage)

	_progress = StepProgress.new()
	_progress.step_chosen.connect(_on_pip_chosen)
	_progress.pip_focused.connect(_on_pip_focused)
	_panel.add_child(_progress)

	_skip_button = Keycap.make_button(I18n.t("Skip"), I18n.t("Skip the tutorial"), "", BUTTON_FONT)
	_skip_button.name = "SkipButton"
	_skip_button.pressed.connect(_on_button.bind(&"skip"))
	_back_button = Keycap.make_button(I18n.t("Back"), I18n.t("Previous step"), "", BUTTON_FONT)
	_back_button.name = "BackButton"
	_back_button.pressed.connect(_on_button.bind(&"back"))
	_replay_button = Keycap.make_button(I18n.t("Replay"), I18n.t("Replay this step"), "", BUTTON_FONT)
	_replay_button.name = "ReplayButton"
	_replay_button.pressed.connect(_on_button.bind(&"replay"))
	_next_button = Keycap.make_button(I18n.t("Next"), I18n.t("Next step"), "", NEXT_FONT, ThemePalette.good())
	_next_button.name = "NextButton"
	_next_button.pressed.connect(_on_button.bind(&"next"))
	for button: Button in _buttons():
		_panel.add_child(button)

	_leaders = Control.new()
	_leaders.name = "Leaders"
	_leaders.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_leaders.draw.connect(_draw_leaders)
	add_child(_leaders)
	_leaders.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The buttons in their order on the card (TutorialLayout's).
func _buttons() -> Array[Button]:
	return [_skip_button, _back_button, _replay_button, _next_button]


## Plans the card for the step on screen and puts everything in its place.
## With key hints shown, the buttons drop their keycaps where those cost a
## second line of buttons, the size of their words or a larger picture.
func _layout_panel() -> void:
	if not _open or _panel == null or size.x < 1.0 or size.y < 1.0:
		return
	_set_caps(true)
	var plan: Dictionary = TutorialLayout.plan(_ask())
	if Keycap.hints_shown():
		var cramped: bool = int(plan["button_lines"]) > 1 or float(plan["share"]) < 1.0 or not bool(plan["fits"])
		if cramped or UiStyle.form() == UiStyle.FORM_SIDEWAYS:
			_set_caps(false)
			var bare: Dictionary = TutorialLayout.plan(_ask())
			if int(bare["button_lines"]) < int(plan["button_lines"]) or float(bare["share"]) > float(plan["share"]) \
					or float(bare["cell"]) > float(plan["cell"]) or (bool(bare["fits"]) and not bool(plan["fits"])):
				plan = bare
			else:
				_set_caps(true)
	_plan = plan
	_place()


## The question for TutorialLayout.plan(): the step on screen and the sizes
## of its parts.
func _ask() -> Dictionary:
	var form: StringName = UiStyle.form()
	var phone: bool = form != UiStyle.FORM_LANDSCAPE
	var scale_now: float = ThemePalette.font_scale()
	var least: int = CAPTION_LEAST[form]
	var run: TutorialDemo = _demo_of(_index)
	var point: StringName = _point_of(current_step())
	_planned_target = _target_rect(point)
	_stage.phone = phone
	var picture: Callable = Callable()
	if run != null:
		picture = func(box: Vector2) -> Dictionary: return _stage.measure(run, box)
	var control: Callable = Callable()
	if point != &"":
		control = func(width: float) -> Vector2: return _stage.control_size(point, width)
	return {
		"view": size, "form": form, "scale": scale_now,
		"pad": PAD_PHONE if phone else (PAD_COMPACT if UiStyle.is_compact(size) else PAD_WIDE),
		"reach": float((UiStyle.BORDER_FOCUS_HIGH_CONTRAST if ThemePalette.high_contrast() else UiStyle.BORDER_FOCUS) + UiStyle.FOCUS_GAP),
		"title": ceilf(_title.get_minimum_size().y),
		"top": ThemePalette.font_size(TutorialCaption.BASE_FONT_SIZE), "step": maxi(2, roundi(2.0 * scale_now)),
		"comfort": maxi(least, ThemePalette.font_size(CAPTION_COMFORT[form])),
		"floor": clampi(ThemePalette.font_size(least), least, maxi(least, CAPTION_LARGE)), "last": least,
		"caption": _caption_size, "picture": picture, "control": control,
		"pips": _progress.size_in,
		"buttons": _measured_buttons, "next": NEXT_WIDE,
		"target": _planned_target, "rtl": _panel.is_layout_rtl(),
	}


## The caption of the step at `px` in `width` (TutorialCaption.lay_out()).
func _caption_size(width: float, px: int) -> Dictionary:
	var key: Vector2i = Vector2i(roundi(width * 10.0), px)
	if not _caption_sizes.has(key):
		_caption_sizes[key] = TutorialCaption.lay_out(_caption.words(), width, px, _caption.is_layout_rtl())
	return _caption_sizes[key]


## The least sizes of the buttons with their words at `share` of their size.
## Next has room for both its words, so the buttons stand still from step to
## step.
func _measured_buttons(share: float) -> Array[Vector2]:
	var key: int = roundi(share * 1000.0) * (1 if _caps else -1)
	if not _button_sizes.has(key):
		_set_button_share(share)
		var sizes: Array[Vector2] = []
		for button: Button in _buttons():
			sizes.append(button.get_combined_minimum_size())
		var word: String = _next_button.text
		for other: String in [I18n.t("Next"), I18n.t("Got it")]:
			_next_button.text = other
			sizes[3] = sizes[3].max(_next_button.get_combined_minimum_size())
		_next_button.text = word
		_button_sizes[key] = sizes
	return _button_sizes[key]


func _set_button_share(share: float) -> void:
	for button: Button in _buttons():
		var full: int = ThemePalette.font_size(NEXT_FONT if button == _next_button else BUTTON_FONT)
		var px: int = maxi(UiStyle.MIN_TEXT_PX, roundi(float(full) * share))
		if button.get_theme_font_size(&"font_size") != px:
			button.add_theme_font_size_override(&"font_size", px)


## Puts every part where the plan says.
func _place() -> void:
	var card: Rect2 = _plan["panel"]
	_panel.size = card.size
	_panel.position = card.position
	_put(_title, _plan["title"])
	_fit_title()
	var words: Rect2 = _plan["caption"]
	_caption.font_px = _plan["font"]
	_caption.fit_width(words.size.x)
	_put(_caption, words)
	_put(_stage, _plan["picture"])
	_progress.room = (_plan["pips"] as Rect2).size.x
	_put(_progress, _plan["pips"])
	_set_button_share(_plan["share"])
	var buttons: Array[Button] = _buttons()
	for index: int in buttons.size():
		_put(buttons[index], (_plan["buttons"] as Array)[index])
	_settle_frames = 3
	_dim.queue_redraw()
	_redraw_leaders()


## `part` at `rect` on the card; hidden when that is empty.
static func _put(part: Control, rect: Rect2) -> void:
	part.visible = rect.has_area()
	part.size = rect.size
	part.position = rect.position


## The title shows the whole line when it fits its width, else the level
## number alone ("Level 5"): the name is the HUD's level line too, and screen
## readers hear the level's intro when the tutorial opens.
func _fit_title() -> void:
	if _title_full.is_empty():
		return
	var font: Font = _title.get_theme_font(&"font")
	var font_size: int = _title.get_theme_font_size(&"font_size")
	var needed: float = font.get_string_size(_title_full, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var text: String = _title_full if needed <= _title.size.x else _title_short
	if _title.text != text:
		_title.text = text


## Key caps and descriptions that name a key, as the keys are bound right
## now. Button labels stay plain words; the key is a keycap (Keycap) after
## the word, and screen readers get it as text in the description.
func _refresh_key_hints() -> void:
	_next_button.accessibility_name = I18n.t("Next step")
	_back_button.accessibility_description = I18n.t("Shows the step before this one.") + _shortcut(KeyBindings.MOVE_LEFT)
	_skip_button.accessibility_description = I18n.t("Closes the tutorial and starts the level.") + _shortcut(KeyBindings.BACK)
	_set_tip(_back_button, I18n.t("Shows the step before this one."), KeyBindings.MOVE_LEFT)
	_set_tip(_skip_button, I18n.t("Closes the tutorial and starts the level."), KeyBindings.BACK)
	_set_caps(_caps)


## Gives the buttons their keycaps, or takes them off.
func _set_caps(on: bool) -> void:
	_caps = on
	var actions: Array[StringName] = [KeyBindings.BACK, KeyBindings.MOVE_LEFT, KeyBindings.MOVE_UP, KeyBindings.ACCEPT]
	var buttons: Array[Button] = _buttons()
	for index: int in buttons.size():
		Keycap.set_button_key(buttons[index], KeyBindings.label(actions[index]) if on else "")


## The tooltip of `button`: `text` and its "Shortcut:" sentence with the
## keys of `action` as caps, or `text` alone while key hints are hidden (a
## touch phone, spec 15.23). The accessible description is set elsewhere.
static func _set_tip(button: Button, text: String, action: StringName) -> void:
	if Keycap.hints_shown():
		Keycap.set_tooltip(button, text + _shortcut(action), text + _shortcut_tokens(action))
	else:
		Keycap.set_tooltip(button, text, "")


## True while the captions show their touch form (key hints hidden, a touch
## phone with no key pressed yet: TutorialData's caption_touch, spec 15.23).
static func _touch_caption() -> bool:
	return not Keycap.hints_shown()


## " Shortcut: X." (with its leading space), "" when the action has no key.
static func _shortcut(action: StringName) -> String:
	var keys: String = KeyBindings.keys_text(action)
	return "" if keys.is_empty() else " " + I18n.t("Shortcut: %s.") % keys


## _shortcut() with the keys as tokens, for a keycap tooltip.
static func _shortcut_tokens(action: StringName) -> String:
	return "" if KeyBindings.keys_text(action).is_empty() else " " + I18n.t("Shortcut: {keys:%s}.") % action


# ----------------------------------------------------------------------------
# Steps
# ----------------------------------------------------------------------------

func _run_for(index: int) -> TutorialDemo:
	if not _runs.has(index):
		var step: TutorialData.Step = _steps[index]
		_runs[index] = TutorialDemo.run(step.demo, step.cue)
	return _runs[index]


## The demo step `index` shows; null for a step without one, or with one
## that did not play.
func _demo_of(index: int) -> TutorialDemo:
	if index < 0 or index >= _steps.size() or _steps[index].demo == null:
		return null
	var run: TutorialDemo = _run_for(index)
	return null if run.beats.is_empty() else run


## The control `step` is about: its "point", else the one its caption names
## (a [pulse:...] mark; [gauge:...] only without a demo, whose picture has a
## gauge of its own). &"" for none.
static func _point_of(step: TutorialData.Step) -> StringName:
	if step == null:
		return &""
	if step.point != &"":
		return step.point
	for word: TutorialData.Word in step.words:
		if word.kind == &"pulse" or (word.kind == &"gauge" and step.demo == null):
			return word.kind
	return &""


func _show_step(index: int, announce_it: bool) -> void:
	TapGuard.changed()
	_index = index
	_answer_down = false
	_panel_press = Vector2.INF
	var step: TutorialData.Step = _steps[index]
	var total: int = _steps.size()
	var last: bool = index >= total - 1
	var animate: bool = not ThemePalette.reduced_motion()
	var run: TutorialDemo = _demo_of(index)
	var point: StringName = _point_of(step)
	_progress.show_step(index, total)
	_next_button.text = I18n.t("Got it") if last else I18n.t("Next")
	_caption.set_words(step.shown_words(_touch_caption()))
	_caption_sizes.clear()
	if run == null and point != &"":
		_scroll_to(point)
		_stage.show_control(point, _offered(), EntropyManager.from_level(_level) if _level.entropy_enabled else null)
	else:
		_stage.clear()
	_layout_panel()

	_reveal_in = -1.0
	_cue_shown = step.segments < 2 or not animate
	_caption.start(not animate)
	var waits_for_stage: bool = false
	if run != null:
		_stage.show_run(run, animate, maxf(0.35, _caption.first_part_seconds() * 0.7),
			TutorialPicture.caption_kinds(_caption.words()), _demo_of(index - 1))
		waits_for_stage = animate and run.cue_beat >= 0
	if animate and step.segments > 1 and not waits_for_stage:
		_reveal_in = _caption.first_part_seconds() + 0.35

	_back_button.disabled = index == 0
	_replay_button.disabled = not animate
	_replay_button.accessibility_description = (
		I18n.t("Plays this step again.") + _shortcut(KeyBindings.MOVE_UP) if animate
		else I18n.t("Nothing to replay: reduced motion shows every step as a still picture."))
	if animate:
		_set_tip(_replay_button, I18n.t("Plays this step again."), KeyBindings.MOVE_UP)
	else:
		Keycap.set_tooltip(_replay_button, _replay_button.accessibility_description, "")
	# Its words before the focus: a screen reader reads it as it gets that.
	var spoken: String = _step_speech(step)
	_next_button.accessibility_name = I18n.t("Close the tutorial") if last else I18n.t("Next step")
	_next_button.accessibility_description = "" if CursorSpeech.on_web() else spoken
	_link_focus()
	_panel.accessibility_name = I18n.t("Tutorial, step %d of %d") % [index + 1, total]
	_panel.accessibility_description = spoken
	if announce_it:
		_announce(spoken)
	_settle_frames = 4
	_clock = 0.0
	_dim.queue_redraw()
	_redraw_leaders()
	step_changed.emit(index)


## The operator types the level offers, for the tray's small picture.
func _offered() -> Array[int]:
	var types: Array[int] = []
	for op_type: int in _level.operators_available:
		if _level.stock_of(op_type) > 0:
			types.append(op_type)
	types.sort()
	return types


## What a screen reader is told for a step: once per opening the level's full
## intro sentence and how to move on, then the step itself.
func _step_speech(step: TutorialData.Step) -> String:
	var total: int = _steps.size()
	# The step's place in the shown list (TIMER MODES), not Step.index.
	var place: int = _steps.find(step)
	var parts: PackedStringArray = PackedStringArray()
	var first_time: bool = not _intro_said
	if first_time:
		_intro_said = true
		parts.append(I18n.tn("Tutorial for level %d, %s: %d step.", "Tutorial for level %d, %s: %d steps.", total) % [
			_level.number, I18n.t_data(_level.name), total])
		var intro: String = KeyBindings.active().expand(I18n.t_data(_level.intro_for(_timer_off)).strip_edges())
		if not intro.is_empty():
			parts.append(intro)
	parts.append(I18n.t("Step %d of %d: %s") % [place + 1, total, step.plain_caption()])
	var picture: String = KeyBindings.active().expand(I18n.t_data(step.alt).strip_edges())
	if picture.is_empty():
		match step.kind():
			TutorialData.KIND_DEMO:
				picture = _run_for(place).describe()
			TutorialData.KIND_POINT:
				picture = I18n.t(str(POINT_SENTENCES[step.point])) if POINT_SENTENCES.has(step.point) else ""
				if POINT_PIECES.has(step.point) and not picture.is_empty():
					picture = picture % str(POINT_PIECES[step.point])
	if not picture.is_empty():
		parts.append(picture)
	if first_time:
		parts.append(I18n.t("Press %s for the next step, %s to go back, %s to hear a step again, %s to skip the tutorial.") % [
			KeyBindings.keys_text(KeyBindings.MOVE_RIGHT), KeyBindings.keys_text(KeyBindings.MOVE_LEFT),
			KeyBindings.keys_text(KeyBindings.MOVE_UP), KeyBindings.keys_text(KeyBindings.BACK)])
	return " ".join(parts)


func _announce(text: String) -> void:
	_spoken = text
	var events: GameEventsScript = _events()
	if events != null and not text.is_empty():
		events.announce.emit(text)


func _events() -> GameEventsScript:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null(^"GameEvents") as GameEventsScript


## Keeps Tab inside the panel, on the step pips (reading order: they sit
## above the buttons) and the buttons that can be pressed.
func _link_focus() -> void:
	var usable: Array[Button] = []
	usable.append_array(_progress.pips())
	for button: Button in _buttons():
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		if not button.disabled:
			usable.append(button)
	for i: int in usable.size():
		var button: Button = usable[i]
		var after: Button = usable[(i + 1) % usable.size()]
		var before: Button = usable[(i + usable.size() - 1) % usable.size()]
		button.focus_next = button.get_path_to(after)
		button.focus_previous = button.get_path_to(before)
		# Right to left the row is mirrored: the next button is on the left.
		var rtl: bool = button.is_layout_rtl()
		button.focus_neighbor_right = button.get_path_to(before if rtl else after)
		button.focus_neighbor_left = button.get_path_to(after if rtl else before)
		button.focus_neighbor_top = NodePath(".")
		button.focus_neighbor_bottom = NodePath(".")
	if is_inside_tree():
		var owner_now: Control = get_viewport().gui_get_focus_owner()
		if owner_now == null or not usable.has(owner_now as Button):
			_focus_next()


func _focus_next() -> void:
	if _next_button != null and _next_button.is_inside_tree() and _next_button.is_visible_in_tree():
		_next_button.grab_focus()


## The rectangle of the control a step is about (what it shows of itself,
## shown_rect()), in this control's pixels; empty when the board gave none,
## when it is hidden, or when a scrolled part of the HUD cuts it off.
func _target_rect(point: StringName) -> Rect2:
	var target: Control = _targets.get(point)
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
		return Rect2()
	var rect: Rect2 = shown_rect(target)
	var node: Node = target.get_parent()
	while node != null:
		var around: Control = node as Control
		if around != null and around.clip_contents and not around.get_global_rect().grow(0.5).encloses(rect):
			return Rect2()
		node = node.get_parent()
	var own: Rect2 = Rect2(get_global_transform().affine_inverse() * rect.position, rect.size)
	var window: Rect2 = Rect2(Vector2.ZERO, size)
	if READOUTS.has(point) and window.grow(0.5).encloses(own):
		return own.grow(READOUT_AIR).intersection(window)
	return own


## What a control shows, in global pixels. A row of parts is as large as the
## parts that show something, and a label as wide as its words: the score
## keeps room for a longer number and for its last gain, and a frame round
## that room is a frame round nothing. A control that draws itself is what its
## drawn_rect() says (the wave readout, the count of pieces), or its whole
## rectangle.
static func shown_rect(target: Control) -> Rect2:
	var whole: Rect2 = target.get_global_rect()
	var label: Label = target as Label
	if label != null:
		return _words_rect(label, whole)
	if target.has_method(&"drawn_rect"):
		var drawn: Rect2 = target.call(&"drawn_rect")
		return (target.get_global_transform() * drawn).intersection(whole) if drawn.has_area() else whole
	if not (target is Container):
		return whole
	var shown: Rect2 = Rect2()
	for child: Node in target.get_children():
		var part: Control = child as Control
		if part == null or not part.visible or part.top_level or part.modulate.a <= 0.0:
			continue
		var rect: Rect2 = shown_rect(part)
		if rect.has_area():
			shown = shown.merge(rect) if shown.has_area() else rect
	shown = shown.intersection(whole)
	return shown if shown.has_area() else whole


## The words of a label of one line in its rectangle `whole` (nothing for an
## empty one).
static func _words_rect(label: Label, whole: Rect2) -> Rect2:
	var text: String = label.atr(label.text)
	if text.is_empty():
		return Rect2()
	if label.autowrap_mode != TextServer.AUTOWRAP_OFF or text.contains("\n"):
		return whole
	var wide: float = label.get_theme_font(&"font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label.get_theme_font_size(&"font_size")).x
	var free: float = maxf(0.0, whole.size.x - ceilf(wide) - WORDS_AIR)
	var share: float = 0.0
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			share = 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			share = 1.0
	if label.is_layout_rtl():
		share = 1.0 - share
	return Rect2(whole.position + Vector2(free * share, 0.0), Vector2(whole.size.x - free, whole.size.y))


## Brings a HUD element into view when the HUD's info block is scrolled.
func _scroll_to(point: StringName) -> void:
	var target: Control = _targets.get(point)
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
		return
	var node: Node = target.get_parent()
	while node != null:
		if node is ScrollContainer:
			(node as ScrollContainer).ensure_control_visible(target)
			return
		node = node.get_parent()


# ----------------------------------------------------------------------------
# Input
# ----------------------------------------------------------------------------

func _on_button(which: StringName) -> void:
	var events: GameEventsScript = _events()
	if events != null:
		events.ui_pressed.emit()
	match which:
		&"next":
			next()
		&"back":
			back()
		&"replay":
			replay()
		&"skip":
			skip()


func _action(event: InputEvent, action: StringName) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action)


## Left / right step through the tutorial and up / down replay the step (under
## reduced motion, where Replay is off, they still say it again),
## before the focus system would use those keys to move between the buttons.
func _input(event: InputEvent) -> void:
	if not _open or not is_visible_in_tree() or not (event is InputEventKey):
		return
	if not event.is_pressed() or event.is_echo():
		return
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if owner_now is LineEdit or owner_now is TextEdit:
		return
	if _action(event, &"ui_right"):
		next()
	elif _action(event, &"ui_left"):
		back()
	elif _action(event, &"ui_up") or _action(event, &"ui_down"):
		replay()
	else:
		return
	get_viewport().set_input_as_handled()


## A tap on the control the step frames is the answer it asks for: the lesson
## goes on (CONTROLS in the header). It counts when the finger is lifted on
## it, as on a button.
func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	var on_control: bool = control_frame().has_point(button.position)
	var answered: bool = _answer_down and on_control and not button.pressed
	_answer_down = button.pressed and on_control
	if answered:
		_on_button(&"next")


## A tap on the card (its picture, its words): finish the animation, or go on
## when it is over. It counts when the finger lifts near where it came down
## (FingerScroll.TAP_REACH): a swipe over the card does nothing.
func _on_panel_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var button: InputEventMouseButton = event
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	_panel.accept_event()
	if button.pressed:
		_panel_press = button.global_position
		return
	var tapped: bool = _panel_press.distance_to(button.global_position) <= FingerScroll.TAP_REACH
	_panel_press = Vector2.INF
	if not tapped:
		return
	if is_animating():
		finish_animation()
	else:
		next()


## A pip of the step progress was pressed (click, tap, or Confirm on it):
## show that step (the current one plays again). The focus stays on the pip.
func _on_pip_chosen(index: int) -> void:
	if not _open or _tutorial == null or index < 0 or index >= _steps.size():
		return
	var events: GameEventsScript = _events()
	if events != null:
		events.ui_pressed.emit()
	_show_step(index, true)


## A pip got the keyboard focus: say which step it is and how to show it,
## with the Confirm key as it is bound right now.
func _on_pip_focused(index: int) -> void:
	if not _open:
		return
	var speech: String = _progress.pip_speech(index)
	if speech.is_empty():
		return
	var keys: String = KeyBindings.keys_text(KeyBindings.ACCEPT)
	var template: String = I18n.t("%s. Press %s to play it again.") if index == _index else I18n.t("%s. Press %s to show it.")
	_announce(template % [speech, keys] if not keys.is_empty() else "%s." % speech)


func _on_cue_reached() -> void:
	_cue_shown = true
	_caption.reveal_segment(1)


func _process(delta: float) -> void:
	if not _open:
		return
	_clock += delta
	if _reveal_in >= 0.0:
		_reveal_in -= delta
		if _reveal_in < 0.0:
			_cue_shown = true
			_caption.reveal_segment(1)
	# The HUD is laid out a frame after its level was loaded, and moves its
	# parts on a change of the look: the card then stands aside again.
	if not _target_rect(_point_of(current_step())).is_equal_approx(_planned_target):
		_layout_panel()
	var breathes: bool = control_frame().has_area() and not _still_frame()
	if _settle_frames > 0 or breathes or is_animating():
		_settle_frames = maxi(0, _settle_frames - 1)
		_dim.queue_redraw()
		_leaders.queue_redraw()
		_stage.refresh_frames()


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	if _panel == null:
		return
	ThemePalette.restyle_tree(self)
	_stage.refresh_theme()
	_button_sizes.clear()
	if _open:
		_show_step(_index, false)


## A key was rebound: buttons, key caps and descriptions name the new keys.
func _on_key_bindings_changed(_action_id: StringName) -> void:
	if _panel == null:
		return
	_button_sizes.clear()
	_refresh_key_hints()
	if _open:
		_show_step(_index, false)


## Key hints came back (a key pressed on a touch phone) or went: the caps,
## the tooltips and the caption (caption_touch) follow.
func _on_key_hints_changed() -> void:
	_on_key_bindings_changed(&"")


func _redraw_leaders() -> void:
	if _leaders != null:
		_leaders.queue_redraw()


# ----------------------------------------------------------------------------
# Drawing
# ----------------------------------------------------------------------------

## How strongly the stage draws the frame of a piece: as far as its word in
## the caption has appeared (TutorialStage.frame_level).
func _frame_level(kind: StringName, nth: int) -> float:
	return 1.0 if kind == &"" else _caption.mark_progress(kind, nth)


## Darkens everything under the card, except the control a step is about,
## which gets its frame. Right behind the card it is wholly dark: at the
## card's cut corners a bit of the gauge looked out (second picture round,
## F22).
func _draw_dim() -> void:
	if not _open:
		return
	var shade: Color = Color(UiStyle.color(&"bg.base"), 0.8 if ThemePalette.high_contrast() else 0.66)
	_dim.draw_rect(_panel.get_rect(), Color(shade, 1.0), true)
	var hole: Rect2 = control_frame()
	if not hole.has_area():
		_dim.draw_rect(Rect2(Vector2.ZERO, size), shade, true)
		return
	_dim.draw_rect(Rect2(0.0, 0.0, size.x, maxf(0.0, hole.position.y)), shade, true)
	_dim.draw_rect(Rect2(0.0, hole.end.y, size.x, maxf(0.0, size.y - hole.end.y)), shade, true)
	_dim.draw_rect(Rect2(0.0, hole.position.y, maxf(0.0, hole.position.x), hole.size.y), shade, true)
	_dim.draw_rect(Rect2(hole.end.x, hole.position.y, maxf(0.0, size.x - hole.end.x), hole.size.y), shade, true)
	_draw_control_frame(hole)


## True when the control's frame does not breathe.
static func _still_frame() -> bool:
	return ThemePalette.reduced_motion() or ThemePalette.high_contrast()


## The frame round a control, whole inside `frame`: a line in the light of
## the stage, like the caption's word for the control, breathing slowly.
func _draw_control_frame(frame: Rect2) -> void:
	var width: float = FRAME_LINE + (1.0 if ThemePalette.high_contrast() else 0.0)
	var level: float = 1.0 if _still_frame() else 0.8 + 0.2 * cos(_clock * TAU / FRAME_BREATH)
	var points: PackedVector2Array = GridCell.rounded_points(frame.grow(-width * 0.5), FRAME_CORNER)
	points.append(points[0])
	_dim.draw_polyline(points, Color(UiStyle.color(&"bg.base"), 0.8), width + 2.0)
	_dim.draw_polyline(points, Color(UiStyle.color(&"light.solus"), level), width, true)


## POINTER LINES (see the header) on screen now: [{kind, nth, from, to,
## level}], in this control's pixels.
func pointer_lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _open or _demo_of(_index) == null or size.x < LINES_FROM or UiStyle.form() == UiStyle.FORM_SIDEWAYS:
		return out
	var caption_at: Vector2 = _panel.position + _caption.position
	var stage_at: Vector2 = _panel.position + _stage.position
	var words: Array[Rect2] = []
	var under: float = 0.0
	for rect: Rect2 in _caption.word_rects():
		words.append(Rect2(rect.position + caption_at, rect.size))
		under = maxf(under, rect.end.y + caption_at.y)
	for rect: Rect2 in _stage.word_boxes():
		words.append(Rect2(rect.position + stage_at, rect.size))
	var pieces: Array[Rect2] = []
	for rect: Rect2 in _stage.piece_boxes():
		pieces.append(Rect2(rect.position + stage_at, rect.size))
	var to_local: Transform2D = get_global_transform().affine_inverse()
	var marks: Array[Dictionary] = []
	var starts: Array[Vector2] = []
	var named: Array[Rect2] = []
	var seen: Dictionary[StringName, int] = {}
	for kind: StringName in TutorialPicture.caption_kinds(_caption.words()):
		var nth: int = seen.get(kind, 0)
		seen[kind] = nth + 1
		for place: Rect2 in _stage.places_of(kind, nth):
			marks.append({"kind": kind, "nth": nth, "place": place})
			starts.append(Vector2(_caption.mark_rect(kind, nth).get_center().x + caption_at.x, under + LINE_START))
			named.append(Rect2(to_local * place.position, place.size))
	var lines: Array[PackedVector2Array] = TutorialLayout.pointer_lines(starts, named, words, pieces)
	for index: int in lines.size():
		# Only from a word that is up to a piece that is on the board already.
		var mark: Dictionary = marks[index]
		var level: float = _caption.mark_progress(mark["kind"], mark["nth"])
		if level > 0.0 and _stage.places_of(mark["kind"], mark["nth"], true).has(mark["place"]):
			out.append({"kind": mark["kind"], "nth": mark["nth"], "from": lines[index][0], "to": lines[index][1], "level": level})
	return out


func _draw_leaders() -> void:
	for line: Dictionary in pointer_lines():
		var color: Color = TutorialCaption.kind_color(line["kind"])
		if color.get_luminance() < 0.35:
			color = color.lightened(0.35)
		color.a = line["level"]
		ThemePalette.draw_dotted_line(_leaders, line["from"], line["to"], Color(UiStyle.color(&"bg.base"), 0.8 * color.a), 5.0, 7.0, 5.0)
		ThemePalette.draw_dotted_line(_leaders, line["from"], line["to"], color, 2.5, 7.0, 5.0)
