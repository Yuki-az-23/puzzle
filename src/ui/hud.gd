extends Control
## The game screen's HUD (scene: hud.tscn): a side panel on the right with,
## top to bottom:
##   LevelLabel     the level name on one line: "Level 18: Fragment,
##                  Gather, Resolve", shortened to "Lv 18: Fragment, Gather,
##                  Resolve" only when the full text does not fit, then cut
##                  with "..." if
##                  still too long (short_level_title()). The accessible name
##                  is always the full title ("Level 25: ..." and the world);
##                  the tooltip is the line's whole, uncut text (the full
##                  title, or the "Lv 18: ..." form when shortened)
##                  and the world, so a cut name is always reachable
##   ScoreDisplay   score, combo multiplier, the three stars with their score
##                  marks under them ("win", "1,900", "2,650")
##   ComboGoals     the level's required combos, each done / not yet (hidden
##                  on levels that require none; src/ui/combo_goals.gd)
##   EntropyGauge   hidden on levels without entropy
##   WaveIndicator  THE wave / turn readout: "NEXT WAVE 4 of 5" (or "THIS
##                  WAVE" while it replays) and one pip per wave (spec 15.14)
##   WavePreview    the wave per source, under that heading (spec 5.3)
##   ZoneProgress   one row per collector
##   Status         one line of feedback (two lines tall)
## then, always visible below: the operator tray (OperatorTray, no section
## title at any size: its tiles carry their key number and name, and the tray
## itself is named "Operators" for screen readers; on the web, where
## godot-aria mirrors only buttons, src/ui/aria_support.gd puts "Operators: "
## before the first tray button's description) with Rotate /
## Remove, the wave timer (PulseTimer: planning time, or the auto-pulse
## countdown) right above the Pulse button, the rewind buttons with the
## stamina (RewindControl, spec 15.19, see REWIND below) left of the Pulse
## button, and the Hint, Restart, Menu and Settings buttons, plus a "Hide mistakes" / "Show mistakes" toggle
## (MistakesButton) that is only visible while the board marks the mistakes
## of the last attempt (spec 15.11, set_mistakes_available(); it emits
## mistakes_toggled). The board's WavePacer drives WaveIndicator and
## PulseTimer. There is no separate turn counter: a turn is a wave.
##
## The info part (LevelLabel to Status) sits in a ScrollContainer (InfoScroll)
## that only scrolls when it must (large font scale, a window shorter than the
## 1280x720 design size). It follows the keyboard focus, so Tab to a read-only
## info control (score, combos, gauge, wave readout, wave list, collectors)
## scrolls it into view. At font scale 1.0 and 1280x720 it fits without
## scrolling on every level, in every wave, during the replay and in the
## planning after it (the ScoreDisplay keeps one height whether a combo is
## shown or not); tests/ui/test_hud_layout_smoke.gd checks this for every
## wave of every level. The rail is UiStyle.SIZE_RAIL (392) wide at font
## scale 1.0 and widens with the font scale up to UiStyle.SIZE_RAIL_MAX (480,
## reached at 1.5; rail_width_at(), style spec 3.3 / 4.3), so the buttons
## below take fewer rows and leave the info block more room.
##
##     const Hud := preload("res://src/ui/hud.gd")
##
## The HUD only shows values and reports button presses through signals; the
## board (game_board.gd) owns the game state and calls the set_* methods.
## Everything is built in code in _ready(). The HUD sets UiStyle.theme() on
## itself (so it looks the same with or without Main above it) and its own
## parts use UiStyle type variations: PANEL_RAIL / PANEL_RAIL_COMPACT for the
## rail, HEADER_LARGE for the level name, LABEL_STATUS / LABEL_STATUS_ERROR for the status line, BUTTON_RAIL for the
## small buttons and BUTTON_PULSE for Pulse. The operator tray keeps its
## operator colours (ThemePalette). Call apply_theme() after a settings change.
##
## COMPACT LAYOUT (spec 15.16, visual style spec question 11): when the HUD
## is smaller than 1280x720 (UiStyle.is_compact(), windows down to 960x540)
## the rail is UiStyle.COMPACT_RAIL_MIN wide (it does not grow with the
## font scale), 4 px from the window edge, PANEL_RAIL_COMPACT (10 px padding)
## with 4 px gaps, and:
##   - the tray's buttons are short wide keys (OperatorTray.compact) when
##     four of them fit;
##   - the level name is HEADER_SMALL, the score LABEL_NUMERIC, the combos,
##     the entropy bars and the wave chips smaller (their `compact` forms);
##   - the wave timer sits left of the Pulse button in one row (PulseRow, the
##     timer in its one-line compact form, the button BUTTON_PULSE_COMPACT)
##     when both fit, otherwise above it;
##   - the mistakes toggle moves to the edit row (after Remove), so the
##     button row stays one row;
##   - the status line is one line, and grows to a second when its text
##     needs it and the info block still fits without scrolling; past that
##     it is cut with "..." (the full text is its tooltip and accessible
##     name);
##   - a focused mistakes toggle keeps the focus when it moves between rows.
## Everything still fits without scrolling at 960x540 on every level and wave
## (tests/ui/test_hud_layout_smoke.gd). reserved_width_for() is the width the
## board must leave free.
##
## REWIND (spec 15.19; src/ui/rewind_control.gd, `rewind_control`)
##   Two buttons: RewindButton (tap = one wave back, hold 0.7 s = to wave 1;
##   it carries the stamina as three pips and the number "2 of 3") and
##   RewindFirstButton ("To wave 1", the same as the hold, for players who
##   cannot hold; it shows its cost as one pip and the number). The HUD only places them and passes the board's state on
##   (set_rewind_state()); the board connects to the control's signals. They
##   cost the rail no height at any size:
##   - they sit in PulseLine, the row of the Pulse button, left of it, where
##     the Pulse button has width to spare (1280x720 at every font scale, and
##     the compact layout whenever the timer is above the Pulse button). At
##     font scale 1.0 on the 1280x720 rail the Rewind button has room for its
##     wide form: the word "Rewind" and the rewind key as a keycap;
##   - in the compact layout with the timer LEFT of the Pulse button
##     (960x540 at font scale 1.0) that row is full, so they move into the
##     button row, before Settings (which stays the last control of the Tab
##     order). They move there too whenever even their narrow form does not
##     fit beside the Pulse button's planning label (a long translation at a
##     large font scale, e.g. Polish "Impuls" at 960x540 and font scale 2.0). The four text buttons of that row then use 6 px side padding
##     and the row 4 px gaps (_tighten_button_row()), so it stays one row.
##   A focused rewind button keeps the focus when it moves between rows.
##
## REPLAY LABEL (_place_rewind())
##   During the replay the Pulse button says "Skip" with the Space keycap.
##   When that does not fit the button's room in its row (960x540 at font
##   scale 2.0, in English too), the keycap is left out of the visible label;
##   the tooltip and the accessible description still name the keys
##   ("Shortcut: ..."). When even "Skip" alone does not fit beside the rewind
##   buttons (compact layout), they move into the button row while the
##   replay runs, as they do for planning, and come back after it.
##
## SYNTH CONSOLE LOOK (visual style spec, direction C; spec 15.15)
##   The panel is the rail: UiStyle.panel_box(&"rail") (near-black, chamfered
##   on the diagonal corners) with faint static scanlines (none in high
##   contrast or under reduced motion). The wave heading is small JetBrains
##   Mono capitals; numbers (score, collector counts, wave readout,
##   timer) are JetBrains Mono. Each collector row is an LED segment meter
##   (lit segments in the signal colour, the count written beside it, so the
##   meter is never colour alone). The Pulse button is the &"pulse" console
##   button; while planning a faint halo breathes around it with the music
##   phrase (UiStyle.glow_level, one breath per 4 s, never a flash; still
##   under reduced motion, absent in high contrast).
##
## Buttons name the keys as they are bound right now: Pulse, Rotate, Remove
## and Hint show theirs as a keycap after the label ("Rotate [R]", see
## src/ui/keycap.gd), every tooltip draws the keys as keycaps, and the
## accessible descriptions say them in plain text ("Shortcut: X, Delete or
## Backspace."). refresh_key_hints() reads them from KeyBindings. It runs
## when the HUD is built and whenever the mode changes; call it after the
## bindings change and when key hints come back (the board does both).
## While key hints are hidden (a touch phone with no key pressed yet,
## KeyHints, spec 15.23) the buttons show no keycap (Keycap.set_button_key
## leaves the icon off, so the fit code measures the plain label), the tray
## and the rewind buttons draw none, and the tooltips leave "Shortcut:" out;
## the accessible descriptions are the same.
##
## Languages (spec 15.22): every text the HUD writes is in the active
## language (I18n). Texts handed in (the level and world name, the status
## line, the hint note) are shown as given, so the caller translates them.
## The rail's column follows the language: right to left (Hebrew) its rows
## mirror, and the drawn rows mirror with them (the ZoneProgress rows,
## _row_x(); the wave indicator, combo goals, stars and pulse timer each
## mirror their own drawing). The operator tray stays left to right.

