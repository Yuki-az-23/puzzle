extends RefCounted
## Keyboard bindings (spec 15.9): which keys trigger which action, what the
## player may change, and what a key is called on screen and by a screen
## reader. Pure data and rules: no scene tree, no InputMap, no files.
##
##     const KeyBindings := preload("res://src/systems/key_bindings.gd")
##
## WHO USES IT
##   SettingsManager  owns the live instance (`key_bindings`), stores it in
##                    user://settings.cfg, section "controls", and registers
##                    it with set_active().
##   GameEvents       copies it into the InputMap at startup and after every
##                    `changed`.
##   Screens, HUD     read key names for their hints through the static
##                    shortcuts, which use the live instance:
##                        KeyBindings.label(KeyBindings.ROTATE)     -> "R"
##                        KeyBindings.keys_text(KeyBindings.REMOVE) -> "X, Delete or Backspace"
##                    Both return "" when the action has no key at all.
##   Level texts      (intro, hint) may name a key with a token, which the
##                    board fills in when it shows the text (expand()):
##                        "Press {key:rotate_operator} to turn it."
##                    {key:ACTION} is the key to show, {keys:ACTION} all of
##                    its keys; ACTION is an action id from ACTIONS. A token
##                    that names no action is shown as written, so LevelData
##                    warns about it (unknown_tokens()).
##   The settings screen changes it with rebind() / add_key() / clear() /
##   reset_action() / reset_all().
##
## ACTIONS
##   An action id is its InputMap action name (see the constants below). Each
##   action has FIXED keys, which always work and can never be removed or
##   given to another action (the arrow keys, Enter, Space, Escape), and up to
##   MAX_KEYS CUSTOM keys, which start at the defaults in ACTIONS and are what
##   the player changes. Keys are PHYSICAL keycodes (the position of the key on
##   a US keyboard), so W A S D stay in the same place on every layout.
##
##   REWIND (rewind_wave, spec 15.19) is the one action whose release
##   matters: the board gives its press and its release to the HUD's Rewind
##   button (a tap goes back one wave, a hold to wave 1).
##
##   TUTORIAL (open_tutorial, spec 15.30, default T) opens the level's
##   tutorial while a wave is planned; the HUD's Tutorial pill does the same.
##
## RULES (never an ambiguous or unusable state)
##   - A key belongs to at most one action. Giving an action a key that
##     another action uses is REFUSED with a message that names the other
##     action; nothing changes. The player frees the key first.
##   - Reserved keys cannot be bound at all: every fixed key, Keypad Enter,
##     Tab (focus order), F1 and F2 (developer tools) and the modifier and
##     lock keys on their own. See reserved_reason().
##   - An action may end up with no custom key. Movement, Confirm and Back keep
##     their fixed keys; every other action has a button on screen.
##   - reset_action() is refused while one of the action's default keys is in
##     use elsewhere; reset_all() always works.
##
## Every change emits `changed(action)`; `action` is &"" when more than one
## action changed (reset_all(), from_data()).
##
## LANGUAGE (spec 15.22)
##   Action names, messages, "or" / "and" in lists and the other words are
##   translated through I18n (the English text is the key). Key names split
##   in two: legends printed on the key (KEY_NAMES: "Enter", "Tab", "F5")
##   stay as they are; described keys (KEY_WORDS: "Up arrow", "Space",
##   "Comma", "Keypad 3") are words of the active language.
##
## PLAIN DATA
##   to_data() returns {action id (String): [physical keycode (int), ...]} for
##   the actions that differ from their defaults only, so untouched actions
##   follow later changes of the defaults. from_data() accepts anything: what
##   it cannot use falls back to the defaults and is reported in the returned
##   warnings. It never fails.

## The custom keys of `action` changed (&"" = several actions).
signal changed(action: StringName)

const Self := preload("res://src/systems/key_bindings.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")

const MOVE_UP: StringName = &"ui_up"
const MOVE_DOWN: StringName = &"ui_down"
const MOVE_LEFT: StringName = &"ui_left"
const MOVE_RIGHT: StringName = &"ui_right"
const ACCEPT: StringName = &"ui_accept"
const BACK: StringName = &"ui_cancel"
const SELECT_OP_1: StringName = &"select_op_1"
const SELECT_OP_2: StringName = &"select_op_2"
const SELECT_OP_3: StringName = &"select_op_3"
const SELECT_OP_4: StringName = &"select_op_4"
const ROTATE: StringName = &"rotate_operator"
const REMOVE: StringName = &"remove_operator"
const PULSE: StringName = &"start_pulse"
const HINT: StringName = &"show_hint"
const RESTART: StringName = &"restart_level"
## Rewind (spec 15.19): a tap goes back one wave, holding it goes to wave 1.
const REWIND: StringName = &"rewind_wave"
## Opens the level's tutorial (spec 15.30: tutorials are closed by default).
const TUTORIAL: StringName = &"open_tutorial"

## The four "select operator" actions, by GameTypes.OpType.
const SELECT_OPS: Array[StringName] = [&"select_op_1", &"select_op_2", &"select_op_3", &"select_op_4"]
## Up, left, down, right: the order that reads "W A S D".
const MOVE_CLUSTER: Array[StringName] = [&"ui_up", &"ui_left", &"ui_down", &"ui_right"]

