extends Control
## The animated tutorial of a level (spec 15.10): shown by the board instead
## of the intro panel when the level file has a "tutorial". One step at a
## time, each a few large words (tutorial_caption.gd) appearing in step with
## a demonstration (tutorial_stage.gd) that the real simulation resolved
## (src/systems/tutorial_demo.gd), or with a highlight on a part of the HUD.
##
##     const TutorialPlayer := preload("res://src/ui/tutorial_player.gd")
##     player.right_margin = hud_width        # keep the HUD visible
##     player.top_margin = strip_bottom       # portrait: the info strip
##     player.bottom_margin = panel_height    # portrait: the control panel
##     player.open(level, {&"tray": tray_control, &"pulse": pulse_button, ...})
##     player.closed.connect(...)
##
## The player is a full-screen overlay: it dims the board, swallows pointer
## input and keeps keyboard focus on its own buttons while it is open.
##
## CONTROLS (the player sets the pace; nothing ever advances on its own)
##   Next     the Next button, Confirm (ui_accept) on it, Move right, or a
##            tap on the picture. After the last step it closes the tutorial.
##   Back     the Back button or Move left
##   Replay   the Replay button or Move up / Move down
##   Skip     the Skip button; the board also closes the tutorial on Back
##            (ui_cancel) through close().
##   A tap on the picture while it is still moving finishes the animation.
##   Pips     the step progress (step_progress.gd) sits under the picture
##            at the panel's leading edge (with the caption; owner
##            2026-12-02), above the buttons: one pip per step (done / current /
##            upcoming by shape) and "Step 2 of 5". A click, a tap or Confirm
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
##     simulation did). The same text is the description of the Next button.
##   - Font scale, high contrast and the colour-blind palettes are followed;
##     emphasised words carry a picture and an underline, never colour alone.
##
## LANGUAGES (spec 15.22): every text is in the active language. The level's
## name, intro, captions and alt come from the level file and go through
## I18n.t_data() (captions via Step.shown_words()) before their tokens are
## filled; the player's own texts through I18n.t() / I18n.tn(). The board
## is pinned left to right, but the panel's content follows the language:
## right to left (Hebrew) the caption, title, pips and buttons are mirrored;
## the miniature grid (Stage) stays left to right.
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
## back (KeyHints.changed) the step is shown again with its keys.
##
## SIDEWAYS PHONES (spec 15.35): in the sideways phone form (UiStyle.form()
## is FORM_SIDEWAYS; a flip reopens the board, so the panel is built once per
## form) the panel is short and wide: the picture stands beside the words
## (Column/Sides: Picture, then Caption, the words taking SIDE_WORDS_SHARE
## of the width; Sides/Words holds the caption), and the buttons sit in the
## foot row under both (Column/Foot), keeping one line at font scale 2.0 on
## the SE 1st gen held sideways (568x270). The pips keep one line
## (_place_pips()): beside the buttons in the foot when both fit the
## panel's width, else under the words when the caption is shorter than
## the picture and the words column is wide enough, else under the picture
## (Sides/Picture). The picture shows the gauge in its one-row thin form
## (TutorialStage.thin_gauge) and keeps the size its demo needs
## (TutorialStage.least_size(run), the step's own run), the density steps
## read the panel's real height (_panel_height()), and at density 3 the caption may
## shrink to TutorialCaption.MIN_SHRINK_DEEP as upright. Last, when the
## panel is still over the window and the words column is taller than the
## picture, the caption gives way by what is over (TutorialCaption.max_height,
## at most down to the picture's height; never below its font floor), so
## every step fits at 752x290, 667x325 and 568x270 at font scale 2.0
## (test_hud_layout_smoke, SIDEWAYS TUTORIAL). In right to left
## the sides swap with the language; the picture stays left to right inside.
##
## Tests drive it with next() / back() / replay() / skip() and read state().

## The tutorial was closed (skipped, finished, or close() was called).
signal closed()
## A step is now showing.
signal step_changed(index: int)

