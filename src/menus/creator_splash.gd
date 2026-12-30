extends Control
## Creator splash: a short personal note from the game's creator, shown once
## when the game starts, before the title screen (Main decides when; see
## "The splash" in the header of src/main/main.gd). It recommends playing
## with headphones, somewhere quiet, under a blanket, next to a
## black-and-white drawing of exactly that (src/ui/blanket_illustration.gd).
## It also carries the content note that the game gently touches on grief
## and guilt (spec 15.27 A.11).
##
## CONTINUING
##   One press continues (to level 1 on a save with no star, to the level
##   the first stretch lead names while a returning tester's save has one
##   (SaveManager.first_stretch_lead(), first world design Part L), else to
##   the title; route_level(), route_target()): the Continue button (click, tap,
##   or Confirm on it; it has the focus from the start), Confirm (ui_accept)
##   anywhere, Escape (ui_cancel), or a system / browser back request
##   (handle_back()). Nothing advances on a timer: a screen-reader user gets
##   all the time they need. The button shows the Confirm key as a keycap and
##   follows rebinding.
##   ONE ROUTE. The save is read once, when the button's words are written
##   (_refresh_key(): as the screen is built, and again on a setting, key
##   hint or binding change), and that route is kept: next_level(),
##   next_screen() and continue_on() give it, so the press always goes where
##   the words on the button say, also when the save has changed since.
##
## GENTLE (the game promises a gentle experience)
##   The screen plays no sound when it opens and nothing flashes. While it is
##   open it holds the music back (AudioManager.set_music_hold(true) in
##   _ready()), so the music does not fade in behind the note; the hold is
##   released in continue_on() and again in _exit_tree(), so no way of
##   leaving the screen keeps it. The only motions are the note's arrival
##   (see ARRIVAL; none under reduced motion) and the slow breath of the
##   drawing's screen glow, which is off under reduced motion and in high
##   contrast (BlanketIllustration).
##
## ACCESSIBILITY
##   The focus starts on Continue (set silently, no focus tick). The whole
##   note is announced through GameEvents.announce (spoken_text()): the
##   signature, the heading, the four lines (the last is the content note on
##   grief and guilt, spec 15.27 A.11: it comes before any story; its English
##   wording is fixed by spec A.11 and it is translated in the catalogs like
##   every other splash line), the drawing's description
##   (BlanketIllustration.DESCRIPTION) and how to continue. The drawing
##   carries the same description itself (accessibility_name "Drawing"). The
##   button's accessibility_description says where Continue leads
##   (continue_hint() of the kept route, ONE ROUTE above: "Starts level 1,
##   First Pulse.", the lead's level, or "Opens the title screen.") and names
##   its key as text; its tooltip is the same sentence without the key.
##
## LOOK AND FIT (Dark Stage: no box, light on a near-black stage)
##   The note has no panel and no border. The screen paints its own ground,
##   the board's and the title's: "Ground", an EntropyBackdrop
##   (src/ui/entropy_backdrop.gd; configure(null) and no floor: the stage
##   alone, never fed a pill, so no wash and no reflection; its colour and
##   its flat high-contrast ground are the token board.bg), and over it
##   "FilmLayer" (src/ui/look/film_layer.gd, the title's film: the vignette
##   and the fixed grain). Both follow LookLevel by themselves: the stage's
##   grain steps at Full only and stands still at Light and under reduced
##   motion, and in high contrast the ground is flat and the film is gone
##   (eased, never cut). At Full the stepping grain is a Full look, so
##   GraphicsGuard watches this screen too. The drawing and the text sit
##   straight on the ground, above the film; the drawing's own ground token
##   is the same (BlanketIllustration.ROLE_TOKENS). Colours and fonts come from UiStyle
##   (the Theme's type variations, and the tokens stage.muted and stage.ink
##   set on two labels by _refresh_colors()), so contrast, colour-blind mode
##   and font scale follow live.
##
##   The text column, top to bottom (node names in brackets):
##     the signature, a small muted eyebrow line   [Signature]  stage.muted
##     the heading                                 [Heading]
##       gap
##     the three lines of the note                 [Line_0..2]
##       larger gap
##     the content note, in the quieter stage text [Line_3]     stage.ink
##       larger gap
##     Continue                                    [ContinueButton]
##   Signature and Heading are in "Head", Line_0..2 in "Body", both in
##   "Message"; the gaps are gaps(tight).
##
##   Continue is the Dark Stage filled pill, the look of the HUD's Pulse
##   button (UiStyle.BUTTON_PULSE, BUTTON_PULSE_COMPACT in a compact window:
##   stage.fill with the ink on.stage; its focus is the focus.ring ring with
##   focus.gap). It is at least 44 px tall everywhere.
##
##   BALANCED WRAPPING. A wrapped label is never left at the column's width
##   when a narrower one keeps the same number of lines: each label gets
##   BalancedText.balanced_width() (src/ui/balanced_text.gd: the smallest
##   width with the line count it has at the column width; smallest_width()
##   is the pure search), so no line ends in one orphaned word where the
##   text could be shared out evenly. The label
##   is then centred in the column (stacked) or sits at its start (beside
##   the drawing; the right in Hebrew). A label that would not shape as
##   measured keeps the column width.
##
##   _fit() tries the arrangements of _candidates() in order and keeps the
##   first that fits the window (fit_index, fit_stacked, fit_side,
##   fit_tight): first with the roomy gaps and then with the tight ones, for
##   each heading step ("title", then "heading": calm gaps matter more than
##   a large heading), the drawing beside the text at ILLUSTRATION_SIDES
##   from the largest down, and the drawing stacked above the text at
##   STACKED_SIDES (stacked first on a window that is taller than wide). The text column is as wide as TEXT_WIDTH x font scale or as
##   the window allows. The note keeps edge_px() free to every window edge
##   (16 px or more). With these the note fits 1280x720 and 960x540
##   (compact, UiStyle.is_compact()) at every font scale from 0.8 to 2.0
##   without scrolling, and no text goes below UiStyle.MIN_TEXT_PX.
##
##   UPRIGHT (spec 15.25, UiStyle.portrait_form()). Continue is always on
##   screen: it sits in "Footer", a strip at the bottom of the window, and
##   the drawing and the text are in the ScrollContainer "Scroll" above it
##   (no sideways scroll, starting at the top, not following the focus).
##   The note fits 390x664, 360x560, 430x740 and 768x1024 at font scale 1.0
##   and below. When no arrangement fits the height (a phone at a large font
##   scale, where spec 15.25 allows a page scroll) the smallest stacked
##   drawing and the smaller heading are used with the roomy gaps, and only
##   the note scrolls, above Continue. Upright Continue's word is at the
##   "label" type step, so it and its keycap fit a phone's width. Continue, the
##   only focus stop, scrolls it with the keys (_on_continue_input()): Up /
##   Down a line, Page Up / Page Down a page, Home / End to the ends. When
##   Continue with its keycap is wider than the window allows, the keycap
##   moves above the word (_place_key_icon()). After a layout flip Main
##   reopens the screen and calls focus_default() (Continue).
##
##   SIDEWAYS (spec 15.35, amended 2026-12-03: the phone held sideways,
##   UiStyle.form() == FORM_SIDEWAYS, laid out at its own size, about
##   568-870 x 280-390). The UPRIGHT build: Continue in "Footer", the note in
##   "Scroll" above it; the window is wider than tall, so the drawing stands
##   beside the text where it fits (ILLUSTRATION_SIDES) and the note scrolls
##   when even the smallest arrangement is taller than the window: then,
##   unlike upright, the smallest drawing stays BESIDE the note (with the
##   smaller heading and the tight gaps), never stacked above it, so the
##   note's heading and its first whole line show on entry (ONE FULL ROW,
##   owner 2026-12-04; a stacked drawing left only the eyebrow in view).
##   When even then they do not (568x270 at font scale 2.0), the drawing
##   is left out and the note takes the whole width (_first_line_bottom()).
##
## ARRIVAL
##   The drawing and the text ease in from transparent over ARRIVAL_SEC
##   (0.6 s, never under UiStyle.LIGHT_EASE_MIN; arrival_alpha()). Continue
##   does not: it is there, focused, from the first frame, and one press
##   continues at any moment. Under reduced motion there is no arrival: the
##   note is whole at once. _process() calls step(delta) and stops when the
##   arrival has ended, so afterwards the screen does not process; a test
##   drives it with set_process(false) + step(). No tween, no timer.

