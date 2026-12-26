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
## CAPTION_LINES lines at a time, a longer text in parts (caption_parts()), each
## as long as it takes to read (caption_seconds()); what is said meanwhile waits
## its turn, or the last line of a level that opens would push its goal off the
## screen. A part is cut to the window it is shown in.
##   OVERTAKEN  what is over is not shown any more (drop_captions()): all that
##              was said before a pulse, and before Main opens a screen, also the
##              same one for a window that turns: it says itself anew. What it
##              would not say twice it asks for (is_unread()): a level's goal.
##              The countdown's last seconds come at once or not at all
##              (only_now()), for a caption that waits would tell a wrong time.
##   A PRESS    (player_acts(), from Main's KeyFeed, which sees each before any
##              screen can use it up, and from an open list, a window of its
##              own) takes away what shows and what waits: that is what was said
##              before it. A held key's repeats are no new press, or they would
##              take its answer away. One on the box does only that, for nobody
##              can see what lies under it, and neither does the second tap of a
##              double tap (TapGuard.answered()) or a tap that comes just as the
##              box goes by itself (BOX_GONE_SEC). But in its first BOX_SEEN_SEC
##              it is the next tap of a row, on what stood there before. Each
##              finger counts for itself: one that rests on the box, or slides
##              off it, takes nothing from another tap.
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
var _box_since: int = 0
var _box_gone: int = LONG_AGO
var _box_fingers: Dictionary[int, bool] = {}
## CAPTIONS: the frames in which the box's place is still asked again; whether
## the next line is only_now()'s; the ways of a stick that are pushed
## (Vector2i(device, axis) -> true).
var _settling: int = 0
var _only_now: bool = false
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
	if clean.is_empty() or not _announcements_on():
		return
	if toast_enabled and not too_late:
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
	if _settling > 0:
		_settling -= 1
		_place_box()
	if not _moment.is_empty():
		_moment_frames += 1
		if _moment_frames >= WAIT_FRAMES:
			_end_moment()
	set_process(_settling > 0 or not _moment.is_empty())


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

	_toast_label = Label.new()
	_toast_label.name = "ToastLabel"
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
## Space Grotesk at CAPTION_TYPE of the type scale or, for a word longer than
## the window is wide, smaller (_caption_px(); never under 12 px).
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


## OVERTAKEN: what was said so far is over.
func drop_captions() -> void:
	_moment_shown.clear()
	_box_goes()


## OVERTAKEN: the next line is for now alone. As a caption it does not wait.
func only_now() -> void:
	_only_now = true


## OVERTAKEN: the end of `text` is still to come as a caption, or on screen.
func is_unread(text: String) -> bool:
	var rest: PackedStringArray = _captions + _moment_shown
	if is_toast_visible():
		rest.insert(0, _toast_label.text)
	var words: PackedStringArray = Names.spoken_text(text).split(" ", false)
	var waits: String = " ".join(rest)
	if not words.is_empty() and waits.contains(" ".join(words)):
		return true
	# With its first words shown, what waits begins with the others.
	for first: int in range(1, words.size()):
		if waits.begins_with(" ".join(words.slice(first))):
			return true
	return false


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
	var parts: PackedStringArray = caption_parts(_captions[0], _caption_fits.bind(_caption_width()))
	if parts.size() > 1:
		_captions[0] = " ".join(parts.slice(1))
	else:
		_captions.remove_at(0)
	_show_toast(parts[0])


## CAPTIONS: another text waits, so the one on screen goes as soon as it could
## be read.
func _hurry() -> void:
	var left: float = caption_left(_toast_label.text, _toast_timer.wait_time - _toast_timer.time_left)
	if left <= 0.0:
		_next_caption()
	elif left < _toast_timer.time_left:
		_toast_timer.start(left)


## CAPTIONS: the window or the type has another size, so what is on screen is
## cut to it again.
func _show_again() -> void:
	if not is_toast_visible():
		return
	_captions.insert(0, _toast_label.text)
	_next_caption()


func _show_toast(text: String) -> void:
	var width: float = _caption_width()
	_toast_label.text = text
	_toast_label.add_theme_font_size_override(&"font_size", _caption_px(text, width))
	_toast_label.custom_minimum_size = Vector2(width, 0.0)
	# The language's direction, never AUTO: a Hebrew line that opens with a
	# Latin name would run left to right (as in the HUD).
	_toast_label.text_direction = Control.TEXT_DIRECTION_RTL if I18n.is_rtl() else Control.TEXT_DIRECTION_LTR
	_place_box()
	if not _toast_panel.visible:
		# One that comes back at once is still the box a tap was meant for.
		if _seconds_since(_box_gone) >= BOX_GONE_SEC:
			_box_since = Time.get_ticks_msec()
		_settling = SETTLE_FRAMES
		set_process(true)
	_toast_panel.visible = true
	_toast_timer.start(caption_seconds(text, not _captions.is_empty()))


## THE PLACE. The box grows from the middle of its edge, from nothing for each
## text.
func _place_box() -> void:
	var on_top: bool = _stands_on_top(_caption_width())
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP if on_top else Control.PRESET_CENTER_BOTTOM)
	_toast_panel.grow_vertical = Control.GROW_DIRECTION_END if on_top else Control.GROW_DIRECTION_BEGIN
	_toast_panel.offset_left = 0.0
	_toast_panel.offset_right = 0.0
	_toast_panel.offset_top = CAPTION_TOP if on_top else -CAPTION_MARGIN
	_toast_panel.offset_bottom = _toast_panel.offset_top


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


func _caption_width() -> float:
	var view: Vector2 = get_viewport().get_visible_rect().size
	return minf(CAPTION_WIDTH, view.x - 2.0 * CAPTION_MARGIN - _toast_panel.get_theme_stylebox(&"panel").get_minimum_size().x)


## The type of a caption: smaller only where a word would be cut in two.
func _caption_px(text: String, width: float) -> int:
	var px: int = UiStyle.type_px(CAPTION_TYPE)
	while px > UiStyle.MIN_TEXT_PX and not BalancedText.words_fit(text, _toast_label.get_theme_font(&"font"), px, width):
		px -= 1
	return px


func _caption_fits(text: String, width: float) -> bool:
	var face: Font = _toast_label.get_theme_font(&"font")
	var px: int = _caption_px(text, width)
	var lines: int = BalancedText.line_count(text, face, px, width)
	return lines <= CAPTION_LINES and lines * face.get_height(px) <= get_viewport().get_visible_rect().size.y * CAPTION_SHARE


## A PRESS: the box goes, and not by the player's hand: a tap may be on its way
## to it.
func _box_goes() -> void:
	if is_toast_visible() and _seconds_since(_box_since) >= BOX_SEEN_SEC:
		_box_gone = Time.get_ticks_msec()
	_hide_toast()


func _hide_toast() -> void:
	_captions.clear()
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
