extends CanvasLayer
## Screen-reader announcer.
##
## Listens to GameEvents.announce(text). While
## SettingsManager.sr_announcements is on, each announcement is made
## reachable by assistive technology:
##   - web: through the godot-aria live region when its shell is loaded,
##     otherwise through an aria-live element this script creates in the page;
##   - elsewhere: spoken with DisplayServer.tts_speak(), but only when the
##     project enables text-to-speech, the platform supports it and a voice is
##     installed, in a voice of the game's language (I18n.language(), English
##     when it has none). Otherwise nothing happens.
## Announcements made while the setting is off are dropped.
##
## ONE TEXT A MOMENT (web): the live region has no queue, and some screen
## readers drop lines that come together. A level that opens says its name, what
## is new, the goal and where the cursor is, each from its own place in the
## code. So a line waits WAIT_FRAMES frames, and what else is said meanwhile
## goes to the page with it as one text, in the order it was said (one text a
## language: a voice reads one at a time). joined() ends each line with a full
## stop where it has no mark of its own (a cell's line has none), or its last
## number runs into the next line. `last_announcement` and `announced` still
## have every line by itself, at once.
##
## CAPTIONS: the toast shows the same moments, as subtitles do. At most
## CAPTION_LINES lines at a time (MORE LINES below: the one exception), a longer
## text in parts (caption_parts()), each as long as it takes to read
## (caption_seconds()); what is said meanwhile waits its turn, or the last line
## of a level that opens would push its goal off the screen. A part is cut to
## the window it is shown in.
##   ONE TYPE FOR ONE TEXT  The type is chosen once for the whole text of a
##              moment (caption_type()): CAPTION_TYPE, or the largest under it
##              at which every word of the text stands whole on a line, and all
##              its parts have it. Chosen part by part, a long word made its
##              part small and the next one large again, and the box went up
##              and down with them. What is left of a text chooses again only
##              when its box has another width.
##   A TEXT CUT AGAIN  When the window or the type changes, the part on screen
##              goes back in front of the rest of its own text
##              (back_in_line()), and what is left of that text is cut as one
##              text, in a type chosen anew. Cut by itself, its last words came
##              as parts of their own ("needs", "18", "in total.").
##   OVERTAKEN  what is over is not shown any more (drop_captions()): all that
##              was said before a pulse, and before Main opens a screen, also the
##              same one for a window that turns: it says itself anew. What it
##              would not say twice it asks for (is_unread()): a level's goal.
##              The countdown's last seconds come at once or not at all
##              (only_now()), for a caption that waits would tell a wrong time.
##   A NEWER VALUE  of the same thing takes the place of the one before it
##              (newest_of()), on screen or in the line: each step of a held
##              arrow on a slider says its value, and the old ones played for
##              half a minute. Only the captions: the voice hears every line.
##   A PRESS    (player_acts(), from Main's KeyFeed, which sees each before any
##              screen can use it up, and from an open list, a window of its
##              own) takes away what shows and what waits: that is what was said
##              before it. What it takes away unseen it remembers (_cut,
##              cut_by_press(): what waited, and a part that had only just
##              come), so that a level whose goal went that way says it again
##              when the window turns or the language changes (is_unread();
##              the board asks with the words it said, GameBoard._goal_said).
##              Every press since what was said was last over is remembered
##              (with_cut(); no text twice): one round of the tap cycle on a
##              cell is four presses, and a memory of the last four forgot the
##              goal. A pulse or a screen that opens ends that
##              (drop_captions()). A held key's repeats are no new press, or
##              they would take its answer away. A press on the box does only
##              that, for nobody can see what lies under it, and neither does
##              the second tap of a double tap (TapGuard.answered()) or a tap
##              that comes just as the box goes by itself (BOX_GONE_SEC). But in
##              its first BOX_SEEN_SEC it is the next tap of a row, on what
##              stood there before. Each finger counts for itself: one that
##              rests on the box, or slides off it, takes nothing from another
##              tap.
##   THE PLACE  is the end of the window where the box covers less of what can
##              be pressed (covers_less_on_top()): on the creator's note and in
##              a lesson the way on is at the bottom, in Settings the tabs are
##              at the top. Greyed buttons count as well: they come back with
##              the next wave, and the box would jump from end to end. A screen
##              that has just opened may still fit itself, so the place is asked
##              again for SETTLE_FRAMES. At the top it ends within 6 px of the
##              row of Levels, the flag and Settings. At the normal type the
##              board's help sentence stays free in every window, and at least
##              half of every piece in the tray.
##   A PLACE OF ITS OWN  A screen may name the place itself: a node in the
##              group PLACE_GROUP with caption_place() -> Rect2 in the window's
##              coordinates (Rect2(), or one too narrow to read in, is_place():
##              the rule above). The box then lies on that place and covers it
##              whole (box_on_place()): as wide as it, at least as high, the
##              text in its middle, in parts as narrow as the place. The board
##              in its wings (a phone held sideways, a low window) names the
##              head of the leading wing, the row of Levels and the level's
##              name: every other end of that window is cells or what is
##              pressed, and a box over the board's first row took the taps
##              meant for it. Settings names its footer and the level list its
##              readout: they write the same words, and a box half over them
##              read as a fault. Where a caption on that footer would reach a
##              control, Settings names the text of a row, or the best place
##              where nothing is pressed (free_place()), and says for how many
##              lines (caption_lines()). The stacked board does the same over
##              its header lines. A window where there is none names no
##              place: in a
##              sideways window smaller than any phone's (480 x 320, 500 x 280)
##              the board is stacked, and the box lies at an end of the window,
##              over cells, by the rule above.
##   MORE LINES  A wing's head is a narrow column. At the normal type and below
##              a caption has CAPTION_LINES lines everywhere, and on the board
##              in wings it leaves the help sentence free. Above it, on a place
##              of its own that is narrow (is_narrow(): not the menus' lines,
##              which are as wide as any caption needs) and of a screen that
##              says what a higher box may not cut (WHOLE OR NOT AT ALL: the
##              board; in Settings it would reach the controls of other rows),
##              it has as many whole lines as keep the box within
##              PLACE_SHARE of the window's height (place_lines(): CAPTION_LINES
##              at least, PLACE_LINES_MOST at most), or large type came two to
##              four words at a time, each part for CAPTION_LEAST_SEC. The box
##              then reaches down over what the leading wing only tells (the
##              help sentence, the readouts): nothing there is pressed but
##              Levels.
##   WHOLE OR NOT AT ALL  A screen that names a place may also name a text near
##              it (caption_keeps() -> Rect2, the board: the lines of its help
##              sentence). A box that reaches into that text ends under its last
##              line (cover_whole()), also when that is higher than PLACE_SHARE,
##              while it stays in the window: a sliced line or a lone word under
##              the box read as a fault. The sentence can change under a box
##              that stands, so its place is asked again each frame there.
##
## Every announcement goes through Names.spoken_text() first, so an operator
## written with its sign ("Kin [+]", as level intros and the Controls list
## write it) is heard as "Kin, plus": no caller has to remember that, and no
## screen reader is handed a bracket or a bare sign. `last_announcement`, the
## toast and `announced` carry the spoken form.
##
## `toast_enabled` shows every announcement as text on the screen (CAPTIONS), on
## a UiStyle note plate (tokens and type scale; restyled when contrast,
## colour-blind mode or font scale change). The choice is stored in
## SaveManager ("accessibility" / "announcement_toast"). Other code finds this
## node through the group "sr_announcer".