## Custom keys one action can have.
const MAX_KEYS: int = 3
## What expand() writes for an action that has no key.
const NO_KEY_TEXT: String = "(no key set)"

## What each action is called (ACTIONS "name"; translated in action_name()).
const ACTION_NAMES: Dictionary = {
	&"ui_up": "Move up",
	&"ui_down": "Move down",
	&"ui_left": "Move left",
	&"ui_right": "Move right",
	&"ui_accept": "Confirm",
	&"ui_cancel": "Back",
	&"select_op_1": "Select piece 1",
	&"select_op_2": "Select piece 2",
	&"select_op_3": "Select piece 3",
	&"select_op_4": "Select piece 4",
	&"rotate_operator": "Rotate piece",
	&"remove_operator": "Remove piece",
	&"start_pulse": "Start pulse",
	&"show_hint": "Show hint",
	&"restart_level": "Restart level",
	&"rewind_wave": "Rewind wave",
	&"open_tutorial": "Open tutorial",
}

## Every rebindable action, in the order the settings screen lists them.
##   id        InputMap action name
##   name      what the player and the screen reader are told
##   fixed     keys that always work (never stored, never removable)
##   defaults  the custom keys of a new player
const ACTIONS: Array[Dictionary] = [
	{"id": &"ui_up", "name": ACTION_NAMES[&"ui_up"], "fixed": [KEY_UP], "defaults": [KEY_W]},
	{"id": &"ui_down", "name": ACTION_NAMES[&"ui_down"], "fixed": [KEY_DOWN], "defaults": [KEY_S]},
	{"id": &"ui_left", "name": ACTION_NAMES[&"ui_left"], "fixed": [KEY_LEFT], "defaults": [KEY_A]},
	{"id": &"ui_right", "name": ACTION_NAMES[&"ui_right"], "fixed": [KEY_RIGHT], "defaults": [KEY_D]},
	{"id": &"ui_accept", "name": ACTION_NAMES[&"ui_accept"], "fixed": [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE], "defaults": []},
	{"id": &"ui_cancel", "name": ACTION_NAMES[&"ui_cancel"], "fixed": [KEY_ESCAPE], "defaults": []},
	{"id": &"select_op_1", "name": ACTION_NAMES[&"select_op_1"], "fixed": [], "defaults": [KEY_1]},
	{"id": &"select_op_2", "name": ACTION_NAMES[&"select_op_2"], "fixed": [], "defaults": [KEY_2]},
	{"id": &"select_op_3", "name": ACTION_NAMES[&"select_op_3"], "fixed": [], "defaults": [KEY_3]},
	{"id": &"select_op_4", "name": ACTION_NAMES[&"select_op_4"], "fixed": [], "defaults": [KEY_4]},
	{"id": &"rotate_operator", "name": ACTION_NAMES[&"rotate_operator"], "fixed": [], "defaults": [KEY_R]},
	{"id": &"remove_operator", "name": ACTION_NAMES[&"remove_operator"], "fixed": [], "defaults": [KEY_X, KEY_DELETE, KEY_BACKSPACE]},
	{"id": &"start_pulse", "name": ACTION_NAMES[&"start_pulse"], "fixed": [], "defaults": [KEY_P]},
	{"id": &"show_hint", "name": ACTION_NAMES[&"show_hint"], "fixed": [], "defaults": [KEY_H]},
	{"id": &"restart_level", "name": ACTION_NAMES[&"restart_level"], "fixed": [], "defaults": [KEY_F5]},
	{"id": &"rewind_wave", "name": ACTION_NAMES[&"rewind_wave"], "fixed": [], "defaults": [KEY_B]},
	{"id": &"open_tutorial", "name": ACTION_NAMES[&"open_tutorial"], "fixed": [], "defaults": [KEY_T]},
]

## Fixed keys that work but are left out of hints ("Enter or Space" is enough).
const UNLISTED_KEYS: Array[Key] = [KEY_KP_ENTER]
## Reserved for the focus order.
const FOCUS_KEYS: Array[Key] = [KEY_TAB, KEY_BACKTAB]
## Reserved for the developer tools (debug builds; reserved in every build so
## a binding never depends on the build).
const DEBUG_KEYS: Array[Key] = [KEY_F1, KEY_F2]
## Cannot be bound on their own.
const MODIFIER_KEYS: Array[Key] = [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK]

const CODE_OK: StringName = &"ok"
## Accepted, but nothing had to change.
const CODE_UNCHANGED: StringName = &"unchanged"
const CODE_UNKNOWN_ACTION: StringName = &"unknown_action"
const CODE_INVALID_KEY: StringName = &"invalid_key"
const CODE_RESERVED: StringName = &"reserved"
## The key belongs to another action (Result.other_action).
const CODE_CONFLICT: StringName = &"conflict"
## The action already has this key.
const CODE_DUPLICATE: StringName = &"duplicate"
## The action already has MAX_KEYS custom keys.
const CODE_FULL: StringName = &"full"