const Shell := preload("res://src/main/main.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const BlanketIllustration := preload("res://src/ui/blanket_illustration.gd")
const BalancedText := preload("res://src/ui/balanced_text.gd")
const I18n := preload("res://src/systems/i18n.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")
const FilmLayer := preload("res://src/ui/look/film_layer.gd")


const HEADING: String = "Best with headphones"
## One keyboard scroll step (a line of body text at font scale 1.0).
const BODY_LINE_PX: int = 24
const LINES: PackedStringArray = [
	"This game is made of sound as much as light.",
	"Find a quiet spot. A blanket helps.",
	"Take your time. You can rest whenever you like.",
	"This game gently touches on grief and guilt.",
]
## The index in LINES of the content note (spec 15.27 A.11), set apart.
const CONTENT_NOTE: int = 3
const SIGNATURE: String = "A note from the game's creator"
const CONTINUE: String = "Continue"

## The ground the note sits on, the eyebrow's colour and the content note's.
const GROUND_TOKEN: StringName = &"board.bg"
const SIGNATURE_TOKEN: StringName = &"stage.muted"
const NOTE_TOKEN: StringName = &"stage.ink"

## Width of the text column at font scale 1.0.
const TEXT_WIDTH: float = 440.0
## The narrowest text column an arrangement may leave.
const TEXT_WIDTH_MIN: float = 220.0
const BUTTON_WIDTH: float = 200.0
## Upright, a window at least this tall gets the taller Continue.
const FOOTER_TALL_VIEW: float = 640.0
## Sizes of the (square) drawing, in the order tried: beside the text, and
## stacked above it.
const ILLUSTRATION_SIDES: Array[float] = [280.0, 240.0, 200.0, 168.0, 136.0, 112.0, 96.0]
const STACKED_SIDES: Array[float] = [280.0, 240.0, 200.0, 160.0, 128.0, 96.0]
## Heading type steps, in the order tried.
const HEADING_STEPS: Array[StringName] = [&"title", &"heading"]
## The least room between the note and a window edge, and the most.
const EDGE_MIN: int = 16
const EDGE_MAX: int = 32
## Seconds of the note's arrival (see ARRIVAL).
const ARRIVAL_SEC: float = 0.6

var _ground: EntropyBackdrop = null
## The note's room in the last _apply() (SIDEWAYS: the first line's check).
var _last_room: Vector2 = Vector2.ZERO
var _film: FilmLayer = null
var _scroll: ScrollContainer = null
var _footer: MarginContainer = null
var _frame: MarginContainer = null
var _layout: BoxContainer = null
var _illustration: BlanketIllustration = null
var _text_column: VBoxContainer = null
var _message: VBoxContainer = null
var _head: VBoxContainer = null
var _body: VBoxContainer = null
var _heading: Label = null
var _lines: Array[Label] = []
var _signature: Label = null
var _continue_button: Button = null
var _leaving: bool = false
## The level Continue opens (0: the title), read from the save when the
## button's words were last written (_refresh_key()); -1 before that.
var _route: int = -1
## Seconds of the arrival played so far (ARRIVAL_SEC and more: over).
var _arrival: float = 0.0
## True when Main reopened the screen (a layout flip, reload_params()): the
## note had arrived already, so it is whole at once.
var _arrived_on_entry: bool = false

## What _fit() chose last: the index into _candidates(), whether the drawing
## is stacked above the text, the drawing's side in px, and whether the
## tight gaps are used.
var fit_index: int = 0
var fit_stacked: bool = false
var fit_side: float = 0.0
var fit_tight: bool = false


## Main calls this before the screen enters the tree. `{"arrived": true}`
## (from reload_params(), after a layout flip): no second arrival.
func setup(params: Dictionary) -> void:
	_arrived_on_entry = bool(params.get("arrived", false))


## What Main reopens the screen with after a layout flip (spec 15.25): the
## note is whole at once, it does not go dark and arrive again.
func reload_params() -> Dictionary:
	return {"arrived": true}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	accessibility_name = I18n.t(SIGNATURE)
	_hold_music(true)
	_build()
	_refresh_colors()
	_refresh_key()
	resized.connect(_fit)
	_fit()
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.setting_changed.connect(_on_setting_changed)
		settings_node.key_bindings_changed.connect(_on_bindings_changed)
	# Key hints come back on a touch phone's first key (spec 15.23): the cap
	# returns to Continue, so the button is fitted again.
	var hints: KeyHints = KeyHints.shared()
	if not hints.changed.is_connected(_on_key_hints_changed):
		hints.changed.connect(_on_key_hints_changed)
	Shell.focus_silently(_continue_button)
	Shell.announce(spoken_text())
	_arrival = ARRIVAL_SEC if (_arrived_on_entry or UiStyle.reduced_motion()) else 0.0
	_show_arrival()


func _exit_tree() -> void:
	var hints: KeyHints = KeyHints.shared()
	if hints.changed.is_connected(_on_key_hints_changed):
		hints.changed.disconnect(_on_key_hints_changed)
	# A layout flip reopens the splash: the new one is in the tree and holds
	# the music before this one leaves, so this one must not release it.
	var main: Node = get_parent()
	if main != null and main.get(&"current_screen_id") == Shell.SCREEN_SPLASH and main.get(&"current_screen") != self:
		return
	_hold_music(false)


func _process(delta: float) -> void:
	step(delta)


## Moves the note's arrival on by `delta` seconds (see ARRIVAL). Once it has
## ended the screen stops processing.
func step(delta: float) -> void:
	if UiStyle.reduced_motion():
		_arrival = ARRIVAL_SEC
	else:
		_arrival = minf(_arrival + maxf(0.0, delta), ARRIVAL_SEC)
	_show_arrival()


## True while the note is still easing in.
func is_arriving() -> bool:
	return _arrival < ARRIVAL_SEC


## The alpha of the drawing and the text right now: 0 to 1.
func arrival_alpha() -> float:
	return arrival_alpha_at(_arrival)


## The note's alpha `seconds` into its arrival: a smooth step from 0 to 1
## over ARRIVAL_SEC. Pure.
static func arrival_alpha_at(seconds: float) -> float:
	return smoothstep(0.0, 1.0, clampf(seconds / ARRIVAL_SEC, 0.0, 1.0))


func _show_arrival() -> void:
	var alpha: float = arrival_alpha()
	for part: Control in _arriving_parts():
		part.modulate.a = alpha
	# Only ever off: a test that stopped processing and drives step() keeps it
	# stopped (a node with _process() processes by itself from the start).
	if not is_arriving():
		set_process(false)


## What eases in: the drawing and the text, never Continue.
func _arriving_parts() -> Array[Control]:
	var parts: Array[Control] = []
	for part: Control in [_illustration, _message, _content_note()]:
		if part != null:
			parts.append(part)
	return parts


func _content_note() -> Label:
	return _lines[CONTENT_NOTE] if _lines.size() > CONTENT_NOTE else null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		continue_on()


## Main's "back" (Android back, browser back): the same as Continue.
func handle_back() -> bool:
	continue_on()
	return true


## The default focus (Main, after a layout flip, spec 15.25): Continue.
func focus_default() -> void:
	if _continue_button != null:
		Shell.focus_silently(_continue_button)


## Up / Down, Page Up / Page Down and Home / End on Continue scroll an
## upright note that scrolls (see LOOK AND FIT); otherwise they do nothing
## here.
func _on_continue_input(event: InputEvent) -> void:
	if _scroll == null or not event.is_pressed():
		return
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	var end: int = int(maxf(bar.max_value - bar.page, 0.0))
	if end <= 0:
		return
	var at: int = _scroll.scroll_vertical
	var line: int = maxi(UiStyle.text_px(BODY_LINE_PX), 1)
	var page: int = maxi(int(_scroll.size.y) - line, line)
	var to: int = at
	if event.is_action(&"ui_down", true):
		to = at + line
	elif event.is_action(&"ui_up", true):
		to = at - line
	elif event.is_action(&"ui_page_down", true):
		to = at + page
	elif event.is_action(&"ui_page_up", true):
		to = at - page
	elif event.is_action(&"ui_end", true):
		to = end
	elif event.is_action(&"ui_home", true):
		to = 0
	else:
		return
	_scroll.scroll_vertical = clampi(to, 0, end)
	_continue_button.accept_event()


## The level Continue opens, or 0 for the title (spec 15.37, first run): the
## first stretch lead's level when `lead` (SaveManager.first_stretch_lead(),
## a level with a file, or 0) is above 0, level 1 when the save has no star
## and level 1 has a file, else 0. The route, the navigation and what the
## button says about itself are all read from this one number.
static func route_level(total_stars: int, has_level_one: bool, lead: int = 0) -> int:
	if lead > 0:
		return lead
	if total_stars == 0 and has_level_one:
		return 1
	return 0


## Where Continue leads: the board when route_level() names a level, else
## the title.
static func route_target(total_stars: int, has_level_one: bool, lead: int = 0) -> StringName:
	return Shell.SCREEN_GAME if route_level(total_stars, has_level_one, lead) > 0 else Shell.SCREEN_TITLE


## What Continue does, as its description and tooltip say it: "Starts level
## 2, Downstream." for `level` above 0 (`level_name` already translated; the
## sentence of the title's Play button), else "Opens the title screen.".
static func continue_hint(level: int, level_name: String) -> String:
	if level > 0:
		return I18n.t("Starts level %d, %s.") % [level, level_name]
	return I18n.t("Opens the title screen.")


## Leaves for the board of next_level(), or for the title (once; later calls
## do nothing): where the words on the button say. A missing save or level
## manager routes to the title.
func continue_on() -> void:
	if _leaving:
		return
	_leaving = true
	_hold_music(false)
	var level: int = next_level()
	if level > 0:
		Shell.go_to(Shell.SCREEN_GAME, {"level_number": level})
	else:
		Shell.go_to(Shell.SCREEN_TITLE, {})


## The level Continue opens, 0 for the title: the route kept when the
## button's words were last written (ONE ROUTE in the header), so it is what
## they say. Before any words were written, the save's route right now.
func next_level() -> int:
	return _route if _route >= 0 else _save_route()


## Where Continue leads (the screen of next_level()); Main warms it.
func next_screen() -> StringName:
	return Shell.SCREEN_GAME if next_level() > 0 else Shell.SCREEN_TITLE


# route_level() of the save as it is right now. Only _refresh_key() keeps
# it, with the words it writes; nothing else may read the save for the route.
func _save_route() -> int:
	var saves: Shell.SaveScript = Shell.saves()
	var levels: Shell.LevelsScript = Shell.levels()
	if saves == null or levels == null:
		return 0
	return route_level(saves.total_stars(), levels.has_level(1), _lead())


# The name of level `n` in the active language, as the title's Play button
# says it: a level file's name is level data, the fallback of a level with
# no file a template of its own.
static func _level_name(n: int) -> String:
	var levels: Shell.LevelsScript = Shell.levels()
	var meta: Dictionary = levels.get_level_meta(n) if levels != null else {}
	var level_name: String = str(meta.get("name", ""))
	if level_name.is_empty() or level_name == "Level %d" % n:
		return I18n.t("Level %d") % n
	return I18n.t_data(level_name)


# The first stretch lead's level of the save, or 0.
func _lead() -> int:
	var saves: Shell.SaveScript = Shell.saves()
	var levels: Shell.LevelsScript = Shell.levels()
	return saves.first_stretch_lead(levels.has_level) if saves != null and levels != null else 0


## Nothing moves but the drawing's slow breath, so Main may load the next
## screens meanwhile (screen_warmer.gd).
func calm_now() -> bool:
	return not is_arriving() and not _leaving


## The whole note as one run of sentences for screen readers: the note, the
## drawing's description, and how to continue with the keys of Confirm as
## they are bound right now.
static func spoken_text() -> String:
	var keys: String = KeyBindings.keys_text(KeyBindings.ACCEPT)
	var how: String = I18n.t("Activate Continue to go on.") if keys.is_empty() else I18n.t("Press %s to continue.") % keys
	var lines: PackedStringArray = PackedStringArray()
	for i: int in LINES.size():
		lines.append(I18n.t(LINES[i]))
	return I18n.t_noted("%s. %s. %s %s: %s %s (splash: signature, heading, lines, picture, its description, how to go on)") % [
		I18n.t(SIGNATURE), I18n.t(HEADING), " ".join(lines),
		I18n.t(BlanketIllustration.NAME), I18n.t(BlanketIllustration.DESCRIPTION), how]


## Holds the music back while the note is open, or lets it start (see
## GENTLE). The AudioManager is called by method name, as in Shell: the game
## must run without it.
static func _hold_music(held: bool) -> void:
	var audio: Node = Shell.autoload_node("AudioManager")
	if audio != null and audio.has_method(&"set_music_hold"):
		audio.call(&"set_music_hold", held)


## The room between the note and the edges of a window of `view`: EDGE_MIN
## (16 px) at least, more where the window allows. Upright it grows with the
## window's width; sideways it is 16 px in a compact window and 24 px
## otherwise. Pure.
static func edge_px(view: Vector2, upright: bool) -> int:
	if upright:
		return clampi(int(view.x * 0.06), EDGE_MIN, EDGE_MAX)
	return EDGE_MIN if UiStyle.is_compact(view) else UiStyle.SPACE_6


## The gaps of the note in px, roomy or `tight`: "head" between the
## signature and the heading, "line" between the lines of the note,
## "message" between the heading and the lines, "section" before the content
## note and before Continue, "beside" / "stacked" between the drawing and
## the text. Pure.
static func gaps(tight: bool) -> Dictionary:
	if tight:
		return {
			&"head": 0, &"line": UiStyle.SPACE_1, &"message": UiStyle.SPACE_2,
			&"section": UiStyle.SPACE_3, &"beside": UiStyle.SPACE_4, &"stacked": UiStyle.SPACE_3,
		}
	return {
		&"head": UiStyle.SPACE_1, &"line": UiStyle.SPACE_2, &"message": UiStyle.SPACE_4,
		&"section": UiStyle.SPACE_8, &"beside": UiStyle.SPACE_12, &"stacked": UiStyle.SPACE_6,
	}


## A Theme-styled label that wraps inside the text column.
static func _label(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func _column(node_name: String) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.name = node_name
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


func _build() -> void:
	# The board's own ground, as on the title: the stage alone (no entropy
	# patterns, no floor, never a pill), flat board.bg in high contrast.
	_ground = EntropyBackdrop.new()
	_ground.name = "Ground"
	_ground.flat_token = GROUND_TOKEN
	add_child(_ground)
	_ground.configure(null)
	_ground.set_floor(EntropyBackdrop.NO_FLOOR, 48.0, 0.0)

	_film = FilmLayer.new()
	_film.use_title_film()
	add_child(_film)

	# Sideways (the phone held sideways, spec 15.35 amended 2026-12-03)
	# takes the upright build too: the note scrolls above the Continue strip.
	var upright: bool = UiStyle.portrait_form() or UiStyle.form() == UiStyle.FORM_SIDEWAYS
	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if upright:
		# Upright the note may scroll, above Continue (see LOOK AND FIT).
		_scroll = ScrollContainer.new()
		_scroll.name = "Scroll"
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.follow_focus = false
		add_child(_scroll)
		_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_scroll.add_child(center)
	else:
		add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_frame = MarginContainer.new()
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_frame)

	_layout = BoxContainer.new()
	_layout.name = "Layout"
	_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	_frame.add_child(_layout)

	_illustration = BlanketIllustration.new()
	_illustration.name = "Illustration"
	_illustration.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_illustration.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_layout.add_child(_illustration)

	_text_column = _column("TextColumn")
	_text_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_layout.add_child(_text_column)
	_message = _column("Message")
	_text_column.add_child(_message)
	_head = _column("Head")
	_message.add_child(_head)
	_body = _column("Body")
	_message.add_child(_body)

	_signature = _label(I18n.t(SIGNATURE), UiStyle.LABEL_CAPTION)
	_signature.name = "Signature"
	_head.add_child(_signature)

	_heading = _label(I18n.t(HEADING), UiStyle.HEADER_TITLE)
	_heading.name = "Heading"
	_head.add_child(_heading)

	for i: int in LINES.size():
		var line: Label = _label(I18n.t(LINES[i]), UiStyle.LABEL_BODY)
		line.name = "Line_%d" % i
		if i == CONTENT_NOTE:
			_text_column.add_child(line)
		else:
			_body.add_child(line)
		_lines.append(line)

	# A Shell button (sounds, accessibility, 44 px target) with the look of
	# the HUD's Pulse button: the Dark Stage filled pill.
	_continue_button = Shell.make_button(I18n.t(CONTINUE), &"button", "")
	_continue_button.name = "ContinueButton"
	_continue_button.remove_meta(Shell.META_FONT)
	_continue_button.remove_meta(Shell.META_KIND)
	_continue_button.theme_type_variation = UiStyle.BUTTON_PULSE
	_continue_button.pressed.connect(continue_on)
	_continue_button.gui_input.connect(_on_continue_input)
	if upright:
		_footer = MarginContainer.new()
		_footer.name = "Footer"
		_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_footer)
		_footer.add_child(_continue_button)
	else:
		_text_column.add_child(_continue_button)