## An announcement was delivered (after the settings check).
signal announced(text: String)

const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")
const SaveScript := preload("res://src/levels/save_manager.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const BalancedText := preload("res://src/ui/balanced_text.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")
const InputMode := preload("res://src/ui/input_mode.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")

const GROUP: StringName = &"sr_announcer"
const SAVE_SECTION: String = "accessibility"
const SAVE_KEY_TOAST: String = "announcement_toast"
## CAPTIONS: the least one stays, the same where another waits, and how fast it
## can be read (subtitles count on 15 to 17 letters a second).
const TOAST_SEC: float = 4.0
const CAPTION_LEAST_SEC: float = 2.0
const LETTERS_PER_SEC: float = 15.0
## CAPTIONS: the type, the widest text, what the window keeps free beside it and
## under it, and above it, the space over and under the text, its lines, and the
## share of a low window's height they may take.
const CAPTION_TYPE: StringName = &"body"
const CAPTION_WIDTH: float = 560.0
const CAPTION_MARGIN: float = 16.0
const CAPTION_TOP: float = 4.0
const CAPTION_PAD: float = 6.0
const CAPTION_LINES: int = 2
const CAPTION_SHARE: float = 0.4
## CAPTIONS: the box has been seen when it has stood for so long; a tap that
## comes so soon after it went was meant for it; and the frames after which the
## screen under it stands still.
const BOX_SEEN_SEC: float = 0.5
const BOX_GONE_SEC: float = 0.3
const SETTLE_FRAMES: int = 12
## CAPTIONS: a time no box can have gone at, and what is no finger.
const LONG_AGO: int = -1000
const NO_FINGER: int = -1000
## A PLACE OF ITS OWN: the group of the nodes that name one, and the least
## width one is read in.
const PLACE_GROUP: StringName = &"caption_place"
const PLACE_LEAST_WIDTH: float = 160.0
## MORE LINES: the share of the window's height the box may take on a place of
## its own above the normal type, and the most lines it then has.
const PLACE_SHARE: float = 0.55
const PLACE_LINES_MOST: int = 4
## MORE LINES: a place is narrow when its text has less than this share of the
## width a caption has in the same window without one (the wings have at most
## half of it, the menus' lines three quarters and more).
const PLACE_NARROW: float = 0.6
## WHOLE OR NOT AT ALL: how far under the text the box ends.
const KEEP_GAP: float = 2.0
## A PRESS: the most texts that are kept as cut. No press is forgotten for its
## age: this only ends a list that would grow for as long as a board is not
## left.
const CUT_KEPT: int = 64
## CAPTIONS: after these a part may end.
const CAPTION_ENDS: String = ".!?;\u2026"
## ONE TEXT A MOMENT: the first may be the frame the line came in, so a line
## said at that frame's end is still in time.
const WAIT_FRAMES: int = 2

## Creates the hidden live region once, then swaps its text. Clearing first
## makes screen readers repeat a message that is identical to the last one.
## The placeholders are replaced by JSON string literals: the text and the
## game's language (I18n.language()), which the region carries as its lang
## so the screen reader picks the right voice (the page's own lang follows
## too, I18n.apply()).
const LIVE_REGION_JS: String = """(function (text, lang) {
	var id = 'operator-matrix-sr-live';
	var region = document.getElementById(id);
	if (!region) {
		region = document.createElement('div');
		region.id = id;
		region.setAttribute('role', 'status');
		region.setAttribute('aria-live', 'polite');
		region.setAttribute('aria-atomic', 'true');
		region.style.cssText = 'position:absolute;width:1px;height:1px;margin:-1px;padding:0;border:0;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap;';
		document.body.appendChild(region);
	}
	region.lang = lang;
	region.textContent = '';
	window.setTimeout(function () { region.textContent = text; }, 60);
})(__TEXT__, __LANG__);"""

## Show announcements on screen (testing aid, also usable as captions).
var toast_enabled: bool = false:
	set(value):
		toast_enabled = value
		if not value:
			_hide_toast()
			_cut.clear()
## The last delivered announcement ("" before the first).
var last_announcement: String = ""
## Number of delivered announcements.
var announcement_count: int = 0

var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_timer: Timer = null
## CAPTIONS: what waits to be shown, the oldest first; since when the box stands
## there, and when it last went by itself or by a press on it
## (Time.get_ticks_msec()); and the fingers and buttons whose press it took and
## that are still down (_finger_of() -> true).
var _captions: PackedStringArray = PackedStringArray()
## A PRESS: what the presses took away unseen since what was said was last
## over (drop_captions()), one text a press, none twice, the newest last; and
## since when the part on screen stands.
var _cut: PackedStringArray = PackedStringArray()
var _part_since: int = 0
## ONE TYPE FOR ONE TEXT: the type of the text whose part is on screen, and the
## width it was chosen for. A TEXT CUT AGAIN: _captions[0] is the rest of that
## text.
var _text_px: int = 0
var _text_width: float = 0.0
var _rest_follows: bool = false
var _box_since: int = 0
var _box_gone: int = LONG_AGO
var _box_fingers: Dictionary[int, bool] = {}
## CAPTIONS: the frames in which the box's place is still asked again; whether
## the next line is only_now()'s; the ways of a stick that are pushed
## (Vector2i(device, axis) -> true).
var _settling: int = 0
## WHOLE OR NOT AT ALL: a caption stood beside a kept text a frame ago.
var _kept: bool = false
var _only_now: bool = false
## A NEWER VALUE: what the next line is the value of (newest_of()), and the
## newest line of each such thing.
var _newest_of: StringName = &""
var _newest: Dictionary[StringName, String] = {}
var _pushed: Dictionary[Vector2i, bool] = {}
var _settings: SettingsScript = null
var _saves: SaveScript = null
var _tts_checked: bool = false
var _tts_voice: String = ""
## The game language _tts_voice was picked for (picked again on a change).
var _tts_language: StringName = &""
## ONE TEXT A MOMENT: the lines that wait, those of them that are shown as well
## (CAPTIONS), their language, and the frames since the first of them.
var _moment: PackedStringArray = PackedStringArray()
var _moment_shown: PackedStringArray = PackedStringArray()
var _moment_language: StringName = &""
var _moment_frames: int = 0


func _ready() -> void:
	layer = 100
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	# Autoloads are looked up in the tree instead of by their global names, so
	# this script also compiles in tools that do not register autoloads
	# (godot --check-only).
	_settings = get_node_or_null(^"/root/SettingsManager") as SettingsScript
	_saves = get_node_or_null(^"/root/SaveManager") as SaveScript
	var events: GameEventsScript = get_node_or_null(^"/root/GameEvents") as GameEventsScript
	_build_toast()
	if _saves != null:
		var stored: Variant = _saves.get_value(SAVE_SECTION, SAVE_KEY_TOAST, false)
		if stored is bool:
			var stored_flag: bool = stored
			toast_enabled = stored_flag
	get_viewport().size_changed.connect(_show_again)
	if events != null:
		events.announce.connect(announce)
		events.pulse_started.connect(drop_captions.unbind(1))
	if _settings != null:
		_settings.setting_changed.connect(_on_setting_changed)


## Delivers `text` as an announcement (same as emitting GameEvents.announce).
func announce(text: String) -> void:
	var clean: String = Names.spoken_text(text.strip_edges())
	var too_late: bool = _only_now and (is_toast_visible() or not _moment_shown.is_empty())
	_only_now = false
	var thing: StringName = _newest_of
	_newest_of = &""
	if clean.is_empty() or not _announcements_on():
		return
	if toast_enabled and not too_late and not _replaces(thing, clean):
		_moment_shown.append(clean)
	last_announcement = clean
	announcement_count += 1
	_add_to_moment(clean)
	if not OS.has_feature("web"):
		_speak_tts(clean)
	announced.emit(clean)


## Turns the on-screen toast on or off and remembers the choice.
func set_toast_enabled(enabled: bool) -> void:
	toast_enabled = enabled
	if _saves != null:
		_saves.set_value(SAVE_SECTION, SAVE_KEY_TOAST, enabled)


## SettingsManager.sr_announcements (on when the autoload is missing).
func _announcements_on() -> bool:
	return _settings == null or _settings.sr_announcements


## True while the toast is on screen.
func is_toast_visible() -> bool:
	return _toast_panel != null and _toast_panel.visible


## ONE TEXT A MOMENT: `text` waits for what else is said now.
func _add_to_moment(text: String) -> void:
	if not _moment.is_empty() and _moment_language != I18n.language():
		_end_moment()
	_moment.append(text)
	_moment_language = I18n.language()
	set_process(true)


func _process(_delta: float) -> void:
	var keeps: bool = _keeps_a_text()
	if _settling > 0 or keeps or _kept:
		_settling = maxi(0, _settling - 1)
		if is_toast_visible() and (not is_equal_approx(_caption_width(), _toast_label.custom_minimum_size.x) or _toast_label.get_line_count() > maxi(1, _lines_most(_text_px))):
			# The screen has fitted itself, or something stands on the place:
			# it has another width, or fewer lines.
			_show_again()
		else:
			_place_box()
	# One frame more than it keeps a text: the box leaves a place that is gone.
	_kept = keeps
	if not _moment.is_empty():
		_moment_frames += 1
		if _moment_frames >= WAIT_FRAMES:
			_end_moment()
	set_process(_settling > 0 or _kept or not _moment.is_empty() or _keeps_a_text())


func _end_moment() -> void:
	var text: String = joined(_moment)
	var caption: String = joined(_moment_shown)
	_moment.clear()
	_moment_shown.clear()
	_moment_frames = 0
	_tell_page(text, _moment_language)
	if caption.is_empty() or not toast_enabled:
		return
	_captions.append(caption)
	if is_toast_visible():
		_hurry()
	else:
		_next_caption()


## `lines` as one text (ONE TEXT A MOMENT). Pure.
static func joined(lines: PackedStringArray) -> String:
	var text: String = ""
	for line: String in lines:
		if not text.is_empty():
			text += " " if text[-1] in ".!?:\u2026" else ". "
		text += line
	return text


## How long `text` stays on screen; `more`: another one waits (CAPTIONS). Pure.
static func caption_seconds(text: String, more: bool) -> float:
	return maxf(CAPTION_LEAST_SEC if more else TOAST_SEC, text.length() / LETTERS_PER_SEC)


## How much longer `text`, on screen for `shown` seconds, stays now that another
## one waits (CAPTIONS). Pure.
static func caption_left(text: String, shown: float) -> float:
	return maxf(0.0, caption_seconds(text, true) - shown)


## `text` in parts that `fits` (a Callable: String -> bool) takes: whole
## sentences while they do, else as many words (CAPTIONS). Joined with a space
## they are the text again. Pure.
static func caption_parts(text: String, fits: Callable) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	var part: String = ""
	for sentence: String in _sentences(text):
		if not part.is_empty() and not fits.call(part + " " + sentence):
			parts.append(part)
			part = ""
		if fits.call(sentence):
			part = (part + " " + sentence).strip_edges()
			continue
		for word: String in sentence.split(" ", false):
			if not part.is_empty() and not fits.call(part + " " + word):
				parts.append(part)
				part = ""
			part = (part + " " + word).strip_edges()
	if not part.is_empty():
		parts.append(part)
	return parts


static func _sentences(text: String) -> PackedStringArray:
	var sentences: PackedStringArray = PackedStringArray()
	var sentence: String = ""
	for word: String in text.split(" ", false):
		sentence = (sentence + " " + word).strip_edges()
		if word[-1] in CAPTION_ENDS:
			sentences.append(sentence)
			sentence = ""
	if not sentence.is_empty():
		sentences.append(sentence)
	return sentences


## Hands `text`, in `language`, to the page's live region (web only).
func _tell_page(text: String, language: StringName) -> void:
	if not OS.has_feature("web"):
		return
	# Prefer godot-aria's own live region when its HTML shell is in use.
	var aria: Node = get_node_or_null(^"/root/GodotARIA")
	if aria != null and aria.has_method(&"notify_screen_reader") and aria.get(&"aria_proxy") != null:
		aria.call(&"notify_screen_reader", text, true, String(language))
		return
	JavaScriptBridge.eval(live_region_js(text, language), true)


## LIVE_REGION_JS filled for `text` in `language` (the active one by default).
static func live_region_js(text: String, language: StringName = &"") -> String:
	var spoken_in: StringName = language if language != &"" else I18n.language()
	return LIVE_REGION_JS.replace("__TEXT__", JSON.stringify(text)).replace("__LANG__", JSON.stringify(String(spoken_in)))


func _speak_tts(text: String) -> void:
	if not _tts_available():
		return
	DisplayServer.tts_speak(text, _tts_voice)


## Checks once whether speech can work at all, and picks a voice.
func _tts_available() -> bool:
	if _tts_checked and _tts_language == I18n.language():
		return not _tts_voice.is_empty()
	_tts_checked = true
	_tts_language = I18n.language()
	_tts_voice = ""
	# The DisplayServer logs an error for every TTS call when the project
	# setting is off, so ask the setting first.
	if not bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)):
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	# The game's language (spec 15.22), not the system's: the texts are in it.
	var language: String = String(_tts_language)
	var preferred: PackedStringArray = DisplayServer.tts_get_voices_for_language(language)
	if preferred.is_empty() and language != "en":
		preferred = DisplayServer.tts_get_voices_for_language("en")
	if not preferred.is_empty():
		_tts_voice = preferred[0]
		return true
	var voices: Array[Dictionary] = DisplayServer.tts_get_voices()
	if voices.is_empty():
		return false
	var first_id: Variant = voices[0].get("id", "")
	_tts_voice = str(first_id)
	return not _tts_voice.is_empty()


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "Toast"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	add_child(_toast_panel)
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# Its place is given in the window's coordinates (A PLACE OF ITS OWN), and a
	# right-to-left parent would mirror it to the other side; the text has its
	# direction from _show_toast().
	_toast_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR

	_toast_label = Label.new()
	_toast_label.name = "ToastLabel"
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# In the middle of a box that is larger than its text (A PLACE OF ITS OWN).
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_label)

	_toast_timer = Timer.new()
	_toast_timer.name = "ToastTimer"
	_toast_timer.one_shot = true
	_toast_timer.wait_time = TOAST_SEC
	_toast_timer.timeout.connect(_next_caption)
	add_child(_toast_timer)
	_style_toast()