signal pulse_pressed()
signal hint_pressed()
signal restart_pressed()
signal menu_pressed()
signal settings_pressed()
## A tray button was pressed (GameTypes.OpType).
signal operator_chosen(op_type: int)
signal rotate_pressed()
signal remove_pressed()
## The mistakes toggle was pressed; `shown` is the new state.
signal mistakes_toggled(shown: bool)

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const Particle := preload("res://src/particles/particle.gd")
const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
const WavePreview := preload("res://src/ui/wave_preview.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const ScoreDisplay := preload("res://src/ui/score_display.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const PulseTimer := preload("res://src/ui/pulse_timer.gd")
const ComboGoals := preload("res://src/ui/combo_goals.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const RewindControl := preload("res://src/ui/rewind_control.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")

## Plan phase: everything enabled, the main button says "Pulse".
const MODE_PLAN: StringName = &"plan"
## Cascade replay: the tray is locked, the main button says "Skip".
const MODE_REPLAY: StringName = &"replay"
## Level over or failed to load: tray and main button disabled.
const MODE_LOCKED: StringName = &"locked"

## The level line's short form ("Lv 25: ...") replaces "Level 25: ..." only
## when the full text would not fit on one line (style spec 4.3 item 3).
const LEVEL_PREFIX_FULL: String = "Level %d: %s"
const LEVEL_PREFIX_SHORT: String = "Lv %d: %s"
## The font scale at which the rail reaches UiStyle.SIZE_RAIL_MAX.
const RAIL_FULL_SCALE: float = 1.5
## Space between the parts of the panel (UiStyle.COMPACT_GAP when compact).
const SEPARATION: int = 6
## Distance of the rail from the window edge (UiStyle.COMPACT_EDGE when
## compact).
const EDGE: float = 8.0
## Keycap size on the rail buttons and on Pulse.
const RAIL_CAP: int = UiStyle.RAIL_BUTTON_PX - 1
const PULSE_CAP: int = 21
## Most segments of a collector's LED meter.
const METER_MAX_SEGMENTS: int = 16
## Gap between the buttons of the edit row and of the button row.
const ROW_GAP: int = 8
## Side padding of the button row's text buttons while the rewind buttons
## share that row (compact layout, see REWIND in the header).
const TIGHT_PAD: float = 6.0
## Redraws of the Pulse button's halo per second (it breathes slowly).
const GLOW_FPS: float = 20.0

var entropy_gauge: EntropyGauge = null
var wave_preview: WavePreview = null
var operator_tray: OperatorTray = null
var score_display: ScoreDisplay = null
## The wave / turn readout and heading of the wave list (spec 15.14).
var wave_indicator: WaveIndicator = null
## Required combos with their state (hidden when the level needs none).
var combo_goals: ComboGoals = null
## Planning time / auto-pulse countdown above the Pulse button (spec 15.14).
var pulse_timer: PulseTimer = null
var pulse_button: Button = null
var hint_button: Button = null
var restart_button: Button = null
var menu_button: Button = null
var settings_button: Button = null
## The language button right of the level title and the score (spec 15.22).
var language_picker: LanguagePicker = null
var rotate_button: Button = null
var remove_button: Button = null
## Shows / hides the mistake markers; hidden when the board has none.
var mistakes_button: Button = null
## The rewind buttons and the stamina readout (spec 15.19).
var rewind_control: RewindControl = null

var _panel: PanelContainer = null
var _column: VBoxContainer = null
var _info: VBoxContainer = null
## The level title and the score, beside the language button (_build()).
var _title_column: VBoxContainer = null
var _info_scroll: ScrollContainer = null
var _edit_row: HFlowContainer = null
var _button_row: HFlowContainer = null
## Timer and Pulse button: stacked, or side by side when compact.
var _pulse_row: BoxContainer = null
## The Pulse button's own row: the rewind buttons (when they are not in the
## button row) and the Pulse button.
var _pulse_line: HBoxContainer = null
## True while the button row's text buttons use TIGHT_PAD.
var _buttons_tight: bool = false
## The Pulse button's minimum width with its planning label ("Pulse" and its
## keycap), measured by _pulse_button_widest().
var _pulse_planning_width: float = 0.0
## The Pulse button's minimum width with its replay label: "Skip" and the
## Space keycap, and "Skip" alone (_pulse_button_widest()).
var _skip_full_width: float = 0.0
var _skip_bare_width: float = 0.0
## True when the replay label leaves out its keycap because "Skip" and the
## Space keycap do not fit the Pulse button's room (_place_rewind()).
var _skip_bare: bool = false
var _compact: bool = false
## The breathing halo around the Pulse button (drawn by _draw_pulse_glow()).
var _pulse_glow: ChamferStyleBox = null
var _glow_clock: float = 0.0
var _glow_redraw: float = 0.0
var _level_label: Label = null
## The level line's number and name (set_level_title()).
var _level_number: int = 0
var _level_name: String = ""
var _world_name: String = ""
var _status_label: Label = null
var _zones_box: VBoxContainer = null
var _zones: Array[Dictionary] = []
var _mode: StringName = MODE_PLAN
var _status_is_error: bool = false
## The level's hint text, read only by the screen reader (set_hint_note()).
var _hint_note: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiStyle.theme()
	_build()
	_style_rail()
	_apply_compact(UiStyle.is_compact(size), true)
	_layout_panel()
	set_mode(MODE_PLAN)


func _process(delta: float) -> void:
	# The Pulse button's halo breathes while planning (a few redraws a second).
	_glow_clock += delta
	_glow_redraw -= delta
	if _glow_redraw <= 0.0 and pulse_button != null and pulse_button.is_visible_in_tree():
		_glow_redraw = 1.0 / GLOW_FPS
		pulse_button.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _panel != null:
		_layout_panel()


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Width of the side panel in pixels for the current HUD size. The board keeps
## the grid out of this strip.
func panel_width() -> float:
	return panel_width_for(size.x)


## Width the side panel takes on a screen that is `total_width` x
## `total_height` pixels at the current font scale (usable before the HUD
## itself has been laid out). See rail_width_at().
static func panel_width_for(total_width: float, total_height: float = UiStyle.BASE_HEIGHT) -> float:
	return rail_width_at(total_width, total_height, ThemePalette.font_scale())


## The rail width at font scale `scale` (pure; style spec 3.3 / 4.3, spec
## 15.16). At 1280x720 and up: UiStyle.SIZE_RAIL at scale 1.0 (and below),
## growing linearly to UiStyle.SIZE_RAIL_MAX at RAIL_FULL_SCALE and staying
## there. Compact screens (UiStyle.is_compact()): UiStyle.COMPACT_RAIL_MIN at
## every scale, so a 12x12 grid keeps 44 px cells (the info block scrolls
## instead). Never past half the screen.
static func rail_width_at(total_width: float, total_height: float, scale: float) -> float:
	var wanted: float = UiStyle.COMPACT_RAIL_MIN
	if not UiStyle.is_compact(Vector2(total_width, total_height)):
		var grow: float = clampf((scale - 1.0) / (RAIL_FULL_SCALE - 1.0), 0.0, 1.0)
		wanted = lerpf(UiStyle.SIZE_RAIL, UiStyle.SIZE_RAIL_MAX, grow)
	return minf(wanted, maxf(120.0, total_width * 0.5))


## The width the board must leave free at the right of a `view` sized
## screen: the rail plus its distance from the edge on both sides.
static func reserved_width_for(view: Vector2) -> float:
	return panel_width_for(view.x, view.y) + 2.0 * edge_for(view)


## Distance of the rail from the screen edge for a `view` sized screen.
static func edge_for(view: Vector2) -> float:
	return UiStyle.compact_or(view, EDGE, UiStyle.COMPACT_EDGE)


## True while the HUD uses its compact layout.
func is_compact() -> bool:
	return _compact


## "Level 7: The Perfect Loop" ("Lv 7: The Perfect Loop" when that does not
## fit, see short_level_title()). The accessible name always says the full
## title and the world name; the tooltip says the line's uncut text and the
## world name (level_tooltip()).
func set_level_title(number: int, level_name: String, world_name: String = "") -> void:
	var title: String = I18n.t(LEVEL_PREFIX_FULL) % [number, level_name]
	_level_number = number
	_level_name = level_name
	_world_name = world_name
	_level_label.text = title
	_level_label.accessibility_name = title if world_name.is_empty() else I18n.t("%s. World: %s.") % [title, world_name]
	_level_label.tooltip_text = level_tooltip(title, world_name)
	_fit_level_title()


## The level line's tooltip: `shown` (the line's text before any "..." cut,
## so the whole name is reachable when the label elides it) and, on a
## second line, the world name. Pure.
static func level_tooltip(shown: String, world_name: String) -> String:
	return shown if world_name.is_empty() else "%s\n%s" % [shown, world_name]


## The text the level line shows: "Level N: name" when it fits `width` px in
## `font` at `px`, else "Lv N: name" (the label then cuts it with "..." if it
## is still too long). Pure.
static func short_level_title(number: int, level_name: String, font: Font, px: int, width: float) -> String:
	var full: String = I18n.t(LEVEL_PREFIX_FULL) % [number, level_name]
	if font == null or width <= 0.0:
		return full
	if font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x <= width + 0.5:
		return full
	return I18n.t(LEVEL_PREFIX_SHORT) % [number, level_name]


## Picks the level line's full or short form for its current width and font.
func _fit_level_title() -> void:
	if _level_label == null or _level_number <= 0:
		return
	var face: Font = _level_label.get_theme_font(&"font")
	var px: int = _level_label.get_theme_font_size(&"font_size")
	var text: String = short_level_title(_level_number, _level_name, face, px, _level_label.size.x)
	if _level_label.text != text:
		_level_label.text = text
		_level_label.tooltip_text = level_tooltip(text, _world_name)


## The level's required combos (ids) and those triggered so far.
func set_required_combos(required: Array[StringName], triggered: Array[StringName]) -> void:
	combo_goals.set_goals(required, triggered)


## Per-collector progress: the Array from GameSession.zone_progress()
## ({zone_index, pos, accepts, delivered, required, met}).
func set_zones(progress: Array[Dictionary]) -> void:
	var rebuild: bool = progress.size() != _zones.size()
	_zones = progress.duplicate()
	if rebuild:
		for child: Node in _zones_box.get_children():
			_zones_box.remove_child(child)
			child.queue_free()
		for index: int in _zones.size():
			var row: Control = Control.new()
			row.name = "Zone%d" % (index + 1)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.draw.connect(_draw_zone_row.bind(row, index))
			_zones_box.add_child(row)
	_size_zone_rows()
	var parts: PackedStringArray = PackedStringArray()
	for zone: Dictionary in _zones:
		parts.append(_zone_text(zone))
	_zones_box.accessibility_name = I18n.t_noted("%s: %s. (HUD delivery list: its heading, each one's progress)") % [Names.OBSERVERS, "; ".join(parts)]
	_zones_box.accessibility_description = I18n.t("Density that each %s still needs to win the level.") % Names.OBSERVER
	for child: Node in _zones_box.get_children():
		if child is Control:
			(child as Control).queue_redraw()


## One line of feedback under the info block ("Kin armed...", "Cannot place
## here: cell is a wall"). `spoken`: the line's screen-reader name when it
## differs from `text` (the board leaves key names out of the written line on
## a touch phone and keeps them in the spoken one, spec 15.23); "" = `text`.
func set_status(text: String, is_error: bool = false, spoken: String = "") -> void:
	_status_is_error = is_error
	_status_label.text = text
	_status_label.accessibility_name = text if spoken.is_empty() else spoken
	_status_label.tooltip_text = text
	_status_label.theme_type_variation = UiStyle.LABEL_STATUS_ERROR if is_error else UiStyle.LABEL_STATUS
	_fit_status_lines()


## True while the language button's popup of flags is open; the WavePacer
## holds the wave clock meanwhile (spec 15.14, 15.22).
func language_popup_open() -> bool:
	return language_picker != null and is_instance_valid(language_picker) and language_picker.popup_open()


## MODE_PLAN, MODE_REPLAY or MODE_LOCKED.
func set_mode(mode: StringName) -> void:
	_mode = mode
	var plan: bool = mode == MODE_PLAN
	operator_tray.set_locked(not plan)
	hint_button.disabled = not plan
	pulse_button.disabled = mode == MODE_LOCKED
	refresh_key_hints()
	if not plan:
		set_edit_enabled(false)
	set_process(plan and not UiStyle.reduced_motion() and not UiStyle.high_contrast())
	if pulse_button != null:
		pulse_button.queue_redraw()


## Rewrites every label and description that names a key from the current
## bindings. An action without a key gets no "(key)" and no "Shortcut:".
func refresh_key_hints() -> void:
	if pulse_button == null:
		return
	# The label is plain text; the key is drawn after it as a keycap
	# (Keycap.set_button_key) and the tooltip draws the keys as caps too. The
	# accessible names and descriptions stay plain text.
	var tooltips: Dictionary[Button, String] = {}
	# The tooltips without their "Shortcut:" sentence, for a touch phone.
	var bare: Dictionary[Button, String] = {}
	if _mode == MODE_REPLAY:
		# Confirm (Space, Enter) and the pulse key both skip.
		pulse_button.text = I18n.t("Skip")
		Keycap.set_button_key(pulse_button, "" if _skip_bare else KeyBindings.display_label(KEY_SPACE), PULSE_CAP)
		pulse_button.accessibility_name = I18n.t("Skip the cascade animation")
		var skip_text: String = I18n.t("Finishes the replay of this turn at once.")
		pulse_button.accessibility_description = skip_text + shortcut_text(KeyBindings.ACCEPT)
		tooltips[pulse_button] = skip_text + shortcut_tokens(KeyBindings.ACCEPT)
		bare[pulse_button] = skip_text
	else:
		pulse_button.text = I18n.t("Pulse")
		Keycap.set_button_key(pulse_button, KeyBindings.label(KeyBindings.PULSE), PULSE_CAP)
		pulse_button.accessibility_name = I18n.t("Start pulse")
		var pulse_text: String = I18n.t("Emits the wave and runs the cascade for this turn.")
		pulse_button.accessibility_description = pulse_text + shortcut_text(KeyBindings.PULSE)
		tooltips[pulse_button] = pulse_text + shortcut_tokens(KeyBindings.PULSE)
		bare[pulse_button] = pulse_text
	rotate_button.text = I18n.t("Rotate")
	Keycap.set_button_key(rotate_button, KeyBindings.label(KeyBindings.ROTATE), RAIL_CAP)
	var rotate_text: String = I18n.t("Turns the selected operator clockwise.")
	rotate_button.accessibility_description = rotate_text + shortcut_text(KeyBindings.ROTATE)
	tooltips[rotate_button] = rotate_text + shortcut_tokens(KeyBindings.ROTATE)
	bare[rotate_button] = rotate_text
	remove_button.text = I18n.t("Remove")
	Keycap.set_button_key(remove_button, KeyBindings.label(KeyBindings.REMOVE), RAIL_CAP)
	var remove_text: String = I18n.t("Returns the selected operator to the tray.")
	remove_button.accessibility_description = remove_text + shortcut_text(KeyBindings.REMOVE)
	tooltips[remove_button] = remove_text + shortcut_tokens(KeyBindings.REMOVE)
	bare[remove_button] = remove_text
	hint_button.text = I18n.t("Hint")
	Keycap.set_button_key(hint_button, KeyBindings.label(KeyBindings.HINT), RAIL_CAP)
	# The hint is drawn on the board (spec 15.17); the level's own hint text
	# only reaches the screen reader, through set_hint_note().
	var hint_note: String = "" if _hint_note.is_empty() else " %s" % _hint_note
	var hint_text: String = I18n.t("Shows a hint on the board; each press shows more. Hints are free.")
	hint_button.accessibility_description = hint_text + shortcut_text(KeyBindings.HINT) + hint_note
	tooltips[hint_button] = hint_text + shortcut_tokens(KeyBindings.HINT)
	bare[hint_button] = hint_text
	var restart_text: String = I18n.t("Starts this level again.")
	restart_button.accessibility_description = restart_text + shortcut_text(KeyBindings.RESTART)
	tooltips[restart_button] = restart_text + shortcut_tokens(KeyBindings.RESTART)
	bare[restart_button] = restart_text
	var menu_text: String = I18n.t("Back to the level select screen.")
	menu_button.accessibility_description = menu_text + shortcut_text(KeyBindings.BACK)
	tooltips[menu_button] = menu_text + shortcut_tokens(KeyBindings.BACK)
	bare[menu_button] = menu_text
	var hints: bool = Keycap.hints_shown()
	for button: Button in tooltips:
		if hints:
			Keycap.set_tooltip(button, button.accessibility_description, tooltips[button])
		else:
			# Key hints hidden (a touch phone, spec 15.23): no "Shortcut:"
			# on screen; the accessible description keeps it.
			Keycap.set_tooltip(button, bare[button], "")
	operator_tray.refresh_key_hints()
	rewind_control.refresh_key_hints()
	if _panel != null and size.x > 0.0:
		# A keycap of another width can change which form of a row fits.
		_fit_pulse_row(panel_width_for(size.x, size.y))


## Shows `stamina` on the rewind buttons (the board passes the live
## RewindStamina once the HUD is built).
func bind_rewind(stamina: RewindStamina) -> void:
	rewind_control.bind(stamina)


## What the rewind buttons need to know: the 0-based wave being planned, the
## number of waves, and whether the board can rewind at all right now.
func set_rewind_state(wave_index: int, turns_total: int, planning: bool) -> void:
	rewind_control.set_state(wave_index, turns_total, planning)


## Sets the level's written hint (already expanded, may be ""). It is added to
## the Hint button's accessible description only: on screen the hint is
## drawn on the board, never written out (spec 15.17).
func set_hint_note(text: String) -> void:
	_hint_note = text.strip_edges()
	refresh_key_hints()


## "Rotate (R)", or just "Rotate" when `key` is empty. Plain text only: the
## HUD buttons show their key as a keycap instead (Keycap.set_button_key).
static func with_key(text: String, key: String) -> String:
	return text if key.is_empty() else "%s (%s)" % [text, key]


## " Shortcut: X, Delete or Backspace." for the current keys of `action`, ""
## when it has none.
static func shortcut_text(action: StringName) -> String:
	var keys: String = KeyBindings.keys_text(action)
	return "" if keys.is_empty() else " " + I18n.t("Shortcut: %s.") % keys


## shortcut_text() with a key token in place of the key names, for a
## tooltip that draws them as keycaps (Keycap.set_tooltip).
static func shortcut_tokens(action: StringName) -> String:
	return "" if KeyBindings.keys_text(action).is_empty() else " " + I18n.t("Shortcut: %s.") % ("{keys:%s}" % action)


## Enables Rotate / Remove (an operator is selected or under the cursor).
func set_edit_enabled(enabled: bool) -> void:
	var allow: bool = enabled and _mode == MODE_PLAN
	rotate_button.disabled = not allow
	remove_button.disabled = not allow


## Shows the mistakes toggle when `available` (the board marks the mistakes of
## the last attempt) with the state `shown`, and hides it otherwise.
func set_mistakes_available(available: bool, shown: bool) -> void:
	mistakes_button.visible = available
	mistakes_button.set_pressed_no_signal(shown)
	_refresh_mistakes_button()


## True while the toggle is visible and set to show the markers.
func mistakes_shown() -> bool:
	return mistakes_button.visible and mistakes_button.button_pressed


func _refresh_mistakes_button() -> void:
	var shown: bool = mistakes_button.button_pressed
	mistakes_button.text = I18n.t("Hide mistakes") if shown else I18n.t("Show mistakes")
	mistakes_button.accessibility_name = I18n.t("Mistake markers: shown") if shown else I18n.t("Mistake markers: hidden")
	mistakes_button.accessibility_description = I18n.t("Shows or hides the marks on the cells where your last attempt went wrong.")
	mistakes_button.tooltip_text = mistakes_button.accessibility_description


func _on_mistakes_toggled(shown: bool) -> void:
	_refresh_mistakes_button()
	mistakes_toggled.emit(shown)


## Shows or hides the entropy gauge (levels with "entropy": null have none).
func set_entropy_visible(shown: bool) -> void:
	entropy_gauge.visible = shown


## First control of the Tab order after the grid (the first tray button).
func first_focus() -> Control:
	return operator_tray.button_for(0)


## Last button of the Tab order (the Settings button).
func last_focus() -> Control:
	return settings_button


## First read-only info control (the score). The board links it after the
## Settings button, so Tab goes grid -> tray -> buttons -> info -> grid.
func info_first_focus() -> Control:
	return score_display


## Last read-only info control (the collector progress list).
func info_last_focus() -> Control:
	return _zones_box


## Re-reads font scale, contrast and colours for the whole HUD.
func apply_theme() -> void:
	theme = UiStyle.theme()
	ThemePalette.restyle_tree(self)
	_style_rail()
	set_process(_mode == MODE_PLAN and not UiStyle.reduced_motion() and not UiStyle.high_contrast())
	set_status(_status_label.text, _status_is_error, _status_label.accessibility_name)
	entropy_gauge.apply_theme()
	wave_preview.apply_theme()
	operator_tray.apply_theme()
	score_display.apply_theme()
	combo_goals.apply_theme()
	wave_indicator.apply_theme()
	pulse_timer.apply_theme()
	rewind_control.apply_theme()
	# The tight boxes hold the old colours; _apply_compact() makes them again.
	_buttons_tight = false
	_size_zone_rows()
	_apply_compact(_compact, true)
	for child: Node in _zones_box.get_children():
		if child is Control:
			(child as Control).queue_redraw()
	_layout_panel()


# ----------------------------------------------------------------------------
# Building
# ----------------------------------------------------------------------------

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.draw.connect(_draw_rail)
	add_child(_panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override(&"separation", SEPARATION)
	# The board is always left to right (game_board.gd); inside the rail,
	# rows and text follow the language (Hebrew mirrors them, spec 15.22).
	column.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	_panel.add_child(column)
	_column = column

	# Info block (scrolls only when a large font scale or a short window makes
	# it too tall).
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "InfoScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Tab to an info control scrolls it into view (large font scales).
	scroll.follow_focus = true
	column.add_child(scroll)
	var info: VBoxContainer = VBoxContainer.new()
	info.name = "Info"
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override(&"separation", SEPARATION)
	scroll.add_child(info)
	_info = info
	_info_scroll = scroll
	scroll.resized.connect(_fit_status_lines)

	_level_label = Label.new()
	_level_label.text = I18n.t("Level")
	_level_label.theme_type_variation = UiStyle.HEADER_LARGE
	_level_label.name = "LevelLabel"
	_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_level_label.clip_text = true
	_level_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_level_label.resized.connect(_fit_level_title)
	# The title row: the level title with the score under it and, at the
	# right end, the language button (spec 15.22; it opens the seven flags in a
	# popup). The button sits beside both, so its 44 px target never makes
	# the info block taller than the title and the score already are.
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.name = "TitleRow"
	title_row.add_theme_constant_override(&"separation", ROW_GAP)
	info.add_child(title_row)
	var title_column: VBoxContainer = VBoxContainer.new()
	title_column.name = "TitleColumn"
	title_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_column.add_theme_constant_override(&"separation", SEPARATION)
	title_row.add_child(title_column)
	_title_column = title_column
	title_column.add_child(_level_label)
	language_picker = LanguagePicker.new()
	language_picker.compact = true
	language_picker.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	title_row.add_child(language_picker)

	score_display = ScoreDisplay.new()
	score_display.name = "ScoreDisplay"
	title_column.add_child(score_display)

	combo_goals = ComboGoals.new()
	combo_goals.name = "ComboGoals"
	info.add_child(combo_goals)

	entropy_gauge = EntropyGauge.new()
	entropy_gauge.name = "EntropyGauge"
	entropy_gauge.balance_hints = true  # predicted value, advice row, announcements (spec 15.13)
	info.add_child(entropy_gauge)

	# The wave block: one readout that is also the heading of the per-source
	# list right under it (spec 15.14, 5.3).
	wave_indicator = WaveIndicator.new()
	wave_indicator.name = "WaveIndicator"
	info.add_child(wave_indicator)
	wave_preview = WavePreview.new()
	wave_preview.name = "WavePreview"
	info.add_child(wave_preview)

	# Collector rows (no title: each row starts with its "C1" tag; the
	# accessible name says "Collectors: ...").
	_zones_box = VBoxContainer.new()
	_zones_box.name = "ZoneProgress"
	_zones_box.focus_mode = Control.FOCUS_ALL
	_zones_box.add_theme_constant_override(&"separation", 4)
	_zones_box.draw.connect(_draw_zone_focus)
	_zones_box.focus_entered.connect(_zones_box.queue_redraw)
	_zones_box.focus_exited.connect(_zones_box.queue_redraw)
	info.add_child(_zones_box)

	_status_label = Label.new()
	_status_label.theme_type_variation = UiStyle.LABEL_STATUS
	_status_label.name = "Status"
	_status_label.mouse_filter = Control.MOUSE_FILTER_PASS
	info.add_child(_status_label)

	# Controls (always visible). No "OPERATORS" title (style spec 4.3 item
	# 5): the tiles carry their key number and name; the tray keeps the group
	# name for screen readers.
	operator_tray = OperatorTray.new()
	operator_tray.name = "OperatorTray"
	operator_tray.accessibility_name = I18n.t("Operators")
	operator_tray.set_meta(AriaSupport.GROUP_META, true)
	operator_tray.operator_chosen.connect(_on_operator_chosen)
	# The operators keep their key order (1 to 4) in every language.
	operator_tray.layout_direction = Control.LAYOUT_DIRECTION_LTR
	column.add_child(operator_tray)

	# Flow containers: the buttons wrap instead of widening the panel when a
	# large font scale makes them too wide for one row.
	var edit_row: HFlowContainer = HFlowContainer.new()
	edit_row.name = "EditRow"
	edit_row.add_theme_constant_override(&"h_separation", ROW_GAP)
	edit_row.add_theme_constant_override(&"v_separation", SEPARATION)
	column.add_child(edit_row)
	_edit_row = edit_row
	# Key names in the labels and descriptions come from refresh_key_hints().
	rotate_button = _rail_button(I18n.t("Rotate"), I18n.t("Rotate operator"), "")
	rotate_button.name = "RotateButton"
	rotate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rotate_button.pressed.connect(_emit_pressed.bind(&"rotate_pressed"))
	edit_row.add_child(rotate_button)
	remove_button = _rail_button(I18n.t("Remove"), I18n.t("Remove operator"), "")
	remove_button.name = "RemoveButton"
	remove_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remove_button.pressed.connect(_emit_pressed.bind(&"remove_pressed"))
	edit_row.add_child(remove_button)

	# The timer and the Pulse button: stacked, or side by side (timer first)
	# in the compact layout (_apply_compact()).
	_pulse_row = BoxContainer.new()
	_pulse_row.name = "PulseRow"
	_pulse_row.vertical = true
	_pulse_row.add_theme_constant_override(&"separation", SEPARATION)
	column.add_child(_pulse_row)
	pulse_timer = PulseTimer.new()
	pulse_timer.name = "PulseTimer"
	_pulse_row.add_child(pulse_timer)

	pulse_button = Keycap.KeyButton.new()
	pulse_button.text = I18n.t("Pulse")
	pulse_button.focus_mode = Control.FOCUS_ALL
	pulse_button.accessibility_name = I18n.t("Start pulse")
	pulse_button.name = "PulseButton"
	pulse_button.theme_type_variation = UiStyle.BUTTON_PULSE
	pulse_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pulse_button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_BUTTON_PRIMARY)
	pulse_button.draw.connect(_draw_pulse_glow)
	pulse_button.pressed.connect(_emit_pressed.bind(&"pulse_pressed"))
	# The Pulse button's row: the rewind buttons sit left of it (spec 15.19),
	# or in the button row when this row is full (_place_rewind()).
	_pulse_line = HBoxContainer.new()
	_pulse_line.name = "PulseLine"
	_pulse_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pulse_line.add_theme_constant_override(&"separation", SEPARATION)
	_pulse_row.add_child(_pulse_line)
	rewind_control = RewindControl.new()
	_pulse_line.add_child(rewind_control)
	_pulse_line.add_child(pulse_button)

	var button_row: HFlowContainer = HFlowContainer.new()
	button_row.name = "ButtonRow"
	button_row.add_theme_constant_override(&"h_separation", ROW_GAP)
	button_row.add_theme_constant_override(&"v_separation", SEPARATION)
	column.add_child(button_row)
	_button_row = button_row
	hint_button = _rail_button(I18n.t("Hint"), I18n.t("Hint"), "")
	hint_button.name = "HintButton"
	hint_button.pressed.connect(_emit_pressed.bind(&"hint_pressed"))
	restart_button = _rail_button(I18n.t("Restart"), I18n.t("Restart level"), "")
	restart_button.name = "RestartButton"
	restart_button.pressed.connect(_emit_pressed.bind(&"restart_pressed"))
	menu_button = _rail_button(I18n.t("Menu"), I18n.t("Menu"), "")
	menu_button.name = "MenuButton"
	menu_button.pressed.connect(_emit_pressed.bind(&"menu_pressed"))
	settings_button = _rail_button(I18n.t("Settings"), I18n.t("Settings"), I18n.t("Opens the accessibility settings."))
	settings_button.name = "SettingsButton"
	settings_button.pressed.connect(_emit_pressed.bind(&"settings_pressed"))
	mistakes_button = _rail_button(I18n.t("Hide mistakes"), I18n.t("Mistake markers"), "")
	mistakes_button.name = "MistakesButton"
	mistakes_button.toggle_mode = true
	mistakes_button.button_pressed = true
	mistakes_button.visible = false
	mistakes_button.toggled.connect(_on_mistakes_toggled)
	_refresh_mistakes_button()
	# Settings stays last: it is the end of the Tab order (last_focus()).
	for button: Button in [hint_button, restart_button, menu_button, mistakes_button, settings_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button_row.add_child(button)


## A small rail button (BUTTON_RAIL) that can show a keycap (Keycap's
## KeyButton draws its tooltip with keycaps), at least 44 x 44.
func _rail_button(text_value: String, a11y_name: String, a11y_description: String) -> Button:
	var button: Button = Keycap.KeyButton.new()
	button.text = text_value
	button.focus_mode = Control.FOCUS_ALL
	button.accessibility_name = text_value if a11y_name.is_empty() else a11y_name
	button.accessibility_description = a11y_description
	button.tooltip_text = a11y_description
	button.theme_type_variation = UiStyle.BUTTON_RAIL
	button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_TARGET)
	return button


## The breathing halo box of the Pulse button (the rail, titles and buttons
## come from the Theme's type variations). Runs after every settings change.
func _style_rail() -> void:
	_pulse_glow = UiStyle.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, UiStyle.CUT_M, 0.0, 0.0)
	_pulse_glow.draw_center = false
	_pulse_glow.glow_width = UiStyle.GLOW_WIDTH * 1.5
	_panel.queue_redraw()


## Faint static scanlines over the rail (none in high contrast or under
## reduced motion).
func _draw_rail() -> void:
	UiStyle.draw_scanlines(_panel, Rect2(Vector2(2.0, 2.0), _panel.size - Vector2(4.0, 4.0)))


## The halo around the Pulse button while planning: it breathes with the
## music phrase (UiStyle.glow_level); still under reduced motion, none in high
## contrast or while the button is disabled.
func _draw_pulse_glow() -> void:
	if _pulse_glow == null or pulse_button.disabled or _mode != MODE_PLAN:
		return
	var halo: Color = UiStyle.glow_color(UiStyle.color(&"action.pulse"), _glow_clock)
	if halo.a <= 0.0:
		return
	_pulse_glow.glow_color = halo
	pulse_button.draw_style_box(_pulse_glow, Rect2(Vector2.ZERO, pulse_button.size))


func _layout_panel() -> void:
	_apply_compact(UiStyle.is_compact(size))
	var width: float = panel_width_for(size.x, size.y)
	var edge: float = edge_for(size)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -width - edge
	_panel.offset_right = -edge
	_panel.offset_top = edge
	_panel.offset_bottom = -edge
	_fit_pulse_row(width)


## Compact: the timer and the Pulse button share one row, and the tray uses
## its short wide keys, when they fit in the rail at the current font scale;
## otherwise the timer goes above the button and the tray keeps its tall keys.
func _fit_pulse_row(panel_width: float) -> void:
	var inner: float = panel_width - UiStyle.COMPACT_RAIL_PAD * 2.0
	operator_tray.compact = _compact and operator_tray.compact_width() <= inner
	var button: float = _pulse_button_widest()
	if not _compact:
		_pulse_row.vertical = true
		var box: StyleBox = _panel.get_theme_stylebox(&"panel")
		_place_rewind(panel_width - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT), button)
		return
	_pulse_row.vertical = pulse_timer.compact_width() + float(UiStyle.COMPACT_GAP) + maxf(button, UiStyle.SIZE_TARGET * 2.0) > inner
	_place_rewind(inner, button)