## The colours that are not the Theme's: the ground, the eyebrow and the
## content note (tokens, so they follow contrast and colour-blind mode).
func _refresh_colors() -> void:
	_ground.apply_theme()
	_signature.add_theme_color_override(&"font_color", UiStyle.color(SIGNATURE_TOKEN))
	_content_note().add_theme_color_override(&"font_color", UiStyle.color(NOTE_TOKEN))


## The Continue button's keycap, and what it says about itself: where it
## leads (continue_hint(): a level by number and name, or the title; it said
## "Opens the title screen." wherever it led) as its tooltip and, with the
## shortcut of the keys bound right now in words, its description. The save
## is read here and nowhere else: the route is kept with the words (_route),
## and the press opens it (ONE ROUTE in the header). Called when the screen
## is built, so both are right from the first frame, in every language (a
## language change reopens the screen) and with key hints hidden (the
## tooltip never names the key), and again on a setting, key hint or binding
## change, when words and route follow the save together.
func _refresh_key() -> void:
	var key: String = KeyBindings.label(KeyBindings.ACCEPT)
	Keycap.set_button_key(_continue_button, key)
	_continue_button.accessibility_name = I18n.t(CONTINUE)
	var shortcut: String = "" if key.is_empty() else " " + I18n.t("Shortcut: %s.") % key
	_route = _save_route()
	var leads: String = continue_hint(_route, _level_name(_route) if _route > 0 else "")
	_continue_button.accessibility_description = leads + shortcut
	_continue_button.tooltip_text = leads