## The toast in the Synth Console look: a UiStyle "note" plate (chamfered,
## accent edge, its own values in high contrast and the colour-blind modes),
## Space Grotesk at CAPTION_TYPE of the type scale or, for a text with a word
## longer than the box is wide, smaller (caption_type(); never under 12 px).
func _style_toast() -> void:
	var plate: StyleBox = UiStyle.panel_box(&"note")
	plate.content_margin_left = float(UiStyle.SPACE_4)
	plate.content_margin_right = float(UiStyle.SPACE_4)
	plate.content_margin_top = CAPTION_PAD
	plate.content_margin_bottom = CAPTION_PAD
	_toast_panel.add_theme_stylebox_override(&"panel", plate)
	_toast_label.add_theme_color_override(&"font_color", UiStyle.color(&"text.primary"))
	_toast_label.add_theme_font_override(&"font", UiStyle.font(UiStyle.WEIGHT_MEDIUM))
	_toast_label.add_theme_constant_override(&"line_spacing", 0)
	_show_again()


## OVERTAKEN: what was said so far is over, and so is what a press took away.
func drop_captions() -> void:
	_moment_shown.clear()
	_cut.clear()
	_box_goes()


## OVERTAKEN: the next line is for now alone. As a caption it does not wait.
func only_now() -> void:
	_only_now = true