## Puts the rewind buttons where they cost no height (see REWIND in the
## header): left of the Pulse button, or, while the compact timer shares that
## row, in the button row before Settings. `inner` is the rail's inner width,
## `pulse_width` the Pulse button's widest minimum width. Also picks the
## replay label's form (REPLAY LABEL in the header): "Skip" with the Space
## keycap when it fits the Pulse button's room, else "Skip" alone; and when
## even that does not fit beside the rewind buttons, they move to the button
## row while the replay runs.
func _place_rewind(inner: float, pulse_width: float) -> void:
	# Compact: the button row also when even the narrow form does not fit
	# beside the Pulse button's planning label (a long translated "Pulse" and
	# its keycap at a large font scale, spec 15.22). English always fits.
	rewind_control.wide = false
	var line_gap: float = float(_pulse_line.get_theme_constant(&"separation"))
	var narrow: float = rewind_control.get_combined_minimum_size().x
	var beside: bool = narrow + line_gap + _pulse_planning_width <= inner + 0.5
	var in_buttons: bool = _compact and (not _pulse_row.vertical or not beside)
	# The replay label: the room the Pulse button has in its row.
	var room: float = inner if in_buttons else inner - narrow - line_gap
	if not in_buttons and _compact and _mode == MODE_REPLAY and _skip_bare_width > room + 0.5:
		in_buttons = true
		room = inner
	var bare: bool = _skip_full_width > room + 0.5
	if bare != _skip_bare:
		_skip_bare = bare
		if _mode == MODE_REPLAY:
			Keycap.set_button_key(pulse_button, "" if bare else KeyBindings.display_label(KEY_SPACE), PULSE_CAP)
	pulse_width = maxf(_pulse_planning_width, _skip_bare_width if bare else _skip_full_width)
	var home: Container = _button_row if in_buttons else _pulse_line
	if rewind_control.get_parent() != home:
		# Leaving the tree drops the focus: give it back after the move.
		var focused: Control = null
		for button: Button in [rewind_control.rewind_button, rewind_control.first_button]:
			if button.has_focus():
				focused = button
		rewind_control.cancel_press()
		rewind_control.reparent(home, false)
		if focused != null and focused.is_visible_in_tree():
			focused.grab_focus.call_deferred()
	if in_buttons:
		if rewind_control.get_index() != settings_button.get_index() - 1:
			_button_row.move_child(rewind_control, settings_button.get_index())
			# Settings stays last: it is the end of the Tab order.
			_button_row.move_child(settings_button, _button_row.get_child_count() - 1)
	elif rewind_control.get_index() != 0:
		_pulse_line.move_child(rewind_control, 0)
	var gap: float = float(_pulse_line.get_theme_constant(&"separation"))
	# The wide form (word, keycap) when it fits beside the Pulse button and is
	# no taller than it, so the row keeps its height.
	rewind_control.wide = (not in_buttons and rewind_control.wide_width() + gap + pulse_width <= inner + 0.5
		and rewind_control.wide_size().y <= pulse_button.get_combined_minimum_size().y + 0.5)
	rewind_control.size_flags_horizontal = Control.SIZE_FILL
	_tighten_button_row(in_buttons)