## Every arrangement _fit() may use for a window of `view`, in the order
## tried, as [stacked: bool, side: float, heading step: StringName, tight
## gaps: bool].
static func _candidates(view: Vector2) -> Array[Array]:
	var all: Array[Array] = []
	for tight: bool in [false, true]:
		for step: StringName in HEADING_STEPS:
			var beside: Array[Array] = []
			var stacked: Array[Array] = []
			for side: float in ILLUSTRATION_SIDES:
				beside.append([false, side, step, tight])
			for side: float in STACKED_SIDES:
				stacked.append([true, side, step, tight])
			if view.y > view.x:
				all.append_array(stacked)
				all.append_array(beside)
			else:
				all.append_array(beside)
				all.append_array(stacked)
	return all


## Picks the first arrangement that fits the window (see LOOK AND FIT); the
## last one when none does.
func _fit() -> void:
	if _layout == null:
		return
	var view: Vector2 = get_viewport_rect().size if size.x < 1.0 else size
	var candidates: Array[Array] = _candidates(view)
	var chosen: int = candidates.size() - 1
	var fits: bool = false
	for i: int in candidates.size():
		if _apply(view, candidates[i]):
			chosen = i
			fits = true
			break
	var bar: float = 0.0
	if not fits and _scroll != null:
		# Upright the note scrolls: the smallest stacked drawing and the
		# smaller heading, with the roomy gaps (height is no longer short),
		# in the width the scroll bar leaves.
		for i: int in range(candidates.size() - 1, -1, -1):
			if bool(candidates[i][0]) and not bool(candidates[i][3]):
				chosen = i
				break
		if UiStyle.form() == UiStyle.FORM_SIDEWAYS:
			# Sideways the window is low: a drawing stacked above the note
			# pushes the heading below the fold. The smallest drawing stays
			# beside the note, with the smaller heading and the tight gaps,
			# so the heading and its first line show on entry.
			for i: int in range(candidates.size() - 1, -1, -1):
				if not bool(candidates[i][0]) and bool(candidates[i][3]):
					chosen = i
					break
		# The note scrolls, so its scroll bar takes width from it: without
		# this a full-width column pushes the page past the window (360x560
		# at font scale 1.5 was 5 px too wide).
		bar = _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	if not fits and _scroll != null and UiStyle.form() == UiStyle.FORM_SIDEWAYS:
		bar = _scroll.get_v_scroll_bar().get_combined_minimum_size().x
		_apply(view, candidates[chosen], bar)
		if _first_line_bottom() > _last_room.y + 0.5:
			# Still not the heading and a whole line in view: the drawing
			# gives its width to the note (it is decoration; its words are
			# in the announcement).
			candidates.append([false, 0.0, candidates[chosen][2], true])
			chosen = candidates.size() - 1
		bar = _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	if not fits:
		_apply(view, candidates[chosen], bar)
	# A note that scrolls beside the drawing (SIDEWAYS): the drawing at its
	# top, in view, not at the middle of the whole note below the fold.
	var sideways_scroll: bool = not fits and UiStyle.form() == UiStyle.FORM_SIDEWAYS
	_illustration.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if sideways_scroll else Control.SIZE_SHRINK_CENTER
	fit_index = chosen
	var picked: Array = candidates[chosen]
	fit_stacked = picked[0]
	fit_side = picked[1]
	fit_tight = picked[3]
	if not fits and _scroll != null and is_inside_tree() and not get_tree().process_frame.is_connected(_end_on_a_line):
		# Read off the page once it is laid out.
		get_tree().process_frame.connect(_end_on_a_line, CONNECT_ONE_SHOT)