## Names of keys whose legend is printed on the key itself (in English on
## nearly every keyboard), so they stay as they are in every language.
## Letters, digits and F-keys are handled in key_label().
const KEY_NAMES: Dictionary = {
	KEY_ENTER: "Enter", KEY_ESCAPE: "Escape",
	KEY_TAB: "Tab", KEY_BACKTAB: "Tab", KEY_BACKSPACE: "Backspace", KEY_DELETE: "Delete",
	KEY_INSERT: "Insert", KEY_HOME: "Home", KEY_END: "End", KEY_PAGEUP: "Page Up", KEY_PAGEDOWN: "Page Down",
	KEY_SHIFT: "Shift", KEY_CTRL: "Ctrl", KEY_ALT: "Alt", KEY_META: "Meta",
	KEY_CAPSLOCK: "Caps Lock", KEY_NUMLOCK: "Num Lock", KEY_SCROLLLOCK: "Scroll Lock",
	KEY_PRINT: "Print Screen", KEY_PAUSE: "Pause", KEY_MENU: "Menu", KEY_CLEAR: "Clear",
	KEY_SYSREQ: "SysRq", KEY_HYPER: "Hyper", KEY_JIS_EISU: "Eisu", KEY_JIS_KANA: "Kana",
}
## Names of keys that are described, not printed (the arrows, the space bar,
## punctuation, the keypad, the media and browser keys): words of the active
## language, through I18n.t(). Every printable US key and every named special
## key is here or in KEY_NAMES, so no engine name ("Exclam", "QuoteDbl",
## "VolumeUp") reaches the player, also when a keyboard layout (AZERTY: "&"
## on the 1 key) or a rebinding brings one in. Keypad digits are "Keypad %d"
## and the launch keys "Launch key %s" in key_label().
const KEY_WORDS: Dictionary = {
	KEY_UP: "Up arrow", KEY_DOWN: "Down arrow", KEY_LEFT: "Left arrow", KEY_RIGHT: "Right arrow",
	KEY_SPACE: "Space", KEY_KP_ENTER: "Keypad Enter",
	KEY_KP_MULTIPLY: "Keypad Multiply", KEY_KP_DIVIDE: "Keypad Divide", KEY_KP_SUBTRACT: "Keypad Minus",
	KEY_KP_ADD: "Keypad Plus", KEY_KP_PERIOD: "Keypad Period",
	KEY_COMMA: "Comma", KEY_PERIOD: "Period", KEY_SLASH: "Slash", KEY_BACKSLASH: "Backslash",
	KEY_SEMICOLON: "Semicolon", KEY_APOSTROPHE: "Apostrophe", KEY_BRACKETLEFT: "Left bracket",
	KEY_BRACKETRIGHT: "Right bracket", KEY_MINUS: "Minus", KEY_EQUAL: "Equals", KEY_QUOTELEFT: "Backtick",
	KEY_EXCLAM: "Exclamation mark", KEY_QUOTEDBL: "Quotation mark", KEY_NUMBERSIGN: "Number sign",
	KEY_DOLLAR: "Dollar sign", KEY_PERCENT: "Percent sign", KEY_AMPERSAND: "Ampersand",
	KEY_PARENLEFT: "Left parenthesis", KEY_PARENRIGHT: "Right parenthesis", KEY_ASTERISK: "Asterisk",
	KEY_PLUS: "Plus", KEY_COLON: "Colon", KEY_LESS: "Less-than sign", KEY_GREATER: "Greater-than sign",
	KEY_QUESTION: "Question mark", KEY_AT: "At sign", KEY_ASCIICIRCUM: "Caret", KEY_UNDERSCORE: "Underscore",
	KEY_BRACELEFT: "Left brace", KEY_BAR: "Vertical bar", KEY_BRACERIGHT: "Right brace", KEY_ASCIITILDE: "Tilde",
	KEY_YEN: "Yen sign", KEY_SECTION: "Section sign",
	KEY_HELP: "Help key", KEY_BACK: "Browser back", KEY_FORWARD: "Browser forward", KEY_STOP: "Browser stop",
	KEY_REFRESH: "Browser refresh", KEY_HOMEPAGE: "Browser home", KEY_FAVORITES: "Browser favorites",
	KEY_SEARCH: "Browser search", KEY_OPENURL: "Open link key",
	KEY_VOLUMEDOWN: "Volume down", KEY_VOLUMEMUTE: "Volume mute", KEY_VOLUMEUP: "Volume up",
	KEY_MEDIAPLAY: "Media play", KEY_MEDIASTOP: "Media stop", KEY_MEDIAPREVIOUS: "Previous track",
	KEY_MEDIANEXT: "Next track", KEY_MEDIARECORD: "Media record", KEY_STANDBY: "Standby key",
	KEY_LAUNCHMAIL: "Mail key", KEY_LAUNCHMEDIA: "Media player key", KEY_GLOBE: "Globe key",
	KEY_KEYBOARD: "On-screen keyboard key",
}
## The launch keys KEY_LAUNCH0 .. KEY_LAUNCHF, in order ("Launch key %s").
const LAUNCH_KEY_MARKS: String = "0123456789ABCDEF"