## The button row's text buttons with TIGHT_PAD side padding and 4 px gaps
## (`tight`), so the rewind buttons fit beside them in one row; or their
## normal BUTTON_RAIL look.
func _tighten_button_row(tight: bool) -> void:
	if tight == _buttons_tight:
		return
	_buttons_tight = tight
	_button_row.add_theme_constant_override(&"h_separation", UiStyle.COMPACT_GAP if tight else ROW_GAP)
	for button: Button in [hint_button, restart_button, menu_button, settings_button]:
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			if not tight:
				button.remove_theme_stylebox_override(state)
				continue
			var box: ChamferStyleBox = UiStyle.button_box(&"button", state)
			box.content_margin_top = 6.0
			box.content_margin_bottom = 6.0
			box.content_margin_left = TIGHT_PAD
			box.content_margin_right = TIGHT_PAD
			button.add_theme_stylebox_override(state, box)


## The Pulse button's minimum width with its widest label ("Skip" and the
## Space keycap during the replay), so the Pulse row does not change shape
## between planning and replay.
func _pulse_button_widest() -> float:
	var widest: float = pulse_button.get_combined_minimum_size().x
	var saved_text: String = pulse_button.text
	var saved_key: String = Keycap.key_of(pulse_button)
	var forms: Array[Array] = [
		[I18n.t("Pulse"), KeyBindings.label(KeyBindings.PULSE)],
		[I18n.t("Skip"), KeyBindings.display_label(KEY_SPACE)],
		[I18n.t("Skip"), ""],
	]
	for index: int in forms.size():
		pulse_button.text = forms[index][0]
		Keycap.set_button_key(pulse_button, forms[index][1], PULSE_CAP)
		var width: float = pulse_button.get_combined_minimum_size().x
		widest = maxf(widest, width)
		match index:
			0: _pulse_planning_width = width
			1: _skip_full_width = width
			2: _skip_bare_width = width
	pulse_button.text = saved_text
	Keycap.set_button_key(pulse_button, saved_key, PULSE_CAP)
	return widest