## A note that scrolls ends between two lines on entry, not through one: its
## part gives up the piece of a line that Continue would cut.
func _end_on_a_line() -> void:
	if _scroll == null or _scroll.scroll_vertical > 0:
		return
	var labels: Array[Label] = [_signature, _heading]
	labels.append_array(_lines)
	var edge: float = -_scroll.offset_bottom
	var shown: float = _footer.position.y - _scroll.global_position.y + global_position.y
	for label: Label in labels:
		var height: float = float(label.get_line_height())
		var pitch: float = height + float(label.get_theme_constant(&"line_spacing"))
		for line: int in label.get_line_count():
			var top: float = label.global_position.y - _scroll.global_position.y + pitch * float(line)
			if top < shown and top + height > shown + 0.5:
				edge = -_footer.offset_top + shown - top
	_scroll.offset_bottom = -ceilf(edge)


## Lays the screen out as `candidate` for a window of `view` (`bar`: the
## width a scroll bar takes from the note). Returns true when the note then
## fits its room in both directions.
func _apply(view: Vector2, candidate: Array, bar: float = 0.0) -> bool:
	var stacked: bool = candidate[0]
	var side: float = candidate[1]
	var step: StringName = candidate[2]
	var tight: bool = candidate[3]
	var compact: bool = UiStyle.is_compact(view)
	var upright: bool = _footer != null
	var edge: int = edge_px(view, upright)
	var gap: Dictionary = gaps(tight)
	# Upright the footer strip follows: the frame's bottom margin and the
	# footer's top margin, half each, are the "section" gap before Continue.
	@warning_ignore("integer_division")
	var half_gap: int = (int(gap[&"section"]) + 1) / 2
	var bottom: int = half_gap if upright else edge
	_frame.add_theme_constant_override(&"margin_left", edge)
	_frame.add_theme_constant_override(&"margin_right", edge)
	_frame.add_theme_constant_override(&"margin_top", edge)
	_frame.add_theme_constant_override(&"margin_bottom", bottom)
	var layout_gap: int = gap[&"stacked"] if stacked else gap[&"beside"]
	_layout.vertical = stacked
	_layout.add_theme_constant_override(&"separation", layout_gap)
	_text_column.add_theme_constant_override(&"separation", int(gap[&"section"]))
	_message.add_theme_constant_override(&"separation", int(gap[&"message"]))
	_head.add_theme_constant_override(&"separation", int(gap[&"head"]))
	_body.add_theme_constant_override(&"separation", int(gap[&"line"]))
	_illustration.side = side
	# Sideways, short of room (see SIDEWAYS): no drawing at all.
	_illustration.visible = side > 0.0
	_heading.add_theme_font_size_override(&"font_size", UiStyle.type_px(step))

	# Continue: in the column, or (upright) in the footer strip.
	var tall: bool = view.y >= FOOTER_TALL_VIEW if upright else not compact
	_continue_button.theme_type_variation = UiStyle.BUTTON_PULSE if tall else UiStyle.BUTTON_PULSE_COMPACT
	var button_height: float = UiStyle.SIZE_BUTTON_PRIMARY if tall else UiStyle.COMPACT_BUTTON_PRIMARY
	var across: float = view.x - 2.0 * float(edge)
	var footer_height: float = 0.0
	if upright:
		_continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_continue_button.custom_minimum_size = Vector2(minf(BUTTON_WIDTH, across), button_height)
		# The label step, not Pulse's heading step: at a large font scale the
		# word and its keycap still fit side by side in a phone's width.
		_continue_button.add_theme_font_size_override(&"font_size", UiStyle.type_px(&"label"))
		_place_key_icon(across)
		_footer.add_theme_constant_override(&"margin_left", edge)
		_footer.add_theme_constant_override(&"margin_right", edge)
		_footer.add_theme_constant_override(&"margin_top", half_gap)
		_footer.add_theme_constant_override(&"margin_bottom", edge)
		footer_height = ceilf(_footer.get_combined_minimum_size().y)
		_footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_footer.offset_left = 0.0
		_footer.offset_right = 0.0
		_footer.offset_top = -footer_height
		_footer.offset_bottom = 0.0
		_scroll.offset_bottom = -footer_height
	else:
		_continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if stacked else Control.SIZE_SHRINK_BEGIN
		_continue_button.custom_minimum_size = Vector2(BUTTON_WIDTH, button_height)

	var room: Vector2 = Vector2(across - bar, view.y - footer_height - float(edge + bottom))
	_last_room = room
	var text_room: float = room.x if stacked or side <= 0.0 else room.x - side - float(layout_gap)
	var column: float = floorf(minf(TEXT_WIDTH * maxf(1.0, UiStyle.font_scale()), text_room))
	var wide_enough: bool = column >= TEXT_WIDTH_MIN
	column = maxf(column, minf(TEXT_WIDTH_MIN, maxf(8.0, text_room)))
	var text_width: float = 0.0
	var labels: Array[Label] = [_signature, _heading]
	labels.append_array(_lines)
	for label: Label in labels:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if stacked else HORIZONTAL_ALIGNMENT_LEFT
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if stacked else Control.SIZE_SHRINK_BEGIN
		text_width = maxf(text_width, _size_label(label, column))
	var text_height: float = _stack_height(_text_column)
	var button_width: float = 0.0 if upright else _continue_button.get_combined_minimum_size().x
	var needed: Vector2 = Vector2.ZERO
	if stacked:
		needed = Vector2(maxf(side, maxf(text_width, button_width)), side + float(layout_gap) + text_height)
	elif side <= 0.0:
		needed = Vector2(maxf(text_width, button_width), text_height)
	else:
		needed = Vector2(side + float(layout_gap) + maxf(text_width, button_width), maxf(side, text_height))
	return wide_enough and needed.x <= room.x + 0.5 and needed.y <= room.y + 0.5