## What a change returned. `ok` is true when the request was accepted
## (CODE_OK or CODE_UNCHANGED); `message` is a full sentence for the status
## line and the screen reader either way.
class Result:
	extends RefCounted
	var ok: bool = false
	var code: StringName = &""
	var message: String = ""
	## CODE_CONFLICT and a reserved fixed key: the action that owns the key.
	var other_action: StringName = &""


## The instance the static shortcuts read (see set_active()).
static var _active: Self = null
## Optional: physical keycode -> the key printed there on the player's layout.
static var _layout_translator: Callable = Callable()

## action id -> its custom keys (Array of Key, at most MAX_KEYS, no duplicates).
var _keys: Dictionary[StringName, Array] = {}


func _init() -> void:
	for definition: Dictionary in ACTIONS:
		var id: StringName = definition["id"]
		var defaults: Array = definition["defaults"]
		_keys[id] = defaults.duplicate()


# ----------------------------------------------------------------------------
# The live instance and its shortcuts (static)
# ----------------------------------------------------------------------------

## Makes `bindings` the instance that active(), label() and keys_text() use.
## SettingsManager calls this at startup; null goes back to plain defaults.
static func set_active(bindings: Self) -> void:
	_active = bindings


## The live bindings: the player's (SettingsManager.key_bindings), or a
## private set of defaults where no SettingsManager runs (unit tests).
static func active() -> Self:
	if _active == null:
		_active = Self.new()
	return _active


## The key to show for `action` right now, e.g. "R". The player's first key
## for it; without one, its first fixed key ("Up arrow"); "" when it has none.
static func label(action: StringName) -> String:
	return active().label_for(action)


## Every key of `action` right now as text: "X, Delete or Backspace",
## "Up arrow or W". "" when it has none.
static func keys_text(action: StringName) -> String:
	return active().describe(action)


## Sets how a physical keycode is turned into the key printed on the player's
## keyboard layout: `translator(physical: Key) -> Key`. Without one (web,
## tests) labels name the US position of the key.
static func set_layout_translator(translator: Callable) -> void:
	_layout_translator = translator


# ----------------------------------------------------------------------------
# The action list (static)
# ----------------------------------------------------------------------------

static func action_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for definition: Dictionary in ACTIONS:
		var id: StringName = definition["id"]
		ids.append(id)
	return ids


static func has_action(action: StringName) -> bool:
	return not _definition(action).is_empty()


## "Rotate piece", "Select Kin [+]". "" for an unknown action. The four
## operator actions take the operator's name from Names (a constant table
## cannot call it), so ACTIONS holds only a neutral "Select piece 1".
static func action_name(action: StringName) -> String:
	var op_type: int = SELECT_OPS.find(action)
	if op_type >= 0:
		return I18n.t("Select %s") % Names.signed(op_type)
	if not ACTION_NAMES.has(action):
		return ""
	return I18n.t(str(ACTION_NAMES[action]))


## action_name() for screen readers: the same words, with an operator's sign
## in words instead of in brackets ("Select Kin, plus"; Names.spoken()).
static func action_spoken_name(action: StringName) -> String:
	var op_type: int = SELECT_OPS.find(action)
	if op_type >= 0:
		return I18n.t("Select %s") % Names.spoken(op_type)
	return action_name(action)


## Keys that always trigger `action` and cannot be removed.
static func fixed_keys(action: StringName) -> Array[Key]:
	return _key_list(_definition(action).get("fixed", []))


## The custom keys `action` starts with.
static func default_keys(action: StringName) -> Array[Key]:
	return _key_list(_definition(action).get("defaults", []))


## The action `keycode` is a fixed key of, or &"".
static func fixed_owner(keycode: Key) -> StringName:
	for definition: Dictionary in ACTIONS:
		var fixed: Array = definition["fixed"]
		if fixed.has(keycode):
			var id: StringName = definition["id"]
			return id
	return &""


## True for a keycode that names a real key: the printable US keys and the
## special keys of the Key enum. Lower-case letter codes, 0 and anything out
## of range are not keys.
static func is_key_code(code: int) -> bool:
	if code >= KEY_SPACE and code <= KEY_ASCIITILDE:
		return code < 97 or code > 122
	if code == KEY_YEN or code == KEY_SECTION:
		return true
	return code > KEY_SPECIAL and code < KEY_SPECIAL + 512


## Why `keycode` can never be a custom key, as a full sentence; "" when it may
## be bound. Reserved: fixed keys, Tab, F1 / F2, modifier and lock keys, and
## codes that are not keys.
static func reserved_reason(keycode: Key) -> String:
	if not is_key_code(keycode):
		return I18n.t("That key cannot be used.")
	var owner: StringName = fixed_owner(keycode)
	if owner != &"":
		return I18n.t("%s always works as %s and cannot be changed.") % [key_label(keycode), action_name(owner)]
	if FOCUS_KEYS.has(keycode):
		return I18n.t("Tab is reserved for moving between groups of controls.")
	if DEBUG_KEYS.has(keycode):
		return I18n.t("%s is reserved for the developer tools.") % key_label(keycode)
	if MODIFIER_KEYS.has(keycode):
		return I18n.t("%s cannot be used on its own.") % key_label(keycode)
	return ""