## A NEWER VALUE: the next line is the newest value of `thing` (any id). As a
## caption it takes the place of the last line that was.
func newest_of(thing: StringName) -> void:
	_newest_of = thing


## A NEWER VALUE: puts `line` where the last line of `thing` waits or stands.
## False when there is none any more: then it is a caption like any other.
func _replaces(thing: StringName, line: String) -> bool:
	if thing == &"":
		return false
	var before: String = _newest.get(thing, "")
	_newest[thing] = line
	if before.is_empty():
		return false
	var at: int = _moment_shown.rfind(before)
	if at >= 0:
		_moment_shown[at] = line
		return true
	if not is_toast_visible():
		return false
	var all: PackedStringArray = back_in_line(_toast_label.text, _captions, _rest_follows)
	for index: int in range(all.size() - 1, -1, -1):
		if not all[index].contains(before):
			continue
		all[index] = all[index].replace(before, line)
		if index == 0:
			_captions = all
			_rest_follows = false
			_next_caption()
		else:
			# What stands stays; its rest, if any, is still the first that waits.
			_captions[index if _rest_follows else index - 1] = all[index]
		return true
	return false


## OVERTAKEN: the end of `text` is still to come as a caption, or on screen, or
## a press took it away unseen (A PRESS).
func is_unread(text: String) -> bool:
	var rest: PackedStringArray = _captions + _moment_shown
	if is_toast_visible():
		rest.insert(0, _toast_label.text)
	var words: PackedStringArray = Names.spoken_text(text).split(" ", false)
	if _ends_in(words, " ".join(rest)):
		return true
	for cut: String in _cut:
		if _ends_in(words, cut):
			return true
	return false