## The height from the note's top to the end of its first line of text (the
## signature, the heading and Line_0's first line, with their gaps), as
## last laid out.
func _first_line_bottom() -> float:
	var head: float = _stack_height(_head)
	var first: Label = _lines[0]
	var font: Font = first.get_theme_font(&"font")
	var line: float = font.get_height(first.get_theme_font_size(&"font_size")) if font != null else first.get_combined_minimum_size().y
	var box: StyleBox = first.get_theme_stylebox(&"normal")
	return head + float(_message.get_theme_constant(&"separation")) + line + (box.get_margin(SIDE_TOP) if box != null else 0.0)


## Gives `label` its balanced width in a column of `column` px (see BALANCED
## WRAPPING) and returns that width. A wrapping label takes its height from
## its width, so the width is set now and its minimum height read after.
func _size_label(label: Label, column: float) -> float:
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")
	var box: StyleBox = label.get_theme_stylebox(&"normal")
	var pad: float = box.get_minimum_size().x if box != null else 0.0
	var inner: float = maxf(1.0, column - pad)
	var lines: int = BalancedText.line_count(label.text, font, font_size, inner)
	# One px more than measured: a label lays its text out on whole pixels.
	var width: float = minf(column, ceilf(BalancedText.balanced_width(label.text, font, font_size, inner)) + 1.0 + pad)
	_set_label_width(label, width)
	if width < column and label.get_line_count() > lines:
		# The label shapes this text another way than measured: no balancing.
		width = column
		_set_label_width(label, width)
	return width