static func is_reserved(keycode: Key) -> bool:
	return not reserved_reason(keycode).is_empty()


# ----------------------------------------------------------------------------
# Key names (static)
# ----------------------------------------------------------------------------

## The name of a key for hints and screen readers: "W", "5", "Up arrow",
## "Space", "F5", "Keypad 3", "Comma", "Ampersand", "Volume up" (KEY_WORDS,
## "Keypad %d", "Launch key %s" and "Key %d" in the active language; a letter
## of another alphabet as itself). "Key %d" names a code that has no name.
## Never empty.
static func key_label(keycode: Key) -> String:
	if KEY_NAMES.has(keycode):
		var known: String = KEY_NAMES[keycode]
		return known
	if KEY_WORDS.has(keycode):
		return I18n.t(str(KEY_WORDS[keycode]))
	if (keycode >= KEY_A and keycode <= KEY_Z) or (keycode >= KEY_0 and keycode <= KEY_9):
		return String.chr(keycode)
	if keycode >= KEY_F1 and keycode <= KEY_F35:
		return "F%d" % (keycode - KEY_F1 + 1)
	if keycode >= KEY_KP_0 and keycode <= KEY_KP_9:
		return I18n.t("Keypad %d") % (keycode - KEY_KP_0)
	if keycode >= KEY_LAUNCH0 and keycode <= KEY_LAUNCHF:
		return I18n.t("Launch key %s") % LAUNCH_KEY_MARKS[keycode - KEY_LAUNCH0]
	# The letters of other alphabets a layout translator can return ("Й",
	# "Ä"): the engine gives the character itself. Never the engine's English
	# name of a special key, and never for a number that is not a character.
	if keycode >= 0x80 and keycode < 0xD800:
		var character: String = OS.get_keycode_string(keycode)
		if not character.is_empty():
			return character
	return I18n.t("Key %d") % keycode


## key_label() of the key printed at the physical position `keycode` on the
## player's layout (see set_layout_translator()); key_label(keycode) without a
## translator. Only printable keys differ between layouts.
static func display_label(keycode: Key) -> String:
	if _layout_translator.is_valid() and keycode > KEY_NONE and keycode < KEY_SPECIAL:
		var translated: Variant = _layout_translator.call(keycode)
		if translated is int:
			var code: int = translated
			if code > KEY_NONE:
				return key_label(code as Key)
	return key_label(keycode)


## ["X", "Delete", "Backspace"] -> "X, Delete or Backspace" (I18n.join_list()
## with "or" by default).
static func join_labels(labels: PackedStringArray, last_word: String = "or") -> String:
	return I18n.join_list(labels, last_word)


# ----------------------------------------------------------------------------
# Reading the bindings
# ----------------------------------------------------------------------------

## The keys the player can change for `action` (a copy).
func custom_keys(action: StringName) -> Array[Key]:
	return _key_list(_keys.get(action, []))


## Every key that triggers `action`: fixed keys, then custom keys. This is
## what goes into the InputMap.
func all_keys(action: StringName) -> Array[Key]:
	var keys: Array[Key] = fixed_keys(action)
	for key: Key in custom_keys(action):
		if not keys.has(key):
			keys.append(key)
	return keys


## The action that `keycode` triggers (as a fixed or a custom key), or &"".
func action_of(keycode: Key) -> StringName:
	var owner: StringName = fixed_owner(keycode)
	if owner != &"":
		return owner
	for id: StringName in _keys:
		var keys: Array = _keys[id]
		if keys.has(keycode):
			return id
	return &""


func is_default(action: StringName) -> bool:
	return custom_keys(action) == default_keys(action)


func is_all_default() -> bool:
	for id: StringName in _keys:
		if not is_default(id):
			return false
	return true


## The key to show for `action`: its first custom key, else its first fixed
## key, else "".
func label_for(action: StringName) -> String:
	var custom: Array[Key] = custom_keys(action)
	if not custom.is_empty():
		return display_label(custom[0])
	for key: Key in fixed_keys(action):
		if not UNLISTED_KEYS.has(key):
			return display_label(key)
	return ""


## The names of every key of `action`, fixed keys first.
func labels_for(action: StringName) -> PackedStringArray:
	var labels: PackedStringArray = PackedStringArray()
	for key: Key in all_keys(action):
		if UNLISTED_KEYS.has(key):
			continue
		var text: String = display_label(key)
		if not labels.has(text):
			labels.append(text)
	return labels


## Every key of `action` as text: "R", "X, Delete or Backspace", "Up arrow or
## W". "" when the action has no key.
func describe(action: StringName) -> String:
	return join_labels(labels_for(action))


## The first custom key of each of `actions` that has one.
func custom_labels(actions: Array[StringName]) -> PackedStringArray:
	var labels: PackedStringArray = PackedStringArray()
	for action: StringName in actions:
		var custom: Array[Key] = custom_keys(action)
		if not custom.is_empty():
			labels.append(display_label(custom[0]))
	return labels