## Switches between the normal and the compact layout (see the header).
## `force` re-applies the sizes after a settings change.
func _apply_compact(compact: bool, force: bool = false) -> void:
	if compact == _compact and not force:
		return
	_compact = compact
	var gap: int = UiStyle.COMPACT_GAP if compact else SEPARATION
	_panel.theme_type_variation = UiStyle.PANEL_RAIL_COMPACT if compact else UiStyle.PANEL_RAIL
	for box: BoxContainer in [_column, _info, _title_column, _pulse_row, _pulse_line]:
		box.add_theme_constant_override(&"separation", gap)
	for flow: HFlowContainer in [_edit_row, _button_row]:
		flow.add_theme_constant_override(&"v_separation", gap)
	# The mistakes toggle: in the button row, or (compact) after Remove in the
	# edit row, so the button row never wraps onto a second row.
	var mistakes_home: HFlowContainer = _edit_row if compact else _button_row
	if mistakes_button.get_parent() != mistakes_home:
		# Leaving the tree drops the focus: give it back after the move.
		var had_focus: bool = mistakes_button.has_focus()
		mistakes_button.reparent(mistakes_home, false)
		if not compact:
			_button_row.move_child(mistakes_button, settings_button.get_index())
		if had_focus and mistakes_button.is_visible_in_tree():
			mistakes_button.grab_focus.call_deferred()
	_level_label.theme_type_variation = UiStyle.HEADER_SMALL if compact else UiStyle.HEADER_LARGE
	_fit_level_title()
	score_display.compact = compact
	combo_goals.compact = compact
	entropy_gauge.compact = compact
	wave_preview.compact = compact
	_fit_pulse_row(panel_width_for(size.x, size.y))
	pulse_timer.compact = compact
	pulse_timer.size_flags_horizontal = Control.SIZE_FILL if compact else Control.SIZE_EXPAND_FILL
	pulse_timer.size_flags_vertical = Control.SIZE_SHRINK_CENTER if compact else Control.SIZE_FILL
	pulse_button.theme_type_variation = UiStyle.BUTTON_PULSE_COMPACT if compact else UiStyle.BUTTON_PULSE
	pulse_button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.COMPACT_BUTTON_PRIMARY if compact else UiStyle.SIZE_BUTTON_PRIMARY)
	# The status line: two lines tall, or (compact) one line that grows to a
	# second only when the text needs it, cut with "..." after that (the full
	# text is the tooltip and the accessible name).
	var line: float = UiStyle.font_for(&"caption").get_height(UiStyle.type_px(&"caption"))
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if compact:
		_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_status_label.custom_minimum_size = Vector2(0.0, ceilf(line))
	else:
		_status_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_status_label.custom_minimum_size = Vector2(0.0, ceilf(line * 2.0 + 2.0))
	_fit_status_lines()