## True when `waits` holds all of `words` or begins with the last of them: with
## its first words shown, what waits begins with the others. Pure.
static func _ends_in(words: PackedStringArray, waits: String) -> bool:
	if not words.is_empty() and waits.contains(" ".join(words)):
		return true
	for first: int in range(1, words.size()):
		if waits.begins_with(" ".join(words.slice(first))):
			return true
	return false


## A PRESS: what a press takes away unseen: all that waits, and the part
## `on_screen` when it has stood for less than BOX_SEEN_SEC (`shown_sec`). Pure.
static func cut_by_press(on_screen: String, shown_sec: float, waiting: PackedStringArray) -> String:
	var cut: PackedStringArray = waiting.duplicate()
	if shown_sec < BOX_SEEN_SEC and not on_screen.is_empty():
		cut.insert(0, on_screen)
	return " ".join(cut)


## A PRESS: `kept` with `cut` as its newest. A press that took nothing away
## adds nothing, and neither does a text that is kept already (the answers of
## one cell come round with the tap cycle). The oldest go only beyond CUT_KEPT.
## Pure.
static func with_cut(kept: PackedStringArray, cut: String) -> PackedStringArray:
	if cut.is_empty() or kept.has(cut):
		return kept
	var all: PackedStringArray = kept.duplicate()
	all.append(cut)
	return all.slice(maxi(0, all.size() - CUT_KEPT))


## The player did something (Main's KeyFeed): A PRESS. True when it was on the
## box and must do nothing else.
func player_acts(event: InputEvent) -> bool:
	var finger: int = _finger_of(event)
	if not is_new_press(event):
		if _box_fingers.erase(finger) and _on_box(event):
			TapGuard.answered()
		return false
	var shown: bool = is_toast_visible()
	var meant: bool = _seconds_since(_box_gone) < BOX_GONE_SEC
	if shown:
		meant = _seconds_since(_box_since) >= BOX_SEEN_SEC
		_cut = with_cut(_cut, cut_by_press(_toast_label.text, _seconds_since(_part_since), _captions))
		_hide_toast()
	if not meant or not _on_box(event):
		# The player acts on something else: the next caption is a new box.
		_box_gone = LONG_AGO
		return false
	if shown:
		# A finger's press comes twice, as the mouse's and as its own: the box
		# takes both.
		_box_gone = Time.get_ticks_msec()
	_box_fingers[finger] = true
	return true


## A PRESS: which finger `event` is of, or which button of the mouse (from -1
## down).
static func _finger_of(event: InputEvent) -> int:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).index
	if event is InputEventMouseButton:
		return -(event as InputEventMouseButton).button_index
	return NO_FINGER


static func _seconds_since(msec: int) -> float:
	return (Time.get_ticks_msec() - msec) / 1000.0