## The player's movement keys in the order up, left, down, right: "W A S D".
## "" when no movement action has a custom key (the arrow keys always work).
func move_cluster_text() -> String:
	return " ".join(custom_labels(MOVE_CLUSTER))


## What moves the cursor: "Arrow keys or W A S D" (or just "Arrow keys").
func move_keys_text() -> String:
	return join_labels(PackedStringArray([I18n.t("Arrow keys"), move_cluster_text()]))


## A pair of opposite directions for a hint: "Up arrow and Down arrow (or W
## and S)". The part in brackets lists the custom keys the two actions have.
func pair_text(first: StringName, second: StringName) -> String:
	var fixed: PackedStringArray = PackedStringArray()
	for action: StringName in [first, second]:
		for key: Key in fixed_keys(action):
			if not UNLISTED_KEYS.has(key):
				fixed.append(display_label(key))
				break
	var custom: PackedStringArray = custom_labels([first, second])
	var text: String = join_labels(fixed, "and")
	if custom.is_empty():
		return text
	if text.is_empty():
		return join_labels(custom, "and")
	return I18n.t("%s (or %s)") % [text, join_labels(custom, "and")]


## The keys that arm the operators of `types` (all four by default): "1 to 4"
## for the default keys of all, otherwise a list such as "Q, W, E and T" or,
## with `last_word` "or", "2, 3 or 4". "" when none of them has a key, and when
## only one of several has: "a piece (key 1)" reads as if 1 took any of them.
func select_keys_text(types: Array[int] = [0, 1, 2, 3], last_word: String = "and") -> String:
	var labels: PackedStringArray = PackedStringArray()
	for type: int in types:
		if not label_for(SELECT_OPS[type]).is_empty():
			labels.append(label_for(SELECT_OPS[type]))
	if labels.size() == 1 and types.size() > 1:
		return ""
	if labels == PackedStringArray(["1", "2", "3", "4"]):
		return I18n.t("1 to 4")
	return join_labels(labels, last_word)


## The same keys as "{key:ACTION}" tokens for the key line, which draws them as
## keycaps: "1-3" where they are digits in a row, else one after the other.
func select_key_tokens(types: Array[int]) -> String:
	var tokens: PackedStringArray = PackedStringArray()
	var in_a_row: bool = true
	var before: int = 0
	for type: int in types:
		var key: String = label_for(SELECT_OPS[type])
		if key.is_empty():
			continue
		in_a_row = in_a_row and key.is_valid_int() and (tokens.is_empty() or key.to_int() == before + 1)
		before = key.to_int()
		tokens.append("{key:%s}" % SELECT_OPS[type])
	if tokens.size() == 1:
		return tokens[0] if types.size() == 1 else ""
	return "%s-%s" % [tokens[0], tokens[-1]] if in_a_row and not tokens.is_empty() else " ".join(tokens)


## `text` with every "{key:ACTION}" replaced by label_for(ACTION) and every
## "{keys:ACTION}" by describe(ACTION) (NO_KEY_TEXT when the action has no
## key). Tokens that name no known action are left as they are.
func expand(text: String) -> String:
	if not text.contains("{key"):
		return text
	var out: String = text
	for definition: Dictionary in ACTIONS:
		var id: StringName = definition["id"]
		var one: String = label_for(id)
		var every: String = describe(id)
		out = out.replace("{key:%s}" % id, one if not one.is_empty() else I18n.t(NO_KEY_TEXT))
		out = out.replace("{keys:%s}" % id, every if not every.is_empty() else I18n.t(NO_KEY_TEXT))
	return out


## The "{key:...}" and "{keys:...}" tokens of `text` that expand() cannot fill
## in: they name no action of ACTIONS (a typing mistake in a level file), or
## the closing brace is missing. Each one once, as written. Empty when every
## token is fine.
static func unknown_tokens(text: String) -> PackedStringArray:
	var unknown: PackedStringArray = PackedStringArray()
	var from: int = text.find("{key")
	while from >= 0:
		var colon: int = from + 4
		if text.substr(colon, 1) == "s":
			colon += 1
		if text.substr(colon, 1) != ":":
			# "{key" followed by something else is not a token at all.
			from = text.find("{key", from + 4)
			continue
		var end: int = text.find("}", colon)
		var token: String = text.substr(from, 24) if end < 0 else text.substr(from, end - from + 1)
		var action: String = "" if end < 0 else text.substr(colon + 1, end - colon - 1)
		if (end < 0 or not has_action(StringName(action))) and not unknown.has(token):
			unknown.append(token)
		from = text.find("{key", colon)
	return unknown


# ----------------------------------------------------------------------------
# Changing the bindings
# ----------------------------------------------------------------------------