const LevelData := preload("res://src/levels/level_data.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const TutorialCaption := preload("res://src/ui/tutorial_caption.gd")
const TutorialStage := preload("res://src/ui/tutorial_stage.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const StepProgress := preload("res://src/ui/step_progress.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")

## What a "point" target is called. A target that is a board piece is
## named by POINT_PIECES instead: a proper name, never translated.
const POINT_NAMES: Dictionary = {
	&"tray": "Operator tray", &"wave": "Next wave", &"pulse": "Pulse button", &"gauge": "Chaos gauge",
	&"score": "Score", &"hint": "Hint button",
}
## The "point" targets that are board pieces (spec 15.27): the name, which
## also fills the "%s" of its POINT_SENTENCES entry.
const POINT_PIECES: Dictionary = {
	&"collectors": Names.OBSERVERS,
}
## What a screen reader hears for a "point" step with no `alt`: one whole
## sentence per target, so a language can make the verb agree with the noun.
const POINT_SENTENCES: Dictionary = {
	&"tray": "The operator tray is highlighted.", &"wave": "The next wave is highlighted.",
	&"pulse": "The pulse button is highlighted.", &"gauge": "The chaos gauge is highlighted.",
	&"score": "The score is highlighted.", &"collectors": "The %s are highlighted.",
	&"hint": "The hint button is highlighted.",
}
const PANEL_MAX: Vector2 = Vector2(880.0, 680.0)
const PANEL_MIN: Vector2 = Vector2(280.0, 260.0)
## SIDEWAYS PHONES: the share of the panel's inner width the words column
## takes beside the picture.
const SIDE_WORDS_SHARE: float = 0.64
## SIDEWAYS PHONES: the gap between the picture and the words.
const SIDE_GAP: int = 12
## The least height of a demo picture with the compact spacing.
const STAGE_MIN_COMPACT: float = 72.0
## A step ties at most this many emphasised words to things in the picture.
const MAX_LEADERS: int = 3
## Re-layouts _relayout() may start in a row on its own (see _relayout_streak).
const MAX_RELAYOUT_STREAK: int = 3

## Pixels at the right edge of the screen the panel keeps clear, so the HUD
## stays visible for the steps that point at it.
var right_margin: float = 0.0:
	set(value):
		right_margin = maxf(0.0, value)
		if _panel != null:
			_layout_panel()

## Pixels at the top and the bottom of the screen the panel keeps clear
## (the portrait HUD's info strip and control panel, spec 15.25). Dropped
## with right_margin when the panel does not fit (see _layout_panel()).
var top_margin: float = 0.0:
	set(value):
		top_margin = maxf(0.0, value)
		if _panel != null:
			_layout_panel()

var bottom_margin: float = 0.0:
	set(value):
		bottom_margin = maxf(0.0, value)
		if _panel != null:
			_layout_panel()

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
## The panel's minimum size at the last layout, and whether a re-layout is
## already queued (see _queue_relayout()).
var _laid_out_min: Vector2 = Vector2.ZERO
var _relayout_queued: bool = false
## Re-layouts in a row that _relayout() started on its own (no step change,
## resize or setting change between them). A layout can change the minimum
## size it is compared with (the density steps change the caption's lines),
## so without this cap two layouts could queue each other forever.
var _relayout_streak: int = 0
var _in_relayout: bool = false
## How tight the panel is laid out (_apply_density()): 0 normal, 1 compact
## spacing, 2 compact spacing without the title line, with room for only
## the words of the step shown, wrapped to at most 2 lines.
var _density: int = 0
## Upright: the buttons' keycaps are off because the panel was wider than
## the window with them (_layout_panel()).
var _wide_bare: bool = false
## The last step of _layout_panel_steps(): a panel still taller than the
## window at density 3 shows the gauge in its thin form (one row, the note
## on one line), as on a sideways phone.
var _thin_fallback: bool = false
## Density 3:the buttons show no keycap (_key_of()).
var _bare_caps: bool = false
var _header: HBoxContainer = null
var _margin: MarginContainer = null
var _column: VBoxContainer = null
## SIDEWAYS PHONES: true when the picture stands beside the words.
var _side_by_side: bool = false
var _buttons: HFlowContainer = null

var _dim: Control = null
var _panel: PanelContainer = null
var _title: Label = null
## The header's two forms (_fit_title()): "Level 29: At Most Nine", and the
## level number alone for a header too narrow for the whole line (a phone
## upright at a large font scale), so the title is never cut with "...".
var _title_full: String = ""
var _title_short: String = ""
var _progress: StepProgress = null
## SIDEWAYS PHONES: the picture column (Sides/Picture), the words column
## (Sides/Words) and the foot row (Column/Foot) the pips move between
## (_place_pips()); null otherwise.
var _picture: VBoxContainer = null
var _words: VBoxContainer = null
var _foot: HBoxContainer = null
var _pips_flags: int = Control.SIZE_FILL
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
	_fit_title()
	_refresh_key_hints()
	_layout_panel()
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
##  highlighted: bool (a point step found its HUD element), spoken: String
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
	info["highlighted"] = step.point != &"" and _target_rect(step.point).has_area()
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


## The step progress under the picture (for tests).
func get_progress() -> StepProgress:
	return _progress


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

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	ThemePalette.style_panel(_panel)
	_panel.gui_input.connect(_on_panel_gui_input)
	# The button flow's height depends on the width it was last sorted at, so
	# the first layout (before the panel had its width) can be too tall: lay
	# out again, once per frame, whenever the minimum size changes.
	_panel.minimum_size_changed.connect(_queue_relayout)
	add_child(_panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.name = "Margin"
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	# The board above is pinned left to right (game_board.gd); the panel's
	# words, pips and buttons follow the language (Hebrew mirrors them,
	# spec 15.22). Only the miniature grid stays left to right.
	margin.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	_panel.add_child(margin)
	_margin = margin
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(column)
	_column = column

	var header: HBoxContainer = HBoxContainer.new()
	header.name = "Header"
	header.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_theme_constant_override(&"separation", 12)
	column.add_child(header)
	_header = header
	_title = ThemePalette.make_label("", 15, ThemePalette.text_dim())
	_title.name = "Title"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.clip_text = true
	_title.resized.connect(_fit_title)
	header.add_child(_title)

	# SIDEWAYS PHONES (see the header): the picture beside the words.
	_side_by_side = UiStyle.form() == UiStyle.FORM_SIDEWAYS
	var sides: HBoxContainer = null
	var picture: VBoxContainer = null
	if _side_by_side:
		sides = HBoxContainer.new()
		sides.name = "Sides"
		sides.mouse_filter = Control.MOUSE_FILTER_PASS
		sides.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sides.add_theme_constant_override(&"separation", SIDE_GAP)
		column.add_child(sides)
		picture = VBoxContainer.new()
		picture.name = "Picture"
		picture.mouse_filter = Control.MOUSE_FILTER_PASS
		picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picture.add_theme_constant_override(&"separation", 4)

	_caption = TutorialCaption.new()
	_caption.name = "Caption"
	_caption.resized.connect(_redraw_leaders)
	if sides == null:
		column.add_child(_caption)

	_stage = TutorialStage.new()
	_stage.name = "Stage"
	_stage.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_stage.resized.connect(_redraw_leaders)
	_stage.cue_reached.connect(_on_cue_reached)
	_stage.finished.connect(_redraw_leaders)
	if sides != null:
		_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		picture.add_child(_stage)
		sides.add_child(picture)
		var words: VBoxContainer = VBoxContainer.new()
		words.name = "Words"
		words.mouse_filter = Control.MOUSE_FILTER_PASS
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override(&"separation", 4)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_stretch_ratio = SIDE_WORDS_SHARE / (1.0 - SIDE_WORDS_SHARE)
		sides.add_child(words)
		_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(_caption)
		_words = words
	else:
		column.add_child(_stage)

	# Step progress: under the picture at the leading edge, above the buttons.
	_progress = StepProgress.new()
	_progress.step_chosen.connect(_on_pip_chosen)
	_progress.pip_focused.connect(_on_pip_focused)
	_pips_flags = _progress.size_flags_horizontal
	if picture != null:
		picture.add_child(_progress)
	else:
		column.add_child(_progress)

	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.name = "Buttons"
	buttons.mouse_filter = Control.MOUSE_FILTER_PASS
	buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"h_separation", 10)
	buttons.add_theme_constant_override(&"v_separation", 8)
	if picture != null:
		# SIDEWAYS PHONES: the foot row, where the pips go beside the
		# buttons when both fit one line (_place_pips()).
		var foot: HBoxContainer = HBoxContainer.new()
		foot.name = "Foot"
		foot.mouse_filter = Control.MOUSE_FILTER_PASS
		foot.alignment = BoxContainer.ALIGNMENT_CENTER
		foot.add_theme_constant_override(&"separation", SIDE_GAP)
		column.add_child(foot)
		buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(buttons)
		_foot = foot
		_picture = picture
	else:
		column.add_child(buttons)
	_buttons = buttons
	_skip_button = Keycap.make_button(I18n.t("Skip"), I18n.t("Skip the tutorial"), "", 16)
	_skip_button.name = "SkipButton"
	_skip_button.pressed.connect(_on_button.bind(&"skip"))
	_back_button = Keycap.make_button(I18n.t("Back"), I18n.t("Previous step"), "", 16)
	_back_button.name = "BackButton"
	_back_button.pressed.connect(_on_button.bind(&"back"))
	_replay_button = Keycap.make_button(I18n.t("Replay"), I18n.t("Replay this step"), "", 16)
	_replay_button.name = "ReplayButton"
	_replay_button.pressed.connect(_on_button.bind(&"replay"))
	_next_button = Keycap.make_button(I18n.t("Next"), I18n.t("Next step"), "", 19, ThemePalette.good())
	_next_button.name = "NextButton"
	_next_button.pressed.connect(_on_button.bind(&"next"))
	for button: Button in [_skip_button, _back_button, _replay_button, _next_button]:
		buttons.add_child(button)

	_leaders = Control.new()
	_leaders.name = "Leaders"
	_leaders.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_leaders.draw.connect(_draw_leaders)
	add_child(_leaders)
	_leaders.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_density(0)


## Spacing of the panel (see _density): the normal values, or the compact
## ones when the window is compact and the panel would not fit otherwise
## (_layout_panel). Touch targets stay at least ThemePalette.MIN_TOUCH_TARGET.
## The title hidden at level 2 is also the HUD's level name, and screen
## readers still hear the level's intro when the tutorial opens.
func _apply_density(level: int) -> void:
	_density = level
	var compact: bool = level > 0
	_header.visible = level < 2
	_caption.max_lines = 2 if level >= 2 else TutorialCaption.MAX_LINES
	# Upright and on a sideways phone, density 3 also lets a long caption
	# (nl, rm at font scale 2.0 on 360x560; level 64, then 25, at 568x270) shrink
	# further, to the text floor.
	_caption.min_shrink = TutorialCaption.MIN_SHRINK_DEEP if level >= 3 and (UiStyle.portrait_form() or _side_by_side) else TutorialCaption.MIN_SHRINK
	_progress.tight = level >= 3
	var bare: bool = level >= 3 or _wide_bare
	if _bare_caps != bare:
		_bare_caps = bare
		_refresh_key_hints()
		Keycap.set_button_key(_next_button, _key_of(KeyBindings.ACCEPT))
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		_margin.add_theme_constant_override(side, 6 if compact else 8)
	_column.add_theme_constant_override(&"separation", 6 if compact else 10)
	_buttons.add_theme_constant_override(&"v_separation", 4 if compact else 8)
	_next_button.custom_minimum_size = Vector2(
		float(ThemePalette.MIN_TOUCH_TARGET) if level >= 3 else 150.0, float(ThemePalette.MIN_TOUCH_TARGET) if compact else 50.0)


## The header shows the whole title when it fits its width, else the level
## number alone ("Level 5"): the name is the HUD's level line too, and screen
## readers hear the level's intro when the tutorial opens.
func _fit_title() -> void:
	if _title == null or _title_full.is_empty():
		return
	var font: Font = _title.get_theme_font(&"font")
	var font_size: int = _title.get_theme_font_size(&"font_size")
	var needed: float = font.get_string_size(_title_full, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var text: String = _title_full if needed <= _title.size.x or _title.size.x <= 0.0 else _title_short
	if _title.text != text:
		_title.text = text


## Lays the panel out. On a compact window (UiStyle.is_compact) a panel that
## would not fit gets the compact spacing and a shorter picture; if it still
## does not fit it may cover the HUD (right_margin, top_margin and
## bottom_margin are dropped together) to get the room that saves rows of
## words and buttons; then (large font scales) it drops the title line and
## keeps this step's words to 2 lines; and last (a phone held upright at a
## large font scale) the buttons lose their keycaps and the pips shrink to
## the touch target (density 3, BARE CAPS: tooltips and descriptions keep
## the keys; upright, the name tag of a step without a demo is shorter too,
## and the caption may shrink to TutorialCaption.MIN_SHRINK_DEEP). A demo's
## picture is never shorter than its demo needs (TutorialStage.least_size()
## at the panel's inner width: the grid at MIN_CELL, the gauge and its
## wrapped note); a gauge step whose panel is still too tall at density 3
## shows the gauge in its thin one-row form (_thin_fallback).
##
## Upright (spec 15.25), a panel that is still wider than the window (a
## long translated button word with its keycap at a large font scale) drops
## the buttons' keycaps too, at whatever density it is (_wide_bare), and is
## laid out again.
func _layout_panel() -> void:
	if not _in_relayout:
		_relayout_streak = 0
	_wide_bare = false
	_layout_panel_steps()
	if UiStyle.portrait_form() and not _bare_caps and _panel.position.x + _panel.size.x > size.x - 4.0 + 0.5:
		_wide_bare = true
		_layout_panel_steps()


## Whether the step on screen shows a demo with the chaos gauge.
func _stage_has_gauge() -> bool:
	var step: TutorialData.Step = current_step()
	if step == null or step.kind() != TutorialData.KIND_DEMO:
		return false
	var run: TutorialDemo = _run_for(_index)
	return run != null and run.entropy_enabled and run.entropy != null


## The steps of _layout_panel() from density 0 up.
func _layout_panel_steps() -> void:
	_caption.max_height = 0.0
	_thin_fallback = false
	if _density != 0 or _bare_caps != _wide_bare:
		_apply_density(0)
	var top: float = minf(top_margin, size.y * 0.5)
	var bottom: float = minf(bottom_margin, maxf(0.0, size.y - top - PANEL_MIN.y))
	_layout_panel_in(size.x - right_margin, top, bottom)
	if not UiStyle.is_compact(size):
		return
	var room: float = size.y - top - bottom - 8.0
	if _panel_height() > room:
		_apply_density(1)
		_layout_panel_in(size.x - right_margin, top, bottom)
	if _panel_height() > room:
		room = size.y - 8.0
		_layout_panel_in(size.x)
	if _panel_height() > room:
		_apply_density(2)
		_layout_panel_in(size.x)
	if _panel_height() > room:
		_apply_density(3)
		_layout_panel_in(size.x)
	# Still over (a gauge level at a large font scale on a small window):
	# the gauge takes its thin one-row form, as on a sideways phone.
	if not _side_by_side and _panel_height() > room and _stage_has_gauge():
		_thin_fallback = true
		_layout_panel_in(size.x)
	# SIDEWAYS PHONES: last, a words column taller than the picture gives
	# way: the caption shrinks (TutorialCaption.max_height) by what the
	# panel is over, at most down to the picture's height.
	for _pass: int in 2:
		if not _side_by_side or _panel_height() <= room:
			break
		var over: float = _panel_height() - room
		var spare: float = _words.get_combined_minimum_size().y - _picture.get_combined_minimum_size().y
		if spare <= 0.5:
			break
		var caption_h: float = _caption.get_combined_minimum_size().y
		_caption.max_height = maxf(1.0, caption_h - minf(over, spare))
		_layout_panel_in(size.x)


## The panel's height after a layout: its size, or its least height when a
## sort after it made the content taller (a picture made wider by a row of
## pips squeezes the words, which then wrap to more lines).
func _panel_height() -> float:
	return maxf(_panel.size.y, _panel.get_combined_minimum_size().y)


## Lays the panel out centred in the screen's `width` px from the left,
## between `top` and `bottom` px from the top and bottom edges.
func _layout_panel_in(width: float, top: float = 0.0, bottom: float = 0.0) -> void:
	var area: Vector2 = Vector2(maxf(PANEL_MIN.x + 16.0, width), maxf(0.0, size.y - top - bottom))
	var scale_now: float = ThemePalette.font_scale()
	var limit: Vector2 = Vector2(PANEL_MAX.x, PANEL_MAX.y * clampf(scale_now, 1.0, 1.5))
	var wanted: Vector2 = Vector2(
		clampf(area.x - 32.0, PANEL_MIN.x, limit.x), clampf(area.y - 24.0, PANEL_MIN.y, limit.y))
	# Room for the longest caption, so the picture does not jump between steps.
	if _tutorial != null:
		var inner: float = _caption_width(wanted.x)
		var tallest: float = 0.0
		for step: TutorialData.Step in _steps:
			if _density < 2 or step == current_step():
				tallest = maxf(tallest, _caption.height_for(step.shown_words(_touch_caption()), inner))
		_caption.reserve_height = tallest
		# The caption wraps to the width it is about to get, so the height
		# measured below is final (a later sort does not change it and start
		# another layout).
		_caption.fit_width(inner)
	# A step with a demo gets the tall panel. A step that points at the HUD
	# needs only its words: the panel shrinks, but its bottom edge - and so
	# the buttons - stays where it was, and the board shows above it.
	var step: TutorialData.Step = current_step()
	var compact: bool = step != null and step.demo == null
	# Upright at density 3 the name tag of a step without a demo is shorter
	# (TutorialStage.tight_chip, spec 15.25); landscape keeps its size.
	_stage.tight_chip = _density >= 3 and UiStyle.portrait_form()
	_stage.custom_minimum_size = Vector2(0.0, float(ThemePalette.font_size(20)) * _stage.chip_lines() + 8.0 if compact else (STAGE_MIN_COMPACT if _density > 0 else 110.0))
	_stage.thin_gauge = _side_by_side or _thin_fallback
	if _side_by_side and not compact:
		# SIDEWAYS PHONES: the picture shares its column with the pips; it
		# keeps the size its demo needs (TutorialStage.least_size()).
		var least: Vector2 = _stage.least_size(_run_for(_index) if step != null and step.kind() == TutorialData.KIND_DEMO else null)
		_stage.custom_minimum_size = Vector2(least.x, maxf(_stage.custom_minimum_size.y, least.y))
	elif not compact:
		# Upright and sideways the picture is as wide as the panel; it keeps
		# the height its demo needs (the grid at MIN_CELL, the gauge and its
		# note wrapped at that width, or beside the grid when that is
		# shorter), above STAGE_MIN_COMPACT's 72 px.
		var least_wide: Vector2 = _stage.least_size(_run_for(_index) if step != null and step.kind() == TutorialData.KIND_DEMO else null, _inner_width(wanted.x))
		_stage.custom_minimum_size.y = maxf(_stage.custom_minimum_size.y, least_wide.y)
	_panel.custom_minimum_size = Vector2.ZERO
	if _side_by_side:
		# SIDEWAYS PHONES: the pips keep one line: beside the buttons when
		# both fit the panel's width, else under the words when they are
		# shorter than the picture and wide enough, else under the picture.
		_progress.custom_minimum_size.x = 0.0
		var pips_w: float = _one_line_width(_progress)
		_progress.custom_minimum_size.x = pips_w
		var inner_w: float = _inner_width(wanted.x)
		var words_w: float = _caption_width(wanted.x)
		var place: Container = _foot
		if inner_w - float(SIDE_GAP) - _one_line_width(_buttons) < pips_w:
			place = _picture
			if words_w >= pips_w and _caption.get_combined_minimum_size().y < _stage.custom_minimum_size.y:
				place = _words
		_place_pips(place)
	# The flows (pips, buttons) and the caption are as tall as the width
	# they were last sorted at, so sort now, at this width, before measuring
	# (twice: a child's new height can change its parent's sort).
	for _pass: int in 2:
		_panel.size = wanted
		_sort_now(_panel)
	var needed: Vector2 = _panel.get_combined_minimum_size()
	if needed.x > wanted.x:
		# Something (a button row) is wider: the caption gets that width.
		_caption.fit_width(_caption_width(needed.x))
		needed = _panel.get_combined_minimum_size()
	var tall: Vector2 = Vector2(maxf(wanted.x, needed.x), maxf(wanted.y, needed.y))
	var top_left: Vector2 = Vector2(maxf(4.0, (area.x - tall.x) * 0.5), maxf(4.0, (area.y - tall.y) * 0.5)).floor()
	var actual: Vector2 = Vector2(tall.x, needed.y) if compact else tall
	_panel.size = actual
	# Never below the window: on a short (compact) window the bottom stays 4 px
	# above the edge even when the panel is as tall as the area.
	_panel.position = Vector2(top_left.x, top + maxf(0.0, minf(top_left.y + tall.y - actual.y, area.y - 4.0 - actual.y)))
	_sort_now(_panel)
	_laid_out_min = _panel.get_combined_minimum_size()
	_settle_frames = 3
	_dim.queue_redraw()
	_redraw_leaders()


## SIDEWAYS PHONES: puts the pips in `target`: the foot row beside the
## buttons (which saves the sides a row), under the words or under the
## picture. A focused pip keeps the focus, and the Tab links are made again.
func _place_pips(target: Container) -> void:
	if target == null:
		return
	var in_foot: bool = target == _foot
	if _progress.get_parent() == target:
		return
	var focused: int = -1
	if is_inside_tree():
		var owner_now: Control = get_viewport().gui_get_focus_owner()
		focused = _progress.pips().find(owner_now as Button) if owner_now is Button else -1
	_progress.get_parent().remove_child(_progress)
	target.add_child(_progress)
	# In the foot the buttons take the rest of the width; under the picture
	# the pips fill its width (and centre inside it).
	_progress.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if in_foot else _pips_flags
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER if in_foot else Control.SIZE_FILL
	if in_foot:
		_foot.move_child(_progress, 0)
	_link_focus()
	if focused >= 0 and focused < _progress.pips().size():
		_progress.pips()[focused].grab_focus()


## The width `flow` needs to show all its visible children on one line.
static func _one_line_width(flow: FlowContainer) -> float:
	var width: float = 0.0
	var count: int = 0
	for child: Node in flow.get_children():
		var item: Control = child as Control
		if item != null and item.visible:
			width += item.get_combined_minimum_size().x
			count += 1
	return width + float(maxi(0, count - 1) * flow.get_theme_constant(&"h_separation"))


## Sorts `control` and every container below it now, top down, instead of
## in the deferred flush (whose order between nested containers is not
## fixed), so their minimum sizes are those of the size just given.
static func _sort_now(control: Control) -> void:
	if control is Container:
		control.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for child: Node in control.get_children():
		var inner: Control = child as Control
		if inner != null and inner.visible:
			_sort_now(inner)


## The caption's width in a panel `panel_width` pixels wide: the panel's
## box and the margins taken off (beside the picture, SIDEWAYS PHONES, only
## the words column's share).
func _caption_width(panel_width: float) -> float:
	var inner: float = _inner_width(panel_width)
	if _side_by_side:
		inner = floorf((inner - float(SIDE_GAP)) * SIDE_WORDS_SHARE)
	return maxf(60.0, inner)


## The column's width in a panel `panel_width` pixels wide: the panel's box
## and the margins taken off.
func _inner_width(panel_width: float) -> float:
	var box: StyleBox = _panel.get_theme_stylebox(&"panel")
	var sides: float = box.get_minimum_size().x if box != null else 0.0
	sides += float(_margin.get_theme_constant(&"margin_left") + _margin.get_theme_constant(&"margin_right"))
	return panel_width - sides


func _queue_relayout() -> void:
	if _relayout_queued or not _open:
		return
	_relayout_queued = true
	# On the next frame, not deferred: the containers sort in the deferred
	# flush, in no fixed order, and a check between two of their sorts
	# would see a half-sorted panel.
	if is_inside_tree():
		get_tree().process_frame.connect(_relayout, CONNECT_ONE_SHOT)
	else:
		_relayout_queued = false


func _relayout() -> void:
	_relayout_queued = false
	if _relayout_streak >= MAX_RELAYOUT_STREAK:
		return
	if _open and _panel != null and not _panel.get_combined_minimum_size().is_equal_approx(_laid_out_min):
		_relayout_streak += 1
		_in_relayout = true
		_layout_panel()
		_in_relayout = false


## Key caps and descriptions that name a key, as the keys are bound right
## now. Button labels stay plain words; the key is a keycap (Keycap) after
## the word, and screen readers get it as text in the description.
func _refresh_key_hints() -> void:
	_next_button.accessibility_name = I18n.t("Next step")
	Keycap.set_button_key(_back_button, _key_of(KeyBindings.MOVE_LEFT))
	_back_button.accessibility_description = I18n.t("Shows the step before this one.") + _shortcut(KeyBindings.MOVE_LEFT)
	Keycap.set_button_key(_replay_button, _key_of(KeyBindings.MOVE_UP))
	Keycap.set_button_key(_skip_button, _key_of(KeyBindings.BACK))
	_skip_button.accessibility_description = I18n.t("Closes the tutorial and starts the level.") + _shortcut(KeyBindings.BACK)
	_set_tip(_back_button, I18n.t("Shows the step before this one."), KeyBindings.MOVE_LEFT)
	_set_tip(_skip_button, I18n.t("Closes the tutorial and starts the level."), KeyBindings.BACK)


## The keycap a button shows for `action`: none at density 3 (BARE CAPS).
func _key_of(action: StringName) -> String:
	return "" if _bare_caps else KeyBindings.label(action)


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


func _show_step(index: int, announce_it: bool) -> void:
	_index = index
	var step: TutorialData.Step = _steps[index]
	var total: int = _steps.size()
	var last: bool = index >= total - 1
	var animate: bool = not ThemePalette.reduced_motion()
	_progress.show_step(index, total)

	_caption.set_words(step.shown_words(_touch_caption()))
	_layout_panel()
	_reveal_in = -1.0
	_cue_shown = step.segments < 2 or not animate
	var waits_for_stage: bool = false
	match step.kind():
		TutorialData.KIND_DEMO:
			var run: TutorialDemo = _run_for(index)
			if run.beats.is_empty():
				_stage.clear()
			else:
				_caption.start(not animate)
				_stage.show_run(run, animate, maxf(0.35, _caption.first_part_seconds() * 0.7))
				waits_for_stage = animate and run.cue_beat >= 0
		TutorialData.KIND_POINT:
			_scroll_to(step.point)
			var pointed: Rect2 = _target_rect(step.point)
			_stage.show_pointer(_point_name(step.point), pointed.get_center().y if pointed.has_area() else -1.0)
		_:
			_stage.clear()
	if not waits_for_stage:
		_caption.start(not animate)
		if animate and step.segments > 1:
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
	_next_button.text = I18n.t("Got it") if last else I18n.t("Next")
	Keycap.set_button_key(_next_button, _key_of(KeyBindings.ACCEPT))
	_next_button.accessibility_name = I18n.t("Close the tutorial") if last else I18n.t("Next step")
	_link_focus()

	var spoken: String = _step_speech(step)
	_next_button.accessibility_description = spoken
	_panel.accessibility_name = I18n.t("Tutorial, step %d of %d") % [index + 1, total]
	_panel.accessibility_description = spoken
	if announce_it:
		_announce(spoken)
	_settle_frames = 4
	_clock = 0.0
	_dim.queue_redraw()
	_redraw_leaders()
	step_changed.emit(index)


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
		parts.append(I18n.t("Press %s for the next step, %s to go back, %s to skip the tutorial.") % [
			KeyBindings.keys_text(KeyBindings.MOVE_RIGHT), KeyBindings.keys_text(KeyBindings.MOVE_LEFT),
			KeyBindings.keys_text(KeyBindings.BACK)])
	return " ".join(parts)


## What a "point" target is called, in the active language (POINT_NAMES).
static func _point_name(point: StringName) -> String:
	if POINT_PIECES.has(point):
		return str(POINT_PIECES[point])
	if not POINT_NAMES.has(point):
		return String(point)
	return I18n.t(str(POINT_NAMES[point]))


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
	for button: Button in [_skip_button, _back_button, _replay_button, _next_button]:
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


## The screen rectangle of a HUD element a step points at; empty when the
## board gave none or it is hidden.
func _target_rect(point: StringName) -> Rect2:
	var target: Control = _targets.get(point)
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
		return Rect2()
	return target.get_global_rect()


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


## Left / right step through the tutorial and up / down replay the step,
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
		if not _replay_button.disabled:
			replay()
	else:
		return
	get_viewport().set_input_as_handled()


## A tap on the picture: finish the animation, or go on when it is over.
func _on_panel_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var button: InputEventMouseButton = event
	if not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	_panel.accept_event()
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
	var step: TutorialData.Step = current_step()
	var pulsing: bool = step != null and step.point != &"" and not ThemePalette.reduced_motion()
	if _settle_frames > 0 or pulsing or is_animating():
		_settle_frames = maxi(0, _settle_frames - 1)
		_dim.queue_redraw()
		_leaders.queue_redraw()


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	if _panel == null:
		return
	ThemePalette.restyle_tree(self)
	_stage.refresh_theme()
	if _open:
		_layout_panel()
		_show_step(_index, false)


## A key was rebound: buttons, key caps and descriptions name the new keys.
func _on_key_bindings_changed(_action: StringName) -> void:
	if _panel == null:
		return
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

func _hole() -> Rect2:
	var step: TutorialData.Step = current_step()
	if step == null or step.point == &"":
		return Rect2()
	var target: Rect2 = _target_rect(step.point)
	if not target.has_area():
		return Rect2()
	var local: Rect2 = Rect2(get_global_transform().affine_inverse() * target.position, target.size)
	return local.grow(8.0)


## Darkens everything behind the panel, except the HUD element a step points at.
func _draw_dim() -> void:
	if not _open:
		return
	var shade: Color = Color(UiStyle.color(&"bg.base"), 0.8 if ThemePalette.high_contrast() else 0.66)
	var hole: Rect2 = _hole()
	if not hole.has_area():
		_dim.draw_rect(Rect2(Vector2.ZERO, size), shade, true)
		return
	_dim.draw_rect(Rect2(0.0, 0.0, size.x, maxf(0.0, hole.position.y)), shade, true)
	_dim.draw_rect(Rect2(0.0, hole.end.y, size.x, maxf(0.0, size.y - hole.end.y)), shade, true)
	_dim.draw_rect(Rect2(0.0, hole.position.y, maxf(0.0, hole.position.x), hole.size.y), shade, true)
	_dim.draw_rect(Rect2(hole.end.x, hole.position.y, maxf(0.0, size.x - hole.end.x), hole.size.y), shade, true)


func _draw_leaders() -> void:
	if not _open:
		return
	var step: TutorialData.Step = current_step()
	if step == null:
		return
	match step.kind():
		TutorialData.KIND_POINT:
			_draw_point_leader()
		TutorialData.KIND_DEMO:
			_draw_word_leaders(step)


## A frame around the HUD element and an arrow to it from the name tag.
func _draw_point_leader() -> void:
	var hole: Rect2 = _hole()
	if not hole.has_area():
		return
	var accent: Color = ThemePalette.focus()
	var beat: float = 0.0 if ThemePalette.reduced_motion() else 0.5 + 0.5 * sin(_clock * 4.0)
	var frame: Rect2 = hole.grow(2.0 + 3.0 * beat)
	_leaders.draw_rect(frame, Color(UiStyle.color(&"bg.base"), 0.85), false, 8.0)
	_leaders.draw_rect(frame, accent, false, 4.0)
	var chip: Rect2 = _stage.chip_rect()
	if not chip.has_area():
		return
	var to_local: Transform2D = get_global_transform().affine_inverse()
	var start: Vector2 = to_local * Vector2(chip.end.x, chip.get_center().y)
	var end: Vector2 = Vector2(frame.position.x - 6.0, clampf(start.y, frame.position.y + 10.0, frame.end.y - 10.0))
	if end.x <= start.x + 12.0:
		return
	var direction: Vector2 = (end - start).normalized()
	var shadow: Color = Color(UiStyle.color(&"bg.base"), 0.85)
	_leaders.draw_line(start, end - direction * 14.0, shadow, 10.0, true)
	_leaders.draw_line(start, end - direction * 14.0, accent, 5.0, true)
	ThemePalette.draw_arrow_head(_leaders, end + direction * 3.0, direction, 28.0, 30.0, shadow)
	ThemePalette.draw_arrow_head(_leaders, end, direction, 22.0, 22.0, accent)


## Ties emphasised words to the things they name on the stage: a frame around
## the thing and a dotted line down to it from under the word.
func _draw_word_leaders(step: TutorialData.Step) -> void:
	var to_local: Transform2D = get_global_transform().affine_inverse()
	var caption_origin: Transform2D = to_local * _caption.get_global_transform()
	var drawn: int = 0
	for kind: StringName in step.emphasis_kinds():
		if drawn >= MAX_LEADERS:
			break
		var progress: float = _caption.mark_progress(kind)
		var target_global: Rect2 = _stage.target_rect(kind)
		if progress <= 0.0 or not target_global.has_area():
			continue
		drawn += 1
		var mark: Rect2 = _caption.mark_rect(kind)
		var target: Rect2 = Rect2(to_local * target_global.position, target_global.size)
		var color: Color = TutorialCaption.kind_color(kind)
		if color.get_luminance() < 0.35:
			color = color.lightened(0.35)
		color.a = progress
		var shadow: Color = Color(UiStyle.color(&"bg.base"), 0.8 * progress)
		var frame: Rect2 = target.grow(3.0)
		_leaders.draw_rect(frame, shadow, false, 6.0)
		_leaders.draw_rect(frame, color, false, 3.0)
		var font_px: float = float(_caption.font_pixels())
		var start: Vector2 = caption_origin * Vector2(mark.get_center().x, mark.get_center().y + font_px * 0.72)
		var end: Vector2 = Vector2(clampf(start.x, frame.position.x + 6.0, frame.end.x - 6.0), frame.position.y - 2.0)
		if end.y <= start.y + 6.0:
			continue
		ThemePalette.draw_dotted_line(_leaders, start, end, shadow, 5.0, 7.0, 5.0)
		ThemePalette.draw_dotted_line(_leaders, start, end, color, 2.5, 7.0, 5.0)