## A PRESS: a key, button or finger that goes down, a turn of the wheel, a stick
## once a push (InputMode's rule).
func is_new_press(event: InputEvent) -> bool:
	if not event is InputEventJoypadMotion:
		return event.is_pressed() and not event.is_echo()
	var stick: Vector2i = Vector2i(event.device, (event as InputEventJoypadMotion).axis)
	var push: float = absf((event as InputEventJoypadMotion).axis_value)
	if push < InputMode.AXIS_RELEASE:
		_pushed.erase(stick)
	if push < InputMode.AXIS_DEADZONE or _pushed.has(stick):
		return false
	_pushed[stick] = true
	return true


## CAPTIONS: `press` is a finger or a mouse button (not the wheel) where the box
## stands, or stood.
func _on_box(press: InputEvent) -> bool:
	var box: Rect2 = _toast_panel.get_global_rect()
	if press is InputEventMouseButton:
		return (press as InputEventMouseButton).button_index <= MOUSE_BUTTON_MIDDLE and box.has_point((press as InputEventMouseButton).position)
	return press is InputEventScreenTouch and box.has_point((press as InputEventScreenTouch).position)


## CAPTIONS: the next part of what waits, or the end.
func _next_caption() -> void:
	if _captions.is_empty():
		_box_goes()
		return
	var width: float = _caption_width()
	if not _rest_follows or not is_equal_approx(width, _text_width):
		# ONE TYPE FOR ONE TEXT: a text that begins, one that is cut again, and
		# one whose box has another width now (the lesson closed over the wing):
		# its words must stand whole there too.
		_text_px = caption_type(_captions[0], _toast_label.get_theme_font(&"font"), UiStyle.type_px(CAPTION_TYPE), width)
		_text_width = width
	var parts: PackedStringArray = caption_parts(_captions[0], _caption_fits.bind(width, _text_px, _lines_most(_text_px)))
	_rest_follows = parts.size() > 1
	if _rest_follows:
		_captions[0] = " ".join(parts.slice(1))
	else:
		_captions.remove_at(0)
	_show_toast(parts[0], width, _text_px)


## CAPTIONS: another text waits, so the one on screen goes as soon as it could
## be read.
func _hurry() -> void:
	var left: float = caption_left(_toast_label.text, _toast_timer.wait_time - _toast_timer.time_left)
	if left <= 0.0:
		_next_caption()
	elif left < _toast_timer.time_left:
		_toast_timer.start(left)


## CAPTIONS: the window or the type has another size, so what is on screen is
## cut to it again, with the rest of its text (A TEXT CUT AGAIN).
func _show_again() -> void:
	if not is_toast_visible():
		return
	_captions = back_in_line(_toast_label.text, _captions, _rest_follows)
	_rest_follows = false
	_next_caption()


## A TEXT CUT AGAIN: what waits once the part `on_screen` is to be cut anew. It
## goes back in front of the rest of its own text (`rest_follows`: `waiting`
## begins with that), so that all of it is cut as one text; as a caption of its
## own its last words came as parts by themselves. Pure.
static func back_in_line(on_screen: String, waiting: PackedStringArray, rest_follows: bool) -> PackedStringArray:
	var all: PackedStringArray = waiting.duplicate()
	if rest_follows and not all.is_empty():
		all[0] = on_screen + " " + all[0]
	else:
		all.insert(0, on_screen)
	return all


## The part `text` of a caption, `width` wide, in the type `px` of its text.
func _show_toast(text: String, width: float, px: int) -> void:
	_toast_label.text = text
	_toast_label.add_theme_font_size_override(&"font_size", px)
	_toast_label.custom_minimum_size = Vector2(width, 0.0)
	# The language's direction, never AUTO: a Hebrew line that opens with a
	# Latin name would run left to right (as in the HUD).
	_toast_label.text_direction = Control.TEXT_DIRECTION_RTL if I18n.is_rtl() else Control.TEXT_DIRECTION_LTR
	_part_since = Time.get_ticks_msec()
	_place_box()
	if not _toast_panel.visible:
		# One that comes back at once is still the box a tap was meant for.
		if _seconds_since(_box_gone) >= BOX_GONE_SEC:
			_box_since = Time.get_ticks_msec()
		_settling = SETTLE_FRAMES
		set_process(true)
	_toast_panel.visible = true
	_toast_timer.start(caption_seconds(text, not _captions.is_empty()))


## THE PLACE. On a place of its own the box is that place, or higher by what
## its text needs (box_on_place()); a text that needs more than was reckoned
## grows it towards the window's middle. Else the box grows from the middle of
## its edge, from nothing for each text.
func _place_box() -> void:
	var place: Rect2 = _place()
	if is_place(place):
		var view: Vector2 = get_viewport().get_visible_rect().size
		var box: Rect2 = cover_whole(box_on_place(place, _box_height(), view), _kept_text(), view)
		_toast_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if box.get_center().y > view.y * 0.5 else Control.GROW_DIRECTION_END
		_toast_panel.offset_left = box.position.x
		_toast_panel.offset_right = box.end.x
		_toast_panel.offset_top = box.position.y
		_toast_panel.offset_bottom = box.end.y
		return
	var on_top: bool = _stands_on_top(_caption_width())
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP if on_top else Control.PRESET_CENTER_BOTTOM)
	_toast_panel.grow_vertical = Control.GROW_DIRECTION_END if on_top else Control.GROW_DIRECTION_BEGIN
	_toast_panel.offset_left = 0.0
	_toast_panel.offset_right = 0.0
	_toast_panel.offset_top = CAPTION_TOP if on_top else -CAPTION_MARGIN
	_toast_panel.offset_bottom = _toast_panel.offset_top