## Whether `keycode` could become a key of `action`. `adding` = in addition to
## its current keys (add_key) instead of replacing them (rebind). Changes
## nothing. A refusal carries the sentence to show.
func check(action: StringName, keycode: Key, adding: bool = false) -> Result:
	if not has_action(action):
		return _refuse(CODE_UNKNOWN_ACTION, I18n.t("There is no action called '%s'.") % action)
	if not is_key_code(keycode):
		return _refuse(CODE_INVALID_KEY, I18n.t("That key cannot be used."))
	var reason: String = reserved_reason(keycode)
	if not reason.is_empty():
		return _refuse(CODE_RESERVED, reason, fixed_owner(keycode))
	var owner: StringName = action_of(keycode)
	if owner != &"" and owner != action:
		return _refuse(CODE_CONFLICT, I18n.t("%s is already used by %s. %s is unchanged.") % [
			display_label(keycode), action_name(owner), action_name(action)], owner)
	if adding:
		var current: Array = _keys[action]
		if current.has(keycode):
			return _refuse(CODE_DUPLICATE, I18n.t("%s is already a key for %s.") % [display_label(keycode), action_name(action)])
		if current.size() >= MAX_KEYS:
			return _refuse(CODE_FULL, I18n.t("%s already has %d keys. Change or clear them first.") % [action_name(action), MAX_KEYS])
	return _accept(CODE_OK, "")


## Makes `keycode` the only custom key of `action`.
func rebind(action: StringName, keycode: Key) -> Result:
	var verdict: Result = check(action, keycode, false)
	if not verdict.ok:
		return verdict
	var current: Array = _keys[action]
	if current.size() == 1 and current[0] == keycode:
		return _accept(CODE_UNCHANGED, I18n.t("%s already uses %s.") % [action_name(action), describe(action)])
	_keys[action] = [keycode]
	changed.emit(action)
	return _accept(CODE_OK, I18n.t("%s is now %s.") % [action_name(action), describe(action)])


## Gives `action` one more custom key.
func add_key(action: StringName, keycode: Key) -> Result:
	var verdict: Result = check(action, keycode, true)
	if not verdict.ok:
		return verdict
	var current: Array = _keys[action]
	current.append(keycode)
	changed.emit(action)
	return _accept(CODE_OK, I18n.t("%s is now %s.") % [action_name(action), describe(action)])


## Removes every custom key of `action`. Its fixed keys stay.
func clear(action: StringName) -> Result:
	if not has_action(action):
		return _refuse(CODE_UNKNOWN_ACTION, I18n.t("There is no action called '%s'.") % action)
	var current: Array = _keys[action]
	var fixed_text: String = describe_fixed(action)
	if current.is_empty():
		if fixed_text.is_empty():
			return _accept(CODE_UNCHANGED, I18n.t("%s has no key to clear.") % action_name(action))
		return _accept(CODE_UNCHANGED, I18n.t("%s has no extra key to clear. %s always works.") % [action_name(action), fixed_text])
	_keys[action] = []
	changed.emit(action)
	if fixed_text.is_empty():
		return _accept(CODE_OK, I18n.t("%s has no key now.") % action_name(action))
	return _accept(CODE_OK, I18n.t("%s now only uses %s.") % [action_name(action), fixed_text])


## Puts `action` back to its default keys. Refused (CODE_CONFLICT) while
## another action uses one of them.
func reset_action(action: StringName) -> Result:
	if not has_action(action):
		return _refuse(CODE_UNKNOWN_ACTION, I18n.t("There is no action called '%s'.") % action)
	var defaults: Array[Key] = default_keys(action)
	if is_default(action):
		var now: String = describe(action)
		if now.is_empty():
			return _accept(CODE_UNCHANGED, I18n.t("%s already has its default: no key.") % action_name(action))
		return _accept(CODE_UNCHANGED, I18n.t("%s already uses its default, %s.") % [action_name(action), now])
	for key: Key in defaults:
		var owner: StringName = action_of(key)
		if owner != &"" and owner != action:
			return _refuse(CODE_CONFLICT, I18n.t("Cannot reset %s: %s is now used by %s. Change %s first, or reset all controls.") % [
				action_name(action), display_label(key), action_name(owner), action_name(owner)], owner)
	var plain: Array = []
	plain.assign(defaults)
	_keys[action] = plain
	changed.emit(action)
	var text: String = describe(action)
	if text.is_empty():
		return _accept(CODE_OK, I18n.t("%s is back to its default: no key.") % action_name(action))
	return _accept(CODE_OK, I18n.t("%s is back to %s.") % [action_name(action), text])


## Puts every action back to its default keys. Returns true when anything
## changed.
func reset_all() -> bool:
	if is_all_default():
		return false
	_set_defaults()
	changed.emit(&"")
	return true


## The fixed keys of `action` as text ("Enter or Space"), "" without any.
func describe_fixed(action: StringName) -> String:
	var labels: PackedStringArray = PackedStringArray()
	for key: Key in fixed_keys(action):
		if not UNLISTED_KEYS.has(key):
			labels.append(display_label(key))
	return join_labels(labels)


# ----------------------------------------------------------------------------
# Plain data
# ----------------------------------------------------------------------------

## {action id: [physical keycode, ...]} for the actions that differ from their
## defaults ({} when nothing was changed). An empty list means "no custom key".
func to_data() -> Dictionary:
	var data: Dictionary = {}
	for definition: Dictionary in ACTIONS:
		var id: StringName = definition["id"]
		if is_default(id):
			continue
		var codes: Array[int] = []
		for key: Key in custom_keys(id):
			codes.append(int(key))
		data[String(id)] = codes
	return data