## Compact: the status line may take a second line when its text needs one
## and the info block still fits without scrolling; otherwise one line, cut
## with "...". Normal layout: no limit.
func _fit_status_lines() -> void:
	if _status_label == null:
		return
	if not _compact:
		_status_label.max_lines_visible = -1
		return
	_status_label.max_lines_visible = 2
	if _info == null or _info_scroll == null or _info_scroll.size.y <= 0.0:
		return
	if _info.get_combined_minimum_size().y > _info_scroll.size.y + 0.5:
		_status_label.max_lines_visible = 1


func _emit_pressed(signal_name: StringName) -> void:
	emit_signal(signal_name)


func _on_operator_chosen(op_type: int) -> void:
	operator_chosen.emit(op_type)


# ----------------------------------------------------------------------------
# Collector progress rows
# ----------------------------------------------------------------------------

func _size_zone_rows() -> void:
	var height: float = maxf(24.0, float(ThemePalette.font_size(14)) * 1.7)
	for child: Node in _zones_box.get_children():
		if child is Control:
			(child as Control).custom_minimum_size = Vector2(0.0, height)


func _zone_accepts(zone: Dictionary) -> Array[int]:
	var accepts: Array[int] = []
	var raw: Array = zone.get("accepts", [])
	for value: Variant in raw:
		if value is int:
			accepts.append(value)
	return accepts