## A PLACE OF ITS OWN: the place the screen on show names, in the window's
## coordinates; Rect2() where none does.
func _place() -> Rect2:
	var node: Node = _place_node()
	return node.call(&"caption_place") if node != null else Rect2()


## The node of PLACE_GROUP that names a place now, or null.
func _place_node() -> Node:
	if not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(PLACE_GROUP):
		if node.has_method(&"caption_place") and node is CanvasItem and (node as CanvasItem).is_visible_in_tree():
			var named: Variant = node.call(&"caption_place")
			if named is Rect2 and is_place(named):
				return node
	return null


## WHOLE OR NOT AT ALL: the text the screen names beside its place; Rect2()
## where none does.
func _kept_text() -> Rect2:
	var node: Node = _place_node()
	return node.call(&"caption_keeps") if node != null and node.has_method(&"caption_keeps") else Rect2()


## WHOLE OR NOT AT ALL: a caption stands beside such a text.
func _keeps_a_text() -> bool:
	return is_toast_visible() and _kept_text().has_area()


## WHOLE OR NOT AT ALL: `box`, down to KEEP_GAP under `text` where it reaches
## into it and there is room in a window of `view`. Pure.
static func cover_whole(box: Rect2, text: Rect2, view: Vector2) -> Rect2:
	var bottom: float = minf(text.end.y + KEEP_GAP, view.y - CAPTION_TOP)
	if not box.intersects(text) or bottom <= box.end.y or text.end.y > bottom:
		return box
	return Rect2(box.position, Vector2(box.size.x, bottom - box.position.y))


## A PLACE OF ITS OWN: `place` is one a caption can be read in. Pure.
static func is_place(place: Rect2) -> bool:
	return place.size.x >= PLACE_LEAST_WIDTH and place.size.y >= 1.0


## A PLACE OF ITS OWN: the box on `place` in a window of `view`: as wide as the
## place and at least as high, `text_height` high where its text needs more,
## its middle on the place's, and CAPTION_TOP inside the window at both ends.
## Pure.
static func box_on_place(place: Rect2, text_height: float, view: Vector2) -> Rect2:
	var height: float = maxf(place.size.y, text_height)
	var top: float = place.get_center().y - height * 0.5
	top = clampf(top, CAPTION_TOP, maxf(CAPTION_TOP, view.y - CAPTION_TOP - height))
	return Rect2(place.position.x, top, place.size.x, height)


## A PLACE OF ITS OWN: the height of a box of `lines` lines, for a screen that
## looks for a place with room for it.
static func box_height_most(lines: int = CAPTION_LINES) -> float:
	return lines * UiStyle.font(UiStyle.WEIGHT_MEDIUM).get_height(UiStyle.type_px(CAPTION_TYPE)) + 2.0 * CAPTION_PAD


## A PLACE OF ITS OWN: for a screen that looks for one. The best place inside `area` that touches none of `taken`: [Rect2, its
## lines], [Rect2(), the most lines] where there is none wide enough to read
## in. heights[n - 1] is the height of a caption of n lines. The best shows the
## most text (its width, as far as a caption uses it, times its lines); of
## equals the lowest, or with `high_up` the highest.
## No place has under `least_lines` lines or is under `least_width` wide. Pure.
static func free_place(area: Rect2, taken: Array[Rect2], heights: Array[float], high_up: bool = false, least_lines: int = 1, least_width: float = PLACE_LEAST_WIDTH) -> Array:
	var best: Array = [Rect2(), heights.size()]
	var most: float = 0.0
	for lines: int in range(heights.size(), least_lines - 1, -1):
		var high: float = heights[lines - 1]
		var tops: Array[float] = [area.position.y, area.end.y - high]
		var lefts: Array[float] = [area.position.x]
		for other: Rect2 in taken:
			tops.append_array([other.end.y, other.position.y - high])
			lefts.append(other.end.x)
		for top: float in tops:
			if top < area.position.y or top + high > area.end.y:
				continue
			for left: float in lefts:
				if left < area.position.x:
					continue
				var right: float = area.end.x
				for other: Rect2 in taken:
					if other.position.y < top + high and other.end.y > top and other.end.x > left:
						right = minf(right, other.position.x)
				var worth: float = minf(right - left, CAPTION_WIDTH) * lines
				if right - left < least_width or worth < most - 0.5:
					continue
				if worth > most + 0.5 or (top < (best[0] as Rect2).position.y if high_up else top > (best[0] as Rect2).position.y):
					most = maxf(most, worth)
					best = [Rect2(left, top, right - left, high), lines]
	return best


## MORE LINES: a text `text_width` wide on a place of its own is narrow, where a
## caption without a place has `own_width`. Pure.
static func is_narrow(text_width: float, own_width: float) -> bool:
	return text_width < own_width * PLACE_NARROW


## MORE LINES: the lines of a caption on a narrow place above the normal
## type, in a window `view_height` high, at a type whose line is `line_height`
## high, on a plate whose edges take `margins` of the height: as many whole
## lines as keep the box within PLACE_SHARE of the window, never fewer than
## CAPTION_LINES and never more than PLACE_LINES_MOST. Pure.
static func place_lines(view_height: float, line_height: float, margins: float) -> int:
	var room: float = view_height * PLACE_SHARE - margins
	return clampi(floori(room / maxf(1.0, line_height)), CAPTION_LINES, PLACE_LINES_MOST)