## Replaces the bindings with `data` (from to_data(), possibly damaged or from
## another version). Actions that are not mentioned get their defaults. What
## cannot be used is left out and described in the returned warnings: an
## unknown action, a value that is not a list, an entry that is not a key, a
## reserved key, a key another action already has, more than MAX_KEYS keys.
## Emits `changed(&"")` when the result differs from what was there.
func from_data(data: Variant) -> PackedStringArray:
	var warnings: PackedStringArray = PackedStringArray()
	var before: Dictionary = _snapshot()
	_set_defaults()
	if data is Dictionary:
		var source: Dictionary = data
		_load_actions(source, warnings)
	elif data != null:
		warnings.append("key bindings are not a dictionary, using the defaults")
	if _snapshot() != before:
		changed.emit(&"")
	return warnings


func _load_actions(source: Dictionary, warnings: PackedStringArray) -> void:
	var stored: Dictionary[StringName, Variant] = {}
	for raw_key: Variant in source:
		var id: StringName = StringName(str(raw_key))
		if not (raw_key is String or raw_key is StringName) or not has_action(id):
			warnings.append("unknown action '%s' ignored" % str(raw_key))
			continue
		stored[id] = source[raw_key]

	# Stored actions first, in the fixed action order, so the result does not
	# depend on the order of the file; then the defaults of the others, minus
	# keys that are taken by now.
	var taken: Dictionary[int, StringName] = {}
	for id: StringName in action_ids():
		if not stored.has(id):
			continue
		var value: Variant = stored[id]
		if not _is_list(value):
			warnings.append("%s: expected a list of keys, using the default" % id)
			stored.erase(id)
			continue
		var keys: Array = []
		var items: Array = Array(value)
		for item: Variant in items:
			var code: int = _to_code(item)
			if code < 0:
				warnings.append("%s: '%s' is not a key, ignored" % [id, str(item)])
				continue
			if keys.has(code):
				continue
			var problem: String = _load_problem(id, code, taken)
			if not problem.is_empty():
				warnings.append("%s: %s, ignored" % [id, problem])
				continue
			if keys.size() >= MAX_KEYS:
				warnings.append("%s: more than %d keys, %s ignored" % [id, MAX_KEYS, key_label(code as Key)])
				continue
			keys.append(code)
			taken[code] = id
		_keys[id] = keys
	for id: StringName in action_ids():
		if stored.has(id):
			continue
		var keys: Array = []
		for key: Key in default_keys(id):
			if taken.has(key):
				warnings.append("%s: its default %s is used by %s, left out" % [id, key_label(key), taken[key]])
				continue
			keys.append(key)
			taken[key] = id
		_keys[id] = keys


func _load_problem(id: StringName, code: int, taken: Dictionary[int, StringName]) -> String:
	if not is_key_code(code):
		return "%d is not a key" % code
	var key: Key = code as Key
	if is_reserved(key):
		return "%s is reserved" % key_label(key)
	if taken.has(code) and taken[code] != id:
		return "%s is already used by %s" % [key_label(key), taken[code]]
	return ""


# ----------------------------------------------------------------------------
# Internals
# ----------------------------------------------------------------------------

static func _definition(action: StringName) -> Dictionary:
	for definition: Dictionary in ACTIONS:
		var id: StringName = definition["id"]
		if id == action:
			return definition
	return {}


static func _key_list(source: Variant) -> Array[Key]:
	var keys: Array[Key] = []
	if source is Array:
		var items: Array = source
		for item: Variant in items:
			if item is int:
				var code: int = item
				keys.append(code as Key)
	return keys


static func _is_list(value: Variant) -> bool:
	return value is Array or value is PackedInt32Array or value is PackedInt64Array or value is PackedFloat32Array or value is PackedFloat64Array


## The keycode in `item` (an int, or a whole float as JSON gives), -1 when it
## is not a number that can be a keycode.
static func _to_code(item: Variant) -> int:
	if item is int:
		var code: int = item
		return code if code > 0 else -1
	if item is float:
		var number: float = item
		if is_finite(number) and number > 0.0 and number < 16777216.0 and number == floorf(number):
			return int(number)
	return -1


func _set_defaults() -> void:
	for definition: Dictionary in ACTIONS:
		var id: StringName = definition["id"]
		var defaults: Array = definition["defaults"]
		_keys[id] = defaults.duplicate()


func _snapshot() -> Dictionary:
	var copy: Dictionary = {}
	for id: StringName in _keys:
		var keys: Array = _keys[id]
		copy[id] = keys.duplicate()
	return copy


func _accept(code: StringName, message: String) -> Result:
	var result: Result = Result.new()
	result.ok = true
	result.code = code
	result.message = message
	return result


func _refuse(code: StringName, message: String, other: StringName = &"") -> Result:
	var result: Result = Result.new()
	result.ok = false
	result.code = code
	result.message = message
	result.other_action = other
	return result