static func _set_label_width(label: Label, width: float) -> void:
	label.custom_minimum_size = Vector2(width, 0.0)
	label.size = Vector2(width, label.size.y)
	label.update_minimum_size()


## The height `box` needs: its visible children under one another with its
## separation between them (the wrapping labels sized by _size_label()).
static func _stack_height(box: VBoxContainer) -> float:
	var height: float = 0.0
	var parts: int = 0
	for child: Node in box.get_children():
		var part: Control = child as Control
		if part == null or not part.visible:
			continue
		height += _stack_height(part as VBoxContainer) if part is VBoxContainer else part.get_combined_minimum_size().y
		parts += 1
	return height + float(maxi(0, parts - 1) * box.get_theme_constant(&"separation"))


## Upright: the Continue button's keycap sits beside its word (as Keycap
## places it) while that fits `room`, else above the word, so the button
## is never wider than a narrow window at a large font scale.
func _place_key_icon(room: float) -> void:
	_continue_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_continue_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	if _continue_button.get_combined_minimum_size().x <= room + 0.5:
		return
	_continue_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_refresh_colors()
	_refresh_key()
	if UiStyle.reduced_motion() and is_arriving():
		step(0.0)
	_fit.call_deferred()


func _on_key_hints_changed() -> void:
	_refresh_key()
	_fit.call_deferred()


func _on_bindings_changed(_action: StringName) -> void:
	_refresh_key()
	if _footer != null:
		# Keycap placed the cap beside the word again: fit it anew.
		_fit.call_deferred()