func _zone_text(zone: Dictionary) -> String:
	var index: int = zone.get("zone_index", 0)
	var delivered: int = zone.get("delivered", 0)
	var required: int = zone.get("required", 0)
	var accepts: Array[int] = _zone_accepts(zone)
	var names: PackedStringArray = PackedStringArray()
	for type: int in accepts:
		names.append(GameTypes.particle_type_name(type))
	var accepts_text: String = I18n.t("any type")
	if not names.is_empty() and names.size() < GameTypes.PARTICLE_TYPE_COUNT:
		accepts_text = I18n.join_list(names)
	return I18n.t("%s %d for %s, %d of %d delivered") % [Names.OBSERVER, index + 1, accepts_text, delivered, required]


## Segments of a collector's LED meter for `required` (one per particle up
## to METER_MAX_SEGMENTS, at least 1) and how many of them are lit.
static func meter_segments(delivered: int, required: int) -> Vector2i:
	var count: int = clampi(required, 1, METER_MAX_SEGMENTS)
	var fraction: float = clampf(float(delivered) / float(maxi(1, required)), 0.0, 1.0)
	var lit: int = floori(fraction * float(count) + 0.0001)
	if delivered > 0 and lit == 0:
		lit = 1
	return Vector2i(count, lit)


func _draw_zone_row(row: Control, index: int) -> void:
	if index < 0 or index >= _zones.size():
		return
	var zone: Dictionary = _zones[index]
	var delivered: int = zone.get("delivered", 0)
	var required: int = zone.get("required", 0)
	var met: bool = zone.get("met", false)
	var accepts: Array[int] = _zone_accepts(zone)
	var any_type: bool = accepts.is_empty() or accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT
	var area: Vector2 = row.size
	var font_size: int = ThemePalette.font_size(14)
	var face: Font = UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)
	var baseline: float = area.y * 0.5 + (face.get_ascent(font_size) - face.get_descent(font_size)) * 0.5
	var x: float = 0.0
	# Right to left (Hebrew) the row is mirrored (_row_x()).
	var rtl: bool = row.is_layout_rtl()
	# Observer number ("O1"), then the accepted types as shapes.
	var tag: String = Names.observer_tag(index)
	var tag_width: float = face.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	row.draw_string(face, Vector2(_row_x(rtl, area.x, x, tag_width), baseline), tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, ThemePalette.text_dim())
	x += tag_width + 8.0
	var icon_radius: float = area.y * 0.3
	if any_type:
		var any_text: String = I18n.t("any")
		var any_width: float = face.get_string_size(any_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		row.draw_string(face, Vector2(_row_x(rtl, area.x, x, any_width), baseline), any_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, ThemePalette.text())
		x += any_width + 8.0
	else:
		for type: int in accepts:
			Particle.draw_icon(row, Vector2(_row_x(rtl, area.x, x, icon_radius * 2.0) + icon_radius, area.y * 0.5), icon_radius, type)
			x += icon_radius * 2.0 + 6.0
		x += 2.0
	# Count at the far end (mono), the LED meter in between.
	var progress: String = "%d/%d" % [delivered, required]
	var progress_width: float = face.get_string_size(progress, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var color: Color = ThemePalette.good() if met else ThemePalette.text()
	row.draw_string(face, Vector2(_row_x(rtl, area.x, area.x - progress_width, progress_width), baseline), progress, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
	var meter_width: float = area.x - progress_width - 10.0 - x
	var meter: Rect2 = Rect2(_row_x(rtl, area.x, x, meter_width), area.y * 0.5 - 5.0, meter_width, 10.0)
	if meter.size.x > 8.0:
		_draw_meter(row, meter, delivered, required, met, rtl)


## Where something `w` wide whose left edge is `left` in a left-to-right row
## `row_width` wide is drawn: there, or mirrored right to left.
static func _row_x(rtl: bool, row_width: float, left: float, w: float) -> float:
	return row_width - left - w if rtl else left


## An LED segment meter in `rect`: a dark socket strip with one segment per
## particle (at most METER_MAX_SEGMENTS); lit segments use the signal colour
## (status.good once the collector is satisfied). Unlit segments keep a rim,
## so the count of lit ones reads without colour. `from_right` (right to
## left) lights the segments from the right end.
func _draw_meter(row: Control, rect: Rect2, delivered: int, required: int, met: bool, from_right: bool = false) -> void:
	var segments: Vector2i = meter_segments(delivered, required)
	UiStyle.panel_box(&"inset").draw(row.get_canvas_item(), rect)
	var gap: float = 2.0
	var inner: Rect2 = rect.grow(-2.0)
	var width: float = (inner.size.x - gap * float(segments.x - 1)) / float(segments.x)
	if width < 1.5:
		# Too narrow for segments: one bar.
		var fraction: float = clampf(float(delivered) / float(maxi(1, required)), 0.0, 1.0)
		var lit_width: float = inner.size.x * fraction
		var start: float = inner.end.x - lit_width if from_right else inner.position.x
		row.draw_rect(Rect2(start, inner.position.y, lit_width, inner.size.y), UiStyle.color(&"status.good" if met else &"signal"), true)
		return
	var lit_color: Color = UiStyle.color(&"status.good" if met else &"signal")
	var off_color: Color = UiStyle.color(&"signal.off")
	for k: int in segments.x:
		var offset: float = float(k) * (width + gap)
		var cell_x: float = inner.end.x - offset - width if from_right else inner.position.x + offset
		var cell: Rect2 = Rect2(cell_x, inner.position.y, width, inner.size.y)
		row.draw_rect(cell, lit_color if k < segments.y else off_color, true)


func _draw_zone_focus() -> void:
	if _zones_box.has_focus():
		UiStyle.focus_box(UiStyle.CUT_S).draw(_zones_box.get_canvas_item(), Rect2(Vector2.ZERO, _zones_box.size))