## A PLACE OF ITS OWN: the height of the box for the text it shows.
func _box_height() -> float:
	var face: Font = _toast_label.get_theme_font(&"font")
	var px: int = _toast_label.get_theme_font_size(&"font_size")
	var lines: int = maxi(1, BalancedText.line_count(_toast_label.text, face, px, _toast_label.custom_minimum_size.x))
	return lines * face.get_height(px) + _toast_panel.get_theme_stylebox(&"panel").get_minimum_size().y


## THE PLACE: for a box of CAPTION_LINES lines, so it is the screen's, not each
## text's.
func _stands_on_top(width: float) -> bool:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var size: Vector2 = Vector2(width, CAPTION_LINES * _toast_label.get_theme_font(&"font").get_height(UiStyle.type_px(CAPTION_TYPE)))
	size += _toast_panel.get_theme_stylebox(&"panel").get_minimum_size()
	var top: Rect2 = Rect2(Vector2((view.x - size.x) * 0.5, CAPTION_TOP), size)
	var bottom: Rect2 = Rect2(Vector2(top.position.x, view.y - CAPTION_MARGIN - size.y), size)
	var buttons: Array[Rect2] = []
	for button: Control in get_tree().root.find_children("*", "BaseButton", true, false):
		if button.is_visible_in_tree() and not _on_moving_page(button):
			buttons.append(button.get_global_rect())
	return covers_less_on_top(buttons, top, bottom)


## Whether a box at `top` covers less of `buttons` than one at `bottom`. Pure.
static func covers_less_on_top(buttons: Array[Rect2], top: Rect2, bottom: Rect2) -> bool:
	var covered: Vector2 = Vector2.ZERO
	for button: Rect2 in buttons:
		covered += Vector2(button.intersection(top).get_area(), button.intersection(bottom).get_area())
	return covered.x < covered.y


## True on a page that scrolls: the player can move `control` out from under
## the box.
func _on_moving_page(control: Control) -> bool:
	var holder: Node = control.get_parent()
	while holder != null:
		if holder is ScrollContainer and FingerScroll.can_move(holder as ScrollContainer):
			return true
		holder = holder.get_parent()
	return false


## The width of a caption's text: the window's, or that of the screen's own
## place (A PLACE OF ITS OWN), less the plate's edges; CAPTION_WIDTH at most.
func _caption_width() -> float:
	var edges: float = _toast_panel.get_theme_stylebox(&"panel").get_minimum_size().x
	var place: Rect2 = _place()
	if is_place(place):
		return minf(CAPTION_WIDTH, place.size.x - edges)
	return _own_width()


## The width of a caption's text in this window where no place is named.
func _own_width() -> float:
	var edges: float = _toast_panel.get_theme_stylebox(&"panel").get_minimum_size().x
	return minf(CAPTION_WIDTH, get_viewport().get_visible_rect().size.x - 2.0 * CAPTION_MARGIN - edges)


## ONE TYPE FOR ONE TEXT: the type of the caption `text` in the font `face`,
## `width` wide: `wanted`, or the largest under it at which every word of the
## text stands whole on a line; never under UiStyle.MIN_TEXT_PX. Pure.
static func caption_type(text: String, face: Font, wanted: int, width: float) -> int:
	var px: int = wanted
	while px > UiStyle.MIN_TEXT_PX and not BalancedText.words_fit(text, face, px, width):
		px -= 1
	return px


## MORE LINES: the lines a part may have at the type `px`: CAPTION_LINES, fewer
## in a window too low for them, and place_lines() above the normal type on a
## narrow place of a screen that names a text to keep whole.
func _lines_most(px: int) -> int:
	var view_height: float = get_viewport().get_visible_rect().size.y
	var line_height: float = _toast_label.get_theme_font(&"font").get_height(px)
	var node: Node = _place_node()
	# The screen knows for how many lines its place has room; 0 is no answer.
	var named: int = int(node.call(&"caption_lines")) if node != null and node.has_method(&"caption_lines") else 0
	if named <= 0 and UiStyle.font_scale() > 1.0 and node != null and node.has_method(&"caption_keeps") and is_narrow(_caption_width(), _own_width()):
		return place_lines(view_height, line_height, _toast_panel.get_theme_stylebox(&"panel").get_minimum_size().y)
	var most: int = clampi(floori(view_height * CAPTION_SHARE / line_height), 0, CAPTION_LINES)
	return mini(most, named) if named > 0 else most


## True when the part `text` has room in a box `width` wide, at the type `px`
## of its text, on `lines_most` lines.
func _caption_fits(text: String, width: float, px: int, lines_most: int) -> bool:
	return BalancedText.line_count(text, _toast_label.get_theme_font(&"font"), px, width) <= lines_most


## A PRESS: the box goes, and not by the player's hand: a tap may be on its way
## to it.
func _box_goes() -> void:
	if is_toast_visible() and _seconds_since(_box_since) >= BOX_SEEN_SEC:
		_box_gone = Time.get_ticks_msec()
	_hide_toast()


func _hide_toast() -> void:
	_captions.clear()
	_rest_follows = false
	_settling = 0
	if _toast_timer != null:
		_toast_timer.stop()
	if _toast_panel != null:
		_toast_panel.visible = false


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == SettingsScript.SETTING_HIGH_CONTRAST or key == SettingsScript.SETTING_FONT_SCALE or key == SettingsScript.SETTING_COLOR_BLIND_MODE:
		_style_toast()
	elif key == SettingsScript.SETTING_SR_ANNOUNCEMENTS and not _announcements_on():
		_hide_toast()
		_cut.clear()
